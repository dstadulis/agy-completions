# Contributing to `agy-completions`

Contributions keeping `agy-completions` aligned with new releases of the Google Antigravity CLI (`agy`) and shell completion best practices are welcome.

## Development Workflow

1. **Edit canonical completion files under `completions/`**:
   - Zsh: `completions/zsh/_agy`
   - Bash: `completions/bash/agy` (keep compatible with Bash 3.2+ for macOS default `/bin/bash`)
   - Fish: `completions/fish/agy.fish`
2. **Update `tests/fixtures/cli-spec.json`** whenever `agy` adds or changes flags, enums, or subcommands.
3. **Sync embedded copies**:
   ```sh
   make sync
   ```
   This copies the canonical scripts from `completions/` into `oh-my-zsh/plugins/agy/completions/` and `upstream/antigravity-cli/embeds/`.
4. **Run the full verification suite**:
   ```sh
   make test
   ```
   If `agy` is installed locally, also run:
   ```sh
   make verify-live
   ```

## Testing Standards

- Every new CLI flag, enum, or subcommand should be covered in `tests/fixtures/cli-spec.json` and exercised in `tests/zsh_completion_pty_test.py` and `tests/bash_completion.test.sh`.
- Keep tests hermetic: never depend on personal `~/.zshrc` configuration, live credentials, or network access.

## Licensing

Unless you explicitly state otherwise, any contribution intentionally submitted for inclusion in this repository shall be licensed under the **MIT License** ([`LICENSE`](LICENSE)), without any additional terms or conditions.
