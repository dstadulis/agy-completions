# agy-completions

Shell tab-completions (**Zsh**, **Bash**, and **Fish**), an [Oh My Zsh](https://github.com/ohmyzsh/ohmyzsh) plugin, a [Homebrew](https://brew.sh) formula, and a zero-dependency Go `completion` subcommand reference implementation for the [Google Antigravity CLI](https://antigravity.google/docs/cli/reference) (`agy` / `antigravity`).

Licensed under the **MIT License** so completions and the native Go subcommand can be upstreamed directly into `antigravity-cli`, [`zsh-users/zsh-completions`](https://github.com/zsh-users/zsh-completions), [`ohmyzsh/ohmyzsh`](https://github.com/ohmyzsh/ohmyzsh), [`scop/bash-completion`](https://github.com/scop/bash-completion), and [`Homebrew/homebrew-cask`](https://github.com/Homebrew/homebrew-cask).

## What It Completes

- **All top-level CLI flags & short aliases** (`agy --<TAB>`, `agy -<TAB>`, both `--flag value` and `--flag=value`):
  `--add-dir` (repeatable), `--agent`, `-c` / `--continue`, `--conversation`, `--dangerously-skip-permissions`, `--disable-slash-commands`, `--effort`, `-h` / `--help`, `-i` / `--prompt-interactive`, `--input-format`, `--json-schema`, `--log-file`, `--mode`, `--model`, `--new-project`, `--output-format`, `-p` / `--print` / `--prompt`, `--print-timeout`, `--project`, `--remote-agent`, `--remote-control`, `--sandbox`, `--settings`, and `--version`.
- **Typed & dynamic option values**:
  - `--effort`: `low`, `medium`, `high`, `xhigh`, `max`
  - `--mode`: `accept-edits`, `auto`, `plan`
  - `--input-format` / `--output-format`: `text`, `json`, `stream-json`
  - `--model`: Gemini (Carbon, Hydrogen, Neon), Claude (Opus, Sonnet), and Orchestrator model IDs with display names (plus non-blocking background cache refresh from `agy models` in Zsh)
  - `--agent`: Built-in agents (`self`, `research`, `image-generator`) plus workspace/global custom agents in `.agents/agents/*.md` and `~/.gemini/config/agents/*.md`
  - `--conversation`: Recent conversation UUIDs from the local `agy` session store (sorted newest-first with timestamps in Zsh)
- **All subcommands & nested subcommands**:
  - `acp` (all public flags, plus legacy underscore/internal flags on prefix match)
  - `agent` / `agents`, `changelog`, `help <subcommand>`, `install`, `mic-serve`, `models`, `update`
  - `mcp` (`add`, `remove`, `list`, `enable`, `disable` — dynamically queries `agy mcp list`, filters enabled/disabled servers, and delegates `mcp add <name> <cmd> [args...]` to the target command's own completer in Zsh)
  - `plugin` / `plugins` (`list`, `import`, `install`, `uninstall`, `enable`, `disable`, `validate`, `link`, `help` — dynamically queries `agy plugin list`)
  - `remote-control` (`start`, `status`, `stop`)
- **Self-updating future flag discovery**: Automatically caches and merges any newly added flags or subcommands from `agy --help` whenever the `agy` binary changes.

## Repository Layout

```text
agy-completions/
├── completions/
│   ├── bash/agy                        # Bash 3.2+ & bash-completion v2 script
│   ├── fish/agy.fish                   # Fish completion script
│   └── zsh/_agy                        # Canonical Zsh completion (#compdef agy antigravity)
├── oh-my-zsh/plugins/agy/              # Standalone Oh My Zsh plugin (`plugins/agy/`)
├── upstream/antigravity-cli/           # Drop-in Go stdlib `agy completion <zsh|bash|fish>` package
├── Formula/agy-completions.rb          # Homebrew tap formula
├── scripts/
│   ├── check-cli-sync.py               # Multi-shell CLI parity, copy-sync, and syntax checker
│   ├── stage-upstream.sh               # Stages clean PR branches into local upstream forks
│   └── sync-copies.sh                  # Syncs canonical scripts into OMZ and Go embed dirs
├── docs/UPSTREAMING.md                 # Playbook for upstreaming to all 4 targets
├── site/                               # Interactive 1bpp GitHub Pages Tab-completion demo
├── tests/                              # Hermetic Zsh PTY, Bash, POSIX /bin/sh, OMZ, and staging tests
├── install.sh                          # POSIX /bin/sh symlink installer ($SHELL auto-detection)
└── uninstall.sh                        # POSIX /bin/sh symlink uninstaller
```

## Quick Install

### Symlink Installer (Recommended for Local Checkouts)

`install.sh` and `uninstall.sh` are strict POSIX `/bin/sh` scripts (no `zsh` dependency required on Linux/WSL/container hosts) and auto-detect `$SHELL` when invoked without flags:

```sh
./install.sh            # Auto-detects $SHELL (zsh, bash, or fish) and installs matching completion
./install.sh --all      # Installs Zsh, Bash, and Fish completions
```

Reload your current shell (`source ~/.zshrc` or `exec zsh`), or open a new terminal tab.

### Manual Per-Shell Setup

- **Zsh (Oh My Zsh)**:
  ```zsh
  mkdir -p "${ZSH_CUSTOM:-$HOME/.oh-my-zsh/custom}/completions"
  ln -s "$PWD/completions/zsh/_agy" "${ZSH_CUSTOM:-$HOME/.oh-my-zsh/custom}/completions/_agy"
  rm -f ~/.zcompdump* && exec zsh
  ```
- **Zsh (Standard `fpath`)**:
  ```zsh
  mkdir -p ~/.local/share/zsh/site-functions
  ln -s "$PWD/completions/zsh/_agy" ~/.local/share/zsh/site-functions/_agy
  # Ensure `fpath=(~/.local/share/zsh/site-functions $fpath)` appears before `compinit` in ~/.zshrc
  ```
- **Bash**:
  ```bash
  mkdir -p "${XDG_DATA_HOME:-$HOME/.local/share}/bash-completion/completions"
  ln -s "$PWD/completions/bash/agy" "${XDG_DATA_HOME:-$HOME/.local/share}/bash-completion/completions/agy"
  ```
- **Fish**:
  ```fish
  mkdir -p ~/.config/fish/completions
  ln -s "$PWD/completions/fish/agy.fish" ~/.config/fish/completions/agy.fish
  ```
- **Homebrew (Local Formula)**:
  ```sh
  brew install --HEAD ./Formula/agy-completions.rb
  ```

## Verification & Testing

All tests are hermetic and run without network access or modifying your shell profile:

```sh
make test          # Runs syntax checks, CLI parity check, Bash tests, OMZ tests, staging tests, Zsh PTY E2E suite, and Go tests
make verify-live   # Also verifies zero flag/subcommand drift against an installed `agy` binary
```

## Upstreaming

See [`docs/UPSTREAMING.md`](docs/UPSTREAMING.md) for step-by-step instructions to upstream this work into:
1. **Google Antigravity CLI** (`agy completion <zsh|bash|fish>` via [`upstream/antigravity-cli/`](upstream/antigravity-cli/))
2. **[`zsh-users/zsh-completions`](https://github.com/zsh-users/zsh-completions)** (`./scripts/stage-upstream.sh zsh-completions /path/to/fork`)
3. **[`ohmyzsh/ohmyzsh`](https://github.com/ohmyzsh/ohmyzsh)** (`./scripts/stage-upstream.sh ohmyzsh /path/to/fork`)
4. **[`scop/bash-completion`](https://github.com/scop/bash-completion)** & **[`Homebrew/homebrew-cask`](https://github.com/Homebrew/homebrew-cask)**

## License

Licensed under the [MIT License](LICENSE).
