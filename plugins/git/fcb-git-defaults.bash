# fcb-git-defaults.bash — defaults for the git plugin options.
# Set once at script start. Empty config values stay empty.

# Per-plugin preview window. FCB_PREVIEW_WINDOW is the shared fallback.
: "${FCB_GIT_PREVIEW_WINDOW=${FCB_PREVIEW_WINDOW-}}"

# Include untracked files unless excluded. Alt-U toggles this for the session.
: "${FCB_GIT_UNTRACKED=1}"

# Show the two-character git status column (git-status behaviour).
: "${FCB_GIT_SHOW_STATUS=1}"

# Keep unchanged tracked files when the status column is shown.
: "${FCB_GIT_SHOW_CLEAN=1}"

# Key that toggles tracked files and tracked plus untracked files.
: "${FCB_BIND_GIT_UNTRACKED=alt-u}"
