variable "role_name" {
  type        = string
  description = "Name of IAM role"
}

variable "service_principal" {
  type        = string
  description = "AWS service allowed to assume role"
}

variable "managed_policy_arns" {
  type    = set(string)
  default = []
}

variable "inline_policies" {
  type    = map(string)
  default = {}
}

variable "tags" {
  type    = map(string)
  default = {}
}

variable "trust_conditions" {
  description = "Additional IAM trust policy conditions"
  type        = map(map(string))
  default     = {}
}