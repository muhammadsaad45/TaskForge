locals {
  name_prefix = "${lower(var.project_name)}-${var.environment}"
}

resource "aws_cloudwatch_log_group" "system" {
  # checkov:skip=CKV_AWS_338:7-day log retention intentionally selected instead of 365 days to stay within AWS Free Tier 5 GB CloudWatch Logs limit
  # checkov:skip=CKV_AWS_158:Using default CloudWatch encryption instead of paid KMS CMK ($1.00/month)
  name              = "/${lower(var.project_name)}/${var.environment}/system"
  retention_in_days = var.log_retention_days

  tags = {
    Name = "${local.name_prefix}-system-logs"
  }
}

resource "aws_cloudwatch_metric_alarm" "cpu_high" {
  alarm_name          = "${local.name_prefix}-ec2-cpu-high"
  alarm_description   = "Triggers when EC2 CPU utilization exceeds 85% across two 5-minute intervals."
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 2
  metric_name         = "CPUUtilization"
  namespace           = "AWS/EC2"
  period              = 300
  statistic           = "Average"
  threshold           = 85
  treat_missing_data  = "notBreaching"

  dimensions = {
    InstanceId = var.ec2_instance_id
  }

  tags = {
    Name = "${local.name_prefix}-ec2-cpu-high"
  }
}
