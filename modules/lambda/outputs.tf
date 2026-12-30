output "prod_alias_arn" {
  value       = aws_lambda_alias.prod.arn
  description = "ARN of the prod alias, the stable invocation target for schedules"
}
