#!/bin/sh
# Hermetic POSIX /bin/sh test suite for `install.sh` and `uninstall.sh`
# running with ZERO `zsh` binary on PATH.
# SPDX-License-Identifier: MIT

set -eu

SCRIPT_DIR="$(CDPATH= cd -P -- "$(dirname -- "$0")" && pwd -P)"
REPO_ROOT="$(CDPATH= cd -P -- "$SCRIPT_DIR/.." && pwd -P)"
INSTALL_SCRIPT="$REPO_ROOT/install.sh"
UNINSTALL_SCRIPT="$REPO_ROOT/uninstall.sh"

TEST_TMP="$(mktemp -d "${TMPDIR:-/tmp}/agy_posix_inst.XXXXXX")"
trap 'rm -rf -- "$TEST_TMP"' EXIT INT TERM

pass_count=0
fail_count=0

ok() {
  pass_count=$(( pass_count + 1 ))
  printf '[PASS] %s\n' "$1"
}

bad() {
  fail_count=$(( fail_count + 1 ))
  printf '[FAIL] %s\n' "$1" >&2
}

# Build restricted `no_zsh_bin` PATH containing ONLY POSIX base utilities (zero `zsh`!).
NO_ZSH_BIN="$TEST_TMP/no_zsh_bin"
mkdir -p -- "$NO_ZSH_BIN"

for util in sh ln mkdir rm dirname basename readlink cat '[' test; do
  util_path=""
  for cand_dir in /bin /usr/bin; do
    if [ -x "$cand_dir/$util" ]; then
      util_path="$cand_dir/$util"
      break
    fi
  done
  if [ -z "$util_path" ]; then
    cand="$(command -v "$util" 2>/dev/null || true)"
    case "$cand" in
      /*) util_path="$cand" ;;
    esac
  fi
  if [ -n "$util_path" ]; then
    ln -s -- "$util_path" "$NO_ZSH_BIN/$util"
  fi
done

# 1. Confirm zero `zsh` binary exists on restricted PATH
if PATH="$NO_ZSH_BIN" /bin/sh -c 'command -v zsh >/dev/null 2>&1'; then
  bad "Restricted NO_ZSH_BIN unexpectedly exposes zsh"
else
  ok "Restricted NO_ZSH_BIN contains zero zsh binary (! command -v zsh)"
fi

run_no_zsh() {
  _rnz_home="$1"
  _rnz_shell="$2"
  shift 2
  HOME="$_rnz_home" \
  ZDOTDIR="$_rnz_home" \
  ZSH="$_rnz_home/.oh-my-zsh" \
  ZSH_CUSTOM="" \
  ZSH_COMPDUMP="" \
  XDG_CONFIG_HOME="" \
  XDG_DATA_HOME="" \
  BASH_COMPLETION_USER_DIR="" \
  SHELL="$_rnz_shell" \
  PATH="$NO_ZSH_BIN" \
  "$@"
}

# 2. `--help` and `--dry-run --all` without `zsh`
help_home="$TEST_TMP/help_home"
mkdir -p -- "$help_home"
help_out="$(run_no_zsh "$help_home" "/bin/sh" "$INSTALL_SCRIPT" --help)"
case "$help_out" in
  *"Usage: ./install.sh"*--omz-plugin*--dry-run*)
    ok "install.sh --help succeeds under POSIX /bin/sh without zsh"
    ;;
  *)
    bad "install.sh --help output missing expected options"
    ;;
esac

dry_out="$(run_no_zsh "$help_home" "/bin/sh" "$INSTALL_SCRIPT" --dry-run --all)"
if [ ! -e "$help_home/.local" ] && [ ! -e "$help_home/.config" ]; then
  case "$dry_out" in
    *"[dry-run] ln -sfn"*"[dry-run] refresh ~/.zcompdump*"*)
      ok "install.sh --dry-run --all prints actions without modifying filesystem"
      ;;
    *)
      bad "install.sh --dry-run --all output missing dry-run markers"
      ;;
  esac
else
  bad "install.sh --dry-run --all modified filesystem"
fi

# 3. Smart `$SHELL` auto-detection: SHELL=/bin/bash, SHELL=/usr/bin/fish, SHELL=/bin/zsh
bash_auto="$TEST_TMP/bash_auto"
mkdir -p -- "$bash_auto"
bash_out="$(run_no_zsh "$bash_auto" "/bin/bash" "$INSTALL_SCRIPT")"
if [ -L "$bash_auto/.local/share/bash-completion/completions/agy" ] \
   && [ -L "$bash_auto/.local/share/bash-completion/completions/antigravity" ] \
   && [ ! -e "$bash_auto/.local/share/zsh" ] \
   && [ ! -e "$bash_auto/.config/fish" ]; then
  case "$bash_out" in
    *"reload Bash"*)
      ok "Bare install.sh auto-detects SHELL=/bin/bash and prints Bash reload hint"
      ;;
    *)
      bad "Bare install.sh with SHELL=/bin/bash printed wrong reload hint: $bash_out"
      ;;
  esac
else
  bad "Bare install.sh failed SHELL=/bin/bash auto-detection"
fi

fish_auto="$TEST_TMP/fish_auto"
mkdir -p -- "$fish_auto"
fish_out="$(run_no_zsh "$fish_auto" "/usr/bin/fish" "$INSTALL_SCRIPT")"
if [ -L "$fish_auto/.config/fish/completions/agy.fish" ] \
   && [ -L "$fish_auto/.config/fish/completions/antigravity.fish" ] \
   && [ ! -e "$fish_auto/.local/share/bash-completion" ] \
   && [ ! -e "$fish_auto/.local/share/zsh" ]; then
  case "$fish_out" in
    *"Fish autoloads"*)
      ok "Bare install.sh auto-detects SHELL=/usr/bin/fish and prints Fish reload hint"
      ;;
    *)
      bad "Bare install.sh with SHELL=/usr/bin/fish printed wrong reload hint: $fish_out"
      ;;
  esac
else
  bad "Bare install.sh failed SHELL=/usr/bin/fish auto-detection"
fi

zsh_auto="$TEST_TMP/zsh_auto"
mkdir -p -- "$zsh_auto"
: > "$zsh_auto/.zcompdump-stale"
zsh_out="$(run_no_zsh "$zsh_auto" "/bin/zsh" "$INSTALL_SCRIPT")"
if [ -L "$zsh_auto/.local/share/zsh/site-functions/_agy" ] \
   && [ ! -e "$zsh_auto/.zcompdump-stale" ] \
   && [ ! -e "$zsh_auto/.local/share/bash-completion" ] \
   && [ ! -e "$zsh_auto/.config/fish" ]; then
  case "$zsh_out" in
    *"reload Zsh"*)
      ok "Bare install.sh auto-detects SHELL=/bin/zsh (XDG fallback) and clears stale zcompdump"
      ;;
    *)
      bad "Bare install.sh with SHELL=/bin/zsh printed wrong reload hint: $zsh_out"
      ;;
  esac
else
  bad "Bare install.sh failed SHELL=/bin/zsh auto-detection"
fi

# 4. Explicit `--bash`, `--fish`, `--all --omz-plugin`, `0700` preservation, and directory overwrite guard
exp_home="$TEST_TMP/exp_home"
mkdir -p -- "$exp_home/.oh-my-zsh/custom"
mkdir -p -m 700 -- "$exp_home/private_comp"

run_no_zsh "$exp_home" "/bin/sh" "$INSTALL_SCRIPT" --zsh-dir="$exp_home/private_comp" >/dev/null
perm_line="$(ls -ld "$exp_home/private_comp")"
case "$perm_line" in
  drwx------*)
    if [ -L "$exp_home/private_comp/_agy" ]; then
      ok "install.sh --zsh-dir preserves strict 0700 permissions on pre-existing directory"
    else
      bad "install.sh --zsh-dir failed to create _agy symlink"
    fi
    ;;
  *)
    bad "install.sh weakened 0700 parent directory permissions: $perm_line"
    ;;
esac

if run_no_zsh "$exp_home" "/bin/sh" "$INSTALL_SCRIPT" --zsh-dir="" >/dev/null 2>&1; then
  bad "install.sh should reject empty --zsh-dir="
else
  ok "install.sh rejects empty --zsh-dir="
fi

bash_only="$TEST_TMP/bash_only"
mkdir -p -- "$bash_only"
run_no_zsh "$bash_only" "/bin/zsh" "$INSTALL_SCRIPT" --bash >/dev/null
if [ -L "$bash_only/.local/share/bash-completion/completions/agy" ] \
   && [ ! -e "$bash_only/.local/share/zsh" ]; then
  ok "install.sh --bash installs Bash completions without zsh"
else
  bad "install.sh --bash failed"
fi

fish_only="$TEST_TMP/fish_only"
mkdir -p -- "$fish_only"
run_no_zsh "$fish_only" "/bin/zsh" "$INSTALL_SCRIPT" --fish >/dev/null
if [ -L "$fish_only/.config/fish/completions/agy.fish" ] \
   && [ ! -e "$fish_only/.local/share/zsh" ]; then
  ok "install.sh --fish installs Fish completions without zsh"
else
  bad "install.sh --fish failed"
fi

: > "$exp_home/.zcompdump-host"
run_no_zsh "$exp_home" "/bin/sh" "$INSTALL_SCRIPT" --all --omz-plugin >/dev/null
if [ -L "$exp_home/.oh-my-zsh/custom/completions/_agy" ] \
   && [ -L "$exp_home/.oh-my-zsh/custom/plugins/agy" ] \
   && [ -L "$exp_home/.local/share/bash-completion/completions/agy" ] \
   && [ -L "$exp_home/.local/share/bash-completion/completions/antigravity" ] \
   && [ -L "$exp_home/.config/fish/completions/agy.fish" ] \
   && [ -L "$exp_home/.config/fish/completions/antigravity.fish" ] \
   && [ ! -e "$exp_home/.zcompdump-host" ]; then
  ok "install.sh --all --omz-plugin creates all Zsh, OMZ, Bash, and Fish symlinks without zsh"
else
  bad "install.sh --all --omz-plugin failed to create expected symlinks"
fi

# Verify invocation through a symlinked installer + uninstaller works cleanly
link_bin="$TEST_TMP/link_bin"
mkdir -p -- "$link_bin"
ln -s -- "$INSTALL_SCRIPT" "$link_bin/agy-install"
ln -s -- "$UNINSTALL_SCRIPT" "$link_bin/agy-uninstall"

# 5. `uninstall.sh` without `zsh`: removes owned symlinks, preserves foreign/traversal/cyclic symlinks & real files/dirs
run_no_zsh "$exp_home" "/bin/sh" "$link_bin/agy-uninstall" >/dev/null
if [ ! -e "$exp_home/.oh-my-zsh/custom/completions/_agy" ] \
   && [ ! -L "$exp_home/.oh-my-zsh/custom/completions/_agy" ] \
   && [ ! -e "$exp_home/.oh-my-zsh/custom/plugins/agy" ] \
   && [ ! -e "$exp_home/.local/share/bash-completion/completions/agy" ] \
   && [ ! -e "$exp_home/.local/share/bash-completion/completions/antigravity" ] \
   && [ ! -e "$exp_home/.config/fish/completions/agy.fish" ] \
   && [ ! -e "$exp_home/.config/fish/completions/antigravity.fish" ]; then
  ok "uninstall.sh removes all owned symlinks without zsh (even when invoked via symlink)"
else
  bad "uninstall.sh failed to remove all owned symlinks"
fi

# Adversarial foreign, relative traversal, cyclic symlink, and real file/directory preservation checks
adv_home="$TEST_TMP/adv_home"
mkdir -p -- \
  "$adv_home/.oh-my-zsh/custom/completions" \
  "$adv_home/.oh-my-zsh/custom/plugins/agy" \
  "$adv_home/.local/share/zsh/site-functions" \
  "$adv_home/.local/share/bash-completion/completions" \
  "$adv_home/.config/fish/completions" \
  "$TEST_TMP/foreign_repo"

printf 'foreign\n' > "$TEST_TMP/foreign_repo/_agy"
printf 'real-file\n' > "$adv_home/.local/share/bash-completion/completions/agy"
printf 'keep-plugin\n' > "$adv_home/.oh-my-zsh/custom/plugins/agy/custom.zsh"

# Foreign absolute symlink
ln -s -- "$TEST_TMP/foreign_repo/_agy" "$adv_home/.oh-my-zsh/custom/completions/_agy"
# Foreign `../../` relative traversal symlink starting from `$REPO_ROOT/..`
ln -s -- "$REPO_ROOT/../../.." "$adv_home/.local/share/zsh/site-functions/_agy"
# Mutual 2-node cyclic symlink (`antigravity` <-> `cycle_peer`)
ln -s -- "cycle_peer" "$adv_home/.local/share/bash-completion/completions/antigravity"
ln -s -- "antigravity" "$adv_home/.local/share/bash-completion/completions/cycle_peer"
# Self-cyclic symlink (`agy.fish -> agy.fish`)
ln -s -- "agy.fish" "$adv_home/.config/fish/completions/agy.fish"
# Owned relative symlink pointing into `$REPO_ROOT` (`antigravity.fish -> $REPO_ROOT/completions/fish/agy.fish`)
ln -s -- "$REPO_ROOT/completions/fish/agy.fish" "$adv_home/.config/fish/completions/antigravity.fish"
# Symlinked `.zcompdump` pointing to victim file (must NOT delete symlink or target)
printf 'precious\n' > "$TEST_TMP/zcompdump_victim"
ln -s -- "$TEST_TMP/zcompdump_victim" "$adv_home/.zcompdump-link"

# Confirm install.sh refuses to overwrite real directory `$omz_custom/plugins/agy`
if run_no_zsh "$adv_home" "/bin/sh" "$INSTALL_SCRIPT" --omz-plugin >/dev/null 2>&1; then
  bad "install.sh should refuse to overwrite real directory at plugins/agy"
else
  ok "install.sh refuses to overwrite pre-existing real directory at plugins/agy"
fi

run_no_zsh "$adv_home" "/bin/sh" "$UNINSTALL_SCRIPT" >/dev/null

if [ -L "$adv_home/.oh-my-zsh/custom/completions/_agy" ] \
   && [ -L "$adv_home/.local/share/zsh/site-functions/_agy" ] \
   && [ -L "$adv_home/.local/share/bash-completion/completions/antigravity" ] \
   && [ -L "$adv_home/.config/fish/completions/agy.fish" ] \
   && [ -f "$adv_home/.local/share/bash-completion/completions/agy" ] \
   && [ -d "$adv_home/.oh-my-zsh/custom/plugins/agy" ] \
   && [ -f "$adv_home/.oh-my-zsh/custom/plugins/agy/custom.zsh" ] \
   && [ -L "$adv_home/.zcompdump-link" ] \
   && [ "$(cat "$TEST_TMP/zcompdump_victim")" = "precious" ] \
   && [ ! -e "$adv_home/.config/fish/completions/antigravity.fish" ] \
   && [ ! -L "$adv_home/.config/fish/completions/antigravity.fish" ]; then
  ok "uninstall.sh preserves foreign, ../../ traversal, cyclic symlinks, and real files/dirs while removing owned symlink"
else
  bad "uninstall.sh mishandled foreign/traversal/cyclic symlinks or real files/dirs"
fi

printf '\nPOSIX Installer Summary: %d passed, %d failed\n' "$pass_count" "$fail_count"
[ "$fail_count" -eq 0 ]
