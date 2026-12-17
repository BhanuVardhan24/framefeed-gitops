variable "aws_region" {
  type    = string
  default = "ap-south-1"
}

variable "aws_account_id" {
  type    = string
  default = "873655192088"
}

variable "project_name" {
  type    = string
  default = "framefeed"
}

variable "cluster_name" {
  type    = string
  default = "framefeed-mumbai"
}

variable "cluster_version" {
  description = "EKS Kubernetes version"
  type        = string
  default     = "1.36"
}

variable "admin_principal_arn" {
  description = "IAM principal used by the development workstation"
  type        = string

  default = "arn:aws:iam::873655192088:user/Skull_user_manasa"
}

variable "public_access_cidrs" {
  description = "Permitted EKS API public endpoint clients"
  type        = list(string)

  default = [
    "35.154.246.233/32"
  ]
}

variable "node_instance_types" {
  type = list(string)

  default = [
    "t3.large"
  ]
}

variable "node_min_size" {
  type    = number
  default = 2
}

variable "node_desired_size" {
  type    = number
  default = 2
}

variable "node_max_size" {
  type    = number
  default = 4
}

variable "node_disk_size" {
  description = "Worker root disk size in GiB"
  type        = number
  default     = 30
}