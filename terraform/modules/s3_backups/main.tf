locals {
  name_prefix = "${lower(var.project_name)}-${var.environment}"
}

resource "aws_s3_bucket" "backups" {
  # checkov:skip=CKV_AWS_145:Using free SSE-S3 AES256 encryption instead of a paid KMS CMK ($1.00/month)
  # checkov:skip=CKV_AWS_144:Cross-region replication disabled for single-region cost-optimized portfolio deployment
  # checkov:skip=CKV_AWS_18:Separate S3 access-log bucket omitted to avoid secondary storage overhead
  # checkov:skip=CKV2_AWS_62:S3 event notifications not required for scheduled pg_dump backup archive
  bucket        = var.bucket_name
  bucket_prefix = var.bucket_name == null ? "${local.name_prefix}-backups-" : null
  force_destroy = var.force_destroy

  tags = {
    Name = "${local.name_prefix}-backups"
  }
}

resource "aws_s3_bucket_ownership_controls" "backups" {
  bucket = aws_s3_bucket.backups.id

  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

resource "aws_s3_bucket_public_access_block" "backups" {
  bucket = aws_s3_bucket.backups.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_versioning" "backups" {
  bucket = aws_s3_bucket.backups.id

  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "backups" {
  bucket = aws_s3_bucket.backups.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_lifecycle_configuration" "backups" {
  bucket = aws_s3_bucket.backups.id

  rule {
    id     = "expire-old-backups"
    status = "Enabled"

    filter {}

    expiration {
      days = var.retention_days
    }

    noncurrent_version_expiration {
      noncurrent_days = var.retention_days
    }

    abort_incomplete_multipart_upload {
      days_after_initiation = 7
    }
  }
}

data "aws_iam_policy_document" "enforce_tls" {
  statement {
    sid     = "DenyInsecureTransport"
    effect  = "Deny"
    actions = ["s3:*"]

    principals {
      type        = "*"
      identifiers = ["*"]
    }

    resources = [
      aws_s3_bucket.backups.arn,
      "${aws_s3_bucket.backups.arn}/*",
    ]

    condition {
      test     = "Bool"
      variable = "aws:SecureTransport"
      values   = ["false"]
    }
  }
}

resource "aws_s3_bucket_policy" "enforce_tls" {
  bucket = aws_s3_bucket.backups.id
  policy = data.aws_iam_policy_document.enforce_tls.json

  depends_on = [aws_s3_bucket_public_access_block.backups]
}
