#!/bin/bash
# Copies the checked-out deploy files to /opt/wazuh without wiping certs or passwords.
set -euo pipefail

if [ "$(id -u)" -ne 0 ]; then
  echo "Run as root: sudo bash $0" >&2
  exit 1
fi

SOURCE_DIR="$(cd "$(dirname "$0")/.." && pwd)"
TARGET_DIR="/opt/wazuh"

mkdir -p "${TARGET_DIR}"

rsync -a --delete \
  --exclude 'config/credentials/*.env' \
  --exclude 'certs/' \
  --exclude 'wazuh-certificates/' \
  --exclude 'wazuh-ca/' \
  --exclude 'wazuh-certs-tool.sh' \
  "${SOURCE_DIR}/" "${TARGET_DIR}/"

chmod +x "${TARGET_DIR}/scripts/"*.sh
echo "Deploy files synced to ${TARGET_DIR}"
