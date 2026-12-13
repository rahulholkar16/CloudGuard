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
  # checkov:skip=CKV_AWS_338:Development environment uses 7-day retention for cost control.
  # checkov:skip=CKV_AWS_158:CloudWatch Logs uses default server-side encryption without a customer-managed KMS key.


  name              = "/aws/lambda/${var.function_name}"
  retention_in_days = var.log_retention_days
  tags              = var.tags
}


resource "aws_lambda_function" "this" {
  # checkov:skip=CKV_AWS_117:CloudGuard accesses AWS service APIs and does not require private VPC connectivity.
  # checkov:skip=CKV_AWS_272:Development deployment packages are validated through the trusted CI pipeline; AWS Signer integration is deferred.
  # checkov:skip=CKV_AWS_173:Lambda environment variables use default AWS-managed encryption.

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

  dead_letter_config {
    target_arn = var.dead_letter_target_arn
  }

  tracing_config {
    mode = "Active"
  }

  tags = var.tags
}

