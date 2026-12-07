#!/usr/bin/env zsh
# Hermetic Oh My Zsh plugin unit test suite for `oh-my-zsh/plugins/agy`.
# SPDX-License-Identifier: MIT

emulate -LR zsh

REPO_ROOT="${0:A:h:h}"
PLUGIN_FILE="$REPO_ROOT/oh-my-zsh/plugins/agy/agy.plugin.zsh"

test_dir="$(mktemp -d "${TMPDIR:-/tmp}/agy_omz_test.XXXXXX")" || exit 1
trap 'command rm -rf -- "$test_dir"' EXIT

typeset -i failures=0 tests=0

assert_eq() {
  local desc="$1" actual="$2" expected="$3"
  (( tests++ ))
  if [[ "$actual" == "$expected" ]]; then
    print -r -- "[PASS] $desc"
  else
    print -u2 -r -- "[FAIL] $desc"
    print -u2 -r -- "       actual:   ${(qqq)actual}"
    print -u2 -r -- "       expected: ${(qqq)expected}"
    (( failures++ ))
  fi
}

zsh_bin="${commands[zsh]}"

# 1. Missing binary guard: sourcing with empty PATH defines no aliases and leaves fpath untouched.
missing_out="$(
  PATH="/nonexistent" "$zsh_bin" -f -c '
    fpath=()
    source "$1"
    print -r -- "${+aliases[agyc]}:${#fpath}"
  ' _ "$PLUGIN_FILE"
)"
assert_eq "No-op when neither agy nor antigravity is installed" "$missing_out" "0:0"

# Create mock agy binary
mkdir -p "$test_dir/bin" "$test_dir/ext_comp"
cat > "$test_dir/bin/agy" <<'EOF'
#!/bin/sh
exit 0
EOF
chmod +x "$test_dir/bin/agy"

# 2. Non-shadowing check when external _agy already exists on fpath
: > "$test_dir/ext_comp/_agy"
shadow_out="$(
  PATH="$test_dir/bin:/usr/bin:/bin" "$zsh_bin" -f -c '
    fpath=("$2" $fpath)
    typeset -gA _comps
    source "$1"
    print -r -- "${fpath[(Ie)${1:A:h}/completions]}"
  ' _ "$PLUGIN_FILE" "$test_dir/ext_comp"
)"
assert_eq "Does not shadow existing _agy already on fpath" "$shadow_out" "0"

# 3. Fallback completion + compdef registration when absent from fpath
fallback_out="$(
  PATH="$test_dir/bin:/usr/bin:/bin" "$zsh_bin" -f -c '
    fpath=()
    typeset -gA _comps
    compdef() {
      local fn="$1"; shift
      local c
      for c in "$@"; do _comps[$c]="$fn"; done
    }
    source "$1"
    print -r -- "$(( ${fpath[(Ie)${1:A:h}/completions]} > 0 )):${_comps[agy]}:${_comps[antigravity]}:${+aliases[agyc]}"
  ' _ "$PLUGIN_FILE"
)"
assert_eq "Registers fallback completion, compdef, and aliases when _agy absent" "$fallback_out" "1:_agy:_agy:1"

# 4. Respects `zstyle ':omz:plugins:agy' aliases no` under Oh My Zsh's `_omz_source`
mkdir -p "$test_dir/omz/plugins"
ln -s "$REPO_ROOT/oh-my-zsh/plugins/agy" "$test_dir/omz/plugins/agy"

cat > "$test_dir/omz_harness.zsh" <<'EOF'
_omz_source() {
  local context filepath="$1"
  case "$filepath" in
    plugins/*) context="plugins:${filepath:h:t}" ;;
  esac
  local disable_aliases=0
  zstyle -T ":omz:${context}" aliases || disable_aliases=1
  local -A aliases_pre galiases_pre
  if (( disable_aliases )); then
    aliases_pre=("${(@kv)aliases}")
    galiases_pre=("${(@kv)galiases}")
  fi
  source "$ZSH/$filepath"
  if (( disable_aliases )); then
    if (( #aliases_pre )); then
      aliases=("${(@kv)aliases_pre}")
    else
      (( #aliases )) && unalias "${(@k)aliases}"
    fi
  fi
}
EOF

no_alias_out="$(
  PATH="$test_dir/bin:/usr/bin:/bin" ZSH="$test_dir/omz" "$zsh_bin" -f -c '
    zmodload zsh/zutil
    fpath=()
    typeset -gA _comps
    source "$1"
    zstyle ":omz:plugins:agy" aliases no
    _omz_source "plugins/agy/agy.plugin.zsh"
    print -r -- "${+aliases[agyc]}:${+aliases[agyp]}:${_comps[agy]}"
  ' _ "$test_dir/omz_harness.zsh"
)"
assert_eq "Honors zstyle ':omz:plugins:agy' aliases no while keeping completion" "$no_alias_out" "0:0:_agy"

# 5. Works cleanly under `setopt ksh_arrays` (zero stderr)
ksh_out="$(
  PATH="$test_dir/bin:/usr/bin:/bin" "$zsh_bin" -f -c '
    setopt ksh_arrays
    fpath=()
    typeset -gA _comps
    source "$1"
    print -r -- "${_comps[agy]}:${_comps[antigravity]}"
  ' _ "$PLUGIN_FILE" 2>&1
)"
assert_eq "Registers completions cleanly under setopt ksh_arrays" "$ksh_out" "_agy:_agy"

print -r -- ""
print -r -- "OMZ Plugin Summary: $tests passed, $failures failed"
(( failures == 0 ))
