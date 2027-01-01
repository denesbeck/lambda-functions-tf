"""Each weakened policy must be rejected by check-policies.py."""

import copy
import importlib.util
import json
import pathlib
import unittest
from unittest import mock

SCRIPT = pathlib.Path(__file__).with_name("check-policies.py")
spec = importlib.util.spec_from_file_location("check_policies", SCRIPT)
checker = importlib.util.module_from_spec(spec)
spec.loader.exec_module(checker)

RUN = json.loads(checker.RUN_POLICY.read_text())
PLAN = json.loads(checker.PLAN_POLICY.read_text())
BOUNDARY = json.loads(checker.BOUNDARY.read_text())
SUFFIX = ":policy/LambdaFunctionsRoleBoundary"


def statement(policy, sid):
    return next(s for s in policy["Statement"] if s.get("Sid") == sid)


class PolicyChecks(unittest.TestCase):
    def setUp(self):
        checker.failures.clear()
        self.run_policy = copy.deepcopy(RUN)
        self.plan_policy = copy.deepcopy(PLAN)
        self.boundary = copy.deepcopy(BOUNDARY)

    def check_run(self):
        checker.check_boundary_enforced(self.run_policy, SUFFIX)
        checker.check_role_path(self.run_policy, "/lambda-functions/")
        return checker.failures

    def check_plan(self):
        checker.check_plan_policy_is_read_only(self.plan_policy)
        return checker.failures

    def check_boundary(self):
        checker.check_boundary_caps(self.boundary)
        return checker.failures

    def test_committed_policies_pass(self):
        self.assertEqual(self.check_run(), [])
        self.assertEqual(self.check_plan(), [])
        self.assertEqual(self.check_boundary(), [])

    def test_second_unconditioned_create_role(self):
        for action in ("iam:CreateRole", "iam:*", "*"):
            with self.subTest(action=action):
                self.setUp()
                self.run_policy["Statement"].append(
                    {"Effect": "Allow", "Action": action, "Resource": "*"}
                )
                self.assertTrue(self.check_run())

    def test_deny_pointing_at_another_boundary(self):
        deny = statement(self.run_policy, "DenyBoundarySubstitution")
        deny["Condition"]["StringNotEquals"]["iam:PermissionsBoundary"] = (
            "arn:aws:iam::791209948343:policy/Other"
        )
        self.assertTrue(self.check_run())

    def test_deny_with_action_removed(self):
        deny = statement(self.run_policy, "DenyBoundaryPolicyTampering")
        deny["Action"].remove("iam:CreatePolicyVersion")
        self.assertTrue(self.check_run())

    def test_plan_role_gains_non_read_action(self):
        for action in (
            "*",
            "iam:*",
            "s3:*",
            "iam:PassRole",
            "sts:AssumeRole",
            "s3:GetObject",
            "secretsmanager:GetSecretValue",
            "lambda:GetFunction",
        ):
            with self.subTest(action=action):
                self.setUp()
                self.plan_policy["Statement"].append(
                    {"Effect": "Allow", "Action": action, "Resource": "*"}
                )
                self.assertTrue(self.check_plan())

    def test_plan_role_loses_tag_condition(self):
        del statement(self.plan_policy, "ReadProjectFunctions")["Condition"]
        self.assertTrue(self.check_plan())

    def test_role_writes_outside_managed_path(self):
        for action in ("iam:PutRolePolicy", "iam:AttachRolePolicy", "iam:PassRole"):
            for resource in ("*", "arn:aws:iam::791209948343:role/Other"):
                with self.subTest(action=action, resource=resource):
                    self.setUp()
                    self.run_policy["Statement"].append(
                        {"Effect": "Allow", "Action": action, "Resource": resource}
                    )
                    self.assertTrue(self.check_run())

    def test_boundary_allows_everything(self):
        self.boundary["Statement"].append(
            {"Effect": "Allow", "Action": "*", "Resource": "*"}
        )
        self.assertTrue(self.check_boundary())

    def test_boundary_loses_iam_deny(self):
        statement(self.boundary, "NeverIamNeverChaining")["Action"].remove("iam:*")
        self.assertTrue(self.check_boundary())

    def test_functions_reachable_without_tag(self):
        for policy, sid, untagged in (
            (self.run_policy, "CreateProjectFunctions", ("lambda:GetFunction",)),
            (self.boundary, "DeployFunctions", ()),
        ):
            with self.subTest(sid=sid):
                checker.failures.clear()
                checker.check_function_isolation(policy, sid, untagged)
                self.assertEqual(checker.failures, [])
                del statement(policy, sid)["Condition"]["StringEquals"][
                    "aws:ResourceTag/platform"
                ]
                checker.check_function_isolation(policy, sid, untagged)
                self.assertTrue(checker.failures)

    def test_boundary_reaches_other_projects(self):
        lambda_arn = "arn:aws:lambda:*:791209948343"
        for action, resource in (
            ("lambda:ListFunctions", "*"),
            ("lambda:GetFunction", f"{lambda_arn}:function:*"),
            ("Lambda:InvokeFunction", f"{lambda_arn}:function*"),
            ("lambda:DeleteLayerVersion", f"{lambda_arn}:layer:*:*"),
            ("lambda:PublishLayerVersion", f"{lambda_arn}:*"),
        ):
            with self.subTest(action=action, resource=resource):
                self.setUp()
                self.boundary["Statement"].append(
                    {"Effect": "Allow", "Action": action, "Resource": resource}
                )
                checker.check_function_isolation(self.boundary, "boundary")
                self.assertTrue(checker.failures)

    def test_trust_limited_to_run_phase(self):
        for phase, path in checker.TRUST.items():
            with self.subTest(phase=phase):
                self.setUp()
                trust = json.loads(path.read_text())
                checker.check_trust(trust, phase)
                self.assertEqual(checker.failures, [])
                condition = trust["Statement"][0]["Condition"]
                condition["StringLike"] = condition.pop("StringEquals")
                condition["StringLike"]["app.terraform.io:sub"] = (
                    f"{checker.WORKSPACE}:run_phase:*"
                )
                checker.check_trust(trust, phase)
                self.assertTrue(checker.failures)

    def test_oversized_policy(self):
        with mock.patch.object(checker, "INLINE_POLICY_LIMIT", 10):
            checker.check_sizes()
        self.assertTrue(checker.failures)


if __name__ == "__main__":
    unittest.main()
