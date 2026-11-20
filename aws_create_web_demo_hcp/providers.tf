# AWS + Terraform Cloud (HCP)
terraform {
  required_version = ">= 1.14.0"

  cloud {
    organization = "zleblanc"
    workspaces {
      name = "aws-web-demo-dev"
    }
  }

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

# Configure the AWS Provider (credentials via variables for TFE)
provider "aws" {
  region = var.aws_region

  access_key = var.aws_access_key_id
  secret_key = var.aws_secret_access_key
}
