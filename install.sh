#!/bin/sh
# POSIX symlink installer for Google Antigravity CLI (`agy`) shell completions.
# SPDX-License-Identifier: MIT

set -eu

resolve_script_dir() {
  _rsd_p="$1"
  case "$_rsd_p" in
    */*) ;;
    *)
      if [ -e "./$_rsd_p" ] || [ -L "./$_rsd_p" ]; then
        _rsd_p="./$_rsd_p"
      else
        _rsd_p="$(command -v -- "$_rsd_p" 2>/dev/null || printf './%s' "$_rsd_p")"
      fi
      ;;
  esac

  _rsd_hops=""
  while [ -L "$_rsd_p" ]; do
    _rsd_hops="${_rsd_hops}x"
    if [ "${#_rsd_hops}" -gt 40 ]; then
      printf 'Error: too many symlink hops resolving %s\n' "$1" >&2
      return 1
    fi
    _rsd_dir="$(dirname -- "$_rsd_p")"
    _rsd_parent="$(CDPATH= cd -P -- "$_rsd_dir" 2>/dev/null && pwd -P)" || return 1
    _rsd_link="$(readlink -- "$_rsd_p" 2>/dev/null || readlink "$_rsd_p")" || return 1
    [ -n "$_rsd_link" ] || return 1
    case "$_rsd_link" in
      /*) _rsd_p="$_rsd_link" ;;
      *)
        case "$_rsd_parent" in
          /) _rsd_p="/$_rsd_link" ;;
          *) _rsd_p="$_rsd_parent/$_rsd_link" ;;
        esac
        ;;
    esac
  done

  _rsd_dir="$(dirname -- "$_rsd_p")"
  (CDPATH= cd -P -- "$_rsd_dir" && pwd -P)
}

REPO_DIR="$(resolve_script_dir "$0")"

usage() {
  cat <<'EOF'
Usage: ./install.sh [options]

Symlinks Google Antigravity CLI (`agy` / `antigravity`) completions from this
repository into your user shell configuration directories. When no shell flags
are given, auto-detects your active login shell from $SHELL (zsh, bash, or fish).

Options:
  --zsh             Install Zsh completion
  --zsh-dir <dir>   Override target Zsh completion directory
  --omz-plugin      Also symlink the Oh My Zsh `agy` plugin into $ZSH_CUSTOM/plugins/agy
  --bash            Install Bash completion into XDG user bash-completion dir
  --fish            Install Fish completion into ~/.config/fish/completions
  --all             Install Zsh, Bash, and Fish completions
  --dry-run         Print actions without modifying the filesystem
  -h, --help        Show this help
EOF
}

do_zsh=0
do_omz_plugin=0
do_bash=0
do_fish=0
dry_run=0
explicit_shell=0
zsh_dir_override=""

while [ "$#" -gt 0 ]; do
  case "$1" in
    --zsh)
      do_zsh=1
      explicit_shell=1
      ;;
    --zsh-dir)
      shift
      if [ "$#" -eq 0 ] || [ -z "$1" ]; then
        printf '%s\n' "Error: --zsh-dir requires a non-empty directory argument" >&2
        exit 1
      fi
      zsh_dir_override="$1"
      do_zsh=1
      explicit_shell=1
      ;;
    --zsh-dir=*)
      zsh_dir_override="${1#--zsh-dir=}"
      if [ -z "$zsh_dir_override" ]; then
        printf '%s\n' "Error: --zsh-dir requires a non-empty directory argument" >&2
        exit 1
      fi
      do_zsh=1
      explicit_shell=1
      ;;
    --omz-plugin)
      do_omz_plugin=1
      explicit_shell=1
      ;;
    --bash)
      do_bash=1
      explicit_shell=1
      ;;
    --fish)
      do_fish=1
      explicit_shell=1
      ;;
    --all)
      do_zsh=1
      do_bash=1
      do_fish=1
      explicit_shell=1
      ;;
    --dry-run)
      dry_run=1
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      printf 'Error: unknown option: %s\n' "$1" >&2
      usage >&2
      exit 1
      ;;
  esac
  shift
done

if [ "$explicit_shell" -eq 0 ]; then
  detected_shell=""
  if [ -n "${SHELL:-}" ]; then
    detected_shell="$(basename -- "$SHELL")"
  fi
  case "$detected_shell" in
    zsh)
      do_zsh=1
      ;;
    bash)
      do_bash=1
      ;;
    fish)
      do_fish=1
      ;;
    *)
      if command -v zsh >/dev/null 2>&1; then
        do_zsh=1
      elif command -v bash >/dev/null 2>&1; then
        do_bash=1
      elif command -v fish >/dev/null 2>&1; then
        do_fish=1
      else
        do_zsh=1
      fi
      ;;
  esac
fi

run_link() {
  _rl_src="$1"
  _rl_dst="$2"
  if [ "$dry_run" -eq 1 ]; then
    printf '[dry-run] ln -sfn %s %s\n' "$_rl_src" "$_rl_dst"
    return 0
  fi
  if [ -d "$_rl_dst" ] && [ ! -L "$_rl_dst" ]; then
    printf 'Error: destination exists as a real directory (refusing to nest symlink): %s\n' "$_rl_dst" >&2
    exit 1
  fi
  mkdir -p -- "$(dirname -- "$_rl_dst")"
  ln -sfn -- "$_rl_src" "$_rl_dst"
  printf '==> Linked %s -> %s\n' "$_rl_dst" "$_rl_src"
}

refresh_zcompdump() {
  if [ "$dry_run" -eq 1 ]; then
    printf '%s\n' "[dry-run] refresh ~/.zcompdump*"
    return 0
  fi
  _rz_zdot="${ZDOTDIR:-$HOME}"
  for dump_file in "$_rz_zdot"/.zcompdump*; do
    if [ -f "$dump_file" ] && [ ! -L "$dump_file" ]; then
      rm -f -- "$dump_file"
    fi
  done
  if [ -n "${ZSH_COMPDUMP:-}" ] && [ ! -L "$ZSH_COMPDUMP" ] && [ -f "$ZSH_COMPDUMP" ]; then
    rm -f -- "$ZSH_COMPDUMP"
  fi
  printf '==> Cleared stale Zsh completion dump in %s\n' "$_rz_zdot"
}

if [ "$do_zsh" -eq 1 ]; then
  if [ -n "$zsh_dir_override" ]; then
    target_zsh_dir="$zsh_dir_override"
  elif [ -d "${ZSH_CUSTOM:-${ZSH:-$HOME/.oh-my-zsh}/custom}" ] || [ -d "${ZSH:-$HOME/.oh-my-zsh}" ]; then
    target_zsh_dir="${ZSH_CUSTOM:-${ZSH:-$HOME/.oh-my-zsh}/custom}/completions"
  else
    target_zsh_dir="${XDG_DATA_HOME:-$HOME/.local/share}/zsh/site-functions"
  fi
  run_link "$REPO_DIR/completions/zsh/_agy" "$target_zsh_dir/_agy"
  refresh_zcompdump
fi

if [ "$do_omz_plugin" -eq 1 ]; then
  omz_custom="${ZSH_CUSTOM:-${ZSH:-$HOME/.oh-my-zsh}/custom}"
  run_link "$REPO_DIR/oh-my-zsh/plugins/agy" "$omz_custom/plugins/agy"
  refresh_zcompdump
fi

if [ "$do_bash" -eq 1 ]; then
  bash_comp_dir="${BASH_COMPLETION_USER_DIR:-${XDG_DATA_HOME:-$HOME/.local/share}/bash-completion}/completions"
  run_link "$REPO_DIR/completions/bash/agy" "$bash_comp_dir/agy"
  run_link "$REPO_DIR/completions/bash/agy" "$bash_comp_dir/antigravity"
fi

if [ "$do_fish" -eq 1 ]; then
  fish_comp_dir="${XDG_CONFIG_HOME:-$HOME/.config}/fish/completions"
  run_link "$REPO_DIR/completions/fish/agy.fish" "$fish_comp_dir/agy.fish"
  run_link "$REPO_DIR/completions/fish/agy.fish" "$fish_comp_dir/antigravity.fish"
fi

zsh_any=0
if [ "$do_zsh" -eq 1 ] || [ "$do_omz_plugin" -eq 1 ]; then
  zsh_any=1
fi

case "${zsh_any}${do_bash}${do_fish}" in
  100)
    printf '%s\n' "==> Done! Open a new terminal or reload Zsh (e.g. 'source ~/.zshrc' or 'exec zsh')."
    ;;
  010)
    printf '%s\n' "==> Done! Open a new terminal or reload Bash (e.g. 'exec bash')."
    ;;
  001)
    printf '%s\n' "==> Done! Fish autoloads completions from ~/.config/fish/completions (or open a new terminal)."
    ;;
  *)
    printf '%s\n' "==> Done! Open a new terminal or reload your shell (e.g. 'exec zsh', 'exec bash', or open a new Fish session)."
    ;;
esac
