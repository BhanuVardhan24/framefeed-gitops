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

  data_subnet_ids = data.terraform_remote_state.network.outputs.data_subnet_ids

  postgres_security_group_id = data.terraform_remote_state.network.outputs.postgres_security_group_id

  redis_security_group_id = data.terraform_remote_state.network.outputs.redis_security_group_id

  raw_bucket_name = "${var.project_name}-raw-${var.aws_account_id}-${var.aws_region}"

  derived_bucket_name = "${var.project_name}-derived-${var.aws_account_id}-${var.aws_region}"
}