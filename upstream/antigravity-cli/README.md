# Native `antigravity completion` Go Subcommand (`cmd/cli`)

Drop-in, zero-dependency Go reference implementation for adding native shell completion generation (`agy completion <zsh|bash|fish>`) directly to the Google Antigravity CLI (`third_party/jetski/cmd/cli`).

## Why Zero External Dependencies?

`antigravity` parses CLI flags with Go's standard `flag` package and a lightweight `registerSubcommand` table rather than Cobra or `urfave/cli`. This package uses only Go standard library packages (`embed`, `errors`, `flag`, `fmt`, `io`, `strings`) and is licensed under the **MIT License** for friction-free upstream adoption.

## Wiring into `cmd/cli`

1. Copy `completion.go`, `completion_test.go`, and `embeds/` into `cmd/cli/completion/` (or inline `handleCompletionCommand` into `cmd/cli`).
2. Register the subcommand alongside `install`, `mcp`, `plugin`, and `models`:

```go
registerSubcommand("completion", "Generate shell autocompletion script (zsh, bash, fish)", handleCompletionCommand)
```

```go
func handleCompletionCommand(args []string) int {
	if err := completion.Run(args, os.Stdout, os.Stderr); err != nil {
		fmt.Fprintf(os.Stderr, "Error: %v\n", err)
		return 1
	}
	return 0
}
```

3. Also add `"completion"` to `agy`'s own completion subcommand tables in `embeds/_agy`, `embeds/agy.bash`, and `embeds/agy.fish`.

## Homebrew Cask Integration (`Casks/a/antigravity-cli.rb`)

Once `cli_mac_arm64.tar.gz` / `cli_mac_x64.tar.gz` bundles the three completion files (or generates them at build time into `completions/`), `Homebrew/homebrew-cask`'s `Casks/a/antigravity-cli.rb` installs all three shells automatically with three lines:

```ruby
zsh_completion  "completions/_agy"
bash_completion "completions/agy.bash", target: "agy"
fish_completion "completions/agy.fish"
```

## Running Tests

```sh
go test -v ./...
```
