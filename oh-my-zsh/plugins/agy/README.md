# Google Antigravity CLI (`agy`) plugin

This plugin adds tab completion and convenience aliases for the [Google Antigravity CLI](https://antigravity.google/docs/cli/reference) (`agy` / `antigravity`).

To use it, add `agy` to the `plugins` array in your `~/.zshrc` file:

```zsh
plugins=(... agy)
```

## Features

- **Full CLI flag & value completion**: Completes all top-level flags (`--model`, `--effort`, `--mode`, `--agent`, `--conversation`, `--add-dir`, `--input-format`, `--output-format`, `-p`/`--print`, `-i`/`--prompt-interactive`, `--sandbox`, etc.) in both `--flag value` and `--flag=value` forms.
- **Dynamic completions**:
  - Models (`--model`) with human-readable display names and non-blocking background cache refresh
  - Agents (`--agent`) from built-in, `.agents/agents/*.md`, and `~/.gemini/config/agents/*.md`
  - Recent conversation UUIDs (`--conversation`) sorted most-recently-active first
  - Configured MCP servers (`agy mcp remove|enable|disable`) and installed plugins (`agy plugin uninstall|enable|disable`)
- **Subcommands**: Completes `acp`, `agent`/`agents`, `changelog`, `help`, `install`, `mcp`, `mic-serve`, `models`, `plugin`/`plugins`, `remote-control`, and `update`.
- **Non-shadowing fallback**: Automatically yields if `agy` or Homebrew ships a newer `_agy` completion earlier on `$fpath`.

## Aliases

| Alias  | Command            | Description                                     |
| :----- | :----------------- | :---------------------------------------------- |
| `agyc` | `agy --continue`   | Continue the most recent conversation           |
| `agyp` | `agy --print`      | Run a single prompt non-interactively           |
| `agys` | `agy --sandbox`    | Launch `agy` with terminal sandbox restrictions |

To disable plugin aliases while keeping tab completion:

```zsh
zstyle ':omz:plugins:agy' aliases no
```
