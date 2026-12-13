resource "aws_sns_topic" "this" {
  # checkov:skip=CKV_AWS_26:Development topic contains non-secret operational alerts.
  
  name         = var.topic_name
  display_name = var.display_name
  fifo_topic   = false

  tags = var.tags
}


resource "aws_sns_topic_subscription" "email" {
  for_each = var.email_subscribers

  topic_arn = aws_sns_topic.this.arn
  protocol  = "email"
  endpoint  = each.value
}
