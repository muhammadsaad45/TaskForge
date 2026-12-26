locals {
  name_prefix = "${lower(var.project_name)}-${var.environment}"
}

data "aws_ami" "al2023" {
  count = var.ami_id == null ? 1 : 0

  most_recent = true
  owners      = ["137112412989"]

  filter {
    name   = "name"
    values = ["al2023-ami-2023.*-kernel-6.1-x86_64"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

resource "aws_instance" "app" {
  # checkov:skip=CKV_AWS_88:Single-instance architecture terminates HTTPS via Caddy directly on EC2 to avoid paid ALB and NAT Gateway
  # checkov:skip=CKV_AWS_126:Detailed 1-minute CloudWatch monitoring costs $2.10/month; free 5-minute basic monitoring and Prometheus/Alloy are used instead
  ami                         = coalesce(var.ami_id, try(data.aws_ami.al2023[0].id, null))
  instance_type               = var.instance_type
  subnet_id                   = var.subnet_id
  vpc_security_group_ids      = [var.security_group_id]
  iam_instance_profile        = var.iam_instance_profile_name
  associate_public_ip_address = true
  ebs_optimized               = true
  monitoring                  = false

  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
  }

  root_block_device {
    volume_type           = "gp3"
    volume_size           = var.root_volume_size_gb
    encrypted             = true
    delete_on_termination = true
  }

  user_data = templatefile("${path.module}/user_data.sh.tftpl", {
    project_name = var.project_name
    environment  = var.environment
  })
  user_data_replace_on_change = false

  tags = {
    Name = "${local.name_prefix}-app-host"
  }
}
