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
