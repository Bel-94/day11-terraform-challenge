# -------------------------------------------------------
# 04-environment-aware/live/production/main.tf
# Day 11 — calls the same module as production
# Same module, one word changed — completely different infra
# -------------------------------------------------------

terraform {
  backend "s3" {
    bucket       = "belinda-terraform-state-30daychallenge"
    key          = "day11/production/terraform.tfstate"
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
  environment  = "production"
  cluster_name = "webservers-production"
}

output "alb_url" {
  value = module.webserver_cluster.alb_url
}

output "environment_config" {
  value = module.webserver_cluster.environment_config
}
