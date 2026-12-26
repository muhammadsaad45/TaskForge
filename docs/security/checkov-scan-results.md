# Checkov Terraform Security Scan Results (Milestone 4)

Static Infrastructure-as-Code security analysis was executed locally against `terraform/` using Checkov `3.4.17` (`checkov -d terraform --compact --quiet`) and is enforced on every push/PR in [.github/workflows/security.yml](../../.github/workflows/security.yml).

## Summary

- **Passed checks:** `122`
- **Failed checks:** `0`
- **Documented skips:** `28` (across `dev` and `production` environments)

## Enforced Security Controls (Verified Passed)

- **No hardcoded credentials:** `CKV_AWS_41` (provider), `CKV_AWS_46` (EC2 `user_data`).
- **EC2 hardening:** IMDSv2 enforced (`CKV_AWS_79`, `http_tokens = "required"`, `http_put_response_hop_limit = 1`), encrypted `gp3` EBS root volume (`CKV_AWS_8`), EBS optimization enabled (`CKV_AWS_135`), zero SSH port 22 ingress.
- **Networking:** Default VPC security group locked down (`CKV2_AWS_12`), public subnet `map_public_ip_on_launch = false` (`CKV_AWS_130`), explicit descriptions on all SG rules (`CKV_AWS_23`).
- **S3 Backup Bucket:** All 4 Public Access Block flags enabled, `BucketOwnerEnforced`, versioning enabled, `AES256` encryption, 14-day lifecycle expiration, and TLS-only bucket policy (`aws:SecureTransport = false` denied).
- **ECR:** Immutable image tags (`CKV_AWS_51`), scan on push (`CKV_AWS_163`), `AES256` encryption, lifecycle retention policy.
- **IAM & GitHub OIDC:** Least-privilege policies scoped to specific ECR/S3/CloudWatch ARNs, OIDC trust policy locked to `repo:muhammadsaad45/TaskForge:ref:refs/heads/main` (`CKV_AWS_358`).

## Documented Skips (Cost & Architecture Justifications)

| Check ID | Resource | Justification |
|---|---|---|
| `CKV2_AWS_11` | `aws_vpc.main` | VPC Flow Logs disabled by default to avoid CloudWatch/S3 log ingestion costs on a zero-budget deployment. |
| `CKV_AWS_260` | `aws_security_group.ec2` & `http_acme` rule | Port `80` ingress required strictly for Caddy ACME HTTP-01 TLS validation and automatic `308` redirect to HTTPS (`443`). |
| `CKV2_AWS_5` | `aws_security_group.ec2` | Cross-module false positive: attached to `aws_instance.app` in `modules/ec2` via `var.security_group_id`. |
| `CKV_AWS_88` | `aws_instance.app` | Single-EC2 architecture terminates HTTPS via Caddy directly on EC2 to avoid paid ALB (`~$16/mo`) and NAT Gateway (`~$32/mo`). |
| `CKV_AWS_126` | `aws_instance.app` | Detailed 1-minute CloudWatch monitoring costs `$2.10/mo`; free 5-minute basic metrics + local Prometheus/Alloy are used instead. |
| `CKV_AWS_136` | `aws_ecr_repository.app` | Uses free `AES256` encryption instead of a paid KMS CMK (`$1.00/mo`). |
| `CKV_AWS_145` | `aws_s3_bucket.backups` | Uses free SSE-S3 `AES256` encryption instead of a paid KMS CMK (`$1.00/mo`). |
| `CKV_AWS_144` | `aws_s3_bucket.backups` | Cross-region replication disabled for single-region (`us-east-1`) cost-optimized deployment. |
| `CKV_AWS_18` | `aws_s3_bucket.backups` | Separate S3 access-log bucket omitted to avoid secondary storage overhead. |
| `CKV2_AWS_62` | `aws_s3_bucket.backups` | S3 event notifications not required for scheduled `pg_dump` backup archives. |
| `CKV_AWS_338` | `aws_cloudwatch_log_group.system` | 7-day retention selected instead of 365 days to remain within AWS Free Tier 5 GB CloudWatch Logs allowance. |
| `CKV_AWS_158` | `aws_cloudwatch_log_group.system` | Uses default CloudWatch encryption instead of a paid KMS CMK (`$1.00/mo`). |
| `CKV_AWS_355` / `CKV_AWS_290` | `ec2_workload` & `github_actions_deploy` IAM policies | `ecr:GetAuthorizationToken` does not support resource-level ARNs in AWS IAM (all other ECR/S3/SSM/Logs actions are resource-scoped). |
