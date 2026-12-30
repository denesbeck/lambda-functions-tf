resource "aws_lambda_function" "this" {
  function_name = var.function_name
  description   = var.description
  role          = var.role_arn
  handler       = var.handler
  runtime       = var.runtime
  filename      = "${path.root}/PLACEHOLDER.zip"
  memory_size   = var.memory_size
  timeout       = var.timeout
  publish       = true

  dynamic "environment" {
    for_each = length(var.environment) > 0 ? [1] : []
    content {
      variables = var.environment
    }
  }

  depends_on = [aws_cloudwatch_log_group.this]

  lifecycle {
    ignore_changes = [
      filename,
      source_code_hash,
      layers
    ]
  }
}

# INFO: Terraform owns the alias's existence so the schedule has a stable target
# on a clean apply. The deploy pipeline owns which version it points at.
resource "aws_lambda_alias" "prod" {
  name             = "prod"
  function_name    = aws_lambda_function.this.function_name
  function_version = aws_lambda_function.this.version

  lifecycle {
    ignore_changes = [function_version]
  }
}

resource "aws_cloudwatch_log_group" "this" {
  name              = "/aws/lambda/${var.function_name}"
  retention_in_days = var.log_retention_days
}
