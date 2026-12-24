# fcb-preview-defaults.bash — single source for preview window defaults (Bash).
# Empty user values stay empty because the :- assignment runs only when unset.
: "${FCB_PREVIEW_WINDOW=right:65%:wrap}"
: "${FCB_PREVIEW_ZOOM_WINDOW=right:85%:wrap}"
: "${FCB_RG_PREVIEW_WINDOW=down:50%:wrap}"

# Print the preview window spec for a plugin name. A plugin-prefixed variable
# such as FCB_FS_PREVIEW_WINDOW wins. FCB_PREVIEW_WINDOW is the shared fallback.
# Usage: fcb_plugin_preview_window fs
fcb_plugin_preview_window() {
    local name=${1##*/} var=${_FCB_PLUGIN_PREVIEW_VAR-}
    local window='' shared=${FCB_PREVIEW_WINDOW-}
    local default='right:65%:wrap'

    if [[ -z $var && $name =~ ^[A-Za-z0-9_]+$ ]]; then
        var=FCB_${name^^}_PREVIEW_WINDOW
    fi
    if [[ $var =~ ^FCB_[A-Za-z0-9_]+$ ]]; then
        window=${!var-}
    fi
    if [[ -n $window && $window != "$default" ]]; then
        printf '%s' "$window"
    elif [[ -n $shared ]]; then
        printf '%s' "$shared"
    elif [[ -n $window ]]; then
        printf '%s' "$window"
    else
        printf '%s' "$default"
    fi
}

# Apply the active plugin's preview window when FCB_PREVIEW is unset or still
# holds an automatic default. An explicit FCB_PREVIEW value always wins.
fcb_preview_apply_default() {
    local window
    window=$(fcb_plugin_preview_window "${FCB_PLUGIN-}")
    [[ -n $window ]] || return 0
    if [[ -z ${FCB_PREVIEW+x} ]]; then
        FCB_PREVIEW="--preview-window=$window"
        _FCB_PREVIEW_AUTO=$FCB_PREVIEW
    elif [[ -n ${_FCB_PREVIEW_AUTO-} && ${FCB_PREVIEW-} == "$_FCB_PREVIEW_AUTO" ]]; then
        FCB_PREVIEW="--preview-window=$window"
        _FCB_PREVIEW_AUTO=$FCB_PREVIEW
    fi
}

# Print the flipped form of a preview window spec: right<->down, left<->up.
# Usage: fcb_preview_flip_window right:65%:wrap
fcb_preview_flip_window() {
    local spec=$1 flipped=''
    case $spec in
        right:*) flipped="down${spec#right}" ;;
        down:*)  flipped="right${spec#down}" ;;
        left:*)  flipped="up${spec#left}" ;;
        up:*)    flipped="left${spec#up}" ;;
        right,*) flipped="down${spec#right}" ;;
        down,*)  flipped="right${spec#down}" ;;
        left,*)  flipped="up${spec#left}" ;;
        up,*)    flipped="left${spec#up}" ;;
        right)   flipped='down' ;;
        down)    flipped='right' ;;
        left)    flipped='up' ;;
        up)      flipped='left' ;;
    esac
    printf '%s' "$flipped"
}
