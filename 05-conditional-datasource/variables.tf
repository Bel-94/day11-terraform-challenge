# -------------------------------------------------------
# 05-conditional-datasource/variables.tf
# -------------------------------------------------------

variable "aws_region" {
  type    = string
  default = "us-east-1"
}

variable "cluster_name" {
  type    = string
  default = "belinda-day11"
}

# -------------------------------------------------------
# The key toggle — controls greenfield vs brownfield
# false = create a new VPC (greenfield)
# true  = look up an existing VPC (brownfield)
# -------------------------------------------------------
variable "use_existing_vpc" {
  description = "If true, look up an existing VPC by name tag. If false, create a new one."
  type        = bool
  default     = false
}

variable "existing_vpc_name" {
  description = "Name tag of the existing VPC to look up (only used when use_existing_vpc = true)"
  type        = string
  default     = "existing-vpc"
}

variable "new_vpc_cidr" {
  description = "CIDR block for the new VPC (only used when use_existing_vpc = false)"
  type        = string
  default     = "10.0.0.0/16"
}

variable "project_name" {
  type    = string
  default = "30-Day Terraform Challenge"
}

variable "owner" {
  type    = string
  default = "Belinda Ntinyari"
}
