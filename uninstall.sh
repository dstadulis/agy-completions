#!/usr/bin/env zsh
# Cleanly remove symlinks installed by ./install.sh.
# SPDX-License-Identifier: MIT

emulate -L zsh
set -euo pipefail

REPO_DIR="${0:A:h}"

remove_if_ours() {
  local target_path="$1"
  if [[ -L "$target_path" ]]; then
    local resolved="${target_path:A}"
    if [[ "$resolved" == "$REPO_DIR"/* ]]; then
      command rm -f "$target_path"
      print -r -- "==> Removed $target_path"
    fi
  fi
}

omz_custom="${ZSH_CUSTOM:-${ZSH:-$HOME/.oh-my-zsh}/custom}"
remove_if_ours "$omz_custom/completions/_agy"
remove_if_ours "$omz_custom/plugins/agy"
remove_if_ours "${XDG_DATA_HOME:-$HOME/.local/share}/zsh/site-functions/_agy"

bash_comp_dir="${BASH_COMPLETION_USER_DIR:-${XDG_DATA_HOME:-$HOME/.local/share}/bash-completion}/completions"
remove_if_ours "$bash_comp_dir/agy"
remove_if_ours "$bash_comp_dir/antigravity"

fish_comp_dir="${XDG_CONFIG_HOME:-$HOME/.config}/fish/completions"
remove_if_ours "$fish_comp_dir/agy.fish"
remove_if_ours "$fish_comp_dir/antigravity.fish"

zdot="${ZDOTDIR:-$HOME}"
command rm -f "$zdot"/.zcompdump*(N)
if [[ -n "${ZSH_COMPDUMP:-}" && ! -L "${ZSH_COMPDUMP}" && -f "${ZSH_COMPDUMP}" ]]; then
  command rm -f -- "${ZSH_COMPDUMP}"
fi
print -r -- "==> Cleared Zsh completion dump in $zdot"
