# TaskForge

[![CI Pipeline](https://github.com/muhammadsaad45/TaskForge/actions/workflows/ci.yml/badge.svg)](https://github.com/muhammadsaad45/TaskForge/actions/workflows/ci.yml)
[![Security Analysis](https://github.com/muhammadsaad45/TaskForge/actions/workflows/security.yml/badge.svg)](https://github.com/muhammadsaad45/TaskForge/actions/workflows/security.yml)

A containerized task-management REST API built with Python and FastAPI, designed as a Cloud & DevOps portfolio project demonstrating containerization, CI/CD, Infrastructure as Code (Terraform), observability, security hardening, and a cost-conscious AWS deployment.

> **Live Deployment:** TaskForge is live on AWS (`us-east-1`, single `t3.micro` EC2 + Caddy HTTPS) at **https://task-forge.duckdns.org/docs**. See [docs/deployment/cost-and-deployment-plan.md](docs/deployment/cost-and-deployment-plan.md) for cost controls and limitations.

## Current Status

- **Initial Setup:** Complete — Git repository, Python virtual environment, modular FastAPI skeleton, `GET /health`.
- **Milestone 1 (Backend & Database):** Complete — SQLAlchemy 2.0 models (`users`, `projects`, `tasks`), Alembic migrations, Argon2id password hashing, JWT authentication, user-isolated CRUD endpoints, project progress summaries, structured JSON logging, and automated tests.
- **Milestone 2 (Docker & Docker Compose):** Complete — Multi-stage non-root `Dockerfile` (`python:3.11-slim-bookworm`, `uid=10001`), `docker-compose.yml` with PostgreSQL 16 (`postgres:16-alpine`), isolated `backend_net` (`internal: true`), persistent `postgres_data` volume, health checks, and verified persistence/recovery.
- **Milestone 3 (CI/CD & Security Scanning):** Complete — GitHub Actions `CI Pipeline` (Ruff lint/format, Pytest, PostgreSQL 16 Alembic migration round-trip, Docker build, non-root UID check, Trivy image scan) and `Security Analysis` (Trivy filesystem/secret/misconfig scan + Checkov Terraform gate).
- **Milestone 4 (Terraform AWS IaC):** Complete — Modular `us-east-1` Terraform (`networking`, `s3_backups`, `ecr`, `iam` with GitHub OIDC, `ec2` with IMDSv2 + SSM, `monitoring`) provisioned live (`i-07d09b317c2f635f4`).
- **Live HTTPS & Production Stack (Steps 10–12):** Complete — Caddy automatic Let's Encrypt HTTPS (`https://task-forge.duckdns.org`), PostgreSQL 16 (`internal: true` network), and FastAPI deployed via AWS SSM (zero SSH port 22).
- **Automated OIDC CI/CD & Rollback (Step 13):** Complete — GitHub Actions authenticates via keyless OIDC to push immutable `sha-*` images to Amazon ECR, deploys via AWS SSM (`scripts/deploy-ec2.sh`), verifies `https://task-forge.duckdns.org/health/db`, and supports one-click rollback (`rollback.yml` / `scripts/rollback-ec2.sh`).
- **Monitoring & Observability (Step 14 / Milestone 5):** Complete — FastAPI Prometheus `/metrics`, Prometheus alert rules, Grafana Alloy log collection, Loki (7-day retention), and pre-provisioned `TaskForge Overview` Grafana dashboard (private-only via SSM port forwarding on EC2).
- **Upcoming:** Automated S3 database backups & restore testing, security audit summary, and failure/recovery incident reports.

## Architecture & Repository Structure

```text
TaskForge/
├── app/
│   ├── api/routes/       # FastAPI routers (health, auth, projects, tasks)
│   ├── core/             # Environment config (pydantic-settings), JSON logging, Argon2/JWT security
│   ├── database/         # SQLAlchemy engine, session lifecycle, Base
│   ├── dependencies/     # Auth dependency (Bearer JWT)
│   ├── models/           # SQLAlchemy ORM models (User, Project, Task)
│   ├── schemas/          # Pydantic request/response schemas
│   ├── services/         # Business logic & owner-scoped queries
│   └── main.py           # App factory, lifespan, request logging, safe error handling
├── .github/workflows/    # GitHub Actions CI & Security pipelines
├── alembic/              # Database migrations
├── docker/               # Multi-stage Dockerfile & PID 1 entrypoint
├── docs/                 # Architecture, CI/CD, security, and observability docs
├── monitoring/           # Prometheus, alerts, Loki, Alloy, and Grafana dashboards
├── scripts/              # EC2 SSM deployment and rollback scripts
├── terraform/            # Modular AWS IaC (us-east-1) + dev/production envs
├── tests/                # Pytest + HTTPX automated test suite
├── .dockerignore
├── .env.example          # Environment variable template (no real secrets)
├── .gitattributes        # Enforces LF line endings for container scripts/configs
├── alembic.ini
├── docker-compose.yml    # Local FastAPI + PostgreSQL 16 stack
├── pyproject.toml        # Ruff & Pytest configuration
├── requirements.txt      # Production runtime dependencies
└── requirements-dev.txt  # Development, test, and lint dependencies
```

## Prerequisites

- Python 3.11+
- Git
- Docker Desktop (for PostgreSQL and containerization)

## Local Setup & Run (Windows PowerShell)

```powershell
# 1. Create and activate the virtual environment
python -m venv .venv
.\.venv\Scripts\Activate.ps1

# 2. Install pinned dependencies (including test and lint tools)
python -m pip install --upgrade pip
python -m pip install -r requirements-dev.txt

# 3. Create your local .env from the template and set strong secrets
Copy-Item .env.example .env
# Generate a 64-char hex JWT secret:
python -c "import secrets; print(secrets.token_hex(32))"

# 4. Run database migrations (requires PostgreSQL running per DATABASE_URL in .env)
alembic upgrade head

# 5. Start the API locally
uvicorn app.main:app --reload
```

Once running:
- Swagger UI: `http://127.0.0.1:8000/docs`
- Liveness check: `http://127.0.0.1:8000/health`
- Database readiness check: `http://127.0.0.1:8000/health/db`

## Run with Docker Compose (Recommended)

```powershell
# 1. Create your local .env from the template and set strong POSTGRES_PASSWORD & JWT_SECRET_KEY
Copy-Item .env.example .env

# 2. Build and start the API + PostgreSQL 16 stack
docker compose up --build

# Or run detached and wait for health checks:
docker compose up -d --build --wait
docker compose ps
docker compose logs -f api

# 3. Stop containers while preserving the persistent postgres_data volume
docker compose down

# 4. Stop containers AND wipe persistent database data (destructive)
docker compose down -v
```

### Container Security & Network Isolation
- **Multi-stage build:** [docker/Dockerfile](docker/Dockerfile) compiles dependencies in a `builder` stage (`python:3.11-slim-bookworm`) and copies only `/opt/venv` and app code into `runtime`.
- **Non-root execution:** The API container runs as `appuser` (`uid=10001`, `gid=10001`) with `no-new-privileges:true` and `init: true`.
- **Network isolation:** `db` (`postgres:16-alpine`) is attached **only** to `backend_net` (`internal: true`) with no published host port (`5432` is never exposed to the host or public network). `api` binds only to `127.0.0.1:8000`.
- **Startup ordering & graceful shutdown:** `api` waits for `db` to pass `pg_isready` (`condition: service_healthy`), runs `alembic upgrade head` via [docker/entrypoint.py](docker/entrypoint.py), and uses `os.execvp` so Uvicorn runs as PID 1 and handles `SIGTERM`.

## Automated Tests & Code Quality

```powershell
.\.venv\Scripts\python.exe -m ruff check .
.\.venv\Scripts\python.exe -m ruff format --check .
.\.venv\Scripts\python.exe -m pytest -v
```

## CI/CD & Security Scanning

Every push and pull request to `main` triggers two least-privilege (`contents: read`) GitHub Actions workflows:
- **[CI Pipeline](file:///c:/Users/XTRA/Documents/Work/TaskForge/.github/workflows/ci.yml):** Runs Ruff lint/format checks, Pytest, an Alembic `upgrade head` -> `downgrade base` -> `upgrade head` round-trip against a live `postgres:16-alpine` service container, builds `docker/Dockerfile`, verifies non-root `uid=10001`, and scans the image with Trivy.
- **[Security Analysis](file:///c:/Users/XTRA/Documents/Work/TaskForge/.github/workflows/security.yml):** Runs Trivy filesystem/secret/Dockerfile misconfiguration scans (also scheduled weekly) and prepares Checkov scanning for `terraform/`.

See [docs/deployment/ci-cd.md](docs/deployment/ci-cd.md) for the full pipeline architecture and OIDC deployment roadmap.

## Terraform AWS Infrastructure (Static Validation Only)

```powershell
terraform fmt -check -recursive terraform
terraform -chdir=terraform/environments/production init -backend=false
terraform -chdir=terraform/environments/production validate
terraform -chdir=terraform/environments/dev init -backend=false
terraform -chdir=terraform/environments/dev validate
```

- **Architecture & Upgrade Plan:** [docs/architecture/aws-architecture.md](docs/architecture/aws-architecture.md)
- **Live HTTPS & EC2 Deployment:** [docs/deployment/https-and-ec2-deployment.md](docs/deployment/https-and-ec2-deployment.md)
- **Monitoring & Observability:** [docs/troubleshooting/monitoring-and-observability.md](docs/troubleshooting/monitoring-and-observability.md)
- **Cost & Pre-Deployment Review:** [docs/deployment/cost-and-deployment-plan.md](docs/deployment/cost-and-deployment-plan.md)
- **Checkov IaC Scan Results (122 passed, 0 failed):** [docs/security/checkov-scan-results.md](docs/security/checkov-scan-results.md)

## API Endpoints

| Method | Endpoint | Auth | Description |
|---|---|---|---|
| `GET` | `/health` | No | Service liveness check |
| `GET` | `/health/db` | No | Database readiness check (`SELECT 1`) |
| `POST` | `/auth/register` | No | Register user (Argon2id hashed password) |
| `POST` | `/auth/login` | No | Authenticate and receive Bearer JWT |
| `GET` | `/auth/me` | Bearer | Get current authenticated user |
| `GET` | `/projects` | Bearer | List projects owned by current user |
| `POST` | `/projects` | Bearer | Create a project |
| `GET` | `/projects/{project_id}` | Bearer | Get project details + progress summary |
| `GET` | `/projects/{project_id}/summary` | Bearer | Get project task progress summary |
| `PUT` | `/projects/{project_id}` | Bearer | Update owned project |
| `DELETE` | `/projects/{project_id}` | Bearer | Delete owned project (cascades tasks) |
| `GET` | `/tasks` | Bearer | List owned tasks (`project_id`, `status`, `priority` filters) |
| `POST` | `/tasks` | Bearer | Create task inside an owned project |
| `GET` | `/tasks/{task_id}` | Bearer | Get owned task |
| `PUT` | `/tasks/{task_id}` | Bearer | Update owned task |
| `DELETE` | `/tasks/{task_id}` | Bearer | Delete owned task |
