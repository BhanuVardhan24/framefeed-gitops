provider "aws" {
  region = "ap-south-1"

  allowed_account_ids = [
    "873655192088"
  ]

  default_tags {
    tags = {
      Project     = "FrameFeed"
      Environment = "production"
      ManagedBy   = "Terraform"
      Component   = "workload-identity"
      Owner       = "BhanuVardhan"
    }
  }
}