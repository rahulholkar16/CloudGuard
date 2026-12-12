output "function_name" {
  description = "Lambda function name"
  value       = aws_lambda_function.this.function_name
}

output "function_arn" {
  description = "Lambda function ARN"
  value       = aws_lambda_function.this.arn
}

output "invoke_arn" {
  description = "Lambda invocation ARN"
  value       = aws_lambda_function.this.invoke_arn
}

output "log_group_name" {
  description = "Lambda CloudWatch log group"
  value       = aws_cloudwatch_log_group.this.name
}

output "zip_path" {
  description = "Generated deployment ZIP path"
  value       = data.archive_file.lambda_zip.output_path
}

output "source_code_hash" {
  description = "SHA-256 hash of deployment package"
  value       = data.archive_file.lambda_zip.output_base64sha256
}
