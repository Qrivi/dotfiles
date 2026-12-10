# ~/.config/zsh/prompt.zsh

# --- zoxide ---

eval "$(zoxide init zsh)"

# --- atuin ---

eval "$(atuin init zsh)"

# Read Atuin's saved session locally so shell startup works offline.
if atuin_meta_db="$(atuin config get --resolved meta.db_path 2>/dev/null)"; then
  # Opening Atuin's metadata store also migrates a session from older versions.
  if [[ ! -e "$atuin_meta_db" ]]; then
    atuin info >/dev/null 2>&1
  fi

  if [[ "$(sqlite3 -readonly "$atuin_meta_db" \
      "SELECT EXISTS (SELECT 1 FROM meta WHERE key IN ('session', 'hub_session'));" 2>/dev/null)" == 0 ]]; then
    print -P "%F{yellow}⚠ Atuin is not logged in — history is not syncing.%f"
  fi
fi
unset atuin_meta_db

# --- fuck ---

eval "$(thefuck --alias)"

# --- starship ---

export STARSHIP_CONFIG="$XDG_CONFIG_HOME/starship/starship.toml"
eval "$(starship init zsh)"
