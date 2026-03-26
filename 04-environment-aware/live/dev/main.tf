# -------------------------------------------------------
# 04-environment-aware/live/dev/main.tf
# Day 11 — calls the environment-aware module as dev
# Only four lines of environment-specific config needed
# -------------------------------------------------------

terraform {
  backend "s3" {
    bucket       = "belinda-terraform-state-30daychallenge"
    key          = "day11/dev/terraform.tfstate"
    region       = "us-east-1"
    use_lockfile = true
    encrypt      = true
  }
}

provider "aws" {
  region = "us-east-1"
}

module "webserver_cluster" {
  source       = "../../modules/webserver-cluster"
  environment  = "dev"
  cluster_name = "webservers-dev"
}

output "alb_url" {
  value = module.webserver_cluster.alb_url
}

output "environment_config" {
  value = module.webserver_cluster.environment_config
}
