#!/bin/bash
# Prepares a Linux Docker host for the Wazuh single-node stack.
set -euo pipefail

if [ "$(id -u)" -ne 0 ]; then
  echo "Run as root: sudo bash $0" >&2
  exit 1
fi

export DEBIAN_FRONTEND=noninteractive

if command -v apt-get >/dev/null 2>&1; then
  apt-get update
  apt-get install -y ca-certificates curl gnupg openssl git python3
  if ! command -v docker >/dev/null 2>&1; then
    # shellcheck source=/dev/null
    . /etc/os-release
    install -m 0755 -d /etc/apt/keyrings
    curl -fsSL "https://download.docker.com/linux/${ID}/gpg" -o /etc/apt/keyrings/docker.asc
    chmod a+r /etc/apt/keyrings/docker.asc
    echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/${ID} ${VERSION_CODENAME} stable" \
      > /etc/apt/sources.list.d/docker.list
    apt-get update
    apt-get install -y docker-ce docker-ce-cli containerd.io docker-compose-plugin
  fi
elif command -v dnf >/dev/null 2>&1; then
  dnf install -y ca-certificates curl openssl git python3
  if ! command -v docker >/dev/null 2>&1; then
    dnf install -y dnf-plugins-core
    dnf config-manager --add-repo https://download.docker.com/linux/centos/docker-ce.repo
    dnf install -y docker-ce docker-ce-cli containerd.io docker-compose-plugin
  fi
else
  echo "Unsupported distribution. Install Docker Engine and the Compose plugin first." >&2
  exit 1
fi

systemctl enable --now docker

current_map_count=$(sysctl -n vm.max_map_count)
if [ "${current_map_count}" -lt 262144 ]; then
  sysctl -w vm.max_map_count=262144
fi
echo "vm.max_map_count=262144" > /etc/sysctl.d/99-wazuh-max-map-count.conf
sysctl --system >/dev/null

mkdir -p /opt/wazuh
echo "Host ready. Docker: $(docker --version)"
docker compose version
