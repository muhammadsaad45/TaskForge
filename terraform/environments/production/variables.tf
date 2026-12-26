variable "project_name" {
  description = "Project name used for naming and tagging AWS resources."
  type        = string
  default     = "TaskForge"
}

variable "environment" {
  description = "Deployment environment (dev or production)."
  type        = string
  default     = "production"

  validation {
    condition     = contains(["dev", "production"], var.environment)
    error_message = "environment must be either 'dev' or 'production'."
  }
}

variable "aws_region" {
  description = "AWS region for deployment."
  type        = string
  default     = "us-east-1"

  validation {
    condition     = can(regex("^[a-z]{2}-[a-z]+-[0-9]+$", var.aws_region))
    error_message = "aws_region must be a valid AWS region identifier (e.g., us-east-1)."
  }
}

variable "availability_zone" {
  description = "Availability zone for the single public subnet."
  type        = string
  default     = "us-east-1a"
}

variable "vpc_cidr" {
  description = "VPC CIDR block."
  type        = string
  default     = "10.0.0.0/16"
}

variable "public_subnet_cidr" {
  description = "Public subnet CIDR block."
  type        = string
  default     = "10.0.1.0/24"
}

variable "instance_type" {
  description = "EC2 instance type (restricted to cost-conscious Free Tier / micro classes)."
  type        = string
  default     = "t3.micro"

  validation {
    condition     = contains(["t2.micro", "t3.micro", "t4g.micro", "t3.small"], var.instance_type)
    error_message = "instance_type must be one of: t2.micro, t3.micro, t4g.micro, t3.small."
  }
}

variable "root_volume_size_gb" {
  description = "Root EBS gp3 volume size in GB (kept <= 30 GB Free Tier limit)."
  type        = number
  default     = 20

  validation {
    condition     = var.root_volume_size_gb >= 15 && var.root_volume_size_gb <= 30
    error_message = "root_volume_size_gb must be between 15 and 30 GB."
  }
}

variable "backup_retention_days" {
  description = "S3 backup object retention in days."
  type        = number
  default     = 14

  validation {
    condition     = var.backup_retention_days >= 7 && var.backup_retention_days <= 90
    error_message = "backup_retention_days must be between 7 and 90 days."
  }
}

variable "backup_bucket_name" {
  description = "Optional explicit S3 bucket name for backups; leave null to auto-generate."
  type        = string
  default     = null
}

variable "ecr_max_image_count" {
  description = "Maximum number of container images retained in ECR."
  type        = number
  default     = 10
}

variable "log_retention_days" {
  description = "CloudWatch Logs retention in days."
  type        = number
  default     = 7
}

variable "github_repository" {
  description = "GitHub repository (owner/repo) authorized for OIDC deployment."
  type        = string
  default     = "muhammadsaad45/TaskForge"
}

variable "github_branch" {
  description = "GitHub branch authorized for OIDC deployment."
  type        = string
  default     = "main"
}

variable "create_github_oidc_provider" {
  description = "Set false if the GitHub OIDC provider already exists in this AWS account."
  type        = bool
  default     = true
}

variable "existing_github_oidc_provider_arn" {
  description = "Existing GitHub OIDC provider ARN when create_github_oidc_provider is false."
  type        = string
  default     = null
}
