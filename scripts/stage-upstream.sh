#!/usr/bin/env zsh
# Stage clean, single-commit upstream PR branches into local fork checkouts
# without pushing to any remote.
# SPDX-License-Identifier: MIT

emulate -L zsh
set -euo pipefail

REPO_DIR="${0:A:h:h}"

usage() {
  cat <<'EOF'
Usage: scripts/stage-upstream.sh <target> <path-to-fork-clone> [base-ref]

Stages a clean upstream Pull Request branch in a local fork checkout without
pushing to any remote.

Targets:
  zsh-completions   Stages `src/_agy` on branch `feat/agy-completion`
                    for https://github.com/zsh-users/zsh-completions
  ohmyzsh           Stages `plugins/agy/` on branch `feat/agy-plugin`
                    for https://github.com/ohmyzsh/ohmyzsh
  bash-completion   Stages `completions/agy` + `completions/antigravity`
                    on branch `feat/agy-completion`
                    for https://github.com/scop/bash-completion

Arguments:
  <target>                One of: zsh-completions, ohmyzsh, bash-completion
  <path-to-fork-clone>    Path to a clean local clone of the target fork
  [base-ref]              Optional base branch/ref (default: upstream/master,
                          upstream/main, master, main, or HEAD)
EOF
}

if [[ "${1:-}" == "-h" || "${1:-}" == "--help" ]]; then
  usage
  exit 0
fi

if (( $# < 2 || $# > 3 )); then
  usage >&2
  exit 1
fi

target_kind="$1"
target_input="$2"
explicit_base="${3:-}"

case "$target_kind" in
  zsh-completions|ohmyzsh|bash-completion) ;;
  *)
    print -u2 -r -- "Error: unknown upstream target '$target_kind' (want zsh-completions, ohmyzsh, or bash-completion)"
    exit 1
    ;;
esac

if [[ ! -d "$target_input" ]]; then
  print -u2 -r -- "Error: target directory does not exist: $target_input"
  exit 1
fi

target_repo="${target_input:A}"
live_omz="${${ZSH:-$HOME/.oh-my-zsh}:A}"

if [[ "$target_repo" == "$REPO_DIR" ]]; then
  print -u2 -r -- "Error: target path cannot be the agy-completions repository itself ($REPO_DIR)."
  exit 1
fi

if [[ -e "$live_omz" && "$target_repo" == "$live_omz" ]]; then
  print -u2 -r -- "Error: refusing to modify live Oh My Zsh installation at $live_omz."
  print -u2 -r -- "Clone your fork to a separate working directory and pass that path instead."
  exit 1
fi

if ! toplevel="$(git -C "$target_repo" rev-parse --show-toplevel 2>/dev/null)" || [[ "${toplevel:A}" != "$target_repo" ]]; then
  print -u2 -r -- "Error: $target_repo is not the root of a git working tree."
  exit 1
fi

if [[ -n "$(git -C "$target_repo" status --porcelain)" ]]; then
  print -u2 -r -- "Error: target git working tree has uncommitted or untracked changes: $target_repo"
  exit 1
fi

orig_branch="$(git -C "$target_repo" symbolic-ref --quiet --short HEAD || true)"
has_commits=0
if git -C "$target_repo" rev-parse --verify -q HEAD >/dev/null 2>&1; then
  has_commits=1
fi

base_ref=""
if [[ -n "$explicit_base" ]]; then
  if ! git -C "$target_repo" rev-parse --verify -q "${explicit_base}^{commit}" >/dev/null 2>&1; then
    print -u2 -r -- "Error: base ref '$explicit_base' does not resolve to a commit in $target_repo."
    exit 1
  fi
  base_ref="$explicit_base"
elif (( has_commits )); then
  for candidate in \
    "refs/remotes/upstream/master:upstream/master" \
    "refs/remotes/upstream/main:upstream/main" \
    "refs/heads/master:master" \
    "refs/heads/main:main" \
    "refs/remotes/origin/master:origin/master" \
    "refs/remotes/origin/main:origin/main"
  do
    ref_path="${candidate%%:*}"
    ref_name="${candidate#*:}"
    if git -C "$target_repo" show-ref --verify --quiet "$ref_path"; then
      base_ref="$ref_name"
      break
    fi
  done
  if [[ -z "$base_ref" ]]; then
    base_ref="$(git -C "$target_repo" rev-parse HEAD)"
  fi
fi

checkout_clean_branch() {
  local branch="$1"
  if (( has_commits )); then
    git -C "$target_repo" checkout -q -B "$branch" "$base_ref"
  else
    git -C "$target_repo" checkout -q --orphan "$branch"
    git -C "$target_repo" rm -rf -q --ignore-unmatch .
  fi
}

commit_staged() {
  local msg="$1"
  if git -C "$target_repo" var GIT_AUTHOR_IDENT >/dev/null 2>&1; then
    git -C "$target_repo" commit -q -m "$msg"
  else
    git -C "$target_repo" \
      -c user.name="agy-completions" \
      -c user.email="noreply@localhost" \
      commit -q -m "$msg"
  fi
}

case "$target_kind" in
  zsh-completions)
    branch="feat/agy-completion"
    commit_msg="feat(agy): add completion for Google Antigravity CLI (agy)"
    checkout_clean_branch "$branch"
    /bin/mkdir -p "$target_repo/src"
    command cp "$REPO_DIR/completions/zsh/_agy" "$target_repo/src/_agy"
    git -C "$target_repo" add -- "src/_agy"
    commit_staged "$commit_msg"
    ;;
  ohmyzsh)
    branch="feat/agy-plugin"
    commit_msg="feat(agy): add Google Antigravity CLI (agy) plugin"
    checkout_clean_branch "$branch"
    if [[ ! -f "$REPO_DIR/oh-my-zsh/plugins/agy/completions/_agy" ]] || ! cmp -s "$REPO_DIR/completions/zsh/_agy" "$REPO_DIR/oh-my-zsh/plugins/agy/completions/_agy"; then
      "$REPO_DIR/scripts/sync-copies.sh" >/dev/null
    fi
    /bin/rm -rf -- "$target_repo/plugins/agy"
    /bin/mkdir -p -- "$target_repo/plugins/agy"
    command cp -R "$REPO_DIR/oh-my-zsh/plugins/agy/." "$target_repo/plugins/agy/"
    command find "$target_repo/plugins/agy" -name '.DS_Store' -delete
    git -C "$target_repo" add -- "plugins/agy"
    commit_staged "$commit_msg"
    ;;
  bash-completion)
    branch="feat/agy-completion"
    commit_msg="feat(agy): add completion for Google Antigravity CLI"
    checkout_clean_branch "$branch"
    /bin/mkdir -p "$target_repo/completions"
    command cp "$REPO_DIR/completions/bash/agy" "$target_repo/completions/agy"
    command ln -sfn "agy" "$target_repo/completions/antigravity"
    git -C "$target_repo" add -- "completions/agy" "completions/antigravity"
    commit_staged "$commit_msg"
    ;;
esac

sha="$(git -C "$target_repo" rev-parse --short HEAD)"
print -r -- "==> Staged $branch ($sha) in $target_repo: $commit_msg"

if [[ -n "$orig_branch" ]] && git -C "$target_repo" show-ref --verify --quiet "refs/heads/$orig_branch"; then
  git -C "$target_repo" checkout -q "$orig_branch"
fi

cat <<EOF

==> Upstream branch ready locally in: $target_repo
    (Nothing was pushed to any remote.)

Inspect and push when ready:
  cd "$target_repo"
  git checkout $branch
  git show --stat
  git push -u origin $branch
EOF
