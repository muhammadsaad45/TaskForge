# TaskForge AWS Architecture (`us-east-1`)

> **Deployment Status:** Statically validated and Checkov-scanned via Terraform (`us-east-1`). **No AWS resources have been provisioned yet** pending Step 9 plan and cost approval.

## 1. Phase 1 (Active Target): Cost-Optimized Single-EC2 Architecture

To keep monthly AWS costs as close to **\$0.00** as possible while running a real, HTTPS-secured production-style deployment, Phase 1 uses a single Amazon Linux 2023 EC2 instance (`t3.micro`) running Docker Compose, Caddy (automatic Let's Encrypt HTTPS), FastAPI, PostgreSQL 16, and the local observability stack.

```mermaid
flowchart TB
    User["Internet Users / API Clients"] -->|HTTPS 443 / ACME 80| IGW["Internet Gateway"]
    GH["GitHub Actions (CI/CD)"] -->|OIDC AssumeRoleWithWebIdentity| IAM_GH["GitHub OIDC IAM Role"]
    GH -->|Push Image| ECR["Amazon ECR (Immutable + Scan on Push)"]
    GH -->|ssm:SendCommand| SSM["AWS Systems Manager (SSM)"]

    subgraph VPC["Custom VPC (10.0.0.0/16) — us-east-1"]
        subgraph PublicSubnet["Public Subnet (10.0.1.0/24 — us-east-1a)"]
            IGW --> SG["Security Group (80/443 Inbound Only; No Port 22)"]
            SG --> EC2["EC2 t3.micro (IMDSv2 hop=1, Encrypted gp3 20 GB)"]

            subgraph Docker["Docker Compose on EC2"]
                Caddy["Caddy Reverse Proxy (TLS Termination)"]
                API["FastAPI Container (Non-Root uid 10001)"]
                PG["PostgreSQL 16 (backend_net internal: true)"]
                OBS["Prometheus + Grafana + Loki + Alloy (Localhost/SSM Tunnel Only)"]
                Caddy -->|frontend_net| API
                API -->|backend_net| PG
            end
        end
    end

    EC2 -->|IAM Instance Profile| ECR
    EC2 -->|Encrypted pg_dump Backups| S3["Amazon S3 Backup Bucket (AES256, Versioning, 14d Lifecycle)"]
    EC2 -->|System Logs & CPU Alarm| CW["CloudWatch (7-day retention)"]
    SSM -->|Session Manager / Run Command| EC2
```

### Key Architectural Decisions
- **No SSH Port 22:** Server administration uses **AWS Systems Manager (SSM) Session Manager**, eliminating exposed SSH keys and brute-force attack surfaces.
- **No NAT Gateway (`~\$32.85/mo` saved):** The EC2 instance sits in a public subnet with an Internet Gateway and a strict Security Group allowing only `80` (ACME/HTTPS redirect) and `443` (HTTPS).
- **Private Docker Network for PostgreSQL:** PostgreSQL runs on an `internal: true` Docker bridge network (`backend_net`) with zero host-exposed ports.
- **IMDSv2 (`http_put_response_hop_limit = 1`):** Prevents containers inside Docker from querying the EC2 Instance Metadata Service to steal IAM role credentials.

### Known Limitations of Phase 1
- **Single Point of Failure:** A single EC2 instance in one Availability Zone (`us-east-1a`) is **not** multi-AZ or highly available.
- **Shared Host Resources:** Running FastAPI, PostgreSQL, Caddy, and observability containers on one `t3.micro` (1 GB RAM + 1 GB swap) requires memory discipline.

---

## 2. Terraform Module Dependency Graph

```mermaid
flowchart LR
    NET["modules/networking"] --> EC2["modules/ec2"]
    ECR["modules/ecr"] --> IAM["modules/iam"]
    S3["modules/s3_backups"] --> IAM
    IAM --> EC2
    EC2 --> MON["modules/monitoring"]
```

---

## 3. Phase 2 (Future Optional Upgrade): Multi-AZ Production AWS Architecture

When high availability, managed database failover, and horizontal scaling are required (and higher monthly budget is approved), TaskForge can upgrade to a Multi-AZ managed architecture:

```mermaid
flowchart LR
    DNS["Route 53"] --> ALB["Application Load Balancer (Public Subnets, 2+ AZs)"]
    ALB --> ECS["ECS Fargate Auto Scaling (Private Subnets)"]
    ECS --> ECR2["Amazon ECR"]
    ECS --> RDS["Multi-AZ Amazon RDS PostgreSQL (Isolated DB Subnets)"]
    ECS --> SM["AWS Secrets Manager"]
    ECS --> CW2["CloudWatch Logs & Metrics"]
```

| Upgrade Component | Why Deferred in Phase 1 | Estimated Additional Monthly Cost |
|---|---|---|
| **Application Load Balancer** | Caddy on EC2 handles TLS termination | `~$16–$22/month` |
| **NAT Gateway (1–2 AZs)** | Public subnet + strict SG avoids NAT cost | `~$32–$65/month` |
| **RDS PostgreSQL (`db.t4g.micro`)** | Containerized Postgres + S3 backups | `~$12–$15/month` (outside Free Tier) |
| **ECS Fargate Tasks** | Docker Compose on single EC2 | `~$15–$30/month` |
