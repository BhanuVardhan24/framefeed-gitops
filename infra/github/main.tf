terraform {
  required_version = ">= 1.10, < 2.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
  backend "s3" {
    bucket              = "framefeed-tfstate-873655192088-ap-south-1"
    key                 = "framefeed/github/terraform.tfstate"
    region              = "ap-south-1"
    encrypt             = true
    use_lockfile        = true
    allowed_account_ids = ["873655192088"]
  }
}
provider "aws" {
  region              = "ap-south-1"
  allowed_account_ids = ["873655192088"]
  default_tags {
    tags = { Project = "FrameFeed", ManagedBy = "Terraform", Component = "github" }
  }
}
variable "existing_provider" { type = bool }
variable "repo_id" { type = number }
variable "owner_id" { type = number }
locals {
  issuer       = "token.actions.githubusercontent.com"
  provider_arn = var.existing_provider ? data.aws_iam_openid_connect_provider.shared[0].arn : aws_iam_openid_connect_provider.github[0].arn
}
data "aws_ecr_repository" "app" { name = "framefeed/app" }
data "aws_iam_openid_connect_provider" "shared" {
  count = var.existing_provider ? 1 : 0
  url   = "https://${local.issuer}"
}
resource "aws_iam_openid_connect_provider" "github" {
  count          = var.existing_provider ? 0 : 1
  url            = "https://${local.issuer}"
  client_id_list = ["sts.amazonaws.com"]
}
resource "aws_iam_role" "publisher" {
  name = "framefeed-github-ecr-publisher"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Federated = local.provider_arn }
      Action    = "sts:AssumeRoleWithWebIdentity"
      Condition = {
        StringEquals = {
          "${local.issuer}:aud" = "sts.amazonaws.com"
          "${local.issuer}:sub" = [
            "repo:BhanuVardhan24/framefeed-app:ref:refs/heads/main",
            "repo:BhanuVardhan24@${var.owner_id}/framefeed-app@${var.repo_id}:ref:refs/heads/main"
          ]
        }
      }
    }]
  })
}
resource "aws_iam_role_policy" "push" {
  role = aws_iam_role.publisher.id
  name = "framefeed-push-only"
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      { Effect = "Allow", Action = "ecr:GetAuthorizationToken", Resource = "*" },
      {
        Effect   = "Allow"
        Action   = ["ecr:BatchCheckLayerAvailability", "ecr:InitiateLayerUpload", "ecr:UploadLayerPart", "ecr:CompleteLayerUpload", "ecr:PutImage", "ecr:DescribeImages", "ecr:BatchGetImage", "ecr:GetDownloadUrlForLayer"]
        Resource = data.aws_ecr_repository.app.arn
      }
    ]
  })
}
output "publisher_arn" { value = aws_iam_role.publisher.arn }
output "provider_owned" { value = !var.existing_provider }
