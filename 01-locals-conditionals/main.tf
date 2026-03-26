

provider "aws" {
  region = var.aws_region
}

# locals block; aLL conditional decisions live here, when the logic needs to change, you change it once.
# Every resource below just reads from these locals.

locals {
  is_production = var.environment == "production"

  # Instance sizing, production gets a larger instance
  instance_type = local.is_production ? "t2.medium" : "t2.micro"

  # Cluster sizing, production runs more instances
  min_cluster_size = local.is_production ? 3 : 1
  max_cluster_size = local.is_production ? 10 : 3

  # Monitoring, only paid monitoring in production
  enable_monitoring = local.is_production

  # Backup retention, production keeps backups longer
  backup_retention_days = local.is_production ? 30 : 7

  # Cost center tag, different billing codes per environment
  cost_center = local.is_production ? "cc-prod-001" : "cc-dev-001"

  # Common tags applied to every resource
  common_tags = {
    Environment = var.environment
    Project     = var.project_name
    Owner       = var.owner
    CostCenter  = local.cost_center
    ManagedBy   = "Terraform"
  }
}

# Security Group — uses local values

resource "aws_security_group" "web_sg" {
  name        = "${var.cluster_name}-sg-${var.environment}"
  description = "Web server security group for ${var.environment}"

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

# EC2 Instance — instance_type comes from locals

resource "aws_instance" "web" {
  ami                    = var.ami_id
  instance_type          = local.instance_type
  vpc_security_group_ids = [aws_security_group.web_sg.id]

  tags = merge(local.common_tags, {
    Name = "${var.cluster_name}-${var.environment}"
  })
}


# Outputs

output "environment" {
  value = var.environment
}

output "resolved_instance_type" {
  value       = local.instance_type
  description = "Instance type selected for this environment"
}

output "resolved_cluster_size" {
  value = {
    min = local.min_cluster_size
    max = local.max_cluster_size
  }
  description = "Min and max cluster sizes for this environment"
}

output "resolved_backup_retention" {
  value       = local.backup_retention_days
  description = "Backup retention in days for this environment"
}

output "instance_id" {
  value = aws_instance.web.id
}
