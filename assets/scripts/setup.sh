#!/bin/bash

set -euo pipefail

prepare_macos() {
  local attempts=0 developer_dir xcodebuild
  if ! xcode-select -p &>/dev/null; then
    printf '\n==> Installing Xcode command line tools...\n'
    xcode-select --install &>/dev/null || true

    until xcode-select -p &>/dev/null; do
      if (( ++attempts >= 360 )); then
        printf '%s\n' 'Timed out waiting for the Xcode command line tools after 30 minutes.' >&2
        return 1
      fi
      sleep 5
    done
  fi

  # A Command Line Tools-only installation has no Xcode license to accept.
  developer_dir="$(xcode-select -p)"
  xcodebuild="$developer_dir/usr/bin/xcodebuild"
  if [[ -x "$xcodebuild" ]] && ! "$xcodebuild" -license check </dev/null &>/dev/null; then
    printf '\n==> Review and accept the Xcode license to continue setup.\n'
    sudo "$xcodebuild" -license </dev/tty
    # Declining the license can still return success.
    "$xcodebuild" -license check </dev/null
  fi
}

find_brew() {
  if command -v brew; then
    return
  fi

  local candidate
  for candidate in /opt/homebrew/bin/brew /usr/local/bin/brew /home/linuxbrew/.linuxbrew/bin/brew; do
    if [[ -x "$candidate" ]]; then
      printf '%s\n' "$candidate"
      return
    fi
  done
  return 1
}

setup_homebrew() {
  local brew_bin installer brew_env
  if ! brew_bin="$(find_brew)"; then
    printf '\n==> Installing Homebrew...\n'
    installer="$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
    /bin/bash -c "$installer"
    brew_bin="$(find_brew)"
  fi

  brew_env="$("$brew_bin" shellenv bash)"
  eval "$brew_env"

  if ! command -v chezmoi >/dev/null 2>&1 || ! command -v age >/dev/null 2>&1; then
    printf '\n==> Installing chezmoi and age...\n'
    "$brew_bin" install chezmoi age
  fi
}

os="$(uname -s)"
if [[ "$os" == Linux && -r /etc/os-release ]]; then
  source /etc/os-release
fi

if [[ "$os" != Darwin && ( "$os" != Linux || "${ID:-}" != ubuntu ) ]]; then
  printf '%s\n' 'This bootstrap supports macOS and Ubuntu.' >&2
  exit 1
fi

if [[ "$os" == Linux && "$EUID" == 0 ]]; then
  printf '%s\n' 'Run this bootstrap as your Ubuntu user with sudo access.' >&2
  exit 1
fi

printf '%s\n\n' "You're about to set up @Qrivi's dotfiles."
if [[ "$os" == Darwin ]]; then
  printf '%s\n' \
    '- Sign in to iCloud and the Mac App Store.' \
    '- Enable Sync Desktop & Documents Folders in Finder Settings > General.' \
    '- Give your terminal Full Disk Access in System Settings > Privacy & Security.'
fi
printf '%s\n' '- Have your chezmoi age recovery passphrase ready.'

if ! read -r -p $'\nContinue? [Y/n] ' reply </dev/tty; then
  printf '%s\n' 'Unable to read your response.' >&2
  exit 1
fi

case "$reply" in
  ''|[yY]|[yY][eE][sS]) ;;
  *) exit 1 ;;
esac

if [[ "$os" == Darwin ]]; then
  prepare_macos
else
  printf '\n==> Installing Ubuntu prerequisites...\n'
  sudo apt-get update
  sudo apt-get install -y --no-install-recommends \
    build-essential ca-certificates curl file git gnupg lsof nano openssh-client \
    openssh-server pinentry-curses procps python3 zsh
fi

setup_homebrew

if [[ -d "$HOME/.local/share/chezmoi/.git" ]]; then
  printf '\n==> Updating and applying the dotfiles...\n'
  chezmoi update --init
else
  printf '\n==> Initializing and applying the dotfiles...\n'
  chezmoi init --apply https://github.com/qrivi/dotfiles.git
fi

if [[ "$os" == Darwin ]]; then
  printf '\nSetup complete. A reboot is recommended so all macOS settings take effect.\n'
else
  login_user="$(id -un)"
  passwd_entry="$(getent passwd "$login_user")"
  if [[ ! "${passwd_entry##*:}" -ef /usr/bin/zsh ]]; then
    printf '\n==> Setting Zsh as your login shell...\n'
    sudo chsh -s /usr/bin/zsh "$login_user"
  fi
  # On a fresh install, the cleanup hook runs before the login shell changes.
  cleanup_hook="$(chezmoi source-path)/run_once_after_95-cleanup-ubuntu-bash-files.sh.tmpl"
  cleanup_script=$(chezmoi execute-template < "$cleanup_hook")
  /bin/bash -c "$cleanup_script"
  printf '\nSetup complete. Zsh is your login shell. Reconnect or run zsh -l to use it now.\n'
fi
