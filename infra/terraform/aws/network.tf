# Dedicated VPC with a single public subnet.
# Deliberately no NAT Gateway (about $35/month): the instance has a public IP,
# and the security group only allows inbound HTTP/HTTPS.

data "aws_availability_zones" "available" {
  count = var.offline_plan ? 0 : 1
  state = "available"
}

locals {
  availability_zone = var.offline_plan ? "${var.aws_region}a" : data.aws_availability_zones.available[0].names[0]
}

resource "aws_vpc" "main" {
  cidr_block           = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = { Name = "${local.name}-vpc" }
}

resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id
  tags   = { Name = "${local.name}-igw" }
}

resource "aws_subnet" "public" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = var.public_subnet_cidr
  availability_zone       = local.availability_zone
  map_public_ip_on_launch = false # the Elastic IP is attached explicitly

  tags = { Name = "${local.name}-public" }
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.main.id
  }

  tags = { Name = "${local.name}-public-rt" }
}

resource "aws_route_table_association" "public" {
  subnet_id      = aws_subnet.public.id
  route_table_id = aws_route_table.public.id
}

# ── Security group: the only way in ──
resource "aws_security_group" "app" {
  name        = "${local.name}-app"
  description = "PFA2 app server: public HTTP/HTTPS only"
  vpc_id      = aws_vpc.main.id

  tags = { Name = "${local.name}-app-sg" }
}

resource "aws_vpc_security_group_ingress_rule" "http" {
  security_group_id = aws_security_group.app.id
  description       = "HTTP (redirect to HTTPS + ACME challenge)"
  ip_protocol       = "tcp"
  from_port         = 80
  to_port           = 80
  cidr_ipv4         = "0.0.0.0/0"
}

resource "aws_vpc_security_group_ingress_rule" "https" {
  security_group_id = aws_security_group.app.id
  description       = "HTTPS (NGINX to FastAPI)"
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
  cidr_ipv4         = "0.0.0.0/0"
}

resource "aws_vpc_security_group_ingress_rule" "ssh" {
  for_each = var.enable_ssh ? toset(var.admin_ssh_cidrs) : toset([])

  security_group_id = aws_security_group.app.id
  description       = "Break-glass SSH from admin IP"
  ip_protocol       = "tcp"
  from_port         = 22
  to_port           = 22
  cidr_ipv4         = each.value
}

# Note: AWS only allows a-zA-Z0-9 . _-:/()#,@[]+=&;{}!$* in rule descriptions
resource "aws_vpc_security_group_egress_rule" "all" {
  security_group_id = aws_security_group.app.id
  description       = "Outbound: Firebase, Groq, GHCR, SSM, apt, LetsEncrypt"
  ip_protocol       = "-1"
  cidr_ipv4         = "0.0.0.0/0"
}
