locals {
  name           = "${var.project_name}-${var.environment}"
  staging_domain = "${var.staging_subdomain}.${var.domain_name}"

  cloud_init = templatefile("${path.module}/templates/cloud-init.yaml.tftpl", {
    deploy_user    = "deploy"
    ssh_public_key = trimspace(file(pathexpand(var.ssh_public_key_path)))
    swap_size_gb   = var.swap_size_gb
    param_prefix   = var.param_prefix
    nginx_site = templatefile("${path.module}/templates/nginx-site.conf.tftpl", {
      domain               = var.domain_name
      staging_domain       = local.staging_domain
      production_node_port = 30800
      staging_node_port    = 30801
    })
    bootstrap_script = templatefile("${path.module}/templates/bootstrap-cluster.sh.tftpl", {
      aws_region        = var.aws_region
      param_prefix      = var.param_prefix
      github_repository = var.github_repository
      gitops_branch     = var.gitops_branch
      deploy_user       = "deploy"
      k3s_version       = var.k3s_version
      domain            = var.domain_name
      staging_domain    = local.staging_domain
      acme_email        = coalesce(var.acme_email, var.budget_alert_email)
    })
  })
}

# Latest Ubuntu 24.04 LTS published by Canonical (SSM agent preinstalled)
data "aws_ami" "ubuntu" {
  count       = var.ami_id == null ? 1 : 0
  most_recent = true
  owners      = ["099720109477"] # Canonical

  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd-gp3/ubuntu-noble-24.04-amd64-server-*"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

# ── Instance role: SSM Session Manager (shell + CD) without SSH ──
data "aws_iam_policy_document" "ec2_assume" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "instance" {
  name               = "${local.name}-instance"
  assume_role_policy = data.aws_iam_policy_document.ec2_assume.json
}

resource "aws_iam_role_policy_attachment" "ssm_core" {
  role       = aws_iam_role.instance.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

# The node reads its own secrets (app env, Firebase key, GitHub deploy key)
# from SSM Parameter Store: External Secrets and the bootstrap script use the
# instance role, so no credential is ever stored on disk or in git.
data "aws_iam_policy_document" "instance_params" {
  statement {
    sid = "ReadOwnParameters"
    actions = [
      "ssm:GetParameter",
      "ssm:GetParameters",
      "ssm:GetParametersByPath",
    ]
    # The folder itself too: `get-parameters-by-path --path /pfa2` is authorized
    # against parameter/pfa2, which `/pfa2/*` does not match.
    resources = [
      "arn:aws:ssm:${var.aws_region}:*:parameter${var.param_prefix}",
      "arn:aws:ssm:${var.aws_region}:*:parameter${var.param_prefix}/*",
    ]
  }

  statement {
    sid       = "FindParameters" # External Secrets `find`; not resource-scoped by AWS
    actions   = ["ssm:DescribeParameters"]
    resources = ["*"]
  }

  statement {
    sid       = "DecryptSecureStrings"
    actions   = ["kms:Decrypt"]
    resources = ["*"]
    condition {
      test     = "StringEquals"
      variable = "kms:ViaService"
      values   = ["ssm.${var.aws_region}.amazonaws.com"]
    }
  }

  # One-time migration of existing secrets into Parameter Store, from the
  # server itself. Turn on, run deploy/scripts/seed-ssm-params.sh, turn off.
  dynamic "statement" {
    for_each = var.allow_secret_seeding ? [1] : []
    content {
      sid       = "SeedParameters"
      actions   = ["ssm:PutParameter", "ssm:AddTagsToResource"]
      resources = ["arn:aws:ssm:${var.aws_region}:*:parameter${var.param_prefix}/*"]
    }
  }
}

resource "aws_iam_role_policy" "instance_params" {
  name   = "read-own-parameters"
  role   = aws_iam_role.instance.id
  policy = data.aws_iam_policy_document.instance_params.json
}

resource "aws_iam_instance_profile" "instance" {
  name = "${local.name}-instance"
  role = aws_iam_role.instance.name
}

# ── Application server ──
resource "aws_instance" "app" {
  ami                    = coalesce(var.ami_id, try(data.aws_ami.ubuntu[0].id, null))
  instance_type          = var.instance_type
  subnet_id              = aws_subnet.public.id
  vpc_security_group_ids = [aws_security_group.app.id]
  iam_instance_profile   = aws_iam_instance_profile.instance.name

  # Blank Ubuntu -> k3s -> Argo CD (app of apps) -> HTTPS, no manual step.
  # Ignored on the running server (see lifecycle); used when it is rebuilt.
  user_data                   = local.cloud_init
  user_data_replace_on_change = false

  # IMDSv2 only: blocks SSRF-style credential theft from the metadata service
  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 2 # containers on the host can still reach it
  }

  root_block_device {
    volume_type           = "gp3"
    volume_size           = var.root_volume_size_gb
    encrypted             = true
    delete_on_termination = true
  }

  tags = { Name = "${local.name}-app" }

  lifecycle {
    ignore_changes = [ami, user_data] # a new AMI must not silently replace the server
  }
}

# ── Static public IP: DNS and the mobile app never need to change ──
resource "aws_eip" "app" {
  domain   = "vpc"
  instance = aws_instance.app.id

  tags = { Name = "${local.name}-eip" }

  depends_on = [aws_internet_gateway.main]
}
