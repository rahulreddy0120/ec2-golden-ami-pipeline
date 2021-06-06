terraform {

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }
  backend "s3" {
    bucket  = "golden-amis-sharedservices-east-terraform-statefiles"
    key     = "cloud-foundation/golden-amis.tfstate"
    region  = "us-east-1"
    encrypt = true
  }
}
