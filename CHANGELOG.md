# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [0.1.0] - 2026-12-07

### Added

- Zsh, Bash (3.2+ and `bash-completion` v2), and Fish tab-completion scripts for `agy` / `antigravity` (`v1.5.15`).
- Standalone Oh My Zsh plugin (`oh-my-zsh/plugins/agy`), Homebrew tap formula (`Formula/agy-completions.rb`), and Go stdlib `agy completion <zsh|bash|fish>` package (`upstream/antigravity-cli/`).
- Full-viewport 1bpp interactive GitHub Pages demonstration (`site/`) with SHA-pinned Pages deployment workflow.
- Hermetic interactive Zsh PTY, Bash (including shell-expansion/glob/symlink security regressions), Oh My Zsh plugin, CLI parity, and upstream fork staging test suites.
- Supply-chain-hardened GitHub Actions CI matrix across `ubuntu-latest` and `macos-latest` with Dependabot automation.
