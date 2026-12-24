# TaskForge

A containerized task-management REST API built with Python and FastAPI, designed as a Cloud & DevOps portfolio project demonstrating containerization, CI/CD, Infrastructure as Code (Terraform), observability, security hardening, and a cost-conscious AWS Free Tier deployment.

## Current Status

- **Initial Setup (Phase 0):** Complete — Git repository, Python virtual environment, modular FastAPI skeleton, `GET /health` endpoint, and initial test suite.
- **Upcoming:** Local backend & PostgreSQL (Milestone 1), Docker & Docker Compose, GitHub Actions CI/CD with OIDC, Terraform AWS Free Tier infrastructure (single EC2 + Caddy HTTPS + ECR + S3 backups + SSM), and observability (Prometheus, Grafana, Loki, Alloy).

## Prerequisites

- Python 3.11+
- Git
- Docker & Docker Compose (for PostgreSQL and containerization in upcoming milestones)

## Local Setup & Run (Windows PowerShell)

```powershell
# 1. Create and activate the virtual environment
python -m venv .venv
.\.venv\Scripts\Activate.ps1

# 2. Install pinned dependencies
python -m pip install --upgrade pip
python -m pip install -r requirements.txt

# 3. Run automated tests
pytest -v

# 4. Start the API locally
uvicorn app.main:app --reload
```

Once running, verify:
- Health check: `http://127.0.0.1:8000/health`
- Swagger UI: `http://127.0.0.1:8000/docs`
