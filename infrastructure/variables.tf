variable "aws_region" {
  description = "AWS deployment region"
  type        = string
  default     = "ap-south-1"
}

variable "project_name" {
  description = "Project name"
  type        = string
  default     = "cloudguard"
}

variable "environment" {
  description = "Deployment environment"
  type        = string
  default     = "dev"
}

variable "remediation_mode" {
  description = "CloudGuard operating mode"
  type        = string
  default     = "MONITOR"

  validation {
    condition = contains(
      ["MONITOR", "DRY_RUN", "AUTO_REMEDIATE"],
      var.remediation_mode
    )

    error_message = "Invalid remediation mode."
  }
}

variable "alert_emails" {
  description = "CloudGuard alert email recipients"
  type        = set(string)
  default     = []
}

variable "scheduler_enabled" {
  description = "Enable automatic CloudGuard monitoring"
  type        = bool
  default     = false
}

variable "schedule_expression" {
  description = "CloudGuard execution frequency"
  type        = string
  default     = "rate(15 minutes)"
}

variable "remediation_allowed_buckets" {
  description = "S3 buckets authorized for auto-remediation"
  type        = set(string)
  default     = []
}

variable "remediation_allowed_security_groups" {
  description = "Security groups authorized for auto-remediation"
  type        = set(string)
  default     = []
}
