# TaskForge

A containerized task-management REST API built with Python and FastAPI, designed as a Cloud & DevOps portfolio project demonstrating containerization, CI/CD, Infrastructure as Code (Terraform), observability, security hardening, and a cost-conscious AWS deployment.

> **Deployment Note:** The AWS architecture is currently in planning/local build stages. No AWS resources have been provisioned by TaskForge yet.

## Current Status

- **Initial Setup:** Complete — Git repository, Python virtual environment, modular FastAPI skeleton, `GET /health`.
- **Milestone 1 (Backend & Database):** Complete — SQLAlchemy 2.0 models (`users`, `projects`, `tasks`), Alembic migrations, Argon2id password hashing, JWT authentication, user-isolated CRUD endpoints, project progress summaries, structured JSON logging, and automated tests.
- **Upcoming:** Docker & Docker Compose (Milestone 2), GitHub Actions CI/CD with OIDC, Terraform AWS infrastructure (single EC2 + Caddy HTTPS + ECR + S3 backups + SSM), and observability (Prometheus, Grafana, Loki, Alloy).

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
├── alembic/              # Database migrations
├── tests/                # Pytest + HTTPX automated test suite
├── .env.example          # Environment variable template (no real secrets)
├── alembic.ini
└── requirements.txt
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

# 2. Install pinned dependencies
python -m pip install --upgrade pip
python -m pip install -r requirements.txt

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

## Automated Tests

```powershell
.\.venv\Scripts\python.exe -m pytest -v
```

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
