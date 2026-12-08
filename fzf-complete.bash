#
# fzf-complete.bash
#
# Fuzzy, multi-select path completion for Bash (Ctrl-F).
#
#   source /path/to/fzf-complete.bash
#   bind -x '"\C-f":fzf_complete_path'   # already done when interactive
#
# Config priority (highest wins):
#   1. Environment variables set before sourcing
#   2. Config file  (~/.config/fzf-complete/config)
#   3. Built-in defaults
#
# Internal record format (stable):
#   mtime_epoch<TAB>size_bytes<TAB>kind<TAB>path
#   kind = d | f | l
#
# Display rows fed to fzf (always 4 columns; size toggled via change-with-nth):
#   age<TAB>size<TAB>name<TAB>fullpath
# with-nth=1,2,3 (size on) or 1,3 (size off); --accept-nth always 4.
# Path is always the field used by --accept-nth and by preview/navigation.
#

# ---------------------------------------------------------------------------
# Config
# ---------------------------------------------------------------------------

if [[ -z ${FZF_COMPLETE_CONFIG:-} ]]; then
    FZF_COMPLETE_CONFIG="${XDG_CONFIG_HOME:-$HOME/.config}/fzf-complete/config"
fi

_fzf_complete_load_config()
{
    local conf=$1 line key value
    [[ -f $conf ]] || return 0
    while IFS= read -r line || [[ -n $line ]]; do
        # trim leading whitespace
        line=${line#"${line%%[![:space:]]*}"}
        [[ -z $line || $line == \#* ]] && continue
        [[ $line == *'='* ]] || continue
        key=${line%%=*}
        value=${line#*=}
        # trim trailing whitespace on key
        key=${key%"${key##*[![:space:]]}"}
        # strip inline comment from value (unquoted #)
        if [[ $value != *\'* && $value != *\"* ]]; then
            value=${value%%\#*}
        fi
        # trim leading/trailing whitespace on value
        value=${value#"${value%%[![:space:]]*}"}
        value=${value%"${value##*[![:space:]]}"}
        [[ $key == FZF_COMPLETE_* ]] || continue
        # env already set wins
        [[ -n ${!key+x} ]] && continue
        printf -v "$key" '%s' "$value"
    done < "$conf"
}

_fzf_complete_load_config "$FZF_COMPLETE_CONFIG"

: "${FZF_COMPLETE_HEIGHT:=12}"   # lines (12) or percent (40%) — non-tmux only
: "${FZF_COMPLETE_LAYOUT:=reverse}"
: "${FZF_COMPLETE_BORDER:=0}"
: "${FZF_COMPLETE_TMUX:=0}"
: "${FZF_COMPLETE_TMUX_OPTS:=-p 80%,60%}"
: "${FZF_COMPLETE_SHOW_HIDDEN:=1}"
: "${FZF_COMPLETE_COLOR:=1}"
: "${FZF_COMPLETE_DIRS_FIRST:=0}"
: "${FZF_COMPLETE_SHOW_SIZE:=0}"
: "${FZF_COMPLETE_FILTER:=}"
: "${FZF_COMPLETE_PREVIEW:=0}"
: "${FZF_COMPLETE_PREVIEW_FILE:=}"
: "${FZF_COMPLETE_PREVIEW_DIR:=}"
: "${FZF_COMPLETE_PREVIEW_BINARY:=}"
# alt-h was historically hidden; default is now preview toggle. Hidden uses alt-.
: "${FZF_COMPLETE_BIND_TOGGLE_HIDDEN:=alt-.}"
: "${FZF_COMPLETE_BIND_SELECT_ALL:=alt-a}"
: "${FZF_COMPLETE_BIND_DESELECT_ALL:=alt-A}"
: "${FZF_COMPLETE_NAVIGATION:=0}"
: "${FZF_COMPLETE_BIND_DESCEND:=right}"
: "${FZF_COMPLETE_BIND_ASCEND:=left}"
: "${FZF_COMPLETE_HELP:=}"
: "${FZF_COMPLETE_PATH_WIDTH:=auto}"
: "${FZF_COMPLETE_PATH_MARGIN:=24}"
: "${FZF_COMPLETE_PATH_TILDE:=1}"
: "${FZF_COMPLETE_SHOW_TITLE:=1}"
: "${FZF_COMPLETE_SHOW_FULL_PATH:=0}"
: "${FZF_COMPLETE_INSERT_FULL_PATH:=0}"
: "${FZF_COMPLETE_MAXDEPTH:=1}"
: "${FZF_COMPLETE_FIND_TYPE:=fdl}"
: "${FZF_COMPLETE_USE_FD:=auto}"
: "${FZF_COMPLETE_SOURCE:=}"
# --- subdirectory scan + runtime toggles ---
# SCAN_SUBDIRS=1 (or alt-d) uses SUBDIRS_DEPTH instead of maxdepth 1.
: "${FZF_COMPLETE_SCAN_SUBDIRS:=0}"
: "${FZF_COMPLETE_SUBDIRS_DEPTH:=5}"
: "${FZF_COMPLETE_BIND_TOGGLE_SUBDIRS:=alt-d}"
: "${FZF_COMPLETE_BIND_TOGGLE_PREVIEW:=alt-h}"
: "${FZF_COMPLETE_BIND_TOGGLE_SIZE:=alt-z}"
: "${FZF_COMPLETE_BIND_TOGGLE_FULLSCREEN:=alt-f}"
: "${FZF_COMPLETE_BIND_TOGGLE_NAV:=alt-n}"
: "${FZF_COMPLETE_FULLSCREEN:=0}"

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

_fzf_complete_expand()
{
    local input=$1
    if [[ $input == *\$\(* || $input == *\`* ]]; then
        printf '%s' "$input"
        return
    fi
    if [[ $input == '~/'* ]]; then
        input="${HOME}/${input#\~/}"
    elif [[ $input == '~' ]]; then
        input=$HOME
    fi
    eval "printf '%s' \"$input\"" 2>/dev/null || printf '%s' "$input"
}


# Shorten a directory for the fzf prompt: $HOME → ~, deep paths → ~/…/last/two
_fzf_complete_short_path()
{
    # Fit path into a maximum width.  Keep the *end* (cwd and parents near it);
    # drop the middle.  Leading ~ or / is preserved when possible.
    #
    #   FZF_COMPLETE_PATH_WIDTH=auto   $COLUMNS - FZF_COMPLETE_PATH_MARGIN (default)
    #   FZF_COMPLETE_PATH_WIDTH=50     fixed max characters
    local p=$1
    local max=${FZF_COMPLETE_PATH_WIDTH:-auto}
    local margin=${FZF_COMPLETE_PATH_MARGIN:-24}

    [[ -z $p ]] && { printf '.' ; return; }

    if [[ $max == auto ]]; then
        max=$(( ${COLUMNS:-80} - margin ))
        (( max < 16 )) && max=16
    fi
    [[ $max =~ ^[0-9]+$ ]] || max=50

    if [[ ${FZF_COMPLETE_PATH_TILDE:-1} == 1 ]] && [[ $p == "$HOME" || $p == "$HOME"/* ]]; then
        p="~${p#"$HOME"}"
    fi

    if (( ${#p} <= max )); then
        printf '%s' "$p"
        return
    fi

    local ellipsis='…'
    # Prefix to keep: "~" or "" (absolute paths keep leading slash via tail)
    local prefix=''
    local body=$p
    if [[ $p == '~'* ]]; then
        prefix='~'
        body=${p:1}
    fi

    # Budget for the body after prefix + ellipsis
    local budget=$(( max - ${#prefix} - ${#ellipsis} ))
    (( budget < 4 )) && budget=4

    # Prefer keeping the suffix (end of path) almost entirely.
    # Only leave a tiny head (first component) when it still helps orientation.
    local tail=''
    local rest=$body
    local part

    # Grow tail from the end, component by component
    while [[ -n $rest ]]; do
        if [[ $rest == */* ]]; then
            part=${rest##*/}
            candidate="/$part$tail"
            if (( ${#candidate} <= budget )); then
                tail=$candidate
                rest=${rest%/*}
            else
                break
            fi
        else
            # single remaining component
            candidate="/$rest$tail"
            if (( ${#candidate} <= budget )); then
                tail=$candidate
                rest=''
            fi
            break
        fi
    done

    if [[ -z $tail ]]; then
        # Path has one huge component — keep the end by character
        printf '%s%s%s' "$prefix" "$ellipsis" "${p: -budget}"
        return
    fi

    # Optional tiny head: first component of what remains, if space allows
    local head=''
    if [[ -n $rest ]]; then
        local first=${rest%%/*}
        if [[ -n $first && $(( ${#tail} + ${#first} + 1 )) -le $budget ]]; then
            head="/$first"
            # only if we still dropped something in the middle
            local dropped=${rest#"$first"}
            dropped=${dropped#/}
            if [[ -z $dropped ]]; then
                head=''
            fi
        fi
    fi

    # Avoid double slash when body was absolute
    if [[ $prefix != '~' && $p == /* ]]; then
        # absolute: show /…/tail or /head/…/tail
        if [[ -n $head ]]; then
            printf '/%s%s%s' "${head#/}" "$ellipsis" "$tail"
        else
            printf '/%s%s' "$ellipsis" "$tail"
        fi
    else
        # ~ relative or other
        if [[ -n $head ]]; then
            printf '%s%s%s%s' "$prefix" "$head" "$ellipsis" "$tail"
        else
            printf '%s%s%s' "$prefix" "$ellipsis" "$tail"
        fi
    fi
}

_fzf_complete_agefmt()
{
    local now; now=$(date +%s)
    awk -v now="$now" '{
        age = now - int($1)
        if      (age < 60)       printf "%4ds\n", age
        else if (age < 3600)    printf "%4dm\n", int(age/60)
        else if (age < 86400)   printf "%4dh\n", int(age/3600)
        else if (age < 2592000) printf "%4dd\n", int(age/86400)
        else if (age < 31536000)printf "%4dM\n", int(age/2592000)
        else                    printf "%4dY\n", int(age/31536000)
    }'
}

_fzf_complete_fmt_size()
{
    awk '{
        n = $1 + 0
        if      (n < 1024)       printf "%5dB\n", n
        else if (n < 1048576)    printf "%5dK\n", int(n/1024)
        else if (n < 1073741824) printf "%5.1fM\n", n/1048576
        else                     printf "%5.1fG\n", n/1073741824
    }'
}

# Sort: optional dirs-first, then mtime descending.
# Input/output: mtime size kind path
_fzf_complete_sort()
{
    if [[ ${FZF_COMPLETE_DIRS_FIRST:-0} == 1 ]]; then
        awk -F '\t' '{
            pri = ($3 == "d") ? 0 : 1
            printf "%d\t%s\t%s\t%s\t%s\n", pri, $1, $2, $3, $4
        }' | sort -k1,1n -k2,2rn | cut -f2-
    else
        sort -t $'\t' -k1,1rn
    fi
}

# Filter by path (field 4). Filter command reads paths on stdin.
_fzf_complete_apply_filter()
{
    local filter=${FZF_COMPLETE_FILTER:-}
    if [[ -z $filter ]]; then
        cat
        return
    fi
    local tmp_in tmp_ok
    tmp_in=$(mktemp)
    tmp_ok=$(mktemp)
    cat > "$tmp_in"
    cut -f4 "$tmp_in" | eval "$filter" > "$tmp_ok" 2>/dev/null || true
    awk -F '\t' 'NR==FNR { ok[$0]=1; next } ($4 in ok)' "$tmp_ok" "$tmp_in"
    rm -f -- "$tmp_in" "$tmp_ok"
}

# Preview shell command.  $1 = fzf field index of the path column.
_fzf_complete_preview_cmd()
{
    local path_idx=$1
    local file_cmd dir_cmd bin_cmd
    local ph="{$path_idx}"

    file_cmd=${FZF_COMPLETE_PREVIEW_FILE:-}
    dir_cmd=${FZF_COMPLETE_PREVIEW_DIR:-}
    bin_cmd=${FZF_COMPLETE_PREVIEW_BINARY:-}

    if [[ -z $file_cmd ]]; then
        if command -v bat >/dev/null 2>&1; then
            file_cmd="bat --style=plain --color=always --line-range=:200 -- $ph"
        else
            file_cmd="head -n 200 -- $ph"
        fi
    else
        # Replace {} with the path field placeholder if the user used {}
        file_cmd=${file_cmd//\{\}/$ph}
    fi
    if [[ -z $dir_cmd ]]; then
        if command -v tree >/dev/null 2>&1; then
            dir_cmd="tree -L 2 -a -C -- $ph"
        else
            dir_cmd="ls -la -- $ph"
        fi
    else
        dir_cmd=${dir_cmd//\{\}/$ph}
    fi
    if [[ -z $bin_cmd ]]; then
        bin_cmd="file -- $ph; stat -- $ph"
    else
        bin_cmd=${bin_cmd//\{\}/$ph}
    fi

    printf 'if [ -d %s ]; then %s; elif file --mime %s 2>/dev/null | grep -q charset=binary; then %s; else %s; fi' \
        "$ph" "$dir_cmd" "$ph" "$bin_cmd" "$file_cmd"
}


# Build a find type predicate from FZF_COMPLETE_FIND_TYPE.
# Letters: f=file, d=directory, l=symlink.  Default: fdl
# Examples:  f  |  d  |  fd  |  fdl
_fzf_complete_find_type_expr()
{
    # Emit tokens without shell backslashes — callers expand unquoted so
    # find receives literal ( ) as arguments (same as writing \( \) in a script).
    local spec=${FZF_COMPLETE_FIND_TYPE:-fdl}
    local parts=()
    [[ $spec == *f* ]] && parts+=('-type f')
    [[ $spec == *d* ]] && parts+=('-type d')
    [[ $spec == *l* ]] && parts+=('-type l')
    if (( ${#parts[@]} == 0 )); then
        printf '%s' '( -type f -o -type d -o -type l )'
        return
    fi
    if (( ${#parts[@]} == 1 )); then
        printf '%s' "${parts[0]}"
        return
    fi
    local out='( '
    local i
    for i in "${!parts[@]}"; do
        (( i > 0 )) && out+=' -o '
        out+="${parts[i]}"
    done
    out+=' )'
    printf '%s' "$out"
}

# ---------------------------------------------------------------------------
# Discovery — always emits: mtime size kind path
# ---------------------------------------------------------------------------


# Prefer fd when USE_FD=auto|1 and fd is installed.
_fzf_complete_have_fd()
{
    local mode=${FZF_COMPLETE_USE_FD:-auto}
    case $mode in
        0|no|false|off) return 1 ;;
        1|yes|true|on) command -v fd >/dev/null 2>&1 ;;
        *) command -v fd >/dev/null 2>&1 ;;
    esac
}

# fd type flags from FIND_TYPE letters
_fzf_complete_fd_type_args()
{
    local spec=${FZF_COMPLETE_FIND_TYPE:-fdl}
    local args=()
    [[ $spec == *f* ]] && args+=(-t f)
    [[ $spec == *d* ]] && args+=(-t d)
    [[ $spec == *l* ]] && args+=(-t l)
    if (( ${#args[@]} == 0 )); then
        args=(-t f -t d -t l)
    fi
    printf '%s\n' "${args[@]}"
}

# Effective maxdepth: SCAN_SUBDIRS=1 → SUBDIRS_DEPTH; else MAXDEPTH (default 1).
_fzf_complete_effective_maxdepth()
{
    if [[ ${FZF_COMPLETE_SCAN_SUBDIRS:-0} == 1 ]]; then
        printf '%s' "${FZF_COMPLETE_SUBDIRS_DEPTH:-5}"
    else
        printf '%s' "${FZF_COMPLETE_MAXDEPTH:-1}"
    fi
}

# List directory entries as mtime size kind path records under $1.
# Uses fd when available, else GNU find. Applies maxdepth and FIND_TYPE.
_fzf_complete_discover()
{
    local dir=$1
    local maxdepth
    maxdepth=$(_fzf_complete_effective_maxdepth)
    local show_hidden=${FZF_COMPLETE_SHOW_HIDDEN:-1}

    if _fzf_complete_have_fd; then
        local -a fd_cmd=(fd --base-directory "$dir" --absolute-path --color never)
        fd_cmd+=(--max-depth "$maxdepth")
        # fd hides dotfiles by default; -H includes them
        [[ $show_hidden == 1 ]] && fd_cmd+=(-H)
        local -a targs
        mapfile -t targs < <(_fzf_complete_fd_type_args)
        fd_cmd+=("${targs[@]}")
        # Exclude the root itself; print NUL paths, then batch-stat via find
        "${fd_cmd[@]}" -0 2>/dev/null |
            find -files0-from - -maxdepth 0 \
                -printf '%T@\t%s\t%y\t%p\n' 2>/dev/null |
            awk -F '\t' -v dir="$dir" '
            {
                mtime = int($1); size = $2; kind = $3; path = $4
                sub(/^\.\//, "", path)
                if (path == "." || path == "") next
                if (path == dir) next
                print mtime "\t" size "\t" kind "\t" path
            }'
    else
        local type_expr
        type_expr=$(_fzf_complete_find_type_expr)
        # shellcheck disable=SC2086
        find "$dir" -maxdepth "$maxdepth" \
            $type_expr \
            -printf '%T@\t%s\t%y\t%p\n' 2>/dev/null |
        awk -F '\t' -v dir="$dir" '
        {
            mtime = int($1); size = $2; kind = $3; path = $4
            sub(/^\.\//, "", path)
            if (path == "." || path == "") next
            if (path == dir) next
            print mtime "\t" size "\t" kind "\t" path
        }'
    fi
}

_fzf_complete_glob()
{
    local pattern=$1
    local -a matches
    mapfile -t matches < <(compgen -G "$pattern" 2>/dev/null || true)
    (( ${#matches[@]} == 0 )) && return 0
    printf '%s\0' "${matches[@]}" |
        find -files0-from - -maxdepth 0 \
            \( -type f -o -type d -o -type l \) \
            -printf '%T@\t%s\t%y\t%p\n' 2>/dev/null |
        awk -F '\t' '{ print int($1) "\t" $2 "\t" $3 "\t" $4 }'
}

_fzf_complete_prefix()
{
    local dir=$1
    local prefix=$2
    local show_hidden=${FZF_COMPLETE_SHOW_HIDDEN:-1}

    _fzf_complete_discover "$dir" |
    awk -F '\t' -v p="$prefix" -v show_hidden="$show_hidden" '
    {
        mtime = $1; size = $2; kind = $3; path = $4
        base = path; sub(/^.*\//, "", base)
        if (show_hidden == "0" && substr(base, 1, 1) == "." && substr(p, 1, 1) != ".")
            next
        if (index(base, p) == 1)
            print mtime "\t" size "\t" kind "\t" path
    }'
}

_fzf_complete_list_dir()
{
    local dir=$1
    local show_hidden=${2:-1}
    # list_dir used by navigation — respect show_hidden for this call only
    local prev=${FZF_COMPLETE_SHOW_HIDDEN-}
    FZF_COMPLETE_SHOW_HIDDEN=$show_hidden
    _fzf_complete_discover "$dir" |
    awk -F '\t' -v show_hidden="$show_hidden" '
    {
        mtime = $1; size = $2; kind = $3; path = $4
        base = path; sub(/^.*\//, "", base)
        if (show_hidden == "0" && substr(base, 1, 1) == ".") next
        print mtime "\t" size "\t" kind "\t" path
    }'
    if [[ -n ${prev+x} ]]; then
        FZF_COMPLETE_SHOW_HIDDEN=$prev
    else
        unset FZF_COMPLETE_SHOW_HIDDEN
    fi
}

# ---------------------------------------------------------------------------
# Display rows for fzf
# ---------------------------------------------------------------------------

# stdin/file of records → stdout display rows
# Always: age size name fullpath (path field = 4); with-nth hides size when off.
_fzf_complete_relpath()
{
    # Print path relative to root (no trailing slash on root match).
    # If path is not under root, print basename only.
    local path=$1 root=$2
    if [[ ${FZF_COMPLETE_SHOW_FULL_PATH:-0} == 1 ]]; then
        printf '%s' "$path"
        return
    fi
    if [[ $root == / ]]; then
        if [[ $path == / ]]; then
            printf '.'
        else
            printf '%s' "${path#/}"
        fi
        return
    fi
    root=${root%/}
    if [[ -n $root && $path == "$root"/* ]]; then
        printf '%s' "${path#"$root"/}"
    elif [[ -n $root && $path == "$root" ]]; then
        printf '.'
    else
        printf '%s' "${path##*/}"
    fi
}

_fzf_complete_display_names()
{
    # Visible names relative to listing root (or full path if SHOW_FULL_PATH=1).
    # Colour with lscolors from inside $root so ANSI applies to the relative name
    # only — never strip colour codes from an absolute path.
    local entries=$1
    local root=${2:-.}
    local full=${FZF_COMPLETE_SHOW_FULL_PATH:-0}
    local tmp_rel tmp_kind tmp_out
    root=$(cd -- "$root" 2>/dev/null && pwd -P || printf '%s' "$root")

    tmp_rel=$(mktemp)
    tmp_kind=$(mktemp)
    tmp_out=$(mktemp)

    awk -F '\t' -v root="$root" -v full="$full" -v relf="$tmp_rel" -v kindf="$tmp_kind" '
    function rel(path,    r, pre) {
        if (full == "1") return path
        r = root
        # Filesystem root: strip the leading slash only
        if (r == "/") {
            if (path == "/") return "."
            if (substr(path, 1, 1) == "/") return substr(path, 2)
            return path
        }
        if (r != "" && index(path, r "/") == 1)
            return substr(path, length(r) + 2)
        if (r != "" && path == r) return "."
        pre = path
        sub(/^.*\//, "", pre)
        return pre
    }
    {
        print rel($4) > relf
        print $3 > kindf
    }' "$entries"

    if [[ ${FZF_COMPLETE_COLOR:-1} == 1 ]] && command -v lscolors >/dev/null 2>&1; then
        if [[ $full == 1 ]]; then
            cut -f4 "$entries" | lscolors > "$tmp_out" 2>/dev/null || cut -f4 "$entries" > "$tmp_out"
        else
            if [[ -d $root ]]; then
                (cd -- "$root" && lscolors < "$tmp_rel") > "$tmp_out" 2>/dev/null || cp "$tmp_rel" "$tmp_out"
            else
                cp "$tmp_rel" "$tmp_out"
            fi
        fi
        paste "$tmp_out" "$tmp_kind" | while IFS=$'\t' read -r colored kind; do
            if [[ $kind == d && $colored != */ && $colored != . ]]; then
                printf '%s/\n' "$colored"
            else
                printf '%s\n' "$colored"
            fi
        done
    elif [[ ${FZF_COMPLETE_COLOR:-1} == 1 ]]; then
        # No lscolors: basic type colours so COLOR=1 is never a no-op
        paste "$tmp_rel" "$tmp_kind" | while IFS=$'\t' read -r name kind; do
            [[ $kind == d && $name != */ && $name != . ]] && name="${name}/"
            case $kind in
                d) printf '\e[1;34m%s\e[0m\n' "$name" ;;
                l) printf '\e[1;36m%s\e[0m\n' "$name" ;;
                *) printf '%s\n' "$name" ;;
            esac
        done
    else
        paste "$tmp_rel" "$tmp_kind" | while IFS=$'\t' read -r name kind; do
            if [[ $kind == d && $name != */ && $name != . ]]; then
                printf '%s/\n' "$name"
            else
                printf '%s\n' "$name"
            fi
        done
    fi

    rm -f -- "$tmp_rel" "$tmp_kind" "$tmp_out"
}


_fzf_complete_display()
{
    # Always emit 4 columns so change-with-nth can show/hide size at runtime:
    #   age  size  name  fullpath
    # with-nth=1,2,3 (size on) or 1,3 (size off); accept-nth always 4.
    local entries=$1
    local root=${2:-.}

    root=$(cd -- "$root" 2>/dev/null && pwd -P || printf '%s' "$root")

    paste \
        <(cut -f1 "$entries" | _fzf_complete_agefmt) \
        <(cut -f2 "$entries" | _fzf_complete_fmt_size) \
        <(_fzf_complete_display_names "$entries" "$root") \
        <(cut -f4 "$entries")
}

# Path field index in the display row (1-based for fzf {n}) — always last
_fzf_complete_path_field()
{
    printf '%s' 4
}


# Format a path for insertion into the command line.
# Default: relative to $PWD when under $PWD; absolute otherwise.
# INSERT_FULL_PATH=1 → always absolute.
_fzf_complete_format_insert()
{
    # Print path text for the command line (no surrounding quotes, no trailing space).
    # Directories keep a trailing /. Relative to $PWD unless INSERT_FULL_PATH=1.
    # Usage: _fzf_complete_format_insert ABS_PATH → writes path; exit 0 if dir, 1 if not.
    local path=$1
    local cwd rel

    path=${path#"${path%%[![:space:]]*}"}
    path=${path%"${path##*[![:space:]]}"}
    path=${path%/}
    [[ -n $path ]] || { printf '.' ; return 0; }

    if [[ ${FZF_COMPLETE_INSERT_FULL_PATH:-0} == 1 ]]; then
        rel=$path
    else
        cwd=$(pwd -P 2>/dev/null || pwd)
        cwd=${cwd%/}
        if [[ $path == "$cwd" ]]; then
            rel='.'
        elif [[ $path == "$cwd"/* ]]; then
            rel=${path#"$cwd"/}
            [[ -n $rel ]] || rel='.'
        else
            rel=$path
        fi
    fi

    if [[ -d $path ]]; then
        [[ $rel == */ ]] || rel="${rel}/"
    fi
    printf '%s' "$rel"
    return 0
}


# ---------------------------------------------------------------------------
# Main widget
# ---------------------------------------------------------------------------

fzf_complete_path()
{
    local before after word start expanded
    local tmp entries selected replacement
    local dir prefix
    local show_hidden=${FZF_COMPLETE_SHOW_HIDDEN:-1}
    local nav_root=""
    local path_field
    path_field=$(_fzf_complete_path_field)

    before=${READLINE_LINE:0:READLINE_POINT}
    after=${READLINE_LINE:READLINE_POINT}
    word=${before##*[[:space:]]}
    start=$(( READLINE_POINT - ${#word} ))
    expanded=$(_fzf_complete_expand "$word")

    tmp=$(mktemp -d) || return
    trap 'rm -rf -- "$tmp"' EXIT
    entries=$tmp/entries

    # ----- build initial candidate list -----
    if [[ -n ${FZF_COMPLETE_SOURCE:-} ]]; then
        # Custom source fully replaces filesystem discovery.
        # Must print: mtime<TAB>size<TAB>kind<TAB>path
        eval "${FZF_COMPLETE_SOURCE}" > "$entries.raw" 2>/dev/null || true
    elif [[ $word == *[\*\?\[]* ]]; then
        _fzf_complete_glob "$expanded" > "$entries.raw"
    else
        dir=${expanded%/*}
        prefix=${expanded##*/}
        if [[ $dir == "$expanded" ]]; then
            dir=.
        fi
        if [[ $expanded == /* && $dir == "" ]]; then
            dir=/
        fi
        nav_root=$dir
        nav_root=$(cd -- "$nav_root" 2>/dev/null && pwd -P || printf '%s' "$nav_root")
        _fzf_complete_prefix "$dir" "$prefix" > "$entries.raw"
    fi

    _fzf_complete_apply_filter < "$entries.raw" | _fzf_complete_sort > "$entries"
    rm -f -- "$entries.raw"

    # ----- reload helper (hidden / subdirs / size / nav / navigation) -----
    # Writes new display rows to stdout for fzf reload.
    local reload_sh=$tmp/reload.sh
    local subdirs_depth=${FZF_COMPLETE_SUBDIRS_DEPTH:-5}
    local initial_scan=${FZF_COMPLETE_SCAN_SUBDIRS:-0}
    local initial_maxdepth
    if [[ $initial_scan == 1 ]]; then
        initial_maxdepth=$subdirs_depth
    else
        initial_maxdepth=${FZF_COMPLETE_MAXDEPTH:-1}
    fi
    cat > "$reload_sh" << RELOAD
#!/usr/bin/env bash
set +e
TMP="$tmp"
ENTRIES="\$TMP/entries"
STATE="\$TMP/state"
ACTION="\${1:-}"
ARG="\${2:-}"

# Defaults from parent
SHOW_SIZE="${FZF_COMPLETE_SHOW_SIZE:-0}"
COLOR="${FZF_COMPLETE_COLOR:-1}"
DIRS_FIRST="${FZF_COMPLETE_DIRS_FIRST:-0}"
SOURCE=$(printf '%q' "${FZF_COMPLETE_SOURCE:-}")
FILTER=$(printf '%q' "${FZF_COMPLETE_FILTER:-}")
SUBDIRS_DEPTH="${subdirs_depth}"
DEFAULT_MAXDEPTH="${FZF_COMPLETE_MAXDEPTH:-1}"

# Load state
ROOT="."
HIDDEN="${FZF_COMPLETE_SHOW_HIDDEN:-1}"
SCAN_SUBDIRS="${initial_scan}"
MAXDEPTH="${initial_maxdepth}"
NAV="${FZF_COMPLETE_NAVIGATION:-0}"
[[ -f \$STATE ]] && . "\$STATE"

case "\$ACTION" in
  toggle-hidden)
    if [[ \$HIDDEN == 1 ]]; then HIDDEN=0; else HIDDEN=1; fi
    ;;
  toggle-subdirs)
    if [[ \$SCAN_SUBDIRS == 1 ]]; then
      SCAN_SUBDIRS=0
      MAXDEPTH=\$DEFAULT_MAXDEPTH
      (( MAXDEPTH < 1 )) && MAXDEPTH=1
    else
      SCAN_SUBDIRS=1
      MAXDEPTH=\$SUBDIRS_DEPTH
    fi
    ;;
  toggle-size)
    if [[ \$SHOW_SIZE == 1 ]]; then SHOW_SIZE=0; else SHOW_SIZE=1; fi
    printf 'ROOT=%q\nHIDDEN=%q\nSCAN_SUBDIRS=%q\nMAXDEPTH=%q\nSHOW_SIZE=%q\nNAV=%q\n' \\
      "\$ROOT" "\$HIDDEN" "\$SCAN_SUBDIRS" "\$MAXDEPTH" "\$SHOW_SIZE" "\$NAV" > "\$STATE"
    exit 0
    ;;
  toggle-nav)
    if [[ \$NAV == 1 ]]; then NAV=0; else NAV=1; fi
    # No rescan needed; just persist state for left/right guards
    printf 'ROOT=%q\nHIDDEN=%q\nSCAN_SUBDIRS=%q\nMAXDEPTH=%q\nSHOW_SIZE=%q\nNAV=%q\n' \\
      "\$ROOT" "\$HIDDEN" "\$SCAN_SUBDIRS" "\$MAXDEPTH" "\$SHOW_SIZE" "\$NAV" > "\$STATE"
    exit 0
    ;;
  descend)
    # Only navigate when NAV is enabled
    if [[ \$NAV == 1 ]]; then
      if [[ -f \$TMP/sel ]]; then
        ARG=\$(cat "\$TMP/sel")
      fi
      ARG=\${ARG%/}
      if [[ -n \$ARG && -d \$ARG ]]; then
        ROOT=\$ARG
      fi
    fi
    ;;
  ascend)
    if [[ \$NAV == 1 ]]; then
      if [[ \$ROOT == . ]]; then
        ROOT=\$(pwd -P)/..
      else
        ROOT=\$(dirname -- "\$ROOT")
      fi
      ROOT=\$(cd -- "\$ROOT" 2>/dev/null && pwd -P || echo "\$ROOT")
      [[ -z \$ROOT ]] && ROOT=/
    fi
    ;;
esac

ROOT=\$(cd -- "\$ROOT" 2>/dev/null && pwd -P || printf '%s' "\$ROOT")
printf 'ROOT=%q\nHIDDEN=%q\nSCAN_SUBDIRS=%q\nMAXDEPTH=%q\nSHOW_SIZE=%q\nNAV=%q\n' \\
  "\$ROOT" "\$HIDDEN" "\$SCAN_SUBDIRS" "\$MAXDEPTH" "\$SHOW_SIZE" "\$NAV" > "\$STATE"

# Path title after the query (optional)
if [[ "${FZF_COMPLETE_SHOW_TITLE:-1}" != 1 ]]; then
  printf '' > "\$TMP/prompt"
else
  root="\$ROOT"
  if [[ "${FZF_COMPLETE_PATH_TILDE:-1}" == 1 ]] && [[ \$root == "\$HOME" || \$root == "\$HOME"/* ]]; then
    root="~\${root#"\$HOME"}"
  fi
  max="${FZF_COMPLETE_PATH_WIDTH:-auto}"
  margin="${FZF_COMPLETE_PATH_MARGIN:-24}"
  if [[ \$max == auto ]]; then
    max=\$(( \${COLUMNS:-80} - margin ))
    (( max < 16 )) && max=16
  fi
  [[ \$max =~ ^[0-9]+$ ]] || max=50
  if (( \${#root} > max )); then
    ell='…'
    pref=''
    body=\$root
    if [[ \$root == '~'* ]]; then
      pref='~'
      body=\${root:1}
    fi
    budget=\$(( max - \${#pref} - \${#ell} ))
    (( budget < 4 )) && budget=4
    printf '%s%s%s' "\$pref" "\$ell" "\${body: -budget}" > "\$TMP/prompt"
  else
    printf '%s' "\$root" > "\$TMP/prompt"
  fi
fi

# Discover
{
  if [[ -n \$SOURCE && \$SOURCE != "''" ]]; then
    eval \$SOURCE
  else
    maxdepth="\$MAXDEPTH"
    typespec="${FZF_COMPLETE_FIND_TYPE:-fdl}"
    use_fd="${FZF_COMPLETE_USE_FD:-auto}"
    have_fd=0
    case "\$use_fd" in
      0|no|false|off) ;;
      *) command -v fd >/dev/null 2>&1 && have_fd=1 ;;
    esac
    if [[ \$have_fd == 1 ]]; then
      fd_args=(fd --base-directory "\$ROOT" --absolute-path --color never --max-depth "\$maxdepth")
      [[ \$HIDDEN == 1 ]] && fd_args+=(-H)
      [[ \$typespec == *f* ]] && fd_args+=(-t f)
      [[ \$typespec == *d* ]] && fd_args+=(-t d)
      [[ \$typespec == *l* ]] && fd_args+=(-t l)
      [[ \$typespec != *f* && \$typespec != *d* && \$typespec != *l* ]] && fd_args+=(-t f -t d -t l)
      "\${fd_args[@]}" -0 2>/dev/null |
        find -files0-from - -maxdepth 0 -printf '%T@\\t%s\\t%y\\t%p\\n' 2>/dev/null
    else
      type_expr='( -type f -o -type d -o -type l )'
      case "\$typespec" in
        f) type_expr='-type f' ;;
        d) type_expr='-type d' ;;
        l) type_expr='-type l' ;;
        fd|df) type_expr='( -type f -o -type d )' ;;
        fl|lf) type_expr='( -type f -o -type l )' ;;
        dl|ld) type_expr='( -type d -o -type l )' ;;
      esac
      # shellcheck disable=SC2086
      find "\$ROOT" -maxdepth "\$maxdepth" \$type_expr \
        -printf '%T@\\t%s\\t%y\\t%p\\n' 2>/dev/null
    fi |
    awk -F '\\t' -v hidden="\$HIDDEN" -v root="\$ROOT" '
    {
      mtime=int(\$1); size=\$2; kind=\$3; path=\$4
      sub(/^\\.\\//, "", path)
      if (path == "." || path == "") next
      if (path == root) next
      base = path; sub(/^.*\\//, "", base)
      if (hidden == "0" && substr(base,1,1) == ".") next
      print mtime "\\t" size "\\t" kind "\\t" path
    }'
  fi
} > "\$ENTRIES.raw"

# Filter
if [[ -n \$FILTER && \$FILTER != "''" ]]; then
  cut -f4 "\$ENTRIES.raw" | eval \$FILTER > "\$TMP/ok" 2>/dev/null || true
  awk -F '\\t' 'NR==FNR{ok[\$0]=1;next} (\$4 in ok)' "\$TMP/ok" "\$ENTRIES.raw" > "\$ENTRIES.filt"
  mv "\$ENTRIES.filt" "\$ENTRIES.raw"
fi

# Sort
if [[ \$DIRS_FIRST == 1 ]]; then
  awk -F '\\t' '{ pri=(\$3=="d")?0:1; printf "%d\\t%s\\t%s\\t%s\\t%s\\n", pri,\$1,\$2,\$3,\$4 }' "\$ENTRIES.raw" \\
    | sort -k1,1n -k2,2rn | cut -f2- > "\$ENTRIES"
else
  sort -t \$'\\t' -k1,1rn "\$ENTRIES.raw" > "\$ENTRIES"
fi
rm -f "\$ENTRIES.raw"

# Display
now=\$(date +%s)
agefmt() { awk -v now="\$now" '{
  age=now-int(\$1)
  if(age<60) printf "%4ds\\n",age
  else if(age<3600) printf "%4dm\\n",int(age/60)
  else if(age<86400) printf "%4dh\\n",int(age/3600)
  else if(age<2592000) printf "%4dd\\n",int(age/86400)
  else if(age<31536000) printf "%4dM\\n",int(age/2592000)
  else printf "%4dY\\n",int(age/31536000)
}'; }
fmtsize() { awk '{
  n=\$1+0
  if(n<1024) printf "%5dB\\n",n
  else if(n<1048576) printf "%5dK\\n",int(n/1024)
  else if(n<1073741824) printf "%5.1fM\\n",n/1048576
  else printf "%5.1fG\\n",n/1073741824
}'; }

# Visible names relative to ROOT; colour via lscolors from ROOT
names() {
  local full="${FZF_COMPLETE_SHOW_FULL_PATH:-0}"
  local tmp_rel tmp_kind tmp_out
  tmp_rel=\$(mktemp)
  tmp_kind=\$(mktemp)
  tmp_out=\$(mktemp)
  awk -F '\\t' -v root="\$ROOT" -v full="\$full" -v relf="\$tmp_rel" -v kindf="\$tmp_kind" '
  function rel(path,    r, pre) {
        if (full == "1") return path
        r = root
        # Filesystem root: strip the leading slash only
        if (r == "/") {
            if (path == "/") return "."
            if (substr(path, 1, 1) == "/") return substr(path, 2)
            return path
        }
        if (r != "" && index(path, r "/") == 1)
            return substr(path, length(r) + 2)
        if (r != "" && path == r) return "."
        pre = path
        sub(/^.*\//, "", pre)
        return pre
    }
  {
    print rel(\$4) > relf
    print \$3 > kindf
  }' "\$ENTRIES"
  if [[ \$COLOR == 1 ]] && command -v lscolors >/dev/null 2>&1; then
    if [[ \$full == 1 ]]; then
      cut -f4 "\$ENTRIES" | lscolors > "\$tmp_out" 2>/dev/null || cut -f4 "\$ENTRIES" > "\$tmp_out"
    else
      (cd -- "\$ROOT" && lscolors < "\$tmp_rel") > "\$tmp_out" 2>/dev/null || cp "\$tmp_rel" "\$tmp_out"
    fi
    paste "\$tmp_out" "\$tmp_kind" | while IFS=\$'\t' read -r colored kind; do
      if [[ \$kind == d && \$colored != */ && \$colored != . ]]; then
        printf '%s/\n' "\$colored"
      else
        printf '%s\n' "\$colored"
      fi
    done
  else
    paste "\$tmp_rel" "\$tmp_kind" | while IFS=\$'\t' read -r name kind; do
      if [[ \$kind == d && \$name != */ && \$name != . ]]; then
        printf '%s/\n' "\$name"
      else
        printf '%s\n' "\$name"
      fi
    done
  fi
  rm -f -- "\$tmp_rel" "\$tmp_kind" "\$tmp_out"
}

# Always 4 columns (age size name path) so change-with-nth can hide size.
paste <(cut -f1 "\$ENTRIES" | agefmt) <(cut -f2 "\$ENTRIES" | fmtsize) <(names) <(cut -f4 "\$ENTRIES")
RELOAD
    chmod +x "$reload_sh"

    # Initial navigation / toggle state
    printf 'ROOT=%q\nHIDDEN=%q\nSCAN_SUBDIRS=%q\nMAXDEPTH=%q\nSHOW_SIZE=%q\nNAV=%q\n' \
        "${nav_root:-.}" "$show_hidden" "$initial_scan" "$initial_maxdepth" \
        "${FZF_COMPLETE_SHOW_SIZE:-0}" "${FZF_COMPLETE_NAVIGATION:-0}" > "$tmp/state"

    # ----- fzf options -----
    local fzf_args=(--multi --ansi --delimiter=$'\t')
    # Always 4 fields; hide size via with-nth when SHOW_SIZE=0
    local with_nth
    if [[ ${FZF_COMPLETE_SHOW_SIZE:-0} == 1 ]]; then
        with_nth='1,2,3'
    else
        with_nth='1,3'
    fi
    local accept_nth=4
    fzf_args+=(--with-nth="$with_nth" --accept-nth="$accept_nth")

    # Always register a preview window so toggle-preview works (start hidden if PREVIEW=0)
    fzf_args+=(--preview "$(_fzf_complete_preview_cmd "$path_field")")
    if [[ ${FZF_COMPLETE_PREVIEW:-0} == 1 ]]; then
        fzf_args+=(--preview-window 'right:50%:wrap')
    else
        fzf_args+=(--preview-window 'right:50%:wrap:hidden')
    fi

    local binds=() header_bits=()

    # --- all fzf key bindings come from config (empty value = disabled) ---

    if [[ -n ${FZF_COMPLETE_BIND_TOGGLE_HIDDEN:-} ]]; then
        binds+=("${FZF_COMPLETE_BIND_TOGGLE_HIDDEN}:reload($reload_sh toggle-hidden)+top")
        header_bits+=("${FZF_COMPLETE_BIND_TOGGLE_HIDDEN}:hidden")
    fi

    if [[ -n ${FZF_COMPLETE_BIND_TOGGLE_SUBDIRS:-} ]]; then
        binds+=("${FZF_COMPLETE_BIND_TOGGLE_SUBDIRS}:reload($reload_sh toggle-subdirs)+top")
        header_bits+=("${FZF_COMPLETE_BIND_TOGGLE_SUBDIRS}:subdirs")
    fi

    if [[ -n ${FZF_COMPLETE_BIND_TOGGLE_PREVIEW:-} ]]; then
        binds+=("${FZF_COMPLETE_BIND_TOGGLE_PREVIEW}:toggle-preview")
        header_bits+=("${FZF_COMPLETE_BIND_TOGGLE_PREVIEW}:preview")
    fi

    if [[ -n ${FZF_COMPLETE_BIND_TOGGLE_SIZE:-} ]]; then
        # change-with-nth cycles size on/off; also persist SHOW_SIZE for reload consistency
        binds+=("${FZF_COMPLETE_BIND_TOGGLE_SIZE}:change-with-nth(1,2,3|1,3)+execute-silent($reload_sh toggle-size)")
        header_bits+=("${FZF_COMPLETE_BIND_TOGGLE_SIZE}:size")
    fi

    if [[ -n ${FZF_COMPLETE_BIND_TOGGLE_FULLSCREEN:-} ]]; then
        # fzf cannot change --height mid-session. Save query, toggle flag, print
        # a sentinel and abort so the outer loop restarts fzf with the other height
        # (HEIGHT ↔ 100%). No alt-screen fullscreen; no forced tmux popup.
        binds+=("${FZF_COMPLETE_BIND_TOGGLE_FULLSCREEN}:execute-silent(
            printf %s {q} > '$tmp/query'
            if [[ -f '$tmp/fs' ]] && grep -q 1 '$tmp/fs' 2>/dev/null; then
              echo 0 > '$tmp/fs'
            else
              echo 1 > '$tmp/fs'
            fi
            st=\${XDG_CACHE_HOME:-\$HOME/.cache}/fzf-complete/session.env
            mkdir -p \"\$(dirname \"\$st\")\"
            if grep -q 1 '$tmp/fs' 2>/dev/null; then
              echo 'export FZF_COMPLETE_FULLSCREEN=1' > \"\$st\"
            else
              echo 'export FZF_COMPLETE_FULLSCREEN=0' > \"\$st\"
            fi
        )+print(__FZF_TOGGLE_FS__)+abort")
        header_bits+=("${FZF_COMPLETE_BIND_TOGGLE_FULLSCREEN}:height")
    fi

    if [[ -n ${FZF_COMPLETE_BIND_TOGGLE_NAV:-} ]]; then
        binds+=("${FZF_COMPLETE_BIND_TOGGLE_NAV}:execute-silent($reload_sh toggle-nav)")
        header_bits+=("${FZF_COMPLETE_BIND_TOGGLE_NAV}:nav")
    fi

    if [[ -n ${FZF_COMPLETE_BIND_SELECT_ALL:-} ]]; then
        binds+=("${FZF_COMPLETE_BIND_SELECT_ALL}:select-all")
        header_bits+=("${FZF_COMPLETE_BIND_SELECT_ALL}:all")
    fi

    if [[ -n ${FZF_COMPLETE_BIND_DESELECT_ALL:-} ]]; then
        binds+=("${FZF_COMPLETE_BIND_DESELECT_ALL}:deselect-all")
        header_bits+=("${FZF_COMPLETE_BIND_DESELECT_ALL}:none")
    fi

    # Always install ascend/descend; reload no-ops when NAV=0
    local dk=${FZF_COMPLETE_BIND_DESCEND:-right}
    local ak=${FZF_COMPLETE_BIND_ASCEND:-left}
    local descend_action="execute-silent(printf %s {$path_field} > '$tmp/sel')+reload($reload_sh descend)+clear-query+first"
    local ascend_action="reload($reload_sh ascend)+clear-query+first"
    if [[ -n $dk ]]; then
        binds+=("${dk}:${descend_action}")
        header_bits+=("${dk}:descend")
    fi
    if [[ -n $ak ]]; then
        binds+=("${ak}:${ascend_action}")
        header_bits+=("${ak}:ascend")
    fi

    local b
    for b in "${binds[@]}"; do
        fzf_args+=(--bind "$b")
    done
    # Query on the left; path + pos/filtered/(total) on the right (--info=inline-right).
    # FZF_COMPLETE_SHOW_TITLE=0 still shows the counts, without the path.
    # FZF_POS / FZF_MATCH_COUNT / FZF_TOTAL_COUNT come from fzf ≥ 0.48.
    fzf_args+=(--prompt '> ')
    fzf_args+=(--separator="")
    fzf_args+=(--info=inline-right)

    local prompt_path="${nav_root:-.}"
    prompt_path=$(cd -- "$prompt_path" 2>/dev/null && pwd -P || printf '%s' "$prompt_path")
    if [[ ${FZF_COMPLETE_SHOW_TITLE:-1} == 1 ]]; then
        printf '%s' "$(_fzf_complete_short_path "$prompt_path")" > "$tmp/prompt"
    else
        printf '' > "$tmp/prompt"
    fi
    # Small helper so quoting stays simple; rewritten on each open.
    cat > "$tmp/info_cmd.sh" << EOF
#!/usr/bin/env bash
p=\$(cat -- '$tmp/prompt' 2>/dev/null)
if [[ -n \$p ]]; then
  printf '%s  %s/%s (%s)' "\$p" "\${FZF_POS:-?}" "\${FZF_MATCH_COUNT:-?}" "\${FZF_TOTAL_COUNT:-?}"
else
  printf '%s/%s (%s)' "\${FZF_POS:-?}" "\${FZF_MATCH_COUNT:-?}" "\${FZF_TOTAL_COUNT:-?}"
fi
EOF
    chmod +x "$tmp/info_cmd.sh"
    fzf_args+=(--info-command "$tmp/info_cmd.sh")

    if [[ -n ${FZF_COMPLETE_HELP:-} ]]; then
        fzf_args+=(--header "${FZF_COMPLETE_HELP}")
    fi


    # Height restart loop: alt-f aborts with sentinel; flip between HEIGHT and 100%
    # and re-open fzf with the saved query. Always uses --height (never alt-screen
    # fullscreen, never forces a tmux popup). Popup only when FZF_COMPLETE_TMUX=1.
    local _fs_env=${XDG_CACHE_HOME:-$HOME/.cache}/fzf-complete/session.env
    [[ -f $_fs_env ]] && . "$_fs_env" 2>/dev/null || true
    printf '%s' "${FZF_COMPLETE_FULLSCREEN:-0}" > "$tmp/fs"
    local saved_query=''
    selected=''
    while true; do
        local run_args=("${fzf_args[@]}")
        local fs_now=0
        [[ -f $tmp/fs ]] && fs_now=$(cat "$tmp/fs" 2>/dev/null || echo 0)
        [[ -n $saved_query ]] && run_args+=(--query="$saved_query")

        selected=$(
            if [[ ${FZF_COMPLETE_TMUX:-0} == 1 && -n ${TMUX:-} ]] && command -v fzf-tmux >/dev/null 2>&1; then
                # Popup only when the user opted in via FZF_COMPLETE_TMUX=1
                local tmux_opts=${FZF_COMPLETE_TMUX_OPTS:--p 80%,60%}
                if [[ $tmux_opts != -* ]]; then
                    tmux_opts=${tmux_opts#center,}
                    tmux_opts="-p $tmux_opts"
                fi
                # shellcheck disable=SC2086
                _fzf_complete_display "$entries" "${nav_root:-.}" | fzf-tmux ${tmux_opts} -- "${run_args[@]}"
            else
                local height_args=(--layout="${FZF_COMPLETE_LAYOUT}")
                if [[ $fs_now == 1 ]]; then
                    height_args+=(--height=100%)
                else
                    height_args+=(--height="${FZF_COMPLETE_HEIGHT}")
                fi
                [[ ${FZF_COMPLETE_BORDER} == 1 ]] && height_args+=(--border)
                _fzf_complete_display "$entries" "${nav_root:-.}" | fzf "${run_args[@]}" "${height_args[@]}"
            fi
        )
        local fzf_rc=$?

        # Sentinel from alt-f → toggle and restart, keep query
        if [[ $selected == *__FZF_TOGGLE_FS__* ]]; then
            if [[ -f $tmp/query ]]; then
                saved_query=$(cat "$tmp/query" 2>/dev/null || true)
            fi
            # Prefer live flag written by the bind; fall back to flip
            if [[ -f $tmp/fs ]]; then
                :
            else
                if [[ ${FZF_COMPLETE_FULLSCREEN:-0} == 1 ]]; then
                    echo 0 > "$tmp/fs"
                else
                    echo 1 > "$tmp/fs"
                fi
            fi
            # Sync shell env for helpers / next Ctrl-F
            if grep -q 1 "$tmp/fs" 2>/dev/null; then
                export FZF_COMPLETE_FULLSCREEN=1
            else
                export FZF_COMPLETE_FULLSCREEN=0
            fi
            # After nav, entries file is already the current listing
            if [[ -f $tmp/state ]]; then
                # shellcheck disable=SC1090
                . "$tmp/state"
                nav_root=${ROOT:-$nav_root}
            fi
            continue
        fi

        # Real abort / no selection
        if (( fzf_rc != 0 )) || [[ -z $selected ]]; then
            return
        fi
        break
    done

    # Insert rules:
    #  - dirs keep trailing / and get NO trailing space (you can keep typing)
    #  - files get a trailing space
    #  - multi-select: single space between items
    replacement=""
    local first=1 fmt quoted
    while IFS= read -r path || [[ -n $path ]]; do
        path=${path#"${path%%[![:space:]]*}"}
        path=${path%"${path##*[![:space:]]}"}
        [[ -n $path ]] || continue
        fmt=$(_fzf_complete_format_insert "$path")
        [[ -n $fmt ]] || continue
        quoted=$(printf '%q' "$fmt")
        if (( first )); then
            replacement=$quoted
            first=0
        else
            replacement+=" $quoted"
        fi
        # trailing space only after non-directories
        if [[ ! -d ${path%/} ]]; then
            replacement+=" "
        fi
    done <<< "$selected"

    READLINE_LINE="${READLINE_LINE:0:start}${replacement}${after}"
    READLINE_POINT=$(( start + ${#replacement} ))

    rm -rf -- "$tmp"
    trap - EXIT
}

# ---------------------------------------------------------------------------
# Shell helpers (callable outside fzf): toggle size / fullscreen / subdirs / nav
# ---------------------------------------------------------------------------

_fzf_complete_session_env()
{
    printf '%s' "${XDG_CACHE_HOME:-$HOME/.cache}/fzf-complete/session.env"
}

# Toggle size column for the next Ctrl-F (and print status).
fzf_complete_toggle_size()
{
    if [[ ${FZF_COMPLETE_SHOW_SIZE:-0} == 1 ]]; then
        export FZF_COMPLETE_SHOW_SIZE=0
        echo "fzf-complete: size column OFF"
    else
        export FZF_COMPLETE_SHOW_SIZE=1
        echo "fzf-complete: size column ON"
    fi
}

# Toggle fullscreen (height=100%) for the next Ctrl-F.
fzf_complete_toggle_fullscreen()
{
    local st
    st=$(_fzf_complete_session_env)
    mkdir -p "$(dirname "$st")"
    if [[ ${FZF_COMPLETE_FULLSCREEN:-0} == 1 ]]; then
        export FZF_COMPLETE_FULLSCREEN=0
        echo 'export FZF_COMPLETE_FULLSCREEN=0' > "$st"
        echo "fzf-complete: fullscreen OFF (height=${FZF_COMPLETE_HEIGHT})"
    else
        export FZF_COMPLETE_FULLSCREEN=1
        echo 'export FZF_COMPLETE_FULLSCREEN=1' > "$st"
        echo "fzf-complete: fullscreen ON (height=100%)"
    fi
}

# Toggle subdirectory scanning for the next Ctrl-F.
fzf_complete_toggle_subdirs()
{
    if [[ ${FZF_COMPLETE_SCAN_SUBDIRS:-0} == 1 ]]; then
        export FZF_COMPLETE_SCAN_SUBDIRS=0
        echo "fzf-complete: subdirectory scan OFF (maxdepth=${FZF_COMPLETE_MAXDEPTH:-1})"
    else
        export FZF_COMPLETE_SCAN_SUBDIRS=1
        echo "fzf-complete: subdirectory scan ON (depth=${FZF_COMPLETE_SUBDIRS_DEPTH:-5})"
    fi
}

# Toggle navigation (ascend/descend) for the next Ctrl-F.
fzf_complete_toggle_nav()
{
    if [[ ${FZF_COMPLETE_NAVIGATION:-0} == 1 ]]; then
        export FZF_COMPLETE_NAVIGATION=0
        echo "fzf-complete: navigation OFF"
    else
        export FZF_COMPLETE_NAVIGATION=1
        echo "fzf-complete: navigation ON (left=ascend, right=descend; toggle with ${FZF_COMPLETE_BIND_TOGGLE_NAV:-alt-n})"
    fi
}

if [[ $- == *i* ]]; then
    bind -x '"\C-f":fzf_complete_path'
fi
