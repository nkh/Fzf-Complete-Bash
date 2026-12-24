# fcb-config.bash — config validation helpers for fcb-ctl.
# The core contains no config checks.

# Check that one config file exists, has valid Bash syntax, and quotes values
# that contain shell metacharacters.
fcb_check_config_file() {
    local config_file=$1
    local line line_number=0 key value

    if [[ ! -e $config_file ]]; then
        echo "fcb: config not found: $config_file" >&2
        return 1
    fi

    if [[ ! -r $config_file ]]; then
        echo "fcb: config is not readable: $config_file" >&2
        return 1
    fi

    if ! bash -n "$config_file" 2>/dev/null; then
        echo "fcb: invalid Bash syntax in config: $config_file" >&2
        bash -n "$config_file" >&2 || true
        return 1
    fi

    # Look for FCB_KEY=value lines with unquoted spaces or glob characters.
    while IFS= read -r line || [[ -n $line ]]; do
        line_number=$((line_number + 1))

        if [[ $line =~ ^[[:space:]]*(FCB_[A-Za-z0-9_]+)=(.*)$ ]]; then
            key=${BASH_REMATCH[1]}
            value=${BASH_REMATCH[2]}
            value=${value%%[[:space:]]#*}
            while [[ $value == *[[:space:]] ]]; do
                value=${value%?}
            done

            if [[ $value != \'* && $value != \"* && $value != \$* &&
                  ( $value == *[[:space:]]* || $value == *,* ||
                    $value == *"'"* || $value == *"?"* || $value == *"["* ) ]]; then
                echo "fcb: $config_file:$line_number: unquoted value for $key contains shell metacharacters; quote it" >&2
                return 1
            fi
        fi
    done < "$config_file"

    return 0
}

# Check that all required core variables are set after config load.
fcb_check_config_vars() {
    local variable_name

    for variable_name in FCB_PLUGIN FCB_FZF_OPTS FCB_HEIGHT FCB_LAYOUT \
        FCB_BORDER FCB_TMUX_OPTS \
        FCB_PREVIEW FCB_HELP FCB_BIND_KEY \
        FCB_BIND_HELP FCB_BIND_TOGGLE_HEIGHT FCB_BIND_FLIP_PREVIEW \
        FCB_SOURCE FCB_FILTER FCB_RESULT \
        FCB_BINDINGS FCB_PREVIEW_COMMAND FCB_INFO_COMMAND \
        FCB_HELP_INLINE FCB_HELP_PAGER \
        FCB_PLUGINS FCB_BIND_PLUGIN_CYCLE FCB_BIND_PLUGIN_PICKER; do
        [[ -n ${!variable_name+x} ]] || {
            echo "fcb: $variable_name is not set" >&2
            return 1
        }
    done

    # These variables must be set and non-empty.
    for variable_name in FCB_PLUGIN FCB_BIND_KEY FCB_HEIGHT FCB_LAYOUT; do
        [[ -n ${!variable_name} ]] || {
            echo "fcb: $variable_name is empty" >&2
            return 1
        }
    done

    return 0
}
