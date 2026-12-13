variable "function_name" {
  description = "Name of the Lambda function"
  type        = string
}

variable "role_arn" {
  description = "Lambda execution role ARN"
  type        = string
}

variable "source_dir" {
  description = "Directory containing Lambda source code"
  type        = string
}

variable "zip_output_path" {
  description = "Path of generated ZIP deployment package"
  type        = string
}

variable "runtime" {
  description = "Lambda runtime"
  type        = string
  default     = "python3.12"
}

variable "handler" {
  description = "Lambda function handler"
  type        = string
  default     = "lambda_function.lambda_handler"
}

variable "memory_size" {
  description = "Lambda memory in MB"
  type        = number
  default     = 256
}

variable "timeout" {
  description = "Lambda timeout in seconds"
  type        = number
  default     = 60
}

variable "environment_variables" {
  description = "Lambda environment variables"
  type        = map(string)
  default     = {}
}

variable "log_retention_days" {
  description = "CloudWatch log retention period"
  type        = number
  default     = 7
}

variable "reserved_concurrent_executions" {
  description = "Maximum reserved Lambda concurrency"
  type        = number
  default     = -1
}

variable "tags" {
  description = "Resource tags"
  type        = map(string)
  default     = {}
}

variable "dead_letter_target_arn" {
  description = "ARN of the dead letter destination"
  type        = string
}
