resource "aws_iam_role" "lambda_layer_cleanup" {
  name                 = "${var.layer_cleanup_function_name}Role"
  path                 = var.role_path
  permissions_boundary = var.permissions_boundary_arn

  assume_role_policy = jsonencode({
    Version = "2012-10-17",
    Statement = [{
      Action = "sts:AssumeRole",
      Effect = "Allow",
      Principal = {
        Service = "lambda.amazonaws.com"
      }
    }]
  })
}

resource "aws_iam_role_policy_attachment" "lambda_layer_cleanup_basic_exec_policy" {
  # id, not name: replacing the role must also recreate this attachment.
  role       = aws_iam_role.lambda_layer_cleanup.id
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole"
}

resource "aws_iam_role_policy" "lambda_layer_policy" {
  count = length(local.managed_layer_arns) > 0 ? 1 : 0

  name = "LambdaLayerPolicy"
  role = aws_iam_role.lambda_layer_cleanup.id

  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Sid    = "PruneManagedLayerVersions",
        Effect = "Allow",
        Action = [
          "lambda:DeleteLayerVersion",
          "lambda:ListLayerVersions"
        ],
        Resource = local.managed_layer_arns
      },
      {
        Sid      = "DiscoverLayerVersionsInUse",
        Effect   = "Allow",
        Action   = "lambda:ListFunctions",
        Resource = "*"
      }
    ]
  })
}
