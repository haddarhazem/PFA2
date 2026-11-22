locals {
  name = "${var.project_name}-${var.environment}"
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

  # Bootstrap shared with the DigitalOcean stack
  user_data = templatefile("${path.module}/../shared/cloud-init.yaml.tftpl", {
    deploy_user    = "deploy"
    ssh_public_key = trimspace(file(pathexpand(var.ssh_public_key_path)))
    swap_size_gb   = var.swap_size_gb
  })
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
