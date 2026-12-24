# fcb-template-defaults.bash — defaults for the template plugin options.
#
# WHEN: Sourced by the entry config and by every helper script, so a helper
#       also works when it runs alone.
# GETS: The environment and any earlier config values.
# DOES: Sets a default only when the variable is unset. A value from the user
#       config or the environment always wins. An empty value stays empty.
# RETURNS: Nothing on stdout. Sets FCB_* variables.

# --- preview ---
# Per-plugin preview window. FCB_PREVIEW_WINDOW is the shared fallback.
: "${FCB_TEMPLATE_PREVIEW_WINDOW=${FCB_PREVIEW_WINDOW-}}"

# --- sample plugin options ---
# Add your own FCB_TEMPLATE_* options here with a short comment each.
: "${FCB_TEMPLATE_MODE=default}"
: "${FCB_TEMPLATE_LIMIT=100}"
: "${FCB_TEMPLATE_TOGGLE=0}"

# --- sample key binding (empty value = disabled) ---
: "${FCB_BIND_TEMPLATE_ACTION=}"
