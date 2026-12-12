
module "cloudguard_cloudwatch" {
  source           = "./modules/cloudwatch"
  dashboard_name   = "${local.name_prefix}-monitoring"
  aws_region       = var.aws_region
  metric_namespace = local.metric_namespace
  sns_topic_arn    = module.alerts.topic_arn

  widgets = [
    {
      title = "EC2 Instance Status"

      metric_names = [
        "EC2Running",
        "EC2Stopped"
      ]

      view      = "singleValue"
      statistic = "Maximum"
      period    = 900
    },

    {
      title = "Security Findings"

      metric_names = [
        "S3SecurityFindings",
        "SecurityGroupFindings"
      ]

      view      = "timeSeries"
      statistic = "Maximum"
      period    = 900
    },

    {
      title = "Unused EBS Volumes"

      metric_names = [
        "UnusedEBSVolumes"
      ]

      view      = "singleValue"
      statistic = "Maximum"
      period    = 900
    },

    {
      title = "Incident History"

      metric_names = [
        "NewIncidents",
        "ResolvedIncidents"
      ]

      view      = "timeSeries"
      statistic = "Sum"
      period    = 900
    },

    {
      title = "Auto-Remediation"

      metric_names = [
        "RemediationApplied",
        "RemediationFailed"
      ]

      view      = "timeSeries"
      statistic = "Sum"
      period    = 900
    },

    {
      title = "Monitoring Errors"

      metric_names = [
        "MonitoringErrors"
      ]

      view      = "timeSeries"
      statistic = "Sum"
      period    = 900
    }
  ]

  alarms = {
    lambda-failure = {
      description = "CloudGuard Lambda execution failed"

      namespace   = "AWS/Lambda"
      metric_name = "Errors"

      statistic = "Sum"
      period    = 900
      threshold = 1

      dimensions = {
        FunctionName = module.cloudguard_lambda.function_name
      }
    }

    monitoring-failure = {

      description = "CloudGuard monitoring encountered errors"

      namespace   = local.metric_namespace
      metric_name = "MonitoringErrors"

      statistic = "Sum"
      period    = 900
      threshold = 1
    }

    remediation-failure = {

      description = "CloudGuard remediation action failed"

      namespace   = local.metric_namespace
      metric_name = "RemediationFailed"

      statistic = "Sum"
      period    = 900
      threshold = 1
    }
  }

  tags = merge(local.common_tags, {
    Purpose = "InfrastructureObservability"
  })
}
