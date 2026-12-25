# fcb-fs-common.bash — shared filesystem plugin helpers.
# Source after fcb-common.bash and fcb-fs-defaults.bash.

# Show $HOME as ~ when enabled.
fcb_path_tilde() {
    local path=$1

    if [[ $FCB_PATH_TILDE == 1 && ( $path == "$HOME" || $path == "$HOME"/* ) ]]; then
        path="~${path#"$HOME"}"
    fi
    printf '%s' "$path"
}

# Shorten a path for the info line. An optional second argument sets the
# maximum width; otherwise FCB_PATH_WIDTH is used.
fcb_short_path() {
    local path=$1
    local max=${2:-$FCB_PATH_WIDTH}

    [[ -n $path ]] || { printf '.'; return; }

    path=$(fcb_path_tilde "$path")

    # auto width uses the real fzf/terminal width when it is known. The info
    # helper passes an exact width after subtracting the other status items.
    if [[ $max == auto ]]; then
        local available=''
        if [[ ${FZF_COLUMNS:-} =~ ^[0-9]+$ ]]; then
            available=$FZF_COLUMNS
        elif [[ ${COLUMNS:-} =~ ^[0-9]+$ ]]; then
            available=$COLUMNS
        else
            available=80
        fi

        # A preview window on the right shares the line with the info bar.
        # Keep the title inside the left pane so counts and status stay visible.
        if [[ ${FCB_PREVIEW-} == *right* ]]; then
            local preview_pct=50
            [[ $FCB_PREVIEW =~ :([0-9]+)% ]] && preview_pct=${BASH_REMATCH[1]}
            available=$(( available * (100 - preview_pct) / 100 ))
        fi

        local margin=${FCB_PATH_MARGIN-}
        [[ $margin =~ ^[0-9]+$ ]] || margin=0
        max=$(( available - margin ))
        (( max < 1 )) && max=1
    fi
    [[ $max =~ ^[0-9]+$ ]] || max=50
    (( max > 0 )) || return 0

    if (( ${#path} > max )); then
        local ellipsis='…'
        [[ ${FCB_ASCII-} == 1 ]] && ellipsis='...'
        local elen=${#ellipsis}
        if (( max <= elen )); then
            if [[ ${FCB_ASCII-} == 1 ]]; then
                path=${ellipsis:0:max}
            else
                path=$ellipsis
            fi
        else
            local room=$((max - elen))
            local head=$((room / 4))
            local tail=$((room - head))
            path="${path:0:head}${ellipsis}${path: -tail}"
        fi
    fi

    printf '%s' "$path"
}

# Load filesystem view state from $FCB_SESSION_DIR/fs/state,
# or derive it from the current word and directory.
# Sets FCB_STATE_EXISTS to 1 when a state file was loaded.
fcb_state_load() {
    local have=0
    local cwd_dir word candidate typed_dir='' r

    FCB_STATE_EXISTS=0
    roots=()

    if [[ -f $FCB_SESSION_DIR/fs/state ]]; then
        source "$FCB_SESSION_DIR/fs/state"
        have=1
        FCB_STATE_EXISTS=1
    fi

    if (( have )); then
        if (( ${#roots[@]} == 0 )) && [[ -n ${root:-} ]]; then
            roots=("$root")
        fi
        if [[ -z ${root:-} && ${#roots[@]} -gt 0 ]]; then
            root=${roots[0]}
        fi
    fi

    # No state (or no root): use explicit start roots, else derive from word.
    if (( ! have )) || [[ -z ${root:-} ]]; then
        if [[ -n ${FCB_START_ROOTS-} ]]; then
            roots=()
            while IFS= read -r r || [[ -n $r ]]; do
                r=${r%$'\r'}
                [[ -n $r ]] || continue
                if [[ $r != /* ]]; then
                    cwd_dir=${FCB_CWD:-$PWD}
                    [[ $cwd_dir == /* ]] || cwd_dir=$PWD/$cwd_dir
                    r=$cwd_dir/$r
                fi
                r=$(cd -P -- "$r" 2>/dev/null && pwd -P) || r=${r%/}
                [[ -n $r ]] || r=/
                roots+=("$r")
            done <<< "$FCB_START_ROOTS"
            root=${roots[0]:-${FCB_CWD:-$PWD}}
            prefix=${FCB_PREFIX-${prefix:-}}
            FCB_ROOT=$root
            FCB_PREFIX=$prefix
            FCB_ROOTS=("${roots[@]}")
            FCB_DIR_GLOB=0
        else
            fcb_split_word "$FCB_WORD" "$FCB_CWD"
            root=${FCB_ROOT:-$FCB_CWD}
            prefix=${FCB_PREFIX:-}

            # If the typed word itself is a directory, search inside it.
            cwd_dir=${FCB_CWD:-$PWD}
            [[ $cwd_dir == /* ]] || cwd_dir=$PWD/$cwd_dir
            word=$(fcb_expand_word "$FCB_WORD")
            if [[ $word == /* ]]; then
                candidate=$word
            else
                candidate=$cwd_dir/$word
            fi
            if [[ -n $word && $word != . && $word != .. && -d $candidate ]]; then
                typed_dir=$(cd -P -- "$candidate" 2>/dev/null && pwd -P) || typed_dir=''
            fi
            if [[ -n $typed_dir ]]; then
                root=$typed_dir
                prefix=''
                FCB_ROOT=$root
                FCB_PREFIX=''
                FCB_ROOTS=("$root")
                FCB_DIR_GLOB=0
            fi
            roots=("${FCB_ROOTS[@]}")
        fi
    fi
    FCB_ROOTS=("${roots[@]}")

    # Fill missing state values from the config defaults.
    prefix=${prefix:-}
    hidden=${hidden-$FCB_SHOW_HIDDEN}
    subdirs=${subdirs-$FCB_SCAN_SUBDIRS}
    sets=${sets-$FCB_FILTER_SETS_ACTIVE}
    kind=${kind-$FCB_KIND_FILTER}
    size=${size-$FCB_SHOW_SIZE}
    nav=${nav-$FCB_NAVIGATION}
    source=${source:-}

    if [[ -z ${depth:-} ]]; then
        if [[ $subdirs == 1 ]]; then
            depth=$FCB_SUBDIRS_DEPTH
        else
            depth=$FCB_MAXDEPTH
        fi
    fi
}

# Add DIR to the top of the session directory history. Repeated visits are
# kept and at most 100 entries are stored, newest first.
fcb_history_record() {
    local dir=$1 hist_dir="$FCB_SESSION_DIR/fs" hist_file tmp line first='' count=0

    [[ -n $dir && -d $dir ]] || return 0
    mkdir -p -- "$hist_dir" || return 0
    hist_file="$hist_dir/history"
    if [[ -r $hist_file ]] && IFS= read -r first < "$hist_file" && [[ $first == "$dir" ]]; then
        return 0
    fi
    tmp="$hist_file.$$"
    {
        printf '%s\n' "$dir"
        if [[ -r $hist_file ]]; then
            while IFS= read -r line || [[ -n $line ]]; do
                [[ -n $line ]] || continue
                (( count++ < 99 )) || continue
                printf '%s\n' "$line"
            done < "$hist_file"
        fi
    } > "$tmp" && mv -f -- "$tmp" "$hist_file" || rm -f -- "$tmp"
}

# Write the filesystem view state variables to $FCB_SESSION_DIR/fs/state.
fcb_state_save() {
    local r
    mkdir -p -- "$FCB_SESSION_DIR/fs" || return 1

    if (( ${#roots[@]} == 0 )) && [[ -n ${root:-} ]]; then
        roots=("$root")
    fi
    if [[ -z ${root:-} && ${#roots[@]} -gt 0 ]]; then
        root=${roots[0]}
    fi
    {
        printf 'roots=('
        for r in "${roots[@]}"; do printf ' %q' "$r"; done
        printf ' )\n'
        printf 'root=%q\nprefix=%q\nhidden=%q\nsubdirs=%q\ndepth=%q\nsets=%q\nkind=%q\nsize=%q\nnav=%q\nsource=%q\nsource_prev=%q\n' \
            "$root" "$prefix" "$hidden" "$subdirs" "$depth" "$sets" "$kind" "$size" "$nav" \
            "${source:-}" "${source_prev:-}"
    } > "$FCB_SESSION_DIR/fs/state"
    fcb_history_record "${root:-}" || true
}

# Write the scan root to $FCB_SESSION_DIR/fs/title. The info helper shortens
# it with the real terminal width and the room left by the other items.
fcb_title_write() {
    [[ -d $FCB_SESSION_DIR/fs ]] || mkdir -p -- "$FCB_SESSION_DIR/fs" || return 0

    if [[ $FCB_SHOW_TITLE == 1 ]]; then
        fcb_path_tilde "$root"
    fi > "$FCB_SESSION_DIR/fs/title"
}
