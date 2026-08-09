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
  - `s3.tf` – S3 buckets for functions, layers and hashes
  - `scheduler.tf` – EventBridge schedule for layer cleanup
  - `layer-cleanup.tf` – the layer cleanup function, via `modules/lambda`
- `modules/core_iam/`: global IAM for the platform, instantiated once
  - `scheduler.tf` – role and trust policy for the EventBridge Scheduler
  - `layer-cleanup.tf` – role and policy for the layer cleanup function
  - `oidc.tf` – GitHub OIDC deploy role
- `modules/lambda/`: generic Lambda function and its log group
- `modules/lambda_iam/`: per-function execution role
- `policies/`: IAM policies applied outside Terraform

---

## 🏷️ Resource Tagging

Every resource this workspace creates carries:

```
platform = lambda-functions
```

The run role's permissions are scoped by that tag, so an untagged resource cannot
be read or modified by Terraform. Add the tag to any new resource type before
adding the resource.

---

## 🔑 HCP Run Role

The workspace assumes `HCPTerraformLambdaFunctionsRole` via OIDC dynamic
credentials. That role is **not managed by this repo** — it is the role
Terraform runs as, so it cannot create itself. Its inline policy is kept at
[`policies/HCPTerraformLambdaFunctionsPolicy.json`](policies/HCPTerraformLambdaFunctionsPolicy.json)
and applied by hand:

```bash
aws iam put-role-policy \
  --role-name HCPTerraformLambdaFunctionsRole \
  --policy-name HCPTerraformLambdaFunctionsPolicy \
  --policy-document file://policies/HCPTerraformLambdaFunctionsPolicy.json
```

**Apply the policy before pushing config that depends on it.** The workspace is
VCS-driven, so a push to `main` starts a run immediately.

Constraints that shape the policy:

- Creates are gated on `aws:RequestTag/platform`; the resource does not exist
  yet, so `aws:ResourceTag` cannot match. `iam:TagRole` and `logs:TagResource`
  belong in the create statements for the same reason.
- Mutations and reads of existing resources are gated on `aws:ResourceTag/platform`.
- `ReadFunctionsForWaiters` and `ReadRolesForWaiters` are deliberately
  untagged. Delete waiters read a resource after it is gone, when its tags can
  no longer be evaluated.
- `iam:PassRole` does not support tag conditions, so it enumerates role ARNs.
  **Adding a function requires adding its role ARN there.**

Validate changes before applying:

```bash
aws accessanalyzer validate-policy \
  --policy-type IDENTITY_POLICY \
  --policy-document file://policies/HCPTerraformLambdaFunctionsPolicy.json
```

---

## ➕ Onboarding

The AWS account is shared with other projects, so nothing is granted by
wildcard. Adding a function or layer means registering it:

| Adding a...  | Register it in                                                          |
| ------------ | ----------------------------------------------------------------------- |
| **Function** | `local.functions` in `main.tf`                                          |
|              | `PassOnlyToLambdaAndScheduler` in the run role policy — its role ARN     |
| **Layer**    | `var.managed_layer_names`                                               |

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
