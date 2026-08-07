output "s3_bucket_names" {
  description = "Bucket names to set as GitHub Environment variables"
  value = {
    FUNCTIONS_S3_BUCKET = aws_s3_bucket.s3_lambda_functions.id
    LAYERS_S3_BUCKET    = aws_s3_bucket.s3_lambda_layers.id
    HASHES_S3_BUCKET    = aws_s3_bucket.s3_lambda_hashes.id
  }
}

output "s3_resources" {
  value = [
    aws_s3_bucket.s3_lambda_functions.arn,
    "${aws_s3_bucket.s3_lambda_functions.arn}/*",
    aws_s3_bucket.s3_lambda_layers.arn,
    "${aws_s3_bucket.s3_lambda_layers.arn}/*",
    aws_s3_bucket.s3_lambda_hashes.arn,
    "${aws_s3_bucket.s3_lambda_hashes.arn}/*",
  ]
}
