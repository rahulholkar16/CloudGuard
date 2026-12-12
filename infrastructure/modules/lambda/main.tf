data "archive_file" "lambda_zip" {
  type        = "zip"
  source_dir  = var.source_dir
  output_path = var.zip_output_path

  excludes = [
    "**/__pycache__",
    "**/*.pyc",
    "**/.DS_Store"
  ]
}

resource "aws_cloudwatch_log_group" "this" {
  name              = "/aws/lambda/${var.function_name}"
  retention_in_days = var.log_retention_days
  tags              = var.tags
}


resource "aws_lambda_function" "this" {
  function_name                  = var.function_name
  role                           = var.role_arn
  runtime                        = var.runtime
  handler                        = var.handler
  filename                       = data.archive_file.lambda_zip.output_path
  source_code_hash               = data.archive_file.lambda_zip.output_base64sha256
  memory_size                    = var.memory_size
  timeout                        = var.timeout
  architectures                  = ["x86_64"]
  reserved_concurrent_executions = var.reserved_concurrent_executions

  environment {
    variables = var.environment_variables
  }

  logging_config {
    log_format = "Text"
    log_group  = aws_cloudwatch_log_group.this.name
  }

  tags = var.tags
}

