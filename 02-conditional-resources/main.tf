provider "aws" {
  region = var.aws_region
}

data "aws_vpc" "default" {
  default = true
}

data "aws_subnets" "default" {
  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.default.id]
  }
}

# Launch Template

resource "aws_launch_template" "web" {
  name_prefix   = "${var.cluster_name}-"
  image_id      = var.ami_id
  instance_type = var.instance_type

  user_data = base64encode(<<-EOF
    #!/bin/bash
    yum update -y && yum install -y httpd
    systemctl start httpd && systemctl enable httpd
    echo "<h1>${var.cluster_name} — Day 11</h1>" > /var/www/html/index.html
    EOF
  )
}

# Auto Scaling Group 

resource "aws_autoscaling_group" "web" {
  name                = "${var.cluster_name}-asg"
  min_size            = var.min_size
  max_size            = var.max_size
  desired_capacity    = var.min_size
  vpc_zone_identifier = data.aws_subnets.default.ids

  launch_template {
    id      = aws_launch_template.web.id
    version = "$Latest"
  }

  tag {
    key                 = "Name"
    value               = "${var.cluster_name}-instance"
    propagate_at_launch = true
  }
}

# CloudWatch CPU Alarm 

resource "aws_cloudwatch_metric_alarm" "high_cpu" {
  count = var.enable_detailed_monitoring ? 1 : 0

  alarm_name          = "${var.cluster_name}-high-cpu"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 2
  metric_name         = "CPUUtilization"
  namespace           = "AWS/EC2"
  period              = 120
  statistic           = "Average"
  threshold           = var.cpu_alarm_threshold
  alarm_description   = "CPU utilization exceeded ${var.cpu_alarm_threshold}%"

  dimensions = {
    AutoScalingGroupName = aws_autoscaling_group.web.name
  }

  tags = {
    Name    = "${var.cluster_name}-high-cpu-alarm"
    Project = var.project_name
    Owner   = var.owner
  }
}

# CloudWatch Memory Alarm 

resource "aws_cloudwatch_metric_alarm" "scale_out_alarm" {
  count = var.enable_detailed_monitoring ? 1 : 0

  alarm_name          = "${var.cluster_name}-scale-out"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 1
  metric_name         = "CPUUtilization"
  namespace           = "AWS/EC2"
  period              = 60
  statistic           = "Average"
  threshold           = 70
  alarm_description   = "Trigger scale-out when CPU exceeds 70%"

  dimensions = {
    AutoScalingGroupName = aws_autoscaling_group.web.name
  }
}

# Outputs 

output "monitoring_enabled" {
  value       = var.enable_detailed_monitoring
  description = "Whether CloudWatch monitoring was created"
}

output "high_cpu_alarm_arn" {
  description = "ARN of the CPU alarm (null if monitoring disabled)"
  value       = var.enable_detailed_monitoring ? aws_cloudwatch_metric_alarm.high_cpu[0].arn : null
}

output "scale_out_alarm_arn" {
  description = "ARN of the scale-out alarm (null if monitoring disabled)"
  value       = var.enable_detailed_monitoring ? aws_cloudwatch_metric_alarm.scale_out_alarm[0].arn : null
}

output "asg_name" {
  value = aws_autoscaling_group.web.name
}
