variable "topic_name" {
  description = "Name of the SNS topic"
  type        = string
}

variable "display_name" {
  description = "Display name of the SNS topic"
  type        = string
  default     = "CloudGuard"
}

variable "email_subscribers" {
  description = "Email addresses receiving notifications"
  type        = set(string)
  default     = []
}

variable "tags" {
  description = "Tags for the SNS topic"
  type        = map(string)
  default     = {}
}