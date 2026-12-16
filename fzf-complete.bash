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
# alt-h was historically hidden; help now uses alt-h, preview toggle alt-p.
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
: "${FZF_COMPLETE_BIND_TOGGLE_PREVIEW:=alt-p}"
: "${FZF_COMPLETE_BIND_TOGGLE_SIZE:=alt-z}"
# alt-f is the kind filter (all → dirs → files); fullscreen moved to alt-s.
: "${FZF_COMPLETE_BIND_KIND_FILTER:=alt-f}"
: "${FZF_COMPLETE_BIND_TOGGLE_FULLSCREEN:=alt-s}"
: "${FZF_COMPLETE_BIND_TOGGLE_NAV:=alt-n}"
: "${FZF_COMPLETE_BIND_HELP:=alt-h}"
: "${FZF_COMPLETE_FULLSCREEN:=0}"
# --- candidate cap (0/empty = unlimited) ---
# When active, discovery enumerates breadth-first (fd is BFS natively; find
# emulates with per-depth passes; bfs is used when installed) so a capped deep
# scan shows the shallowest entries of the whole tree, not one deep subtree.
: "${FZF_COMPLETE_MAX_ENTRIES:=10000}"
# --- kind filter (display-layer lens: all | dirs | files) ---
: "${FZF_COMPLETE_KIND_FILTER:=all}"
# --- exclusions: named filter sets + native .gitignore ---
# Define sets as FZF_COMPLETE_FILTER_SET_<NAME> (comma-separated globs, up to
# 32 per set). FZF_COMPLETE_FILTER_SETS_ACTIVE lists sets enabled at startup.
# FZF_COMPLETE_EXCLUDE is the one-off degenerate form (space-separated globs).
: "${FZF_COMPLETE_EXCLUDE:=}"
: "${FZF_COMPLETE_FILTER_SETS_ACTIVE:=}"
: "${FZF_COMPLETE_GITIGNORE:=1}"
: "${FZF_COMPLETE_BIND_SETS_CYCLE:=alt-e}"
# --- selection feedback (info line: sel N · size) ---
: "${FZF_COMPLETE_SELECTION_FEEDBACK:=1}"
: "${FZF_COMPLETE_BIND_TOGGLE_MARK:=tab}"
: "${FZF_COMPLETE_BIND_TOGGLE_MARK_UP:=btab}"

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

# ---------------------------------------------------------------------------
# Exclusions: named filter sets + native .gitignore — one record-level
# matcher shared by the widget and the reload script (exclude_engine.sh).
#
# Layers (additive): a record is dropped when any enabled set pattern or any
# applicable .gitignore rule excludes it. .gitignore negations (!) re-include
# from .gitignore rules only, never from set patterns. Set semantics: a
# pattern with no slash matches the entry itself and anything inside it
# (users mean "hide that tree"). .gitignore subset: blank/# lines skipped,
# trailing-slash directory patterns treated like the plain name (contents
# included), patterns containing a slash are anchored to their .gitignore's
# directory, ** supported, [char classes] not supported. Works outside git:
# a .gitignore is just a file of patterns. Deeper .gitignore files win.
# ---------------------------------------------------------------------------

# Write the set definitions table (name<TAB>comma-separated patterns) to $1.
_fzf_complete_write_set_defs()
{
    local out=$1
    : > "$out"
    local var name
    while IFS= read -r var; do
        var=${var%=}
        name=${var#FZF_COMPLETE_FILTER_SET_}
        [[ $name =~ ^[A-Za-z0-9_-]+$ ]] || continue
        printf '%s\t%s\n' "$name" "${!var}" >> "$out"
    done < <(set -o posix; set 2>/dev/null | grep -o '^FZF_COMPLETE_FILTER_SET_[A-Za-z0-9_-]*=')
    sort -o "$out" "$out" 2>/dev/null || true
}

# Validate a list of set names against the definitions file: keep only
# defined, well-formed names, space-separated.
_fzf_complete_valid_sets()
{
    local active=$1 defs=$2 name out=""
    for name in $active; do
        [[ $name =~ ^[A-Za-z0-9_-]+$ ]] || continue
        awk -F '\t' -v n="$name" '$1 == n { found=1 } END { exit !found }' "$defs" 2>/dev/null || continue
        out+="$name "
    done
    printf '%s' "${out% }"
}

# Standalone record-level exclude engine (bash + awk), written to stdout.
# Usage: exclude_engine.sh ROOT ACTIVE_SETS SETDEFS MAXDEPTH  (records stdin→stdout)
# FZF_COMPLETE_EXCLUDE (space-separated globs) and FZF_COMPLETE_GITIGNORE (0/1)
# are read from the caller's environment.
_fzf_complete_exclude_engine()
{
    cat <<'ENGINE'
#!/usr/bin/env bash
set +e
ROOT="$1"; ACTIVE="$2"; SETDEFS="$3"; MAXDEPTH="${4:-1}"
ROOT=$(cd -- "$ROOT" 2>/dev/null && pwd -P) || ROOT="$ROOT"

rulesf=$(mktemp)
{
  # --- named set patterns (+ degenerate single var) ---
  for name in $ACTIVE; do
    [[ $name =~ ^[A-Za-z0-9_-]+$ ]] || continue
    pats=$(awk -F '\t' -v n="$name" '$1 == n { print $2 }' "$SETDEFS" 2>/dev/null)
    IFS=',' read -ra arr <<< "$pats"
    count=0
    for p in "${arr[@]}"; do
      p="${p#"${p%%[![:space:]]*}"}"; p="${p%"${p##*[![:space:]]}"}"
      [[ -n $p ]] || continue
      count=$((count + 1))
      if (( count > 32 )); then
        echo "fzf-complete: set '$name' capped at 32 patterns (extra patterns ignored)" >&2
        break
      fi
      printf 's\t\t%s\t0\t1\n' "$p"
    done
  done
  if [[ -n ${FZF_COMPLETE_EXCLUDE:-} ]]; then
    for p in ${FZF_COMPLETE_EXCLUDE}; do
      printf 's\t\t%s\t0\t1\n' "$p"
    done
  fi
  # --- native .gitignore (works outside git; deeper files win) ---
  if [[ ${FZF_COMPLETE_GITIGNORE:-1} == 1 ]]; then
    find "$ROOT" -maxdepth "$MAXDEPTH" -name .gitignore -type f 2>/dev/null |
      awk '{ print length($0) "\t" $0 }' | sort -n | cut -f2- |
      while IFS= read -r gi; do
        d=$(dirname -- "$gi")
        neg=0
        while IFS= read -r line || [[ -n $line ]]; do
          line="${line%"${line##*[![:space:]]}"}"
          [[ -z $line || $line == \#* ]] && continue
          neg=0
          if [[ $line == \!* ]]; then
            neg=1
            line="${line#!}"
            line="${line#"${line%%[![:space:]]*}"}"
            [[ -z $line ]] && continue
          fi
          if [[ $line == */ && $line != / ]]; then
            line="${line%/}"
          fi
          seg=1
          if [[ $line == /* ]]; then
            line="${line#/}"
            seg=0
          elif [[ $line == */* ]]; then
            seg=0
          fi
          printf 'g\t%s\t%s\t%s\t%s\n' "$d" "$line" "$neg" "$seg"
        done < "$gi"
      done
  fi
} > "$rulesf"

if [[ ! -s $rulesf ]]; then
  rm -f -- "$rulesf"
  cat
  exit 0
fi

awk -F '\t' -v rules="$rulesf" -v ROOT="$ROOT" '
function glob2re(pat,  i, c, out) {
  out = ""
  for (i = 1; i <= length(pat); i++) {
    c = substr(pat, i, 1)
    if (c == "*") {
      if (substr(pat, i + 1, 1) == "*") {
        i++
        if (substr(pat, i + 1, 1) == "/") { out = out "([^/]*/)*"; i++ }
        else out = out ".*"
      } else out = out "[^/]*"
    } else if (c == "?") {
      out = out "[^/]"
    } else if (c ~ /[][\\.^$()|+{}]/) {
      out = out "\\" c
    } else {
      out = out c
    }
  }
  return out
}
function matchseg(path, r,  np, s) {
  np = split(path, SEG, "/")
  for (s = 1; s <= np; s++) if (SEG[s] ~ r) return 1
  return 0
}
NR == FNR {
  n++
  TYPE[n] = $1; BASE[n] = $2; PAT[n] = $3; NEG[n] = $4 + 0; SEG[n] = $5 + 0
  RE[n] = glob2re(PAT[n])
  next
}
{
  path = $4
  if (substr(path, 1, 1) != "/") path = ROOT "/" path
  excl = 0
  for (i = 1; i <= n; i++) {
    if (TYPE[i] == "s" && matchseg(path, RE[i])) { excl = 1; break }
  }
  if (!excl) {
    gi = 0
    for (i = 1; i <= n; i++) {
      if (TYPE[i] != "g") continue
      if (SEG[i] == 1) {
        if (matchseg(path, RE[i])) gi = !NEG[i]
      } else if (BASE[i] != "" && index(path, BASE[i] "/") == 1) {
        rel = substr(path, length(BASE[i]) + 2)
        if (rel ~ "^" RE[i] "(/.*)?$") gi = !NEG[i]
      }
    }
    if (gi) excl = 1
  }
  if (!excl) print
}' "$rulesf" -
rm -f -- "$rulesf"
ENGINE
}

# Kind filter — a display-layer lens over cached records (no rescan).
# all: everything | dirs: kind d | files: everything that is not a directory (f, l).
# State persists across navigation (reload actions re-apply it) and resets
# only on a new session (startup value: FZF_COMPLETE_KIND_FILTER).
_fzf_complete_kind_filter()
{
    local kind=${1:-all}
    case $kind in
        dirs)  awk -F '\t' '$3 == "d"' ;;
        files) awk -F '\t' '$3 != "d"' ;;
        *)     cat ;;
    esac
}

# Status strip chip for the kind lens; empty while the lens is "all".
_fzf_complete_kind_status()
{
    case ${1:-all} in
        dirs)  printf '[dirs]' ;;
        files) printf '[files]' ;;
        *)     printf '' ;;
    esac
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

# fzf capability probe: does this fzf support change-with-nth (>= 0.70)?
# One probe per session, cached in the variable. On unsupported fzf the size
# toggle degrades to a rescan reload (always correct, slightly slower).
_fzf_complete_fzf_supports_cwn()
{
    if [[ -n ${_FZF_CWN_PROBED:-} ]]; then
        [[ $_FZF_CWN_PROBED == 1 ]] && return 0 || return 1
    fi
    local v
    v=$(fzf --version 2>/dev/null) || v=''
    local major minor
    major=$(printf '%s' "$v" | awk '{print int($1)}')
    minor=$(printf '%s' "$v" | awk '{print int($2)}')
    if [[ $v =~ ^0\.([0-9]+) ]] && (( BASH_REMATCH[1] >= 70 )); then
        _FZF_CWN_PROBED=1
    else
        _FZF_CWN_PROBED=0
    fi
    [[ $_FZF_CWN_PROBED == 1 ]] && return 0 || return 1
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

# Candidate cap: numeric, 0 or empty = unlimited.
_fzf_complete_cap_active()
{
    local cap=${FZF_COMPLETE_MAX_ENTRIES:-10000}
    [[ $cap =~ ^[0-9]+$ ]] && (( cap > 0 ))
}

# Cap a record stream (mtime size kind path) at FZF_COMPLETE_MAX_ENTRIES lines,
# writing 1 to $1 when the stream held more (0 otherwise). Discovery is capped
# at cap+2 upstream (BFS probe), so "more than cap" is exact; custom sources
# are counted directly. Callers cap the sorted output, so the visible rows are
# the newest of the shown sample; the status strip renders [N+] from the flag.
_fzf_complete_cap_records()
{
    local flagfile=$1
    local cap=${FZF_COMPLETE_MAX_ENTRIES:-10000}
    if [[ ! $cap =~ ^[0-9]+$ ]] || (( cap == 0 )); then
        cat
        printf 0 > "$flagfile"
        return
    fi
    local tmpf total
    tmpf=$(mktemp)
    cat > "$tmpf"
    total=$(wc -l < "$tmpf")
    head -n "$cap" "$tmpf"
    if (( total > cap )); then
        printf 1 > "$flagfile"
    else
        printf 0 > "$flagfile"
    fi
    rm -f -- "$tmpf"
}

# Record cleanup shared by all discovery backends: strip ./, drop the root.
_fzf_complete_clean_records()
{
    awk -F '\t' -v dir="$1" '
    {
        mtime = int($1); size = $2; kind = $3; path = $4
        sub(/^\.\//, "", path)
        if (path == "." || path == "") next
        if (path == dir) next
        print mtime "\t" size "\t" kind "\t" path
    }'
}

# List directory entries as mtime size kind path records under $1.
# Uses fd when available, else GNU find. Applies maxdepth and FIND_TYPE.
# With an active cap, enumeration is breadth-first and stops at cap+2 records:
# fd is BFS natively (head closes the pipe early); find emulates BFS with
# per-depth passes; bfs is used directly when installed. Shallow levels are
# therefore always complete before the budget runs out.
_fzf_complete_discover()
{
    local dir=$1
    local maxdepth
    maxdepth=$(_fzf_complete_effective_maxdepth)
    local show_hidden=${FZF_COMPLETE_SHOW_HIDDEN:-1}
    local cap=${FZF_COMPLETE_MAX_ENTRIES:-10000}
    local capped=0 limit=0
    if [[ $cap =~ ^[0-9]+$ ]] && (( cap > 0 )); then
        capped=1
        limit=$(( cap + 2 ))
    fi

    if _fzf_complete_have_fd; then
        local -a fd_cmd=(fd --base-directory "$dir" --absolute-path --color never)
        fd_cmd+=(--max-depth "$maxdepth")
        # fd hides dotfiles by default; -H includes them
        [[ $show_hidden == 1 ]] && fd_cmd+=(-H)
        local -a targs
        mapfile -t targs < <(_fzf_complete_fd_type_args)
        fd_cmd+=("${targs[@]}")
        # Exclude the root itself; print NUL paths, then batch-stat via find.
        # fd enumerates breadth-first, so head enforces the cap cheaply.
        "${fd_cmd[@]}" -0 2>/dev/null |
            find -files0-from - -maxdepth 0 \
                -printf '%T@\t%s\t%y\t%p\n' 2>/dev/null |
            if (( capped )); then head -n "$limit"; else cat; fi |
            _fzf_complete_clean_records "$dir"
    else
        local type_expr
        type_expr=$(_fzf_complete_find_type_expr)
        if (( capped )); then
            if (( maxdepth <= 1 )); then
                # Depth-1 scan: every entry is at the same depth, so plain
                # find order IS breadth-first. No tagging, no sort — the
                # sort costs ~30% extra on large flat dirs for nothing.
                # shellcheck disable=SC2086
                find "$dir" -mindepth 1 -maxdepth "$maxdepth" \
                    $type_expr \
                    -printf '%T@\t%s\t%y\t%p\n' 2>/dev/null |
                head -n "$limit" |
                _fzf_complete_clean_records "$dir"
            elif command -v bfs >/dev/null 2>&1; then
                # bfs is a breadth-first find drop-in; head caps the stream.
                # In practice bfs ≈ find on warm caches (both lstat-bound),
                # but it wins on cold caches thanks to parallel stat calls.
                # shellcheck disable=SC2086
                bfs "$dir" -mindepth 1 -maxdepth "$maxdepth" \
                    $type_expr \
                    -printf '%T@\t%s\t%y\t%p\n' 2>/dev/null |
                head -n "$limit" |
                _fzf_complete_clean_records "$dir"
            else
                # BFS emulation with ONE find pass: %d prints each entry's
                # depth; sort by it (stable, so find's order is kept within a
                # level) and cut the tag off — breadth-first order, then head
                # caps the stream. Only reached for maxdepth >= 2 with a cap
                # (depth-1 is handled above; no-cap scans skip this entirely).
                # shellcheck disable=SC2086
                find "$dir" -mindepth 1 -maxdepth "$maxdepth" \
                    $type_expr \
                    -printf '%d\t%T@\t%s\t%y\t%p\n' 2>/dev/null |
                sort -t $'\t' -k1,1n -s |
                cut -f2- |
                head -n "$limit" |
                _fzf_complete_clean_records "$dir"
            fi
        else
            # No cap (MAX_ENTRIES=0/empty): plain find, no BFS machinery.
            # shellcheck disable=SC2086
            find "$dir" -maxdepth "$maxdepth" \
                $type_expr \
                -printf '%T@\t%s\t%y\t%p\n' 2>/dev/null |
            _fzf_complete_clean_records "$dir"
        fi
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
        # Add "/" to directory names: one paste+awk pass, not a bash read loop
        paste "$tmp_out" "$tmp_kind" | awk -F '\t' '{ n=$1; k=$2; if (k=="d" && n!~/\/$/ && n!=".") printf "%s/\n", n; else printf "%s\n", n }'
    elif [[ ${FZF_COMPLETE_COLOR:-1} == 1 ]]; then
        # No lscolors: basic type colours so COLOR=1 is never a no-op
        paste "$tmp_rel" "$tmp_kind" | awk -F '\t' '{
            n=$1; k=$2
            if (k=="d" && n!~/\/$/ && n!=".") n = n "/"
            if (k == "d") printf "\033[1;34m%s\033[0m\n", n
            else if (k == "l") printf "\033[1;36m%s\033[0m\n", n
            else printf "%s\n", n
        }'
    else
        paste "$tmp_rel" "$tmp_kind" | awk -F '\t' '{ n=$1; k=$2; if (k=="d" && n!~/\/$/ && n!=".") printf "%s/\n", n; else printf "%s\n", n }'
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
# Info line (status strip): prompt path · persistent chips · counts ·
# live multi-selection feedback (count + total size).
# fzf exports FZF_POS / FZF_MATCH_COUNT / FZF_TOTAL_COUNT / FZF_SELECT_COUNT
# to the --info-command child process (fzf ≥ 0.48; FZF_SELECT_COUNT ≥ 0.75 —
# on older fzf the selection segment simply never appears).
# The marked records are mirrored to $tmp/selset by the tab/btab/select-all
# wrappers (see the widget bindings) so sizes can be summed cheaply.
# $tmp/status carries persistent state chips (kind filter, filter sets,
# truncation marker); it is rewritten by the reload script, never appended.
# ---------------------------------------------------------------------------
_fzf_complete_info_script()
{
    local tmp=$1
    cat << EOF
#!/usr/bin/env bash
p=\$(cat -- '$tmp/prompt' 2>/dev/null)
st=\$(cat -- '$tmp/status' 2>/dev/null)
out=""
[[ -n \$p ]] && out="\$p"
[[ -n \$st ]] && out="\$out\$st"
[[ -n \$out ]] && out="\$out  "
out="\$out\${FZF_POS:-?}/\${FZF_MATCH_COUNT:-?} (\${FZF_TOTAL_COUNT:-?})"
sel=\${FZF_SELECT_COUNT:-0}
case "\$sel" in ''|*[!0-9]*) sel=0 ;; esac
if [[ \$sel -gt 0 ]]; then
  sz='?'
  [[ -f '$tmp/selall' ]] || sz=\$(awk -F '\\t' '
    NR==FNR { s[\$0]=1; next }
    (\$4 in s) { n++; b += \$2 }
    END {
      if (n == 0) { print "?"; exit }
      if (b >= 1073741824) { printf "%.1fG\\n", b/1073741824; exit }
      if (b >= 1048576)    { printf "%.1fM\\n", b/1048576; exit }
      if (b >= 1024)       { printf "%.1fK\\n", b/1024; exit }
      printf "%dB\\n", b
    }' '$tmp/selset' '$tmp/entries' 2>/dev/null)
  out="\$out · sel \$sel · \$sz"
fi
printf '%s' "\$out"
EOF
}

# Selection mirror sync script: writes the currently marked paths (passed as
# arguments by the fzf execute-silent wrappers) to $tmp/selset, one per line.
# fzf drops {+n} placeholders and leaves the literal text when the expanded
# argument list would exceed the OS limit (select-all over a huge list);
# the literal is detected here and marks the size total as unknown ($tmp/selall).
_fzf_complete_sel_sync_script()
{
    local tmp=$1
    cat << EOF
#!/usr/bin/env bash
tmp='$tmp'
: > "\$tmp/selset"
for p in "\$@"; do
  if [[ \$p == '{'+[0-9]*'}' ]]; then
    : > "\$tmp/selall"
    exit 0
  fi
  printf '%s\\n' "\$p" >> "\$tmp/selset"
done
rm -f -- "\$tmp/selall"
EOF
}

# ---------------------------------------------------------------------------
# Main widget
# ---------------------------------------------------------------------------

fzf_complete_path()
{
    local before after word start expanded after_word
    local tmp entries selected replacement
    local dir prefix
    local show_hidden=${FZF_COMPLETE_SHOW_HIDDEN:-1}
    local nav_root=""
    local path_field
    path_field=$(_fzf_complete_path_field)

    # Extract the current token around the cursor, stopping at space or
    # common punctuation (same idea as COMP_WORDBREAKS, but keep / so paths
    # stay one word).  Text after the first break is never used for the
    # completion query or replacement.
    local wordbreaks=$' \t\n"\'@><=;|&(:'
    before=${READLINE_LINE:0:READLINE_POINT}
    after=${READLINE_LINE:READLINE_POINT}
    word=${before##*[${wordbreaks}]}
    start=$(( READLINE_POINT - ${#word} ))
    # Continuation of the same token after the cursor (if any).
    after_word=${after%%[${wordbreaks}]*}
    after=${after:${#after_word}}
    # For matching/expansion we only use the part before the cursor.
    expanded=$(_fzf_complete_expand "$word")

    tmp=$(mktemp -d) || return
    trap 'rm -rf -- "$tmp"' EXIT
    entries=$tmp/entries

    # Exclusion machinery: set definitions table + standalone record-level
    # engine shared by this pipeline and the reload script.
    local setdefs=$tmp/setdefs
    _fzf_complete_write_set_defs "$setdefs"
    local active_sets
    active_sets=$(_fzf_complete_valid_sets "${FZF_COMPLETE_FILTER_SETS_ACTIVE:-}" "$setdefs")
    _fzf_complete_exclude_engine > "$tmp/exclude_engine.sh"
    chmod +x "$tmp/exclude_engine.sh"

    # ----- build initial candidate list -----
    local excl_sh=""
    if [[ -n $active_sets || -n ${FZF_COMPLETE_EXCLUDE:-} || ${FZF_COMPLETE_GITIGNORE:-1} == 1 ]]; then
        excl_sh="$tmp/exclude_engine.sh"
    fi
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
    if [[ -n $excl_sh ]]; then
        "$excl_sh" "${nav_root:-$(pwd -P)}" "$active_sets" "$setdefs" \
            "$(_fzf_complete_effective_maxdepth)" < "$entries.raw" > "$entries.excl"
        mv -- "$entries.excl" "$entries.raw"
    fi

    _fzf_complete_apply_filter < "$entries.raw" | _fzf_complete_sort > "$tmp/records.pre"
    rm -f -- "$entries.raw"
    _fzf_complete_cap_records "$tmp/truncated" < "$tmp/records.pre" > "$tmp/records"
    rm -f -- "$tmp/records.pre"
    _fzf_complete_kind_filter "${FZF_COMPLETE_KIND_FILTER:-all}" < "$tmp/records" > "$entries"

    # ----- reload helper (hidden / subdirs / size / nav / kind / navigation) -----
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
    local initial_kind
    case ${FZF_COMPLETE_KIND_FILTER:-all} in dirs|files) initial_kind=${FZF_COMPLETE_KIND_FILTER} ;; *) initial_kind=all ;; esac
    cat > "$reload_sh" << RELOAD
#!/usr/bin/env bash
set +e
TMP="$tmp"
ENTRIES="\$TMP/entries"
RECORDS="\$TMP/records"
STATE="\$TMP/state"
STATUS="\$TMP/status"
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
KIND="$initial_kind"
SETS='$(printf '%s' "$active_sets")'
[[ -f \$STATE ]] && . "\$STATE"

case "\$ACTION" in
  sets)
    # alt-e: cycle the active set selection — next defined set not yet active
    # is added; when all are active, clear back to none. Rescan follows.
    all_sets=\$(cut -f1 "$setdefs" 2>/dev/null)
    for s in \$all_sets; do
      case " \$SETS " in *" \$s "*) ;; *) SETS="\${SETS:+\$SETS }\$s"; found=1; break ;; esac
    done
    if [[ -z \${found:-} ]]; then
      SETS=''
    fi
    ;;
  kind)
    # Cycle all → dirs → files → all; display-layer only, no rescan.
    case \$KIND in
      all)   KIND=dirs ;;
      dirs)  KIND=files ;;
      *)     KIND=all ;;
    esac
    case \$KIND in
      all)   cp -- "\$RECORDS" "\$ENTRIES" ;;
      dirs)  awk -F '\\t' '\$3 == "d"' "\$RECORDS" > "\$ENTRIES" ;;
      files) awk -F '\\t' '\$3 != "d"' "\$RECORDS" > "\$ENTRIES" ;;
    esac
    chip=''
    case \$KIND in
      dirs)  chip='[dirs]' ;;
      files) chip='[files]' ;;
    esac
    TRUNC=\$(cat -- "\$TMP/truncated" 2>/dev/null || echo 0)
    [[ \$TRUNC == 1 ]] && chip="\$chip\${chip:+ }[${FZF_COMPLETE_MAX_ENTRIES:-10000}+]"
    for s in \$SETS; do
      chip="\$chip\${chip:+ }set:\$s"
    done
    printf '%s' "\$chip" > "\$STATUS"
    SKIP_SCAN=1
    ;;
esac
SKIP_SCAN=\${SKIP_SCAN:-0}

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
    printf 'ROOT=%q\nHIDDEN=%q\nSCAN_SUBDIRS=%q\nMAXDEPTH=%q\nSHOW_SIZE=%q\nNAV=%q\nKIND=%q\nSETS=%q\n' \\
      "\$ROOT" "\$HIDDEN" "\$SCAN_SUBDIRS" "\$MAXDEPTH" "\$SHOW_SIZE" "\$NAV" "\$KIND" "\$SETS" > "\$STATE"
    # "inplace": fzf flips the size column itself via change-with-nth; the
    # script only persists state. Without the argument (old fzf, where the
    # bind is reload(... toggle-size)), fall through to the rescan path —
    # reload() REPLACES the list with this script's stdout, so the rows must
    # be reprinted there.
    [[ "\$ARG" == inplace ]] && exit 0
    ;;
  toggle-nav)
    if [[ \$NAV == 1 ]]; then NAV=0; else NAV=1; fi
    # No rescan needed; just persist state for left/right guards
    printf 'ROOT=%q\nHIDDEN=%q\nSCAN_SUBDIRS=%q\nMAXDEPTH=%q\nSHOW_SIZE=%q\nNAV=%q\nKIND=%q\nSETS=%q\n' \\
      "\$ROOT" "\$HIDDEN" "\$SCAN_SUBDIRS" "\$MAXDEPTH" "\$SHOW_SIZE" "\$NAV" "\$KIND" "\$SETS" > "\$STATE"
    exit 0
    ;;
  descend)
    # This invocation runs via transform(...): stdout must be fzf actions, not
    # the listing. When navigation mode is off (NAV=0) print the "ignore"
    # action so fzf does nothing at all — no reload, no clear-query, no cursor
    # move. When on, keep the classic chain (enter dir if the focused entry
    # is one, else re-list the current dir) followed by clear-query+first.
    if [[ -f \$TMP/sel ]]; then
      ARG=\$(cat "\$TMP/sel")
    fi
    ARG=\${ARG%/}
    if [[ \$NAV == 1 ]]; then
      if [[ -n \$ARG && -d \$ARG ]]; then
        ROOT=\$(cd -- "\$ARG" 2>/dev/null && pwd -P || printf '%s' "\$ARG")
      fi
      printf 'ROOT=%q\nHIDDEN=%q\nSCAN_SUBDIRS=%q\nMAXDEPTH=%q\nSHOW_SIZE=%q\nNAV=%q\nKIND=%q\nSETS=%q\n' \\
        "\$ROOT" "\$HIDDEN" "\$SCAN_SUBDIRS" "\$MAXDEPTH" "\$SHOW_SIZE" "\$NAV" "\$KIND" "\$SETS" > "\$STATE"
      printf 'reload(%q list)+clear-query+first\n' "\$0"
    else
      printf 'ignore\n'
    fi
    exit 0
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
      printf 'ROOT=%q\nHIDDEN=%q\nSCAN_SUBDIRS=%q\nMAXDEPTH=%q\nSHOW_SIZE=%q\nNAV=%q\nKIND=%q\nSETS=%q\n' \\
        "\$ROOT" "\$HIDDEN" "\$SCAN_SUBDIRS" "\$MAXDEPTH" "\$SHOW_SIZE" "\$NAV" "\$KIND" "\$SETS" > "\$STATE"
      printf 'reload(%q list)+clear-query+first\n' "\$0"
    else
      printf 'ignore\n'
    fi
    exit 0
    ;;
esac

if [[ \$SKIP_SCAN == 1 ]]; then
  # Display-layer action (kind lens): state written, no rescan — rows come
  # from ENTRIES as rewritten above. The display helpers below still run so
  # reload() receives the rows (reload() REPLACES the list with stdout; an
  # empty stdout would blank the list).
  printf 'ROOT=%q\nHIDDEN=%q\nSCAN_SUBDIRS=%q\nMAXDEPTH=%q\nSHOW_SIZE=%q\nNAV=%q\nKIND=%q\nSETS=%q\n' \\
    "\$ROOT" "\$HIDDEN" "\$SCAN_SUBDIRS" "\$MAXDEPTH" "\$SHOW_SIZE" "\$NAV" "\$KIND" "\$SETS" > "\$STATE"
else

ROOT=\$(cd -- "\$ROOT" 2>/dev/null && pwd -P || printf '%s' "\$ROOT")
printf 'ROOT=%q\nHIDDEN=%q\nSCAN_SUBDIRS=%q\nMAXDEPTH=%q\nSHOW_SIZE=%q\nNAV=%q\nKIND=%q\nSETS=%q\n' \\
  "\$ROOT" "\$HIDDEN" "\$SCAN_SUBDIRS" "\$MAXDEPTH" "\$SHOW_SIZE" "\$NAV" "\$KIND" "\$SETS" > "\$STATE"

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
      # Breadth-first order only matters when a cap can cut deep entries:
      # tag with %d and sort ONLY when cap enabled AND maxdepth >= 2.
      # (Depth-1 is trivially BFS; no-cap scans keep plain find order —
      # sorting them is pure startup delay.)
      local cap="${FZF_COMPLETE_MAX_ENTRIES:-10000}" capped=0
      [[ \$cap =~ ^[0-9]+\$ ]] && (( cap > 0 )) && capped=1
      if (( capped )) && (( maxdepth >= 2 )); then
        # shellcheck disable=SC2086
        find "\$ROOT" -mindepth 1 -maxdepth "\$maxdepth" \$type_expr \\
          -printf '%d\\t%T@\\t%s\\t%y\\t%p\\n' 2>/dev/null |
        sort -t \$'\\t' -k1,1n -s | cut -f2-
      else
        # shellcheck disable=SC2086
        find "\$ROOT" -mindepth 1 -maxdepth "\$maxdepth" \$type_expr \\
          -printf '%T@\\t%s\\t%y\\t%p\\n' 2>/dev/null
      fi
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

# Exclusions: named sets + native .gitignore (record-level engine)
if [[ -n \$SETS || -n "${FZF_COMPLETE_EXCLUDE:-}" || "${FZF_COMPLETE_GITIGNORE:-1}" == 1 ]]; then
  '$tmp/exclude_engine.sh' "\$ROOT" "\$SETS" '$setdefs' "\$MAXDEPTH" \\
    < "\$ENTRIES.raw" > "\$ENTRIES.excl" && mv "\$ENTRIES.excl" "\$ENTRIES.raw"
fi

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

# Cap the fresh scan at MAX_ENTRIES (flag: 1 = truncated), keep the unfiltered
# records for the kind lens, then apply the lens (persists across navigation).
cap_records() {
  local flag=\$1 cap="${FZF_COMPLETE_MAX_ENTRIES:-10000}" total
  if [[ ! \$cap =~ ^[0-9]+\$ ]] || (( cap == 0 )); then
    mv -- "\$RECORDS.raw" "\$RECORDS"
    printf 0 > "\$flag"
    return 0
  fi
  total=\$(wc -l < "\$RECORDS.raw")
  head -n "\$cap" "\$RECORDS.raw" > "\$RECORDS"
  rm -f "\$RECORDS.raw"
  if (( total > cap )); then printf 1 > "\$flag"; else printf 0 > "\$flag"; fi
  return 0
}
mv "\$ENTRIES" "\$RECORDS.raw"
cap_records "\$TMP/truncated"
rm -f "\$RECORDS.raw"
TRUNC=\$(cat -- "\$TMP/truncated" 2>/dev/null || echo 0)
case \$KIND in
  dirs)  awk -F '\\t' '\$3 == "d"' "\$RECORDS" > "\$ENTRIES" ;;
  files) awk -F '\\t' '\$3 != "d"' "\$RECORDS" > "\$ENTRIES" ;;
  *)     cp -- "\$RECORDS" "\$ENTRIES" ;;
esac
chip=''
case \$KIND in
  dirs)  chip='[dirs]' ;;
  files) chip='[files]' ;;
esac
for s in \$SETS; do
  chip="\$chip\${chip:+ }set:\$s"
done
[[ \$TRUNC == 1 ]] && chip="\$chip\${chip:+ }[${FZF_COMPLETE_MAX_ENTRIES:-10000}+]"
printf '%s' "\$chip" > "\$STATUS"

# Prune the selection mirror to paths still listed (marks can survive a
# reload in fzf; their records must stay joinable for the size total).
if [[ -f \$TMP/selset ]]; then
  awk -F '\\t' 'NR==FNR { ok[\$4]=1; next } (\$0 in ok)' "\$ENTRIES" "\$TMP/selset" > "\$TMP/selset.n" \\
    && mv "\$TMP/selset.n" "\$TMP/selset"
  [[ -s \$TMP/selset ]] || : > "\$TMP/selset"
fi

fi   # SKIP_SCAN — both branches fall through to the shared display below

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
names() {  local full="${FZF_COMPLETE_SHOW_FULL_PATH:-0}"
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
    paste "\$tmp_out" "\$tmp_kind" | awk -F '\\t' '{ n=\$1; k=\$2; if (k=="d" && n!~/\/\$/ && n!=".") printf "%s/\\n", n; else printf "%s\\n", n }'
  else
    paste "\$tmp_rel" "\$tmp_kind" | awk -F '\\t' '{
      n=\$1; k=\$2
      if (k=="d" && n!~/\/\$/ && n!=".") n = n "/"
      if (k == "d") printf "\033[1;34m%s\033[0m\\n", n
      else if (k == "l") printf "\033[1;36m%s\033[0m\\n", n
      else printf "%s\\n", n
    }'
  fi
  rm -f -- "\$tmp_rel" "\$tmp_kind" "\$tmp_out"
}

# Always 4 columns (age size name path) so change-with-nth can hide size.
paste <(cut -f1 "\$ENTRIES" | agefmt) <(cut -f2 "\$ENTRIES" | fmtsize) <(names) <(cut -f4 "\$ENTRIES")

RELOAD
    chmod +x "$reload_sh"

    # Initial navigation / toggle state
    printf 'ROOT=%q\nHIDDEN=%q\nSCAN_SUBDIRS=%q\nMAXDEPTH=%q\nSHOW_SIZE=%q\nNAV=%q\nKIND=%q\nSETS=%q\n' \
        "${nav_root:-.}" "$show_hidden" "$initial_scan" "$initial_maxdepth" \
        "${FZF_COMPLETE_SHOW_SIZE:-0}" "${FZF_COMPLETE_NAVIGATION:-0}" "$initial_kind" \
        "$active_sets" > "$tmp/state"
    # Initial status chips: kind lens + active sets + truncation marker
    local init_chip
    init_chip=$(_fzf_complete_kind_status "$initial_kind")
    local s
    for s in $active_sets; do
        init_chip="${init_chip:+$init_chip }set:$s"
    done
    [[ $(cat "$tmp/truncated" 2>/dev/null || echo 0) == 1 ]] && \
        init_chip="${init_chip:+$init_chip }[${FZF_COMPLETE_MAX_ENTRIES:-10000}+]"
    printf '%s' "$init_chip" > "$tmp/status"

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
        # change-with-nth cycles size on/off in place (fzf >= 0.70); also
        # persist SHOW_SIZE for reload consistency. On older fzf the whole
        # bind list would be REJECTED at startup ("unknown action"), so the
        # bind degrades to a rescan-style reload that recomputes the rows.
        if _fzf_complete_fzf_supports_cwn; then
            binds+=("${FZF_COMPLETE_BIND_TOGGLE_SIZE}:change-with-nth(1,2,3|1,3)+execute-silent($reload_sh toggle-size inplace)")
        else
            binds+=("${FZF_COMPLETE_BIND_TOGGLE_SIZE}:reload($reload_sh toggle-size)")
        fi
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

    if [[ -n ${FZF_COMPLETE_BIND_KIND_FILTER:-} ]]; then
        # all → dirs → files → all; display-layer lens, no rescan
        binds+=("${FZF_COMPLETE_BIND_KIND_FILTER}:reload($reload_sh kind)")
        header_bits+=("${FZF_COMPLETE_BIND_KIND_FILTER}:kind")
    fi

    if [[ -n ${FZF_COMPLETE_BIND_SETS_CYCLE:-} && -s $setdefs ]]; then
        # Add the next defined set; once all are active, clear back to none.
        # Rescan-type action: exclusions run at scan level.
        binds+=("${FZF_COMPLETE_BIND_SETS_CYCLE}:reload($reload_sh sets)+top")
        header_bits+=("${FZF_COMPLETE_BIND_SETS_CYCLE}:sets")
    fi

    # alt-a select-all is bound ONCE, further below, via the truncation guard
    # (transform chain) — a plain select-all bind here would make fzf run both
    # chains on the same keypress and defeat the guard. The header bit is
    # still collected here so the cheat sheet shows it.
    if [[ -n ${FZF_COMPLETE_BIND_SELECT_ALL:-} ]]; then
        header_bits+=("${FZF_COMPLETE_BIND_SELECT_ALL}:all")
    fi

    if [[ -n ${FZF_COMPLETE_BIND_DESELECT_ALL:-} ]]; then
        binds+=("${FZF_COMPLETE_BIND_DESELECT_ALL}:deselect-all+execute-silent('$tmp/sel_sync.sh')")
        header_bits+=("${FZF_COMPLETE_BIND_DESELECT_ALL}:none")
    fi

    # --- selection mirror: tab/btab write marked paths for the info line ---
    # fzf expands {+4} to the marked field-4 values (all marked rows, or the
    # focused row when nothing is marked), which is exactly the set the
    # selset mirror must hold after a plain toggle. Wrapping the built-ins
    # keeps single-key toggles cheap (one execute-silent per keypress) and
    # lets the size total update live in the info line.
    if [[ ${FZF_COMPLETE_SELECTION_FEEDBACK:-1} == 1 ]]; then
        _fzf_complete_sel_sync_script "$tmp" > "$tmp/sel_sync.sh"
        chmod +x "$tmp/sel_sync.sh"
        local mark=${FZF_COMPLETE_BIND_TOGGLE_MARK:-tab}
        local mark_up=${FZF_COMPLETE_BIND_TOGGLE_MARK_UP:-btab}
        if [[ -n $mark ]]; then
            binds+=("${mark}:toggle+execute-silent('$tmp/sel_sync.sh' {+4})")
        fi
        if [[ -n $mark_up ]]; then
            binds+=("${mark_up}:toggle-up+execute-silent('$tmp/sel_sync.sh' {+4})")
        fi
    # Select-all guard: on a truncated list, selecting everything would accept
    # entries the user cannot see. transform() reads the truncation flag at
    # keypress time and downgrades select-all to ignore while it is set; the
    # mirror sync rides the same chain so the info line stays truthful.
    if [[ -n ${FZF_COMPLETE_BIND_SELECT_ALL:-} ]]; then
        cat > "$tmp/sa_guard.sh" << GUARD
#!/usr/bin/env bash
if grep -q 1 '$tmp/truncated' 2>/dev/null; then
  printf 'ignore'
elif [[ ${FZF_COMPLETE_SELECTION_FEEDBACK:-1} == 1 ]]; then
  printf 'select-all+execute-silent(%q {+4})' '$tmp/sel_sync.sh'
else
  printf 'select-all'
fi
GUARD
        chmod +x "$tmp/sa_guard.sh"
        binds+=("${FZF_COMPLETE_BIND_SELECT_ALL}:transform($tmp/sa_guard.sh)")
    fi
    fi

    # Always install ascend/descend. When NAV=0 (navigation mode off) left/right
    # must be inert: they must not clear the query nor move the cursor. The old
    # binding ran reload($reload_sh ...)+clear-query+first — the reload no-ops
    # when NAV=0, but clear-query+first still ran unconditionally. Now the
    # whole chain is decided by transform(...), which re-reads the NAV state at
    # keypress time and prints the "ignore" action when navigation is off (or
    # the focused entry is not a directory), or the full
    # reload+clear-query+first chain when it should really navigate.
    # The focused path is written to $tmp/sel by execute-silent first, so the
    # path itself never appears inside the transform(...) expression (quoting
    # of exotic file names stays the shell's problem, not fzf's parser's).
    local dk=${FZF_COMPLETE_BIND_DESCEND:-right}
    local ak=${FZF_COMPLETE_BIND_ASCEND:-left}
    local descend_action="execute-silent(printf %s {$path_field} > '$tmp/sel')+transform($reload_sh descend)"
    local ascend_action="transform($reload_sh ascend)"
    if [[ -n $dk ]]; then
        binds+=("${dk}:${descend_action}")
        header_bits+=("${dk}:descend")
    fi
    if [[ -n $ak ]]; then
        binds+=("${ak}:${ascend_action}")
        header_bits+=("${ak}:ascend")
    fi

    # alt-h help: a bindings cheat sheet built from the active header bits,
    # toggled with change-header. The first header is the user's HELP (or
    # empty); the second is the cheat sheet. Must be appended to binds BEFORE
    # the fzf_args loop below — anything added after the loop never reaches fzf.
    # The sheet wraps at the terminal width into multiple header lines (real
    # newline bytes; fzf renders them as separate lines) so nothing is cut off
    # on narrow terminals. When COLUMNS is unknown, 80 is assumed.
    if [[ -n ${FZF_COMPLETE_BIND_HELP:-} ]]; then
        local width=${COLUMNS:-80}
        [[ $width =~ ^[0-9]+$ ]] || width=80
        (( width < 40 )) && width=40
        local help_sheet="" bit cur_len=0 bit_len
        for bit in "${header_bits[@]}"; do
            bit_len=$(( ${#bit} + 2 ))
            if (( cur_len > 0 && cur_len + bit_len > width )); then
                help_sheet+=$'\n'"${bit}"
                cur_len=$bit_len
            else
                help_sheet+="${cur_len:+  }${bit}"
                cur_len=$(( cur_len + bit_len ))
            fi
        done
        # Escape the default help sheet for the shell inside change-header.
        # The newline bytes stay REAL: fzf renders literal "\n" text as-is,
        # but raw newlines in the bind value become actual header lines.
        help_sheet=${help_sheet//\\/\\\\}
        help_sheet=${help_sheet//\"/\\\"}
        help_sheet=${help_sheet//\$/\\\$}
        local user_header=${FZF_COMPLETE_HELP:-}
        user_header=${user_header//\\/\\\\}
        user_header=${user_header//\"/\\\"}
        user_header=${user_header//\$/\\\$}
        if [[ -n $user_header ]]; then
            binds+=("${FZF_COMPLETE_BIND_HELP}:change-header(\"$user_header\"|\"$help_sheet\"|)")
        else
            binds+=("${FZF_COMPLETE_BIND_HELP}:change-header(\"$help_sheet\"|)")
        fi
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
    # ----- info line: prompt · persistent status chips · counts · selection -----
    _fzf_complete_info_script "$tmp" > "$tmp/info_cmd.sh"
    chmod +x "$tmp/info_cmd.sh"
    fzf_args+=(--info-command "$tmp/info_cmd.sh")
    : > "$tmp/selset"
    : > "$tmp/status"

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

    # Replace the entire current token (left of cursor + any continuation
    # that was part of the same word), then append the remainder of the line.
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
