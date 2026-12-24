# fcb-rg-defaults.bash — defaults for the rg plugin options.
# Set once at script start. Empty config values stay empty.

# --- search ---
: "${FCB_RG_PATTERN=}"
: "${FCB_RG_LIVE=0}"
: "${FCB_RG_PATH=}"
: "${FCB_RG_CASE=smart}"
: "${FCB_RG_FIXED=0}"
: "${FCB_RG_WORD=0}"
: "${FCB_RG_GLOB=}"
: "${FCB_RG_TYPE=}"
: "${FCB_RG_HIDDEN=0}"
: "${FCB_RG_NO_IGNORE=0}"
: "${FCB_BIND_TOGGLE_GITIGNORE=alt-i,alt-I}"
: "${FCB_RG_FOLLOW=0}"
: "${FCB_RG_MULTILINE=0}"
: "${FCB_RG_MAX_LINES=0}"
: "${FCB_RG_ONE_PER_FILE=1}"
: "${FCB_RG_MAX_COLS=240}"
: "${FCB_RG_EXTRA_ARGS=}"
: "${FCB_RG_BIN=rg}"

# --- display and result ---
: "${FCB_RG_COLOR=1}"
: "${FCB_RG_COLUMN=1}"
: "${FCB_RG_RELATIVE=1}"
: "${FCB_RG_RESULT_FORMAT=path}"
: "${FCB_RG_SEPARATOR=:}"
: "${FCB_RG_DEDUPE=1}"

# --- fzf match highlight ---
: "${FCB_MATCH_COLOR=#FE9F14}"

# --- preview and info ---
: "${FCB_RG_PREVIEW=1}"
# FCB_RG_PREVIEW_WINDOW default comes from scripts/lib/fcb-preview-defaults.bash.
: "${FCB_RG_PREVIEW_CONTEXT=10}"
: "${FCB_RG_PREVIEW_HIGHLIGHT=bat}"
: "${FCB_RG_INFO=1}"

# --- bindings ---
: "${FCB_RG_BIND_RELOAD=ctrl-r}"
: "${FCB_RG_BIND_PROMPT=alt-/}"
: "${FCB_RG_BIND_PREVIEW=alt-v}"
: "${FCB_RG_BIND_CONTEXT=alt-c}"
: "${FCB_RG_BIND_ONE_PER_FILE=alt-o}"

# --- filesystem jump integration ---
: "${FCB_RG_JUMP_BIND=alt-/}"
: "${FCB_RG_JUMP_CLEAR_QUERY=1}"
