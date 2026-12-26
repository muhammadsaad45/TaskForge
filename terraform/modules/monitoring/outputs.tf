output "log_group_name" {
  description = "CloudWatch Log Group name."
  value       = aws_cloudwatch_log_group.system.name
}

output "log_group_arn" {
  description = "CloudWatch Log Group ARN."
  value       = aws_cloudwatch_log_group.system.arn
}

output "cpu_alarm_arn" {
  description = "CloudWatch CPU utilization alarm ARN."
  value       = aws_cloudwatch_metric_alarm.cpu_high.arn
}
