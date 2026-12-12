variable "dashboard_name" {
  description = "Name of the CloudWatch dashboard"
  type        = string
}

variable "aws_region" {
  description = "Region containing monitored resources"
  type        = string
}

variable "metric_namespace" {
  description = "CloudWatch custom metrics namespace"
  type        = string
}

variable "widgets" {
  description = "Dashboard widget configurations"

  type = list(object({
    title        = string
    metric_names = list(string)
    view         = string
    statistic    = string
    period       = number
  }))
}

variable "sns_topic_arn" {
  description = "SNS topic for alarm notifications"
  type        = string
}

variable "alarms" {
  description = "CloudWatch alarm configurations"

  type = map(object({
    description        = string
    namespace          = string
    metric_name        = string
    statistic          = string
    period             = number
    threshold          = number
    evaluation_periods = optional(number, 1)
    comparison_operator = optional(
      string,
      "GreaterThanOrEqualToThreshold"
    )
    treat_missing_data = optional(
      string,
      "notBreaching"
    )
    dimensions = optional(map(string), {})
  }))

  default = {}
}

variable "tags" {
  description = "CloudWatch resource tags"
  type        = map(string)
  default     = {}
}
