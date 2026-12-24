# Introduction

`fzf-complete` gives Bash fuzzy, multi-select path completion. Press `Ctrl-F` on a path word to pick files or directories with fzf and insert them into the command line. The `fcb` command runs the same picker from a script and prints the selected paths.

![fzf-complete picker](screenshot-preview.png)

The picker shows paths in the directory under the cursor, with a preview and an info line on the right.

The core file, `fcb-complete.bash`, is small. It owns the fzf call, config loading, hooks, context variables, the word span, and cleanup. Plugins own discovery, display, state, key bindings, and insertion text.

A record has three tab-separated fields: display, return, and user data. Core shows field 1, returns field 2, and sends field 2 to the result hook. The result hook prints the text to insert or print.

Several plugins ship with the project:

- The **filesystem plugin** gives filesystem completion.
- The **fd plugin** lists files with fd-find and sorts alphabetically.
- The **git plugin** lists files and directories known to git, with the git status column shown by default.
- The **rg plugin** searches file contents with ripgrep.

Core knows only six hooks. A plugin sets those hooks and its options in one config entry file.

Read [Overview](overview.md) next.
