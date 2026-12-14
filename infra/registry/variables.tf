variable "aws_region" {
  description = "AWS deployment region"
  type        = string
  default     = "ap-south-1"
}

variable "aws_account_id" {
  description = "FrameFeed AWS account ID"
  type        = string
  default     = "873655192088"
}

variable "repository_name" {
  description = "FrameFeed ECR repository name"
  type        = string
  default     = "framefeed/app"
}

variable "image_retention_count" {
  description = "Number of recent images retained"
  type        = number
  default     = 10

  validation {
    condition     = var.image_retention_count >= 1
    error_message = "At least one image must be retained."
  }
}