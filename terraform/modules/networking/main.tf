locals {
  name_prefix = "${lower(var.project_name)}-${var.environment}"
}

resource "aws_vpc" "main" {
  # checkov:skip=CKV2_AWS_11:VPC Flow Logs disabled by default to avoid CloudWatch/S3 log ingestion charges on zero-budget deployment
  cidr_block           = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "${local.name_prefix}-vpc"
  }
}

resource "aws_default_security_group" "default" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "${local.name_prefix}-default-sg-locked"
  }
}

resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "${local.name_prefix}-igw"
  }
}

resource "aws_subnet" "public" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = var.public_subnet_cidr
  availability_zone       = var.availability_zone
  map_public_ip_on_launch = false

  tags = {
    Name = "${local.name_prefix}-public-subnet"
    Tier = "public"
  }
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "${local.name_prefix}-public-rt"
  }
}

resource "aws_route" "internet_access" {
  route_table_id         = aws_route_table.public.id
  destination_cidr_block = "0.0.0.0/0"
  gateway_id             = aws_internet_gateway.main.id
}

resource "aws_route_table_association" "public" {
  subnet_id      = aws_subnet.public.id
  route_table_id = aws_route_table.public.id
}

resource "aws_security_group" "ec2" {
  # checkov:skip=CKV_AWS_260:Port 80 is required solely for Caddy ACME HTTP-01 validation and automatic 308 redirect to HTTPS (443)
  # checkov:skip=CKV2_AWS_5:Attached to aws_instance.app in modules/ec2 via var.security_group_id (cross-module reference)
  name        = "${local.name_prefix}-ec2-sg"
  description = "Restrict inbound traffic to HTTPS (443) and ACME HTTP-01/redirect (80); no SSH port 22 or DB ports exposed."
  vpc_id      = aws_vpc.main.id

  tags = {
    Name = "${local.name_prefix}-ec2-sg"
  }
}

resource "aws_vpc_security_group_ingress_rule" "https" {
  security_group_id = aws_security_group.ec2.id
  description       = "Allow inbound HTTPS traffic to Caddy reverse proxy"
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
  cidr_ipv4         = "0.0.0.0/0"
}

resource "aws_vpc_security_group_ingress_rule" "http_acme" {
  # checkov:skip=CKV_AWS_260:Port 80 is required solely for Caddy ACME HTTP-01 validation and automatic 308 redirect to HTTPS (443)
  security_group_id = aws_security_group.ec2.id
  description       = "Allow inbound HTTP strictly for Let's Encrypt ACME HTTP-01 challenge and 308 redirect to HTTPS"
  ip_protocol       = "tcp"
  from_port         = 80
  to_port           = 80
  cidr_ipv4         = "0.0.0.0/0"
}

resource "aws_vpc_security_group_egress_rule" "https_out" {
  security_group_id = aws_security_group.ec2.id
  description       = "Allow outbound HTTPS for SSM, ECR, S3, ACME, and OS updates"
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
  cidr_ipv4         = "0.0.0.0/0"
}

resource "aws_vpc_security_group_egress_rule" "http_out" {
  security_group_id = aws_security_group.ec2.id
  description       = "Allow outbound HTTP for package repositories"
  ip_protocol       = "tcp"
  from_port         = 80
  to_port           = 80
  cidr_ipv4         = "0.0.0.0/0"
}

resource "aws_vpc_security_group_egress_rule" "dns_udp" {
  security_group_id = aws_security_group.ec2.id
  description       = "Allow outbound DNS resolution over UDP"
  ip_protocol       = "udp"
  from_port         = 53
  to_port           = 53
  cidr_ipv4         = "0.0.0.0/0"
}

resource "aws_vpc_security_group_egress_rule" "dns_tcp" {
  security_group_id = aws_security_group.ec2.id
  description       = "Allow outbound DNS resolution over TCP"
  ip_protocol       = "tcp"
  from_port         = 53
  to_port           = 53
  cidr_ipv4         = "0.0.0.0/0"
}
