variable "do_token" {
  description = "DigitalOcean API token (set via TF_VAR_do_token, never committed)."
  type        = string
  sensitive   = true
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

variable "region" {
  description = "DigitalOcean region (fra1 = Frankfurt, closest to Tunisia)."
  type        = string
  default     = "fra1"
}

variable "droplet_size" {
  description = "Droplet size slug. Docling + OCR models need about 4 GB of RAM."
  type        = string
  default     = "s-2vcpu-4gb"
}

variable "droplet_image" {
  description = "Base OS image."
  type        = string
  default     = "ubuntu-24-04-x64"
}

variable "enable_backups" {
  description = "Enable weekly DigitalOcean droplet backups (adds 20% to droplet cost)."
  type        = bool
  default     = false
}

variable "ssh_public_key_path" {
  description = "Path to the public key allowed to log in as the deploy user (also used by CI)."
  type        = string
  default     = "~/.ssh/pfa2_deploy.pub"
}

variable "admin_ssh_cidrs" {
  description = "CIDR ranges allowed to reach SSH (port 22). Use your own IP, e.g. [\"203.0.113.10/32\"]."
  type        = list(string)

  validation {
    condition     = length(var.admin_ssh_cidrs) > 0
    error_message = "Provide at least one CIDR for SSH access."
  }
}

variable "manage_dns" {
  description = "Create the domain and its A record in DigitalOcean DNS."
  type        = bool
  default     = true
}

variable "domain_name" {
  description = "Public domain of the API."
  type        = string
  default     = "invoicesapp.software"
}

variable "swap_size_gb" {
  description = "Swap file size created at boot (protects against OOM during OCR)."
  type        = number
  default     = 2
}
