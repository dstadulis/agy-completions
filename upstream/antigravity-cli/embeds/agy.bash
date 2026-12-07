# bash completion for Google Antigravity CLI (agy / antigravity) -*- shell-script -*-
# SPDX-License-Identifier: MIT
# Compatible with Bash 3.2+ (macOS default) and bash-completion v2.

_agy_resolve_bin() {
    local cmd="${COMP_WORDS[0]:-agy}"
    if [[ "$cmd" == */* && -x "$cmd" ]]; then
        printf '%s\n' "$cmd"
    elif command -v "$cmd" >/dev/null 2>&1; then
        command -v "$cmd"
    elif command -v agy >/dev/null 2>&1; then
        command -v agy
    elif command -v antigravity >/dev/null 2>&1; then
        command -v antigravity
    else
        printf '%s\n' "agy"
    fi
}

_agy_complete_dirs() {
    local cur="$1"
    local IFS=$'\n'
    COMPREPLY=($(compgen -d -- "$cur"))
}

_agy_complete_files() {
    local cur="$1"
    local IFS=$'\n'
    COMPREPLY=($(compgen -f -- "$cur"))
}

_agy_match_lines() {
    local cur="$1" list="$2" item
    COMPREPLY=()
    while IFS= read -r item; do
        [[ -n "$item" ]] || continue
        [[ "$item" =~ ^[A-Za-z0-9._:@/-]+$ ]] || continue
        if [[ "$item" == "$cur"* ]]; then
            COMPREPLY[${#COMPREPLY[@]}]="$item"
        fi
    done <<EOF
$list
EOF
}

_agy_list_agents() {
    shopt -u failglob 2>/dev/null || true
    shopt -s nullglob 2>/dev/null || true

    printf '%s\n' "self" "research" "image-generator"
    local dir="$PWD" f name

    while [[ -n "$dir" ]]; do
        for f in \
            "$dir"/.agents/agents/*.md \
            "$dir"/.agent/agents/*.md \
            "$dir"/_agents/agents/*.md \
            "$dir"/_agent/agents/*.md \
            "$dir"/.claude/agents/*.md; do
            [[ -f "$f" && ! -L "$f" ]] || continue
            name="${f##*/}"
            name="${name%.md}"
            [[ "$name" =~ ^[A-Za-z0-9._:@/-]+$ ]] || continue
            printf '%s\n' "$name"
        done
        [[ "$dir" == "/" ]] && break
        dir="${dir%/*}"
        [[ -z "$dir" ]] && dir="/"
    done

    local gemini_dir="${AGY_GEMINI_DIR:-$HOME/.gemini}"
    for f in \
        "$gemini_dir"/config/agents/*.md \
        "$gemini_dir"/config/plugins/*/agents/*.md \
        "$gemini_dir"/agents/*.md; do
        [[ -f "$f" && ! -L "$f" ]] || continue
        name="${f##*/}"
        name="${name%.md}"
        [[ "$name" =~ ^[A-Za-z0-9._:@/-]+$ ]] || continue
        printf '%s\n' "$name"
    done
}

_agy_list_conversations() {
    shopt -u failglob 2>/dev/null || true
    shopt -s nullglob 2>/dev/null || true

    local gemini_dir="${AGY_GEMINI_DIR:-$HOME/.gemini}"
    local brain_dir="${AGY_BRAIN_DIR:-$gemini_dir/antigravity-cli/brain}"
    [[ -d "$brain_dir" ]] || return 0
    local d base
    for d in "$brain_dir"/*; do
        [[ -d "$d" ]] || continue
        base="${d##*/}"
        [[ "$base" == .* ]] && continue
        [[ "$base" =~ ^[A-Za-z0-9._:@/-]+$ ]] || continue
        printf '%s\n' "$base"
    done
}

_agy_list_mcp_servers() {
    local want="${1:-all}"
    local bin
    bin="$(_agy_resolve_bin)"
    local out line name mtype mstatus rest
    out="$("$bin" mcp list 2>/dev/null)" || return 0
    local preferred="" fallback=""
    while IFS= read -r line; do
        line="${line%$'\r'}"
        [[ -z "$line" || "$line" == NAME* || "$line" == "No "* ]] && continue
        IFS=$' \t' read -r name mtype mstatus rest <<EOF_LINE
$line
EOF_LINE
        [[ -n "$name" && -n "$mstatus" ]] || continue
        [[ "$name" =~ ^[A-Za-z0-9._:@/-]+$ ]] || continue
        fallback="${fallback}${fallback:+$'\n'}${name}"
        if [[ "$want" == "all" || "$mstatus" == "$want" ]]; then
            preferred="${preferred}${preferred:+$'\n'}${name}"
        fi
    done <<EOF
$out
EOF
    if [[ -n "$preferred" ]]; then
        printf '%s\n' "$preferred"
    elif [[ -n "$fallback" ]]; then
        printf '%s\n' "$fallback"
    fi
}

_agy_list_plugins() {
    shopt -u failglob 2>/dev/null || true
    shopt -s nullglob 2>/dev/null || true

    local want="${1:-all}"
    local bin
    bin="$(_agy_resolve_bin)"
    local out line rest name pstatus
    out="$("$bin" plugin list 2>/dev/null)"
    local preferred="" fallback=""
    while IFS= read -r line; do
        line="${line%$'\r'}"
        case "$line" in
            -\ *\ \(*\)*)
                rest="${line#- }"
                name="${rest%% *}"
                pstatus="${rest#*\(}"
                pstatus="${pstatus%%\)*}"
                [[ "$name" =~ ^[A-Za-z0-9._:@/-]+$ ]] || continue
                fallback="${fallback}${fallback:+$'\n'}${name}"
                if [[ "$want" == "all" || "$pstatus" == "$want" ]]; then
                    preferred="${preferred}${preferred:+$'\n'}${name}"
                fi
                ;;
        esac
    done <<EOF
$out
EOF
    local gemini_dir="${AGY_GEMINI_DIR:-$HOME/.gemini}"
    if [[ -z "$fallback" && -d "$gemini_dir/config/plugins" ]]; then
        local d
        for d in "$gemini_dir/config/plugins"/*; do
            [[ -d "$d" ]] || continue
            name="${d##*/}"
            [[ "$name" =~ ^[A-Za-z0-9._:@/-]+$ ]] || continue
            preferred="${preferred}${preferred:+$'\n'}${name}"
        done
    fi
    if [[ -n "$preferred" ]]; then
        printf '%s\n' "$preferred"
    elif [[ -n "$fallback" ]]; then
        printf '%s\n' "$fallback"
    fi
}

_agy_extra_help_items() {
    local mode="$1"
    local bin
    bin="$(_agy_resolve_bin)"
    [[ -x "$bin" ]] || return 0

    local cache_dir="${XDG_CACHE_HOME:-$HOME/.cache}/agy"
    /bin/mkdir -p -m 700 "$cache_dir" 2>/dev/null || true
    local cache_file="$cache_dir/agy-bash-help.cache"
    [[ ! -L "$cache_file" ]] || return 0

    local stamp
    stamp="$(command ls -ldL "$bin" 2>/dev/null | command awk '{print $5 ":" $6 ":" $7 ":" $8}')"
    stamp="# stamp: ${bin}:${stamp}"

    if [[ ! -f "$cache_file" || ! -r "$cache_file" ]] || [[ "$(command head -n 1 "$cache_file" 2>/dev/null)" != "$stamp" ]]; then
        if [[ ! -e "$cache_file" || -f "$cache_file" ]]; then
            local help_out
            help_out="$("$bin" --help 2>&1)" || return 0
            case "$help_out" in
                *"Usage of "*)
                    local tmp_file=""
                    tmp_file="$(umask 077 && command mktemp "${cache_file}.tmp.XXXXXX" 2>/dev/null)" || tmp_file=""
                    if [[ -n "$tmp_file" && -f "$tmp_file" && ! -L "$tmp_file" ]]; then
                        if {
                            printf '%s\n' "$stamp"
                            printf '%s\n' "$help_out" | command awk '
                                /^Available subcommands:/ { sec="sub"; next }
                                sec != "sub" && /^[[:space:]]+--[A-Za-z0-9_-]+[[:space:]]/ { print "FLAG " $1 }
                                sec == "sub" && /^[[:space:]]+[A-Za-z0-9_-]+[[:space:]]/ { print "SUB " $1 }
                            '
                        } > "$tmp_file" 2>/dev/null; then
                            /bin/mv -f "$tmp_file" "$cache_file" 2>/dev/null || /bin/rm -f "$tmp_file" 2>/dev/null
                        else
                            /bin/rm -f "$tmp_file" 2>/dev/null
                        fi
                    fi
                    ;;
            esac
        fi
    fi

    [[ -f "$cache_file" && ! -L "$cache_file" && -r "$cache_file" ]] || return 0
    command awk -v k="$mode" '$1 == k && ((k == "FLAG" && $2 ~ /^--[A-Za-z0-9_-]+$/) || (k == "SUB" && $2 ~ /^[A-Za-z0-9_-]+$/)) { print $2 }' "$cache_file" 2>/dev/null
}

_agy_trim_colon() {
    local cur="$1"
    if declare -F __ltrim_colon_completions >/dev/null 2>&1; then
        __ltrim_colon_completions "$cur"
    elif [[ "$COMP_WORDBREAKS" == *:* && "$cur" == *:* ]]; then
        local colon_prefix="${cur%"${cur##*:}"}"
        local i=0
        while [[ $i -lt ${#COMPREPLY[@]} ]]; do
            COMPREPLY[$i]="${COMPREPLY[$i]#"$colon_prefix"}"
            i=$((i + 1))
        done
    fi
}

_agy() {
    COMPREPLY=()

    local cur="" prev=""
    local cword="$COMP_CWORD"
    local -a words=("${COMP_WORDS[@]}")

    if declare -F _init_completion >/dev/null 2>&1; then
        _init_completion -s -n : || return 0
    else
        cur="${words[cword]}"
        prev=""
        if [[ $cword -gt 0 ]]; then
            prev="${words[cword-1]}"
        fi
        # Normalize `--flag=val` and `--flag=` whether `=` is in COMP_WORDBREAKS or not.
        if [[ "$cur" == "=" && $cword -ge 1 ]]; then
            prev="${words[cword-1]}"
            cur=""
        elif [[ "$prev" == "=" && $cword -ge 2 ]]; then
            prev="${words[cword-2]}"
        elif [[ "$cur" == -*=* ]]; then
            prev="${cur%%=*}"
            cur="${cur#*=}"
        fi
    fi

    local models="
        gemini-4-carbon-high
        gemini-4-carbon-medium
        gemini-4-carbon-low
        gemini-4-hydrogen-xhigh
        gemini-4-hydrogen-high
        gemini-4-hydrogen-medium
        gemini-4-hydrogen-low
        gemini-4-neon-xhigh
        gemini-4-neon-high
        gemini-4-neon-medium
        gemini-4-neon-low
        gemini-pro-orchestrator
        gemini-pro-orchestrator-argon
        gemini-pro-orchestrator-neon
        claude-opus-5-5-high
        claude-opus-5-5-medium
        claude-opus-5-5-low
        claude-sonnet-5-5-high
        claude-sonnet-5-5-medium
        claude-sonnet-5-5-low
    "

    local base_subcommands=$'acp\nagent\nagents\nchangelog\nhelp\ninstall\nmcp\nmic-serve\nmodels\nplugin\nplugins\nremote-control\nupdate'
    local extra_subs
    extra_subs="$(_agy_extra_help_items SUB)"
    local all_subcommands="${base_subcommands}${extra_subs:+$'\n'}${extra_subs}"

    local base_top_flags=$'--add-dir\n--agent\n-c\n--continue\n--conversation\n--dangerously-skip-permissions\n--disable-slash-commands\n--effort\n-h\n--help\n-i\n--input-format\n--json-schema\n--log-file\n--mode\n--model\n--new-project\n--output-format\n-p\n--print\n--print-timeout\n--project\n--prompt\n--prompt-interactive\n--remote-agent\n--remote-control\n--sandbox\n--settings\n--version'
    local extra_flags
    extra_flags="$(_agy_extra_help_items FLAG)"
    local top_flags="${base_top_flags}${extra_flags:+$'\n'}${extra_flags}"

    # Identify first subcommand on the command line (skipping values of top-level flags).
    local subcmd="" subcmd_idx=-1
    local i=1 skip_next=0 w
    while [[ $i -lt $cword ]]; do
        w="${words[$i]}"
        if [[ $skip_next -eq 1 ]]; then
            skip_next=0
            i=$((i + 1))
            continue
        fi
        if [[ "$w" == "=" ]]; then
            skip_next=1
            i=$((i + 1))
            continue
        fi
        case "$w" in
            --)
                break
                ;;
            --add-dir|--agent|--conversation|--effort|-i|--prompt-interactive|--input-format|--json-schema|--log-file|--mode|--model|--output-format|-p|--print|--prompt|--print-timeout|--project|--settings)
                if [[ "${words[$((i+1))]:-}" != "=" ]]; then
                    skip_next=1
                fi
                ;;
            -*)
                ;;
            acp|agent|agents|changelog|help|install|mcp|mic-serve|models|plugin|plugins|remote-control|update)
                subcmd="$w"
                subcmd_idx=$i
                break
                ;;
        esac
        i=$((i + 1))
    done

    # Top-level context (before any subcommand)
    if [[ -z "$subcmd" ]]; then
        case "$prev" in
            --add-dir)
                _agy_complete_dirs "$cur"
                return 0
                ;;
            --agent)
                _agy_match_lines "$cur" "$(_agy_list_agents)"
                return 0
                ;;
            --conversation)
                _agy_match_lines "$cur" "$(_agy_list_conversations)"
                return 0
                ;;
            --effort)
                COMPREPLY=($(compgen -W "low medium high xhigh max" -- "$cur"))
                return 0
                ;;
            --input-format)
                COMPREPLY=($(compgen -W "text stream-json" -- "$cur"))
                return 0
                ;;
            --output-format)
                COMPREPLY=($(compgen -W "text json stream-json" -- "$cur"))
                return 0
                ;;
            --mode)
                COMPREPLY=($(compgen -W "accept-edits auto plan" -- "$cur"))
                return 0
                ;;
            --model)
                COMPREPLY=($(compgen -W "$models" -- "$cur"))
                return 0
                ;;
            --print-timeout)
                COMPREPLY=($(compgen -W "0s 30s 1m 5m 10m 30m 1h" -- "$cur"))
                return 0
                ;;
            --json-schema|--log-file|--settings)
                _agy_complete_files "$cur"
                return 0
                ;;
            -p|--print|--prompt|-i|--prompt-interactive|--project)
                return 0
                ;;
        esac

        if [[ "$cur" == --* ]]; then
            local long_only="" tok
            while IFS= read -r tok; do
                [[ "$tok" == --* ]] && long_only="${long_only}${long_only:+$'\n'}${tok}"
            done <<EOF_FLAGS
$top_flags
EOF_FLAGS
            _agy_match_lines "$cur" "$long_only"
            return 0
        elif [[ "$cur" == -* ]]; then
            _agy_match_lines "$cur" "$top_flags"
            return 0
        fi

        _agy_match_lines "$cur" "$all_subcommands"
        return 0
    fi

    # Subcommand contexts
    case "$subcmd" in
        acp)
            case "$prev" in
                --add-dir|--app-data-dir|--app_data_dir|--gemini-dir|--gemini_dir)
                    _agy_complete_dirs "$cur"
                    return 0
                    ;;
                --agent)
                    _agy_match_lines "$cur" "$(_agy_list_agents)"
                    return 0
                    ;;
                --log-file|--cli_log_file)
                    _agy_complete_files "$cur"
                    return 0
                    ;;
                --ide-mcp-port|--ide_mcp_port|--cli_dir_name|--cloud_code_endpoint|--override_user_agent_name)
                    return 0
                    ;;
            esac
            local acp_flags="
                --add-dir --agent --app-data-dir --dangerously-skip-permissions
                --disable-telemetry --gemini-dir -h --help --ide-mcp-port
                --include-default-customizations --log-file --login
                --process-per-session --sandbox --stdio
            "
            if [[ "$cur" == --*_* || "$cur" == --worker* ]]; then
                acp_flags="$acp_flags --app_data_dir --cli_dir_name --cli_log_file --cloud_code_endpoint --disable_telemetry --gemini_dir --ide_mcp_port --is_google3_workspace --is_google_internal --override_user_agent_name --use_stubby_auth --worker"
            fi
            COMPREPLY=($(compgen -W "$acp_flags" -- "$cur"))
            return 0
            ;;
        agent|agents|changelog|models)
            COMPREPLY=($(compgen -W "-h --help" -- "$cur"))
            return 0
            ;;
        help)
            if [[ $((cword - subcmd_idx)) -eq 1 ]]; then
                COMPREPLY=($(compgen -W "acp agent agents changelog install mcp mic-serve models plugin plugins remote-control update" -- "$cur"))
            fi
            return 0
            ;;
        install)
            case "$prev" in
                --dir)
                    _agy_complete_dirs "$cur"
                    return 0
                    ;;
            esac
            COMPREPLY=($(compgen -W "--dir --skip-aliases --skip-path -h --help" -- "$cur"))
            return 0
            ;;
        mic-serve)
            case "$prev" in
                --addr)
                    COMPREPLY=($(compgen -W "127.0.0.1:4713" -- "$cur"))
                    _agy_trim_colon "$cur"
                    return 0
                    ;;
            esac
            COMPREPLY=($(compgen -W "--addr -h --help" -- "$cur"))
            return 0
            ;;
        mcp)
            local mcp_sub="" j=$((subcmd_idx + 1))
            while [[ $j -lt $cword ]]; do
                case "${words[$j]}" in
                    add|remove|list|enable|disable)
                        mcp_sub="${words[$j]}"
                        break
                        ;;
                esac
                j=$((j + 1))
            done
            if [[ -z "$mcp_sub" ]]; then
                if [[ "$cur" == -* ]]; then
                    COMPREPLY=($(compgen -W "-h --help" -- "$cur"))
                else
                    COMPREPLY=($(compgen -W "add remove list enable disable" -- "$cur"))
                fi
                return 0
            fi
            case "$mcp_sub" in
                add)
                    case "$prev" in
                        -t|--type)
                            COMPREPLY=($(compgen -W "stdio http" -- "$cur"))
                            return 0
                            ;;
                        -H|--header|-e|--env)
                            return 0
                            ;;
                    esac
                    if [[ "$cur" == -* ]]; then
                        COMPREPLY=($(compgen -W "-H --header -e --env -t --type -h --help" -- "$cur"))
                    else
                        COMPREPLY=($(compgen -c -- "$cur"))
                    fi
                    return 0
                    ;;
                remove)
                    if [[ "$cur" == -* ]]; then
                        COMPREPLY=($(compgen -W "-h --help" -- "$cur"))
                    else
                        _agy_match_lines "$cur" "$(_agy_list_mcp_servers all)"
                    fi
                    return 0
                    ;;
                enable)
                    if [[ "$cur" == -* ]]; then
                        COMPREPLY=($(compgen -W "-h --help" -- "$cur"))
                    else
                        _agy_match_lines "$cur" "$(_agy_list_mcp_servers disabled)"
                    fi
                    return 0
                    ;;
                disable)
                    if [[ "$cur" == -* ]]; then
                        COMPREPLY=($(compgen -W "-h --help" -- "$cur"))
                    else
                        _agy_match_lines "$cur" "$(_agy_list_mcp_servers enabled)"
                    fi
                    return 0
                    ;;
                list)
                    COMPREPLY=($(compgen -W "-h --help" -- "$cur"))
                    return 0
                    ;;
            esac
            ;;
        plugin|plugins)
            local plug_sub="" j=$((subcmd_idx + 1))
            while [[ $j -lt $cword ]]; do
                case "${words[$j]}" in
                    list|import|install|uninstall|enable|disable|validate|link|help)
                        plug_sub="${words[$j]}"
                        break
                        ;;
                esac
                j=$((j + 1))
            done
            if [[ -z "$plug_sub" ]]; then
                if [[ "$cur" == -* ]]; then
                    COMPREPLY=($(compgen -W "-h --help" -- "$cur"))
                else
                    COMPREPLY=($(compgen -W "list import install uninstall enable disable validate link help" -- "$cur"))
                fi
                return 0
            fi
            case "$plug_sub" in
                list)
                    COMPREPLY=($(compgen -W "--json" -- "$cur"))
                    return 0
                    ;;
                import)
                    _agy_complete_dirs "$cur"
                    local -a import_srcs
                    import_srcs=($(compgen -W "gemini claude" -- "$cur"))
                    COMPREPLY=(${COMPREPLY[@]+"${COMPREPLY[@]}"} ${import_srcs[@]+"${import_srcs[@]}"})
                    return 0
                    ;;
                install|link)
                    _agy_complete_dirs "$cur"
                    return 0
                    ;;
                uninstall)
                    _agy_match_lines "$cur" "$(_agy_list_plugins all)"
                    return 0
                    ;;
                enable)
                    _agy_match_lines "$cur" "$(_agy_list_plugins disabled)"
                    return 0
                    ;;
                disable)
                    _agy_match_lines "$cur" "$(_agy_list_plugins enabled)"
                    return 0
                    ;;
                validate)
                    if [[ "$cur" == -* ]]; then
                        COMPREPLY=($(compgen -W "--strict --json -h --help" -- "$cur"))
                    else
                        _agy_complete_files "$cur"
                    fi
                    return 0
                    ;;
            esac
            ;;
        remote-control)
            local rc_sub="" j=$((subcmd_idx + 1))
            while [[ $j -lt $cword ]]; do
                case "${words[$j]}" in
                    start|status|stop)
                        rc_sub="${words[$j]}"
                        break
                        ;;
                esac
                j=$((j + 1))
            done
            if [[ -z "$rc_sub" ]]; then
                if [[ "$cur" == -* ]]; then
                    COMPREPLY=($(compgen -W "-h --help" -- "$cur"))
                else
                    COMPREPLY=($(compgen -W "start status stop" -- "$cur"))
                fi
                return 0
            fi
            case "$rc_sub" in
                start)
                    [[ "$prev" == "--name" ]] && return 0
                    COMPREPLY=($(compgen -W "--name --session -h --help" -- "$cur"))
                    return 0
                    ;;
                status|stop)
                    COMPREPLY=($(compgen -W "-h --help" -- "$cur"))
                    return 0
                    ;;
            esac
            ;;
        update)
            COMPREPLY=($(compgen -W "--help" -- "$cur"))
            return 0
            ;;
    esac
}

complete -F _agy agy antigravity
