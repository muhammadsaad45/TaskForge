locals {
  repository_name = "${lower(var.project_name)}-${var.environment}-api"
}

resource "aws_ecr_repository" "app" {
  # checkov:skip=CKV_AWS_136:Using free ECR AES256 encryption instead of a paid KMS CMK ($1.00/month)
  name                 = local.repository_name
  image_tag_mutability = "IMMUTABLE"

  image_scanning_configuration {
    scan_on_push = true
  }

  encryption_configuration {
    encryption_type = "AES256"
  }

  tags = {
    Name = local.repository_name
  }
}

resource "aws_ecr_lifecycle_policy" "app" {
  repository = aws_ecr_repository.app.name

  policy = jsonencode({
    rules = [
      {
        rulePriority = 1
        description  = "Retain only the most recent ${var.max_image_count} images to keep ECR storage minimal"
        selection = {
          tagStatus   = "any"
          countType   = "imageCountMoreThan"
          countNumber = var.max_image_count
        }
        action = {
          type = "expire"
        }
      }
    ]
  })
}
