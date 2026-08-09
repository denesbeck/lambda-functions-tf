resource "aws_iam_role" "scheduler" {
  name = "LFSchedulerRole"

  assume_role_policy = jsonencode({
    Version = "2012-10-17",
    Statement = [{
      Action = "sts:AssumeRole",
      Effect = "Allow",
      Principal = {
        Service = "scheduler.amazonaws.com"
      }
    }]
  })

  tags = {
    "application" = "lambda-functions"
  }
}

resource "aws_iam_role_policy" "scheduler_invoke_layer_cleanup" {
  name = "SchedulerInvokeLayerCleanupPolicy"
  role = aws_iam_role.scheduler.id

  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [{
      Sid    = "AllowInvokeLayerCleanup",
      Effect = "Allow",
      Action = "lambda:InvokeFunction",
      Resource = [
        "arn:aws:lambda:*:${data.aws_caller_identity.current.account_id}:function:${var.layer_cleanup_function_name}",
        "arn:aws:lambda:*:${data.aws_caller_identity.current.account_id}:function:${var.layer_cleanup_function_name}:*",
      ]
    }]
  })
}
