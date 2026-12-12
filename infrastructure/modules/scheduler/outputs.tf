output "schedule_name" {
  description = "EventBridge schedule name"
  value       = aws_scheduler_schedule.this.name
}

output "schedule_arn" {
  description = "EventBridge schedule ARN"
  value       = aws_scheduler_schedule.this.arn
}

output "schedule_state" {
  description = "Current schedule state"
  value       = aws_scheduler_schedule.this.state
}
