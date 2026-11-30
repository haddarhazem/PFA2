output "public_ip" {
  description = "Elastic IP of the application server (point your domain's A record here)."
  value       = aws_eip.app.public_ip
}

output "instance_id" {
  description = "EC2 instance ID (GitHub variable AWS_INSTANCE_ID)."
  value       = aws_instance.app.id
}

output "github_deploy_role_arn" {
  description = "IAM role assumed by GitHub Actions via OIDC (GitHub variable AWS_DEPLOY_ROLE_ARN)."
  value       = aws_iam_role.github_deploy.arn
}

output "admin_shell_command" {
  description = "Open a root shell on the server through SSM (no SSH port needed)."
  value       = "aws ssm start-session --region ${var.aws_region} --target ${aws_instance.app.id}"
}

output "monitoring_tunnel_command" {
  description = "Forward Grafana to http://localhost:3000 through SSM."
  value       = "aws ssm start-session --region ${var.aws_region} --target ${aws_instance.app.id} --document-name AWS-StartPortForwardingSession --parameters portNumber=3000,localPortNumber=3000"
}

output "argocd_tunnel_command" {
  description = "Forward the Argo CD UI (k3s NodePort 30443) to https://localhost:18443 through SSM."
  value       = "aws ssm start-session --region ${var.aws_region} --target ${aws_instance.app.id} --document-name AWS-StartPortForwardingSession --parameters portNumber=30443,localPortNumber=18443"
}

output "github_terraform_plan_role_arn" {
  description = "Read-only role CI assumes for live plans (GitHub variable AWS_TF_PLAN_ROLE_ARN)."
  value       = try(aws_iam_role.github_plan[0].arn, null)
}

output "github_actions_settings" {
  description = "Repository variables to create in GitHub (Settings > Secrets and variables > Actions > Variables)."
  value = {
    DEPLOY_TARGET        = "gitops"
    AWS_REGION           = var.aws_region
    AWS_INSTANCE_ID      = aws_instance.app.id
    AWS_DEPLOY_ROLE_ARN  = aws_iam_role.github_deploy.arn
    AWS_TF_PLAN_ROLE_ARN = try(aws_iam_role.github_plan[0].arn, "set tf_state_bucket first")
    TF_STATE_BUCKET      = coalesce(var.tf_state_bucket, "run ../bootstrap first")
  }
}
