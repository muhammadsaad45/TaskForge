# TaskForge Live HTTPS & EC2 Deployment (`us-east-1`)

TaskForge is deployed on an Amazon Linux 2023 `t3.micro` EC2 instance (`i-07d09b317c2f635f4`, `13.220.28.96`) behind **Caddy**, serving automatic Let's Encrypt HTTPS at **https://task-forge.duckdns.org**.

## Production Host Layout (`/opt/taskforge`)

- `/opt/taskforge/repo/` — Cloned repository containing [docker-compose.prod.yml](../../docker-compose.prod.yml) and [docker/Caddyfile](../../docker/Caddyfile).
- `/opt/taskforge/.env` (`chmod 600`) — Host-only production secrets (`POSTGRES_PASSWORD`, `JWT_SECRET_KEY` generated directly on EC2 with `openssl rand -hex`, never committed to Git).
- `/opt/taskforge/backups/` — Staging directory for encrypted PostgreSQL backups before upload to S3.

## Traffic, TLS & Network Isolation

1. **Automatic HTTPS (Caddy):**
   - [docker/Caddyfile](../../docker/Caddyfile) terminates TLS on port `443` using ACME (Let's Encrypt) for `task-forge.duckdns.org` and persists certificates in the `caddy_data` Docker volume across container restarts.
   - HTTP requests on port `80` receive a `308 Permanent Redirect` to `https://task-forge.duckdns.org`.
   - Security headers (`Strict-Transport-Security`, `X-Content-Type-Options: nosniff`, `X-Frame-Options: DENY`, `Referrer-Policy`) are injected on every response, and the `Server` header is stripped.
2. **Three-Tier Docker Network Isolation:**
   - `caddy` (`frontend_net` only) proxies to `api:8000` and has **no network route** to `db`.
   - `api` (`frontend_net` + `backend_net`) runs as non-root `uid=10001` (`appuser`) and binds `127.0.0.1:8000` strictly to EC2 loopback.
   - `db` (`backend_net` with `internal: true`) runs `postgres:16-alpine` with **zero** published host ports and persistent storage in `postgres_data`.
3. **Safe Production Migrations:**
   - `RUN_MIGRATIONS="false"` on the long-running `api` service; Alembic runs as an explicit one-shot `docker compose run --rm api python -m alembic upgrade head` step before `api` is started or replaced.

## Live Verification Endpoints

- Swagger UI: `https://task-forge.duckdns.org/docs`
- Liveness check: `https://task-forge.duckdns.org/health`
- Database readiness check: `https://task-forge.duckdns.org/health/db`
