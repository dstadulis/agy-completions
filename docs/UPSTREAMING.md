# Upstreaming Playbook

This repository is structured and licensed under the **MIT License** so autocompletion for `agy` can be upstreamed across both the official Google Antigravity CLI distribution and standard open-source shell completion ecosystems.

---

## 1. Upstream into Google Antigravity CLI (`agy completion`) & Homebrew Cask

### A. Native `agy completion <zsh|bash|fish>` Subcommand
[`upstream/antigravity-cli/`](../upstream/antigravity-cli/) provides a self-contained, zero-dependency Go standard library implementation matching `agy`'s `flag.NewFlagSet` CLI architecture:

- `completion.go` — embeds `_agy`, `agy.bash`, and `agy.fish` via `//go:embed` and implements `agy completion <zsh|bash|fish> [-h|--help]`.
- `completion_test.go` — unit tests covering `zsh`, `bash`, `fish`, help flags, and error cases.

Wiring into `third_party/jetski/cmd/cli`:

```go
registerSubcommand("completion", "Generate shell autocompletion script (zsh, bash, fish)", handleCompletionCommand)
```

### B. `Homebrew/homebrew-cask` (`Casks/a/antigravity-cli.rb`)
Currently `Casks/a/antigravity-cli.rb` only declares a `binary` wrapper for `agy`. Once the `antigravity-cli` archive includes `completions/{_agy,agy.bash,agy.fish}` (or generates them during release packaging), `Casks/a/antigravity-cli.rb` can install completions automatically for all Homebrew users on `brew install --cask antigravity-cli`:

```ruby
zsh_completion  "completions/_agy"
bash_completion "completions/agy.bash", target: "agy"
fish_completion "completions/agy.fish"
```

---

## 2. Upstream PR to `zsh-users/zsh-completions`

[`zsh-users/zsh-completions`](https://github.com/zsh-users/zsh-completions) distributes Zsh completions across Homebrew (`brew install zsh-completions`), Debian/Ubuntu, Arch Linux, Fedora, and Nixpkgs.

1. Fork and clone `zsh-users/zsh-completions` to a clean directory:
   ```sh
   git clone git@github.com:<your-username>/zsh-completions.git ~/src/zsh-completions-fork
   cd ~/src/zsh-completions-fork
   git remote add upstream https://github.com/zsh-users/zsh-completions.git
   git fetch upstream master
   git checkout master && git merge --ff-only upstream/master
   ```
2. Stage the `feat/agy-completion` branch locally (writes `src/_agy` without pushing):
   ```sh
   ./scripts/stage-upstream.sh zsh-completions ~/src/zsh-completions-fork
   ```
3. Inspect and push when ready to open a PR against `zsh-users/zsh-completions:master`:
   ```sh
   cd ~/src/zsh-completions-fork
   git checkout feat/agy-completion
   git show --stat
   git push -u origin feat/agy-completion
   ```

---

## 3. Upstream PR to `ohmyzsh/ohmyzsh`

[`oh-my-zsh/plugins/agy/`](../oh-my-zsh/plugins/agy/) follows Oh My Zsh's `CONTRIBUTING.md` guidelines, including early binary-presence checks, non-shadowing `$fpath` fallback registration, and `zstyle ':omz:plugins:agy' aliases no` compatibility.

1. Fork and clone `ohmyzsh/ohmyzsh` to a separate directory (**never** use `~/.oh-my-zsh`):
   ```sh
   git clone git@github.com:<your-username>/ohmyzsh.git ~/src/ohmyzsh-fork
   cd ~/src/ohmyzsh-fork
   git remote add upstream https://github.com/ohmyzsh/ohmyzsh.git
   git fetch upstream master
   git checkout master && git merge --ff-only upstream/master
   ```
2. Stage the `feat/agy-plugin` branch locally (`plugins/agy/*`):
   ```sh
   ./scripts/stage-upstream.sh ohmyzsh ~/src/ohmyzsh-fork
   ```
3. Inspect and push when ready to open a PR against `ohmyzsh/ohmyzsh:master`:
   ```sh
   cd ~/src/ohmyzsh-fork
   git checkout feat/agy-plugin
   git show --stat
   git push -u origin feat/agy-plugin
   ```

---

## 4. Upstream PR to `scop/bash-completion`

1. Fork and clone `scop/bash-completion`:
   ```sh
   git clone git@github.com:<your-username>/bash-completion.git ~/src/bash-completion-fork
   cd ~/src/bash-completion-fork
   git remote add upstream https://github.com/scop/bash-completion.git
   git fetch upstream main
   git checkout main && git merge --ff-only upstream/main
   ```
2. Stage the `feat/agy-completion` branch locally (`completions/agy` + `completions/antigravity` symlink):
   ```sh
   ./scripts/stage-upstream.sh bash-completion ~/src/bash-completion-fork
   ```
3. Inspect and push when ready to open a PR against `scop/bash-completion:main`:
   ```sh
   cd ~/src/bash-completion-fork
   git checkout feat/agy-completion
   git show --stat
   git push -u origin feat/agy-completion
   ```
