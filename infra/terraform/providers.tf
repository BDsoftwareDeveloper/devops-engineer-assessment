provider "aws" {
  region = var.aws_region

  default_tags {
    tags = {
      Project     = "devops-engineer-assessment"
      Environment = var.environment
      ManagedBy   = "Terraform"
    }
  }
}
