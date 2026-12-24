# fcb-bookmarks.bash — bookmark file parsing helpers.
# The file has one entry per line: "name : directory" or " : directory"
# (empty name). Plain "directory" lines are still accepted.

# Parse one bookmark line. Print name and directory separated by \034.
# Return 1 for blank or malformed lines.
fcb_bookmark_parse() {
    local line=$1 name='' dir=''

    line=${line%$'\r'}
    line=${line#"${line%%[![:space:]]*}"}
    line=${line%"${line##*[![:space:]]}"}
    [[ -n $line ]] || return 1

    if [[ $line == /* ]]; then
        dir=$line
    elif [[ $line == *:* ]]; then
        name=${line%%:*}
        dir=${line#*:}
        name=${name%"${name##*[![:space:]]}"}
        name=${name#"${name%%[![:space:]]*}"}
        dir=${dir#"${dir%%[![:space:]]*}"}
        dir=${dir%"${dir##*[![:space:]]}"}
        [[ -n $dir ]] || return 1
    else
        dir=$line
    fi

    printf '%s\034%s\n' "$name" "$dir"
}

# Print name\034directory for each valid non-blank entry in FILE.
fcb_bookmark_entries() {
    local file=$1 line name dir parsed

    [[ -r $file ]] || return 0
    while IFS= read -r line || [[ -n $line ]]; do
        [[ -n ${line//[[:space:]]/} ]] || continue
        parsed=$(fcb_bookmark_parse "$line") || continue
        IFS=$'\034' read -r name dir <<< "$parsed"
        printf '%s\034%s\n' "$name" "$dir"
    done < "$file"
}

# Print the directory of the named bookmark NAME. Return 1 when missing.
fcb_bookmark_lookup() {
    local file=$1 wanted=$2 line name dir parsed

    [[ -r $file ]] || return 1
    while IFS= read -r line || [[ -n $line ]]; do
        parsed=$(fcb_bookmark_parse "$line") || continue
        IFS=$'\034' read -r name dir <<< "$parsed"
        if [[ -n $name && $name == "$wanted" ]]; then
            printf '%s\n' "$dir"
            return 0
        fi
    done < "$file"
    return 1
}

# Return 0 when DIR is already a bookmark in FILE.
fcb_bookmark_has_dir() {
    local file=$1 wanted=$2 line name dir parsed

    [[ -r $file ]] || return 1
    while IFS= read -r line || [[ -n $line ]]; do
        parsed=$(fcb_bookmark_parse "$line") || continue
        IFS=$'\034' read -r name dir <<< "$parsed"
        [[ $dir == "$wanted" ]] && return 0
    done < "$file"
    return 1
}

# Remove one entry whose directory or name matches WANTED. Rewrite through
# a temp file in the same directory and rename it. Return 1 when missing.
fcb_bookmark_remove() {
    local file=$1 wanted=$2 line name dir parsed tmp removed=0

    [[ -r $file ]] || return 1
    tmp=$(mktemp "${file}.XXXXXX") || return 1
    while IFS= read -r line || [[ -n $line ]]; do
        name='' dir=''
        parsed=$(fcb_bookmark_parse "$line") && IFS=$'\034' read -r name dir <<< "$parsed"
        if (( ! removed )) && [[ -n $dir && ( $dir == "$wanted" || ( -n $name && $name == "$wanted" ) ) ]]; then
            removed=1
            continue
        fi
        printf '%s\n' "$line" >> "$tmp" || { rm -f -- "$tmp"; return 1; }
    done < "$file"
    if (( removed )); then
        mv -- "$tmp" "$file" || { rm -f -- "$tmp"; return 1; }
        return 0
    fi
    rm -f -- "$tmp"
    return 1
}

# Validate FILE. Print warnings for relative, duplicate, or malformed entries.
# Return 1 when any warning is printed. The file is never changed.
fcb_bookmark_validate() {
    local file=$1 line name dir parsed number=0 errors=0
    local -A seen_dir=() seen_name=()

    [[ -r $file ]] || return 0
    while IFS= read -r line || [[ -n $line ]]; do
        (( number++ ))
        [[ -n ${line//[[:space:]]/} ]] || continue
        if ! parsed=$(fcb_bookmark_parse "$line"); then
            printf 'fcb-ctl: bookmarks:%s: invalid entry: %s\n' "$number" "$line" >&2
            errors=1
            continue
        fi
        IFS=$'\034' read -r name dir <<< "$parsed"
        if [[ $dir != /* ]]; then
            printf 'fcb-ctl: bookmarks:%s: relative directory: %s\n' "$number" "$dir" >&2
            errors=1
        fi
        if [[ -n ${seen_dir[$dir]+x} ]]; then
            printf 'fcb-ctl: bookmarks:%s: duplicate directory: %s\n' "$number" "$dir" >&2
            errors=1
        else
            seen_dir[$dir]=1
        fi
        if [[ -n $name ]]; then
            if [[ -n ${seen_name[$name]+x} ]]; then
                printf 'fcb-ctl: bookmarks:%s: duplicate name: %s\n' "$number" "$name" >&2
                errors=1
            else
                seen_name[$name]=1
            fi
        fi
    done < "$file"
    (( errors == 0 ))
}
