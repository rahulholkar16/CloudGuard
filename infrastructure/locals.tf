locals {
  name_prefix = "${var.project_name}-${var.environment}"

  account_id = data.aws_caller_identity.current.account_id
  partition  = data.aws_partition.current.partition

  common_tags = {
    Project     = var.project_name
    Environment = var.environment
    ManagedBy   = "Terraform"
  }

  metric_namespace = "CloudGuard/${var.environment}"

  lambda_policiy = {
    # Resource Monitoring
    ResourceMonitoring = jsonencode({
      "Version" : "2012-10-17",
      "Statement" : [
        {
          "Sid" : "Statement1",
          "Effect" : "Allow",
          "Action" : [
            "ec2:DescribeInstances",
            "ec2:DescribeVolumes",
            "ec2:DescribeSecurityGroups",
            "ec2:DescribeSecurityGroupRules"
          ],
          "Resource" : "*"
        },
        {
          "Sid" : "Statement2",
          "Effect" : "Allow",
          "Action" : [
            "s3:ListAllMyBuckets"
          ],
          "Resource" : "*"
        },
        {
          "Sid" : "Statement3",
          "Effect" : "Allow",
          "Action" : [
            "s3:GetBucketPublicAccessBlock",
            "s3:GetBucketPolicyStatus",
            "s3:GetBucketLocation",
            "s3:GetBucketTagging"
          ],
          "Resource" : "arn:${local.partition}:s3:::*"
        }
      ]
    })

    # SNS notification
    NotificationManagement = jsonencode({
      "Version" = "2012-10-17"

      "Statement" = [
        {
          "Effect" = "Allow"

          "Action" = [
            "sns:Publish"
          ]

          "Resource" = module.alerts.topic_arn
        }
      ]
    })

    # Incident Mangement
    IncidentManagement = jsonencode({
      Version = "2012-10-17"

      Statement = [
        {
          Effect = "Allow"

          Action = [
            "dynamodb:GetItem",
            "dynamodb:PutItem",
            "dynamodb:UpdateItem",
            "dynamodb:Scan"
          ]

          Resource = module.incidents_table.table_arn
        }
      ]
    })

    # Audit
    AuditManagement = jsonencode({
      Version = "2012-10-17"

      Statement = [
        {
          Effect = "Allow"

          Action = [
            "dynamodb:PutItem"
          ]

          Resource = module.audit_table.table_arn
        }
      ]
    })

    # CloudWatch
    CloudWatchMetrics = jsonencode({
      Version = "2012-10-17"

      Statement = [
        {
          Effect = "Allow"

          Action = [
            "cloudwatch:PutMetricData"
          ]

          Resource = "*"

          Condition = {
            StringEquals = {
              "cloudwatch:namespace" = local.metric_namespace
            }
          }
        }
      ]
    })
  }
}