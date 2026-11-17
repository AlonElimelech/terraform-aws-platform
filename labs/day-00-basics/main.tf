# --- Data sources: read things that already exist, create nothing ---

data "aws_vpc" "default" {
  default = true
}

# TODO 3: look up the latest Amazon Linux 2023 AMI ID with a data "aws_ssm_parameter".
#   name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64"
# Then use its value in aws_instance.web below.

# --- Network access ---

resource "aws_security_group" "web" {
  name        = "${var.name}-web"
  description = "HTTP from my IP only"
  vpc_id      = data.aws_vpc.default.id
}

# TODO 4: allow HTTP (TCP port 80) from var.my_ip_cidr into the security group above.
# Use resource "aws_vpc_security_group_ingress_rule" (one rule per resource, the modern style).
# The egress rule below shows the shape.

resource "aws_vpc_security_group_egress_rule" "all" {
  security_group_id = aws_security_group.web.id
  ip_protocol       = "-1" # all protocols
  cidr_ipv4         = "0.0.0.0/0"
}

# --- Compute ---

resource "aws_instance" "web" {
  ami                    = "TODO-3" # TODO 3: replace with the data source's value
  instance_type          = var.instance_type
  vpc_security_group_ids = [aws_security_group.web.id]

  user_data = <<-EOF
    #!/bin/bash
    dnf install -y nginx
    echo "<h1>Hello from ${var.name}, managed by Terraform</h1>" > /usr/share/nginx/html/index.html
    systemctl enable --now nginx
  EOF

  tags = {
    Name = "${var.name}-web"
  }
}

# --- Module: the bucket logic lives in ./modules/bucket and can be reused ---

# TODO 5: call the local module "./modules/bucket" as module "artifacts".
# Pass it name_prefix = "${var.name}-artifacts-"
