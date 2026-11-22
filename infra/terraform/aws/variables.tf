variable "aws_region" {
  description = "AWS region. eu-north-1 (Stockholm) is the region the account's organization SCP allows."
  type        = string
  default     = "eu-north-1"
}

variable "project_name" {
  description = "Prefix used for every resource name."
  type        = string
  default     = "pfa2"
}

variable "environment" {
  description = "Deployment environment."
  type        = string
  default     = "production"

  validation {
    condition     = contains(["staging", "production"], var.environment)
    error_message = "environment must be \"staging\" or \"production\"."
  }
}

# ── Compute ──
variable "instance_type" {
  description = <<-EOT
    EC2 instance type (both are free-plan eligible in eu-north-1):
      m7i-flex.large : 2 vCPU / 8 GB, about $0.10/h (room for Docling + monitoring)
      c7i-flex.large : 2 vCPU / 4 GB, about $0.09/h (tight with monitoring)
  EOT
  type        = string
  default     = "m7i-flex.large"
}

variable "ami_id" {
  description = "AMI to use. Leave null to look up the latest Ubuntu 24.04 LTS (Canonical)."
  type        = string
  default     = null
}

variable "root_volume_size_gb" {
  description = "Root EBS volume size (the image is ~2.5 GB unpacked; 30 GB is free-tier sized)."
  type        = number
  default     = 30
}

variable "swap_size_gb" {
  description = "Swap file size created at boot (protects against OOM during OCR)."
  type        = number
  default     = 2
}

# ── Network ──
variable "vpc_cidr" {
  description = "CIDR block of the dedicated VPC."
  type        = string
  default     = "10.20.0.0/16"
}

variable "public_subnet_cidr" {
  description = "CIDR block of the public subnet."
  type        = string
  default     = "10.20.1.0/24"
}

# ── Access ──
variable "ssh_public_key_path" {
  description = "Public key for the deploy user (break-glass SSH; day-to-day access uses SSM)."
  type        = string
  default     = "~/.ssh/pfa2_deploy.pub"
}

variable "enable_ssh" {
  description = "Open port 22. Not needed: admin shell and CD both go through SSM Session Manager."
  type        = bool
  default     = false
}

variable "admin_ssh_cidrs" {
  description = "CIDRs allowed on port 22 when enable_ssh = true, e.g. [\"203.0.113.10/32\"]."
  type        = list(string)
  default     = []

  validation {
    condition     = !contains(var.admin_ssh_cidrs, "0.0.0.0/0")
    error_message = "Do not open SSH to the whole internet; use SSM or a /32 CIDR."
  }
}

# ── CI/CD (GitHub OIDC) ──
variable "github_repository" {
  description = "GitHub repository allowed to deploy, as owner/name."
  type        = string
  default     = "haddarhazem/PFA2"
}

variable "github_deploy_environment" {
  description = "GitHub Actions environment whose jobs may assume the deploy role."
  type        = string
  default     = "production"
}

variable "create_github_oidc_provider" {
  description = "Create the GitHub OIDC provider. Set false if the account already has one."
  type        = bool
  default     = true
}

# ── Cost control ──
variable "monthly_budget_usd" {
  description = "Monthly budget; alerts at 50% and 80% actual, 100% forecasted."
  type        = number
  default     = 20
}

variable "budget_alert_email" {
  description = "Email address that receives AWS Budget alerts."
  type        = string
}

# ── Tooling ──
variable "offline_plan" {
  description = "CI only: plan without AWS credentials (skips API lookups)."
  type        = bool
  default     = false
}
