output "dashboard_name" {
  description = "CloudWatch dashboard name"
  value       = aws_cloudwatch_dashboard.this.dashboard_name
}

output "dashboard_arn" {
  description = "CloudWatch dashboard ARN"
  value       = aws_cloudwatch_dashboard.this.dashboard_arn
}

output "alarm_names" {
  description = "Created CloudWatch alarm names"

  value = {
    for key, alarm in aws_cloudwatch_metric_alarm.this :
    key => alarm.alarm_name
  }
}

output "alarm_arns" {
  description = "Created CloudWatch alarm ARNs"

  value = {
    for key, alarm in aws_cloudwatch_metric_alarm.this :
    key => alarm.arn
  }
}
