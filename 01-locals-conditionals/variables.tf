variable "aws_region" {
  type    = string
  default = "us-east-1"
}

variable "environment" {
  description = "Deployment environment: dev or production"
  type        = string
  default     = "dev"
}

variable "cluster_name" {
  description = "Base name for all resources"
  type        = string
  default     = "belinda-web"
}

variable "ami_id" {
  description = "Amazon Linux 2 AMI for us-east-1"
  type        = string
  default     = "ami-0c02fb55956c7d316"
}

variable "project_name" {
  type    = string
  default = "30-Day Terraform Challenge"
}

variable "owner" {
  type    = string
  default = "Belinda Ntinyari"
}
