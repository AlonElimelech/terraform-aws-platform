terraform {
  required_version = ">= 1.6"

  required_providers {
    aws = {
      source = "hashicorp/aws"
      # TODO 1: pin the provider so any 6.x release is allowed, but never 7.0.
    }
  }
}

# No `profile` here on purpose: the profile comes from the AWS_PROFILE env var,
# so the same code runs on your laptop and in CI (OIDC, Day 9) unchanged.
provider "aws" {
  region = var.region

  default_tags {
    tags = {
      ManagedBy = "terraform"
      Project   = "terraform-lab"
      Lab       = "day-00"
    }
  }
}
