resource "aws_scheduler_schedule" "this" {
  # checkov:skip=CKV_AWS_297:EventBridge Scheduler uses default AWS-owned encryption for development.
  
  name       = var.schedule_name
  group_name = var.group_name

  schedule_expression = var.schedule_expression

  state = var.enabled ? "ENABLED" : "DISABLED"

  flexible_time_window {
    mode = "OFF"
  }

  target {
    arn      = var.target_arn
    role_arn = var.role_arn
    input    = var.input

    retry_policy {
      maximum_retry_attempts       = var.maximum_retry_attempts
      maximum_event_age_in_seconds = var.maximum_event_age
    }
  }
}
