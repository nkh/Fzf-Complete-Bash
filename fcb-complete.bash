# fcb-complete.bash — fuzzy multi-select completion for Bash (Ctrl-F).
#
# Records are 3 tab-separated fields:
#   field 1: display text
#   field 2: return value (passed to the result hook)
#   field 3: user data (never read by core)
#
# The core owns the fzf window, the hooks, the context variables, the word
# span, and cleanup. Plugins provide the hooks and options.
# --- Paths and configuration ---
case ${BASH_SOURCE[0]} in
    */*) _fcb_core_dir=${BASH_SOURCE[0]%/*}/scripts ;;
    *) _fcb_core_dir=./scripts ;;
esac
[[ -d $_fcb_core_dir ]] && _fcb_core_dir=$(cd -- "$_fcb_core_dir" 2>/dev/null && pwd)
export FCB_BIN=$_fcb_core_dir
unset _fcb_core_dir

# Core context variables that are never treated as config overrides.
_FCB_CONTEXT_NAMES=' FCB_CONFIG FCB_BIN FCB_SESSION_DIR FCB_MODE FCB_LINE FCB_POINT FCB_WORD FCB_CWD FCB_INITIAL_QUERY '

# Save old override and loaded-value state, then capture shell and environment
# FCB_* overrides. Values loaded by an earlier core source do not count.
declare -gA _FCB_PREV_OVERRIDES=() _FCB_PREV_LOADED=()
declare -gA _FCB_ENV_OVERRIDES _FCB_LOADED_VALUES
declare -F _fcb_load_config >/dev/null 2>&1 && _fcb_re=1 || _fcb_re=0
for name in ${!_FCB_ENV_OVERRIDES[@]}; do _FCB_PREV_OVERRIDES[$name]=${_FCB_ENV_OVERRIDES[$name]}; done
for name in ${!_FCB_LOADED_VALUES[@]}; do _FCB_PREV_LOADED[$name]=${_FCB_LOADED_VALUES[$name]}; done
declare -gA _FCB_ENV_OVERRIDES=()
for name in ${!FCB_@}; do
    [[ $_FCB_CONTEXT_NAMES == *" $name "* ]] && continue
    [[ -n ${_FCB_PREV_LOADED[$name]+set} && ${!name} == "${_FCB_PREV_LOADED[$name]}" && -z ${_FCB_PREV_OVERRIDES[$name]+set} ]] && continue
    (( _fcb_re )) && [[ -z ${_FCB_PREV_LOADED[$name]+set} ]] && [[ ! $(declare -p "$name" 2>/dev/null) =~ ^declare\ -[a-zA-Z]*x ]] && continue
    _FCB_ENV_OVERRIDES[$name]=${!name}
done
unset name _FCB_PREV_OVERRIDES _FCB_PREV_LOADED _fcb_re

source "$FCB_BIN/lib/fcb-common.bash" || return 1
source "$FCB_BIN/lib/fcb-fzf-options.bash" || return 1

# Ignore a stale FCB_CONFIG that names the shipped clone template.
[[ ${FCB_CONFIG-} == *:* || ${FCB_CONFIG-} != fcb-complete.conf && ${FCB_CONFIG-} != */fcb-complete.conf ]] || FCB_CONFIG=''

fcb_resolve_config_path FCB_CONFIG
export FCB_CONFIG

# Load the config file on first source and on every widget or CLI run.
# FCB_* variables set in the environment win over the config on every load.
_fcb_load_config() {
    local name project_file old_plugin='' save_bin=$FCB_BIN save_cwd=${FCB_CWD-}
    local save_mode=${FCB_MODE-} save_line=${FCB_LINE-} save_point=${FCB_POINT-}
    local save_word=${FCB_WORD-} save_session=${FCB_SESSION_DIR-} save_initial=${FCB_INITIAL_QUERY-}
    local context_names=$_FCB_CONTEXT_NAMES

    # Drop values loaded by the previous config load.
    for name in ${!FCB_@}; do
        [[ $context_names == *" $name "* ]] && continue
        [[ -n ${_FCB_ENV_OVERRIDES[$name]+set} ]] || unset "$name"
    done
    unset _FCB_PREVIEW_AUTO _FCB_PLUGIN_PREVIEW_VAR
    source "$FCB_BIN/lib/fcb-preview-defaults.bash"
    # Source the config list. A project config overrides user settings.
    project_file=''
    if [[ ${FCB_PROJECT_CONFIG-1} == 1 ]]; then
        project_file=$(fcb_find_project_config "${FCB_CWD-$PWD}" \
            "${FCB_PROJECT_CONFIG_FILE-.fcb.conf}" \
            "${FCB_PROJECT_CONFIG_ROOT-0}")
    fi
    # Apply a plugin override first so the config template sources that
    # plugin entry. A setting from the old plugin must not stay behind.
    [[ -n ${_FCB_ENV_OVERRIDES[FCB_PLUGIN]+set} ]] && FCB_PLUGIN=${_FCB_ENV_OVERRIDES[FCB_PLUGIN]}
    unset _FCB_PLUGIN_LOADED
    fcb_source_config_files "$FCB_CONFIG"
    # Older config files have no plugin selection: load the shipped defaults.
    [[ -n ${_FCB_PLUGIN_LOADED-} ]] || source "$FCB_BIN/../fcb-complete.conf"
    fcb_finish_plugin_selection "$FCB_BIN"
    old_plugin=${FCB_PLUGIN-}
    [[ -n $project_file ]] && fcb_source_project_config "$project_file"
    if [[ -n $project_file && ${FCB_PLUGIN-} != "$old_plugin" ]]; then
        fcb_source_plugin_entry "$FCB_BIN" "${FCB_PLUGIN-}"
        fcb_source_project_config "$project_file"
    fi
    fcb_preview_apply_default

    # Project files cannot change core context variables.
    FCB_BIN=$save_bin FCB_CWD=$save_cwd FCB_MODE=$save_mode
    FCB_LINE=$save_line FCB_POINT=$save_point FCB_WORD=$save_word; FCB_INITIAL_QUERY=$save_initial
    if [[ -n $save_session ]]; then FCB_SESSION_DIR=$save_session; else unset FCB_SESSION_DIR; fi

    # Restore and export the environment overrides.
    for name in "${!_FCB_ENV_OVERRIDES[@]}"; do
        printf -v "$name" '%s' "${_FCB_ENV_OVERRIDES[$name]}"
        export "$name"
    done

    # Remember the resulting values so a later export in the shell can be
    # detected as a new override before the next picker open.
    declare -gA _FCB_LOADED_VALUES=()
    for name in ${!FCB_@}; do
        [[ $context_names == *" $name "* ]] && continue
        _FCB_LOADED_VALUES[$name]=${!name}
    done
}

# Pick up FCB_* variables that the user exported or changed after the first
# load. They behave like variables set before core was sourced.
_fcb_sync_env_overrides() {
    local name

    for name in "${!_FCB_ENV_OVERRIDES[@]}"; do
        [[ $_FCB_CONTEXT_NAMES == *" $name "* ]] && continue
        if [[ -z ${!name+x} ]]; then
            unset '_FCB_ENV_OVERRIDES[$name]'
        elif [[ ${!name} != "${_FCB_ENV_OVERRIDES[$name]}" ]]; then
            _FCB_ENV_OVERRIDES[$name]=${!name}
        fi
    done
    for name in ${!FCB_@}; do
        [[ $_FCB_CONTEXT_NAMES == *" $name "* ]] && continue
        [[ -n ${_FCB_ENV_OVERRIDES[$name]+set} ]] && continue
        if [[ -n ${_FCB_LOADED_VALUES[$name]+set} &&
              ${!name} == "${_FCB_LOADED_VALUES[$name]}" ]]; then
            continue
        fi
        _FCB_ENV_OVERRIDES[$name]=${!name}
    done
}

_fcb_load_config

# --- Session ---

# Run one fzf session and print the selected result on stdout.
# Callers decide how to use it: insert into the line or print it.
_fcb_run_session() {
    fcb_normalize_fzf_options

    local normal_height=$FCB_HEIGHT
    local use_full_height=0 query='' query_restart=0 fzf_status=0 result_status=0 session_dir
    local fzf_options='' selection query_file plugin_file plugin_name name
    local switching=0 old_override='' old_override_set=0

    if [[ -n ${_FCB_ENV_OVERRIDES[FCB_PLUGIN]+set} ]]; then
        old_override_set=1 old_override=${_FCB_ENV_OVERRIDES[FCB_PLUGIN]}
    fi

    printf -v session_dir '%s/fzf-complete.%s.%s' "${TMPDIR:-/tmp}" "$$" "$RANDOM$RANDOM"
    mkdir -m 700 -- "$session_dir" 2>/dev/null || {
        echo "fcb: cannot create temp directory" >&2
        return 1
    }
    export FCB_SESSION_DIR=$session_dir
    _FCB_SESSION_RESULT=''

    query_file="$FCB_SESSION_DIR/query"
    plugin_file="$FCB_SESSION_DIR/plugin"
    printf '%s\n' "$FCB_PLUGIN" > "$FCB_SESSION_DIR/plugin-current"

    # Run fzf. A query file from the height toggle restarts with saved state.
    while :; do
        local -a fzf_arguments

        # Export config and context so hooks, fzf, and helpers see them.
        for name in ${!FCB_@}; do export "$name"; done

        _fcb_build_fzf_options
        eval "fzf_arguments=($fzf_options)"

        if [[ -n $FCB_TMUX_OPTS && -n ${TMUX:-} ]]; then
            fzf_arguments+=("$FCB_TMUX_OPTS")
        elif (( use_full_height )); then
            fzf_arguments+=('--height=100%')
        elif [[ -n $normal_height ]]; then
            fzf_arguments+=("$normal_height")
        fi
        if [[ -n $query ]]; then fzf_arguments+=("--query=$query"); elif (( ! query_restart )) && [[ ${FCB_MODE-} == cli && -n ${FCB_INITIAL_QUERY-} ]]; then fzf_arguments+=("--query=${FCB_INITIAL_QUERY}"); fi

        # When colour is forced, unset NO_COLOR for fzf so its UI also uses
        # colour. Otherwise fzf inherits NO_COLOR and follows the same rule.
        local -a fzf_cmd=(fzf)
        if [[ ${FCB_FORCE_COLOR-} == 1 ]]; then
            fzf_cmd=(env -u NO_COLOR fzf)
        fi

        fzf_status=0
        if [[ -f $FCB_SESSION_DIR/list ]]; then
            # Restart after a height toggle: reuse the saved list.
            "${fzf_cmd[@]}" "${fzf_arguments[@]}" < "$FCB_SESSION_DIR/list" > "$FCB_SESSION_DIR/out" || fzf_status=$?
        elif [[ -n $FCB_SOURCE ]]; then
            # Normal run with a source hook, with or without a filter hook.
            # The tee keeps the list for a height-toggle restart without
            # delaying fzf: source and filter stream straight into it.
            if [[ -n $FCB_FILTER ]]; then
                $FCB_SOURCE | $FCB_FILTER | tee "$FCB_SESSION_DIR/list" |
                    "${fzf_cmd[@]}" "${fzf_arguments[@]}" > "$FCB_SESSION_DIR/out" || fzf_status=$?
            else
                $FCB_SOURCE | tee "$FCB_SESSION_DIR/list" |
                    "${fzf_cmd[@]}" "${fzf_arguments[@]}" > "$FCB_SESSION_DIR/out" || fzf_status=$?
            fi
        elif [[ -n $FCB_FILTER ]]; then
            # Filter-only plugin: feed empty stdin to the filter.
            $FCB_FILTER </dev/null | tee "$FCB_SESSION_DIR/list" |
                "${fzf_cmd[@]}" "${fzf_arguments[@]}" > "$FCB_SESSION_DIR/out" || fzf_status=$?
        else
            # No hooks: show an empty list.
            : | tee "$FCB_SESSION_DIR/list" | "${fzf_cmd[@]}" "${fzf_arguments[@]}" > "$FCB_SESSION_DIR/out" || fzf_status=$?
        fi

        # A plugin switch aborts fzf, reloads the config, and restarts.
        if [[ -f $plugin_file ]]; then
            IFS= read -r plugin_name < "$plugin_file" || plugin_name=''
            rm -f -- "$plugin_file"
            if [[ -n $plugin_name && $plugin_name != "$FCB_PLUGIN" ]]; then
                switching=1
                _FCB_ENV_OVERRIDES[FCB_PLUGIN]=$plugin_name
                _fcb_load_config
                printf '%s\n' "$FCB_PLUGIN" > "$FCB_SESSION_DIR/plugin-current"
                query=''
                rm -f -- "$FCB_SESSION_DIR/list" "$query_file" "$FCB_SESSION_DIR/fs/preview-zoom"
                continue
            fi
        fi

        if [[ -f $query_file ]]; then
            IFS= read -r query < "$query_file" || true
            rm -f -- "$query_file"
            use_full_height=$((1 - use_full_height)); query_restart=1
            continue
        fi
        break
    done

    # Pass accepted field 2 values to the result hook and print its output.
    if (( fzf_status == 0 )) && [[ -n $FCB_RESULT ]]; then
        selection=$(< "$FCB_SESSION_DIR/out")
        if [[ -n $selection ]]; then
            $FCB_RESULT < "$FCB_SESSION_DIR/out" > "$FCB_SESSION_DIR/result" || result_status=$?
            if (( result_status == 0 )); then
                _FCB_SESSION_RESULT=$(< "$FCB_SESSION_DIR/result")
            fi
        fi
    fi

    # Restore the plugin selection and config after a temporary switch.
    if (( switching )); then
        if (( old_override_set )); then
            _FCB_ENV_OVERRIDES[FCB_PLUGIN]=$old_override
        else
            unset '_FCB_ENV_OVERRIDES[FCB_PLUGIN]'
        fi
        _fcb_load_config
    fi

    # Hooks see config values exported; keep only overrides after the session.
    for name in ${!FCB_@}; do
        case $name in FCB_CONFIG|FCB_BIN|FCB_SESSION_DIR|FCB_MODE|FCB_LINE|FCB_POINT|FCB_WORD|FCB_CWD|FCB_INITIAL_QUERY) continue ;; esac
        [[ -n ${_FCB_ENV_OVERRIDES[$name]+set} ]] && export "$name" || unset "$name" 2>/dev/null || true
    done
    _fcb_load_config

    unset FCB_SESSION_DIR
    rm -rf -- "$session_dir"
    return "$fzf_status"
}

# --- Command-line variable overrides (for this completion only) ---
_FCB_LINE_NAMES=()
_FCB_LINE_OLD=()
_FCB_LINE_HAD=()

# Apply leading FCB_* assignments on the command line before the command word.
# For example: FCB_PLUGIN=git vim file<Tab><Ctrl-F>
_fcb_apply_line_overrides() {
    local rest=$1 name value rest_after assign_re
    [[ $rest == *FCB_* ]] || return 0
    assign_re="^[[:space:]]*([A-Za-z_][A-Za-z0-9_]*)=(\"[^\"]*\"|'[^']*'|[^[:space:]]*)(.*)\$"

    while [[ $rest =~ $assign_re ]]; do
        name=${BASH_REMATCH[1]}
        value=${BASH_REMATCH[2]}
        rest=${BASH_REMATCH[3]}
        [[ $name == FCB_* ]] || continue
        case $value in
            \"*) value=${value:1:${#value}-2} ;;
            \'*) value=${value:1:${#value}-2} ;;
        esac
        # A repeated assignment on the same line updates the value only.
        if [[ " ${_FCB_LINE_NAMES[*]-} " != *" $name "* ]]; then
            if [[ -n ${_FCB_ENV_OVERRIDES[$name]+set} ]]; then
                _FCB_LINE_NAMES+=("$name"); _FCB_LINE_OLD+=("${_FCB_ENV_OVERRIDES[$name]}"); _FCB_LINE_HAD+=(1)
            else
                _FCB_LINE_NAMES+=("$name"); _FCB_LINE_OLD+=(''); _FCB_LINE_HAD+=(0)
            fi
        fi
        _FCB_ENV_OVERRIDES[$name]=$value
        export "$name=$value"
    done
}

_fcb_restore_line_overrides() {
    local i name
    (( ${#_FCB_LINE_NAMES[@]} )) || return 0
    for i in "${!_FCB_LINE_NAMES[@]}"; do
        name=${_FCB_LINE_NAMES[$i]}
        if (( _FCB_LINE_HAD[$i] )); then
            _FCB_ENV_OVERRIDES[$name]=${_FCB_LINE_OLD[$i]}
        else
            unset '_FCB_ENV_OVERRIDES[$name]'
        fi
        unset "$name" 2>/dev/null || true
    done
    _FCB_LINE_NAMES=()
    _FCB_LINE_OLD=()
    _FCB_LINE_HAD=()
    _fcb_load_config
}

# --- Public entry points ---
# Ctrl-F widget: choose entries with fzf and insert the result at the cursor.
fzf_complete_path() {
    _fcb_sync_env_overrides
    _fcb_apply_line_overrides "$READLINE_LINE"
    export FCB_CWD=$PWD
    if ! _fcb_load_config; then
        _fcb_restore_line_overrides
        return 0
    fi

    local typed_word word_start trailing result result_line

    fcb_parse_word "$READLINE_LINE" "$READLINE_POINT" typed_word word_start trailing
    export FCB_MODE=widget FCB_LINE=$READLINE_LINE FCB_POINT=$READLINE_POINT FCB_WORD=$typed_word FCB_CWD=$PWD

    if ! _fcb_run_session; then
        _fcb_restore_line_overrides
        return 0
    fi
    result=''
    while IFS= read -r result_line; do
        [[ -n $result_line ]] || continue
        [[ -n $result ]] && result+=' '
        result+=$result_line
    done <<< "$_FCB_SESSION_RESULT"
    _fcb_restore_line_overrides
    [[ -n $result ]] || return 0

    READLINE_LINE="${READLINE_LINE:0:word_start}${result}${trailing}"
    READLINE_POINT=$((word_start + ${#result}))
}

# Public CLI entry used by the fcb command. Prints selected entries, one per line.
fcb_complete_cli() {
    _fcb_sync_env_overrides
    _fcb_load_config || return 1

    export FCB_MODE=cli FCB_LINE='' FCB_POINT=0 FCB_WORD=''
    [[ -n $FCB_CWD ]] || export FCB_CWD=$PWD

    local status
    _fcb_run_session
    status=$?
    (( status == 0 )) || return "$status"
    [[ -n $_FCB_SESSION_RESULT ]] && printf '%s\n' "$_FCB_SESSION_RESULT"
    return 0
}

# Select a plugin for this shell and reload the config.
# NAME is a bundled plugin name under $FCB_BIN or a plugin directory path.
fcb_use_plugin() {
    local plugin_name=${1:-}

    if [[ -z $plugin_name ]]; then
        echo "fcb_use_plugin: usage: fcb_use_plugin NAME|DIR" >&2
        return 2
    fi

    export FCB_PLUGIN=$plugin_name
    _FCB_ENV_OVERRIDES[FCB_PLUGIN]=$plugin_name
    _fcb_load_config
}

# Load shell recipes shipped in $FCB_BIN/recipes. Each file defines functions.
for recipe_file in "$FCB_BIN"/recipes/*.bash; do
    [[ -r $recipe_file ]] && source "$recipe_file"
done
unset recipe_file

# Load command completion for fcb-ctl.
if [[ -r $FCB_BIN/fcb-ctl-completion.bash ]]; then
    source "$FCB_BIN/fcb-ctl-completion.bash"
fi

if [[ $- == *i* && -n $FCB_BIND_KEY ]]; then
    bind -x "\"$FCB_BIND_KEY\":fzf_complete_path"
fi
