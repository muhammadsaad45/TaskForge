#!/usr/bin/env bash
set -euo pipefail

AWS_REGION="${AWS_REGION:-us-east-1}"
APP_DIR="/opt/taskforge"
REPO_DIR="${APP_DIR}/repo"
ENV_FILE="${APP_DIR}/.env"
COMPOSE_FILE="${REPO_DIR}/docker-compose.prod.yml"
PREV_FILE="${APP_DIR}/.previous_good_image"
CURR_FILE="${APP_DIR}/.current_good_image"
DEPLOY_LOG="${APP_DIR}/deploy.log"

mkdir -p "${APP_DIR}"
exec > >(tee -a "${DEPLOY_LOG}") 2>&1

TARGET_IMAGE="${1:-}"
if [ -z "${TARGET_IMAGE}" ]; then
  if [ ! -f "${PREV_FILE}" ]; then
    echo "ERROR: No target image provided and ${PREV_FILE} does not exist." >&2
    exit 1
  fi
  TARGET_IMAGE="$(cat "${PREV_FILE}")"
fi

if [ -z "${TARGET_IMAGE}" ]; then
  echo "ERROR: Target rollback image is empty." >&2
  exit 1
fi

echo "============================================================"
echo "[$(date -u +"%Y-%m-%dT%H:%M:%SZ")] Starting rollback to image=${TARGET_IMAGE}"

if [[ "${TARGET_IMAGE}" == *".amazonaws.com/"* ]]; then
  ECR_REGISTRY="$(echo "${TARGET_IMAGE}" | cut -d '/' -f 1)"
  aws ecr get-login-password --region "${AWS_REGION}" \
    | docker login --username AWS --password-stdin "${ECR_REGISTRY}" >/dev/null
  if ! docker image inspect "${TARGET_IMAGE}" >/dev/null 2>&1; then
    docker pull "${TARGET_IMAGE}"
  fi
fi

tmp_env="$(mktemp)"
awk -v img="${TARGET_IMAGE}" '
  BEGIN { updated = 0 }
  /^TASKFORGE_IMAGE=/ { print "TASKFORGE_IMAGE=" img; updated = 1; next }
  { print }
  END { if (!updated) print "TASKFORGE_IMAGE=" img }
' "${ENV_FILE}" > "${tmp_env}"
mv "${tmp_env}" "${ENV_FILE}"
chmod 600 "${ENV_FILE}"

docker compose --env-file "${ENV_FILE}" -f "${COMPOSE_FILE}" up -d --wait api caddy

HEALTHY=0
for i in $(seq 1 10); do
  if curl -fsS "http://127.0.0.1:8000/health/db" | grep -q '"connected"'; then
    HEALTHY=1
    break
  fi
  sleep 3
done

if [ "${HEALTHY}" -ne 1 ]; then
  echo "ERROR: Health check failed after rollback to ${TARGET_IMAGE}" >&2
  exit 1
fi

echo "${TARGET_IMAGE}" > "${CURR_FILE}"
docker compose --env-file "${ENV_FILE}" -f "${COMPOSE_FILE}" ps
echo "[$(date -u +"%Y-%m-%dT%H:%M:%SZ")] Rollback succeeded: ${TARGET_IMAGE}"
