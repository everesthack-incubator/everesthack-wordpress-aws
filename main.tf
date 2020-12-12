#-------------- Provider AWS ---------------------
provider "aws" {
  region  = var.aws_region
  profile = var.aws_profile
}

#-------------- AWS Key Pairs ---------------------
resource "aws_key_pair" "eh_key_pair" {
  key_name   = "${local.name}_key"
  public_key = var.public_key
}


#-------------- Terraform Backend ---------------------
terraform {
  backend "s3" {
  }
}

locals {
  name = "${var.owner}_${var.environment}"

  tags = {
    Environment = var.environment
    Owner       = var.owner
  }
}
