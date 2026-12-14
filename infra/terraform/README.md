# AWS Infrastructure — Terraform

This directory contains Terraform configuration for deploying the DevOps Engineer Assessment application on AWS.

The infrastructure is designed around a secure, single-instance deployment with AWS Systems Manager access and centralized CloudWatch logging.

## Architecture

The Terraform configuration provisions:

- AWS VPC with DNS support.
- Public subnet and Internet Gateway.
- Route table for outbound internet connectivity.
- Security group with no inbound rules.
- EC2 instance running Ubuntu 24.04 LTS.
- IAM role and instance profile for EC2.
- AWS Systems Manager permissions.
- CloudWatch Log Group with configurable retention.
- Encrypted gp3 root EBS volume.
- IMDSv2 enforcement.
- Docker Engine and Docker Compose plugin.
- Application container deployed from GHCR.
- AWS Systems Manager Agent.
- Amazon CloudWatch Agent for bootstrap and Docker logs.

## Security

### Network access

The EC2 security group does not expose SSH or application ports publicly.

The application listens on localhost port 8080 on the EC2 host.

The instance uses AWS Systems Manager Session Manager for administrative access.

The instance requires outbound connectivity for package downloads, GHCR image pulls, and SSM communication.

### Application access

Connect through SSM port forwarding:

```bash
aws ssm start-session \
  --target INSTANCE_ID \
  --document-name AWS-StartPortForwardingSession \
  --parameters '{"portNumber":["8080"],"localPortNumber":["18080"]}'
Access the application at:

http://localhost:18080

Replace INSTANCE_ID with the EC2 instance ID from Terraform outputs.
Environment configuration
Environment-specific configuration files:
- staging.tfvars
- production.tfvars
Default AWS region:

- ap-southeast-1

Review instance sizing, region, storage, and log retention before deployment.
Prerequisites
- Terraform >= 1.9.0
- AWS CLI
- AWS account
- Appropriate AWS IAM permissions
- AWS credentials configured securely
- GHCR application image accessible to the EC2 instance
Local validation
Format the Terraform files:
terraform fmt -recursive infra/terraform
terraform fmt -recursive infra/terraform


Initialize Terraform without configuring a remote backend:
terraform -chdir=infra/terraform init -backend=false


Validate the configuration:
terraform -chdir=infra/terraform validate


Check formatting:
terraform fmt -check -recursive infra/terraform


Deployment
Configure AWS credentials securely before deployment.

Initialize Terraform:

```bash
terraform -chdir=infra/terraform init
```

Review the staging deployment plan:

```bash
terraform -chdir=infra/terraform plan -var-file=staging.tfvars
```

Apply the staging deployment:

```bash
terraform -chdir=infra/terraform apply -var-file=staging.tfvars
```

For production, use:

```bash
terraform -chdir=infra/terraform plan -var-file=production.tfvars
terraform -chdir=infra/terraform apply -var-file=production.tfvars
```

Review Terraform outputs after deployment:

```bash
terraform -chdir=infra/terraform output
```

Terraform state and secrets
- Never commit AWS credentials or application secrets.
- Never commit Terraform state files.
- Keep .terraform/ and state files excluded through .gitignore.
- Configure an encrypted remote backend with state locking before team or production use.
- Protect access to Terraform state because it may contain sensitive infrastructure information.
Deployment status
The Terraform configuration has been formatted and validated locally.

Actual AWS deployment has not yet been tested because AWS account credentials are not configured.
