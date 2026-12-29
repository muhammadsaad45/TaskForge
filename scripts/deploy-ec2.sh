#!/usr/bin/env bash
set -euo pipefail

if [ "$#" -lt 1 ]; then
  echo "Usage: $0 <new_image_uri> [git_sha]" >&2
  exit 1
fi

NEW_IMAGE="$1"
GIT_SHA="${2:-manual}"
AWS_REGION="${AWS_REGION:-us-east-1}"

APP_DIR="/opt/taskforge"
REPO_DIR="${APP_DIR}/repo"
ENV_FILE="${APP_DIR}/.env"
COMPOSE_FILE="${REPO_DIR}/docker-compose.prod.yml"
MONITORING_COMPOSE_FILE="${REPO_DIR}/docker-compose.monitoring.yml"
PREV_FILE="${APP_DIR}/.previous_good_image"
CURR_FILE="${APP_DIR}/.current_good_image"
DEPLOY_LOG="${APP_DIR}/deploy.log"

mkdir -p "${APP_DIR}"
exec > >(tee -a "${DEPLOY_LOG}") 2>&1

echo "============================================================"
echo "[$(date -u +"%Y-%m-%dT%H:%M:%SZ")] Starting deployment sha=${GIT_SHA} image=${NEW_IMAGE}"

if [ ! -f "${ENV_FILE}" ]; then
  echo "ERROR: ${ENV_FILE} not found" >&2
  exit 1
fi

if ! grep -q "^GRAFANA_ADMIN_USER=" "${ENV_FILE}"; then
  echo "GRAFANA_ADMIN_USER=admin" >> "${ENV_FILE}"
fi
if ! grep -q "^GRAFANA_ADMIN_PASSWORD=" "${ENV_FILE}"; then
  echo "GRAFANA_ADMIN_PASSWORD=$(openssl rand -hex 16)" >> "${ENV_FILE}"
fi
chmod 600 "${ENV_FILE}"

CURRENT_IMAGE=""
if grep -q "^TASKFORGE_IMAGE=" "${ENV_FILE}"; then
  CURRENT_IMAGE="$(grep "^TASKFORGE_IMAGE=" "${ENV_FILE}" | head -n 1 | cut -d '=' -f 2-)"
fi

if [ -n "${CURRENT_IMAGE}" ] && [ "${CURRENT_IMAGE}" != "${NEW_IMAGE}" ]; then
  echo "${CURRENT_IMAGE}" > "${PREV_FILE}"
  echo "Recorded previous good image: ${CURRENT_IMAGE}"
fi

set_env_image() {
  local target_img="$1"
  local tmp_env
  tmp_env="$(mktemp)"
  awk -v img="${target_img}" '
    BEGIN { updated = 0 }
    /^TASKFORGE_IMAGE=/ { print "TASKFORGE_IMAGE=" img; updated = 1; next }
    { print }
    END { if (!updated) print "TASKFORGE_IMAGE=" img }
  ' "${ENV_FILE}" > "${tmp_env}"
  mv "${tmp_env}" "${ENV_FILE}"
  chmod 600 "${ENV_FILE}"
}

ECR_REGISTRY="$(echo "${NEW_IMAGE}" | cut -d '/' -f 1)"
echo "Logging in to ECR registry ${ECR_REGISTRY} (${AWS_REGION})..."
aws ecr get-login-password --region "${AWS_REGION}" \
  | docker login --username AWS --password-stdin "${ECR_REGISTRY}" >/dev/null

echo "Pulling image ${NEW_IMAGE}..."
docker pull "${NEW_IMAGE}"

echo "Ensuring database service is healthy..."
docker compose --env-file "${ENV_FILE}" -f "${COMPOSE_FILE}" up -d --wait db

set_env_image "${NEW_IMAGE}"

echo "Applying Alembic database migrations..."
if ! docker compose --env-file "${ENV_FILE}" -f "${COMPOSE_FILE}" run --rm api python -m alembic upgrade head; then
  echo "ERROR: Alembic migration failed. Restoring TASKFORGE_IMAGE in .env..." >&2
  if [ -n "${CURRENT_IMAGE}" ]; then
    set_env_image "${CURRENT_IMAGE}"
  fi
  exit 1
fi

echo "Updating api and caddy containers..."
docker compose --env-file "${ENV_FILE}" -f "${COMPOSE_FILE}" up -d --wait api caddy

echo "Verifying local /health/db readiness..."
HEALTHY=0
for i in $(seq 1 10); do
  if curl -fsS "http://127.0.0.1:8000/health/db" | grep -q '"connected"'; then
    HEALTHY=1
    break
  fi
  echo "Health check attempt ${i}/10 failed; retrying in 3s..."
  sleep 3
done

if [ "${HEALTHY}" -ne 1 ]; then
  echo "ERROR: Post-deploy health check failed for ${NEW_IMAGE}!" >&2
  if [ -f "${PREV_FILE}" ]; then
    echo "Triggering automatic rollback to $(cat "${PREV_FILE}")..." >&2
    bash "${REPO_DIR}/scripts/rollback-ec2.sh" || true
  fi
  exit 1
fi

echo "${NEW_IMAGE}" > "${CURR_FILE}"
docker image prune -f >/dev/null 2>&1 || true

if [ -f "${MONITORING_COMPOSE_FILE}" ]; then
  echo "Deploying private observability stack (Prometheus, Loki, Alloy, Grafana)..."
  docker compose --env-file "${ENV_FILE}" -f "${COMPOSE_FILE}" -f "${MONITORING_COMPOSE_FILE}" up -d prometheus loki alloy grafana
  sleep 18
  echo "=== Observability Verification ==="
  curl -fsS "http://127.0.0.1:8000/metrics" | grep -E "^taskforge_db_up " || true
  curl -fsS "http://127.0.0.1:9090/api/v1/targets" | grep -o '"health":"[^"]*"' | head -n 4 || true
  curl -fsS "http://127.0.0.1:9090/api/v1/rules" | grep -o '"name":"TaskForge[^"]*"' || true
  curl -fsS "http://127.0.0.1:3100/loki/api/v1/label/compose_service/values" || true
  echo ""
  curl -fsS "http://127.0.0.1:3000/api/health" || true
  echo ""
  free -h
fi

docker compose --env-file "${ENV_FILE}" -f "${COMPOSE_FILE}" -f "${MONITORING_COMPOSE_FILE}" ps
echo "[$(date -u +"%Y-%m-%dT%H:%M:%SZ")] Deployment succeeded: ${NEW_IMAGE}"
