# environment — the single variable that drives everything

variable "environment" {
  description = "Deployment environment — must be dev, staging, or production"
  type        = string

  validation {
    condition     = contains(["dev", "staging", "production"], var.environment)
    error_message = "Environment must be dev, staging, or production. Got: ${var.environment}"
  }
}

variable "cluster_name" {
  description = "Base name for all cluster resources"
  type        = string
}

variable "aws_region" {
  type    = string
  default = "us-east-1"
}

variable "ami_id" {
  type    = string
  default = "ami-0c02fb55956c7d316"
}

variable "project_name" {
  type    = string
  default = "30-Day Terraform Challenge"
}

variable "owner" {
  type    = string
  default = "Belinda Ntinyari"
}
