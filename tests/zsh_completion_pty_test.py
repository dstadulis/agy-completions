#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
"""Hermetic interactive Zsh PTY tab-completion test suite for `completions/zsh/_agy`."""

from __future__ import annotations

import fcntl
import os
import pty
import re
import select
import shutil
import stat
import struct
import tempfile
import termios
import time
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent.parent
ZSH_COMP_DIR = REPO_ROOT / "completions" / "zsh"

ANSI_RE = re.compile(
    r"\x1b\[[0-9;?]*[a-zA-Z]|\x1b\][^\x07\x1b]*(?:\x07|\x1b\\)|\x1b[()][AB0-9]|\x1b[>=]|\r"
)


def strip_ansi(s: str) -> str:
    return ANSI_RE.sub("", s)


def resolve_backspaces(s: str) -> str:
    out: list[str] = []
    for ch in s:
        if ch == "\x08":
            if out:
                out.pop()
        else:
            out.append(ch)
    return "".join(out)


def create_mock_agy(bin_path: Path, extra_flag: bool = False) -> None:
    extra_flag_line = (
        "  --future-telepathy              Enable experimental telepathic prompt input (default [])\n"
        if extra_flag
        else ""
    )
    extra_sub_line = "  teleport        Teleport workspace to cloud environment\n" if extra_flag else ""
    script = f"""#!/bin/sh
case "$1" in
  --help|-h|help)
    cat >&2 <<'EOF'
Usage of antigravity:
  --add-dir                       Add a directory to the workspace (repeatable) (default [])
  --agent                         Agent for the current CLI session
  -c                              Short alias for --continue
  --continue                      Continue the most recent conversation
  --conversation                  Resume a previous conversation by ID
  --dangerously-skip-permissions  Auto-approve all tool permission requests without prompting
  --disable-slash-commands        Disable slash command and skill expansion in print mode
  --effort                        Reasoning effort for the current CLI session (low|medium|high|xhigh|max)
{extra_flag_line}  -i                              Short alias for --prompt-interactive
  --input-format                  Input format for print mode (text, stream-json)
  --json-schema                   Optional JSON schema string or path to a schema file
  --log-file                      Override CLI log file path
  --mode                          Set the agent execution mode for this session (accept-edits, auto, plan)
  --model                         Model for the current CLI session
  --new-project                   Create a new project for this session
  --output-format                 Output format for print mode (text, json, stream-json)
  -p                              Short alias for --print
  --print                         Run a single prompt non-interactively and print the response
  --print-timeout                 Optional time limit for print mode (default 0s)
  --project                       Project ID or project name for the current CLI session
  --prompt                        Alias for --print
  --prompt-interactive            Run an initial prompt interactively and continue the session
  --remote-agent                  Run conversations using remote agents
  --remote-control                Create a remote connection for the CLI session on start up
  --sandbox                       Run in a sandbox with terminal restrictions enabled
  --settings                      Settings for this session only

Available subcommands:
  acp             Start the Agent Client Protocol (ACP) stdio server
  agent           List available agents
  agents          List available agents
  changelog       Show changelog and release notes
  help            Show help for subcommands
  install         Configure environment paths and shell settings
  mcp             Manage MCP servers (add, remove, list, enable, disable)
  mic-serve       Serve microphone to a CLI on another host
  models          List available models
  plugin          Manage plugins (install, uninstall, list, enable, disable)
  plugins         Alias for plugin
  remote-control  Manage the remote-control background daemon (start, status, stop)
{extra_sub_line}  update          Update CLI
EOF
    exit 0
    ;;
  mcp)
    if [ "$2" = "list" ]; then
      cat <<'EOF'
NAME        TYPE   STATUS    COMMAND/URL
github-mcp  http   enabled   https://example.com/mcp
sqlite-mcp  stdio  disabled  npx -y sqlite-mcp
EOF
      exit 0
    fi
    ;;
  plugin|plugins)
    if [ "$2" = "list" ]; then
      cat <<'EOF'
Installed plugins:
- sample-enabled (enabled)
    Source:     antigravity
- sample-disabled (disabled)
    Source:     antigravity
EOF
      exit 0
    fi
    ;;
  models)
    cat <<'EOF'
Available models:
gemini-4-carbon-high
EOF
    exit 0
    ;;
  agent|agents)
    cat <<'EOF'
Available agents:
security-auditor
EOF
    exit 0
    ;;
esac
exit 0
"""
    bin_path.write_text(script, encoding="utf-8")
    bin_path.chmod(bin_path.stat().st_mode | stat.S_IXUSR | stat.S_IXGRP | stat.S_IXOTH)


def read_quiet(fd: int, initial_timeout: float = 1.5, quiet_timeout: float = 0.05) -> str:
    buf = bytearray()
    timeout = initial_timeout
    while True:
        r, _, _ = select.select([fd], [], [], timeout)
        if not r:
            break
        try:
            chunk = os.read(fd, 32768)
        except OSError:
            break
        if not chunk:
            break
        buf.extend(chunk)
        timeout = quiet_timeout
    return buf.decode("utf-8", errors="replace")


def main() -> int:
    tmp_base = "/tmp" if os.path.isdir("/tmp") else None
    test_tmp = Path(tempfile.mkdtemp(prefix="agy_zsh_pty_", dir=tmp_base))
    try:
        mock_bin = test_tmp / "bin"
        mock_home = test_tmp / "home"
        proj_dir = test_tmp / "proj"
        zdot = test_tmp / "zdot"
        for d in (
            mock_bin,
            mock_home / ".cache",
            proj_dir / ".agents" / "agents",
            test_tmp / "dir_alpha",
            test_tmp / "dir_beta",
            zdot,
        ):
            d.mkdir(parents=True, exist_ok=True)

        create_mock_agy(mock_bin / "agy", extra_flag=False)
        (mock_bin / "antigravity").symlink_to(mock_bin / "agy")

        # Mock executable with its own Zsh completion (`mytool --version`) for `agy mcp add` delegation check
        mytool = mock_bin / "mytool"
        mytool.write_text("#!/bin/sh\nexit 0\n", encoding="utf-8")
        mytool.chmod(0o755)
        extra_comp = test_tmp / "extra_comp"
        extra_comp.mkdir()
        (extra_comp / "_mytool").write_text(
            "#compdef mytool\n_arguments '--version[Show version]' '--verbose[Verbose]'\n",
            encoding="utf-8",
        )

        (proj_dir / ".agents" / "agents" / "security-auditor.md").write_text(
            "---\nname: security-auditor\ndescription: Audits code for security vulnerabilities\n---\nAudit.\n",
            encoding="utf-8",
        )

        conv_old = mock_home / ".gemini" / "antigravity-cli" / "brain" / "11111111-2222-3333-4444-555555555555"
        conv_new = mock_home / ".gemini" / "antigravity-cli" / "brain" / "22222222-3333-4444-5555-666666666666"
        conv_old.mkdir(parents=True)
        conv_new.mkdir(parents=True)
        os.utime(conv_old, (1700000000, 1700000000))
        os.utime(conv_new, (1760000000, 1760000000))

        (zdot / ".zshenv").write_text(
            "skip_global_compinit=1\n",
            encoding="utf-8",
        )
        (zdot / ".zshrc").write_text(
            f"""export HOME={str(mock_home)!r}
export XDG_CACHE_HOME={str(mock_home / '.cache')!r}
export PATH={str(mock_bin)!r}:"$PATH"
fpath=({str(ZSH_COMP_DIR)!r} {str(extra_comp)!r} $fpath)
autoload -Uz compinit
compinit -u -d {str(zdot / '.zcompdump')!r}
zstyle ':completion:*' matcher-list 'm:{{[:lower:][:upper:]-_}}={{[:upper:][:lower:]_-}}' 'r:|=*' 'l:|=* r:|=*'
zstyle ':completion:*' menu no
unsetopt listambiguous
setopt autolist
LISTMAX=9999
PROMPT='PROMPT> '
RPROMPT=''
alias ag='agy'
cd {str(proj_dir)!r}
print -r -- "__PTY_READY__"
""",
            encoding="utf-8",
        )

        pid, fd = pty.fork()
        if pid == 0:
            env = os.environ.copy()
            env["ZDOTDIR"] = str(zdot)
            env["HOME"] = str(mock_home)
            env["TERM"] = "xterm-256color"
            env["COLUMNS"] = "180"
            env["LINES"] = "80"
            os.execvpe("zsh", ["zsh", "-d", "-i"], env)

        fcntl.ioctl(fd, termios.TIOCSWINSZ, struct.pack("HHHH", 80, 180, 0, 0))

        banner = read_quiet(fd, initial_timeout=4.0, quiet_timeout=0.15)
        if "__PTY_READY__" not in banner:
            print("Failed to initialize hermetic Zsh PTY:")
            print(strip_ansi(banner))
            return 1

        passed = 0
        failed = 0

        def run_tab(typed: str) -> tuple[str, float]:
            os.write(fd, b"\x05\x15")
            read_quiet(fd, 0.15, 0.03)
            os.write(fd, typed.encode("utf-8"))
            read_quiet(fd, 0.5, 0.03)
            t0 = time.perf_counter()
            os.write(fd, b"\t")
            out = read_quiet(fd, 2.0, 0.05)
            ms = (time.perf_counter() - t0) * 1000.0
            os.write(fd, b"\x05\x15")
            read_quiet(fd, 0.15, 0.03)
            return strip_ansi(out), ms

        def check(label: str, typed: str, must_have=(), must_not_have=()) -> None:
            nonlocal passed, failed
            clean, ms = run_tab(typed)
            combined = resolve_backspaces(typed + clean)
            missing = [p for p in must_have if p not in combined]
            unwanted = [
                p
                for p in list(must_not_have) + ["nice(5) failed", "command not found", "parse error"]
                if p in clean
            ]
            if not missing and not unwanted:
                passed += 1
                print(f"[PASS] ({ms:5.1f}ms) {label}")
            else:
                failed += 1
                print(f"[FAIL] ({ms:5.1f}ms) {label}")
                if missing:
                    print(f"       Missing: {missing}")
                if unwanted:
                    print(f"       Unwanted: {unwanted}")
                print(f"       Output: {clean!r}")

        check(
            "Top-level long flags: `agy --<TAB>`",
            "agy --",
            must_have=[
                "--add-dir",
                "--agent",
                "--continue",
                "--conversation",
                "--dangerously-skip-permissions",
                "--disable-slash-commands",
                "--effort",
                "--help",
                "--input-format",
                "--json-schema",
                "--log-file",
                "--mode",
                "--model",
                "--new-project",
                "--output-format",
                "--print",
                "--print-timeout",
                "--project",
                "--prompt",
                "--prompt-interactive",
                "--remote-agent",
                "--remote-control",
                "--sandbox",
                "--settings",
                "--version",
            ],
        )
        check("Short & long flags: `agy -<TAB>`", "agy -", must_have=["-c", "-h", "-i", "-p", "--model"])
        check("Prefix completion: `agy --eff<TAB>`", "agy --eff", must_have=["--effort="])
        check("Binary alias `antigravity --eff<TAB>`", "antigravity --eff", must_have=["--effort="])
        check("Shell alias `ag --eff<TAB>`", "ag --eff", must_have=["--effort="])
        check("Full binary path `.../agy --eff<TAB>`", f"{mock_bin}/agy --eff", must_have=["--effort="])
        check("Enum space-separated: `agy --effort <TAB>`", "agy --effort ", must_have=["low", "medium", "high", "xhigh", "max"])
        check("Enum `=`-separated: `agy --effort=<TAB>`", "agy --effort=", must_have=["low", "medium", "high", "xhigh", "max"])
        check("Mode enum: `agy --mode <TAB>`", "agy --mode ", must_have=["accept-edits", "auto", "plan"])
        check("Input format enum: `agy --input-format <TAB>`", "agy --input-format ", must_have=["text", "stream-json"])
        check("Output format enum: `agy --output-format <TAB>`", "agy --output-format ", must_have=["text", "json", "stream-json"])
        check("Timeout values: `agy --print-timeout <TAB>`", "agy --print-timeout ", must_have=["0s", "30s", "1m", "5m", "1h"])
        check(
            "Model completion: `agy --model <TAB>`",
            "agy --model ",
            must_have=["gemini-4-carbon-high", "gemini-4-hydrogen-xhigh", "gemini-4-neon-high", "claude-opus-5-5-high"],
        )
        check(
            "Model completion (`=`-joined): `agy --model=gemini-4-carbon-<TAB>`",
            "agy --model=gemini-4-carbon-",
            must_have=["gemini-4-carbon-high", "gemini-4-carbon-medium", "gemini-4-carbon-low"],
        )
        check(
            "Agent completion (built-in + workspace `.agents/agents`): `agy --agent <TAB>`",
            "agy --agent ",
            must_have=["self", "research", "image-generator", "security-auditor"],
        )
        check("Agent completion (`=`-joined): `agy --agent=sec<TAB>`", "agy --agent=sec", must_have=["security-auditor"])
        check(
            "Conversation UUID completion: `agy --conversation <TAB>`",
            "agy --conversation ",
            must_have=["22222222-3333-4444-5555-666666666666", "11111111-2222-3333-4444-555555555555"],
        )
        check("Repeatable `--add-dir`", "agy --add-dir /tmp --add-", must_have=["--add-dir="])
        check("Directory completion (`--add-dir`)", f"agy --add-dir {test_tmp}/dir_", must_have=["dir_alpha", "dir_beta"])
        check("Directory completion (`--add-dir=`)", f"agy --add-dir={test_tmp}/dir_", must_have=["dir_alpha", "dir_beta"])
        check("Short `-p` takes prompt argument", "agy -p 'hello' --mod", must_have=["--mode", "--model"])
        check("Short `-i` takes prompt argument", "agy -i 'hello' --eff", must_have=["--effort="])
        check(
            "Mutual exclusion after `-c`",
            "agy -c --",
            must_have=["--model", "--sandbox"],
            must_not_have=["--continue ", "--conversation", "--new-project"],
        )
        check(
            "Top-level subcommands: `agy <TAB>`",
            "agy ",
            must_have=["acp", "agent", "agents", "changelog", "help", "install", "mcp", "mic-serve", "models", "plugin", "plugins", "remote-control", "update"],
        )
        check("MCP subcommands: `agy mcp <TAB>`", "agy mcp ", must_have=["add", "remove", "list", "enable", "disable"])
        check("MCP add flags: `agy mcp add -<TAB>`", "agy mcp add -", must_have=["-H", "--header", "-e", "--env", "-t", "--type", "-h", "--help"])
        check("MCP add `--type` enum: `agy mcp add -t <TAB>`", "agy mcp add -t ", must_have=["stdio", "http"])
        check("MCP add command delegation (`*:::_normal`)", "agy mcp add demo mytool --ver", must_have=["--version", "--verbose"])
        check("Dynamic MCP servers (`agy mcp remove <TAB>`)", "agy mcp remove ", must_have=["github-mcp", "sqlite-mcp"])
        check("Dynamic MCP enable (`agy mcp enable <TAB>`)", "agy mcp enable ", must_have=["sqlite-mcp"])
        check("Dynamic MCP disable (`agy mcp disable <TAB>`)", "agy mcp disable ", must_have=["github-mcp"])
        check("Plugin subcommands: `agy plugin <TAB>`", "agy plugin ", must_have=["list", "import", "install", "uninstall", "enable", "disable", "validate", "link", "help"])
        check("Plural alias: `agy plugins <TAB>`", "agy plugins ", must_have=["list", "import", "install", "uninstall", "validate"])
        check("Plugin import sources: `agy plugin import <TAB>`", "agy plugin import ", must_have=["gemini", "claude"])
        check("Plugin list flags: `agy plugin list --<TAB>`", "agy plugin list --", must_have=["--json"])
        check("Plugin validate flags: `agy plugin validate --<TAB>`", "agy plugin validate --", must_have=["--strict", "--json", "--help"])
        check("Dynamic plugins (`agy plugin uninstall <TAB>`)", "agy plugin uninstall ", must_have=["sample-enabled", "sample-disabled"])
        check("Dynamic plugins (`agy plugin enable <TAB>`)", "agy plugin enable ", must_have=["sample-disabled"])
        check("Dynamic plugins (`agy plugin disable <TAB>`)", "agy plugin disable ", must_have=["sample-enabled"])
        check("Remote-control subcommands", "agy remote-control ", must_have=["start", "status", "stop"])
        check("Remote-control start flags", "agy remote-control start --", must_have=["--name", "--session", "--help"])
        check("Install flags", "agy install --", must_have=["--dir", "--skip-aliases", "--skip-path", "--help"])
        check("Mic-serve `--addr` value with colon", "agy mic-serve --addr ", must_have=["127.0.0.1:4713"])
        check(
            "ACP public flags (hiding duplicate underscore flags)",
            "agy acp --",
            must_have=["--add-dir", "--agent", "--app-data-dir", "--gemini-dir", "--ide-mcp-port", "--login", "--sandbox", "--stdio"],
            must_not_have=["--app_data_dir", "--use_stubby_auth"],
        )
        check("ACP hyphen-insensitive `--app_d<TAB>`", "agy acp --app_d", must_have=["--app-data-dir="])
        check("ACP internal flag `--use_stubby<TAB>`", "agy acp --use_stubby", must_have=["--use_stubby_auth"])
        check("Help subcommands", "agy help ", must_have=["acp", "install", "mcp", "models", "plugin", "remote-control", "update"])

        # Upgrade mock `agy` in place (bump mtime + size) to verify self-updating `--help` discovery!
        time.sleep(0.05)
        create_mock_agy(mock_bin / "agy", extra_flag=True)
        os.utime(mock_bin / "agy", (time.time() + 10, time.time() + 10))
        check("Auto-discovery of future flag from `agy --help`", "agy --future-", must_have=["--future-telepathy"])
        check("Auto-discovery of future subcommand from `agy --help`", "agy tele", must_have=["teleport"])

        # Verify cache writer refuses to clobber a symlinked cache path (TOCTOU guard)
        victim = test_tmp / "victim.txt"
        victim.write_text("do-not-clobber\n", encoding="utf-8")
        help_cache = mock_home / ".cache" / "agy" / "agy-help.cache"
        help_cache.unlink(missing_ok=True)
        help_cache.symlink_to(victim)
        os.utime(mock_bin / "agy", (time.time() + 20, time.time() + 20))
        run_tab("agy --eff")
        if victim.read_text(encoding="utf-8") == "do-not-clobber\n":
            passed += 1
            print("[PASS] (  0.0ms) Refuses to clobber symlinked help cache")
        else:
            failed += 1
            print("[FAIL] (  0.0ms) Clobbered symlinked help cache target")
        help_cache.unlink(missing_ok=True)

        # Verify completion continues working under `setopt ksh_arrays`
        os.write(fd, b"\x05\x15setopt ksh_arrays; print -r -- __KSH_OK__\n")
        read_quiet(fd, 1.0, 0.05)
        check("Completion under `setopt ksh_arrays`: `agy --eff<TAB>`", "agy --eff", must_have=["--effort="])
        check("Subcommands under `setopt ksh_arrays`: `agy mcp <TAB>`", "agy mcp ", must_have=["add", "remove", "list"])

        os.write(fd, b"\x05\x15exit\n")
        os.close(fd)

        print(f"\nZsh PTY Summary: {passed} passed, {failed} failed")
        return 0 if failed == 0 else 1
    finally:
        shutil.rmtree(test_tmp, ignore_errors=True)


if __name__ == "__main__":
    raise SystemExit(main())
