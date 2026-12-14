variable "aws_region" {
  description = "AWS region for the assessment environment"
  type        = string
  default     = "ap-southeast-1"
}

variable "environment" {
  description = "Environment name"
  type        = string

  validation {
    condition     = contains(["staging", "production"], var.environment)
    error_message = "environment must be staging or production."
  }
}

variable "instance_type" {
  description = "EC2 instance type"
  type        = string
  default     = "t3.small"
}

variable "root_volume_size" {
  description = "EC2 root volume size in GiB"
  type        = number
  default     = 20
}


variable "app_image" {
  description = "Container image deployed to EC2"
  type        = string
  default     = "ghcr.io/bdsoftwaredeveloper/devops-engineer-assessment:latest"
}

variable "app_port" {
  description = "Application container port"
  type        = number
  default     = 8080
}

variable "log_retention_days" {
  description = "CloudWatch log retention in days"
  type        = number
  default     = 14
}

variable "vpc_cidr" {
  description = "VPC IPv4 CIDR"
  type        = string
  default     = "10.20.0.0/16"
}

variable "subnet_cidr" {
  description = "Public subnet IPv4 CIDR"
  type        = string
  default     = "10.20.1.0/24"
}