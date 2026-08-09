locals {
  function_name = "LF${var.function_name}"
}

resource "aws_lambda_function" "this" {
  function_name = local.function_name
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

  tags = {
    "platform" = "lambda-functions"
  }
}

resource "aws_cloudwatch_log_group" "this" {
  name              = "/aws/lambda/${local.function_name}"
  retention_in_days = var.log_retention_days

  tags = {
    "platform" = "lambda-functions"
  }
}
