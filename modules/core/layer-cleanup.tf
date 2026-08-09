module "lambda" {
  source = "../lambda"

  function_name = var.layer_cleanup_function_name
  handler       = "lambda_function.cleanup_lambda_layer_versions"
  runtime       = "python3.13"
  timeout       = 300
  memory_size   = 256
  role_arn      = var.layer_cleanup_role_arn

  environment = {
    MANAGED_LAYER_NAMES = join(",", var.managed_layer_names)
  }
}
