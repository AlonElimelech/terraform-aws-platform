variable "region" {
  description = "AWS region for every resource in this lab."
  type        = string
  default     = "il-central-1"
}

variable "name" {
  description = "Prefix for resource names."
  type        = string
  default     = "day00"
}

variable "instance_type" {
  description = "EC2 size for the web server."
  type        = string
  default     = "t3.micro"

  # TODO 2: add a `validation` block that only allows "t3.micro" or "t3.small"
  # (a cost guardrail). Hint: contains([...], var.instance_type)
}

variable "my_ip_cidr" {
  description = "Your public IP as a /32 CIDR, e.g. 203.0.113.7/32. Only this IP can reach the web server."
  type        = string
  # No default on purpose: Terraform reads it from terraform.tfvars, or asks you.
}
