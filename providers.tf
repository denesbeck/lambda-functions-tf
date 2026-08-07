terraform {
  cloud {
    organization = "arcade-lab"
    workspaces {
      name = "lambda-functions-tf"
    }
  }

  required_version = "~> 1.15.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

# INFO: credentials come from HCP dynamic credentials (TFC_AWS_PROVIDER_AUTH).
provider "aws" {
  region = "eu-central-1"
}

provider "aws" {
  alias  = "us"
  region = "us-east-1"
}
