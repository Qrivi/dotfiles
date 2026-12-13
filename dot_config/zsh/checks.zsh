# ~/.config/zsh/checks.zsh

[[ -o interactive && -t 0 && -t 1 && -z ${ZSH_EXECUTION_STRING:-} ]] || return 0
zmodload zsh/datetime

_check_due() {
  local stamp=$1 days=$2 last retry
  [[ -r "$stamp" ]] || return 0
  read -r last retry < "$stamp"
  [[ $last == <-> ]] || return 0
  [[ $retry == retry ]] && days=1
  (( last > EPOCHSECONDS || EPOCHSECONDS - last >= days * 86400 ))
}

# Checks print a single line when action is needed and return nonzero on failure.
_periodic_check() {
  local stamp="$XDG_STATE_HOME/zsh/$1-check"
  _check_due "$stamp" "$2" || return 0
  shift 2

  # Reserve the check for this shell. If it fails, try again tomorrow.
  print -r -- "$EPOCHSECONDS retry" >| "$stamp" || return
  ( "$@" && print -r -- "$EPOCHSECONDS" >| "$stamp" ) &
}

_check_atuin() {
  local db session
  db=$(atuin config get --resolved meta.db_path) || return 1
  # Opening the metadata store migrates sessions from older versions.
  [[ -e "$db" ]] || atuin info >/dev/null
  session=$(sqlite3 -readonly "$db" \
    "SELECT EXISTS (SELECT 1 FROM meta WHERE key IN ('session', 'hub_session'));") || return 1
  if [[ $session == 0 ]]; then
    print atuin
  fi
}

_check_git() {
  local dir=$1 label=$2 upstream counts
  local timeout=${commands[gtimeout]:-$commands[timeout]}
  [[ -e "$dir/.git" ]] || return 1
  upstream=$(git -C "$dir" rev-parse --abbrev-ref '@{upstream}') || return 1
  [[ $upstream == origin/* ]] || return 0

  # Refresh only the tracked branch, without prompting for credentials.
  GIT_TERMINAL_PROMPT=0 GIT_ASKPASS=false GIT_SSH_COMMAND='ssh -o BatchMode=yes' \
    "$timeout" 5 git -C "$dir" fetch --quiet --no-tags --no-prune \
      --no-write-fetch-head --no-recurse-submodules \
      origin "refs/heads/${upstream#origin/}" >/dev/null || return 1

  # Only offer a fast-forward (zero local commits, one or more remote commits).
  counts=$(git -C "$dir" rev-list --left-right --count 'HEAD...@{upstream}') || return 1
  if [[ $counts == 0$'\t'<1-> ]]; then
    print -r -- "$label"
  fi
}

_check_chezmoi() {
  local dir
  dir=$(chezmoi source-path) || return 1
  _check_git "$dir" chezmoi
}

_schedule_plugin_checks() {
  local days=$1 dir
  # Honor the old shared timestamp, then retry failed plugins independently.
  _check_due "$XDG_STATE_HOME/zsh/plugins-update-check" "$days" || return 0
  for dir in "$ZPLUGINDIR"/*(N/); do
    [[ -e "$dir/.git" ]] || continue
    _periodic_check "plugin-${dir:t}" "$days" _check_git "$dir" "$dir"
  done
}

_offer_update() {
  local answer
  if read -q "answer?$1 [y/N] "; then
    print
    shift
    "$@"
  else
    print
  fi
}

() {
  local -a updates plugins names
  [[ -d "$XDG_STATE_HOME/zsh" ]] || mkdir -p "$XDG_STATE_HOME/zsh" || return

  # Run due checks in parallel. Intervals are in days.
  updates=(${(f)"$(
    exec 2>/dev/null
    _periodic_check atuin   15 _check_atuin
    _periodic_check chezmoi 20 _check_chezmoi
    _schedule_plugin_checks 30
    wait
  )"})

  if (( ${updates[(I)atuin]} )); then
    _offer_update "Atuin is logged out. Log in now?" atuin login
  fi
  if (( ${updates[(I)chezmoi]} )); then
    _offer_update "Chezmoi is behind origin. Run chezmoi update?" chezmoi update
  fi

  # Plugin checks return absolute paths. Sort them for a single, stable prompt.
  plugins=("${(@oM)updates:#/*}")
  if (( $#plugins )); then
    names=("${(@)plugins:t}")
    _offer_update "Update Zsh plugins (${(j:, :)names})?" zplugin-update "${plugins[@]}"
  fi
}
