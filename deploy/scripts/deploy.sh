#!/bin/bash
# Generates certificates and credentials on first run, then starts the stack.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "${ROOT_DIR}"

AGENT_SAN="${WAZUH_AGENT_SAN:-}"
API_SAN="${WAZUH_API_SAN:-${AGENT_SAN}}"
CERT_TOOL_URL="https://packages.wazuh.com/production/5.x/installation-assistant/wazuh-certs-tool-5.0.0.sh"
CERT_TOOL_SHA256="087ad70b9a5e5801c9958e525f1a6b2b44b1f4d8b24ef291c4dc37426612de8a"

if [ "$(id -u)" -ne 0 ]; then
  echo "Run as root: sudo bash $0" >&2
  exit 1
fi

if [ -z "${AGENT_SAN}" ]; then
  echo "Set WAZUH_AGENT_SAN to the IP or DNS that agents will use to reach this host." >&2
  exit 1
fi

need_certs=false
for required in \
  config/root-ca/certs/root-ca.pem \
  config/wazuh_indexer/certs/wazuh.indexer.pem \
  config/wazuh_manager/certs/wazuh.manager-remoted.pem \
  config/wazuh_dashboard/certs/wazuh.dashboard.pem
do
  if [ ! -f "${required}" ]; then
    need_certs=true
  fi
done

if ${need_certs}; then
  curl -fsSL -o wazuh-certs-tool.sh "${CERT_TOOL_URL}"
  echo "${CERT_TOOL_SHA256}  wazuh-certs-tool.sh" | sha256sum -c -
  bash scripts/certificates-conf.sh --cert --copy --priv --agent-san "${AGENT_SAN}" --api-san "${API_SAN}"
fi

if [ ! -f config/credentials/indexer.env ]; then
  bash scripts/credentials-conf.sh
fi

docker compose pull
docker compose up -d
bash scripts/healthcheck.sh

echo
echo "Dashboard: https://${AGENT_SAN}"
echo "API:       https://${AGENT_SAN}:55000"
echo "Agents:    ${AGENT_SAN}:1517"
echo "Read the admin password on the server:"
echo "  sudo grep '^WAZUH_INDEXER_ADMIN_PASSWORD=' /opt/wazuh/config/credentials/indexer.env | cut -d= -f2-"
