# Demonstrates the greenfield vs brownfield pattern. use_existing_vpc = false → creates a new VPC (greenfield)
# use_existing_vpc = true  → looks up existing VPC (brownfield)


provider "aws" {
  region = var.aws_region
}

# Data source 

data "aws_vpc" "existing" {
  count = var.use_existing_vpc ? 1 : 0

  tags = {
    Name = var.existing_vpc_name
  }
}

# Resource — only creates a new VPC when  use_existing_vpc = false

resource "aws_vpc" "new" {
  count      = var.use_existing_vpc ? 0 : 1
  cidr_block = var.new_vpc_cidr

  tags = {
    Name    = "${var.cluster_name}-vpc"
    Project = var.project_name
    Owner   = var.owner
  }
}

# locals — resolves which VPC ID to use downstream.

locals {
  vpc_id     = var.use_existing_vpc ? data.aws_vpc.existing[0].id : aws_vpc.new[0].id
  vpc_source = var.use_existing_vpc ? "existing (looked up)" : "new (created)"
}

# Security group — uses local.vpc_id regardless of whether the VPC was created or looked up

resource "aws_security_group" "web_sg" {
  name   = "${var.cluster_name}-sg"
  vpc_id = local.vpc_id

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

  tags = {
    Name    = "${var.cluster_name}-sg"
    Project = var.project_name
    Owner   = var.owner
  }
}

# Outputs — tell the caller which path was taken

output "vpc_id" {
  value       = local.vpc_id
  description = "ID of the VPC used — either existing or newly created"
}

output "vpc_source" {
  value       = local.vpc_source
  description = "Whether the VPC was looked up or created"
}

output "security_group_id" {
  value = aws_security_group.web_sg.id
}

output "deployment_mode" {
  value = {
    use_existing_vpc = var.use_existing_vpc
    vpc_id           = local.vpc_id
    vpc_source       = local.vpc_source
  }
  description = "Summary of which deployment mode was used"
}
