# Terraform AWS stage

Implement VPC, subnet, route table, security group, EC2, IAM role/instance profile, SSM access, CloudWatch log retention, and S3 remote state with locking in this directory.

Use separate `staging.tfvars` and `production.tfvars`; never commit credentials or state. The first implementation should use a disposable staging environment and be destroyed after validation. Prefer SSM Session Manager over inbound SSH.
