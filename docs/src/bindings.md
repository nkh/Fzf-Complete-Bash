# Key bindings

Each binding is set by a `FZF_COMPLETE_BIND_*` variable. Set it to an empty
string to disable the binding. Inside fzf, `Alt-?` toggles a short cheat
sheet of the active bindings.

| Variable | Default | Action |
| --- | --- | --- |
| `FZF_COMPLETE_BIND_KEY` | `\C-f` | Bash key that opens the widget |
| `FZF_COMPLETE_BIND_TOGGLE_HIDDEN` | `alt-.` | show/hide dotfiles and rescan |
| `FZF_COMPLETE_BIND_TOGGLE_SUBDIRS` | `alt-d` | toggle deep scan and rescan |
| `FZF_COMPLETE_BIND_TOGGLE_PREVIEW` | `alt-v` | show/hide preview |
| `FZF_COMPLETE_BIND_TOGGLE_SIZE` | `alt-z` | show/hide size column in place |
| `FZF_COMPLETE_BIND_TOGGLE_HEIGHT` | `alt-h` | swap height with `100%` |
| `FZF_COMPLETE_BIND_KIND_FILTER` | `alt-f` | cycle lens: all, dirs, files |
| `FZF_COMPLETE_BIND_SETS_CYCLE` | `alt-e` | cycle active named filter sets |
| `FZF_COMPLETE_BIND_TOGGLE_NAV` | `alt-n` | enable/disable navigation |
| `FZF_COMPLETE_BIND_HELP` | `alt-?` | toggle cheat-sheet header |
| `FZF_COMPLETE_BIND_SELECT_ALL` | `alt-a` | mark all matches |
| `FZF_COMPLETE_BIND_DESELECT_ALL` | `alt-A` | clear all marks |
| `FZF_COMPLETE_BIND_BOOKMARK_ADD` | `alt-m` | bookmark the current directory |
| `FZF_COMPLETE_BIND_BOOKMARK_REMOVE` | `alt-r` | remove the current directory from bookmarks; in the bookmarks list, remove the focused bookmark |
| `FZF_COMPLETE_BIND_BOOKMARKS` | `alt-'` | open bookmarks; `Enter` jumps to the chosen directory, `Escape` returns to files |
| `FZF_COMPLETE_BIND_DESCEND` | `right` | enter the selected directory |
| `FZF_COMPLETE_BIND_ASCEND` | `left` | go to the parent directory |
| `FZF_COMPLETE_BIND_TOP` | `alt-t` | jump to the first match |
| `FZF_COMPLETE_BIND_BOTTOM` | `alt-b` | jump to the last match (overrides fzf `backward-word`) |
| `FZF_COMPLETE_BIND_TOGGLE_MARK` | `tab` | toggle mark (persists across directories) and move down |
| `FZF_COMPLETE_BIND_TOGGLE_MARK_UP` | `btab` | toggle mark and move up |

While the bookmarks list is open, `Enter` jumps to the focused bookmark
directory and `Escape` returns to the files list without choosing. `Alt-'`
toggles back too. In files mode `Enter` accepts the completion and `Escape`
closes the widget.

`Alt-H` cannot change the height of a running fzf. The binding aborts fzf
with a marker, the widget swaps the one height value between
`FZF_COMPLETE_HEIGHT` and `100%`, then opens fzf again with the same query
in the current directory. Press `Alt-H` again to return from `100%` to the
previous height.

The size toggle uses `change-with-nth` and `execute-silent`. It needs
fzf 0.70 or newer. There is no runtime version probe.
