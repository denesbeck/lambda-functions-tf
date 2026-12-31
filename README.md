# lambda-functions-tf

Terraform configurations for the `lambda-functions` automation tool, managed remotely through [HCP Terraform](https://www.hashicorp.com/cloud/terraform).

---

## 📋 Overview

This project provisions and manages infrastructure for the [`lambda-functions`](https://github.com/denesbeck/lambda-functions) automation tool.

Infrastructure is deployed to **AWS**.

---

## 🏗️ Architecture Components

| Service                   | Purpose                               |
| ------------------------- | ------------------------------------- |
| **S3**                    | Lambda functions, layers and hashes   |
| **Lambda**                | Handler functions                     |
| **CloudWatch Logs**       | Per-function log groups and retention |
| **Event Bridge**          | Automated Lambda layer cleanup        |
| **IAM**                   | Execution, scheduler and deploy roles |
| **Terraform Cloud (HCP)** | Remote backend for state and workflow |

---

## 🔧 Prerequisites

- **Terraform CLI**: Installed on your local machine ([download](https://www.terraform.io/downloads))
- **HCP Terraform Account**: Set up with an associated workspace for this repo
- **AWS Account & IAM Permissions**
- **Terraform CLI Authentication to HCP**: via `terraform login`

---

## 🚀 Getting Started

### 1. Clone the repository

```bash
git clone https://github.com/denesbeck/lambda-functions-tf.git
cd lambda-functions-tf
```

### 2. Log in to HCP Terraform

```bash
terraform login
```

This authenticates your CLI with Terraform Cloud for remote state and run operations.

### 3. Initialize the Workspace

```bash
terraform init
```

This will automatically detect and configure the remote backend specified in `providers.tf`.

### 4. Plan & Apply (via CLI and HCP UI)

You can preview changes locally with:

```bash
terraform plan
```

You can apply changes by pushing them to the default branch (usually `main`) to trigger a run via VCS integration.

---

## 📂 Repository Structure

- `modules/core/`: per-region platform resources
  - `s3.tf` – S3 buckets for functions, layers and hashes, with lifecycle rules
  - `scheduler.tf` – EventBridge schedule group and the layer cleanup schedule
  - `layer-cleanup.tf` – the layer cleanup function, via `modules/lambda`
- `modules/core_iam/`: global IAM for the platform, instantiated once
  - `scheduler.tf` – role and trust policy for the EventBridge Scheduler
  - `layer-cleanup.tf` – role and policy for the layer cleanup function
  - `oidc.tf` – GitHub OIDC deploy role
- `modules/lambda/`: generic Lambda function, its `prod` alias and log group
- `modules/lambda_iam/`: per-function execution role
- `policies/`: IAM policies applied outside Terraform
  - `trust/` – trust policies for the two HCP run roles
- `scripts/check-policies.py`: asserts the policies keep their security guarantees

---

## 🏷️ Resource Tagging

Every taggable resource this workspace creates carries:

```
platform = lambda-functions
```

The tag comes from `default_tags` on both providers, so a new resource inherits
it without a per-resource block. Lambda functions and CloudWatch log groups are
scoped by that tag in the run role policy, so an untagged one can be neither
read nor modified by Terraform.

Two resource types cannot carry it. `aws_scheduler_schedule` does not support
tags at all, and neither do the S3 sub-resources (`versioning`, `lifecycle`,
`public_access_block`). Those are scoped by ARN instead — schedules through a
dedicated `lambda-functions` schedule group, buckets through their name prefix.

---

## 🔑 HCP Run Roles

The workspace uses **two** roles via OIDC dynamic credentials, one per run
phase. Neither is managed by this repo — they are the roles Terraform runs as,
so they cannot create themselves.

| Workspace variable      | Role                                    | Trust                | Policy                                                                                                     |
| ----------------------- | --------------------------------------- | -------------------- | ---------------------------------------------------------------------------------------------------------- |
| `TFC_AWS_PLAN_ROLE_ARN` | `HCPTerraformLambdaFunctionsPlanRole`   | `run_phase:plan`     | [`HCPTerraformLambdaFunctionsPlanPolicy.json`](policies/HCPTerraformLambdaFunctionsPlanPolicy.json)         |
| `TFC_AWS_APPLY_ROLE_ARN`| `HCPTerraformLambdaFunctionsRole`       | `run_phase:apply`    | [`HCPTerraformLambdaFunctionsPolicy.json`](policies/HCPTerraformLambdaFunctionsPolicy.json)                 |

The split exists because HCP Terraform runs speculative plans on pull requests
from branches of this repository, though not from forks. Such a plan runs
configuration that nobody has reviewed yet, so the plan phase gets read-only credentials and cannot write, pass
a role, or change IAM. Its Lambda reads are limited to functions tagged
`platform = lambda-functions`, because `lambda:GetFunction` returns environment
variables. Do **not** widen the apply role's trust back to
`run_phase:*`.

Apply both by hand:

```bash
aws iam put-role-policy \
  --role-name HCPTerraformLambdaFunctionsRole \
  --policy-name HCPTerraformLambdaFunctionsPolicy \
  --policy-document file://policies/HCPTerraformLambdaFunctionsPolicy.json

aws iam put-role-policy \
  --role-name HCPTerraformLambdaFunctionsPlanRole \
  --policy-name HCPTerraformLambdaFunctionsPlanPolicy \
  --policy-document file://policies/HCPTerraformLambdaFunctionsPlanPolicy.json
```

**Apply the policy before pushing config that depends on it.** A push to `main`
starts a run immediately. `auto-apply` is off, so the apply itself waits for a
confirm in the HCP UI, and a stale policy surfaces as a failed apply.

---

## 🧱 Permissions Boundary

Every role this workspace creates is capped by a permissions boundary, kept at
[`policies/LambdaFunctionsRoleBoundary.json`](policies/LambdaFunctionsRoleBoundary.json).
It is a **managed** policy and must also live outside Terraform — a run role
that could rewrite its own ceiling would not have one:

```bash
aws iam create-policy \
  --policy-name LambdaFunctionsRoleBoundary \
  --policy-document file://policies/LambdaFunctionsRoleBoundary.json
```

The boundary is what makes the rest of the model safe. The run role can write
any inline policy onto the roles it manages, so without a ceiling it could mint
an admin role, attach it to a Lambda and invoke it. The boundary denies `iam:*`
and role chaining outright, so the worst an over-broad inline policy can reach
is this platform's own buckets and functions, and writing to `/aws/lambda/` logs.

Three things enforce it, and all three are checked by
`scripts/check-policies.py`:

- `iam:CreateRole` is conditioned on `iam:PermissionsBoundary`, so an uncapped
  role cannot be created in the first place.
- `iam:DeleteRolePermissionsBoundary` is denied outright.
- `iam:PutRolePermissionsBoundary` is denied unless it sets this exact boundary.

Function code and configuration are limited to functions tagged
`platform = lambda-functions`, invocation to `LambdaLayerCleanup`, and layers are
not allowed at all until one is onboarded.

---

## 🛣️ IAM Path

Every role is created under the path `/lambda-functions/`, set by
`local.role_path`. The run role's IAM permissions are scoped to
`arn:aws:iam::<account>:role/lambda-functions/*` rather than to an enumerated
list of role ARNs.

The path changes the ARN, not the name:

```
arn:aws:iam::791209948343:role/lambda-functions/GitHubActionsDeployRole
                               ^^^^^^^^^^^^^^^^^
```

Anything assuming a role by ARN must use the full path, including the deploy
workflow in `lambda-functions`.

Constraints that shape the run role policy:

- Creates are gated on `aws:RequestTag/platform`. `logs:TagResource` belongs in
  the create statement — putting it only in the mutate statement is what broke
  the 2026-08-12 apply.
- Mutations and reads of existing resources are gated on `aws:ResourceTag/platform`.
- `ReadFunctionsForWaiters` is deliberately untagged and account-wide. A delete
  waiter reads a function after it is gone, when its tags can no longer be
  evaluated. It is narrowed to `lambda:GetFunction`, which still returns the
  environment variables and a code-download URL for any function in the account.
- The plan role reads functions by tag, so one deleted or untagged outside
  Terraform is likely to fail the plan with AccessDenied. Re-tag it, or remove
  it with `terraform state rm`.
- `lambda:TagResource` needs both the request tag and the resource tag, as in
  the AWS ABAC example. On the request tag alone, an apply could tag another
  project's function and then manage it.
- `logs:TagResource` has only the request tag, so a confirmed apply could still
  take over another project's `/aws/lambda/` log group. Review plans for log
  groups this repo does not own.
- `MigrateLegacyRootPathRoles` and `MigrateLegacyDefaultGroupSchedules`, in both
  the plan and apply policies, exist only to read and destroy the pre-path
  resources. **Remove them and `migration.tf` once the migration has applied
  cleanly.**

Validate before applying:

```bash
python3 scripts/check-policies.py

aws accessanalyzer validate-policy \
  --policy-type IDENTITY_POLICY \
  --policy-document file://policies/HCPTerraformLambdaFunctionsPolicy.json
```

---

## 🚚 Migrating to the IAM Path

Role names are unique per account whatever their path, so the old roles are
deleted before the new ones exist. Follow this order:

0. Merge and apply the removal of the placeholder function, and check that the
   state holds no `Test01` resources. The new policies cannot read them.
1. Create the boundary policy.
2. Create the plan role with its trust policy and inline policy.
3. Save the live apply policy and trust policy, then replace both.
4. Set `TFC_AWS_PLAN_ROLE_ARN` and `TFC_AWS_APPLY_ROLE_ARN`, and remove
   `TFC_AWS_RUN_ROLE_ARN`.
5. Merge, check the plan imports both `prod` aliases, and confirm the apply.
6. Merge `fix/iam-path-and-layer-safety` in `lambda-functions`. Its deploys
   fail between steps 5 and 6. The merge redeploys `lambda-layer-cleanup` in
   both regions, because the new pipeline has no stored hash for `prod` yet.
7. Check that `prod` uses the new role in both regions with `aws lambda
   get-function-configuration --function-name LambdaLayerCleanup:prod --query
   Role`. A published version keeps the role it was published with, so before
   step 6 `prod` runs as a role that no longer exists.

To roll back, keep a copy of these steps, because the revert removes them from
`main`. Keep the new inline apply policy, which is needed to delete what
the migration created, and attach the saved one next to it as a temporary
managed policy. Both do not fit inline. Take the aliases out of state with
`terraform state rm` before reverting, or the revert deletes `prod`. Once the
revert has applied:

1. Detach and delete the temporary managed policy, and restore the saved apply
   policy inline.
2. Delete these objects from both hashes buckets, or a later deploy skips the
   function as unchanged: `functions/main/common-lambda-layer-cleanup.*.hash`
   and `functions/prod/common-lambda-layer-cleanup.hash`.
3. Revert the whole `lambda-functions` merge, because the old deploy role cannot
   run the new pipeline. If step 6 was not done yet, push an empty commit to its
   `main` instead.
4. Check that the deploy succeeded in both regions, then repeat step 7,
   expecting the old role.

---

## ➕ Onboarding

The AWS account is shared with other projects, so nothing is granted by
wildcard outside the platform's own path and name prefixes.

| Adding a...  | Register it in                         |
| ------------ | -------------------------------------- |
| **Function** | `local.functions` in `main.tf`         |
| **Layer**    | `var.managed_layer_names`              |
|              | The boundary policy: its layer ARNs, and `lambda:ListFunctions` |

Adding a function no longer touches the run role policy. Its role is created
under `/lambda-functions/`, which the policy already covers, and its boundary
comes from `local.permissions_boundary_name`.

Terraform changes to a function, such as its role or environment, reach `prod`
only when the pipeline next publishes from `main`. To force that, delete the
function's `functions/prod/<app>-<function>.hash` object from both hashes
buckets and push an empty commit to `main` in `lambda-functions`.

The cleanup function needs `lambda:ListFunctions` to find layers in use. It
cannot be scoped, and returns the environment variables of every function in the
account, so the boundary leaves it out until a layer needs it.

`managed_layer_names` is empty by default. Until a layer is listed there, the
deploy role cannot publish it and the cleanup function cannot prune its
versions — both fail closed rather than reaching layers owned by other
projects in the account.

---

## ☁️ Terraform Cloud Backend

This project uses the following remote backend configuration (found in `providers.tf`):

```hcl
terraform {
  cloud {
    organization = "arcade-lab"

    workspaces {
      name = "lambda-functions-tf"
    }
  }
}
```

---

## 📌 Notes

- Terraform state is stored and versioned in HCP Terraform.
- You can manage plans, runs, and approvals through the [Terraform Cloud UI](https://app.terraform.io).
