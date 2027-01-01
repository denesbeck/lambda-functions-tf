data "aws_caller_identity" "current" {}

locals {
  functions = {}

  function_names = {
    for k, f in local.functions : k => replace(title(f.function_name), "-", "")
  }

  managed_function_names = concat(
    values(local.function_names),
    [var.layer_cleanup_function_name],
  )

  # INFO: the hand-applied policies hardcode both values, so they are not variables.
  role_path                 = "/lambda-functions/"
  permissions_boundary_name = "LambdaFunctionsRoleBoundary"

  permissions_boundary_arn = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:policy/${local.permissions_boundary_name}"
}

module "core_eu" {
  source = "./modules/core"

  timezone                          = var.timezone_eu
  scheduler_role_arn                = module.core_iam.scheduler_role_arn
  layer_cleanup_role_arn            = module.core_iam.layer_cleanup_role_arn
  layer_cleanup_function_name       = var.layer_cleanup_function_name
  managed_layer_names               = var.managed_layer_names
  artifact_retention_days           = var.artifact_retention_days
  noncurrent_version_retention_days = var.noncurrent_version_retention_days

  providers = {
    aws = aws
  }
}

module "core_us" {
  source = "./modules/core"

  timezone                          = var.timezone_us
  scheduler_role_arn                = module.core_iam.scheduler_role_arn
  layer_cleanup_role_arn            = module.core_iam.layer_cleanup_role_arn
  layer_cleanup_function_name       = var.layer_cleanup_function_name
  managed_layer_names               = var.managed_layer_names
  artifact_retention_days           = var.artifact_retention_days
  noncurrent_version_retention_days = var.noncurrent_version_retention_days

  providers = {
    aws = aws.us
  }
}

# INFO:
# IAM is global, therefore, scheduler and layer cleanup IAM roles
# are separated from the core module to avoid creating duplicates
module "core_iam" {
  source = "./modules/core_iam"

  lambda_functions_repo       = var.lambda_functions_repo
  managed_function_names      = local.managed_function_names
  managed_layer_names         = var.managed_layer_names
  layer_cleanup_function_name = var.layer_cleanup_function_name
  regions                     = var.regions
  deploy_environments         = var.deploy_environments
  role_path                   = local.role_path
  permissions_boundary_arn    = local.permissions_boundary_arn
  s3_resources_eu             = module.core_eu.s3_resources
  s3_resources_us             = module.core_us.s3_resources
}

module "lambda_iam" {
  source   = "./modules/lambda_iam"
  for_each = local.functions

  role_name                = "${local.function_names[each.key]}Role"
  role_path                = local.role_path
  permissions_boundary_arn = local.permissions_boundary_arn
}

module "lambda_eu" {
  source   = "./modules/lambda"
  for_each = local.functions

  function_name = local.function_names[each.key]
  runtime       = each.value.runtime
  handler       = each.value.handler
  role_arn      = module.lambda_iam[each.key].arn

  providers = {
    aws = aws
  }
}

module "lambda_us" {
  source   = "./modules/lambda"
  for_each = local.functions

  function_name = local.function_names[each.key]
  runtime       = each.value.runtime
  handler       = each.value.handler
  role_arn      = module.lambda_iam[each.key].arn

  providers = {
    aws = aws.us
  }
}
