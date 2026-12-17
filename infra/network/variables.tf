variable "aws_region" {
  description = "AWS deployment region"
  type        = string
  default     = "ap-south-1"
}

variable "aws_account_id" {
  description = "FrameFeed AWS account"
  type        = string
  default     = "873655192088"
}

variable "project_name" {
  description = "Project resource prefix"
  type        = string
  default     = "framefeed"
}

variable "cluster_name" {
  description = "Future EKS cluster name"
  type        = string
  default     = "framefeed-mumbai"
}

variable "vpc_cidr" {
  description = "FrameFeed VPC CIDR"
  type        = string
  default     = "10.60.0.0/16"
}

variable "subnets" {
  description = "Subnet configuration by availability zone"

  type = map(object({
    az          = string
    public_cidr = string
    app_cidr    = string
    data_cidr   = string
  }))

  default = {
    a = {
      az          = "ap-south-1a"
      public_cidr = "10.60.0.0/24"
      app_cidr    = "10.60.16.0/20"
      data_cidr   = "10.60.48.0/24"
    }

    b = {
      az          = "ap-south-1b"
      public_cidr = "10.60.1.0/24"
      app_cidr    = "10.60.32.0/20"
      data_cidr   = "10.60.49.0/24"
    }
  }
}