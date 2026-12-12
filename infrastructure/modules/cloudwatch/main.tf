resource "aws_cloudwatch_dashboard" "this" {
  dashboard_name = var.dashboard_name

  dashboard_body = jsonencode({
    start          = "-PT3H"
    periodOverride = "inherit"

    widgets = [for index, widget in var.widgets : {
      type = "metric"

      x = (index % 2) * 12
      y = floor(index / 2) * 6

      width  = 12
      height = 6

      properties = {
        title = widget.title

        metrics = [
          for metric in widget.metric_names : [
            var.metric_namespace,
            metric
          ]
        ]

        view    = widget.view
        stat    = widget.statistic
        period  = widget.period
        region  = var.aws_region
        stacked = false
      }
    }]
  })
}


resource "aws_cloudwatch_metric_alarm" "this" {
  for_each            = var.alarms
  alarm_name          = "${var.dashboard_name}-${each.key}"
  alarm_description   = each.value.description
  namespace           = each.value.namespace
  metric_name         = each.value.metric_name
  statistic           = each.value.statistic
  period              = each.value.period
  threshold           = each.value.threshold
  evaluation_periods  = each.value.evaluation_periods
  comparison_operator = each.value.comparison_operator
  treat_missing_data  = each.value.treat_missing_data
  dimensions          = each.value.dimensions
  actions_enabled     = true

  alarm_actions = [
    var.sns_topic_arn
  ]

  tags = var.tags
}

