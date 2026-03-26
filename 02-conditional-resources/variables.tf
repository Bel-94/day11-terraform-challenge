variable "aws_region" {
  type    = string
  default = "us-east-1"
}

variable "cluster_name" {
  type    = string
  default = "belinda-day11"
}

variable "ami_id" {
  type    = string
  default = "ami-0c02fb55956c7d316"
}

variable "instance_type" {
  type    = string
  default = "t2.micro"
}

variable "min_size" {
  type    = number
  default = 1
}

variable "max_size" {
  type    = number
  default = 3
}

variable "enable_detailed_monitoring" {
  description = "Create CloudWatch alarms (incurs additional cost in production)"
  type        = bool
  default     = false
}

variable "cpu_alarm_threshold" {
  description = "CPU percentage that triggers the high-CPU alarm"
  type        = number
  default     = 80
}

variable "project_name" {
  type    = string
  default = "30-Day Terraform Challenge"
}

variable "owner" {
  type    = string
  default = "Belinda Ntinyari"
}
