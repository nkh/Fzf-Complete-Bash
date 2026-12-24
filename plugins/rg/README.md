# rg plugin

Search file contents with `ripgrep` (`rg`) and pick matching lines in fzf. The plugin can be selected as `FCB_PLUGIN=rg`. The filesystem plugin can switch the current picker session to it with `FCB_RG_JUMP_BIND`.

## Files

- `fcb-rg.conf`: entry config. Resolves its directory, sets `FCB_RG_DIR`, sources defaults, and sets the hooks plus `FCB_HELP`.
- `fcb-rg-defaults.bash`: defaults for all `FCB_RG_*` options.
- `fcb-rg-source`: runs `rg --null --no-heading --line-number --column` into one `awk` process and prints 4-field records: location prefix, absolute path, `line column`, match text. Field 1 shows the path relative to the longest matching `FCB_START_ROOTS` root when set, else relative to `FCB_CWD` (with `..` when needed), when `FCB_RG_RELATIVE=1`; field 2 is always the absolute path. Core accepts field 2, so fzf output is the full path. fzf shows field 1 and field 4 with a zero-width separator and matches only the text, so file names and paths do not match the query. fzf highlights the match with `FCB_MATCH_COLOR`.
- `fcb-rg-query`: runs source and filter for the query typed in fzf. It saves the query as the pattern. An empty query lists all lines of all files.
- `fcb-rg-filter`: optional streaming filter for truncating display lines and stripping colour. The picker pipeline does not use it; source records are already final.
- `fcb-rg-result`: formats accepted references as `path`, `path-line`, or `path-line-column`. For bare full paths from fzf, it recovers the line and column from the saved session list.
- `fcb-rg-bindings`: reload, pattern prompt, preview toggle, context, and gitignore keys.
- `fcb-rg-preview`: shows the file around the matching line. It uses `bat` with `--paging=never` and falls back to `sed`/`awk` when `bat` is missing, fails, or prints nothing.
- `fcb-rg-info`: shows the active pattern, match count, file count (written by the source), and line. It does no full list scan on cursor moves.
- `fcb-rg-state`: reads and writes state under `$FCB_SESSION_DIR/rg/`.
- `fcb-rg-pattern`: prompts for a pattern and saves it to state.
- `fcb-rg-jump`: optional nested picker and reload helper for the filesystem plugin. The default filesystem key switches to the rg plugin instead.
- `fcb-rg`: standalone CLI with flags for the common options.
- `fcb-rg-completion.bash`: Bash completion for `fcb-rg`.
- `fcb-help`: help text shown by the help key.

## Options

| Option                      | Default         | Effect                                                                                                   |
| ---                         | ---             | ---                                                                                                      |
| `FCB_RG_PATTERN`            | empty           | Search pattern. Empty lists all lines of all files.                                                      |
| `FCB_RG_LIVE`               | `0`             | `0` runs `rg` once; fzf fuzzy-matches. `1` reruns `rg` per query; fzf uses `--disabled`.                 |
| `FCB_RG_PATH`               | empty           | Search root. Empty uses a typed directory word or `FCB_CWD`. A typed directory word wins.                |
| `FCB_RG_CASE`               | `smart`         | `smart`, `sensitive`, or `insensitive`.                                                                  |
| `FCB_RG_FIXED`              | `0`             | `1` adds `-F` for a literal match.                                                                       |
| `FCB_RG_WORD`               | `0`             | `1` adds `-w` for a whole-word match.                                                                    |
| `FCB_RG_GLOB`               | empty           | Space-separated `-g` globs.                                                                              |
| `FCB_RG_TYPE`               | empty           | Adds `-t TYPE`.                                                                                          |
| `FCB_RG_HIDDEN`             | `0`             | `1` searches hidden files.                                                                               |
| `FCB_RG_NO_IGNORE`          | `0`             | `1` adds `--no-ignore`. `FCB_GITIGNORE=0` or the session `Alt-I` toggle adds it too.                     |
| `FCB_BIND_TOGGLE_GITIGNORE` | `alt-i`         | Toggle `.gitignore` filtering for the session and reload matches.                                        |
| `FCB_RG_FOLLOW`             | `0`             | `1` follows symbolic links.                                                                              |
| `FCB_RG_MULTILINE`          | `0`             | `1` allows multiline matches.                                                                            |
| `FCB_RG_MAX_LINES`          | `0`             | Maximum matches; `0` means no limit.                                                                     |
| `FCB_RG_ONE_PER_FILE`       | `1`             | `1` shows one match per file; `0` shows all matches. Flip with `Alt-O` during a session.                 |
| `FCB_RG_MAX_COLS`           | `240`           | Display line width limit.                                                                                |
| `FCB_RG_EXTRA_ARGS`         | empty           | Extra arguments for `rg`, split on spaces.                                                               |
| `FCB_RG_BIN`                | `rg`            | rg executable name or path.                                                                              |
| `FCB_RG_COLOR`              | `1`             | Let `rg` colour file paths (`--color=always`).                                                           |
| `FCB_RG_COLUMN`             | `1`             | Show the column in the display.                                                                          |
| `FCB_RG_RELATIVE`           | `1`             | Display paths relative to `FCB_CWD`, with `..` for paths outside it.                                     |
| `FCB_RG_RESULT_FORMAT`      | `path`          | `path` (file path only), `path-line`, or `path-line-column`.                                             |
| `FCB_RG_SEPARATOR`          | `:`             | Separator in result references.                                                                          |
| `FCB_RG_DEDUPE`             | `1`             | Print each returned reference once.                                                                      |
| `FCB_RG_PREVIEW`            | `1`             | Add the preview hook.                                                                                    |
| `FCB_RG_PREVIEW_WINDOW`     | `down:50%:wrap` | Preview window option; horizontal under the picker by default. Ignored when `FCB_PREVIEW` is overridden. |
| `FCB_RG_PREVIEW_CONTEXT`    | `10`            | Lines before and after the match when the preview height is unknown.                                     |
| `FCB_RG_PREVIEW_HIGHLIGHT`  | `bat`           | `bat`, with `sed`/`awk` fallback.                                                                        |
| `FCB_RG_INFO`               | `1`             | Add the info hook.                                                                                       |
| `FCB_RG_BIND_RELOAD`        | `ctrl-r`        | Reload matches.                                                                                          |
| `FCB_RG_BIND_PROMPT`        | `alt-/`         | Prompt for a new pattern.                                                                                |
| `FCB_RG_BIND_PREVIEW`       | `alt-v`         | Toggle the preview pane.                                                                                 |
| `FCB_RG_BIND_CONTEXT`       | `alt-c`         | Cycle preview context.                                                                                   |
| `FCB_RG_BIND_ONE_PER_FILE`  | `alt-o`         | Show one match per file or all matches, and reload.                                                      |
| `FCB_RG_JUMP_BIND`          | `alt-/`         | Filesystem key that switches to the rg plugin; empty disables it.                                        |
| `FCB_RG_JUMP_CLEAR_QUERY`   | `1`             | Clear the query after a jump.                                                                            |

Any non-empty `NO_COLOR` (including `NO_COLOR=0`) disables colour, in line with https://no-color.org/; `FCB_FORCE_COLOR=1` forces colour. The source runs `rg --color=always | awk` into fzf when colour is on and `rg --color=never | awk` when off; the coloured path from `rg` is kept. fzf highlights matched text with `FCB_MATCH_COLOR` (passed as `hl` and `hl+`).

## Use

```sh
fcb-ctl plugin rg
fcb-ctl check-config
```

By default (`FCB_RG_LIVE=0`), `rg` runs once and lists all lines of all files. fzf fuzzy matches only the source text (field 4), not the file path, and you type the query in the fzf query line. A zero-width separator in the display template lets fzf match the text without showing a gap. fzf highlights the matched text with `FCB_MATCH_COLOR`. Set `FCB_RG_LIVE=1` to run `rg` for every typed query with fzf fuzzy matching off (`--disabled`). In live mode, an empty query lists all lines again.

If `FCB_START_ROOTS` is non-empty, `rg` searches all roots in that newline-separated list. Otherwise, if the word at the cursor is a directory path, `rg` searches that directory. Relative and absolute directories work, with or without a trailing slash. If the word is not a directory, `rg` uses `FCB_RG_PATH`, then `FCB_CWD`.

By default, the source shows one match per file (`FCB_RG_ONE_PER_FILE=1`). Press `Alt-O` during a session to show all matches, and press it again to return to one match per file. Set `FCB_RG_ONE_PER_FILE=0` to start with all matches. The toggle changes the current session only and reloads the list.

The preview window is horizontal under the picker by default (`FCB_RG_PREVIEW_WINDOW=down:50%:wrap`). The preview shows the current file with the matching line centered, with line numbers and the match line highlighted, like fzf.vim `:Rg`. Set `FCB_RG_PREVIEW_WINDOW` to change the window option.

The filesystem plugin adds the `FCB_RG_JUMP_BIND` key (`alt-/` by default). It switches the current picker session to the rg plugin. Set it to an empty value to disable the key.

Or run the standalone CLI:

```sh
plugins/rg/fcb-rg -p TODO --all-matches --format path-line-column src
```

The default result format is `path`, so an accepted match prints only its absolute file path, without a line number. Marked matches are inserted separated by one space in the widget. Set `FCB_RG_RESULT_FORMAT=path-line` or `path-line-column` to add the line number or the column.

## Limitations

Paths with newlines cannot be represented in line-based records and are not supported. Binary files are skipped by `rg` unless `-a` is added through `FCB_RG_EXTRA_ARGS`.

## Tests

```sh
bash t/21-rg.bash
```
