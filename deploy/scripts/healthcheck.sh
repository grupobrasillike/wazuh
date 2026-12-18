#!/bin/bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "${ROOT_DIR}"

containers=(
  single-node-wazuh.manager
  single-node-wazuh.indexer
  single-node-wazuh.dashboard
)

deadline=$((SECONDS + 300))
while [ "${SECONDS}" -lt "${deadline}" ]; do
  ready=true
  for container in "${containers[@]}"; do
    status=$(docker inspect --format '{{if .State.Health}}{{.State.Health.Status}}{{else}}{{.State.Status}}{{end}}' "${container}" 2>/dev/null || echo missing)
    if [ "${status}" != "healthy" ]; then
      ready=false
      break
    fi
  done
  if ${ready}; then
    docker compose ps
    echo "Wazuh stack is healthy."
    exit 0
  fi
  sleep 10
done

docker compose ps
echo "Wazuh stack did not become healthy in time." >&2
exit 1
