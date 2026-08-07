variable "lambda_functions_repo" {
  type        = string
  default     = "denesbeck/lambda-functions"
  description = "GitHub repository for the Lambda functions in the format `owner/repo`"
}

variable "managed_function_names" {
  type        = list(string)
  default     = ["LambdaLayerCleanup"]
  description = "Lambda functions the GitHub Actions deploy role may update. Adding a function to the lambda-functions repo requires adding its name here."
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
