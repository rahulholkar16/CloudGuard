variable "schedule_name" {
  description = "Name of the EventBridge schedule"
  type        = string
}

variable "group_name" {
  description = "EventBridge schedule group"
  type        = string
  default     = "default"
}

variable "schedule_expression" {
  description = "Rate or cron expression"
  type        = string
  default     = "rate(15 minutes)"
}

variable "enabled" {
  description = "Enable or disable the schedule"
  type        = bool
  default     = false
}

variable "target_arn" {
  description = "ARN of the target resource"
  type        = string
}

variable "role_arn" {
  description = "Scheduler execution role ARN"
  type        = string
}

variable "input" {
  description = "JSON payload passed to the target"
  type        = string
  default     = "{}"
}

variable "maximum_retry_attempts" {
  description = "Maximum delivery retry attempts"
  type        = number
  default     = 1
}

variable "maximum_event_age" {
  description = "Maximum event age in seconds"
  type        = number
  default     = 300
}
