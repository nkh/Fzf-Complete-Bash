# Usage

Type a full or partial path, then press `Ctrl-F`.

| Token | What is listed |
| --- | --- |
| *(empty)* | current directory, one level |
| `dir/` | entries in `dir` |
| `dir/foo` | entries in `dir` whose name starts with `foo` |
| `~/doc` | `~/` is expanded before the scan |
| `$HOME/doc` | `$VAR` is expanded before the scan |
| `dir/*.txt` | pattern is passed to `find -name` |

Command substitution (`$(...)` and backticks) is not expanded and not
executed. The token is returned unchanged.

## Selecting and inserting

- `Tab` toggles a mark. Marks stay active when you change directory.
- `Shift-Tab` toggles a mark and moves up.
- `Alt-A` marks all matches. `Alt-Shift-A` clears all marks.
- `Enter` inserts all marked paths. If nothing is marked, it inserts the focused entry.
- Marked rows use fzf's default selection marker.
- `Alt-M` saves the directory you are currently browsing to the bookmarks file.
- `Alt-R` removes the current directory from the bookmarks file.
- `Alt-'` shows saved directories. Choose one with `Enter` to jump there and continue selecting files. Press `Escape` to return to the files list without choosing. `Alt-'` also returns to the files list.
- Directories are inserted with a trailing `/` and no trailing space.
- Files are inserted with a trailing space.
- Multiple items are separated by one space.
- Inserted paths are shell-quoted as needed.

The inserted path is relative to `$PWD` when it is under `$PWD`. Otherwise
the absolute path is used. Set `FZF_COMPLETE_INSERT_FULL_PATH=1` to always
insert the absolute path.

## Printing paths with fcb

`fcb [DIR]` opens the picker and prints the selected paths to stdout, one
absolute path per line. Use it in scripts and command substitutions:

```sh
vim "$(fcb)"
cd "$(fcb ~/projects)"
mapfile -t files < <(fcb)
```

`fcb` prints paths. It cannot insert them into the command line that started
it. Press `Ctrl-F` to insert paths into the line you are typing.

## Directory bookmarks

`Alt-M` appends the current listing directory to `FZF_COMPLETE_BOOKMARKS`
(default `${XDG_DATA_HOME:-~/.local/share}/fzf-complete/bookmarks`). Duplicate
entries are not added. `Alt-R` removes the current listing directory from the
file.

`Alt-'` switches the list to the saved directories. The info line shows
`bookmarks`. Press `Enter` on a bookmark to make it the new listing directory
and return to files. Press `Escape` to return to the files list without
choosing, or press `Alt-'` again. Press `Alt-R` on a bookmark to remove it
from the file. Marked files from other directories remain marked, so you can
combine files from different folders in one command line.
