# Navigation and bookmarks

## Descend and ascend

Navigation is on at start (`FCB_NAVIGATION=1`). `Alt-N` toggles it for the session.

- `Right` enters the focused entry when it is a directory. On a file it reloads the current directory.
- `Left` goes to the parent directory. At `/` it stays at `/`.

Descend and ascend clear the typed prefix, keep marks, and reload the list with the query cleared. The cursor goes to the remembered entry when there is one, otherwise to the first row.

When navigation is off, `Right` and `Left` do nothing.

## Cursor memory

For `fs` and `git`, the picker remembers the focused entry per directory for the current session:

- Leaving a directory with `Right` or `Left` stores the focused entry for that directory.
- Entering a directory you have visited before puts the cursor on the stored entry.
- Going back up puts the cursor on the directory you just left.
- First visit starts at the first row.

The load hook `load:transform(fcb __cursor load)` returns `pos(N)`, `first`, or `ignore`. See [Named sources, leader keys and project config](sources.md).

## Bookmarks

Bookmarks live in one file, `FCB_BOOKMARKS` (default `${XDG_DATA_HOME:-~/.local/share}/fzf-complete/bookmarks`). Each line is one absolute directory path. The parent directory is created when the file is first written. This port uses the simple plain-path format.

- `Alt-M` adds the current scan root. Duplicates are not added. The info line shows `bookmarked: <path>` or `already bookmarked: <path>`.
- `Alt-R` removes the current scan root from the file. The info line shows `removed: <path>` or `not bookmarked: <path>`.
- `Alt-L` opens the bookmarks list; `Alt-'` also works. The list shows saved directories with full paths and the info line shows `bookmarks`.

In the bookmarks list:

- `Enter` makes the focused bookmark the new scan root, returns to the files list, and clears the prefix.
- `Esc` returns to the files list without choosing.
- `Alt-L` and `Alt-'` toggle back to the files list.
- `Alt-R` removes the focused bookmark and reloads the list.
- `Alt-M` does nothing.
- `Tab` does not mark bookmark rows.

Marks made in earlier directories stay active when you change directory or jump to a bookmark. They are stored by path in the session's `picked` file.

If leader keys are configured, `Enter` and `Esc` go through the leader handler; bookmark jumping still works inside the bookmarks list.

## Directory history

The session keeps a history of the directories you visit in `dir_history` in the session state: one absolute path per entry, newest first, repeated visits kept, at most 100 entries. Descend, ascend, bookmark jumps, and history jumps all add the new scan root. The history is cleared when the session ends.

`Alt-H` (`FCB_BIND_HISTORY`) opens a nested fzf list of the history. `Enter` makes the chosen directory the scan root, returns to the files list, and reloads it. `Esc` returns to the picker without a change. The chosen directory moves to the top of the history.
