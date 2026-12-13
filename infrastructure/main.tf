module "incidents_table" {
  source        = "./modules/dynamodb"
  table_name    = "${local.name_prefix}-incidents"
  hash_key      = "issue_id"
  hash_key_type = "S"

  deletion_protection = false

  tags = merge(local.common_tags, {
    Purpose = "IncidentManagement"
  })
}

module "audit_table" {
  source        = "./modules/dynamodb"
  table_name    = "${local.name_prefix}-audit"
  hash_key      = "audit_id"
  hash_key_type = "S"

  deletion_protection = false

  tags = merge(local.common_tags, {
    Purpose = "RemediationAudit"
  })
}

module "alerts" {
  source       = "./modules/sns"
  topic_name   = "${local.name_prefix}-alerts"
  display_name = "CloudGuard Alerts"

  email_subscribers = var.alert_emails

  tags = merge(local.common_tags, {
    Purpose = "SecurityNotifications"
  })
}


module "cloudguard_lambda" {
  source                         = "./modules/lambda"
  function_name                  = "${local.name_prefix}-monitor"
  role_arn                       = module.lambda_iam.role_arn
  source_dir                     = abspath("${path.root}/../src")
  runtime                        = "python3.12"
  handler                        = "lambda_function.lambda_handler"
  memory_size                    = 256
  timeout                        = 60
  log_retention_days             = 7
  reserved_concurrent_executions = -1
  dead_letter_target_arn         = module.alerts.topic_arn

  zip_output_path = abspath(
    "${path.root}/build/${local.name_prefix}-monitor.zip"
  )

  environment_variables = {
    SNS_TOPIC_ARN    = module.alerts.topic_arn
    DYNAMODB_TABLE   = module.incidents_table.table_name
    AUDIT_TABLE      = module.audit_table.table_name
    REMEDIATION_MODE = var.remediation_mode
    METRIC_NAMESPACE = local.metric_namespace
  }

  tags = merge(local.common_tags, {
    Purpose = "ResourceMonitoring"
  })

  depends_on = [
    module.lambda_iam
  ]
}

resource "aws_scheduler_schedule_group" "cloudguard" {
  name = "${local.name_prefix}-schedules"

  tags = local.common_tags
}


module "cloudguard_scheduler" {
  source              = "./modules/scheduler"
  schedule_name       = "${local.name_prefix}-schedule"
  group_name          = aws_scheduler_schedule_group.cloudguard.name
  schedule_expression = var.schedule_expression
  enabled             = var.scheduler_enabled
  target_arn          = module.cloudguard_lambda.function_arn
  role_arn            = module.scheduler_iam.role_arn

  input = jsonencode({
    source      = "eventbridge-scheduler"
    project     = var.project_name
    environment = var.environment
  })

  maximum_retry_attempts = 1
  maximum_event_age      = 300

  depends_on = [
    module.scheduler_iam
  ]
}
