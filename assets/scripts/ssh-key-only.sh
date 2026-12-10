#!/bin/bash

set -euo pipefail

if [[ -r /etc/os-release ]]; then
  source /etc/os-release
fi
if [[ "${ID:-}" != ubuntu || "$EUID" == 0 ]]; then
  printf '%s\n' 'Run this script as your regular Ubuntu user with sudo access.' >&2
  exit 1
fi

source_dir="$(cd -- "$(dirname -- "$0")/../.." && pwd)"
config_name=00-chezmoi-key-only.conf
snippet="$source_dir/assets/ssh/$config_name"
destination="/etc/ssh/sshd_config.d/$config_name"
fingerprint="$(ssh-keygen -lf "$source_dir/private_dot_ssh/id_ed25519.pub" | awk 'NR == 1 {print $2}')"

if [[ ! -s "$HOME/.ssh/authorized_keys" ]] ||
   ! ssh-keygen -lf "$HOME/.ssh/authorized_keys" |
     awk -v fingerprint="$fingerprint" '$2 == fingerprint { found = 1 } END { exit !found }'; then
  printf '%s\n' 'Apply the Ubuntu dotfiles and verify a key-only login before running this script.' >&2
  exit 1
fi

if [[ ! -x /usr/sbin/sshd ]]; then
  printf '%s\n' 'Install openssh-server before running this script.' >&2
  exit 1
fi

check_authentication() {
  local effective
  effective="$(sudo /usr/sbin/sshd -T "$@")"
  if ! grep -Fxq 'pubkeyauthentication yes' <<<"$effective" ||
     ! grep -Fxq 'passwordauthentication no' <<<"$effective" ||
     ! grep -Fxq 'kbdinteractiveauthentication no' <<<"$effective"; then
    printf '%s\n' 'An existing SSH setting overrides the key-only policy.' >&2
    return 1
  fi
}

rollback=0
trap 'if (( rollback )); then sudo rm -- "$destination"; fi' EXIT
if sudo test -e "$destination"; then
  if ! sudo cmp -s -- "$snippet" "$destination"; then
    printf 'An existing SSH configuration occupies %s.\n' "$destination" >&2
    exit 1
  fi
else
  sudo install -m 0644 -- "$snippet" "$destination"
  rollback=1
fi

sudo /usr/sbin/sshd -t
check_authentication
if [[ -n "${SSH_CONNECTION:-}" ]]; then
  read -r client_address _ server_address server_port <<<"$SSH_CONNECTION"
  check_authentication -C "user=$(id -un),host=$client_address,addr=$client_address,laddr=$server_address,lport=$server_port"
fi

sudo systemctl reload ssh.service
rollback=0
printf '%s\n' 'SSH now accepts public keys with password and keyboard-interactive logins disabled.'
