#!/bin/sh
# Cleanly remove symlinks installed by ./install.sh (strict POSIX /bin/sh).
# SPDX-License-Identifier: MIT

set -eu

resolve_canonical() {
  _rc_p="$1"
  [ -n "$_rc_p" ] || return 1
  while [ "$_rc_p" != "/" ]; do
    case "$_rc_p" in
      */) _rc_p="${_rc_p%/}" ;;
      *)  break ;;
    esac
  done

  _rc_hops=""
  while [ -L "$_rc_p" ]; do
    _rc_hops="${_rc_hops}x"
    if [ "${#_rc_hops}" -gt 40 ]; then
      return 1
    fi
    _rc_dir="$(dirname -- "$_rc_p")"
    _rc_parent="$(CDPATH= cd -P -- "$_rc_dir" 2>/dev/null && pwd -P)" || return 1
    _rc_link="$(readlink -- "$_rc_p" 2>/dev/null || readlink "$_rc_p" 2>/dev/null)" || return 1
    [ -n "$_rc_link" ] || return 1
    case "$_rc_link" in
      /*) _rc_p="$_rc_link" ;;
      *)
        case "$_rc_parent" in
          /) _rc_p="/$_rc_link" ;;
          *) _rc_p="$_rc_parent/$_rc_link" ;;
        esac
        ;;
    esac
    while [ "$_rc_p" != "/" ]; do
      case "$_rc_p" in
        */) _rc_p="${_rc_p%/}" ;;
        *)  break ;;
      esac
    done
  done

  if [ -d "$_rc_p" ]; then
    (CDPATH= cd -P -- "$_rc_p" 2>/dev/null && pwd -P) || return 1
  else
    _rc_dir="$(dirname -- "$_rc_p")"
    _rc_base="$(basename -- "$_rc_p")"
    case "$_rc_base" in
      ""|.|..) return 1 ;;
    esac
    _rc_parent="$(CDPATH= cd -P -- "$_rc_dir" 2>/dev/null && pwd -P)" || return 1
    case "$_rc_parent" in
      /) printf '/%s\n' "$_rc_base" ;;
      *) printf '%s/%s\n' "$_rc_parent" "$_rc_base" ;;
    esac
  fi
}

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
  _rsd_canon="$(resolve_canonical "$_rsd_p")" || return 1
  _rsd_dir="$(dirname -- "$_rsd_canon")"
  (CDPATH= cd -P -- "$_rsd_dir" && pwd -P)
}

REPO_DIR="$(resolve_script_dir "$0")"

remove_if_ours() {
  target_path="$1"
  if [ -L "$target_path" ]; then
    if resolved="$(resolve_canonical "$target_path")"; then
      case "$resolved" in
        "$REPO_DIR"/*)
          rm -f -- "$target_path"
          printf '==> Removed %s\n' "$target_path"
          ;;
      esac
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
for dump_file in "$zdot"/.zcompdump*; do
  if [ -f "$dump_file" ] && [ ! -L "$dump_file" ]; then
    rm -f -- "$dump_file"
  fi
done
if [ -n "${ZSH_COMPDUMP:-}" ] && [ ! -L "$ZSH_COMPDUMP" ] && [ -f "$ZSH_COMPDUMP" ]; then
  rm -f -- "$ZSH_COMPDUMP"
fi
printf '==> Cleared Zsh completion dump in %s\n' "$zdot"
