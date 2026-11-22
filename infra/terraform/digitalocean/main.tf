locals {
  name = "${var.project_name}-${var.environment}"
  tags = [var.project_name, var.environment, "terraform"]
}

# ── SSH key used by the deploy user (humans and GitHub Actions CD) ──
resource "digitalocean_ssh_key" "deploy" {
  name       = "${local.name}-deploy"
  public_key = file(pathexpand(var.ssh_public_key_path))
}

# ── Application server ──
resource "digitalocean_droplet" "app" {
  name       = "${local.name}-app"
  region     = var.region
  size       = var.droplet_size
  image      = var.droplet_image
  ssh_keys   = [digitalocean_ssh_key.deploy.fingerprint]
  monitoring = true # DigitalOcean metrics agent
  ipv6       = true
  backups    = var.enable_backups
  tags       = local.tags

  # First-boot bootstrap: deploy user, Docker, NGINX, certbot, hardening
  user_data = templatefile("${path.module}/../shared/cloud-init.yaml.tftpl", {
    deploy_user    = "deploy"
    ssh_public_key = trimspace(file(pathexpand(var.ssh_public_key_path)))
    swap_size_gb   = var.swap_size_gb
  })

  lifecycle {
    # Changing cloud-init on an existing server would destroy and recreate it
    ignore_changes = [user_data]
  }
}

# ── Static public IP: survives droplet rebuilds, DNS never changes ──
resource "digitalocean_reserved_ip" "app" {
  region = var.region
}

resource "digitalocean_reserved_ip_assignment" "app" {
  ip_address = digitalocean_reserved_ip.app.ip_address
  droplet_id = digitalocean_droplet.app.id
}

# ── Cloud firewall ──
# Enforced by DigitalOcean before traffic reaches the droplet. This matters
# because ports published by Docker bypass host firewalls such as ufw.
resource "digitalocean_firewall" "app" {
  name        = "${local.name}-fw"
  droplet_ids = [digitalocean_droplet.app.id]

  # SSH: admins and CI only
  inbound_rule {
    protocol         = "tcp"
    port_range       = "22"
    source_addresses = var.admin_ssh_cidrs
  }

  # HTTP (redirect + ACME challenge) and HTTPS: public
  inbound_rule {
    protocol         = "tcp"
    port_range       = "80"
    source_addresses = ["0.0.0.0/0", "::/0"]
  }

  inbound_rule {
    protocol         = "tcp"
    port_range       = "443"
    source_addresses = ["0.0.0.0/0", "::/0"]
  }

  inbound_rule {
    protocol         = "icmp"
    source_addresses = ["0.0.0.0/0", "::/0"]
  }

  # Outbound: Firebase, Groq API, GHCR, apt, Let's Encrypt
  outbound_rule {
    protocol              = "tcp"
    port_range            = "1-65535"
    destination_addresses = ["0.0.0.0/0", "::/0"]
  }

  outbound_rule {
    protocol              = "udp"
    port_range            = "1-65535"
    destination_addresses = ["0.0.0.0/0", "::/0"]
  }

  outbound_rule {
    protocol              = "icmp"
    destination_addresses = ["0.0.0.0/0", "::/0"]
  }
}

# ── DNS ──
resource "digitalocean_domain" "main" {
  count = var.manage_dns ? 1 : 0
  name  = var.domain_name
}

resource "digitalocean_record" "api" {
  count  = var.manage_dns ? 1 : 0
  domain = digitalocean_domain.main[0].id
  type   = "A"
  name   = "@"
  value  = digitalocean_reserved_ip.app.ip_address
  ttl    = 300
}

# ── Group everything in a DigitalOcean project ──
resource "digitalocean_project" "pfa2" {
  name        = local.name
  description = "PFA2 Invoice Scanner (${var.environment})"
  purpose     = "Web Application"
  environment = title(var.environment)

  resources = concat(
    [digitalocean_droplet.app.urn],
    var.manage_dns ? [digitalocean_domain.main[0].urn] : []
  )
}
