data "terraform_remote_state" "network" {
  backend = "s3"

  config = {
    bucket = "framefeed-tfstate-873655192088-ap-south-1"

    key = "framefeed/network/terraform.tfstate"

    region = var.aws_region
  }
}

locals {
  vpc_id = data.terraform_remote_state.network.outputs.vpc_id

  app_subnet_ids = data.terraform_remote_state.network.outputs.app_subnet_ids

  app_client_security_group_id = data.terraform_remote_state.network.outputs.app_client_security_group_id
}