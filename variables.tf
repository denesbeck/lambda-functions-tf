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

variable "managed_layer_names" {
  type        = list(string)
  default     = []
  description = "Lambda layers this platform owns. Add an entry when a layer is onboarded, otherwise publishing and version pruning are denied for it."
}

variable "layer_cleanup_function_name" {
  type        = string
  default     = "LambdaLayerCleanup"
  description = "Name of the layer cleanup function the scheduler may invoke."
}
