variable "project_name" {
  description = "Project name used for ECR repository naming and tags."
  type        = string
}

variable "environment" {
  description = "Deployment environment (dev or production)."
  type        = string
}

variable "max_image_count" {
  description = "Maximum number of container images to retain in ECR."
  type        = number
  default     = 10
}
