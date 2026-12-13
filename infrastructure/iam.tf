module "lambda_iam" {
    source              = "./modules/iam"
    role_name           = "${local.name_prefix}-lambda-role"
    service_principal   = "lambda.amazonaws.com"
    managed_policy_arns = [
        "arn:${local.partition}:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole",
        "arn:${local.partition}:iam::aws:policy/AWSXRayDaemonWriteAccess"
    ]
    inline_policies = merge(
        local.lambda_policiy,
        {
            for name, policy in {
                RestrictedRemediation = jsonencode({
                Version   = "2012-10-17"
                Statement = local.remediation_statements
                })
            } : name => policy

            if(
                var.remediation_mode == "AUTO_REMEDIATE" &&
                length(local.remediation_statements) > 0
            )
        }
    )

    tags = local.common_tags
}


module "scheduler_iam" {
    source = "./modules/iam"

    role_name = "${local.name_prefix}-scheduler-role"

    service_principal = "scheduler.amazonaws.com"

    trust_conditions = {
        StringEquals = {
            "aws:SourceAccount" = local.account_id
        }

        ArnEquals = {
            "aws:SourceArn" = aws_scheduler_schedule_group.cloudguard.arn
        }
    }

    inline_policies = {
        LambdaInvocation = jsonencode({
            Version = "2012-10-17"

            Statement = [
                {
                    Effect = "Allow"

                    Action = [
                        "lambda:InvokeFunction"
                    ]

                    Resource = module.cloudguard_lambda.function_arn
                }
            ]
        })
    }

    tags = local.common_tags
}
