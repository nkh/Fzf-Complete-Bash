# git.bash — shell recipe for the git plugin.
#
# This file is sourced by fcb-complete.bash when the core is sourced. It
# defines user-facing functions. It does not load plugin hooks by itself.
#
# fcb_git:
#   Switch this shell to the git plugin without editing the user config file.
#   The setting is kept as an environment override, so it also wins over the
#   config file on later reloads. Use fcb_use_plugin fs to switch back, or
#   start a new shell to return to the config file value.

fcb_git() {
    fcb_use_plugin git
}
