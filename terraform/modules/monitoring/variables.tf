variable "project_name" {
  description = "Project name used for monitoring resource naming and tags."
  type        = string
}

variable "environment" {
  description = "Deployment environment (dev or production)."
  type        = string
}

variable "ec2_instance_id" {
  description = "EC2 instance ID to monitor with CloudWatch CPU alarm."
  type        = string
}

variable "log_retention_days" {
  description = "CloudWatch Logs retention in days (kept short to remain within Free Tier)."
  type        = number
  default     = 7
}
