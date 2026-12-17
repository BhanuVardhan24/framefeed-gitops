data "terraform_remote_state" "cluster" {
  backend = "s3"

  config = {
    bucket = "framefeed-tfstate-873655192088-ap-south-1"
    key    = "framefeed/cluster/terraform.tfstate"
    region = "ap-south-1"
  }
}

data "terraform_remote_state" "data" {
  backend = "s3"

  config = {
    bucket = "framefeed-tfstate-873655192088-ap-south-1"
    key    = "framefeed/data/terraform.tfstate"
    region = "ap-south-1"
  }
}

locals {
  cluster_name = data.terraform_remote_state.cluster.outputs.cluster_name

  raw_bucket_arn = data.terraform_remote_state.data.outputs.raw_bucket_arn

  derived_bucket_arn = data.terraform_remote_state.data.outputs.derived_bucket_arn

  queue_arn = data.terraform_remote_state.data.outputs.media_queue_arn

  table_arn = data.terraform_remote_state.data.outputs.upload_table_arn

  runtime_secret_arn = data.terraform_remote_state.data.outputs.runtime_secret_arn

  master_secret_arn = data.terraform_remote_state.data.outputs.postgres_master_secret_arn
}