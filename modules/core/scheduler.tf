resource "aws_scheduler_schedule" "lambda_layer_cleanup" {
  name        = "LambdaLayerCleanup"
  description = "Delete old versions of Lambda Layers"
  group_name  = "default"
  flexible_time_window {
    mode = "OFF"
  }
  schedule_expression_timezone = var.timezone
  schedule_expression          = "cron(0 0 1 * ? *)"

  target {
    # INFO: the prod alias, so the schedule runs released code — $LATEST is
    # rewritten by every branch deploy. The alias is created by the deploy
    # pipeline, not Terraform.
    arn      = "${module.lambda.arn}:prod"
    role_arn = var.scheduler_role_arn
    retry_policy {
      maximum_event_age_in_seconds = 1800
      maximum_retry_attempts       = 3
    }
  }
}
