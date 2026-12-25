# fcb-fs-defaults.bash — defaults for the filesystem plugin options.
# Set once at script start. Empty config values stay empty.
# Values set by the user config or the environment always win.

# --- listing ---
: "${FCB_START_ROOTS=}"
: "${FCB_SHOW_HIDDEN=1}"
: "${FCB_MAXDEPTH=1}"
: "${FCB_SCAN_SUBDIRS=0}"
: "${FCB_SUBDIRS_DEPTH=5}"
: "${FCB_FIND_TYPE=fdl}"
: "${FCB_IGNORE_JUNK=1}"
: "${FCB_JUNK=.git node_modules}"
: "${FCB_EXCLUDE=}"
: "${FCB_GITIGNORE=1}"
: "${FCB_FILTER_SETS_ACTIVE=}"

# --- display and insertion ---
: "${FCB_DIRS_FIRST=1}"
: "${FCB_COLOR=1}"
: "${FCB_FORCE_COLOR=0}"
: "${FCB_PALETTE=default}"
: "${FCB_ASCII=0}"
: "${FCB_FOOTER_SEPARATOR=}"

# Status column colour palette. Letters stay plain text in every palette.
case $FCB_PALETTE in
    high-contrast)
        FCB_STATUS_COLOR_CLEAN=$'\033[37m'
        FCB_STATUS_COLOR_CHANGED=$'\033[1;93m'
        FCB_STATUS_COLOR_ADDED=$'\033[1;92m'
        FCB_STATUS_COLOR_DELETED=$'\033[1;91m'
        FCB_STATUS_COLOR_RENAMED=$'\033[1;96m'
        ;;
    *)
        FCB_STATUS_COLOR_CLEAN=$'\033[2m'
        FCB_STATUS_COLOR_CHANGED=$'\033[33m'
        FCB_STATUS_COLOR_ADDED=$'\033[32m'
        FCB_STATUS_COLOR_DELETED=$'\033[31m'
        FCB_STATUS_COLOR_RENAMED=$'\033[36m'
        ;;
esac
: "${FCB_KIND_FILTER=all}"
: "${FCB_SHOW_SIZE=0}"
: "${FCB_SHOW_TITLE=1}"
: "${FCB_SHOW_FULL_PATH=0}"
: "${FCB_INSERT_FULL_PATH=0}"
: "${FCB_PATH_WIDTH=auto}"
: "${FCB_PATH_MARGIN=24}"
: "${FCB_PATH_TILDE=1}"

# --- preview ---
# Per-plugin preview window. FCB_PREVIEW_WINDOW is the shared fallback.
: "${FCB_FS_PREVIEW_WINDOW=${FCB_PREVIEW_WINDOW-}}"
: "${FCB_PREVIEW_FILE=}"
: "${FCB_PREVIEW_DIR=}"
# Keep the braces literal: ${VAR=...} ends at the first unescaped '}'.
if [[ -z ${FCB_PREVIEW_BINARY+x} ]]; then
    FCB_PREVIEW_BINARY='file -- {}; stat -- {}'
fi

# --- navigation and bookmarks ---
: "${FCB_NAVIGATION=1}"
: "${FCB_BOOKMARKS=${XDG_DATA_HOME:-$HOME/.local/share}/fzf-complete/bookmarks}"

# --- key bindings (empty = disabled) ---
: "${FCB_BIND_TOGGLE_HIDDEN=alt-.}"
: "${FCB_BIND_TOGGLE_GITIGNORE=alt-i,alt-I}"
: "${FCB_BIND_TOGGLE_SUBDIRS=alt-d}"
: "${FCB_BIND_TOGGLE_PREVIEW=alt-v}"
: "${FCB_BIND_TOGGLE_PREVIEW_ZOOM=alt-z}"
# FCB_PREVIEW_ZOOM_WINDOW default comes from scripts/lib/fcb-preview-defaults.bash.
: "${FCB_PREVIEW_ZOOM_NORMAL_WINDOW=}"
: "${FCB_BIND_TOGGLE_SIZE=alt-s}"
: "${FCB_BIND_KIND_FILTER=alt-k}"
: "${FCB_BIND_SETS_CYCLE=alt-e}"
: "${FCB_BIND_TOGGLE_NAV=alt-n}"
: "${FCB_BIND_SELECT_ALL=alt-a}"
: "${FCB_BIND_DESELECT_ALL=alt-A}"
: "${FCB_BIND_TOP=alt-t}"
: "${FCB_BIND_BOTTOM=alt-b}"
: "${FCB_BIND_BOOKMARK_ADD=alt-m}"
: "${FCB_BIND_BOOKMARK_REMOVE=alt-r}"
[[ -n ${FCB_BIND_BOOKMARKS+x} ]] || FCB_BIND_BOOKMARKS="alt-l,alt-'"
: "${FCB_BIND_HISTORY=alt-h}"
: "${FCB_BIND_DESCEND=right}"
: "${FCB_BIND_ASCEND=left}"
: "${FCB_BIND_TOGGLE_MARK=tab}"
: "${FCB_BIND_TOGGLE_MARK_UP=btab}"

# --- switch to the rg plugin (rg) ---
: "${FCB_RG_JUMP_BIND=alt-/}"

# --- source switching and leader keys (empty = disabled) ---
: "${FCB_SOURCE_TOGGLE=}"
: "${FCB_BIND_SOURCE_TOGGLE=alt-o}"
: "${FCB_BIND_SOURCE_CYCLE=alt-c}"
: "${FCB_BIND_SOURCE_PICKER=alt-C}"
: "${FCB_LEADER=}"
: "${FCB_LEADER_BINDINGS=}"
