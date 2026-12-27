# TaskForge CI/CD Pipeline

TaskForge uses **GitHub Actions** to automate code-quality checks, unit/integration testing, PostgreSQL migration verification, container builds, and security scanning on every push and pull request targeting `main`.

## Pipeline Architecture

```mermaid
flowchart LR
    A["Git Push / PR to main"] --> B["lint-and-test (Ubuntu + Postgres 16)"]
    B --> B1["Ruff Lint & Format"]
    B1 --> B2["Pytest Suite"]
    B2 --> B3["Alembic Round-Trip on Postgres 16"]
    B3 --> C["docker-and-trivy"]
    C --> C1["Docker Build (Multi-Stage)"]
    C1 --> C2["Verify Non-Root UID 10001"]
    C2 --> C3["Trivy Image Scan & Artifact"]
    C3 --> E["deploy-to-aws (main push only)"]
    E --> E1["GitHub OIDC -> IAM Role"]
    E1 --> E2["Build & Push sha-SHA to ECR"]
    E2 --> E3["SSM Run Command: scripts/deploy-ec2.sh"]
    E3 --> E4["Alembic Migrate + Compose Up + /health/db"]

    A --> D["Security Analysis Workflow"]
    D --> D1["Trivy FS Scan (vuln, secret, misconfig)"]
    D --> D2["Checkov Terraform IaC Scan"]
```

## Workflows

### 1. CI Pipeline (`.github/workflows/ci.yml`)
- **Triggers:** `push` and `pull_request` to `main`, plus manual `workflow_dispatch`.
- **Permissions:** Least-privilege `contents: read` only.
- **Concurrency:** Cancels superseded PR runs automatically while never cancelling in-progress `main` runs.
- **Job 1 — `lint-and-test`:**
  - Spins up an ephemeral `postgres:16-alpine` service container with `pg_isready` health checks.
  - Installs `requirements-dev.txt` with pip caching.
  - Runs `ruff check .` and `ruff format --check .` to catch syntax bugs, unused imports, and formatting drift.
  - Runs `pytest -v`.
  - Runs `alembic upgrade head`, `alembic downgrade base`, and `alembic upgrade head` against PostgreSQL 16 to verify both forward and rollback migrations.
- **Job 2 — `docker-and-trivy` (`needs: lint-and-test`):**
  - Only runs if `lint-and-test` succeeds (avoiding wasted container builds on broken code).
  - Builds `docker/Dockerfile` and tags it with `${{ github.sha }}`.
  - Verifies the runtime user UID inside the container is `10001` (`appuser`), failing the build if the container ever reverts to `root`.
  - Scans the built image with Trivy, publishes the table to the GitHub Actions Job Summary, uploads `trivy-image-report.txt` as a 30-day artifact, and fails on fixable `CRITICAL` or `HIGH` CVEs.
- **Job 3 — `deploy-to-aws` (`needs: docker-and-trivy`, `main` pushes only):**
  - Uses `permissions: id-token: write` to exchange a short-lived GitHub OIDC JWT for temporary AWS STS credentials via `aws-actions/configure-aws-credentials@v6` (zero stored AWS access keys).
  - Builds and pushes an immutable `sha-<commit>` image to Amazon ECR.
  - Invokes [scripts/deploy-ec2.sh](../../scripts/deploy-ec2.sh) on EC2 via **AWS Systems Manager (`ssm:SendCommand`)** — zero SSH port 22 access.
  - Runs `alembic upgrade head` safely before replacing `api`, updates `docker-compose.prod.yml`, verifies `http://127.0.0.1:8000/health/db`, automatically triggers [scripts/rollback-ec2.sh](../../scripts/rollback-ec2.sh) if local health checks fail, and verifies `https://task-forge.duckdns.org/health/db` externally.

### 2. Production Rollback (`.github/workflows/rollback.yml`)
- **Trigger:** Manual `workflow_dispatch` with an optional `target_image` ECR URI (defaults to `/opt/taskforge/.previous_good_image` on EC2).
- **Execution:** Authenticates via GitHub OIDC, runs [scripts/rollback-ec2.sh](../../scripts/rollback-ec2.sh) via AWS SSM, and verifies `https://task-forge.duckdns.org/health/db` returns `"connected"`.

### 3. Security Analysis (`.github/workflows/security.yml`)
- **Triggers:** `push` / `pull_request` to `main`, weekly Monday `06:00 UTC` schedule (catches newly disclosed CVEs even without new commits), and `workflow_dispatch`.
- **`trivy-repo-scan`:** Scans the repository filesystem for dependency vulnerabilities, leaked secrets, and Dockerfile misconfigurations (`scanners: vuln,secret,misconfig`).
- **`terraform-iac-scan`:** Runs Checkov against `terraform/` once Milestone 4 Terraform modules are added.

## Security & Cost Controls
- **Zero long-lived AWS credentials:** No `AWS_ACCESS_KEY_ID` or `AWS_SECRET_ACCESS_KEY` secrets are stored in GitHub. When automated deployment is added in a later milestone, it will use **GitHub OIDC** federation to assume a narrowly scoped IAM role for Amazon ECR + AWS Systems Manager (SSM).
- **Zero paid GitHub features:** Uses standard `ubuntu-latest` runners and artifact retention within GitHub's free tier for public repositories.
