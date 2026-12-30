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

# INFO: the run role policies authorize on this tag.
locals {
  default_tags = {
    platform = "lambda-functions"
  }
}

# INFO: credentials come from HCP dynamic credentials (TFC_AWS_PROVIDER_AUTH).
provider "aws" {
  region = "eu-central-1"

  default_tags {
    tags = local.default_tags
  }
}

provider "aws" {
  alias  = "us"
  region = "us-east-1"

  default_tags {
    tags = local.default_tags
  }
}
