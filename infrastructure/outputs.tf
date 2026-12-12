output "lambda_role_name" {
  value = module.lambda_iam.role_name
}

output "lambda_role_arn" {
  value = module.lambda_iam.role_arn
}

output "account_id" {
  value = local.account_id
}

output "project_prefix" {
  value = local.name_prefix
}

output "incidents_table_name" {
  value = module.incidents_table.table_name
}

output "incidents_table_arn" {
  value = module.incidents_table.table_arn
}

output "audit_table_name" {
  value = module.audit_table.table_name
}

output "audit_table_arn" {
  value = module.audit_table.table_arn
}

output "sns_topic_arn" {
  description = "CloudGuard SNS topic ARN"
  value       = module.alerts.topic_arn
}

output "sns_topic_name" {
  description = "CloudGuard SNS topic name"
  value       = module.alerts.topic_name
}

output "lambda_function_name" {
  value = module.cloudguard_lambda.function_name
}

output "lambda_function_arn" {
  value = module.cloudguard_lambda.function_arn
}

output "lambda_log_group" {
  value = module.cloudguard_lambda.log_group_name
}

output "lambda_zip_path" {
  value = module.cloudguard_lambda.zip_path
}

output "lambda_source_code_hash" {
  value = module.cloudguard_lambda.source_code_hash
}

output "scheduler_name" {
  value = module.cloudguard_scheduler.schedule_name
}

output "scheduler_arn" {
  value = module.cloudguard_scheduler.schedule_arn
}

output "scheduler_state" {
  value = module.cloudguard_scheduler.schedule_state
}

output "scheduler_group_name" {
  value = aws_scheduler_schedule_group.cloudguard.name
}

output "scheduler_role_arn" {
  value = module.scheduler_iam.role_arn
}


output "cloudwatch_dashboard_name" {
  value = module.cloudguard_cloudwatch.dashboard_name
}

output "cloudwatch_dashboard_arn" {
  value = module.cloudguard_cloudwatch.dashboard_arn
}

output "cloudwatch_alarm_names" {
  value = module.cloudguard_cloudwatch.alarm_names
}

output "cloudwatch_alarm_arns" {
  value = module.cloudguard_cloudwatch.alarm_arns
}

output "cloudwatch_dashboard_url" {
  value = "https://${var.aws_region}.console.aws.amazon.com/cloudwatch/home?region=${var.aws_region}#dashboards:name=${module.cloudguard_cloudwatch.dashboard_name}"
}
