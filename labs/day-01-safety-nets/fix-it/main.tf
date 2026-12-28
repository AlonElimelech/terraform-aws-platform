# Day 1 fix-it: this code has 6 bugs. Find and fix them without AI (see ../README.md, Step 1).
# Plan only, never apply. Cost: $0.

terraform {
  required_version = ">= 1.6"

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

variable "environment" {
  description = "Which environment this bucket belongs to."
  type        = string

  validation {
    condition     = contains(["dev", "prod"], var.environment)
    error_message = "environment must be either dev or prod."
  }
}

data "aws_caller_identity" "current" {
}

resource "aws_s3_bucket" "this" {
  bucket = "fixit-${var.environment}-${data.aws_caller_identity.current.account_id}"
}

resource "aws_s3_bucket_versioning" "this" {
  bucket = aws_s3_bucket.this.id

  versioning_configuration {
    status = var.environment == "prod" ? "Enabled" : "Suspended"
  }
}

output "bucket_arn" {
  description = "ARN of the bucket."
  value       = aws_s3_bucket.this.arn
}
