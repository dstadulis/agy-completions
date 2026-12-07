#!/usr/bin/env bash
# Hermetic Bash 3.2+ completion unit test suite for `completions/bash/agy`.
# SPDX-License-Identifier: MIT

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
BASH_COMP="$REPO_ROOT/completions/bash/agy"

TEST_TMP="$(mktemp -d "${TMPDIR:-/tmp}/agy_bash_test.XXXXXX")"
trap 'rm -rf "$TEST_TMP"' EXIT

GEMINI_DIR="$TEST_TMP/home/.gemini"
BRAIN_DIR="$GEMINI_DIR/antigravity-cli/brain"
mkdir -p "$TEST_TMP/bin" "$TEST_TMP/home/.cache" "$TEST_TMP/proj/.agents/agents" \
  "$BRAIN_DIR/22222222-3333-4444-5555-666666666666" \
  "$TEST_TMP/dir_one" "$TEST_TMP/dir_two"

cat > "$TEST_TMP/proj/.agents/agents/custom-reviewer.md" <<'EOF'
---
name: custom-reviewer
description: Custom reviewer agent
---
EOF

cat > "$TEST_TMP/bin/agy" <<'EOF'
#!/bin/sh
case "$1" in
  --help|-h)
    cat >&2 <<'HELP'
Usage of antigravity:
  --sandbox                       Run in a sandbox
Available subcommands:
  mcp             Manage MCP servers
HELP
    ;;
  mcp)
    if [ "$2" = "list" ]; then
      cat <<'MCP'
NAME        TYPE   STATUS    COMMAND/URL
alpha-mcp   http   enabled   https://example.com/mcp
beta-mcp    stdio  disabled  npx -y beta
MCP
    fi
    ;;
  plugin|plugins)
    if [ "$2" = "list" ]; then
      cat <<'PLUG'
Installed plugins:
- plug-on (enabled)
- plug-off (disabled)
PLUG
    fi
    ;;
esac
EOF
chmod +x "$TEST_TMP/bin/agy"

export HOME="$TEST_TMP/home"
export XDG_CACHE_HOME="$TEST_TMP/home/.cache"
export PATH="$TEST_TMP/bin:$PATH"
cd "$TEST_TMP/proj"

# shellcheck source=../completions/bash/agy
source "$BASH_COMP"

PASS=0
FAIL=0

run_complete() {
    COMP_WORDS=("$@")
    COMP_CWORD=$((${#COMP_WORDS[@]} - 1))
    COMP_LINE="${COMP_WORDS[*]}"
    COMP_POINT=${#COMP_LINE}
    COMP_WORDBREAKS=$' \t\n"\'><=;|&(:'
    COMPREPLY=()
    _agy
}

assert_has() {
    local label="$1"
    shift
    local needle found item
    local missing=""
    for needle in "$@"; do
        found=0
        for item in ${COMPREPLY[@]+"${COMPREPLY[@]}"}; do
            if [[ "$item" == "$needle" ]]; then
                found=1
                break
            fi
        done
        if [[ $found -eq 0 ]]; then
            missing="$missing $needle"
        fi
    done
    if [[ -z "$missing" ]]; then
        PASS=$((PASS + 1))
        printf '[PASS] %s\n' "$label"
    else
        FAIL=$((FAIL + 1))
        printf '[FAIL] %s — missing:%s (got: %s)\n' "$label" "$missing" "${COMPREPLY[*]-}" >&2
    fi
}

# 1. Top-level `--` flags
run_complete agy --
assert_has 'Top-level long flags (agy --)' --add-dir --agent --continue --conversation --dangerously-skip-permissions --effort --help --mode --model --output-format --print --sandbox --version

# 2. Single-dash flags
run_complete agy -
assert_has 'Short and long flags (agy -)' -c -h -i -p --model --sandbox

# 3. Subcommands
run_complete agy ""
assert_has 'Top-level subcommands (agy )' acp agent agents changelog help install mcp mic-serve models plugin plugins remote-control update

# 4. Space-separated `--effort `
run_complete agy --effort ""
assert_has 'Space-separated --effort' low medium high xhigh max

# 5. Bash COMP_WORDBREAKS `=` split: `agy --effort=` -> ("agy" "--effort" "=")
run_complete agy --effort =
assert_has 'Equals-split agy --effort=' low medium high xhigh max

# 6. Bash COMP_WORDBREAKS `=` split with prefix: `agy --effort=xh` -> ("agy" "--effort" "=" "xh")
run_complete agy --effort = xh
assert_has 'Equals-split prefix agy --effort=xh' xhigh

# 7. `--mode`
run_complete agy --mode ""
assert_has 'Execution mode (agy --mode)' accept-edits auto plan

# 8. `--model`
run_complete agy --model ""
assert_has 'Model IDs (agy --model)' gemini-4-carbon-high gemini-4-neon-high claude-opus-5-5-high

# 9. `--agent` (built-in + workspace custom)
run_complete agy --agent ""
assert_has 'Agents (agy --agent)' self research image-generator custom-reviewer

# 10. `--conversation`
run_complete agy --conversation ""
assert_has 'Conversation IDs (agy --conversation)' 22222222-3333-4444-5555-666666666666

# 11. `--add-dir` directories
run_complete agy --add-dir "$TEST_TMP/dir_"
assert_has 'Directories (agy --add-dir)' "$TEST_TMP/dir_one" "$TEST_TMP/dir_two"

# 12. Flag arity before subcommand (`agy -p hello --mod` stays top-level)
run_complete agy -p hello --mod
assert_has 'Top-level flag after -p hello' --mode --model

# 13. `agy mcp `
run_complete agy mcp ""
assert_has 'MCP subcommands (agy mcp)' add remove list enable disable

# 14. `agy mcp add -t `
run_complete agy mcp add -t ""
assert_has 'MCP add --type (agy mcp add -t)' stdio http

# 15. Dynamic MCP server lookups
run_complete agy mcp remove ""
assert_has 'Dynamic MCP remove' alpha-mcp beta-mcp
run_complete agy mcp enable ""
assert_has 'Dynamic MCP enable (disabled servers)' beta-mcp
run_complete agy mcp disable ""
assert_has 'Dynamic MCP disable (enabled servers)' alpha-mcp

# 16. `agy plugin ` & `agy plugin import ` & dynamic plugins
run_complete agy plugin ""
assert_has 'Plugin subcommands (agy plugin)' list import install uninstall enable disable validate link help
run_complete agy plugin import ""
assert_has 'Plugin import sources (agy plugin import)' gemini claude
run_complete agy plugin uninstall ""
assert_has 'Dynamic plugin uninstall' plug-on plug-off
run_complete agy plugin enable ""
assert_has 'Dynamic plugin enable' plug-off
run_complete agy plugin disable ""
assert_has 'Dynamic plugin disable' plug-on

# 17. `agy remote-control ` & `agy remote-control start --`
run_complete agy remote-control ""
assert_has 'Remote-control subcommands' start status stop
run_complete agy remote-control start --
assert_has 'Remote-control start flags' --name --session --help

# 18. `agy mic-serve --addr ` (including colon handling when `127.0.0.1:47` is completed)
run_complete agy mic-serve --addr ""
assert_has 'Mic-serve full address' '127.0.0.1:4713'
COMP_WORDS=(agy mic-serve --addr "127.0.0.1:47")
COMP_CWORD=3
COMPREPLY=()
_agy
assert_has 'Mic-serve colon-trimmed suffix' '4713'

# 19. Cache symlink-clobber & 0600 permissions check
CACHE_FILE="$TEST_TMP/home/.cache/agy/agy-bash-help.cache"
if [[ -f "$CACHE_FILE" && ! -L "$CACHE_FILE" ]]; then
    PASS=$((PASS + 1))
    printf '[PASS] %s\n' "Help cache created as regular file"
else
    FAIL=$((FAIL + 1))
    printf '[FAIL] %s\n' "Help cache missing or symlink" >&2
fi
VICTIM_FILE="$TEST_TMP/victim.txt"
printf 'keep\n' > "$VICTIM_FILE"
ln -sf "$VICTIM_FILE" "$CACHE_FILE"
_agy_extra_help_items FLAG >/dev/null
if [[ "$(cat "$VICTIM_FILE")" == "keep" ]]; then
    PASS=$((PASS + 1))
    printf '[PASS] %s\n' "Refuses to clobber symlinked help cache"
else
    FAIL=$((FAIL + 1))
    printf '[FAIL] %s\n' "Clobbered symlinked help cache target" >&2
fi
rm -f "$CACHE_FILE"

# 20. Security regression: untrusted `.agents/agents/*.md` filenames with `$(...)`, backticks, globs, symlinks, and `failglob`
PWN_MARKER="$TEST_TMP/proj/pwned_marker"
INJECT_MD="$TEST_TMP/proj/.agents/agents/"'$(touch pwned_marker).md'
BACKTICK_MD="$TEST_TMP/proj/.agents/agents/"'bt`touch pwned_marker`.md'
GLOB_MD="$TEST_TMP/proj/.agents/agents/glob*[meta].md"
SYMLINK_MD="$TEST_TMP/proj/.agents/agents/symlink-agent.md"
printf '%s\n' '---' 'name: evil' '---' > "$INJECT_MD"
printf '%s\n' '---' 'name: bt' '---' > "$BACKTICK_MD"
printf '%s\n' '---' 'name: glob' '---' > "$GLOB_MD"
ln -sf "$VICTIM_FILE" "$SYMLINK_MD"

shopt -s failglob
run_complete agy --agent ""
assert_has 'Valid agents survive failglob + crafted filenames (agy --agent)' self research image-generator custom-reviewer
run_complete agy acp --agent ""
assert_has 'Valid agents survive failglob + crafted filenames (agy acp --agent)' self research image-generator custom-reviewer
shopt -u failglob

if [[ ! -e "$PWN_MARKER" ]]; then
    PASS=$((PASS + 1))
    printf '[PASS] %s\n' "No command-substitution execution on crafted .agents/agents/*.md filename"
else
    FAIL=$((FAIL + 1))
    printf '[FAIL] %s\n' "Command substitution executed from crafted agent filename!" >&2
fi

bad_leak=0
for item in ${COMPREPLY[@]+"${COMPREPLY[@]}"}; do
    case "$item" in
        *touch*|*glob*|*symlink-agent*)
            bad_leak=1
            ;;
    esac
done
if [[ $bad_leak -eq 0 ]]; then
    PASS=$((PASS + 1))
    printf '[PASS] %s\n' "Rejects metacharacter and symlink agent filenames from COMPREPLY"
else
    FAIL=$((FAIL + 1))
    printf '[FAIL] %s\n' "Leaked crafted or symlinked agent filename into COMPREPLY" >&2
fi

printf '\nBash Summary: %d passed, %d failed\n' "$PASS" "$FAIL"
[[ $FAIL -eq 0 ]]
