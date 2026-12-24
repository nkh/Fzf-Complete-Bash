# Preview and info line

## Preview window

The preview opens on the right at 50% width with wrapping. Set `FCB_PREVIEW=0` to start with the preview hidden. `Alt-V` toggles it during the session.

`Alt-Shift-Z` (`FCB_BIND_TOGGLE_PREVIEW_ZOOM`) zooms the preview to `FCB_PREVIEW_ZOOM_WINDOW` (default `right:85%:wrap`). Press it again to return to `right:65%:wrap`.

`Alt-Shift-X` (`FCB_BIND_FLIP_PREVIEW`) flips the preview between the side and the bottom, keeping the size and flags. `right` becomes `down`, `left` becomes `up`, and the reverse. It works in every mode.

The default preview command depends on the entry:

| Entry       | Default command                                                                                                       |
| ---         | ---                                                                                                                   |
| Directory   | `tree -L 2 -a -C -- "$1"` when `tree` is on `PATH`, otherwise `ls -la -- "$1"`                                        |
| Text file   | `bat --style=plain --color=always --line-range=:200 -- "$1"` when `bat` is on `PATH`, otherwise `head -n 200 -- "$1"` |
| Binary file | `file -- "$1"; stat -- "$1"`                                                                                          |

A file is treated as binary when `file --mime <path>` reports `charset=binary`. If `file` is not available or fails, the file is treated as text.

In the `rg` plugin the preview shows the matching file around the match line with context lines. Its window is `FCB_RG_PREVIEW_WINDOW` (default `down:50%:wrap`), so `Alt-Shift-X` flips it to `right:50%:wrap`, the context starts at `FCB_RG_PREVIEW_CONTEXT` (default 10), and `Alt-C` cycles the context through 3, 6, 15, 30. `FCB_RG_PREVIEW=0` starts with it hidden.

## Where the default preview size and position are set

The three window defaults live in `classic-go/preview_defaults.go`.

- **fs and git modes:** `defaultFSPreviewWindow` in `classic-go/preview_defaults.go`. The default is `right:65%:wrap`. `FCB_PREVIEW=0` appends `:hidden`.
- **rg mode:** `FCB_RG_PREVIEW_WINDOW` in `classic-go/config.go`, default `defaultRgPreviewWindow` (`down:50%:wrap`).
- **Zoom size:** `FCB_PREVIEW_ZOOM_WINDOW` in `classic-go/config.go`, default `defaultPreviewZoomWindow` (`right:85%:wrap`).
- **Window height and layout:** `FCB_HEIGHT`, `FCB_LAYOUT`, and `FCB_BORDER` in `classic-go/config.go`.

## Custom preview commands

Set one or more of these variables to replace the defaults:

```sh
FCB_PREVIEW_FILE='sed -n "1,80p" "$1"'
FCB_PREVIEW_DIR='ls -lh "$1"'
FCB_PREVIEW_BINARY='file "$1"'
```

Each command runs with `bash -c <command> _ <path>`. The path is available as `$1`. The placeholder `{}` is also replaced with `$1` before running, so classic commands that use `{}` keep working.

## Info line

The info line is built on the right side of fzf. It has these parts:

1. The prompt text: the current path title, or the active source name as `<name>> `, or `bookmarks`, or a status message (`bookmarked: ...`, `removed: ...`, `source failed: ...`). With `FCB_SHOW_TITLE=0` the path is hidden.
2. In the `rg` plugin the prompt also shows `rg: <pattern> (<count>)`; set `FCB_RG_INFO=0` to hide the info command.
3. The cursor position, match count, and total count from fzf: `<pos>/<matches> (<total>)`.
4. Selection feedback:
   - When paths are marked: `· picked <n> · <size>`.
   - Otherwise, when fzf reports a selected row (`FZF_SELECT_COUNT > 0`): `· sel <n> · <size>`. The size is the sum of marked-entry sizes, or `?` when unknown.

`FCB_SELECTION_FEEDBACK` is read and accepted for compatibility. The picker always shows selection feedback.

## Path title

The prompt shows the scan root. `FCB_PATH_TILDE=1` shows `$HOME` as `~`. When the path is longer than the allowed width, the title keeps the first quarter and the last three quarters, with `…` in the middle.

- `FCB_PATH_WIDTH=auto` uses `COLUMNS - FCB_PATH_MARGIN` (minimum 16; default margin 24, default columns 80).
- A numeric `FCB_PATH_WIDTH` sets the maximum width directly.
