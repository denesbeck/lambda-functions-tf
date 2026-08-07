# INFO: copy these into the matching GitHub Environment after an apply.
output "github_env_vars_eu_central_1" {
  description = "GitHub Environment variables for the eu-central-1 environment"
  value       = module.core_eu.s3_bucket_names
}

output "github_env_vars_us_east_1" {
  description = "GitHub Environment variables for the us-east-1 environment"
  value       = module.core_us.s3_bucket_names
}

output "github_actions_role_arn" {
  description = "Role assumed by the deploy workflow via OIDC"
  value       = module.iam.github_actions_role_arn
}
