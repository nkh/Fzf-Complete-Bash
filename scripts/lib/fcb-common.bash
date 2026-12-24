# fcb-common.bash — shared functions for fzf-complete core and plugin scripts.
# Source from a script with: source "$script_dir/../../scripts/lib/fcb-common.bash"

# Shared preview window defaults.
if [[ -r ${BASH_SOURCE[0]%/*}/fcb-preview-defaults.bash ]]; then
    source "${BASH_SOURCE[0]%/*}/fcb-preview-defaults.bash"
fi

# Shared colour rule. Any non-empty NO_COLOR (including 0) wins unless
# FCB_FORCE_COLOR=1. This follows https://no-color.org/.
fcb_color_enabled() {
    if [[ ${FCB_FORCE_COLOR-} == 1 ]]; then
        return 0
    fi
    if [[ -n ${NO_COLOR-} ]]; then
        return 1
    fi
    if [[ ${TERM-} == dumb ]]; then
        return 1
    fi
    command -v lscolors >/dev/null 2>&1 || return 1
    [[ ${FCB_COLOR-1} == 1 ]]
}

# ASCII-safe punctuation helpers for info and messages.
fcb_ellipsis() {
    if [[ ${FCB_ASCII-} == 1 ]]; then
        printf '...'
    else
        printf '…'
    fi
}

fcb_separator() {
    if [[ -n ${FCB_FOOTER_SEPARATOR-} ]]; then
        printf '%s' "$FCB_FOOTER_SEPARATOR"
    elif [[ ${FCB_ASCII-} == 1 ]]; then
        printf ' | '
    else
        printf ' · '
    fi
}

# Set VAR to the default config path. Clones and installs use the user config.
fcb_resolve_config_path() {
    local _out=$1

    [[ -n ${!_out-} ]] && return 0
    printf -v "$_out" '%s' "${XDG_CONFIG_HOME:-$HOME/.config}/fzf-complete/config"
}

# Return 0 when .gitignore filtering is on.
# FILE is an optional session state file holding 0 or 1. It overrides FCB_GITIGNORE.
fcb_gitignore_on() {
    local file=${1-} value=${FCB_GITIGNORE-1}

    if [[ -n $file && -r $file ]]; then
        value=$(< "$file")
    fi
    [[ $value == 1 ]]
}

# Accept direct fzf options and the bare values used by older config files.
fcb_normalize_fzf_options() {
    [[ -z $FCB_LAYOUT || $FCB_LAYOUT == -* ]] || FCB_LAYOUT="--layout=$FCB_LAYOUT"
    [[ -z $FCB_HEIGHT || $FCB_HEIGHT == -* ]] || FCB_HEIGHT="--height=$FCB_HEIGHT"

    case $FCB_BORDER in
        1) FCB_BORDER='--border' ;;
        -*) ;;
        *) FCB_BORDER='' ;;
    esac

    case $FCB_PREVIEW in
        1) FCB_PREVIEW="--preview-window=$(fcb_plugin_preview_window "${FCB_PLUGIN-}")" ;;
        0) FCB_PREVIEW="--preview-window=$(fcb_plugin_preview_window "${FCB_PLUGIN-}"):hidden" ;;
    esac

    [[ -n $FCB_PREVIEW_COMMAND && $FCB_PREVIEW_COMMAND != -* ]] &&
        FCB_PREVIEW_COMMAND="--preview ${FCB_PREVIEW_COMMAND@Q}"
    [[ -n $FCB_INFO_COMMAND && $FCB_INFO_COMMAND != -* ]] &&
        FCB_INFO_COMMAND="--info-command ${FCB_INFO_COMMAND@Q}"

    if [[ -n $FCB_TMUX_OPTS && $FCB_TMUX_OPTS != --tmux* ]]; then
        FCB_TMUX_OPTS="--tmux=${FCB_TMUX_OPTS#-p }"
    fi
}

# Source colon-separated config files from left to right.
fcb_source_config_files() {
    local files=$1 file
    local IFS=:
    for file in $files; do
        if [[ -n $file && -r $file ]]; then
            source "$file"
        fi
    done
    return 0
}

# Print the project config file for DIR, or nothing when none exists.
# NAME defaults to .fcb.conf. WALK=1 searches parent directories.
fcb_find_project_config() {
    local dir=$1 name=${2:-.fcb.conf} walk=${3:-0} file
    [[ -n $dir && -n $name ]] || return 0
    [[ $dir == /* ]] || dir=$PWD/$dir
    dir=${dir%/}
    [[ -n $dir ]] || dir=/
    while :; do
        file=${dir%/}/$name
        if [[ -r $file ]]; then
            printf '%s\n' "$file"
            return 0
        fi
        (( walk == 1 )) || return 0
        [[ $dir == / ]] && return 0
        dir=${dir%/*}
        [[ -n $dir ]] || dir=/
    done
}

# Finish plugin selection after config load: select the first FCB_PLUGINS
# entry unless FCB_PLUGIN is set in the environment or on the command line,
# reload the entry when it changed, and restore the preview window.
fcb_finish_plugin_selection() {
    local bin=$1 plugin
    local -a plugins=()

    if [[ -n ${_FCB_ENV_OVERRIDES[FCB_PLUGIN]+set} ]]; then
        FCB_PLUGIN=${_FCB_ENV_OVERRIDES[FCB_PLUGIN]}
    elif [[ -n ${FCB_PLUGINS-} ]]; then
        plugins=()
        read -ra plugins <<< "$FCB_PLUGINS"
        if (( ${#plugins[@]} )) && [[ ${FCB_PLUGIN-} != "${plugins[0]}" ]]; then
            FCB_PLUGIN=${plugins[0]}
            if [[ ${_FCB_PLUGIN_LOADED-} != "$FCB_PLUGIN" ]]; then
                if [[ -n ${_FCB_PREVIEW_AUTO-} && ${FCB_PREVIEW-} == "$_FCB_PREVIEW_AUTO" ]]; then
                    unset FCB_PREVIEW
                fi
                unset _FCB_PREVIEW_AUTO
                FCB_SOURCE='' FCB_FILTER='' FCB_RESULT='' FCB_BINDINGS=''
                FCB_PREVIEW_COMMAND='' FCB_INFO_COMMAND='' FCB_HELP=''
                FCB_FZF_OPTS_EXTRA=''
                unset _FCB_PLUGIN_LOADED
            fi
        fi
    fi
    [[ ${FCB_PLUGIN-} == "${_FCB_PLUGIN_LOADED-}" ]] || fcb_source_plugin_entry "$bin" "${FCB_PLUGIN-}"
    fcb_preview_apply_default
}

# Source one plugin entry for BIN and plugin name or directory.
fcb_source_plugin_entry() {
    local bin=$1 plugin=$2 dir entry root=$1
    [[ -n $plugin ]] || return 0
    [[ $root == */scripts ]] && root=${root%/scripts}/plugins
    if [[ -n $root && $plugin =~ ^[A-Za-z0-9_.-]+$ &&
          $plugin != . && $plugin != .. && -d "$root/$plugin" ]]; then
        dir="$root/$plugin"
    elif [[ -d $plugin ]]; then
        dir=$plugin
    elif [[ -n $root ]]; then
        dir="$root/$plugin"
    else
        dir=$plugin
    fi
    entry="$dir/fcb-${dir##*/}.conf"
    if [[ ! -f $entry ]]; then
        local -a candidates=("$dir"/fcb-*.conf)
        (( ${#candidates[@]} == 1 )) && entry=${candidates[0]}
    fi
    if [[ -r $entry ]]; then
        unset _FCB_PLUGIN_PREVIEW_VAR
        source "$entry"
        _FCB_PLUGIN_LOADED=$plugin
        return 0
    fi
    echo "fcb: plugin entry not found for FCB_PLUGIN=$plugin (searched $dir)" >&2
    return 1
}

# Source a project config file. Print one warning and continue on error.
fcb_source_project_config() {
    local file=$1 err
    [[ -n $file && -r $file ]] || return 0
    if ! err=$(bash -n "$file" 2>&1); then
        printf 'fcb: project config ignored: %s\n' "$err" >&2
        return 0
    fi
    source "$file"
}

# Check that the listed variables are set. Empty values are allowed.
# Call once at script start with the context variables the script needs.
fcb_require() {
    local variable_name

    for variable_name in "$@"; do
        [[ -n ${!variable_name+x} ]] || {
            echo "${0##*/}: $variable_name is not set" >&2
            return 1
        }
    done
}

# Parse the word at POINT in LINE.
# Set the named word, word start, and trailing variables.
fcb_parse_word() {
    local line=$1 point=$2
    local -n out_word=$3 out_word_start=$4 out_trailing=$5
    local before_cursor=${line:0:point}
    local after_cursor=${line:point}
    local word_breaks=$' \t\n"\'@><=;|&(:'
    local word trailing_word

    word=${before_cursor##*[$word_breaks]}
    trailing_word=${after_cursor%%[$word_breaks]*}

    out_word=$word
    out_word_start=$((point - ${#word}))
    out_trailing=${after_cursor:${#trailing_word}}
}

# Expand ~, ~/ and $NAME. Keep command substitution as literal text.
fcb_expand_word() {
    local input_word=$1
    local expanded=''

    [[ $input_word == *'$('* || $input_word == *'`'* ]] && {
        printf '%s' "$input_word"
        return
    }

    if [[ $input_word == '~' ]]; then
        input_word=$HOME
    elif [[ $input_word == '~/'* ]]; then
        input_word=$HOME/${input_word#\~/}
    fi

    while [[ $input_word =~ ^([^$]*)\$([A-Za-z_][A-Za-z0-9_]*)(.*)$ ]]; do
        local variable_name=${BASH_REMATCH[2]}

        if [[ -n ${!variable_name+x} ]]; then
            expanded+="${BASH_REMATCH[1]}${!variable_name}"
        else
            expanded+="${BASH_REMATCH[1]}\$$variable_name"
        fi

        input_word=${BASH_REMATCH[3]}
    done

    printf '%s%s' "$expanded" "$input_word"
}

# Split a typed word into scan roots and a file prefix.
# Sets FCB_PREFIX, FCB_ROOTS[] (resolved absolute directories), FCB_ROOT,
# and FCB_DIR_GLOB.
fcb_split_word() {
    local typed_word=$1
    local current_dir=${2:-$PWD}
    local expanded directory directory_prefix
    local resolved saved_ifs

    expanded=$(fcb_expand_word "$typed_word")

    if [[ $expanded == */* ]]; then
        directory=${expanded%/*}
        directory_prefix=${expanded##*/}
        [[ -z $directory ]] && directory=/
    else
        directory=.
        directory_prefix=$expanded
    fi

    FCB_PREFIX=$directory_prefix
    FCB_ROOTS=()
    FCB_DIR_GLOB=0

    if [[ $directory == *'*'* || $directory == *'?'* || $directory == *'['* ]]; then
        # Glob directory: expand it relative to current_dir.
        FCB_DIR_GLOB=1
        saved_ifs=$IFS
        IFS=$'\n'
        while IFS= read -r resolved; do
            [[ -n $resolved ]] || continue
            [[ $resolved == /* ]] || resolved=$current_dir/$resolved
            [[ -d $resolved ]] && FCB_ROOTS+=("$(cd -P -- "$resolved" 2>/dev/null && pwd -P)")
        done < <(cd -- "$current_dir" 2>/dev/null && compgen -G "$directory")
        IFS=$saved_ifs
    else
        # Literal directory: resolve it against current_dir when relative.
        [[ $directory == /* ]] || directory=$current_dir/$directory
        resolved=$(cd -P -- "$directory" 2>/dev/null && pwd -P) &&
            FCB_ROOTS+=("$resolved")
    fi

    FCB_ROOT=${FCB_ROOTS[0]:-}
}
