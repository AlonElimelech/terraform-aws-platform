# --- Data sources: read things that already exist, create nothing ---

data "aws_vpc" "default" {
  default = true
}

data "aws_ssm_parameter" "al2023_ami" {
  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64"
}

# --- Network access ---

resource "aws_security_group" "web" {
  name        = "${var.name}-web"
  description = "HTTP from my IP only"
  vpc_id      = data.aws_vpc.default.id
}

resource "aws_vpc_security_group_ingress_rule" "http" {
  security_group_id = aws_security_group.web.id

  cidr_ipv4   = var.my_ip_cidr
  from_port   = 80
  ip_protocol = "tcp"
  to_port     = 80
  tags = {
    Name = "allow-http-from-my-ip"
  }
}

resource "aws_vpc_security_group_egress_rule" "all" {
  security_group_id = aws_security_group.web.id
  ip_protocol       = "-1" # all protocols
  cidr_ipv4         = "0.0.0.0/0"
}

# --- Compute ---

resource "aws_instance" "web" {
  ami                         = data.aws_ssm_parameter.al2023_ami.value
  instance_type               = var.instance_type
  vpc_security_group_ids      = [aws_security_group.web.id]
  user_data_replace_on_change = true

  user_data = <<-EOF
    #!/bin/bash
    dnf install -y nginx
    echo "<h1>Hello from ${var.name}, managed by Terraform ! ! </h1>" > /usr/share/nginx/html/index.html
    systemctl enable --now nginx
  EOF

  tags = {
    Name = "${var.name}-web"
  }

  # The data source always returns the newest AMI. Without this, a new AWS release
  # would replace the running server. A server created later still gets the newest one.
  lifecycle {
    ignore_changes = [ami]
  }
}

# --- Module: the bucket logic lives in ./modules/bucket and can be reused ---

module "artifacts" {
  source      = "./modules/bucket"
  name_prefix = "${var.name}-artifacts-"
}
