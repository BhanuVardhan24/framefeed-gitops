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

variable "db_instance_class" {
  type    = string
  default = "db.t4g.micro"
}

variable "db_engine_version" {
  type    = string
  default = "17"
}

variable "db_name" {
  type    = string
  default = "framefeed"
}

variable "db_username" {
  type    = string
  default = "framefeed_admin"
}

variable "redis_node_type" {
  type    = string
  default = "cache.t4g.micro"
}

variable "redis_engine_version" {
  type    = string
  default = "7.1"
}

variable "media_queue_visibility_timeout" {
  type    = number
  default = 390
}

variable "media_max_receive_count" {
  type    = number
  default = 5
}