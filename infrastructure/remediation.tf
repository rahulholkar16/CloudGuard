locals {

  remediation_bucket_arns = [
    for bucket in var.remediation_allowed_buckets :
    "arn:${local.partition}:s3:::${bucket}"
  ]

  remediation_security_group_arns = [
    for sg_id in var.remediation_allowed_security_groups :
    "arn:${local.partition}:ec2:${var.aws_region}:${local.account_id}:security-group/${sg_id}"
  ]

}


locals {

  s3_remediation_statements = [
    for arns in [local.remediation_bucket_arns] : {

      Sid    = "RestrictedS3Remediation"
      Effect = "Allow"

      Action = [
        "s3:PutBucketPublicAccessBlock"
      ]

      Resource = arns

      Condition = {
        StringEquals = {
          "s3:ResourceAccount" = local.account_id
        }
      }

    } if length(arns) > 0
  ]

  sg_remediation_statements = [
    for arns in [local.remediation_security_group_arns] : {

      Sid    = "RestrictedSecurityGroupRemediation"
      Effect = "Allow"

      Action = [
        "ec2:RevokeSecurityGroupIngress"
      ]

      Resource = arns

      Condition = {
        StringEquals = {
          "aws:ResourceTag/CloudGuard:AutoRemediate" = "true"
        }
      }

    } if length(arns) > 0
  ]

  remediation_statements = concat(
    local.s3_remediation_statements,
    local.sg_remediation_statements
  )

}

