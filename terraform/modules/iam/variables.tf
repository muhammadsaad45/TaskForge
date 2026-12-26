variable "project_name" {
  description = "Project name used for IAM resource naming and tags."
  type        = string
}

variable "environment" {
  description = "Deployment environment (dev or production)."
  type        = string
}

variable "aws_region" {
  description = "AWS region for scoped IAM permissions."
  type        = string
}

variable "ecr_repository_arn" {
  description = "ARN of the TaskForge ECR repository."
  type        = string
}

variable "backup_bucket_arn" {
  description = "ARN of the S3 backup bucket."
  type        = string
}

variable "github_repository" {
  description = "GitHub repository allowed to assume the OIDC deployment role (owner/repo)."
  type        = string
}

variable "github_branch" {
  description = "GitHub branch allowed to assume the OIDC deployment role."
  type        = string
  default     = "main"
}

variable "create_github_oidc_provider" {
  description = "Whether to create the GitHub Actions OIDC identity provider in AWS IAM."
  type        = bool
  default     = true
}

variable "existing_github_oidc_provider_arn" {
  description = "Existing GitHub OIDC provider ARN if create_github_oidc_provider is false."
  type        = string
  default     = null
}
