# Oh My Zsh plugin for Google Antigravity CLI (agy / antigravity)
# SPDX-License-Identifier: MIT

# Return immediately if neither `agy` nor `antigravity` is installed.
if (( ! ${+commands[agy]} && ! ${+commands[antigravity]} )); then
  return
fi

# Standardized $0 handling
# https://wiki.zshell.dev/community/zsh_plugin_standard
0="${${ZERO:-${0:#$ZSH_ARGZERO}}:-${(%):-%N}}"
0="${${(M)0:#/*}:-$PWD/$0}"

# Provide completion when system/package-manager completion is absent,
# without shadowing fresher completions already present on $fpath (e.g. Homebrew).
() {
  emulate -L zsh
  setopt local_options no_ksh_arrays
  local comp_dir="$1/completions"
  local -a existing_comp=(${^${fpath:#$comp_dir}}/_agy(N))
  if (( ! ${+existing_comp[1]} )); then
    if [[ "${fpath[(Ie)$comp_dir]}" == 0 ]]; then
      fpath+=("$comp_dir")
    fi
    autoload -Uz _agy
    if (( $+functions[compdef] )); then
      compdef _agy agy antigravity
    elif (( $+parameters[_comps] )); then
      [[ -n "${_comps[agy]:-}" ]] || _comps[agy]=_agy
      [[ -n "${_comps[antigravity]:-}" ]] || _comps[antigravity]=_agy
    fi
  fi
} "${0:A:h}"

# Convenience aliases (disabled automatically when `zstyle ':omz:plugins:agy' aliases no` is set)
alias agyc='agy --continue'
alias agyp='agy --print'
alias agys='agy --sandbox'
