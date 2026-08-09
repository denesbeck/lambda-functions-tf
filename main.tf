locals {
  functions = {
    lambda_1 = {
      function_name = "test1"
      runtime       = "nodejs24.x"
      handler       = "index.handler"
    }
    lambda_2 = {
      function_name = "test2"
      runtime       = "nodejs24.x"
      handler       = "index.handler"
    }
    lambda_3 = {
      function_name = "test3"
      runtime       = "nodejs24.x"
      handler       = "index.handler"
    }
  }

  function_names = {
    for k, f in local.functions : k => replace(title(f.function_name), "-", "")
  }

  managed_function_names = concat(
    values(local.function_names),
    [var.layer_cleanup_function_name],
  )
}

module "core_eu" {
  source = "./modules/core"

  timezone                    = var.timezone_eu
  scheduler_role_arn          = module.core_iam.scheduler_role_arn
  layer_cleanup_role_arn      = module.core_iam.layer_cleanup_role_arn
  layer_cleanup_function_name = var.layer_cleanup_function_name
  managed_layer_names         = var.managed_layer_names

  providers = {
    aws = aws
  }
}

module "core_us" {
  source = "./modules/core"

  timezone                    = var.timezone_us
  scheduler_role_arn          = module.core_iam.scheduler_role_arn
  layer_cleanup_role_arn      = module.core_iam.layer_cleanup_role_arn
  layer_cleanup_function_name = var.layer_cleanup_function_name
  managed_layer_names         = var.managed_layer_names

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
  deploy_environments         = var.deploy_environments
  s3_resources_eu             = module.core_eu.s3_resources
  s3_resources_us             = module.core_us.s3_resources
}

module "lambda_iam" {
  source   = "./modules/lambda_iam"
  for_each = local.functions

  role_name = "${local.function_names[each.key]}Role"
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
