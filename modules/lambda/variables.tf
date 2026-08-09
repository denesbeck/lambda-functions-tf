variable "function_name" {
  type        = string
  description = "AWS Lambda function name"
}

variable "description" {
  type        = string
  default     = null
  description = "Function description"
}

variable "runtime" {
  type        = string
  description = "Lambda runtime, e.g. `python3.13` or `nodejs22.x`"
}

variable "handler" {
  type        = string
  description = "Function entry point, e.g. `lambda_function.handler`"
}

variable "timeout" {
  type        = number
  default     = 30
  description = "Execution timeout in seconds"
}

variable "memory_size" {
  type        = number
  default     = 256
  description = "Memory allocation in MB"
}

variable "environment" {
  type        = map(string)
  default     = {}
  description = "Environment variables passed to the function"
}

variable "log_retention_days" {
  type        = number
  default     = 30
  description = "CloudWatch log retention in days"
}

variable "role_arn" {
  type        = string
  description = "ARN of the Lambda IAM role"
}
