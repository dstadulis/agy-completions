# Fish completion for Google Antigravity CLI (agy / antigravity)
# SPDX-License-Identifier: MIT

function __agy_subcommands
    printf '%s\n' acp agent agents changelog help install mcp mic-serve models plugin plugins remote-control update
end

function __agy_using_no_subcommand
    set -l tokens (commandline -opc)
    set -e tokens[1]
    set -l skip_next 0
    for tok in $tokens
        if test $skip_next -eq 1
            set skip_next 0
            continue
        end
        switch $tok
            case --
                return 1
            case --add-dir --agent --conversation --effort -i --prompt-interactive --input-format --json-schema --log-file --mode --model --output-format -p --print --prompt --print-timeout --project --settings
                set skip_next 1
            case '-*'
                continue
            case acp agent agents changelog help install mcp mic-serve models plugin plugins remote-control update
                return 1
        end
    end
    return 0
end

function __agy_seen_subcommand_path
    set -l expected $argv
    set -l tokens (commandline -opc)
    set -e tokens[1]
    set -l matched 0
    set -l target_idx 1
    set -l total (count $expected)
    set -l skip_next 0
    for tok in $tokens
        if test $skip_next -eq 1
            set skip_next 0
            continue
        end
        if test $matched -eq 0
            switch $tok
                case --add-dir --agent --conversation --effort -i --prompt-interactive --input-format --json-schema --log-file --mode --model --output-format -p --print --prompt --print-timeout --project --settings
                    set skip_next 1
                    continue
            end
        end
        switch $tok
            case '-*'
                continue
        end
        if test $target_idx -le $total
            if test "$tok" = "$expected[$target_idx]"
                set target_idx (math $target_idx + 1)
                set matched (math $matched + 1)
            else
                return 1
            end
        end
    end
    test $matched -eq $total
end

function __agy_needs_nested_subcommand
    set -l parent $argv[1]
    set -l children $argv[2..-1]
    __agy_seen_subcommand_path $parent; or return 1
    for child in $children
        if __agy_seen_subcommand_path $parent $child
            return 1
        end
    end
    return 0
end

function __agy_models
    printf '%s\t%s\n' \
        gemini-4-carbon-high 'Gemini 4 Carbon (High)' \
        gemini-4-carbon-medium 'Gemini 4 Carbon (Medium)' \
        gemini-4-carbon-low 'Gemini 4 Carbon (Low)' \
        gemini-4-hydrogen-xhigh 'Gemini 4 Hydrogen (XHigh)' \
        gemini-4-hydrogen-high 'Gemini 4 Hydrogen (High)' \
        gemini-4-hydrogen-medium 'Gemini 4 Hydrogen (Medium)' \
        gemini-4-hydrogen-low 'Gemini 4 Hydrogen (Low)' \
        gemini-4-neon-xhigh 'Gemini 4 Neon (XHigh)' \
        gemini-4-neon-high 'Gemini 4 Neon (High)' \
        gemini-4-neon-medium 'Gemini 4 Neon (Medium)' \
        gemini-4-neon-low 'Gemini 4 Neon (Low)' \
        gemini-pro-orchestrator 'Orchestrator (Carbon)' \
        gemini-pro-orchestrator-argon 'Orchestrator (Argon)' \
        gemini-pro-orchestrator-neon 'Orchestrator (Neon)' \
        claude-opus-5-5-high 'Claude Opus 5.5 (High)' \
        claude-opus-5-5-medium 'Claude Opus 5.5 (Medium)' \
        claude-opus-5-5-low 'Claude Opus 5.5 (Low)' \
        claude-sonnet-5-5-high 'Claude Sonnet 5.5 (High)' \
        claude-sonnet-5-5-medium 'Claude Sonnet 5.5 (Medium)' \
        claude-sonnet-5-5-low 'Claude Sonnet 5.5 (Low)'
end

function __agy_agents
    printf '%s\t%s\n' \
        self 'Default agent inheriting full session configuration' \
        research 'Read-only codebase exploration and research agent' \
        image-generator 'Image generation and editing agent'
    set -l gemini_dir "$HOME/.gemini"
    if set -q AGY_GEMINI_DIR; and test -n "$AGY_GEMINI_DIR"
        set gemini_dir "$AGY_GEMINI_DIR"
    end
    for f in .agents/agents/*.md .claude/agents/*.md "$gemini_dir"/config/agents/*.md
        if test -f "$f" -a ! -L "$f"
            set -l name (basename "$f" .md)
            if string match -qr '^[A-Za-z0-9._@-]+$' -- "$name"
                printf '%s\t%s\n' "$name" 'Custom agent'
            end
        end
    end
end

function __agy_conversations
    set -l gemini_dir "$HOME/.gemini"
    if set -q AGY_GEMINI_DIR; and test -n "$AGY_GEMINI_DIR"
        set gemini_dir "$AGY_GEMINI_DIR"
    end
    set -l brain_dir "$gemini_dir/antigravity-cli/brain"
    if set -q AGY_BRAIN_DIR; and test -n "$AGY_BRAIN_DIR"
        set brain_dir "$AGY_BRAIN_DIR"
    end
    test -d "$brain_dir"; or return
    for d in $brain_dir/*
        if test -d "$d"
            set -l name (basename "$d")
            string match -q '.*' -- "$name"; and continue
            printf '%s\n' "$name"
        end
    end
end

function __agy_mcp_servers
    command agy mcp list 2>/dev/null | string match -rv '^(NAME|No |$)' | string replace -r '^([^ ]+)\s+([^ ]+)\s+([^ ]+)\s+(.*)$' '$1\t$2 ($3) — $4'
end

function __agy_plugins
    command agy plugin list 2>/dev/null | string match -r '^- [^\s]+ \([^)]+\)' | string replace -r '^- ([^\s]+) \(([^)]+)\)' '$1\t$2 plugin'
end

for cmd in agy antigravity
    complete -c $cmd -f

    # Top-level flags
    complete -c $cmd -n __agy_using_no_subcommand -l add-dir -r -a '(__fish_complete_directories)' -d 'Add a directory to the workspace (repeatable)'
    complete -c $cmd -n __agy_using_no_subcommand -l agent -x -a '(__agy_agents)' -d 'Agent for the current CLI session'
    complete -c $cmd -n __agy_using_no_subcommand -s c -l continue -d 'Continue the most recent conversation'
    complete -c $cmd -n __agy_using_no_subcommand -l conversation -x -a '(__agy_conversations)' -d 'Resume a previous conversation by ID'
    complete -c $cmd -n __agy_using_no_subcommand -l dangerously-skip-permissions -d 'Auto-approve all tool permission requests without prompting'
    complete -c $cmd -n __agy_using_no_subcommand -l disable-slash-commands -d 'Disable slash command and skill expansion in print mode'
    complete -c $cmd -n __agy_using_no_subcommand -l effort -x -a 'low medium high xhigh max' -d 'Reasoning effort for the current CLI session'
    complete -c $cmd -n __agy_using_no_subcommand -s h -l help -d 'Show help'
    complete -c $cmd -n __agy_using_no_subcommand -s i -l prompt-interactive -x -d 'Run an initial prompt interactively and continue the session'
    complete -c $cmd -n __agy_using_no_subcommand -l input-format -x -a 'text stream-json' -d 'Input format for print mode'
    complete -c $cmd -n __agy_using_no_subcommand -l json-schema -r -F -d 'JSON schema string or path to schema file'
    complete -c $cmd -n __agy_using_no_subcommand -l log-file -r -F -d 'Override CLI log file path'
    complete -c $cmd -n __agy_using_no_subcommand -l mode -x -a 'accept-edits auto plan' -d 'Set the agent execution mode for this session'
    complete -c $cmd -n __agy_using_no_subcommand -l model -x -a '(__agy_models)' -d 'Model for the current CLI session'
    complete -c $cmd -n __agy_using_no_subcommand -l new-project -d 'Create a new project for this session'
    complete -c $cmd -n __agy_using_no_subcommand -l output-format -x -a 'text json stream-json' -d 'Output format for print mode'
    complete -c $cmd -n __agy_using_no_subcommand -s p -l print -x -d 'Run a single prompt non-interactively and print the response'
    complete -c $cmd -n __agy_using_no_subcommand -l prompt -x -d 'Alias for --print'
    complete -c $cmd -n __agy_using_no_subcommand -l print-timeout -x -a '0s 30s 1m 5m 10m 30m 1h' -d 'Time limit for print mode'
    complete -c $cmd -n __agy_using_no_subcommand -l project -x -d 'Project ID or project name for the current CLI session'
    complete -c $cmd -n __agy_using_no_subcommand -l remote-agent -d 'Run conversations using remote agents'
    complete -c $cmd -n __agy_using_no_subcommand -l remote-control -d 'Create a remote connection for the CLI session on start up'
    complete -c $cmd -n __agy_using_no_subcommand -l sandbox -d 'Run in a sandbox with terminal restrictions enabled'
    complete -c $cmd -n __agy_using_no_subcommand -l settings -r -F -d 'Session-only settings JSON object or path to settings file'
    complete -c $cmd -n __agy_using_no_subcommand -l version -d 'Show CLI version'

    # Top-level subcommands
    complete -c $cmd -n __agy_using_no_subcommand -a acp -d 'Start the Agent Client Protocol (ACP) stdio server'
    complete -c $cmd -n __agy_using_no_subcommand -a agent -d 'List available agents'
    complete -c $cmd -n __agy_using_no_subcommand -a agents -d 'List available agents'
    complete -c $cmd -n __agy_using_no_subcommand -a changelog -d 'Show changelog and release notes'
    complete -c $cmd -n __agy_using_no_subcommand -a help -d 'Show help for subcommands'
    complete -c $cmd -n __agy_using_no_subcommand -a install -d 'Configure environment paths and shell settings'
    complete -c $cmd -n __agy_using_no_subcommand -a mcp -d 'Manage MCP servers (add, remove, list, enable, disable)'
    complete -c $cmd -n __agy_using_no_subcommand -a mic-serve -d 'Serve microphone to a CLI on another host'
    complete -c $cmd -n __agy_using_no_subcommand -a models -d 'List available models'
    complete -c $cmd -n __agy_using_no_subcommand -a plugin -d 'Manage plugins (install, uninstall, list, enable, disable)'
    complete -c $cmd -n __agy_using_no_subcommand -a plugins -d 'Alias for plugin'
    complete -c $cmd -n __agy_using_no_subcommand -a remote-control -d 'Manage the remote-control background daemon'
    complete -c $cmd -n __agy_using_no_subcommand -a update -d 'Update CLI'

    # acp
    complete -c $cmd -n '__agy_seen_subcommand_path acp' -l add-dir -r -a '(__fish_complete_directories)' -d 'Add a directory to the workspace (repeatable)'
    complete -c $cmd -n '__agy_seen_subcommand_path acp' -l agent -x -a '(__agy_agents)' -d 'Agent for the ACP session'
    complete -c $cmd -n '__agy_seen_subcommand_path acp' -l app-data-dir -r -a '(__fish_complete_directories)' -d 'Path where application data is stored'
    complete -c $cmd -n '__agy_seen_subcommand_path acp' -l dangerously-skip-permissions -d 'Auto-approve all tool permission requests'
    complete -c $cmd -n '__agy_seen_subcommand_path acp' -l disable-telemetry -d 'Disable telemetry'
    complete -c $cmd -n '__agy_seen_subcommand_path acp' -l gemini-dir -r -a '(__fish_complete_directories)' -d 'Path where Gemini files are stored'
    complete -c $cmd -n '__agy_seen_subcommand_path acp' -s h -l help -d 'Show help'
    complete -c $cmd -n '__agy_seen_subcommand_path acp' -l ide-mcp-port -x -d 'Port for host IDE tools MCP server'
    complete -c $cmd -n '__agy_seen_subcommand_path acp' -l include-default-customizations -d 'Include default customizations'
    complete -c $cmd -n '__agy_seen_subcommand_path acp' -l log-file -r -F -d 'Override ACP log file path'
    complete -c $cmd -n '__agy_seen_subcommand_path acp' -l login -d 'Log in with Google interactively, then exit'
    complete -c $cmd -n '__agy_seen_subcommand_path acp' -l process-per-session -d 'Serve each session from an isolated worker process'
    complete -c $cmd -n '__agy_seen_subcommand_path acp' -l sandbox -d 'Run in a sandbox with terminal restrictions enabled'
    complete -c $cmd -n '__agy_seen_subcommand_path acp' -l stdio -d 'Use stdio JSON-RPC transport'

    # simple subcommands
    for simple in agent agents changelog models
        complete -c $cmd -n "__agy_seen_subcommand_path $simple" -s h -l help -d 'Show help'
    end

    # help
    complete -c $cmd -n '__agy_seen_subcommand_path help' -a 'acp agent agents changelog install mcp mic-serve models plugin plugins remote-control update'

    # install
    complete -c $cmd -n '__agy_seen_subcommand_path install' -l dir -r -a '(__fish_complete_directories)' -d 'Custom directory target to configure PATH for'
    complete -c $cmd -n '__agy_seen_subcommand_path install' -l skip-aliases -d 'Bypass shell profile alias purging'
    complete -c $cmd -n '__agy_seen_subcommand_path install' -l skip-path -d 'Bypass shell profile PATH appending'
    complete -c $cmd -n '__agy_seen_subcommand_path install' -s h -l help -d 'Show help'

    # mic-serve
    complete -c $cmd -n '__agy_seen_subcommand_path mic-serve' -l addr -x -a '127.0.0.1:4713' -d 'Loopback address to listen on'
    complete -c $cmd -n '__agy_seen_subcommand_path mic-serve' -s h -l help -d 'Show help'

    # mcp
    complete -c $cmd -n '__agy_needs_nested_subcommand mcp add remove list enable disable' -a add -d 'Add or update an MCP server configuration'
    complete -c $cmd -n '__agy_needs_nested_subcommand mcp add remove list enable disable' -a remove -d 'Remove an MCP server configuration'
    complete -c $cmd -n '__agy_needs_nested_subcommand mcp add remove list enable disable' -a list -d 'List all configured MCP servers'
    complete -c $cmd -n '__agy_needs_nested_subcommand mcp add remove list enable disable' -a enable -d 'Enable an MCP server'
    complete -c $cmd -n '__agy_needs_nested_subcommand mcp add remove list enable disable' -a disable -d 'Disable an MCP server'
    complete -c $cmd -n '__agy_seen_subcommand_path mcp' -s h -l help -d 'Show help'
    complete -c $cmd -n '__agy_seen_subcommand_path mcp add' -s H -l header -x -d 'HTTP header Key: Value (repeatable)'
    complete -c $cmd -n '__agy_seen_subcommand_path mcp add' -s e -l env -x -d 'Environment variable KEY=value (repeatable)'
    complete -c $cmd -n '__agy_seen_subcommand_path mcp add' -s t -l type -x -a 'stdio http' -d 'MCP server transport type'
    for msub in remove enable disable
        complete -c $cmd -n "__agy_seen_subcommand_path mcp $msub" -a '(__agy_mcp_servers)'
    end

    # plugin / plugins
    for pcmd in plugin plugins
        complete -c $cmd -n "__agy_needs_nested_subcommand $pcmd list import install uninstall enable disable validate link help" -a list -d 'List installed plugins'
        complete -c $cmd -n "__agy_needs_nested_subcommand $pcmd list import install uninstall enable disable validate link help" -a import -d 'Import plugins from gemini, claude, or path'
        complete -c $cmd -n "__agy_needs_nested_subcommand $pcmd list import install uninstall enable disable validate link help" -a install -d 'Install a plugin'
        complete -c $cmd -n "__agy_needs_nested_subcommand $pcmd list import install uninstall enable disable validate link help" -a uninstall -d 'Uninstall a plugin'
        complete -c $cmd -n "__agy_needs_nested_subcommand $pcmd list import install uninstall enable disable validate link help" -a enable -d 'Enable a plugin'
        complete -c $cmd -n "__agy_needs_nested_subcommand $pcmd list import install uninstall enable disable validate link help" -a disable -d 'Disable a plugin'
        complete -c $cmd -n "__agy_needs_nested_subcommand $pcmd list import install uninstall enable disable validate link help" -a validate -d 'Validate a plugin manifest and files'
        complete -c $cmd -n "__agy_needs_nested_subcommand $pcmd list import install uninstall enable disable validate link help" -a link -d 'Generate link to a marketplace'
        complete -c $cmd -n "__agy_needs_nested_subcommand $pcmd list import install uninstall enable disable validate link help" -a help -d 'Show plugin help'
        complete -c $cmd -n "__agy_seen_subcommand_path $pcmd list" -l json -d 'Output installed plugins as JSON'
        complete -c $cmd -n "__agy_seen_subcommand_path $pcmd import" -a 'gemini claude (__fish_complete_directories)'
        complete -c $cmd -n "__agy_seen_subcommand_path $pcmd install" -a '(__fish_complete_directories)'
        for psub in uninstall enable disable
            complete -c $cmd -n "__agy_seen_subcommand_path $pcmd $psub" -a '(__agy_plugins)'
        end
        complete -c $cmd -n "__agy_seen_subcommand_path $pcmd validate" -l strict -d 'Also fail on warnings'
        complete -c $cmd -n "__agy_seen_subcommand_path $pcmd validate" -l json -d 'Print report as JSON'
        complete -c $cmd -n "__agy_seen_subcommand_path $pcmd validate" -s h -l help -d 'Show help'
        complete -c $cmd -n "__agy_seen_subcommand_path $pcmd validate" -F
    end

    # remote-control
    complete -c $cmd -n '__agy_needs_nested_subcommand remote-control start status stop' -a start -d 'Register and start the remote-control daemon'
    complete -c $cmd -n '__agy_needs_nested_subcommand remote-control start status stop' -a status -d 'Show the daemon status'
    complete -c $cmd -n '__agy_needs_nested_subcommand remote-control start status stop' -a stop -d 'Stop the daemon and unregister it'
    complete -c $cmd -n '__agy_seen_subcommand_path remote-control' -s h -l help -d 'Show help'
    complete -c $cmd -n '__agy_seen_subcommand_path remote-control start' -l name -x -d 'Set instance name shown in Remote Control'
    complete -c $cmd -n '__agy_seen_subcommand_path remote-control start' -l session -d 'Register daemon login-scoped'

    # update
    complete -c $cmd -n '__agy_seen_subcommand_path update' -l help -d 'Show help'
end
