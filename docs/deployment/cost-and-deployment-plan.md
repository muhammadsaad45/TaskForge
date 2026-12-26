# TaskForge AWS Cost & Pre-Deployment Plan (`us-east-1`)

> **Status:** Pre-deployment review (Step 8). **No AWS resources have been created.** Terraform `apply` will not be run without explicit user approval.

## 1. Proposed Resources (`terraform/environments/production` in `us-east-1`)

| Module | AWS Resources | Purpose |
|---|---|---|
| `networking` | VPC (`10.0.0.0/16`), locked default SG, IGW, 1 Public Subnet (`10.0.1.0/24`), Route Table + IGW route, EC2 Security Group (`80`/`443` ingress only) | Isolated network perimeter without paid NAT Gateways |
| `s3_backups` | S3 Bucket (`SSE-S3 AES256`), Public Access Block, Versioning, BucketOwnerEnforced, 14-day Lifecycle expiration, TLS-only Bucket Policy | Encrypted off-host `pg_dump` backups with automatic expiration |
| `ecr` | ECR Repository (`IMMUTABLE` tags, `scan_on_push = true`, `AES256`), Lifecycle policy (retain 10 images) | Private Docker image registry for CI/CD deployments |
| `iam` | EC2 IAM Role + Instance Profile (`AmazonSSMManagedInstanceCore`, scoped ECR pull, S3 backup R/W, CW logs write), GitHub OIDC Provider + Deploy Role (branch-locked to `main`) | Zero long-lived IAM access keys in GitHub or on EC2 |
| `ec2` | 1x Amazon Linux 2023 `t3.micro`, 20 GB encrypted `gp3` EBS volume, IMDSv2 (`hop_limit = 1`), `user_data` Docker + Compose + 1 GB swap bootstrap | Single-host container runtime |
| `monitoring` | CloudWatch Log Group (`/taskforge/production/system`, 7-day retention), EC2 CPU > 85% Metric Alarm (5-min basic metric) | Free-tier-aligned system alerting |

## 2. Monthly Cost Estimate (`us-east-1`)

| Resource | Free Tier / Credit Coverage | Standard `us-east-1` Rate (If Outside Free Tier) | Expected Monthly Cost |
|---|---|---|---|
| **EC2 `t3.micro` (730 hrs/mo)** | Eligible under EC2 Free Tier (750 hrs/mo) or account credits | `~$7.59/month` (`$0.0104/hr`) | **\$0.00** (Free Tier/Credits) |
| **Public IPv4 Address (1 in-use)** | Covered under legacy 750h Free Tier; draws from credits on credit-based plans | `~$3.65/month` (`$0.005/hr`) | **\$0.00** (Free Tier/Credits) |
| **EBS `gp3` 20 GB (Encrypted)** | Within 30 GB EBS Free Tier | `~$1.60/month` (`$0.08/GB-mo`) | **\$0.00** (Free Tier/Credits) |
| **Amazon ECR (< 500 MB)** | 500 MB/month Free Tier | `~$0.05/month` (`$0.10/GB-mo`) | **\$0.00** |
| **Amazon S3 Backups (< 1 GB)** | 5 GB Free Tier (first 12 mos) | `~$0.02/month` (`$0.023/GB-mo`) | **\$0.00** |
| **VPC, IGW, SG, IAM, OIDC, SSM** | Always free | `$0.00` | **\$0.00** |
| **CloudWatch Basic Metrics + 1 Alarm + <5 GB Logs** | Within Free Tier (10 alarms, 5 GB logs) | `$0.00` | **\$0.00** |
| **Total Estimated Monthly Spend** | **Covered by Free Tier / Credits** | **`~$12.91/month` unsubsidized** | **\$0.00/month** |

### Deliberately Excluded Paid Resources
- **NAT Gateway:** Excluded (saves `~$32.85/month` + data processing fees).
- **Application Load Balancer:** Excluded (saves `~$16.43/month` + LCU fees).
- **Amazon RDS:** Excluded (saves `~$12–$15/month` outside Free Tier).
- **AWS KMS Customer-Managed Keys:** Excluded (saves `$1.00/month` per key; free `AES256` used instead).
- **EC2 Detailed Monitoring (1-min):** Excluded (saves `$2.10/month`).

## 3. Security Implications
- Port `22` (SSH) is **never opened**. Administration happens exclusively via **AWS SSM Session Manager**.
- Port `5432` (PostgreSQL) and monitoring UIs (`3000`, `9090`, `3100`) are **never exposed** in the Security Group.
- `http_put_response_hop_limit = 1` blocks Docker containers from accessing the EC2 Instance Metadata Service.
- GitHub Actions uses **OIDC federation** locked to `repo:muhammadsaad45/TaskForge:ref:refs/heads/main`.

## 4. Cleanup / Teardown Procedure

To tear down all AWS resources cleanly at any time:

```powershell
# 1. Destroy Terraform-managed infrastructure
terraform -chdir=terraform/environments/production destroy

# 2. Verify in AWS Console (EC2 Global View, ECR, S3, CloudWatch)
#    Confirm 0 running instances, 0 EBS volumes, 0 public IPs, and 0 S3/ECR remnants.
```

> Note: Production S3 backups have `force_destroy = false` to protect against accidental data loss. Empty the backup bucket intentionally before running `terraform destroy` if you want the bucket removed too.
