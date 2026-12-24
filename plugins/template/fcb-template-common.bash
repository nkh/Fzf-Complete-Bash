# fcb-template-common.bash — shared functions for the template plugin.
#
# This is a library, not an executable program. Helpers source it after
# fcb-common.bash and fcb-template-defaults.bash.
#
# Use this file for code shared by two or more helpers: state load and save,
# record formatting, and path display. Do not source the core library here.

# Print one 3-field record.
# Arguments:
#   1: display text (shown in fzf and searched by the user)
#   2: return value (sent to the result hook; no tabs or newlines)
#   3: user data (owned by the plugin; core never reads it)
# RETURNS: Nothing. Prints one record line on stdout.
template_record() {
    local display=$1 return_value=$2 user_data=$3

    printf '%s\t%s\t%s\n' "$display" "$return_value" "$user_data"
}

# Load plugin view state from the session directory.
#
# WHEN: Called at the start of each helper that reads or changes view state.
# GETS: FCB_SESSION_DIR.
# DOES: Sources $FCB_SESSION_DIR/template/state when it exists. Otherwise
#       leaves the data defaults from fcb-template-defaults.bash in place.
# RETURNS: Sets state_enabled in the caller's shell (initial value from
#       FCB_TEMPLATE_TOGGLE, normally 0 or 1).
template_state_load() {
    local state_file="$FCB_SESSION_DIR/template/state"

    state_enabled=$FCB_TEMPLATE_TOGGLE
    if [[ -f $state_file ]]; then
        source "$state_file"
    fi
}

# Save plugin view state to the session directory.
#
# WHEN: Called after a helper changes one or more state values.
# GETS: FCB_SESSION_DIR and the state variables set by template_state_load.
# DOES: Creates the template state directory and writes the state file.
# RETURNS: 0 on success, 1 on a write error.
template_state_save() {
    mkdir -p -- "$FCB_SESSION_DIR/template" || return 1

    printf 'state_enabled=%q\n' "$state_enabled" \
        > "$FCB_SESSION_DIR/template/state"
}

# Print a short title for the info bar.
#
# WHEN: Called by the info hook or the list helper.
# GETS: FCB_WORD, FCB_CWD.
# DOES: Replace this sample with a meaningful title for your plugin.
# RETURNS: Prints one line on stdout.
template_title() {
    printf '%s' "${FCB_WORD:-$FCB_CWD}"
}
