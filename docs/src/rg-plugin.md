# rg plugin

The rg plugin searches file contents with `ripgrep` (`rg`) and shows matching lines in the picker. It is selected with `FCB_PLUGIN=rg` or `fcb -p rg`. The filesystem plugin can also open a nested content search through the jump helper.

Each record has four tab-separated fields:

- Field 1: location prefix, for example `src/main.c:42:17:`. The path is relative to the longest matching `FCB_START_ROOTS` root when set, else relative to `FCB_CWD` (with `..` when needed) when `FCB_RG_RELATIVE=1`.
- Field 2: absolute file path. Core accepts field 2, so the fzf output is the full path.
- Field 3: user data, `line column`.
- Field 4: match text. fzf displays field 1 and field 4 together with a zero-width separator and matches only the text field (`--nth=2`), so file names and paths do not match the query. fzf highlights the matched text with `FCB_MATCH_COLOR`.

## Use

```sh
fcb-ctl plugin rg
fcb-ctl check-config
```

By default (`FCB_RG_LIVE=0`), `rg` runs once and lists all lines of all files. fzf fuzzy matches only the source text, not the path, so you type the query directly in the fzf query line.

Set `FCB_RG_LIVE=1` to run `rg` for each typed query. Then fzf runs with `--disabled`, so it does not fuzzy filter the match lines. `fcb-rg-query` runs `rg` for the typed query. An empty query lists all lines of all files.

If the word at the cursor is a directory path, `rg` searches that directory. Relative and absolute directories work, with or without a trailing slash. If the word is not a directory, `rg` uses `FCB_RG_PATH`, then `FCB_CWD`.

```sh
FCB_RG_LIVE=1
```

By default, the source shows one match per file (`FCB_RG_ONE_PER_FILE=1`). This stops the same file from filling the list with many matches. Press `Alt-O` during a picker session to show all matches, and press it again to return to one match per file. Set `FCB_RG_ONE_PER_FILE=0` to start with all matches. The toggle changes the current session only and reloads the list.

The preview window is horizontal under the picker by default (`down:50%:wrap`). The preview shows the current file with the matching line centered, with line numbers and the match line highlighted, like fzf.vim `:Rg`. It uses `bat` with `--paging=never` and falls back to `sed`/`awk` when `bat` is missing, fails, or prints nothing. Set `FCB_RG_PREVIEW_WINDOW` to change the window option. The result helper recovers the line and column from the session list when fzf accepts a bare full path. The info helper reads the file count written by the source and the current line from the session list, so cursor moves do no full list scan.

From the filesystem plugin, `FCB_RG_JUMP_BIND` (default `Alt-/`) switches the current picker session to the rg plugin. Set it to an empty value to disable the key.

The standalone CLI prints selected references:

```sh
plugins/rg/fcb-rg -p needle --format path-line-column src
```

## Options

All options live in `plugins/rg/fcb-rg-defaults.bash` and use the `FCB_RG_` prefix.

| Option                      | Default         | Effect                                                                                                   |
| ---                         | ---             | ---                                                                                                      |
| `FCB_RG_PATTERN`            | empty           | Search pattern. Empty lists all lines of all files.                                                      |
| `FCB_RG_LIVE`               | `0`             | `0` runs `rg` once; fzf fuzzy-matches. `1` reruns `rg` per query; fzf uses `--disabled`.                 |
| `FCB_RG_PATH`               | empty           | Search root; empty uses a typed directory word or `FCB_CWD`. A typed directory word wins.                |
| `FCB_RG_CASE`               | `smart`         | `smart`, `sensitive`, or `insensitive`.                                                                  |
| `FCB_RG_FIXED`              | `0`             | `1` adds `-F`.                                                                                           |
| `FCB_RG_WORD`               | `0`             | `1` adds `-w`.                                                                                           |
| `FCB_RG_GLOB`               | empty           | Space-separated `-g` globs.                                                                              |
| `FCB_RG_TYPE`               | empty           | Adds `-t TYPE`.                                                                                          |
| `FCB_RG_HIDDEN`             | `0`             | `1` adds `--hidden`.                                                                                     |
| `FCB_RG_NO_IGNORE`          | `0`             | `1` adds `--no-ignore`. `FCB_GITIGNORE=0` or the session `Alt-I` toggle adds it too.                     |
| `FCB_RG_FOLLOW`             | `0`             | `1` adds `-L`.                                                                                           |
| `FCB_RG_MULTILINE`          | `0`             | `1` adds `-U`.                                                                                           |
| `FCB_RG_MAX_LINES`          | `0`             | Maximum matches; `0` means no limit.                                                                     |
| `FCB_RG_ONE_PER_FILE`       | `1`             | `1` shows one match per file; `0` shows all matches. Flip with `Alt-O` during a session.                 |
| `FCB_RG_MAX_COLS`           | `240`           | Display width limit.                                                                                     |
| `FCB_RG_EXTRA_ARGS`         | empty           | Extra arguments for `rg`.                                                                                |
| `FCB_RG_BIN`                | `rg`            | rg executable.                                                                                           |
| `FCB_RG_COLOR`              | `1`             | Let `rg` colour file paths (`--color=always`).                                                           |
| `FCB_RG_COLUMN`             | `1`             | Show the column in the display.                                                                          |
| `FCB_RG_RELATIVE`           | `1`             | Show paths relative to `FCB_CWD`, with `..` outside it.                                                  |
| `FCB_RG_RESULT_FORMAT`      | `path`          | `path` (file path only), `path-line`, or `path-line-column`.                                             |
| `FCB_RG_SEPARATOR`          | `:`             | Separator in result references.                                                                          |
| `FCB_RG_DEDUPE`             | `1`             | Print each returned reference once.                                                                      |
| `FCB_RG_PREVIEW`            | `1`             | Add preview.                                                                                             |
| `FCB_RG_PREVIEW_WINDOW`     | `down:50%:wrap` | Preview window option; horizontal under the picker by default. Ignored when `FCB_PREVIEW` is overridden. |
| `FCB_RG_PREVIEW_CONTEXT`    | `10`            | Lines before and after the match when the preview height is unknown.                                     |
| `FCB_RG_PREVIEW_HIGHLIGHT`  | `bat`           | `bat`, with `sed`/`awk` fallback.                                                                        |
| `FCB_RG_INFO`               | `1`             | Add the info line.                                                                                       |
| `FCB_RG_BIND_RELOAD`        | `ctrl-r`        | Reload matches.                                                                                          |
| `FCB_RG_BIND_PROMPT`        | `alt-/`         | Enter a new pattern.                                                                                     |
| `FCB_RG_BIND_PREVIEW`       | `alt-v`         | Toggle preview.                                                                                          |
| `FCB_RG_BIND_CONTEXT`       | `alt-c`         | Cycle preview context.                                                                                   |
| `FCB_RG_BIND_ONE_PER_FILE`  | `alt-o`         | Show one match per file or all matches, and reload.                                                      |
| `FCB_BIND_TOGGLE_GITIGNORE` | `alt-i,alt-I`   | Show or hide ignored files and reload; shared with fs, fd, and git.                                      |
| `FCB_RG_JUMP_BIND`          | `alt-/`         | Filesystem key that switches to the rg plugin; empty disables it.                                        |
| `FCB_RG_JUMP_CLEAR_QUERY`   | `1`             | Clear query after jump.                                                                                  |

Any non-empty `NO_COLOR` (including `NO_COLOR=0`) disables colour, in line with https://no-color.org/. `FCB_FORCE_COLOR=1` forces colour whatever `NO_COLOR` is.

Match highlighting in fzf uses the global `FCB_MATCH_COLOR` option (default `#FE9F14`). It is passed to fzf as `hl` and `hl+`, so the focused line shows the same match colour. Set it in any config file to change the highlight for all plugins, or set it to an empty value to use the fzf default.

When colour is on (`FCB_RG_COLOR=1`, `NO_COLOR` unset or empty, and `FCB_FORCE_COLOR=0`), `rg` runs with `--color=always` and its coloured path is kept. The source runs one streaming pipeline: `rg | awk` into fzf. There are no temporary files, loops, extra helpers, or per-entry calls.

## Result formats

By default (`path`), an accepted match prints only its absolute file path. The line number is not printed. Marked matches are inserted separated by one space in the widget, or printed one per line in CLI mode.

- `path`: absolute file path only (default).
- `path-line`: absolute file path, separator, and line number.
- `path-line-column`: absolute file path, separator, line number, and column.

```sh
FCB_RG_RESULT_FORMAT=path-line
```

## Limitations

Paths with newlines are not supported by line-based records. Binary files are skipped by `rg` unless `-a` is passed through `FCB_RG_EXTRA_ARGS`. The filesystem key switches the current picker session to the rg plugin, so the next picker runs the rg source, filter, preview, and result hooks.
