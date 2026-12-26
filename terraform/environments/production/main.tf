module "networking" {
  source = "../../modules/networking"

  project_name       = var.project_name
  environment        = var.environment
  vpc_cidr           = var.vpc_cidr
  public_subnet_cidr = var.public_subnet_cidr
  availability_zone  = var.availability_zone
}

module "s3_backups" {
  source = "../../modules/s3_backups"

  project_name   = var.project_name
  environment    = var.environment
  bucket_name    = var.backup_bucket_name
  retention_days = var.backup_retention_days
  force_destroy  = false
}

module "ecr" {
  source = "../../modules/ecr"

  project_name    = var.project_name
  environment     = var.environment
  max_image_count = var.ecr_max_image_count
}

module "iam" {
  source = "../../modules/iam"

  project_name                      = var.project_name
  environment                       = var.environment
  aws_region                        = var.aws_region
  ecr_repository_arn                = module.ecr.repository_arn
  backup_bucket_arn                 = module.s3_backups.bucket_arn
  github_repository                 = var.github_repository
  github_branch                     = var.github_branch
  create_github_oidc_provider       = var.create_github_oidc_provider
  existing_github_oidc_provider_arn = var.existing_github_oidc_provider_arn
}

module "ec2" {
  source = "../../modules/ec2"

  project_name              = var.project_name
  environment               = var.environment
  instance_type             = var.instance_type
  subnet_id                 = module.networking.public_subnet_id
  security_group_id         = module.networking.ec2_security_group_id
  iam_instance_profile_name = module.iam.ec2_instance_profile_name
  root_volume_size_gb       = var.root_volume_size_gb
}

module "monitoring" {
  source = "../../modules/monitoring"

  project_name       = var.project_name
  environment        = var.environment
  ec2_instance_id    = module.ec2.instance_id
  log_retention_days = var.log_retention_days
}
