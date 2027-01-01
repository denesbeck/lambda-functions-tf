variable "timezone" {
  type        = string
  description = "Timezone for the scheduler."
}

variable "scheduler_role_arn" {
  type        = string
  description = "ARN of the scheduler's IAM role."
}

variable "layer_cleanup_role_arn" {
  type        = string
  description = "ARN of the layer cleanup Lambda's IAM role."
}

variable "layer_cleanup_function_name" {
  type        = string
  description = "Name of the layer cleanup function the scheduler may invoke."
}

variable "managed_layer_names" {
  type        = list(string)
  description = "Lambda layers the cleanup function is allowed to prune, passed to it as an allowlist."
}

variable "artifact_retention_days" {
  type        = number
  description = "Days a function or layer zip is kept in S3 before expiry."
}

variable "noncurrent_version_retention_days" {
  type        = number
  description = "Days a noncurrent object version is kept before expiry."
}
