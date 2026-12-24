# fcb-fd-defaults.bash — defaults for the fd plugin.
# Set once at script start. Empty config values stay empty.

# Per-plugin preview window. FCB_PREVIEW_WINDOW is the shared fallback.
: "${FCB_FD_PREVIEW_WINDOW=${FCB_PREVIEW_WINDOW-}}"

# fd executable name or path. When "fd" is missing, the source tries fdfind.
: "${FCB_FD_BIN=fd}"

# The fd plugin sorts alphabetically, not by mtime. Directories stay first by
# default through FCB_DIRS_FIRST from the fs plugin.
: "${FCB_SORT_MODE=alpha}"
