data "aws_iam_openid_connect_provider" "github" {
  url = "https://token.actions.githubusercontent.com"
}

locals {
  # INFO: deploy_environments doubles as the region list — same function name in every matrix region.
  managed_function_arns = [
    for pair in setproduct(var.deploy_environments, var.managed_function_names) :
    "arn:aws:lambda:${pair[0]}:${data.aws_caller_identity.current.account_id}:function:${pair[1]}"
  ]

  # INFO: PublishLayerVersion acts on the layer ARN, Get/Delete/ListLayerVersions on the
  # versioned ARN — both forms are required.
  managed_layer_arns = flatten([
    for pair in setproduct(var.deploy_environments, var.managed_layer_names) : [
      "arn:aws:lambda:${pair[0]}:${data.aws_caller_identity.current.account_id}:layer:${pair[1]}",
      "arn:aws:lambda:${pair[0]}:${data.aws_caller_identity.current.account_id}:layer:${pair[1]}:*",
    ]
  ])

  github_oidc_subjects = [
    for env in var.deploy_environments :
    "repo:${var.lambda_functions_repo}:environment:${env}"
  ]
}

resource "aws_iam_role" "github_actions" {
  name = "GitHubActionsDeployRole"

  assume_role_policy = jsonencode({
    Version = "2012-10-17",
    Statement = [{
      Effect = "Allow",
      Principal = {
        Federated = data.aws_iam_openid_connect_provider.github.arn
      },
      Action = "sts:AssumeRoleWithWebIdentity",
      Condition = {
        StringEquals = {
          "token.actions.githubusercontent.com:aud" = "sts.amazonaws.com"
          "token.actions.githubusercontent.com:sub" = local.github_oidc_subjects
        }
      }
    }]
  })

  tags = {
    "platform" = "lambda-functions"
  }
}

resource "aws_iam_role_policy" "lambda_deploy_policy" {
  name = "LambdaDeployPolicy"
  role = aws_iam_role.github_actions.id

  policy = jsonencode({
    Version = "2012-10-17",
    Statement = concat(
      [
        {
          Sid    = "AllowS3Access",
          Effect = "Allow",
          Action = [
            "s3:GetObject",
            "s3:PutObject",
            "s3:ListBucket"
          ],
          Resource = flatten([
            var.s3_resources_eu,
            var.s3_resources_us
          ])
        },
        {
          Sid    = "AllowLambdaManagement",
          Effect = "Allow",
          Action = [
            "lambda:UpdateFunctionCode",
            "lambda:UpdateFunctionConfiguration",
            "lambda:PublishVersion",
            "lambda:CreateAlias",
            "lambda:UpdateAlias",
            "lambda:GetFunction",
            "lambda:GetFunctionConfiguration"
          ],
          Resource = local.managed_function_arns
        }
      ],
      length(local.managed_layer_arns) > 0 ? [{
        Sid    = "AllowLayerManagement",
        Effect = "Allow",
        Action = [
          "lambda:PublishLayerVersion",
          "lambda:GetLayerVersion"
        ],
        Resource = local.managed_layer_arns
      }] : []
    )
  })
}
