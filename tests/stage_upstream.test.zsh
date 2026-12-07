#!/usr/bin/env zsh
# Hermetic tests for `scripts/stage-upstream.sh`, `install.sh`, and `uninstall.sh`.
# SPDX-License-Identifier: MIT

emulate -L zsh
set -euo pipefail

REPO_ROOT="${0:A:h:h}"
STAGE_SCRIPT="$REPO_ROOT/scripts/stage-upstream.sh"
INSTALL_SCRIPT="$REPO_ROOT/install.sh"
UNINSTALL_SCRIPT="$REPO_ROOT/uninstall.sh"

test_dir="$(mktemp -d "${TMPDIR:-/tmp}/agy_stage_test.XXXXXX")"
trap 'command rm -rf -- "$test_dir"' EXIT

typeset -i pass=0 fail=0

ok() {
  (( pass++ )) || true
  print -r -- "[PASS] $1"
}

bad() {
  (( fail++ )) || true
  print -u2 -r -- "[FAIL] $1"
}

init_mock_fork() {
  local dir="$1"
  mkdir -p "$dir"
  git -C "$dir" init -q -b main
  git -C "$dir" config user.name "Test User"
  git -C "$dir" config user.email "test@example.com"
  print -r -- "# upstream fork" > "$dir/README.md"
  git -C "$dir" add README.md
  git -C "$dir" commit -q -m "chore: initial commit"
}

# 1. Stage into mock zsh-users/zsh-completions fork
zc_fork="$test_dir/zsh-completions-fork"
init_mock_fork "$zc_fork"
"$STAGE_SCRIPT" zsh-completions "$zc_fork" >/dev/null
git -C "$zc_fork" checkout -q feat/agy-completion
if [[ -f "$zc_fork/src/_agy" ]] && cmp -s "$REPO_ROOT/completions/zsh/_agy" "$zc_fork/src/_agy"; then
  ok "Stages src/_agy on feat/agy-completion for zsh-users/zsh-completions"
else
  bad "zsh-completions staging mismatch"
fi

# 2. Stage into mock ohmyzsh/ohmyzsh fork
omz_fork="$test_dir/ohmyzsh-fork"
init_mock_fork "$omz_fork"
"$STAGE_SCRIPT" ohmyzsh "$omz_fork" >/dev/null
git -C "$omz_fork" checkout -q feat/agy-plugin
if [[ -f "$omz_fork/plugins/agy/agy.plugin.zsh" && -f "$omz_fork/plugins/agy/completions/_agy" && -f "$omz_fork/plugins/agy/README.md" ]]; then
  ok "Stages plugins/agy/* on feat/agy-plugin for ohmyzsh/ohmyzsh"
else
  bad "ohmyzsh plugin staging mismatch"
fi

# 3. Stage into mock scop/bash-completion fork
bc_fork="$test_dir/bash-completion-fork"
init_mock_fork "$bc_fork"
"$STAGE_SCRIPT" bash-completion "$bc_fork" >/dev/null
git -C "$bc_fork" checkout -q feat/agy-completion
if [[ -f "$bc_fork/completions/agy" && -L "$bc_fork/completions/antigravity" ]]; then
  ok "Stages completions/agy + completions/antigravity symlink for scop/bash-completion"
else
  bad "bash-completion staging mismatch"
fi

# 4. Safety guard: refuses to touch live ZSH directory or self repo
if ZSH="$omz_fork" "$STAGE_SCRIPT" ohmyzsh "$omz_fork" >/dev/null 2>&1; then
  bad "Should refuse to modify live ZSH installation"
else
  ok "Refuses to modify live Oh My Zsh installation"
fi

if "$STAGE_SCRIPT" zsh-completions "$REPO_ROOT" >/dev/null 2>&1; then
  bad "Should refuse to stage into agy-completions repo itself"
else
  ok "Refuses to stage into agy-completions repo itself"
fi

# 5. Test install.sh --all + uninstall.sh in isolated HOME (preserving 0700 parent dir)
fake_home="$test_dir/fake_home"
mkdir -p "$fake_home/.oh-my-zsh/custom"
mkdir -p -m 700 "$fake_home/private_zsh_funcs"
touch "$fake_home/.zcompdump-test"

HOME="$fake_home" ZDOTDIR="$fake_home" ZSH="$fake_home/.oh-my-zsh" \
  XDG_CONFIG_HOME="" XDG_DATA_HOME="" ZSH_CUSTOM="" BASH_COMPLETION_USER_DIR="" \
  "$INSTALL_SCRIPT" --zsh-dir "$fake_home/private_zsh_funcs" >/dev/null

zmodload -F zsh/stat b:zstat
typeset -A dir_st
zstat -H dir_st -- "$fake_home/private_zsh_funcs"
if (( (dir_st[mode] & 8#777) == 8#700 )); then
  ok "install.sh preserves strict 0700 permissions on pre-existing parent directory"
else
  bad "install.sh weakened permissions on pre-existing 0700 parent directory"
fi

HOME="$fake_home" ZDOTDIR="$fake_home" ZSH="$fake_home/.oh-my-zsh" \
  XDG_CONFIG_HOME="" XDG_DATA_HOME="" ZSH_CUSTOM="" BASH_COMPLETION_USER_DIR="" \
  "$INSTALL_SCRIPT" --all --omz-plugin >/dev/null

if [[ -L "$fake_home/.oh-my-zsh/custom/completions/_agy" \
   && -L "$fake_home/.oh-my-zsh/custom/plugins/agy" \
   && -L "$fake_home/.local/share/bash-completion/completions/agy" \
   && -L "$fake_home/.local/share/bash-completion/completions/antigravity" \
   && -L "$fake_home/.config/fish/completions/agy.fish" \
   && -L "$fake_home/.config/fish/completions/antigravity.fish" \
   && ! -e "$fake_home/.zcompdump-test" ]]; then
  ok "install.sh --all --omz-plugin symlinks Zsh, OMZ, Bash, Fish and clears stale zcompdump"
else
  bad "install.sh --all --omz-plugin failed to create expected symlinks"
fi

HOME="$fake_home" ZDOTDIR="$fake_home" ZSH="$fake_home/.oh-my-zsh" \
  XDG_CONFIG_HOME="" XDG_DATA_HOME="" ZSH_CUSTOM="" BASH_COMPLETION_USER_DIR="" \
  "$UNINSTALL_SCRIPT" >/dev/null

if [[ ! -e "$fake_home/.oh-my-zsh/custom/completions/_agy" \
   && ! -e "$fake_home/.oh-my-zsh/custom/plugins/agy" \
   && ! -e "$fake_home/.local/share/bash-completion/completions/agy" \
   && ! -e "$fake_home/.config/fish/completions/agy.fish" ]]; then
  ok "uninstall.sh cleanly removes all symlinks"
else
  bad "uninstall.sh left behind symlinks"
fi

print -r -- ""
print -r -- "Staging & Installer Summary: $pass passed, $fail failed"
(( fail == 0 ))
