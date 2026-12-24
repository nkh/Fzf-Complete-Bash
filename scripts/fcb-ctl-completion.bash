# fcb-ctl-completion.bash — Bash completion for fcb-ctl and fcb.
# Sourced by fcb-complete.bash, or load with: source <(fcb-ctl completion bash)

_fcb_ctl_config_file() {
    local conf='' i word
    for (( i = 1; i < COMP_CWORD; i++ )); do
        word=${COMP_WORDS[i]}
        case $word in
            -f|--config-file)
                [[ -n $conf ]] || conf=${COMP_WORDS[i + 1]-}
                (( i++ )) || true
                ;;
            --config-file=*)
                [[ -n $conf ]] || conf=${word#--config-file=} ;;
        esac
    done
    [[ -n $conf ]] || conf=${FCB_CONFIG:-${XDG_CONFIG_HOME:-$HOME/.config}/fzf-complete/config}
    printf '%s' "$conf"
}

_fcb_presets_shipped_dir() {
    local script_dir=${BASH_SOURCE[0]%/*} d
    [[ $script_dir == "${BASH_SOURCE[0]}" ]] && script_dir=''
    for d in "$FCB_BIN/../presets" "${FCB_BIN:+${FCB_BIN%/scripts}/presets}" \
        "$script_dir/../presets" \
        /usr/local/share/fzf-complete/presets \
        "$HOME/.local/share/fzf-complete/presets"; do
        [[ -n $d && -d $d ]] || continue
        printf '%s' "$d"
        return 0
    done
}

_fcb_preset_names_for_conf() {
    local conf=$1 dir f name shipped
    local -a dirs=()
    dir=$(dirname -- "$conf")
    [[ -d $dir ]] && dirs+=("$dir")
    shipped=$(_fcb_presets_shipped_dir)
    [[ -n $shipped && $shipped != "$dir" ]] && dirs+=("$shipped")
    for dir in "${dirs[@]}"; do
        for f in "$dir"/*; do
            [[ -f $f ]] || continue
            name=${f##*/}
            case $name in
                config|.*) continue ;;
            esac
            printf '%s\n' "$name"
        done
    done | sort -u
}

_fcb_ctl_preset_names() {
    _fcb_preset_names_for_conf "$(_fcb_ctl_config_file)"
}

_fcb_ctl_plugins_dir() {
    local script_dir=${BASH_SOURCE[0]%/*} d
    [[ $script_dir == "${BASH_SOURCE[0]}" ]] && script_dir=''
    for d in "$FCB_BIN/../plugins" "${FCB_BIN:+${FCB_BIN%/scripts}/plugins}" \
        "$script_dir/../plugins" \
        /usr/local/share/fzf-complete/plugins \
        "$HOME/.local/share/fzf-complete/plugins"; do
        [[ -n $d && -f $d/fs/fcb-fs.conf ]] || continue
        printf '%s' "$d"
        return 0
    done
}

_fcb_ctl_plugin_names() {
    local root d name
    root=$(_fcb_ctl_plugins_dir)
    [[ -n $root ]] || return 0
    for d in "$root"/*/; do
        [[ -d $d ]] || continue
        name=${d%/}
        name=${name##*/}
        local -a candidates=("$d"fcb-*.conf)
        if [[ -f $d/fcb-$name.conf ]] ||
            (( ${#candidates[@]} == 1 && ${#candidates[0]} > 0 )) &&
            [[ -f ${candidates[0]} ]]; then
            printf '%s\n' "$name"
        fi
    done
}

_fcb_ctl_bookmark_file() {
    local conf line file=''
    if [[ -n ${FCB_BOOKMARKS-} ]]; then
        printf '%s' "$FCB_BOOKMARKS"
        return
    fi
    conf=$(_fcb_ctl_config_file)
    if [[ -r $conf ]]; then
        while IFS= read -r line || [[ -n $line ]]; do
            if [[ $line =~ ^[[:space:]]*FCB_BOOKMARKS=[\"\']?([^\"\'[:space:]#]+) ]]; then
                file=${BASH_REMATCH[1]}
            fi
        done < "$conf"
    fi
    [[ -n $file ]] || file=${XDG_DATA_HOME:-$HOME/.local/share}/fzf-complete/bookmarks
    printf '%s' "$file"
}

_fcb_ctl_bookmark_dirs() {
    local file line name dir
    file=$(_fcb_ctl_bookmark_file)
    [[ -r $file ]] || return 0
    while IFS= read -r line || [[ -n $line ]]; do
        line=${line%$'\r'}
        line=${line#"${line%%[![:space:]]*}"}
        line=${line%"${line##*[![:space:]]}"}
        [[ -n $line ]] || continue
        if [[ $line == /* ]]; then
            dir=$line
        elif [[ $line == *:* ]]; then
            name=${line%%:*}
            dir=${line#*:}
            dir=${dir#"${dir%%[![:space:]]*}"}
            dir=${dir%"${dir##*[![:space:]]}"}
            [[ -n $dir ]] || continue
        else
            continue
        fi
        printf '%s\n' "$dir"
    done < "$file"
}

_fcb_ctl_bookmark_names() {
    local file line name dir
    file=$(_fcb_ctl_bookmark_file)
    [[ -r $file ]] || return 0
    while IFS= read -r line || [[ -n $line ]]; do
        line=${line%$'\r'}
        line=${line#"${line%%[![:space:]]*}"}
        line=${line%"${line##*[![:space:]]}"}
        [[ -n $line ]] || continue
        [[ $line == /* ]] && continue
        [[ $line == *:* ]] || continue
        name=${line%%:*}
        dir=${line#*:}
        name=${name%"${name##*[![:space:]]}"}
        name=${name#"${name%%[![:space:]]*}"}
        dir=${dir#"${dir%%[![:space:]]*}"}
        dir=${dir%"${dir##*[![:space:]]}"}
        [[ -n $name && -n $dir ]] || continue
        printf '%s:\n' "$name"
    done < "$file"
}

_fcb_ctl_fcb_vars() {
    local name
    while IFS= read -r name; do
        case $name in
            FCB_CONFIG|FCB_BIN|FCB_SESSION_DIR|FCB_MODE|FCB_LINE|FCB_POINT|FCB_WORD|FCB_CWD) continue ;;
            *) printf '%s\n' "$name" ;;
        esac
    done < <(compgen -v FCB_)
}

_fcb_ctl_completions() {
    local cur prev i word path prefix cmd arg_count
    local -a args=()

    cur=${COMP_WORDS[COMP_CWORD]}
    prev=''
    (( COMP_CWORD > 0 )) && prev=${COMP_WORDS[COMP_CWORD - 1]}

    case $prev in
        -f|--config-file)
            COMPREPLY=($(compgen -f -- "$cur"))
            return
            ;;
        -v|--var)
            COMPREPLY=($(compgen -W "$(_fcb_ctl_fcb_vars)" -- "$cur"))
            return
            ;;
    esac

    if [[ $cur == --var=* ]]; then
        prefix='--var='
        path=${cur#--var=}
        if [[ $path != *=* ]]; then
            COMPREPLY=($(compgen -W "$(_fcb_ctl_fcb_vars)" -- "$path"))
            for i in "${!COMPREPLY[@]}"; do
                COMPREPLY[i]="$prefix${COMPREPLY[i]}="
            done
        fi
        return
    fi

    if [[ $cur == --config-file=* ]]; then
        prefix='--config-file='
        path=${cur#--config-file=}
        COMPREPLY=($(compgen -f -- "$path"))
        for i in "${!COMPREPLY[@]}"; do
            COMPREPLY[i]="$prefix${COMPREPLY[i]}"
        done
        return
    fi

    i=1
    while (( i < COMP_CWORD )); do
        word=${COMP_WORDS[i]}
        case $word in
            -f|--config-file|-v|--var) (( i += 2 )) || true ;;
            --config-file=*|--var=*) (( i++ )) || true ;;
            -*) (( i++ )) || true ;;
            *) args+=("$word"); (( i++ )) || true ;;
        esac
    done

    if (( ${#args[@]} == 0 )); then
        if [[ $cur == -* ]]; then
            COMPREPLY=($(compgen -W "-f --config-file -v --var -h --help" -- "$cur"))
        else
            COMPREPLY=($(compgen -W "help config get set bindings check-config plugin bookmarks preset presets completion mdbook install version" -- "$cur"))
        fi
        return
    fi

    cmd=${args[0]}
    arg_count=$(( ${#args[@]} - 1 ))

    case $cmd in
        get)
            if (( arg_count == 0 )); then
                COMPREPLY=($(compgen -W "$(_fcb_ctl_fcb_vars)" -- "$cur"))
            fi
            ;;
        set)
            if (( arg_count == 0 )); then
                COMPREPLY=($(compgen -W "$(_fcb_ctl_fcb_vars)" -- "$cur"))
            elif (( arg_count == 1 )); then
                case ${args[1]-} in
                    FCB_PLUGIN)
                        COMPREPLY=($(compgen -W "$(_fcb_ctl_plugin_names)" -- "$cur"))
                        ;;
                    FCB_PRESET_FILE)
                        COMPREPLY=($(compgen -W "$(_fcb_ctl_preset_names)" -- "$cur"))
                        ;;
                esac
            fi
            ;;
        plugin)
            COMPREPLY=($(compgen -W "$(_fcb_ctl_plugin_names)" -- "$cur"))
            ;;
        bookmarks)
            if (( arg_count == 0 )); then
                COMPREPLY=($(compgen -W "list path edit add remove" -- "$cur"))
            elif (( arg_count == 1 )) && [[ ${args[1]-} == remove ]]; then
                COMPREPLY=($(compgen -W "$(_fcb_ctl_bookmark_dirs) $(_fcb_ctl_bookmark_names | sed 's/:$//')" -- "$cur"))
            elif (( arg_count == 1 )) && [[ ${args[1]-} == add ]]; then
                COMPREPLY=($(compgen -d -- "$cur"))
            elif (( arg_count == 2 )) && [[ ${args[1]-} == add ]]; then
                COMPREPLY=($(compgen -W ":" -- "$cur"))
            elif (( arg_count == 3 )) && [[ ${args[1]-} == add && ${args[3]-} == : ]]; then
                COMPREPLY=($(compgen -d -- "$cur"))
            fi
            ;;
        preset)
            if (( arg_count == 0 )); then
                COMPREPLY=($(compgen -W "$(_fcb_ctl_preset_names)" -- "$cur"))
            fi
            ;;
        check-config)
            COMPREPLY=($(compgen -f -- "$cur"))
            ;;
        completion)
            if (( arg_count == 0 )); then
                COMPREPLY=($(compgen -W "bash" -- "$cur"))
            fi
            ;;
        install)
            if (( arg_count == 0 )); then
                COMPREPLY=($(compgen -W "--print" -- "$cur"))
            fi
            ;;
    esac
}

_fcb_fcb_config_file() {
    local conf='' i word
    for (( i = 1; i < COMP_CWORD; i++ )); do
        word=${COMP_WORDS[i]}
        case $word in
            -c|--config)
                conf=${COMP_WORDS[i + 1]-}
                (( i++ )) || true
                ;;
            --config=*) conf=${word#--config=} ;;
        esac
    done
    [[ -n $conf ]] || conf=${FCB_CONFIG:-${XDG_CONFIG_HOME:-$HOME/.config}/fzf-complete/config}
    printf '%s' "$conf"
}

_fcb_completions() {
    local cur prev i word path prefix
    local -a args=()

    cur=${COMP_WORDS[COMP_CWORD]}
    prev=''
    (( COMP_CWORD > 0 )) && prev=${COMP_WORDS[COMP_CWORD - 1]}

    case $prev in
        -p|--plugin)
            COMPREPLY=($(compgen -W "$(_fcb_ctl_plugin_names)" -- "$cur"))
            return
            ;;
        --preset)
            COMPREPLY=($(compgen -W "$(_fcb_preset_names_for_conf "$(_fcb_fcb_config_file)")" -- "$cur"))
            return
            ;;
        -c|--config)
            COMPREPLY=($(compgen -f -- "$cur"))
            return
            ;;
        -q|--query)
            return
            ;;
        -k|--kind)
            COMPREPLY=($(compgen -W "all dirs files" -- "$cur"))
            return
            ;;
    esac

    case $cur in
        --query=*)
            return
            ;;
        --kind=*)
            prefix='--kind='
            path=${cur#--kind=}
            COMPREPLY=($(compgen -W "all dirs files" -- "$path"))
            for i in "${!COMPREPLY[@]}"; do
                COMPREPLY[i]="$prefix${COMPREPLY[i]}"
            done
            return
            ;;
        --plugin=*)
            prefix='--plugin='
            path=${cur#--plugin=}
            COMPREPLY=($(compgen -W "$(_fcb_ctl_plugin_names)" -- "$path"))
            for i in "${!COMPREPLY[@]}"; do
                COMPREPLY[i]="$prefix${COMPREPLY[i]}"
            done
            return
            ;;
        --preset=*)
            prefix='--preset='
            path=${cur#--preset=}
            COMPREPLY=($(compgen -W "$(_fcb_preset_names_for_conf "$(_fcb_fcb_config_file)")" -- "$path"))
            for i in "${!COMPREPLY[@]}"; do
                COMPREPLY[i]="$prefix${COMPREPLY[i]}"
            done
            return
            ;;
        --config=*)
            prefix='--config='
            path=${cur#--config=}
            COMPREPLY=($(compgen -f -- "$path"))
            for i in "${!COMPREPLY[@]}"; do
                COMPREPLY[i]="$prefix${COMPREPLY[i]}"
            done
            return
            ;;
    esac

    i=1
    while (( i < COMP_CWORD )); do
        word=${COMP_WORDS[i]}
        case $word in
            -p|--plugin|--preset|-c|--config|-q|--query|-k|--kind) (( i += 2 )) || true ;;
            --plugin=*|--preset=*|--config=*|--query=*|--kind=*) (( i++ )) || true ;;
            -*) (( i++ )) || true ;;
            *) args+=("$word"); (( i++ )) || true ;;
        esac
    done

    if [[ $cur == -* ]]; then
        COMPREPLY=($(compgen -W "-p --plugin --preset -c --config -q --query -k --kind -h --help -V --version --" -- "$cur"))
    else
        COMPREPLY=($(compgen -d -- "$cur") $(compgen -W "$(_fcb_ctl_bookmark_names)" -- "$cur"))
    fi
}

complete -F _fcb_ctl_completions fcb-ctl
complete -F _fcb_completions fcb
