variable "alert_email" {
  type        = string
  description = "alert email address"
}

resource "aws_sns_topic" "alert" {
  name = "ha-alert"
}

resource "aws_sns_topic_subscription" "mail" {
  topic_arn = aws_sns_topic.alert.arn
  protocol  = "email"
  endpoint  = var.alert_email
}

resource "aws_cloudwatch_metric_alarm" "no_healthy" {
  alarm_name        = "ha-no-healthy-host"
  alarm_description = "No healthy host in target group"

  namespace   = "AWS/ApplicationELB"
  metric_name = "HealthyHostCount"
  dimensions = {
    LoadBalancer = aws_lb.app.arn_suffix
    TargetGroup  = aws_lb_target_group.app.arn_suffix
  }
  statistic           = "Minimum"
  period              = 60
  evaluation_periods  = 2
  comparison_operator = "LessThanThreshold"
  threshold           = 1
  alarm_actions       = [aws_sns_topic.alert.arn]
  ok_actions          = [aws_sns_topic.alert.arn]
}