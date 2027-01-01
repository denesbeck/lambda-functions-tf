resource "aws_scheduler_schedule_group" "this" {
  name = "lambda-functions"
}

resource "aws_scheduler_schedule" "lambda_layer_cleanup" {
  name        = "LambdaLayerCleanup"
  description = "Delete old versions of Lambda Layers"
  group_name  = aws_scheduler_schedule_group.this.name

  flexible_time_window {
    mode = "OFF"
  }

  schedule_expression_timezone = var.timezone
  schedule_expression          = "cron(0 0 1 * ? *)"

  target {
    arn      = module.lambda.prod_alias_arn
    role_arn = var.scheduler_role_arn

    retry_policy {
      maximum_event_age_in_seconds = 1800
      maximum_retry_attempts       = 3
    }
  }
}
