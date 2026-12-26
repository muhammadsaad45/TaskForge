terraform {
  required_version = ">= 1.6.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }

  # Optional remote state backend (keep local during initial zero-cost setup;
  # uncomment and configure an S3 bucket if migrating to team/remote state):
  # backend "s3" {
  #   bucket       = "your-taskforge-tfstate-bucket"
  #   key          = "production/terraform.tfstate"
  #   region       = "us-east-1"
  #   encrypt      = true
  #   use_lockfile = true
  # }
}
