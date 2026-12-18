# Navigation

Navigation is on at start. Press `Alt-N` inside fzf, or set
`FZF_COMPLETE_NAVIGATION=0`, to turn it off.

- `Right` enters the focused directory when it is a directory. On a file it
  lists the current directory again.
- `Left` goes to the parent directory.

When navigation is off, the right and left binds print `ignore`. They do not
reload, do not clear the query and do not move the cursor.

The right bind stores the focused display index in `$FZF_COMPLETE_TMP/sel`.
`fcb-reload descend` resolves that index to a path with the entries file,
updates `ROOT` in the state file, then returns the fzf actions
`reload(fcb-reload list)+clear-query+first`. The reload calls the same list
builder as the first open.

On descend or ascend the typed prefix is cleared. fzf uses the saved state
file (`MODE`, `ROOT`, `PREFIX`, `HIDDEN`, `SCAN`, `DEPTH`, `KIND`,
`SHOW_SIZE`, `NAV`, `SETS`). Marks are stored separately in `picked`, so they
survive navigation and bookmark jumps.

## Bookmarks

`Alt-M` appends the current `ROOT` directory to the bookmarks file. `Alt-R`
removes the current `ROOT` directory, or the focused bookmark while the
bookmarks list is open. `Alt-'` sets `MODE=bookmarks` and reloads the list
with one row per saved directory. `Enter` on a bookmark sets `ROOT` to that
folder, sets `MODE=files`, and reloads the file list. `Escape` returns to the
files list without choosing, and `Alt-'` also toggles back.
