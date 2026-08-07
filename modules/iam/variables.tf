variable "lambda_functions_repo" {
  type        = string
  description = "GitHub repository allowed to assume the deploy role, as `owner/repo`"
}

variable "s3_resources_eu" {
  type        = list(string)
  description = "S3 bucket and object ARNs in eu-central-1 the deploy role may access"
}

variable "s3_resources_us" {
  type        = list(string)
  description = "S3 bucket and object ARNs in us-east-1 the deploy role may access"
}

variable "managed_function_names" {
  type        = list(string)
  description = "Lambda functions the deploy role may update. Add an entry when a new function is onboarded, otherwise its deploy will be denied."
}

variable "deploy_environments" {
  type        = list(string)
  description = "GitHub Environments permitted to assume the deploy role. Must match the environment names used by the deploy workflow matrix."
}

variable "layer_cleanup_function_name" {
  type        = string
  default     = "LambdaLayerCleanup"
  description = "Name of the layer cleanup function the scheduler may invoke. Must match `function_name` in modules/core/lambda.tf."
}
