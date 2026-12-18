#!/bin/bash
# Creates the first-start passwords for the Wazuh Docker stack.

set -o pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
OUTPUT_DIR="./config/credentials"
FORCE=false

ALL_KEYS=(
  WAZUH_INDEXER_ADMIN_PASSWORD
  WAZUH_INDEXER_KIBANASERVER_PASSWORD
  WAZUH_INDEXER_MANAGER_PASSWORD
  WAZUH_MANAGER_API_PASSWORD
  WAZUH_MANAGER_WUI_PASSWORD
)

COMPONENTS=(indexer manager dashboard)
declare -A COMPONENT_KEYS=(
  [indexer]="WAZUH_INDEXER_ADMIN_PASSWORD WAZUH_INDEXER_KIBANASERVER_PASSWORD WAZUH_INDEXER_MANAGER_PASSWORD"
  [manager]="WAZUH_INDEXER_MANAGER_PASSWORD WAZUH_MANAGER_API_PASSWORD WAZUH_MANAGER_WUI_PASSWORD"
  [dashboard]="WAZUH_INDEXER_KIBANASERVER_PASSWORD WAZUH_MANAGER_WUI_PASSWORD"
)

error() {
  echo "credentials-conf.sh: $*" >&2
}

while [ $# -gt 0 ]; do
  case $1 in
    --output)
      OUTPUT_DIR="${2%/}"
      shift 2
      ;;
    --force) FORCE=true; shift ;;
    *)
      error "unknown option: $1"
      exit 2
      ;;
  esac
done

# shellcheck source=deploy/scripts/password-policy.sh
. "${SCRIPT_DIR}/password-policy.sh"

existing=()
for component in "${COMPONENTS[@]}"; do
  if [ -e "${OUTPUT_DIR}/${component}.env" ] || [ -L "${OUTPUT_DIR}/${component}.env" ]; then
    existing+=("${OUTPUT_DIR}/${component}.env")
  fi
done
if [ "${#existing[@]}" -gt 0 ] && ! ${FORCE}; then
  echo "Credentials already exist; keeping the passwords from the first start."
  exit 0
fi

declare -A VALUES
failed=false
for key in "${ALL_KEYS[@]}"; do
  if [ -n "${!key}" ]; then
    if ! common_passwordValidate "${!key}"; then
      error "${key} was rejected"
      failed=true
      continue
    fi
    VALUES[${key}]="${!key}"
  else
    VALUES[${key}]=$(common_passwordGenerate)
  fi
done
if ${failed}; then
  error "nothing was written"
  exit 1
fi

umask 077
mkdir -p "${OUTPUT_DIR}"
chmod 700 "${OUTPUT_DIR}"

for component in "${COMPONENTS[@]}"; do
  target="${OUTPUT_DIR}/${component}.env"
  tmp=$(mktemp "${OUTPUT_DIR}/.${component}.env.XXXXXX")
  {
    echo "# Wazuh ${component} credentials created on $(date -u '+%Y-%m-%dT%H:%M:%SZ')."
    echo "# Editing a value here does not change a deployment that has already started."
    for key in ${COMPONENT_KEYS[${component}]}; do
      printf '%s=%s\n' "${key}" "${VALUES[${key}]}"
    done
  } > "${tmp}"
  chmod 600 "${tmp}"
  mv -f "${tmp}" "${target}"
done

echo "Credentials written to ${OUTPUT_DIR}"
echo "Dashboard login: admin"
echo "Read the password with:"
echo "  grep '^WAZUH_INDEXER_ADMIN_PASSWORD=' ${OUTPUT_DIR}/indexer.env | cut -d= -f2-"
