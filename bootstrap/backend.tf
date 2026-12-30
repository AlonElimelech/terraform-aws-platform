# creating s3 backend for terraform state
terraform {
  backend "s3" {
    bucket       = "tfstate-3cc12e21720e0fde5453340bb7"
    key          = "bootstrap/terraform.tfstate"
    region       = "il-central-1"
    encrypt      = true
    use_lockfile = true
  }
}