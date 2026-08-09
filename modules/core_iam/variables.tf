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
  description = "Name of the layer cleanup function the scheduler may invoke."
}

variable "managed_layer_names" {
  type        = list(string)
  default     = []
  description = "Lambda layers this platform owns. The deploy role may publish only these, and the cleanup function may delete versions of only these. The account holds layers belonging to other projects, so an empty list grants no layer access at all."
}
