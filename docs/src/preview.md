# Preview

The preview option comes from `FCB_PREVIEW_COMMAND`. The default is:

```sh
--preview "$FCB_BIN/../plugins/fs/fcb-preview {1} {2} {3}"
```

fzf replaces the placeholders with the three record fields. The default preview helper uses field 2 as the path:

- directories use `ls -A -t -1 --color=always` by default
- binary files use `file` and `stat`
- text files use `bat` or `head`

Custom preview commands:

| Variable             | Default                      | Used for     |
| ---                  | ---                          | ---          |
| `FCB_PREVIEW_DIR`    | empty (uses `ls -A -t -1`)   | directories  |
| `FCB_PREVIEW_FILE`   | empty (uses `bat` or `head`) | text files   |
| `FCB_PREVIEW_BINARY` | `file -- {}; stat -- {}`     | binary files |

In a custom command, `{}` is replaced with the shell-quoted path. For example:

```sh
FCB_PREVIEW_FILE='head -n 40 -- {}'
FCB_PREVIEW_DIR='tree -L 2 -a -- {}'
```

## Colour

When colour is off (`FCB_COLOR=0`, `NO_COLOR` is set to any non-empty value including `0`, or `TERM=dumb`), previews are colorless. The default directory command uses `ls -A -t -1 --color=never`, and the default text command uses `bat --color=never`. Common custom commands are adjusted too: `tree` gets `-n` without `-C`, and `--color=always` or `--color=auto` becomes `--color=never`. Set `FCB_FORCE_COLOR=1` to override `NO_COLOR`.

## Zoom

Press `Alt-Shift-Z` to toggle the preview pane between the normal split and a zoomed layout. The zoom layout defaults to `right:85%:wrap`. `FCB_PREVIEW` sets the normal layout, for example `--preview-window=right:65%:wrap`.

| Variable                         | Default                            | Meaning                            |
| ---                              | ---                                | ---                                |
| `FCB_BIND_TOGGLE_PREVIEW_ZOOM`   | `alt-Z`                            | zoom toggle key; empty disables it |
| `FCB_PREVIEW_ZOOM_WINDOW`        | `right:85%:wrap`                   | zoomed preview window spec         |
| `FCB_PREVIEW_ZOOM_NORMAL_WINDOW` | empty (derived from `FCB_PREVIEW`) | normal preview window spec         |

The zoom state is stored in `$FCB_SESSION_DIR/fs/preview-zoom`. While zoomed, the info line shows a short `zoom` marker. A reload keeps the zoom layout. Press `Alt-Shift-Z` again to return to the exact normal window spec, including any `:wrap` or `:hidden` suffix. If the preview is disabled (`FCB_PREVIEW` or `FCB_PREVIEW_COMMAND` is empty), the key prints `ignore` and does not change state. The key changes the preview size; use `Alt-V` to show or hide a hidden preview.

## Where the default preview size and position are set

The preview window defaults live in `scripts/lib/fcb-preview-defaults.bash` and the plugin defaults files. Each plugin has its own window variable:

- **fs:** `FCB_FS_PREVIEW_WINDOW` (default `right:65%:wrap`).
- **fd:** `FCB_FD_PREVIEW_WINDOW` (default `right:65%:wrap`).
- **git:** `FCB_GIT_PREVIEW_WINDOW` (default `right:65%:wrap`).
- **rg:** `FCB_RG_PREVIEW_WINDOW` (default `down:50%:wrap`).
- **template:** `FCB_TEMPLATE_PREVIEW_WINDOW` (default `right:65%:wrap`).

`FCB_PREVIEW_WINDOW` is the shared fallback for fs, fd, and git when their own variable is not set. The fallback for old `1` and `0` values is in `scripts/lib/fcb-common.bash`. Set these variables in your config to change the starting position or size for one plugin. `FCB_PREVIEW` is the final fzf option; when set directly it wins over the window variables. The zoom size is `FCB_PREVIEW_ZOOM_WINDOW` (default `right:85%:wrap`). Window height and layout are `FCB_HEIGHT`, `FCB_LAYOUT`, and `FCB_BORDER` in `fcb-complete.conf`.

A plugin switch reloads the config and starts the picker again at the new plugin's window. A flip with `Alt-Shift-X` lasts for the current picker session only and does not change the config or the next `Ctrl-F`.

## Position

Press `Alt-Shift-X` to flip the preview between the side and the bottom. The key uses the current preview window spec, so the size and `:wrap` or `:hidden` flags stay the same. `right` becomes `down`, `left` becomes `up`, and the reverse. It works in every mode. In the rg plugin the starting window is `down:50%:wrap`, so a flip moves it to the right.

| Variable                | Default | Meaning                                      |
| ---                     | ---     | ---                                          |
| `FCB_BIND_FLIP_PREVIEW` | `alt-X` | flip the preview position; empty disables it |

## Visibility

Press `Alt-V` to toggle the preview window. `FCB_PREVIEW` holds the fzf `--preview-window` option directly. The default is `--preview-window=right:65%:wrap`. When the preview is on the right, the status title is shortened to fit the left pane so the counts, picked count, picked size, and status stay readable. Append `:hidden` to start with the preview hidden:

```sh
FCB_PREVIEW='--preview-window=right:65%:wrap:hidden'
```

Set `FCB_PREVIEW_COMMAND=` to disable the preview option. To change these values, put them in your user config after the plugin entry.

Try the preview helper by hand:

```sh
plugins/fs/fcb-preview "" /path/to/file "0 1 f"
```
