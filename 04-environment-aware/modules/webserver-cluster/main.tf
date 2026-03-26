# one module, one environment variable,
# multiple conditional decisions all in locals

data "aws_vpc" "default" {
  default = true
}

data "aws_subnets" "default" {
  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.default.id]
  }
}

# locals — every conditional decision lives here. The rest of the module reads from these values only.

locals {
  is_production = var.environment == "production"
  is_staging    = var.environment == "staging"
  is_dev        = var.environment == "dev"

  # Instance sizing
  instance_type = local.is_production ? "t2.medium" : "t2.micro"

  # Cluster sizing
  min_size = local.is_production ? 3 : (local.is_staging ? 2 : 1)
  max_size = local.is_production ? 10 : (local.is_staging ? 5 : 3)

  # Feature flags
  enable_monitoring = local.is_production || local.is_staging
  enable_autoscaling_policy = local.is_production

  # Backup retention days
  backup_retention = local.is_production ? 30 : (local.is_staging ? 14 : 7)

  # Cost center per environment
  cost_center = local.is_production ? "cc-prod-001" : (local.is_staging ? "cc-stg-001" : "cc-dev-001")

  common_tags = {
    Environment = var.environment
    Project     = var.project_name
    Owner       = var.owner
    CostCenter  = local.cost_center
    ManagedBy   = "Terraform"
  }
}

resource "aws_security_group" "alb_sg" {
  name   = "${var.cluster_name}-alb-sg"
  vpc_id = data.aws_vpc.default.id

  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
  tags = local.common_tags
}

resource "aws_security_group" "instance_sg" {
  name   = "${var.cluster_name}-instance-sg"
  vpc_id = data.aws_vpc.default.id

  ingress {
    from_port       = 80
    to_port         = 80
    protocol        = "tcp"
    security_groups = [aws_security_group.alb_sg.id]
  }
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
  tags = local.common_tags
}

resource "aws_launch_template" "lt" {
  name_prefix            = "${var.cluster_name}-"
  image_id               = var.ami_id
  instance_type          = local.instance_type
  vpc_security_group_ids = [aws_security_group.instance_sg.id]

  monitoring {
    enabled = local.enable_monitoring
  }

  user_data = base64encode(<<-EOF
    #!/bin/bash
    yum update -y && yum install -y httpd
    systemctl start httpd && systemctl enable httpd
    echo "<h1>${var.cluster_name} — ${var.environment}</h1><p>Instance: ${local.instance_type}</p>" > /var/www/html/index.html
    EOF
  )

  tag_specifications {
    resource_type = "instance"
    tags = merge(local.common_tags, { Name = "${var.cluster_name}-instance" })
  }
}

resource "aws_lb_target_group" "tg" {
  name     = "${var.cluster_name}-tg"
  port     = 80
  protocol = "HTTP"
  vpc_id   = data.aws_vpc.default.id

  health_check {
    path     = "/"
    matcher  = "200"
    interval = 30
  }
  tags = local.common_tags
}

resource "aws_lb" "alb" {
  name               = "${var.cluster_name}-alb"
  internal           = false
  load_balancer_type = "application"
  security_groups    = [aws_security_group.alb_sg.id]
  subnets            = data.aws_subnets.default.ids
  tags               = local.common_tags
}

resource "aws_lb_listener" "http" {
  load_balancer_arn = aws_lb.alb.arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.tg.arn
  }
}

resource "aws_autoscaling_group" "asg" {
  name                = "${var.cluster_name}-asg"
  min_size            = local.min_size
  max_size            = local.max_size
  desired_capacity    = local.min_size
  vpc_zone_identifier = data.aws_subnets.default.ids
  target_group_arns   = [aws_lb_target_group.tg.arn]
  health_check_type   = "ELB"

  launch_template {
    id      = aws_launch_template.lt.id
    version = "$Latest"
  }

  dynamic "tag" {
    for_each = local.common_tags
    content {
      key                 = tag.key
      value               = tag.value
      propagate_at_launch = true
    }
  }
}

resource "aws_autoscaling_attachment" "asg_attachment" {
  autoscaling_group_name = aws_autoscaling_group.asg.id
  lb_target_group_arn    = aws_lb_target_group.tg.arn
}

# Optional CloudWatch alarm — only for staging/production

resource "aws_cloudwatch_metric_alarm" "high_cpu" {
  count = local.enable_monitoring ? 1 : 0

  alarm_name          = "${var.cluster_name}-high-cpu"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 2
  metric_name         = "CPUUtilization"
  namespace           = "AWS/EC2"
  period              = 120
  statistic           = "Average"
  threshold           = 80

  dimensions = {
    AutoScalingGroupName = aws_autoscaling_group.asg.name
  }
  tags = local.common_tags
}

# Optional autoscaling policy — only for production

resource "aws_autoscaling_policy" "scale_out" {
  count = local.enable_autoscaling_policy ? 1 : 0

  name                   = "${var.cluster_name}-scale-out"
  autoscaling_group_name = aws_autoscaling_group.asg.name
  adjustment_type        = "ChangeInCapacity"
  scaling_adjustment     = 1
  cooldown               = 300
}
