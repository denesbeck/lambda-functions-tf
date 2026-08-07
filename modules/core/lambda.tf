# INFO: Terraform owns role/timeout/memory; the pipeline owns code/handler/runtime/layers.
resource "aws_lambda_function" "lambda_layer_cleanup" {
  function_name = "LambdaLayerCleanup"
  role          = var.layer_cleanup_role_arn
  handler       = "PLACEHOLDER"
  runtime       = "python3.13"
  filename      = "PLACEHOLDER.zip"

  timeout     = 300
  memory_size = 256

  lifecycle {
    ignore_changes = [
      filename,
      source_code_hash,
      handler,
      runtime,
      layers,
    ]
  }
}
