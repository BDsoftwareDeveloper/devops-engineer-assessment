output "vpc_id" {
  description = "ID of the assessment VPC"
  value       = aws_vpc.main.id
}

output "public_subnet_id" {
  description = "ID of the public subnet"
  value       = aws_subnet.public.id
}

output "security_group_id" {
  description = "Application security group ID"
  value       = aws_security_group.app.id
}

output "instance_id" {
  description = "EC2 instance ID"
  value       = aws_instance.app.id
}

output "instance_public_ip" {
  description = "Public IP address of the EC2 instance"
  value       = aws_instance.app.public_ip
}

output "cloudwatch_log_group" {
  description = "Application CloudWatch log group"
  value       = aws_cloudwatch_log_group.app.name
}

output "ssm_port_forward_command" {
  description = "Command to access the application through SSM port forwarding"
  value       = "aws ssm start-session --target ${aws_instance.app.id} --document-name AWS-StartPortForwardingSession --parameters '{\"portNumber\":[\"${var.app_port}\"],\"localPortNumber\":[\"18080\"]}'"
}
