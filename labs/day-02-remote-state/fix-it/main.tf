# Day 2 fix-it: this code has 6 bugs. Find and fix them without AI (see ../README.md, Step 1).
# Plan only, never apply. Cost: $0.

terraform {
  required_version = ">= 1.11"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

provider "aws" {
  region = "il-central-1"
}

variable "bucket_name" {
  description = "Name of the state bucket. Must start with tfstate-."
  type        = string

  validation {
    condition     = startswith(var.bucket_name, "tfstate-")
    error_message = "bucket_name must start with tfstate-."
  }
}

variable "teams" {
  description = "Teams that keep their state in the bucket."
  type        = list(string)
  default     = ["payments", "search"]
}

data "aws_iam_policy_document" "state_access" {
  for_each = toset(var.teams)

  statement {
    sid       = "ListStateBucket"
    actions   = ["s3:ListBucket"]
    resources = ["arn:aws:s3:::${var.bucket_name}"]
  }

  statement {
    sid       = "ReadWriteStateAndLock"
    actions   = ["s3:GetObject", "s3:PutObject", "s3:DeleteObject"]
    resources = ["arn:aws:s3:::${var.bucket_name}/${each.key}/*"]
  }
}

resource "aws_iam_policy" "state_access" {
  for_each = toset(var.teams)

  name   = "tfstate-${each.key}"
  policy = data.aws_iam_policy_document.state_access[each.key].json
}

output "policy_arns" {
  value       = { for team, policy in aws_iam_policy.state_access : team => policy.arn }
  description = "Policy ARN for each team."
}
