# TaskForge Monitoring & Observability Guide

TaskForge ships a unified observability stack using **Prometheus** (metrics & alerts), **Grafana Alloy** (Docker log collector), **Grafana Loki** (centralized log store), and **Grafana** (pre-provisioned dashboards) — both locally in [docker-compose.yml](../../docker-compose.yml) and privately on EC2 via [docker-compose.monitoring.yml](../../docker-compose.monitoring.yml).

## 1. Exposed Metrics (`GET /metrics`)

| Metric | Type | Labels | What It Tells You |
|---|---|---|---|
| `http_requests_total` | Counter | `method`, `route`, `status_code` | Request volume and HTTP 2xx/4xx/5xx error rates per normalized route template. |
| `http_request_duration_seconds` | Histogram | `method`, `route` | Request latency distribution (`p50`, `p95`, `p99` via `histogram_quantile`). |
| `http_requests_in_progress` | Gauge | `method` | Currently active in-flight HTTP requests (detects hung requests or saturation). |
| `taskforge_db_up` | Gauge | — | Database readiness (`1` = `SELECT 1` succeeded, `0` = PostgreSQL unreachable). |

> **Security:** Caddy explicitly returns `403 Forbidden` for public requests to `https://task-forge.duckdns.org/metrics`, so internal metrics are only reachable inside `frontend_net` or via loopback.

## 2. Prometheus Alert Rules ([alerts.yml](../../monitoring/prometheus/alerts.yml))

- **`TaskForgeAPIDown`** (`critical`): Fires if `up{job="taskforge-api"} == 0` for `30s`.
- **`TaskForgeDatabaseDown`** (`critical`): Fires if `taskforge_db_up == 0` for `30s`.
- **`TaskForgeHigh5xxErrorRate`** (`warning`): Fires if 5xx responses exceed `5%` of total traffic over 5 minutes for `2m`.
- **`TaskForgeHighLatencyP95`** (`warning`): Fires if 95th-percentile latency exceeds `500ms` for `2m`.

## 3. Centralized Logs (Alloy → Loki)

- [monitoring/alloy/config.alloy](../../monitoring/alloy/config.alloy) discovers running Docker containers via `/var/run/docker.sock`, attaches `compose_service`, `compose_project`, and `container_name` labels, and streams logs to Loki (`http://loki:3100/loki/api/v1/push`).
- [monitoring/loki/loki-config.yml](../../monitoring/loki/loki-config.yml) stores logs using Loki 3 `tsdb` schema `v13` with automatic **7-day (`168h`) retention**.

## 4. Accessing Private Dashboards on AWS EC2 (SSM Port Forwarding)

Grafana (`3000`), Prometheus (`9090`), and Loki (`3100`) bind strictly to `127.0.0.1` on EC2 and are blocked by the AWS Security Group. Open Grafana securely from Windows PowerShell using an SSM tunnel:

```powershell
aws ssm start-session `
  --target i-07d09b317c2f635f4 `
  --document-name AWS-StartPortForwardingSession `
  --parameters "portNumber=3000,localPortNumber=3000" `
  --region us-east-1
```

Then open `http://localhost:3000` and select the **TaskForge → TaskForge Overview** dashboard.
