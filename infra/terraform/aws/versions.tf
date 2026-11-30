terraform {
  required_version = ">= 1.10.0" # use_lockfile

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }

  # Remote state in S3, created by ../bootstrap. Partial configuration: the
  # bucket name (it contains the AWS account ID) stays out of git.
  #   terraform init -backend-config=backend.hcl        (locally)
  #   -backend-config="bucket=${{ vars.TF_STATE_BUCKET }}" (CI)
  backend "s3" {
    key          = "production/terraform.tfstate"
    region       = "eu-north-1"
    encrypt      = true
    use_lockfile = true # S3-native state locking, no DynamoDB table needed
  }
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
