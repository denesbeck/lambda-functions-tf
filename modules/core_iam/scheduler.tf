resource "aws_iam_role" "scheduler" {
  name                 = "SchedulerRole"
  path                 = var.role_path
  permissions_boundary = var.permissions_boundary_arn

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
      Resource = flatten([
        for region in var.regions : [
          "arn:aws:lambda:${region}:${data.aws_caller_identity.current.account_id}:function:${var.layer_cleanup_function_name}",
          "arn:aws:lambda:${region}:${data.aws_caller_identity.current.account_id}:function:${var.layer_cleanup_function_name}:*",
        ]
      ])
    }]
  })
}
