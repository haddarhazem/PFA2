terraform {
  required_version = ">= 1.6.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }

  # Remote state (recommended). Create the bucket once, then uncomment:
  #
  # backend "s3" {
  #   bucket       = "pfa2-terraform-state-<account-id>"
  #   key          = "production/terraform.tfstate"
  #   region       = "eu-west-3"
  #   encrypt      = true
  #   use_lockfile = true # S3-native state locking, no DynamoDB table needed
  # }
}

provider "aws" {
  region = var.aws_region

  # offline_plan = true lets CI run `terraform plan` with no AWS credentials.
  # Never set it when applying.
  skip_credentials_validation = var.offline_plan
  skip_requesting_account_id  = var.offline_plan
  skip_metadata_api_check     = var.offline_plan

  default_tags {
    tags = {
      Project     = var.project_name
      Environment = var.environment
      ManagedBy   = "terraform"
      Repository  = var.github_repository
    }
  }
}
