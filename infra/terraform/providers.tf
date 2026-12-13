variable "aws_region" {
  description = "AWS region for the assessment environment"
  type        = string
  default     = "ap-southeast-1"
}

provider "aws" {
  region = var.aws_region
}
