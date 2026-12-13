resource "aws_dynamodb_table" "this" {
  # checkov:skip=CKV_AWS_119:Development tables use default AWS-owned encryption to avoid additional KMS charges.
  
  name         = var.table_name
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = var.hash_key

  attribute {
    name = var.hash_key
    type = var.hash_key_type
  }

  deletion_protection_enabled = var.deletion_protection

  point_in_time_recovery {
    enabled = true
  }

  tags = var.tags
}