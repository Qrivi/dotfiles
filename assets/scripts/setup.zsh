#!/usr/bin/env zsh

set -euo pipefail

# The Ubuntu instructions invoke this script with Bash so it can install Zsh.
os="$(uname -s)"
case "$os" in
  Darwin) ;;
  Linux)
    if [[ -r /etc/os-release ]]; then
      . /etc/os-release
    fi
    if [[ "${ID:-}" != ubuntu ]]; then
      printf '%s\n' 'This bootstrap supports macOS and Ubuntu.' >&2
      exit 1
    fi
    if [[ "$EUID" == 0 ]]; then
      printf '%s\n' 'Run this bootstrap as your Ubuntu user with sudo access.' >&2
      exit 1
    fi
    ;;
  *)
    printf '%s\n' 'This bootstrap supports macOS and Ubuntu.' >&2
    exit 1
    ;;
esac

echo "You're about to setup your machine with @Qrivi's config and dotfiles."
echo
echo "For the setup to go smoothly:"
if [[ "$os" == Darwin ]]; then
  echo "- Make sure you're signed in to iCloud and the Mac App Store."
  echo "- Enable Sync Desktop & Documents Folders in Finder Settings > General."
  echo "- Give this terminal app Full Disk Access in System Settings > Privacy & Security."
fi
echo "- Keep your chezmoi age-key passphrase nearby. A new machine asks for it once."

printf '\nContinue? [Y/n] '
if ! read -r reply </dev/tty; then
  printf '%s\n' 'Unable to read your response.' >&2
  exit 1
fi

case "$reply" in
  ''|[yY]|[yY][eE][sS]) ;;
  *)
    echo "Bye!"
    exit 1
    ;;
esac

if [[ "$os" == Darwin ]]; then
  # Install Apple's command-line developer tools.
  if xcode-select -p &> /dev/null; then
    echo "Xcode command line tools are already installed."
  else
    printf '\n==> Installing Xcode command line tools...\n'
    xcode-select --install &> /dev/null || true

    attempts=0
    while ! xcode-select -p &> /dev/null; do
      (( ++attempts ))
      if (( attempts >= 360 )); then
        printf '%s\n' 'Timed out waiting for the Xcode command line tools after 30 minutes.' >&2
        exit 1
      fi
      sleep 5
    done
    echo "Xcode command line tools installed successfully."
  fi

  # A previous setup run may have installed Xcode without accepting its license.
  # Resolve the real binary so a Command Line Tools-only installation is skipped.
  xcode_developer_dir="$(xcode-select -p)"
  xcodebuild_bin="$xcode_developer_dir/usr/bin/xcodebuild"
  if [[ -x "$xcodebuild_bin" ]] && ! "$xcodebuild_bin" -license check </dev/null >/dev/null 2>&1; then
    printf '\n==> Review and accept the Xcode license to continue setup.\n'
    sudo "$xcodebuild_bin" -license </dev/tty
    # Declining the interactive license can still return success; verify acceptance.
    "$xcodebuild_bin" -license check </dev/null
  fi
else
  printf '\n==> Installing Ubuntu prerequisites...\n'
  sudo apt-get update
  sudo apt-get install -y --no-install-recommends \
    build-essential ca-certificates curl file git gnupg lsof nano openssh-client \
    pinentry-curses procps python3 zsh
fi

# Install Homebrew and load it into the current shell.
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

if brew_bin="$(find_brew)"; then
  echo "Homebrew is already installed."
else
  printf '\n==> Installing Homebrew...\n'
  brew_installer="$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
  /bin/bash -c "$brew_installer"
  brew_bin="$(find_brew)"
  echo "Homebrew installed successfully."
fi

bootstrap_shell=bash
if [[ -n "${ZSH_VERSION:-}" ]]; then
  bootstrap_shell=zsh
fi
brew_env="$("$brew_bin" shellenv "$bootstrap_shell")"
eval "$brew_env"

# Install the tools required to initialize and decrypt the dotfiles.
if command -v chezmoi >/dev/null 2>&1 && command -v age >/dev/null 2>&1; then
  echo "Chezmoi and age are already installed."
else
  printf '\n==> Installing Chezmoi and age...\n'
  brew install chezmoi age
  echo "Chezmoi and age installed successfully."
fi

# Initialize a new source directory, or update an existing one.
if [ -d "$HOME/.local/share/chezmoi/.git" ]; then
  printf '\n==> Chezmoi is already initialized; pulling and applying the latest changes...\n'
  chezmoi update --init
  echo "Chezmoi updated successfully."
else
  printf '\n==> Initializing and applying the dotfiles...\n'
  chezmoi init --apply https://github.com/qrivi/dotfiles.git
  echo "Chezmoi initialized successfully."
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
  printf '\nSetup complete. Zsh is your login shell. Reconnect or run zsh -l to use it now.\n'
fi
