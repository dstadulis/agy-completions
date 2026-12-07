#!/usr/bin/env zsh
# Symlink installer for Google Antigravity CLI (`agy`) shell completions.
# SPDX-License-Identifier: MIT

emulate -L zsh
set -euo pipefail

REPO_DIR="${0:A:h}"

usage() {
  cat <<'EOF'
Usage: ./install.sh [options]

Symlinks Google Antigravity CLI (`agy` / `antigravity`) completions from this
repository into your local shell configuration directories.

Options:
  --zsh             Install Zsh completion (default when no shell flags given)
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

while (( $# > 0 )); do
  case "$1" in
    --zsh)
      do_zsh=1
      explicit_shell=1
      ;;
    --zsh-dir)
      shift
      (( $# > 0 )) && [[ -n "$1" ]] || { print -u2 "Error: --zsh-dir requires a non-empty directory argument"; exit 1 }
      zsh_dir_override="$1"
      do_zsh=1
      explicit_shell=1
      ;;
    --zsh-dir=*)
      zsh_dir_override="${1#--zsh-dir=}"
      [[ -n "$zsh_dir_override" ]] || { print -u2 "Error: --zsh-dir requires a non-empty directory argument"; exit 1 }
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
      print -u2 -r -- "Error: unknown option: $1"
      usage >&2
      exit 1
      ;;
  esac
  shift
done

if (( ! explicit_shell )); then
  do_zsh=1
fi

run_link() {
  local src="$1" dst="$2"
  if (( dry_run )); then
    print -r -- "[dry-run] ln -sfn $src $dst"
    return 0
  fi
  if [[ -d "$dst" && ! -L "$dst" ]]; then
    print -u2 -r -- "Error: destination exists as a real directory (refusing to nest symlink): $dst"
    exit 1
  fi
  command mkdir -p "${dst:h}"
  command ln -sfn "$src" "$dst"
  print -r -- "==> Linked $dst -> $src"
}

refresh_zcompdump() {
  if (( dry_run )); then
    print -r -- "[dry-run] refresh ~/.zcompdump*"
    return 0
  fi
  local zdot="${ZDOTDIR:-$HOME}"
  command rm -f "$zdot"/.zcompdump*(N)
  if [[ -n "${ZSH_COMPDUMP:-}" && ! -L "${ZSH_COMPDUMP}" && -f "${ZSH_COMPDUMP}" ]]; then
    command rm -f -- "${ZSH_COMPDUMP}"
  fi
  print -r -- "==> Cleared stale Zsh completion dump in $zdot"
}

if (( do_zsh )); then
  if [[ -n "$zsh_dir_override" ]]; then
    target_zsh_dir="$zsh_dir_override"
  elif [[ -d "${ZSH_CUSTOM:-${ZSH:-$HOME/.oh-my-zsh}/custom}" || -d "${ZSH:-$HOME/.oh-my-zsh}" ]]; then
    target_zsh_dir="${ZSH_CUSTOM:-${ZSH:-$HOME/.oh-my-zsh}/custom}/completions"
  else
    target_zsh_dir="${XDG_DATA_HOME:-$HOME/.local/share}/zsh/site-functions"
  fi
  run_link "$REPO_DIR/completions/zsh/_agy" "$target_zsh_dir/_agy"
  refresh_zcompdump
fi

if (( do_omz_plugin )); then
  omz_custom="${ZSH_CUSTOM:-${ZSH:-$HOME/.oh-my-zsh}/custom}"
  run_link "$REPO_DIR/oh-my-zsh/plugins/agy" "$omz_custom/plugins/agy"
  refresh_zcompdump
fi

if (( do_bash )); then
  bash_comp_dir="${BASH_COMPLETION_USER_DIR:-${XDG_DATA_HOME:-$HOME/.local/share}/bash-completion}/completions"
  run_link "$REPO_DIR/completions/bash/agy" "$bash_comp_dir/agy"
  run_link "$REPO_DIR/completions/bash/agy" "$bash_comp_dir/antigravity"
fi

if (( do_fish )); then
  fish_comp_dir="${XDG_CONFIG_HOME:-$HOME/.config}/fish/completions"
  run_link "$REPO_DIR/completions/fish/agy.fish" "$fish_comp_dir/agy.fish"
  run_link "$REPO_DIR/completions/fish/agy.fish" "$fish_comp_dir/antigravity.fish"
fi

print -r -- "==> Done! Open a new terminal or reload your shell (e.g. 'source ~/.zshrc' or 'exec zsh')."
