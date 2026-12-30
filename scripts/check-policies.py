#!/usr/bin/env python3
"""Assert the hand-managed IAM policies keep their security guarantees."""

import fnmatch
import json
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
POLICIES = ROOT / "policies"

RUN_POLICY = POLICIES / "HCPTerraformLambdaFunctionsPolicy.json"
PLAN_POLICY = POLICIES / "HCPTerraformLambdaFunctionsPlanPolicy.json"
BOUNDARY = POLICIES / "LambdaFunctionsRoleBoundary.json"

INLINE_POLICY_LIMIT = 10240
MANAGED_POLICY_LIMIT = 6144

MIGRATION_SIDS = {
    "MigrateLegacyRootPathRoles",
    "MigrateLegacyDefaultGroupSchedules",
}

TRUST = {
    "plan": POLICIES / "trust" / "HCPTerraformLambdaFunctionsPlanRole.json",
    "apply": POLICIES / "trust" / "HCPTerraformLambdaFunctionsRole.json",
}
WORKSPACE = (
    "organization:arcade-lab:project:Default Project:workspace:lambda-functions-tf"
)

ROLE_WRITES = (
    "iam:AttachRolePolicy",
    "iam:CreateRole",
    "iam:DeleteRole",
    "iam:PassRole",
    "iam:PutRolePolicy",
    "iam:UpdateAssumeRolePolicy",
)

# Reads the plan role may make on any resource. Everything else must be scoped.
PLAN_UNSCOPED_READS = {
    "iam:GetOpenIDConnectProvider",
    "iam:ListOpenIDConnectProviders",
    "logs:DescribeLogGroups",
    "logs:ListTagsForResource",
    "sts:GetCallerIdentity",
}

PLAN_SERVICES = {"iam", "lambda", "logs", "s3", "scheduler", "sts"}

failures = []


def fail(message):
    failures.append(message)


def tf_local(name):
    """Read a string local out of the root main.tf."""
    source = (ROOT / "main.tf").read_text()
    value = re.search(r'^  %s\s*=\s*"([^"]*)"' % re.escape(name), source, re.M)
    if not value:
        fail(f"main.tf has no string local {name!r}")
        return None
    return value.group(1)


def load(path):
    try:
        return json.loads(path.read_text())
    except (OSError, json.JSONDecodeError) as exc:
        fail(f"{path.name}: {exc}")
        return None


def as_list(value):
    if value is None:
        return []
    return value if isinstance(value, list) else [value]


def statements(policy):
    return as_list(policy.get("Statement")) if policy else []


def check_sizes():
    for path, limit in (
        (RUN_POLICY, INLINE_POLICY_LIMIT),
        (PLAN_POLICY, INLINE_POLICY_LIMIT),
        (BOUNDARY, MANAGED_POLICY_LIMIT),
    ):
        policy = load(path)
        if policy is None:
            continue
        size = len(json.dumps(policy, separators=(",", ":")))
        if size > limit:
            fail(f"{path.name}: {size} chars exceeds the {limit} char limit")


def allows(statement, action):
    """Whether an Allow statement covers the action, wildcards included."""
    if statement.get("Effect") != "Allow":
        return False
    if "NotAction" in statement:
        return True
    return any(
        fnmatch.fnmatchcase(action.lower(), pattern.lower())
        for pattern in as_list(statement.get("Action"))
    )


def check_role_path(run_policy, role_path):
    """Role writes must stay under the managed path, migration aside."""
    if role_path is None:
        return
    prefix = f":role{role_path}"
    for statement in statements(run_policy):
        sid = statement.get("Sid", "<unnamed>")
        if sid in MIGRATION_SIDS:
            continue
        writes_roles = any(allows(statement, action) for action in ROLE_WRITES)
        for resource in as_list(statement.get("Resource")) or ["NotResource"]:
            if not writes_roles and ":role/" not in resource:
                continue
            if prefix not in resource:
                fail(
                    f"{RUN_POLICY.name}: statement {sid!r} covers {resource!r}, "
                    f"outside the managed role path {role_path!r}"
                )


def boundary_condition(statement, operator):
    return statement.get("Condition", {}).get(operator, {}).get(
        "iam:PermissionsBoundary"
    )


def check_boundary_enforced(run_policy, boundary_arn_suffix):
    def is_boundary(arn):
        return isinstance(arn, str) and arn.endswith(boundary_arn_suffix)

    for action in ("iam:CreateRole", "iam:PutRolePermissionsBoundary"):
        granting = [s for s in statements(run_policy) if allows(s, action)]
        if not granting:
            fail(f"{RUN_POLICY.name}: no statement allows {action}")
        for statement in granting:
            if not is_boundary(boundary_condition(statement, "StringEquals")):
                fail(
                    f"{RUN_POLICY.name}: statement {statement.get('Sid')!r} allows "
                    f"{action} without requiring the {boundary_arn_suffix!r} boundary"
                )

    denies = [s for s in statements(run_policy) if s.get("Effect") == "Deny"]

    def denied(action, matches):
        return any(
            action in as_list(s.get("Action")) and matches(s) for s in denies
        )

    def everywhere(statement):
        return statement.get("Resource") == "*" and "Condition" not in statement

    def other_boundaries(statement):
        return statement.get("Resource") == "*" and is_boundary(
            boundary_condition(statement, "StringNotEquals")
        )

    def on_boundary_policy(statement):
        return is_boundary(statement.get("Resource")) and "Condition" not in statement

    required = [
        ("iam:DeleteRolePermissionsBoundary", everywhere),
        ("iam:PutRolePermissionsBoundary", other_boundaries),
        ("iam:CreatePolicyVersion", on_boundary_policy),
        ("iam:DeletePolicyVersion", on_boundary_policy),
        ("iam:SetDefaultPolicyVersion", on_boundary_policy),
        ("iam:DeletePolicy", on_boundary_policy),
    ]
    for action, matches in required:
        if not denied(action, matches):
            fail(f"{RUN_POLICY.name}: missing or weakened Deny on {action}")


def check_boundary_caps(boundary):
    for statement in statements(boundary):
        if statement.get("Effect") != "Allow":
            continue
        actions = as_list(statement.get("Action")) or ["NotAction"]
        for action in actions:
            if ":" not in action or action.endswith(":*"):
                fail(f"{BOUNDARY.name}: {statement.get('Sid')!r} allows {action!r}")

    for statement in statements(boundary):
        if statement.get("Effect") != "Deny" or "Condition" in statement:
            continue
        actions = as_list(statement.get("Action"))
        if "iam:*" in actions and statement.get("Resource") in ("*", ["*"]):
            return
    fail(
        f"{BOUNDARY.name}: no Deny on iam:* for all resources. Without it a "
        "role created by the workspace can still be given IAM permissions."
    )


def check_plan_policy_is_read_only(plan_policy):
    """The plan role runs configuration nobody has reviewed yet."""
    read_only = re.compile(r"([a-z0-9-]+):(Get|List|Describe)[A-Za-z]+")
    for statement in statements(plan_policy):
        if statement.get("Effect") != "Allow":
            continue
        where = f"{PLAN_POLICY.name}: statement {statement.get('Sid')!r}"
        resources = as_list(statement.get("Resource")) or ["*"]
        tag = (
            statement.get("Condition", {})
            .get("StringEquals", {})
            .get("aws:ResourceTag/platform")
        )
        for action in as_list(statement.get("Action")) or ["NotAction"]:
            match = read_only.fullmatch(action)
            if not match or match.group(1) not in PLAN_SERVICES:
                fail(f"{where} allows {action!r}, which is not an expected read")
            elif action.startswith("s3:GetObject"):
                fail(f"{where} allows {action!r}, which exposes object contents")
            elif "*" in resources and action not in PLAN_UNSCOPED_READS:
                fail(f"{where} allows {action!r} on every resource")
            elif action.startswith("lambda:") and tag != "lambda-functions":
                fail(f"{where} allows {action!r} without the platform tag condition")


def check_function_isolation(policy, name, untagged=()):
    """Lambda access needs the platform tag or a resource named in full."""
    named = re.compile(r"arn:aws:lambda:\*:\d+:(function|layer):[\w-]+(:\*)?")
    for statement in statements(policy):
        if statement.get("Effect") != "Allow":
            continue
        tag = (
            statement.get("Condition", {})
            .get("StringEquals", {})
            .get("aws:ResourceTag/platform")
        )
        resources = as_list(statement.get("Resource"))
        if tag == "lambda-functions" or (
            resources and all(named.fullmatch(r) for r in resources)
        ):
            continue
        for action in as_list(statement.get("Action")):
            if action.lower().startswith("lambda:") and action not in untagged:
                fail(
                    f"{name}: statement {statement.get('Sid')!r} allows {action!r} "
                    "without the platform tag or a fully named resource"
                )


def check_trust(trust, phase):
    """Only this workspace, in this run phase, may assume the role."""
    expected = {
        "app.terraform.io:aud": "aws.workload.identity",
        "app.terraform.io:sub": f"{WORKSPACE}:run_phase:{phase}",
    }
    trusted = statements(trust)
    if not trusted or any(
        s.get("Condition") != {"StringEquals": expected} for s in trusted
    ):
        fail(f"trust policy for the {phase} role is not limited to run_phase:{phase}")


def main():
    role_path = tf_local("role_path")
    boundary_name = tf_local("permissions_boundary_name")

    run_policy = load(RUN_POLICY)
    plan_policy = load(PLAN_POLICY)
    boundary = load(BOUNDARY)

    for path in sorted(POLICIES.rglob("*.json")):
        load(path)

    check_sizes()

    if run_policy:
        check_role_path(run_policy, role_path)
        check_function_isolation(
            run_policy, RUN_POLICY.name, untagged=("lambda:GetFunction",)
        )
        if boundary_name:
            check_boundary_enforced(run_policy, f":policy/{boundary_name}")
    if boundary:
        check_boundary_caps(boundary)
        check_function_isolation(boundary, BOUNDARY.name)
    if plan_policy:
        check_plan_policy_is_read_only(plan_policy)

    for phase, path in TRUST.items():
        check_trust(load(path), phase)

    if failures:
        print("Policy checks failed:\n", file=sys.stderr)
        for failure in failures:
            print(f"  - {failure}", file=sys.stderr)
        return 1

    print("Policy checks passed.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
