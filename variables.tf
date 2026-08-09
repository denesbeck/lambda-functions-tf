variable "lambda_functions_repo" {
  type        = string
  default     = "denesbeck/lambda-functions"
  description = "GitHub repository for the Lambda functions in the format `owner/repo`"
}

variable "deploy_environments" {
  type        = list(string)
  default     = ["us-east-1", "eu-central-1"]
  description = "GitHub Environments permitted to assume the deploy role, matching the deploy workflow matrix."
}

variable "timezone_eu" {
  type        = string
  default     = "Europe/Paris"
  description = "Timezone EU"
}

variable "timezone_us" {
  type        = string
  default     = "America/New_York"
  description = "Timezone US"
}

variable "layer_cleanup_function_name" {
  type        = string
  default     = "LambdaLayerCleanup"
  description = "Name of the layer cleanup function the scheduler may invoke."
}
