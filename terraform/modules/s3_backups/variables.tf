variable "project_name" {
  description = "Project name used for bucket naming and tags."
  type        = string
}

variable "environment" {
  description = "Deployment environment (dev or production)."
  type        = string
}

variable "bucket_name" {
  description = "Optional explicit globally unique S3 bucket name. If null, bucket_prefix is used."
  type        = string
  default     = null
}

variable "retention_days" {
  description = "Number of days to retain database backups before expiration."
  type        = number
  default     = 14
}

variable "force_destroy" {
  description = "Allow Terraform destroy to delete non-empty backup bucket (false in production)."
  type        = bool
  default     = false
}
