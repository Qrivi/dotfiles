# ~/.config/zsh/plugins.zsh

ZPLUGINDIR="$XDG_DATA_HOME/zsh/plugins"

_zplugin_load() {
  local plugin_path="$ZPLUGINDIR/${2}"
  if [[ ! -d "$plugin_path" ]]; then
    mkdir -p "$ZPLUGINDIR"
    printf "\nInstalling ${2}...\n"
    git clone --depth=1 "https://github.com/${1}/${2}" "$plugin_path" \
      || { echo "ERROR: failed to install ${2}" >&2; return 1; }
  fi
  source "${plugin_path}/${2}.plugin.zsh"
}

zplugin-update() {
  local dir
  (( $# )) || set -- "$ZPLUGINDIR"/*(N/)
  for dir in "$@"; do
    [[ -e "$dir/.git" ]] || continue
    printf '\nUpdating %s...\n' "${dir:t}"
    git -C "$dir" pull --ff-only
  done
}

# zsh-autosuggestions
_zplugin_load zsh-users zsh-autosuggestions

# fast-syntax-highlightling
_zplugin_load zdharma-continuum fast-syntax-highlighting

# zsh-ai
source "$ZDOTDIR/zsh-ai.zsh"
_zplugin_load matheusml zsh-ai
