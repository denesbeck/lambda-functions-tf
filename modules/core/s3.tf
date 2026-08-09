resource "random_string" "random" {
  length  = 16
  upper   = false
  lower   = true
  numeric = true
  special = false
}

resource "aws_s3_bucket" "s3_lambda_functions" {
  bucket        = "lambda-functions-${random_string.random.id}"
  force_destroy = true

  tags = {
    "platform" = "lambda-functions"
  }
}

resource "aws_s3_bucket" "s3_lambda_layers" {
  bucket        = "lambda-layers-${random_string.random.id}"
  force_destroy = true

  tags = {
    "platform" = "lambda-functions"
  }
}

resource "aws_s3_bucket" "s3_lambda_hashes" {
  bucket        = "lambda-hashes-${random_string.random.id}"
  force_destroy = true

  tags = {
    "platform" = "lambda-functions"
  }
}

locals {
  buckets = {
    functions = aws_s3_bucket.s3_lambda_functions.id
    layers    = aws_s3_bucket.s3_lambda_layers.id
    hashes    = aws_s3_bucket.s3_lambda_hashes.id
  }

  bucket_arns = {
    functions = aws_s3_bucket.s3_lambda_functions.arn
    layers    = aws_s3_bucket.s3_lambda_layers.arn
    hashes    = aws_s3_bucket.s3_lambda_hashes.arn
  }
}

resource "aws_s3_bucket_public_access_block" "this" {
  for_each = local.buckets
  bucket   = each.value

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_versioning" "this" {
  for_each = local.buckets
  bucket   = each.value

  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "this" {
  for_each = local.buckets
  bucket   = each.value

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
    bucket_key_enabled = true
  }
}

resource "aws_s3_bucket_policy" "deny_insecure_transport" {
  for_each = local.bucket_arns
  bucket   = local.buckets[each.key]

  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [{
      Sid       = "DenyInsecureTransport",
      Effect    = "Deny",
      Principal = "*",
      Action    = "s3:*",
      Resource = [
        each.value,
        "${each.value}/*",
      ],
      Condition = {
        Bool = {
          "aws:SecureTransport" = "false"
        }
      }
    }]
  })

  depends_on = [aws_s3_bucket_public_access_block.this]
}
