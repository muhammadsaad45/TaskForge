variable "project_name" {
  description = "Project name used for instance naming and tags."
  type        = string
}

variable "environment" {
  description = "Deployment environment (dev or production)."
  type        = string
}

variable "instance_type" {
  description = "EC2 instance type."
  type        = string
  default     = "t3.micro"
}

variable "ami_id" {
  description = "Optional AMI ID override; if null, resolves latest Amazon Linux 2023 AMI."
  type        = string
  default     = null
}

variable "subnet_id" {
  description = "Subnet ID where the EC2 instance will be launched."
  type        = string
}

variable "security_group_id" {
  description = "Security group ID attached to the EC2 instance."
  type        = string
}

variable "iam_instance_profile_name" {
  description = "IAM instance profile name for SSM, ECR, and S3 backup access."
  type        = string
}

variable "root_volume_size_gb" {
  description = "Root EBS gp3 volume size in GB."
  type        = number
  default     = 20
}
