variable "role_name" {
  type        = string
  description = "Name of the IAM role"
}

variable "role_path" {
  type        = string
  description = "IAM path for the role. The run role's permissions are scoped to this path."
}

variable "permissions_boundary_arn" {
  type        = string
  description = "ARN of the managed policy capping what this role can ever do, regardless of the policies attached to it."
}
