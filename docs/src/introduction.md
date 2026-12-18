# fzf-complete

Fuzzy, multi-select path completion for Bash. Press `Ctrl-F` in an interactive
shell to pick files or directories with fzf and insert them into the command
line.

The core library (`fzf-complete.bash`) is about 300 lines. It uses one GNU
`find` process for each listing, keeps plain records in an entries file, and
shows four display fields to fzf: age, size, name and index.

Main properties:

- Depth is one level by default. Deep scan is a toggle.
- There is no result cap. The list is never truncated.
- Paths are looked up from the entries file by index when you accept.
- Colour is optional and applies to the name column only.
- Static helper scripts are installed once. The widget writes no scripts.

Read [Installation](installation.md) next.
