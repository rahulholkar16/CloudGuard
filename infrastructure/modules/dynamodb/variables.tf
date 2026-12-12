variable "table_name" {
  description = "Name of the DynamoDB table"
  type        = string
}

variable "hash_key" {
  description = "Partition key of the table"
  type        = string
}

variable "hash_key_type" {
  description = "Data type of the partition key"
  type        = string
  default     = "S"

  validation {
    condition     = contains(["S", "N", "B"], var.hash_key_type)
    error_message = "Key type must be S, N or B."
  }
}

variable "deletion_protection" {
  description = "Protect table from accidental deletion"
  type        = bool
  default     = false
}

variable "tags" {
  description = "Tags for the DynamoDB table"
  type        = map(string)
  default     = {}
}