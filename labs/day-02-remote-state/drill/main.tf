# Day 2 drill: a tiny state to lock and unlock (see ../README.md, Step 6).
# terraform_data creates nothing in AWS. Cost: $0.

terraform {
  required_version = ">= 1.11"

  # Partial configuration: the bucket name is passed at init with -backend-config.
  backend "s3" {
    key          = "labs/day-02-drill/terraform.tfstate"
    region       = "il-central-1"
    encrypt      = true
    use_lockfile = true
  }
}

resource "terraform_data" "demo" {
  input = "lock me"
}
