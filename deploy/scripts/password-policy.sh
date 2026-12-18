#!/bin/bash
# Password rule used by Wazuh packages and wazuh-docker v5.0.0.

common_passwordGenerate() {
  local password=""

  until common_passwordValidate "${password}" 2>/dev/null; do
    password=$(LC_ALL=C tr -dc 'A-Za-z0-9.,_+:@%^=~-' < /dev/urandom 2>/dev/null | head -c 32)
  done
  printf '%s\n' "${password}"
}

common_passwordValidate() {
  local password="${1}"

  if [[ "${password}" =~ [^ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789.,_+:@%^=~-] ]]; then
    echo "password must only contain characters from A-Z a-z 0-9 . , _ + : @ % ^ = ~ -" >&2
    return 1
  fi
  if [ "${#password}" -lt 12 ] || [ "${#password}" -gt 64 ]; then
    echo "password must contain between 12 and 64 characters" >&2
    return 1
  fi
  if [[ ! "${password}" =~ [abcdefghijklmnopqrstuvwxyz] ]]; then
    echo "password must contain at least one lowercase letter" >&2
    return 1
  fi
  if [[ ! "${password}" =~ [ABCDEFGHIJKLMNOPQRSTUVWXYZ] ]]; then
    echo "password must contain at least one uppercase letter" >&2
    return 1
  fi
  if [[ ! "${password}" =~ [0123456789] ]]; then
    echo "password must contain at least one digit" >&2
    return 1
  fi
  if [[ ! "${password}" =~ [.,_+:@%^=~-] ]]; then
    echo "password must contain at least one symbol from . , _ + : @ % ^ = ~ -" >&2
    return 1
  fi
}
