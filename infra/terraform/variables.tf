variable "aws_region" {
  type    = string
  default = "ap-southeast-1"
}

variable "environment" {
  type        = string
  description = "Environment name, for example staging or production"
  validation {
    condition     = contains(["staging", "production"], var.environment)
    error_message = "environment must be staging or production."
  }
}

variable "instance_type" {
  type    = string
  default = "t3.small"
}
