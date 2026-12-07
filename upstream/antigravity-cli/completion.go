// SPDX-License-Identifier: MIT

// Package completion implements the `antigravity completion <zsh|bash|fish>`
// CLI subcommand using only the Go standard library so it can be dropped
// directly into `cmd/cli` alongside `handleInstallCommand` and `handleMCPCommand`.
package completion

import (
	_ "embed"
	"errors"
	"flag"
	"fmt"
	"io"
	"strings"
)

var (
	//go:embed embeds/_agy
	zshScript string

	//go:embed embeds/agy.bash
	bashScript string

	//go:embed embeds/agy.fish
	fishScript string
)

// SupportedShells returns the ordered list of shells supported by `completion`.
func SupportedShells() []string {
	return []string{"zsh", "bash", "fish"}
}

// Script returns the completion script for the requested shell ("zsh", "bash", or "fish").
func Script(shell string) (string, error) {
	switch strings.ToLower(strings.TrimSpace(shell)) {
	case "zsh":
		return zshScript, nil
	case "bash":
		return bashScript, nil
	case "fish":
		return fishScript, nil
	default:
		return "", fmt.Errorf("unsupported shell %q (want zsh, bash, or fish)", shell)
	}
}

// PrintUsage writes subcommand help in the exact format used by other `antigravity` subcommands.
func PrintUsage(w io.Writer) {
	fmt.Fprint(w, `Usage: antigravity completion <zsh|bash|fish> [flags]

Generate shell autocompletion script for Zsh, Bash, or Fish

Flags:
  -h      Show help
  --help  Show help

Examples:
  # Zsh (Oh My Zsh)
  mkdir -p "${ZSH_CUSTOM:-$HOME/.oh-my-zsh/custom}/completions"
  agy completion zsh > "${ZSH_CUSTOM:-$HOME/.oh-my-zsh/custom}/completions/_agy"

  # Zsh (standard fpath)
  agy completion zsh > "${fpath[1]}/_agy"

  # Bash (user-local bash-completion v2)
  mkdir -p "${XDG_DATA_HOME:-$HOME/.local/share}/bash-completion/completions"
  agy completion bash > "${XDG_DATA_HOME:-$HOME/.local/share}/bash-completion/completions/agy"

  # Fish
  mkdir -p "${XDG_CONFIG_HOME:-$HOME/.config}/fish/completions"
  agy completion fish > "${XDG_CONFIG_HOME:-$HOME/.config}/fish/completions/agy.fish"
`)
}

// Run executes `antigravity completion` with args after the "completion" token.
// Output is written to stdout; usage and diagnostics are written to stderr.
func Run(args []string, stdout, stderr io.Writer) error {
	fs := flag.NewFlagSet("completion", flag.ContinueOnError)
	fs.SetOutput(io.Discard)

	var showHelp bool
	fs.BoolVar(&showHelp, "h", false, "Show help")
	fs.BoolVar(&showHelp, "help", false, "Show help")

	// Allow `-h` / `--help` either before or after `<shell>`.
	for _, a := range args {
		if a == "-h" || a == "--help" {
			PrintUsage(stderr)
			return nil
		}
	}

	if err := fs.Parse(args); err != nil {
		PrintUsage(stderr)
		return err
	}

	if showHelp {
		PrintUsage(stderr)
		return nil
	}

	rest := fs.Args()
	if len(rest) == 0 {
		PrintUsage(stderr)
		return errors.New("missing shell argument (want zsh, bash, or fish)")
	}
	if len(rest) > 1 {
		PrintUsage(stderr)
		return fmt.Errorf("unexpected argument %q", rest[1])
	}

	script, err := Script(rest[0])
	if err != nil {
		PrintUsage(stderr)
		return err
	}

	_, err = io.WriteString(stdout, script)
	return err
}
