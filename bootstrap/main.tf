terraform {
  required_version = ">= 1.11"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

# Uses the default AWS CLI profile (user "Alon").
provider "aws" {
  region = "il-central-1"

  default_tags {
    tags = {
      ManagedBy = "terraform"
      Project   = "terraform-lab"
    }
  }
}

# Group that holds the permissions. Users get access by joining it.
resource "aws_iam_group" "terraform_admins" {
  name = "terraform-admins"
}

# ponytail: AdministratorAccess is fine for a personal lab; swap for a least-privilege policy in a real account.
resource "aws_iam_group_policy_attachment" "admin" {
  group      = aws_iam_group.terraform_admins.name
  policy_arn = "arn:aws:iam::aws:policy/AdministratorAccess"
}

# Programmatic-only user: no console password. Access key is created manually in the console.
resource "aws_iam_user" "terraform" {
  name = "terraform"
}

resource "aws_iam_user_group_membership" "terraform" {
  user   = aws_iam_user.terraform.name
  groups = [aws_iam_group.terraform_admins.name]
}

output "user_arn" {
  value = aws_iam_user.terraform.arn
}

output "group_name" {
  value = aws_iam_group.terraform_admins.name
}
