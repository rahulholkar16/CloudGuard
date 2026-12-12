
resource "aws_iam_role" "this" {
  name = var.role_name

  assume_role_policy = jsonencode({
    Version = "2012-10-17"

    Statement = [merge(
      {
        Effect = "Allow"

        Principal = {
          Service = var.service_principal
        }

        Action = "sts:AssumeRole"
      },
      {
        for key, value in {
          Condition = var.trust_conditions
        } : key => value
        if length(var.trust_conditions) > 0
      }
    )]
  })

  tags = var.tags
}


resource "aws_iam_role_policy_attachment" "managed" {
  for_each = var.managed_policy_arns

  role       = aws_iam_role.this.name
  policy_arn = each.value
}

resource "aws_iam_role_policy" "inline" {
  for_each = var.inline_policies

  name   = each.key
  role   = aws_iam_role.this.name
  policy = each.value
}
