terraform {
  backend "s3" {
    bucket = "framefeed-tfstate-873655192088-ap-south-1"

    key = "framefeed/cluster/terraform.tfstate"

    region = "ap-south-1"

    encrypt      = true
    use_lockfile = true

    allowed_account_ids = [
      "873655192088"
    ]
  }
}