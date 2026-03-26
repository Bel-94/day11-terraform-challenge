output "asg_name" {
  value       = aws_autoscaling_group.web.name
  description = "Always exists — no guard needed"
}

output "alarm_arn" {
  value       = var.enable_monitoring ? aws_cloudwatch_metric_alarm.high_cpu[0].arn : ""
  description = "Returns the alarm ARN if monitoring is enabled, empty string otherwise"
}

output "scale_out_policy_arn" {
  value       = var.enable_monitoring ? aws_autoscaling_policy.scale_out[0].arn : ""
  description = "Returns policy ARN if monitoring enabled, empty string otherwise"
}

output "monitoring_status" {
  value = {
    enabled    = var.enable_monitoring
    alarm_arn  = var.enable_monitoring ? aws_cloudwatch_metric_alarm.high_cpu[0].arn : "Not created"
    policy_arn = var.enable_monitoring ? aws_autoscaling_policy.scale_out[0].arn : "Not created"
  }
  description = "Summary of monitoring resources and their state"
}
