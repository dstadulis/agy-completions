#!/usr/bin/env zsh
# Sync canonical completion scripts into standalone upstream bundle directories.
# SPDX-License-Identifier: MIT

emulate -L zsh
set -euo pipefail

REPO_DIR="${0:A:h:h}"

/bin/mkdir -p "$REPO_DIR/oh-my-zsh/plugins/agy/completions"
/bin/mkdir -p "$REPO_DIR/upstream/antigravity-cli/embeds"

cp "$REPO_DIR/completions/zsh/_agy" "$REPO_DIR/oh-my-zsh/plugins/agy/completions/_agy"
cp "$REPO_DIR/completions/zsh/_agy" "$REPO_DIR/upstream/antigravity-cli/embeds/_agy"
cp "$REPO_DIR/completions/bash/agy" "$REPO_DIR/upstream/antigravity-cli/embeds/agy.bash"
cp "$REPO_DIR/completions/fish/agy.fish" "$REPO_DIR/upstream/antigravity-cli/embeds/agy.fish"

print -r -- "==> Synced completions into oh-my-zsh/plugins/agy/completions/ and upstream/antigravity-cli/embeds/"
