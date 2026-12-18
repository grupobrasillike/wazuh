#!/bin/bash
# Adapted from wazuh/wazuh-docker v5.0.0 tools/utils/deployment/certificates-conf.sh

CERT_TOOL="./wazuh-certs-tool.sh"
CONFIG_FILE="./config.yml"
OUTPUT_DIR="./wazuh-certificates"

DO_CERT=false
DO_COPY=false
DO_PRIV=false
AGENT_SAN=()
API_SAN=()

usage() {
  echo "Usage: $0 [--cert] [--copy] [--priv] [--agent-san <ip|dns>]... [--api-san <ip|dns>]..."
}

while [ $# -gt 0 ]; do
  case $1 in
    --cert) DO_CERT=true; shift ;;
    --copy) DO_COPY=true; shift ;;
    --priv) DO_PRIV=true; shift ;;
    --agent-san)
      if [ -z "$2" ]; then
        echo "Missing <ip|dns> after --agent-san"
        usage
        exit 1
      fi
      AGENT_SAN+=(--agent-san "$2")
      shift 2
      ;;
    --api-san)
      if [ -z "$2" ]; then
        echo "Missing <ip|dns> after --api-san"
        usage
        exit 1
      fi
      API_SAN+=(--api-san "$2")
      shift 2
      ;;
    *)
      echo "Unknown option: $1"
      usage
      exit 1
      ;;
  esac
done

if ! $DO_CERT && ! $DO_COPY && ! $DO_PRIV; then
  usage
  exit 1
fi

parse_config() {
  local section=""
  INDEXER_NODES=()
  MANAGER_NODES=()
  DASHBOARD_NODES=()

  while IFS= read -r line; do
    if echo "$line" | grep -qE '^\s+indexer:\s*$'; then
      section="indexer"
      continue
    elif echo "$line" | grep -qE '^\s+manager:\s*$'; then
      section="manager"
      continue
    elif echo "$line" | grep -qE '^\s+dashboard:\s*$'; then
      section="dashboard"
      continue
    fi

    if echo "$line" | grep -qE '^\s+-\s+name:'; then
      local name
      name=$(echo "$line" | sed 's/.*name:\s*//' | tr -d ' "'\''')
      case $section in
        indexer)   INDEXER_NODES+=("$name") ;;
        manager)   MANAGER_NODES+=("$name") ;;
        dashboard) DASHBOARD_NODES+=("$name") ;;
      esac
    fi
  done < "$CONFIG_FILE"
}

node_to_dir() {
  echo "$1" | tr '.' '_'
}

export WAZUH_UID=101
export WAZUH_GID=101
export CERT_UID="${SUDO_UID:-$(id -u)}"
export CERT_GID="${SUDO_GID:-$(id -g)}"
if $DO_COPY || $DO_PRIV; then
  if [ ! -f "$CONFIG_FILE" ]; then
    echo "Error: Configuration file $CONFIG_FILE not found."
    exit 1
  fi
  parse_config
fi

if $DO_CERT; then
  echo "Generating certificates"
  rc=0
  bash "$CERT_TOOL" -A "${AGENT_SAN[@]}" "${API_SAN[@]}" || rc=$?
  if [ "$(id -u)" -eq 0 ]; then
    chown "${CERT_UID}:${CERT_GID}" "$CONFIG_FILE"
  fi
  if [ "$rc" -ne 0 ]; then
    echo "Error: wazuh-certs-tool.sh failed (exit code $rc)." >&2
    exit 1
  fi
fi

if $DO_COPY; then
  if [ ! -d "$OUTPUT_DIR" ]; then
    echo "Error: $OUTPUT_DIR not found. Run with --cert first." >&2
    exit 1
  fi
  FIRST_INDEXER=true
  for node in "${INDEXER_NODES[@]}"; do
    dir_name=$(node_to_dir "$node")
    mkdir -p "./config/$dir_name/certs"
    cp "$OUTPUT_DIR/${node}"{.pem,-key.pem} "./config/$dir_name/certs/"
    if $FIRST_INDEXER; then
      cp "$OUTPUT_DIR"/admin* "./config/$dir_name/certs/"
      FIRST_INDEXER=false
    fi
  done

  for node in "${MANAGER_NODES[@]}"; do
    dir_name=$(node_to_dir "$node")
    if [ ! -f "$OUTPUT_DIR/${node}-remoted.pem" ] || [ ! -f "$OUTPUT_DIR/${node}-remoted-key.pem" ]; then
      echo "Error: manager agent listener certificate is missing."
      exit 1
    fi
    if [ ! -f "$OUTPUT_DIR/${node}-apid.pem" ] || [ ! -f "$OUTPUT_DIR/${node}-apid-key.pem" ]; then
      echo "Error: manager Server API certificate is missing."
      exit 1
    fi
    mkdir -p "./config/$dir_name/certs"
    cp "$OUTPUT_DIR/${node}"{-remoted.pem,-remoted-key.pem,-apid.pem,-apid-key.pem} "./config/$dir_name/certs/"
  done

  for node in "${DASHBOARD_NODES[@]}"; do
    dir_name=$(node_to_dir "$node")
    mkdir -p "./config/$dir_name/certs"
    cp "$OUTPUT_DIR/${node}"{.pem,-key.pem} "./config/$dir_name/certs/"
  done
  mkdir -p "./config/root-ca/certs"
  cp "$OUTPUT_DIR"/root-ca* "./config/root-ca/certs/"
fi

if $DO_PRIV; then
  for node in "${INDEXER_NODES[@]}"; do
    dir_name=$(node_to_dir "$node")
    chown -R 0:${WAZUH_GID} "./config/$dir_name/certs"
    chmod 640 "./config/$dir_name/certs/"*
    for admin_file in "./config/$dir_name/certs/admin.pem" "./config/$dir_name/certs/admin-key.pem"; do
      if [ -f "$admin_file" ]; then
        chown 0:0 "$admin_file"
        chmod 600 "$admin_file"
      fi
    done
  done

  for node in "${MANAGER_NODES[@]}"; do
    dir_name=$(node_to_dir "$node")
    chown -R 0:${WAZUH_GID} "./config/$dir_name/certs"
    chmod 640 "./config/$dir_name/certs/"*
  done

  for node in "${DASHBOARD_NODES[@]}"; do
    dir_name=$(node_to_dir "$node")
    chown -R 0:${WAZUH_GID} "./config/$dir_name/certs"
    chmod 640 "./config/$dir_name/certs/"*
  done
  chown -R 0:${WAZUH_GID} "./config/root-ca/certs"
  chmod 640 "./config/root-ca/certs/"*
fi

echo "Certificates ready."
