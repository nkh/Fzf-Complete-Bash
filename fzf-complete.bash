# fzf-complete.bash — fuzzy multi-select path completion for Bash (Ctrl-F).
# source /path/to/fzf-complete.bash
#
# Records (entries file, plain, tab-separated): mtime size kind path index
# Display rows for fzf:                         age size name index
# index is the 1-based line number in the entries file; path is looked up on accept.
_FC_DIR=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" 2>/dev/null && pwd)
if [[ -x $_FC_DIR/fcb-reload ]]; then _FC_BIN=$_FC_DIR; else _FC_BIN=$_FC_DIR/scripts; fi
# ---------------------------------------------------------------- config ----
: "${FZF_COMPLETE_CONFIG:=${XDG_CONFIG_HOME:-$HOME/.config}/fzf-complete/config}"
_fc_load_config() {
    local v k line conf=$FZF_COMPLETE_CONFIG n rc=0
    local -A saved=()
    if ! declare -p _FC_PRESET >/dev/null 2>&1; then
        declare -gA _FC_PRESET=()
        for v in ${!FZF_COMPLETE_@}; do [[ $v != FZF_COMPLETE_CONFIG ]] && _FC_PRESET[$v]=${!v}; done
    fi
    while IFS= read -r v; do [[ $v == FZF_COMPLETE_* ]] && saved[$v]=${!v}; done < <(compgen -e)
    FZF_COMPLETE_BIND_KEY='\C-f'; FZF_COMPLETE_HEIGHT=12; FZF_COMPLETE_LAYOUT=reverse; FZF_COMPLETE_BORDER=0
    FZF_COMPLETE_TMUX=0; FZF_COMPLETE_TMUX_OPTS='-p 80%,60%'; FZF_COMPLETE_SHOW_HIDDEN=1; FZF_COMPLETE_COLOR=1
    FZF_COMPLETE_DIRS_FIRST=1; FZF_COMPLETE_SHOW_SIZE=0; FZF_COMPLETE_SELECTION_FEEDBACK=1
    FZF_COMPLETE_MAXDEPTH=1; FZF_COMPLETE_SCAN_SUBDIRS=0; FZF_COMPLETE_SUBDIRS_DEPTH=5
    FZF_COMPLETE_FIND_TYPE=fdl; FZF_COMPLETE_FILTER=''; FZF_COMPLETE_EXCLUDE=''
    FZF_COMPLETE_FILTER_SETS_ACTIVE=''; FZF_COMPLETE_SOURCE=''
    FZF_COMPLETE_IGNORE_JUNK=1; FZF_COMPLETE_JUNK='.git node_modules'; FZF_COMPLETE_GITIGNORE=1
    FZF_COMPLETE_KIND_FILTER=all; FZF_COMPLETE_NAVIGATION=1; FZF_COMPLETE_PREVIEW=1
    FZF_COMPLETE_PREVIEW_FILE=''; FZF_COMPLETE_PREVIEW_DIR=''; FZF_COMPLETE_PREVIEW_BINARY=''
    FZF_COMPLETE_PATH_WIDTH=auto; FZF_COMPLETE_PATH_MARGIN=24; FZF_COMPLETE_PATH_TILDE=1
    FZF_COMPLETE_SHOW_TITLE=1; FZF_COMPLETE_SHOW_FULL_PATH=0; FZF_COMPLETE_INSERT_FULL_PATH=0
    FZF_COMPLETE_HELP=''; FZF_COMPLETE_BIND_TOGGLE_HIDDEN='alt-.'; FZF_COMPLETE_BIND_TOGGLE_SUBDIRS=alt-d
    FZF_COMPLETE_BIND_TOGGLE_PREVIEW=alt-v; FZF_COMPLETE_BIND_TOGGLE_SIZE=alt-z; FZF_COMPLETE_BIND_TOGGLE_HEIGHT=alt-h
    FZF_COMPLETE_BIND_KIND_FILTER=alt-f; FZF_COMPLETE_BIND_SETS_CYCLE=alt-e; FZF_COMPLETE_BIND_TOGGLE_NAV=alt-n; FZF_COMPLETE_BIND_HELP='alt-?'
    FZF_COMPLETE_BIND_SELECT_ALL=alt-a; FZF_COMPLETE_BIND_DESELECT_ALL=alt-A; FZF_COMPLETE_BIND_TOP=alt-t; FZF_COMPLETE_BIND_BOTTOM=alt-b
    FZF_COMPLETE_BIND_DESCEND=right; FZF_COMPLETE_BIND_ASCEND=left
    FZF_COMPLETE_BIND_TOGGLE_MARK=tab; FZF_COMPLETE_BIND_TOGGLE_MARK_UP=btab
    FZF_COMPLETE_BIND_BOOKMARK_ADD=alt-m; FZF_COMPLETE_BIND_BOOKMARK_REMOVE=alt-r; FZF_COMPLETE_BIND_BOOKMARKS="alt-'"
    FZF_COMPLETE_BOOKMARKS=${XDG_DATA_HOME:-$HOME/.local/share}/fzf-complete/bookmarks
    for v in ${!FZF_COMPLETE_FILTER_SET_@}; do unset "$v"; done
    n=0
    if [[ -e $conf ]]; then
        if [[ ! -r $conf ]]; then
            echo "fzf-complete: config is not readable: $conf" >&2; rc=1
        elif ! bash -n "$conf" 2>/dev/null; then
            echo "fzf-complete: invalid Bash syntax in config: $conf" >&2
            bash -n "$conf" >&2 || true
            rc=1
        else
            while IFS= read -r line || [[ -n $line ]]; do
                ((n++))
                if [[ $line =~ ^(FZF_COMPLETE_[A-Za-z0-9_]+)=(.*)$ ]]; then
                    k=${BASH_REMATCH[1]} v=${BASH_REMATCH[2]}
                    v=${v%%[[:space:]]#*}; v=${v%"${v##*[![:space:]]}"}
                    if [[ $v != \'* && $v != \"* && $v != \$* &&
                          ( $v == *[[:space:]]* || $v == *,* || $v == *'*'* || $v == *'?'* || $v == *'['* ) ]]; then
                        echo "fzf-complete: $conf:$n: unquoted value contains shell metacharacters; quote it" >&2
                        rc=1; break
                    fi
                fi
            done < "$conf"
            if (( rc == 0 )); then
                source "$conf" || { echo "fzf-complete: failed to load config: $conf" >&2; rc=1; }
            fi
        fi
    fi
    for v in "${!_FC_PRESET[@]}"; do printf -v "$v" '%s' "${_FC_PRESET[$v]}"; done
    for v in "${!saved[@]}"; do printf -v "$v" '%s' "${saved[$v]}"; export "$v"; done
    return $rc
}
_fc_load_config || { return 1 2>/dev/null || exit 1; }
# ------------------------------------------------------------- helpers ----
# Expand ~ and $VAR. Reject command substitution: return the token unchanged.
_fc_expand() {
    local in=$1 out=''
    [[ $in == *'$('* || $in == *'`'* ]] && { printf '%s' "$in"; return; }
    if [[ $in == '~' ]]; then in=$HOME; elif [[ $in == '~/'* ]]; then in=$HOME/${in#\~/}; fi
    while [[ $in =~ ^([^$]*)\$([A-Za-z_][A-Za-z0-9_]*)(.*)$ ]]; do
        local name=${BASH_REMATCH[2]}
        if [[ -n ${!name+x} ]]; then out+="${BASH_REMATCH[1]}${!name}"; else out+="${BASH_REMATCH[1]}\$$name"; fi
        in=${BASH_REMATCH[3]}
    done
    printf '%s%s' "$out" "$in"
}
_fc_short_path() {
    local p=$1 max=${FZF_COMPLETE_PATH_WIDTH:-auto}
    [[ -n $p ]] || { printf .; return; }
    [[ ${FZF_COMPLETE_PATH_TILDE:-1} == 1 && ( $p == "$HOME" || $p == "$HOME"/* ) ]] && p="~${p#"$HOME"}"
    if [[ $max == auto ]]; then max=$(( ${COLUMNS:-80} - ${FZF_COMPLETE_PATH_MARGIN:-24} )); (( max < 16 )) && max=16; fi
    [[ $max =~ ^[0-9]+$ ]] || max=50
    if (( ${#p} > max )); then
        if (( max < 2 )); then p='…'
        else
            local keep=$((max - 1)) head=$(((max - 1) / 4)) tail=$((max - 1 - (max - 1) / 4))
            p="${p:0:head}…${p: -tail}"
        fi
    fi
    printf '%s' "$p"
}

_fc_update_prompt() {
    if [[ ${FZF_COMPLETE_SHOW_TITLE:-1} == 1 ]]; then _fc_short_path "$ROOT"; else :; fi > "$FZF_COMPLETE_TMP/prompt"
}

_fc_save_state() {
    printf 'MODE=%q\nROOT=%q\nPREFIX=%q\nHIDDEN=%q\nSCAN=%q\nDEPTH=%q\nKIND=%q\nSHOW_SIZE=%q\nNAV=%q\nSETS=%q\n' \
        "${MODE:-files}" "$ROOT" "$PREFIX" "$HIDDEN" "$SCAN" "$DEPTH" "$KIND" "$SHOW_SIZE" "$NAV" "${SETS:-}" > "$FZF_COMPLETE_TMP/state"
}

_fc_path_at() { awk -F'\t' -v i="$1" 'NR==i { print $4; exit }' "$FZF_COMPLETE_TMP/entries"; }

_fc_format_insert() {
    local p=$1 cwd rel
    p=${p%/}; [[ -n $p ]] || { printf .; return; }
    if [[ ${FZF_COMPLETE_INSERT_FULL_PATH:-0} == 1 ]]; then
        rel=$p
    else
        cwd=$(cd -P -- "$PWD" && pwd); cwd=${cwd%/}
        if [[ $p == "$cwd" ]]; then rel=.
        elif [[ $p == "$cwd"/* ]]; then rel=${p#"$cwd"/}
        else rel=$p; fi
    fi
    [[ -d $p && $rel != */ ]] && rel+=/
    printf '%s' "$rel"
}

# ------------------------------------------------------------ pipeline ----
_fc_emit() {
    find "$ROOT" -mindepth 1 -maxdepth "$DEPTH" "${_FC_FIND[@]}" -printf '%T@\t%s\t%y\t%p\n' 2>/dev/null |
        awk -F'\t' -v root="$ROOT" 'BEGIN { OFS="\t" } {
            sub(/^\.\//, "", $4)
            if ($4 == "." || $4 == root) next
            print int($1), $2, $3, $4
        }'
}

_fc_lens() {
    case ${KIND:-all} in
        dirs)  awk -F'\t' '$3 == "d"' ;;
        files) awk -F'\t' '$3 != "d"' ;;
        *)     cat ;;
    esac
}

_fc_format() {
    awk -F'\t' -v now="$(date +%s)" -v root="$ROOT" -v full="${FZF_COMPLETE_SHOW_FULL_PATH:-0}" '
    function age(t, a) {
        a = now - int(t)
        if (a < 60) return sprintf("%4ds", a); if (a < 3600) return sprintf("%4dm", a/60)
        if (a < 86400) return sprintf("%4dh", a/3600); if (a < 2592000) return sprintf("%4dd", a/86400)
        if (a < 31536000) return sprintf("%4dM", a/2592000); return sprintf("%4dY", a/31536000)
    }
    function size(n) {
        if (n < 1024) return sprintf("%5dB", n); if (n < 1048576) return sprintf("%5dK", int(n/1024))
        if (n < 1073741824) return sprintf("%5.1fM", n/1048576); return sprintf("%5.1fG", n/1073741824)
    }
    {
        if (full == "1") name = $4
        else if (root == "/") name = substr($4, 2)
        else if (index($4, root "/") == 1) name = substr($4, length(root) + 2)
        else if ($4 == root) name = "."
        else { name = $4; sub(/^.*\//, "", name) }
        if ($3 == "d" && name !~ /\/$/ && name != ".") name = name "/"
        a = age($1)
        printf "%s\t%s\t%s\t%s\n", a, size($2), name, $5
    }'
}

# stdin: 5-field records -> stdout: 4-field display rows (age size name index).
_fc_render() {
    if [[ ${FZF_COMPLETE_COLOR:-1} == 1 ]] && command -v lscolors >/dev/null 2>&1; then
        local plain=$FZF_COMPLETE_TMP/plain
        _fc_lens | _fc_format > "$plain"
        paste <(cut -f1,2 "$plain") \
              <(cut -f3 "$plain" | { if [[ ${FZF_COMPLETE_SHOW_FULL_PATH:-0} == 1 ]]; then lscolors; else cd -- "$ROOT" && lscolors; fi; }) \
              <(cut -f4 "$plain")
    else
        _fc_lens | _fc_format
    fi
}

# Scan ROOT with one find (or SOURCE), write entries (with index), print display rows.
_fc_scan() {
    local tmp=${FZF_COMPLETE_TMP:-} entries=${FZF_COMPLETE_TMP:-}/entries dir=${ROOT%/} pat line negp setname svar
    local -a pr=() neg=() tt=() pats=()
    _FC_FIND=()
    if [[ $HIDDEN != 1 && $PREFIX != .* ]]; then pr+=(-name '.*' -o); fi
    if [[ ${FZF_COMPLETE_IGNORE_JUNK:-1} == 1 ]]; then
        read -ra pats <<< "${FZF_COMPLETE_JUNK:-}"
        for pat in "${pats[@]}"; do pr+=(-name "$pat" -o); done
    fi
    pats=()
    [[ -n ${FZF_COMPLETE_EXCLUDE:-} ]] && read -ra pats <<< "${FZF_COMPLETE_EXCLUDE}"
    for pat in "${pats[@]}"; do
        if [[ $pat == */* ]]; then pr+=(-path "$pat" -o); else pr+=(-name "$pat" -o); fi
    done
    for setname in ${SETS-${FZF_COMPLETE_FILTER_SETS_ACTIVE:-}}; do
        svar=FZF_COMPLETE_FILTER_SET_$setname
        [[ -n ${!svar:-} ]] || continue
        local oldifs=$IFS
        IFS=, read -ra pats <<< "${!svar}"
        IFS=$oldifs
        for pat in "${pats[@]}"; do
            pat=${pat#"${pat%%[![:space:]]*}"}; pat=${pat%"${pat##*[![:space:]]}"}
            [[ -z $pat ]] && continue
            if [[ $pat == */* ]]; then pr+=(-path "$pat" -o); else pr+=(-name "$pat" -o); fi
        done
    done
    if [[ ${FZF_COMPLETE_GITIGNORE:-1} == 1 && -r $dir/.gitignore ]]; then
        while IFS= read -r line || [[ -n $line ]]; do
            line=${line%$'\r'}; line=${line#"${line%%[![:space:]]*}"}; line=${line%"${line##*[![:space:]]}"}
            [[ -z $line || $line == \#* ]] && continue
            negp=0
            if [[ $line == '!'* ]]; then negp=1; line=${line#!}; fi
            line=${line%/}
            [[ -z $line ]] && continue
            if [[ $line == */* ]]; then
                [[ $negp == 1 ]] && neg+=('!' -path "$dir$line") || pr+=(-path "$dir$line" -o)
            else
                [[ $negp == 1 ]] && neg+=('!' -name "$line") || pr+=(-name "$line" -o)
            fi
        done < "$dir/.gitignore"
    fi
    if (( ${#pr[@]} )); then
        unset 'pr[-1]'
        _FC_FIND+=('(' '(' "${pr[@]}" ')' "${neg[@]}" ')' -prune -o)
    fi
    local ft=${FZF_COMPLETE_FIND_TYPE:-fdl} ch
    if [[ $ft != *f* || $ft != *d* || $ft != *l* ]]; then
        for ch in f d l; do [[ $ft == *$ch* ]] && { (( ${#tt[@]} )) && tt+=(-o); tt+=(-type "$ch"); }; done
        (( ${#tt[@]} )) && _FC_FIND+=('(' "${tt[@]}" ')')
    fi
    [[ -n $PREFIX ]] && _FC_FIND+=(-name "$PREFIX*")
    {
        if [[ -n ${FZF_COMPLETE_SOURCE:-} ]]; then
            bash -c "$FZF_COMPLETE_SOURCE" 2>/dev/null | awk -F'\t' 'BEGIN { OFS="\t" } NF >= 4 { print int($1), $2, $3, $4 }'
        elif [[ -n ${FZF_COMPLETE_FILTER:-} ]]; then
            _fc_emit | tee "$tmp/raw" | cut -f4 | eval "${FZF_COMPLETE_FILTER}" > "$tmp/ok" 2>/dev/null
            awk -F'\t' 'NR == FNR { ok[$0] = 1; next } ($4 in ok)' "$tmp/ok" "$tmp/raw"
        else
            _fc_emit
        fi
    } | {
        if [[ ${FZF_COMPLETE_DIRS_FIRST:-1} == 1 ]]; then sort -t $'\t' -k3,3 -k1,1rn
        else sort -t $'\t' -k1,1rn; fi
    } | awk -F'\t' 'BEGIN { OFS = "\t" } { print $0, NR }' | tee "$entries" | _fc_render
}

# --------------------------------------------------------------- widget ----
# Parse the word at READLINE_POINT into _FC_START, _FC_AFTER, _FC_DIR, _FC_PREFIX.
_fc_word() {
    local before after word after_word expanded
    local wordbreaks=$' \t\n"\'@><=;|&(:'
    before=${READLINE_LINE:0:READLINE_POINT}; after=${READLINE_LINE:READLINE_POINT}
    word=${before##*[${wordbreaks}]}; _FC_START=$(( READLINE_POINT - ${#word} ))
    after_word=${after%%[${wordbreaks}]*}; _FC_AFTER=${after:${#after_word}}
    expanded=$(_fc_expand "$word")
    if [[ $expanded == */* ]]; then _FC_DIR=${expanded%/*}; _FC_PREFIX=${expanded##*/}; [[ -z $_FC_DIR ]] && _FC_DIR=/
    else _FC_DIR=.; _FC_PREFIX=$expanded; fi
}
# Create the session directory and write the initial state and title.
_fc_init() {
    local tmp
    tmp=$(mktemp -d) || return
    FZF_COMPLETE_TMP=$tmp
    ROOT=$(cd -- "$_FC_DIR" 2>/dev/null && pwd -P || printf '%s' "$_FC_DIR")
    PREFIX=$_FC_PREFIX HIDDEN=${FZF_COMPLETE_SHOW_HIDDEN:-1} SCAN=${FZF_COMPLETE_SCAN_SUBDIRS:-0}
    if [[ $SCAN == 1 ]]; then DEPTH=${FZF_COMPLETE_SUBDIRS_DEPTH:-5}; else DEPTH=${FZF_COMPLETE_MAXDEPTH:-1}; fi
    KIND=${FZF_COMPLETE_KIND_FILTER:-all} SHOW_SIZE=${FZF_COMPLETE_SHOW_SIZE:-0} NAV=${FZF_COMPLETE_NAVIGATION:-1}
    SETS=${FZF_COMPLETE_FILTER_SETS_ACTIVE:-}; MODE=files
    _fc_save_state
    _fc_update_prompt
    : > "$tmp/selset"
}
# Build the fzf options and key bindings into _FC_FZF_ARGS.
_fc_fzf_args() {
    local tmp=$FZF_COMPLETE_TMP rb pv bm pk b bits=() binds=() setnames
    local -a fa=(--multi --delimiter=$'\t' --accept-nth=4 --prompt '> ' --separator='' --info=inline-right)
    local -A labels=([TOGGLE_HIDDEN]=hidden [TOGGLE_SUBDIRS]=subdirs [TOGGLE_PREVIEW]=preview [TOGGLE_SIZE]=size [TOGGLE_HEIGHT]=height
        [TOGGLE_NAV]=nav [KIND_FILTER]=kind [SETS_CYCLE]=sets [SELECT_ALL]=all [DESELECT_ALL]=none [TOGGLE_MARK]=mark [BOOKMARK_ADD]=bm-add [BOOKMARK_REMOVE]=bm-rm [BOOKMARKS]=bookmarks [TOP]=top [BOTTOM]=bottom)
    printf -v rb '%q' "$_FC_BIN/fcb-reload"; printf -v pv '%q {4}' "$_FC_BIN/fcb-preview"
    printf -v bm '%q' "$_FC_BIN/fcb-bookmarks"; printf -v pk '%q' "$_FC_BIN/fcb-pick"
    [[ ${FZF_COMPLETE_COLOR:-1} == 1 ]] && fa+=(--ansi)
    if [[ $SHOW_SIZE == 1 ]]; then fa+=(--with-nth=1,2,3); else fa+=(--with-nth=1,3); fi
    fa+=(--preview "$pv" --info-command "$_FC_BIN/fcb-info")
    [[ ${FZF_COMPLETE_PREVIEW:-1} == 1 ]] && fa+=(--preview-window 'right:50%:wrap') || fa+=(--preview-window 'right:50%:wrap:hidden')
    [[ -n ${FZF_COMPLETE_HELP:-} ]] && fa+=(--header "${FZF_COMPLETE_HELP}")
    [[ -n ${FZF_COMPLETE_BIND_TOGGLE_HIDDEN:-} ]] && binds+=("${FZF_COMPLETE_BIND_TOGGLE_HIDDEN}:reload($rb toggle-hidden)+top")
    [[ -n ${FZF_COMPLETE_BIND_TOGGLE_SUBDIRS:-} ]] && binds+=("${FZF_COMPLETE_BIND_TOGGLE_SUBDIRS}:reload($rb toggle-subdirs)+top")
    [[ -n ${FZF_COMPLETE_BIND_TOGGLE_PREVIEW:-} ]] && binds+=("${FZF_COMPLETE_BIND_TOGGLE_PREVIEW}:toggle-preview")
    if [[ -n ${FZF_COMPLETE_BIND_TOGGLE_SIZE:-} ]]; then
        b='1,2,3|1,3'; [[ $SHOW_SIZE == 1 ]] && b='1,3|1,2,3'
        binds+=("${FZF_COMPLETE_BIND_TOGGLE_SIZE}:change-with-nth($b)+execute-silent($rb toggle-size inplace)")
    fi
    if [[ -n ${FZF_COMPLETE_BIND_TOGGLE_HEIGHT:-} ]]; then
        binds+=("${FZF_COMPLETE_BIND_TOGGLE_HEIGHT}:execute-silent(printf '%s' {q} > '$tmp/query'; : > '$tmp/height')+abort")
    fi
    [[ -n ${FZF_COMPLETE_BIND_TOGGLE_NAV:-} ]] && binds+=("${FZF_COMPLETE_BIND_TOGGLE_NAV}:execute-silent($rb toggle-nav)")
    [[ -n ${FZF_COMPLETE_BIND_KIND_FILTER:-} ]] && binds+=("${FZF_COMPLETE_BIND_KIND_FILTER}:reload($rb kind)")
    setnames=$(compgen -v FZF_COMPLETE_FILTER_SET_ || true)
    [[ -n $setnames && -n ${FZF_COMPLETE_BIND_SETS_CYCLE:-} ]] && binds+=("${FZF_COMPLETE_BIND_SETS_CYCLE}:reload($rb toggle-sets)")
    [[ -n ${FZF_COMPLETE_BIND_TOGGLE_MARK:-tab} ]] && binds+=("${FZF_COMPLETE_BIND_TOGGLE_MARK:-tab}:toggle+execute-silent($pk toggle {4})+down")
    [[ -n ${FZF_COMPLETE_BIND_TOGGLE_MARK_UP:-btab} ]] && binds+=("${FZF_COMPLETE_BIND_TOGGLE_MARK_UP:-btab}:toggle+execute-silent($pk toggle {4})+up")
    [[ -n ${FZF_COMPLETE_BIND_SELECT_ALL:-} ]] && binds+=("${FZF_COMPLETE_BIND_SELECT_ALL}:select-all+execute-silent($pk all {+4})")
    [[ -n ${FZF_COMPLETE_BIND_DESELECT_ALL:-} ]] && binds+=("${FZF_COMPLETE_BIND_DESELECT_ALL}:deselect-all+execute-silent($pk clear)")
    [[ -n ${FZF_COMPLETE_BIND_TOP:-} ]] && binds+=("$FZF_COMPLETE_BIND_TOP:first"); [[ -n ${FZF_COMPLETE_BIND_BOTTOM:-} ]] && binds+=("$FZF_COMPLETE_BIND_BOTTOM:last")
    [[ -n ${FZF_COMPLETE_BIND_BOOKMARK_ADD:-} ]] && binds+=("${FZF_COMPLETE_BIND_BOOKMARK_ADD}:execute-silent($bm add)+reload($rb render)")
    [[ -n ${FZF_COMPLETE_BIND_BOOKMARK_REMOVE:-} ]] && binds+=("${FZF_COMPLETE_BIND_BOOKMARK_REMOVE}:transform($bm remove {4})")
    if [[ -n ${FZF_COMPLETE_BIND_BOOKMARKS:-} ]]; then
        binds+=("${FZF_COMPLETE_BIND_BOOKMARKS}:transform($bm toggle)" "enter:transform($bm enter {4})" "esc:transform($bm escape || echo abort)")
    fi
    local dk=${FZF_COMPLETE_BIND_DESCEND:-right} ak=${FZF_COMPLETE_BIND_ASCEND:-left}
    [[ -n $dk ]] && binds+=("$dk:execute-silent(printf %s {4} > '$tmp/sel')+transform($rb descend)")
    [[ -n $ak ]] && binds+=("$ak:transform($rb ascend)")
    # Help cheat sheet: active bindings, toggled with change-header.
    if [[ -n ${FZF_COMPLETE_BIND_HELP:-} ]]; then
        for b in "${!labels[@]}"; do
            [[ $b == SETS_CYCLE && -z $setnames ]] && continue
            local keyvar="FZF_COMPLETE_BIND_$b"
            [[ -n ${!keyvar:-} ]] && bits+=("${!keyvar}:${labels[$b]}")
        done
        [[ -n $dk ]] && bits+=("$dk:descend"); [[ -n $ak ]] && bits+=("$ak:ascend")
        local sheet; printf -v sheet '%s  ' "${bits[@]}"; sheet=${sheet%  }
        sheet=${sheet//\\/\\\\}; sheet=${sheet//\"/\\\"}; sheet=${sheet//\$/\\\$}
        fa+=(--bind "${FZF_COMPLETE_BIND_HELP}:change-header(\"$sheet\"|)")
    fi
    for b in "${binds[@]}"; do fa+=(--bind "$b"); done
    _FC_FZF_ARGS=("${fa[@]}")
}
# Run fzf (tmux or inline) until a result or Escape. Sets _FC_OUT and _FC_RC.
_fc_run_fzf() {
    local height=${FZF_COMPLETE_HEIGHT:-12} q='' sel_out='' rc v
    while :; do
        [[ -f $FZF_COMPLETE_TMP/state ]] && source "$FZF_COMPLETE_TMP/state"
        _fc_update_prompt
        local -a fa=("${_FC_FZF_ARGS[@]}")
        [[ -n $q ]] && fa+=(--query="$q")
        if [[ ${FZF_COMPLETE_TMUX:-0} == 1 && -n ${TMUX:-} ]]; then
            local po=${FZF_COMPLETE_TMUX_OPTS:--p 80%,60%}; [[ $po == --tmux* ]] || po="--tmux=${po#-p }"; po=${po/--tmux= /--tmux=}
            sel_out=$(
                for v in ${!FZF_COMPLETE_@}; do export "$v"; done
                _fc_scan | fzf "$po" "${fa[@]}"
            ); rc=$?
        else
            local -a ha=(--layout="${FZF_COMPLETE_LAYOUT:-reverse}" --height="$height")
            [[ ${FZF_COMPLETE_BORDER:-0} == 1 ]] && ha+=(--border)
            sel_out=$(
                for v in ${!FZF_COMPLETE_@}; do export "$v"; done
                _fc_scan | fzf "${fa[@]}" "${ha[@]}"
            ); rc=$?
        fi
        if [[ -e $FZF_COMPLETE_TMP/height ]]; then
            rm -f -- "$FZF_COMPLETE_TMP/height"; q=$(cat "$FZF_COMPLETE_TMP/query" 2>/dev/null)
            if [[ $height == 100% ]]; then height=${FZF_COMPLETE_HEIGHT:-12}; else height=100%; fi
            continue
        fi
        break
    done
    _FC_OUT=$sel_out _FC_RC=$rc
}
# Insert all marked paths, or the focused entry, into READLINE_LINE.
_fc_insert() {
    local tmp=$FZF_COMPLETE_TMP idx pathlist p fmt quoted replacement='' first=1 lastfile=0
    if [[ -s $tmp/picked ]]; then pathlist=$(cut -f2- "$tmp/picked"); else
        while IFS= read -r idx; do idx=${idx//[[:space:]]/}; [[ -n $idx ]] && _fc_path_at "$idx"; done <<< "$_FC_OUT" > "$tmp/acc"
        pathlist=$(cat "$tmp/acc")
    fi
    while IFS= read -r p; do
        [[ -n $p ]] || continue
        fmt=$(_fc_format_insert "$p"); printf -v quoted '%q' "$fmt"
        (( first )) || replacement+=' '
        replacement+=$quoted; first=0
        lastfile=0; [[ -d $p ]] || lastfile=1
    done <<< "$pathlist"
    (( lastfile )) && replacement+=' '
    READLINE_LINE="${READLINE_LINE:0:$_FC_START}${replacement}${_FC_AFTER}"
    READLINE_POINT=$(( _FC_START + ${#replacement} ))
}
# Ctrl-F widget: choose paths with fzf and insert them at the cursor.
fzf_complete_path() {
    _fc_load_config || return 0
    _fc_word
    _fc_init || return
    _fc_fzf_args; _fc_run_fzf
    if (( _FC_RC != 0 )) || [[ -z $_FC_OUT ]]; then rm -rf -- "$FZF_COMPLETE_TMP"; return 0; fi
    _fc_insert; rm -rf -- "$FZF_COMPLETE_TMP"
}
# Shell helpers for the next Ctrl-F.
fzf_complete_toggle_size() {
    if [[ ${FZF_COMPLETE_SHOW_SIZE:-0} == 1 ]]; then export FZF_COMPLETE_SHOW_SIZE=0; echo "fzf-complete: size OFF"
    else export FZF_COMPLETE_SHOW_SIZE=1; echo "fzf-complete: size ON"; fi
}
fzf_complete_toggle_subdirs() {
    if [[ ${FZF_COMPLETE_SCAN_SUBDIRS:-0} == 1 ]]; then export FZF_COMPLETE_SCAN_SUBDIRS=0; echo "fzf-complete: subdirs OFF"
    else export FZF_COMPLETE_SCAN_SUBDIRS=1; echo "fzf-complete: subdirs ON"; fi
}
fzf_complete_toggle_nav() {
    if [[ ${FZF_COMPLETE_NAVIGATION:-0} == 1 ]]; then export FZF_COMPLETE_NAVIGATION=0; echo "fzf-complete: nav OFF"
    else export FZF_COMPLETE_NAVIGATION=1; echo "fzf-complete: nav ON"; fi
}
if [[ $- == *i* ]]; then bind -x "\"${FZF_COMPLETE_BIND_KEY}\":fzf_complete_path"; fi
