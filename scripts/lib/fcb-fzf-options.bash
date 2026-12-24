# fcb-fzf-options.bash — build the fzf option string for the active plugin.
# Build the fzf option string for the selected plugin. Sets fzf_options in caller.
_fcb_build_fzf_options() {
    local help_text pager binding_key binding_action binding_label binding_spec name sig=''

    # Reuse the options while every FCB_* value (except context) is unchanged.
    for name in ${!FCB_@}; do
        case $name in FCB_SESSION_DIR|FCB_MODE|FCB_LINE|FCB_POINT|FCB_WORD|FCB_CWD|FCB_INITIAL_QUERY) continue ;; esac
        sig+="$name=${!name}"$'\n'
    done
    if [[ -n ${_FCB_OPTIONS_CACHE-} && $sig == "${_FCB_OPTIONS_SIG-}" ]]; then
        fzf_options=$_FCB_OPTIONS_CACHE
        return 0
    fi

    # Every option variable holds complete fzf options; append them as text.
    fzf_options="--multi --delimiter=$'\t' --with-nth=1 --nth=1 --accept-nth=2"
    fzf_options+=" $FCB_FZF_OPTS $FCB_FZF_OPTS_EXTRA $FCB_LAYOUT $FCB_BORDER${FCB_MATCH_COLOR:+ --color=hl:$FCB_MATCH_COLOR,hl+:$FCB_MATCH_COLOR}"
    fzf_options+=" $FCB_PREVIEW_COMMAND $FCB_PREVIEW $FCB_INFO_COMMAND"

    # Help: the help key opens the help file in a pager by default.
    # Set FCB_HELP_INLINE=1 to also show the file text as an inline header.
    if [[ -n $FCB_HELP && -r $FCB_HELP ]]; then
        if [[ $FCB_HELP_INLINE == 1 ]]; then
            help_text=$(< "$FCB_HELP")
            fzf_options+=" --header ${help_text@Q}"
        fi

        if [[ -n $FCB_BIND_HELP ]]; then
            pager=$FCB_HELP_PAGER
            binding_action="execute($pager -- ${FCB_HELP@Q})"
            binding_spec="$FCB_BIND_HELP:$binding_action"
            fzf_options+=" --bind ${binding_spec@Q}"
        fi
    fi

    # Height toggle: save the query to a file and abort so fzf restarts.
    if [[ -n $FCB_BIND_TOGGLE_HEIGHT ]]; then
        binding_action='execute-silent(printf '\''%s'\'' {q} > "$FCB_SESSION_DIR/query")+abort'
        binding_spec="$FCB_BIND_TOGGLE_HEIGHT:$binding_action"
        fzf_options+=" --bind ${binding_spec@Q}"
    fi
    # Preview position flip: cycle between the side and the bottom layouts.
    if [[ -n ${FCB_BIND_FLIP_PREVIEW-} && -n ${FCB_PREVIEW-} ]]; then
        local preview_window=$FCB_PREVIEW flipped_preview_window=''
        preview_window=${preview_window#--preview-window=}
        flipped_preview_window=$(fcb_preview_flip_window "$preview_window")
        if [[ -n $flipped_preview_window ]]; then
            binding_action="change-preview-window($preview_window|$flipped_preview_window)"
            binding_spec="$FCB_BIND_FLIP_PREVIEW:$binding_action"
            fzf_options+=" --bind ${binding_spec@Q}"
        fi
    fi
    fzf_options+=" --bind enter:accept --bind esc:abort"

    # Plugin bindings: key<TAB>action<TAB>label.
    if [[ -n $FCB_BINDINGS ]]; then
        while IFS=$'\t' read -r binding_key binding_action binding_label; do
            [[ -n $binding_key && -n $binding_action ]] || continue
            binding_spec="$binding_key:$binding_action"
            fzf_options+=" --bind ${binding_spec@Q}"
        done < <($FCB_BINDINGS 2>/dev/null)
    fi

    # In-session plugin switching: cycle or nested picker. Add no bindings
    # when FCB_PLUGINS is empty or only names the default fs mode, so the key
    # cannot reload the same plugin. A single other plugin switches with fs.
    if [[ -n $FCB_PLUGINS ]]; then
        local current_plugin=${FCB_PLUGIN-}
        [[ -n $current_plugin ]] || current_plugin=fs
        local -a plugin_entries=()
        local plugin_entry can_switch=0
        read -ra plugin_entries <<< "$FCB_PLUGINS"
        if (( ${#plugin_entries[@]} == 1 )) && [[ ${plugin_entries[0]} != fs ]]; then
            plugin_entries+=(fs)
        fi
        for plugin_entry in "${plugin_entries[@]}"; do
            [[ $plugin_entry == "$current_plugin" ]] || { can_switch=1; break; }
        done

        if (( can_switch )); then
            local plugins_helper="$FCB_BIN/fcb-plugins"
            plugins_helper=${plugins_helper@Q}

            if [[ -n $FCB_BIND_PLUGIN_CYCLE ]]; then
                binding_spec="$FCB_BIND_PLUGIN_CYCLE:execute-silent($plugins_helper cycle)+abort"
                fzf_options+=" --bind ${binding_spec@Q}"
            fi

            if [[ -n $FCB_BIND_PLUGIN_PICKER ]]; then
                binding_action="execute($plugins_helper picker)+transform($plugins_helper check)"
                binding_spec="$FCB_BIND_PLUGIN_PICKER:$binding_action"
                fzf_options+=" --bind ${binding_spec@Q}"
            fi
        fi
    fi
    _FCB_OPTIONS_SIG=$sig
    _FCB_OPTIONS_CACHE=$fzf_options
}
