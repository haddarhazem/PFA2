output "public_ip" {
  description = "Static (reserved) public IP of the application server."
  value       = digitalocean_reserved_ip.app.ip_address
}

output "droplet_id" {
  description = "ID of the application droplet."
  value       = digitalocean_droplet.app.id
}

output "ssh_command" {
  description = "SSH into the server as the deploy user."
  value       = "ssh deploy@${digitalocean_reserved_ip.app.ip_address}"
}

output "monitoring_tunnel_command" {
  description = "Open Grafana (localhost:3000) and Prometheus (localhost:9090) through SSH."
  value       = "ssh -N -L 3000:127.0.0.1:3000 -L 9090:127.0.0.1:9090 deploy@${digitalocean_reserved_ip.app.ip_address}"
}

output "github_secrets_hint" {
  description = "Values to store as GitHub Actions secrets for the CD workflow."
  value = {
    DEPLOY_HOST = digitalocean_reserved_ip.app.ip_address
    DEPLOY_USER = "deploy"
  }
}
