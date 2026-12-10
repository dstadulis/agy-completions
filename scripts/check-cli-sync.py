#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
"""Verify CLI flag/subcommand parity, embedded copy sync, and syntax across Zsh, Bash, and Fish."""

from __future__ import annotations

import argparse
import json
import re
import shutil
import subprocess
import sys
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent.parent


def check_file_sync(errors: list[str]) -> None:
    pairs = [
        (REPO_ROOT / "completions/zsh/_agy", REPO_ROOT / "oh-my-zsh/plugins/agy/completions/_agy"),
        (REPO_ROOT / "completions/zsh/_agy", REPO_ROOT / "upstream/antigravity-cli/embeds/_agy"),
        (REPO_ROOT / "completions/bash/agy", REPO_ROOT / "upstream/antigravity-cli/embeds/agy.bash"),
        (REPO_ROOT / "completions/fish/agy.fish", REPO_ROOT / "upstream/antigravity-cli/embeds/agy.fish"),
    ]
    for canonical, copy_path in pairs:
        if not copy_path.exists():
            errors.append(f"Missing synced copy: {copy_path.relative_to(REPO_ROOT)} (run ./scripts/sync-copies.sh)")
            continue
        if canonical.read_bytes() != copy_path.read_bytes():
            errors.append(
                f"Out-of-sync file: {copy_path.relative_to(REPO_ROOT)} differs from {canonical.relative_to(REPO_ROOT)} (run ./scripts/sync-copies.sh)"
            )


def lint_fish_syntax(fish_path: Path, errors: list[str]) -> None:
    text = fish_path.read_text(encoding="utf-8")
    stack: list[tuple[str, int]] = []
    block_openers = {"function", "for", "if", "while", "switch", "begin"}

    for lineno, raw in enumerate(text.splitlines(), start=1):
        line = raw.strip()
        if not line or line.startswith("#"):
            continue

        # Check balanced single/double quotes on each line (ignoring escaped quotes).
        in_sq = False
        in_dq = False
        escaped = False
        for ch in line:
            if escaped:
                escaped = False
                continue
            if ch == "\\" and not in_sq:
                escaped = True
                continue
            if ch == "'" and not in_dq:
                in_sq = not in_sq
            elif ch == '"' and not in_sq:
                in_dq = not in_dq
        if in_sq or in_dq:
            errors.append(f"{fish_path.name}:{lineno}: unbalanced quote: {raw}")

        first_tok = line.split()[0].rstrip(";")
        if first_tok in block_openers:
            stack.append((first_tok, lineno))
        elif first_tok == "end":
            if not stack:
                errors.append(f"{fish_path.name}:{lineno}: unmatched 'end'")
            else:
                stack.pop()

    for opener, lineno in stack:
        errors.append(f"{fish_path.name}:{lineno}: unclosed '{opener}' block")

    if shutil.which("fish"):
        proc = subprocess.run(["fish", "--no-execute", str(fish_path)], capture_output=True, text=True)
        if proc.returncode != 0:
            errors.append(f"fish --no-execute failed: {proc.stderr.strip()}")


def check_shell_syntax(errors: list[str]) -> None:
    posix_sh_files = [
        REPO_ROOT / "install.sh",
        REPO_ROOT / "uninstall.sh",
        REPO_ROOT / "tests/posix_installer.test.sh",
    ]
    for sf in posix_sh_files:
        proc = subprocess.run(["/bin/sh", "-n", str(sf)], capture_output=True, text=True)
        if proc.returncode != 0:
            errors.append(f"/bin/sh -n failed on {sf.relative_to(REPO_ROOT)}: {proc.stderr.strip()}")

    zsh_files = [
        REPO_ROOT / "completions/zsh/_agy",
        REPO_ROOT / "oh-my-zsh/plugins/agy/agy.plugin.zsh",
        REPO_ROOT / "scripts/sync-copies.sh",
        REPO_ROOT / "scripts/stage-upstream.sh",
    ]
    for zf in zsh_files:
        proc = subprocess.run(["zsh", "-n", str(zf)], capture_output=True, text=True)
        if proc.returncode != 0:
            errors.append(f"zsh -n failed on {zf.relative_to(REPO_ROOT)}: {proc.stderr.strip()}")

    bash_file = REPO_ROOT / "completions/bash/agy"
    proc = subprocess.run(["bash", "-n", str(bash_file)], capture_output=True, text=True)
    if proc.returncode != 0:
        errors.append(f"bash -n failed on {bash_file.relative_to(REPO_ROOT)}: {proc.stderr.strip()}")

    lint_fish_syntax(REPO_ROOT / "completions/fish/agy.fish", errors)


def check_spec_parity(spec: dict, errors: list[str]) -> None:
    zsh_text = (REPO_ROOT / "completions/zsh/_agy").read_text(encoding="utf-8")
    bash_text = (REPO_ROOT / "completions/bash/agy").read_text(encoding="utf-8")
    fish_text = (REPO_ROOT / "completions/fish/agy.fish").read_text(encoding="utf-8")

    # 1. Top-level long flags
    for flag in spec["top_level_long_flags"]:
        bare = flag.lstrip("-")
        if flag not in zsh_text:
            errors.append(f"Zsh completion missing top-level flag {flag}")
        if flag not in bash_text:
            errors.append(f"Bash completion missing top-level flag {flag}")
        if f"-l {bare}" not in fish_text:
            errors.append(f"Fish completion missing top-level flag -l {bare}")

    # 2. Top-level short flags
    for sflag in spec["top_level_short_flags"]:
        bare = sflag.lstrip("-")
        if sflag not in zsh_text:
            errors.append(f"Zsh completion missing short flag {sflag}")
        if sflag not in bash_text:
            errors.append(f"Bash completion missing short flag {sflag}")
        if f"-s {bare}" not in fish_text:
            errors.append(f"Fish completion missing short flag -s {bare}")

    # 3. Enum values
    for flag, values in spec["enums"].items():
        for val in values:
            for name, content in [("Zsh", zsh_text), ("Bash", bash_text), ("Fish", fish_text)]:
                if val not in content:
                    errors.append(f"{name} completion missing enum value {val!r} for {flag}")

    # 4. Subcommands & nested subcommands
    for sub, sub_cfg in spec["subcommands"].items():
        for name, content in [("Zsh", zsh_text), ("Bash", bash_text), ("Fish", fish_text)]:
            if sub not in content:
                errors.append(f"{name} completion missing subcommand {sub!r}")
        for flag in sub_cfg.get("flags", []):
            bare = flag.lstrip("-")
            if flag not in zsh_text:
                errors.append(f"Zsh completion missing {sub} flag {flag}")
            if flag not in bash_text:
                errors.append(f"Bash completion missing {sub} flag {flag}")
            if f"-l {bare}" not in fish_text:
                errors.append(f"Fish completion missing {sub} flag -l {bare}")
        for nested, nested_cfg in sub_cfg.get("subcommands", {}).items():
            for name, content in [("Zsh", zsh_text), ("Bash", bash_text), ("Fish", fish_text)]:
                if nested not in content:
                    errors.append(f"{name} completion missing nested subcommand '{sub} {nested}'")
            for nflag in nested_cfg.get("flags", []):
                nbare = nflag.lstrip("-")
                if nflag not in zsh_text:
                    errors.append(f"Zsh completion missing '{sub} {nested}' flag {nflag}")
                if nflag not in bash_text:
                    errors.append(f"Bash completion missing '{sub} {nested}' flag {nflag}")
                if f"-l {nbare}" not in fish_text:
                    errors.append(f"Fish completion missing '{sub} {nested}' flag -l {nbare}")


def check_live_agy(spec: dict, errors: list[str]) -> None:
    agy_bin = shutil.which("agy")
    if not agy_bin:
        errors.append("--live requested, but 'agy' was not found on PATH")
        return

    proc = subprocess.run([agy_bin, "--help"], capture_output=True, text=True)
    help_text = proc.stdout + proc.stderr
    if "Usage of " not in help_text:
        errors.append(f"Unexpected `agy --help` output: {help_text[:200]}")
        return

    live_flags: set[str] = set()
    live_subs: set[str] = set()
    in_subs = False
    for line in help_text.splitlines():
        if line.startswith("Available subcommands:"):
            in_subs = True
            continue
        if not in_subs:
            m = re.match(r"^\s+(--[A-Za-z0-9_-]+)\s+", line)
            if m:
                live_flags.add(m.group(1))
        else:
            m = re.match(r"^\s+([A-Za-z0-9_-]+)\s+", line)
            if m:
                live_subs.add(m.group(1))

    spec_flags = set(spec["top_level_long_flags"])
    missing_in_spec = sorted(live_flags - spec_flags)
    if missing_in_spec:
        errors.append(f"Live `agy --help` has flags not yet in cli-spec.json: {missing_in_spec}")

    spec_subs = set(spec["subcommands"].keys())
    missing_subs = sorted(live_subs - spec_subs)
    if missing_subs:
        errors.append(f"Live `agy --help` has subcommands not yet in cli-spec.json: {missing_subs}")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--live", action="store_true", help="Also verify cli-spec.json against installed `agy` binary")
    args = parser.parse_args()

    spec = json.loads((REPO_ROOT / "tests/fixtures/cli-spec.json").read_text(encoding="utf-8"))
    errors: list[str] = []

    check_file_sync(errors)
    check_shell_syntax(errors)
    check_spec_parity(spec, errors)
    if args.live:
        check_live_agy(spec, errors)

    if errors:
        print("CLI sync / lint check FAILED:", file=sys.stderr)
        for err in errors:
            print(f"  - {err}", file=sys.stderr)
        return 1

    mode_note = " + live `agy` binary verification" if args.live else ""
    print(f"[PASS] Zsh, Bash, Fish syntax, embedded copies, and CLI spec parity verified{mode_note}.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
