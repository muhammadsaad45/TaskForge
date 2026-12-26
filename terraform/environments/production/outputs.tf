output "vpc_id" {
  description = "VPC ID."
  value       = module.networking.vpc_id
}

output "ec2_instance_id" {
  description = "EC2 instance ID for SSM Session Manager access."
  value       = module.ec2.instance_id
}

output "ec2_public_ip" {
  description = "Public IPv4 address of the EC2 host."
  value       = module.ec2.public_ip
}

output "ecr_repository_url" {
  description = "ECR repository URL for TaskForge API images."
  value       = module.ecr.repository_url
}

output "backup_bucket_name" {
  description = "S3 bucket name for PostgreSQL backups."
  value       = module.s3_backups.bucket_id
}

output "github_actions_role_arn" {
  description = "IAM role ARN assumed by GitHub Actions via OIDC."
  value       = module.iam.github_actions_role_arn
}

output "cloudwatch_log_group_name" {
  description = "CloudWatch Log Group name for system logs."
  value       = module.monitoring.log_group_name
}
