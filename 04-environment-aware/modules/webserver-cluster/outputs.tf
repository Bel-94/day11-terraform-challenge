# -------------------------------------------------------
# 04-environment-aware/modules/webserver-cluster/outputs.tf
# -------------------------------------------------------

output "alb_url" {
  value = "http://${aws_lb.alb.dns_name}"
}

output "alb_dns_name" {
  value = aws_lb.alb.dns_name
}

output "asg_name" {
  value = aws_autoscaling_group.asg.name
}

output "environment_config" {
  description = "All conditional decisions resolved for this environment"
  value = {
    environment    = var.environment
    instance_type  = local.instance_type
    min_size       = local.min_size
    max_size       = local.max_size
    monitoring     = local.enable_monitoring
    autoscaling    = local.enable_autoscaling_policy
    backup_days    = local.backup_retention
    cost_center    = local.cost_center
  }
}

output "alarm_arn" {
  value       = local.enable_monitoring ? aws_cloudwatch_metric_alarm.high_cpu[0].arn : null
  description = "CloudWatch alarm ARN — null if monitoring disabled"
}

output "scale_out_policy_arn" {
  value       = local.enable_autoscaling_policy ? aws_autoscaling_policy.scale_out[0].arn : null
  description = "Autoscaling policy ARN — null if not production"
}
