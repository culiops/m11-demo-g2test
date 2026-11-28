# Checkout stack -- Module 11 [DEMO] (real AWS, culiops-sandbox ONLY).
# The two __PLACEHOLDERS__ are filled in by setup.sh when it builds the demo repo.
terraform {
  required_version = ">= 1.15.0, < 1.17.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.49"
    }
  }

  backend "s3" {
    bucket       = "tf-m11-demo-g2test"
    key          = "checkout/terraform.tfstate"
    region       = "ap-southeast-1"
    use_lockfile = true
  }
}

provider "aws" {
  region = "ap-southeast-1"
}
