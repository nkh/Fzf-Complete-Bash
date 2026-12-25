# Helpers

Helpers are standalone Bash scripts installed under `$FCB_BIN/../plugins/` (`fs/`, `fd/`, `git/`, `rg/`, and `template/`). The widget never writes helper scripts at runtime. Shared functions live in `$FCB_BIN/lib/fcb-common.bash`, bookmark parsing helpers live in `$FCB_BIN/lib/fcb-bookmarks.bash`, and validation helpers live in `$FCB_BIN/lib/fcb-config.bash`. Shared code does not know core functions or plugin options.

## Contract

These rules apply to every helper.

- Helpers are standalone Bash scripts. They do not source `fcb-complete.bash` and do not call `_fcb_*` functions.
- Helpers may source `$FCB_BIN/lib/fcb-common.bash`. They read context and configuration from the environment: `FCB_SESSION_DIR`, `FCB_BIN`, `FCB_MODE`, `FCB_LINE`, `FCB_POINT`, `FCB_WORD`, `FCB_CWD`, `FCB_INITIAL_QUERY`, and all `FCB_*` options.
- Helpers check their required variables once at start with `fcb_require` and exit 1 with a message on stderr when one is not set. After that they use the values directly.
- Helpers never read from the terminal.
- stdout carries only the contract output. Diagnostics go to stderr or to a file under `FCB_SESSION_DIR`.
- Helpers write only inside `FCB_SESSION_DIR`, except modules that own persistent user data (`fcb-bookmarks` and `fcb-ctl`).
- Helpers handle empty stdin, missing state, and the first run without a state file.
- Command paths in fzf actions use `$FCB_BIN` and are quoted with `${variable@Q}`. Do not use `$(printf '%q' ...)`: it starts an extra subshell.

Exit codes:

| Code  | Meaning                                                         |
| ---   | ---                                                             |
| `0`   | Success. Empty output, no match, and `ignore` are success.      |
| `1`   | Setup, config, or I/O failure. Print a short message on stderr. |
| `2`   | Bad usage or bad arguments.                                     |
| `130` | User cancelled. `fcb` CLI only.                                 |

A helper used inside `transform(...)` must print one valid fzf action and exit 0 even on an internal error. Print `ignore` and write the error to stderr.

Hooks are commands. Core runs `$FCB_SOURCE`, `$FCB_FILTER`, `$FCB_RESULT`, and `$FCB_BINDINGS` directly. A hook value is an executable path with optional fixed arguments, not a shell snippet. An empty hook disables that stage.

## Core knowledge matrix

| Helper              | Configured as                | Called by                               | Core knows                                |
| ---                 | ---                          | ---                                     | ---                                       |
| `fcb-source-fs`     | `FCB_SOURCE`                 | core pipeline                           | only that it prints 3-field lines         |
| `fcb-filter-fs`     | `FCB_FILTER`                 | core pipeline                           | only that it transforms 3-field lines     |
| `fcb-result-fs`     | `FCB_RESULT`                 | core after fzf accepts                  | reads field 2 and prints replacement text |
| `fcb-bindings-fs`   | `FCB_BINDINGS`               | core once at startup                    | only that it prints bind lines            |
| `fcb-preview`       | `FCB_PREVIEW_COMMAND`        | fzf                                     | only the complete fzf option string       |
| `fcb-info`          | `FCB_INFO_COMMAND`           | fzf                                     | only the complete fzf option string       |
| `fcb-list`          | not in core                  | binding action strings                  | nothing                                   |
| `fcb-fs-state`      | not in core                  | binding action strings                  | nothing                                   |
| `fcb-reload`        | not in core                  | binding action strings                  | nothing                                   |
| `fcb-pick`          | not in core                  | binding action strings                  | nothing                                   |
| `fcb-bookmarks`     | not in core                  | binding action strings                  | nothing                                   |
| `fcb-history`       | not in core                  | binding action strings                  | nothing                                   |
| `fcb-git-source`    | `FCB_SOURCE` in git plugin   | core pipeline                           | only that it prints 3-field lines         |
| `fcb-git-bindings`  | `FCB_BINDINGS` in git plugin | core once at startup                    | only that it prints bind lines            |
| `fcb-git-state`     | not in core                  | binding action strings                  | nothing                                   |
| `fcb-cursor`        | not in core                  | fzf `load` event and navigation actions | nothing                                   |
| `fcb-keys`          | not in core                  | leader bindings hook and events         | nothing                                   |
| `fcb-source-picker` | not in core                  | source picker binding                   | nothing                                   |
| `fcb-git-filter`    | `FCB_FILTER` in git plugin   | core pipeline                           | only that it transforms 3-field lines     |
| `fcb-plugins`       | not in core                  | plugin switch bindings                  | nothing                                   |
| `fcb-gitignore`     | not in core                  | gitignore toggle binding                | nothing                                   |
| `fcb`               | not in core                  | user                                    | nothing                                   |
| `fcb-ctl`           | not in core                  | user                                    | nothing                                   |

`FCB_PREVIEW_COMMAND` and `FCB_INFO_COMMAND` are complete fzf options. The filesystem plugin sets them to `--preview "$FCB_BIN/../plugins/fs/fcb-preview {1} {2} {3}"` and `--info-command "$FCB_BIN/../plugins/fs/fcb-info"`.

## Library functions

`$FCB_BIN/lib/fcb-common.bash` provides these functions:

| Function                                                 | Purpose                                                                                  |
| ---                                                      | ---                                                                                      |
| `fcb_require VAR...`                                     | Return 1 with a stderr message when a named variable is unset. Empty values are allowed. |
| `fcb_parse_word LINE POINT WORD_VAR START_VAR TRAIL_VAR` | Split the word at the cursor into the word, start index, and trailing text.              |
| `fcb_expand_word WORD`                                   | Expand `~`, `~/`, and `$NAME`. Keep command substitution as literal text.                |
| `fcb_split_word WORD [CWD]`                              | Set `FCB_PREFIX`, `FCB_ROOTS[]`, `FCB_ROOT`, and `FCB_DIR_GLOB` for a typed word.        |
| `fcb_normalize_fzf_options`                              | Convert legacy bare fzf option values to complete fzf options.                           |
| `fcb_source_config_files LIST`                           | Source colon-separated config files from left to right.                                  |
| `fcb_find_project_config DIR [NAME] [WALK]`              | Print the project config path for DIR, or nothing.                                       |
| `fcb_source_project_config FILE`                         | Source a project config file, with one warning and no abort on a syntax error.           |
| `fcb_source_plugin_entry BIN PLUGIN`                     | Source the entry file for a plugin name or directory.                                    |
| `fcb_resolve_config_path VAR`                            | Set `VAR` to the default user config path.                                              |
| `fcb_gitignore_on [FILE]`                                | Return 0 when gitignore filtering is on; `FILE` holds a session `0`/`1` override.        |

`$FCB_BIN/lib/fcb-bookmarks.bash` provides bookmark parsing helpers for `fcb-ctl` and `fcb-bookmarks`: `fcb_bookmark_parse`, `fcb_bookmark_entries`, `fcb_bookmark_lookup`, `fcb_bookmark_has_dir`, `fcb_bookmark_remove`, and `fcb_bookmark_validate`.

`$FCB_BIN/lib/fcb-config.bash` provides two functions for `fcb-ctl`:

| Function                     | Purpose                                                                          |
| ---                          | ---                                                                              |
| `fcb_check_config_file FILE` | Check that a config file exists, is valid Bash, and quotes shell metacharacters. |
| `fcb_check_config_vars`      | Check that the required core variables are set and not empty.                    |

## Files under FCB_SESSION_DIR

Core creates `FCB_SESSION_DIR` and removes it when the session ends. Core owns these files:

| Path     | Owner | Content                                |
| ---      | ---   | ---                                    |
| `query`  | core  | Saved fzf query for the height toggle. |
| `list`   | core  | Saved list for the height toggle.      |
| `out`    | core  | Raw fzf selection output.              |
| `result` | core  | Result hook output.                    |

Scripts own all other paths:

| Path                        | Owner               | Content                                                                              |
| ---                         | ---                 | ---                                                                                  |
| `gitignore`                 | `fcb-gitignore`     | `0` or `1`: session `.gitignore` filtering override for all plugins.                 |
| `fs/state`                  | filesystem plugin   | View state: root, prefix, hidden, depth, sets, kind, size, nav, source, source_prev. |
| `fs/cursor`                 | `fcb-cursor`        | One `directory<TAB>entry` line per remembered directory.                             |
| `fs/cursor-target`          | `fcb-cursor`        | Pending target, consumed by the next `load` event.                                   |
| `fs/status`                 | source/state        | Latest source error message for the info line.                                       |
| `fs/source-pick`            | `fcb-source-picker` | Chosen source name for the nested picker.                                            |
| `keys/active`, `keys/query` | `fcb-keys`          | Leader mode marker and saved query.                                                  |
| `plugin`, `plugin-current`  | core, `fcb-plugins` | Requested plugin switch and active session plugin.                                   |
| `fs/title`                  | `fcb-list`          | Scan root text for the info line; `fcb-info` shortens it.                            |
| `fs/filter.$$`              | `fcb-filter-fs`     | Sorted record file for the parallel colour stage; removed before exit.               |
| `fs/picks`                  | `fcb-pick`          | One `size<TAB>path` line per pick.                                                   |
| `bm/state`                  | `fcb-bookmarks`     | `mode=files` or `mode=bookmarks`.                                                    |
| `bm/status`                 | `fcb-bookmarks`     | Last bookmark message.                                                               |
| `fs/preview-zoom`           | `fcb-preview-zoom`  | Preview zoom state: normal or zoom.                                                  |
| `git/state`                 | git plugin          | `untracked=0` or `untracked=1`.                                                      |
| `git/status`                | git source          | One `absolute-path<TAB>XY` line per listed file with status on.                      |
| `rg/pattern`                | `fcb-rg-pattern`    | Saved rg search pattern.                                                             |
| `rg/preview-context`        | `fcb-rg-state`      | Preview context lines: 0, 10, or 30.                                                 |
| `rg/files`                  | `fcb-rg-source`     | Unique match count for the rg info line.                                             |

Core never reads or writes plugin files in the second table.

## Filesystem plugin helpers

### fcb-source-fs

**Purpose.** Filesystem source. It finds entries under one or more scan roots and prints them as 3-field records for the filter.

**Invocation.** No arguments. No stdin. Configured as `FCB_SOURCE`.

**Inputs.** `FCB_*`, `FCB_SESSION_DIR`, `FCB_BIN`, `FCB_WORD`, `FCB_CWD`, and `$FCB_SESSION_DIR/fs/state` when it exists.

**Behavior.** It loads or derives the scan root, prefix, hidden flag, subdirs flag, depth, filter sets, gitignore flag, junk list, exclude list, and find type. It runs one find with all roots and with pruning for hidden names, junk names, exclude globs, active filter sets, and `.gitignore` rules from the listing root and from nested directories reached by deep scan. Negated `.gitignore` rules are kept as exceptions. It applies the type predicate and the prefix or glob rule. find prints the records directly with `%Ts`, so there is no loop subshell and no awk process. It resolves roots with `pwd -P`.

**Output.** 3-field records: empty display field, absolute path in field 2, and `mtime size kind` in field 3. `mtime` is an epoch second. `kind` is `f`, `d`, or `l`. No sorting and no colour.

**Exit status.** `0` even when nothing matches. `1` when a root does not exist or is unreadable. `2` for unexpected arguments.

**Interaction with core.** Core runs it as the first member of the pipeline. Core never reads its files and never parses field 3.

### fcb-filter-fs

**Purpose.** Filesystem filter. It turns source records into display rows and applies view-only rules.

**Invocation.** No arguments. stdin is the source output. Configured as `FCB_FILTER`.

**Inputs.** stdin: 3-field records. Environment: `FCB_*`, `FCB_SESSION_DIR`, `FCB_BIN`, and state under `$FCB_SESSION_DIR/fs/state`.

**Behavior.** It reads state or derives defaults, drops records by kind (`all`, `dirs`, `files`), and builds field 1 from field 3: age, optional size, name, and ANSI colour from `lscolors` when colour is on and `lscolors` exists. `lscolors` sees the bare name, not the age prefix, so directories and files keep the right colour. The name is relative to the root unless full-path display is on. Directories get a trailing `/`. It sorts directories first or by newest first. It keeps field 2 and field 3 unchanged, including tabs in field 3. It drops malformed lines and prints one warning on stderr. It uses no loops. With colour off it streams `awk | sort | awk` with no temporary file. With colour on it writes one sorted record file and feeds three parallel process substitutions (prefix, one batch `lscolors` for all names, rest) into `paste`, which writes the final records directly, then removes the file. `lscolors` reads names by redirection and is run with `exec`, so no extra Bash subshell waits for it.

**Output.** 3-field records with the new display field.

**Exit status.** `0` even for empty input. `1` on a state or I/O error. `2` for unexpected arguments.

**Interaction with core.** Core runs it after the source and never reads its options.

### fcb-result-fs

**Purpose.** Default result handler. It turns accepted paths into insertion text, or raw paths for the CLI.

**Invocation.** No arguments. stdin: field 2 values from fzf, one per line. Configured as `FCB_RESULT`.

**Inputs.** stdin: absolute paths. Environment: `FCB_*`, `FCB_SESSION_DIR`, `FCB_BIN`, `FCB_MODE`, `FCB_WORD`, `FCB_CWD`. It reads `$FCB_SESSION_DIR/fs/picks` when that file is non-empty.

**Behavior.** When the picks file is non-empty, it uses those paths in pick order. Otherwise it uses stdin paths in order. Empty lines are skipped. In `cli` mode it prints each path on its own line with no quoting, no directory slash, and no trailing space. In `widget` mode it formats each path: absolute when `FCB_INSERT_FULL_PATH=1`; `~` form when `FCB_WORD` starts with `~`; absolute when `FCB_WORD` starts with `/`; otherwise relative to `FCB_CWD`, or `.` when the path equals `FCB_CWD`. It adds a trailing `/` to directories unless the path is `/`. It quotes each word with `printf -v` and `%q`, joins words with one space, and adds one trailing space when the last word is not a directory.

**Output.** Widget mode: one line of replacement text, or empty output. CLI mode: zero or more raw paths, one per line.

**Exit status.** `0` on success, including empty output. `1` on a setup error. `2` for unexpected arguments.

**Interaction with core.** Core sends fzf stdout to its stdin and inserts its stdout in place of the word span. Core sets `FCB_MODE=cli` for `fcb`.

### fcb-bindings-fs

**Purpose.** Default bindings handler. It tells core which keys to bind and which labels to show.

**Invocation.** No arguments. No stdin. Configured as `FCB_BINDINGS`.

**Inputs.** `FCB_BIND_*` variables, filter set variables, and `FCB_BIN`.

**Behavior.** It prints one `key<TAB>fzf-action<TAB>help label` line per default binding, including the `Alt-I` gitignore toggle that calls `$FCB_BIN/fcb-gitignore toggle` and reloads. Empty key variables are skipped. It adds Enter and Escape overrides only when `FCB_BIND_BOOKMARKS` is non-empty. It prints the sets binding only when at least one `FCB_FILTER_SET_*` variable is defined. Command paths are quoted with `${variable@Q}`. It has no side effects.

**Output.** Bind lines only.

**Exit status.** `0`. `2` for unexpected arguments.

**Interaction with core.** Core runs it once, reads key and action, and passes each line as `--bind key:action`. Core ignores the label. Core bindings run first, so a later plugin binding can replace a core binding.

### fcb-list

**Purpose.** Reload command. It prints a fresh record list for `reload(...)` bindings.

**Invocation.** No arguments. No stdin. Run inside `reload(<path>)`.

**Inputs.** `FCB_*`, `FCB_SESSION_DIR`, `FCB_BIN`, `FCB_WORD`, `FCB_CWD`, `FCB_SOURCE`, `FCB_FILTER`.

**Behavior.** On the first run it initializes `$FCB_SESSION_DIR/fs/state` from context and config. It writes the title to `$FCB_SESSION_DIR/fs/title`. It runs `$FCB_SOURCE | $FCB_FILTER` and prints the records. It changes no state by itself.

**Output.** 3-field records.

**Exit status.** `0` on success, including an empty list. `1` if the pipeline fails. `2` for unexpected arguments.

**Interaction with core.** Not called by core. Binding action strings call it.

### fcb-fs-state

**Purpose.** The single owner of filesystem view state. Bindings change toggles through it.

**Invocation.** `fcb-fs-state ACTION [ARG]`. No stdin. Run with `execute-silent(...)`.

**Inputs.** Arguments and environment: `FCB_*`, `FCB_SESSION_DIR`, `FCB_BIN`, `FCB_WORD`, `FCB_CWD`.

**Behavior.** It creates `$FCB_SESSION_DIR/fs/state` on the first call from context and config. Actions:

| Action              | Effect                                                                                        |
| ---                 | ---                                                                                           |
| `toggle hidden`     | Flip the hidden flag.                                                                         |
| `toggle-source`     | Toggle between the default source and `FCB_SOURCE_TOGGLE` (or the first named source).        |
| `cycle-source`      | Cycle the default source and all named sources.                                               |
| `set-source NAME`   | Select a named source, or clear the error when it is not defined.                             |
| `toggle subdirs`    | Flip the deep-scan flag and set depth from `FCB_MAXDEPTH` or `FCB_SUBDIRS_DEPTH`.             |
| `toggle sets`       | Cycle the active filter sets through all defined `FCB_FILTER_SET_*` names, then back to none. |
| `toggle size`       | Flip the size column flag.                                                                    |
| `toggle nav`        | Flip the navigation flag.                                                                     |
| `kind-cycle`        | Cycle kind `all` to `dirs` to `files` to `all`.                                               |
| `set-root PATH`     | Set the scan root to `PATH` resolved with `pwd -P` and clear the prefix.                      |
| `set-prefix PREFIX` | Set the name prefix.                                                                          |
| `set-kind KIND`     | Set kind to `all`, `dirs`, or `files`.                                                        |

An unknown action is ignored.

**Output.** None.

**Exit status.** `0` on success and for unknown actions. `2` for a missing action. `1` on a write error.

**Interaction with core.** None. Bindings reference it.

### fcb-reload

**Purpose.** Navigation transform helper. It changes the scan root for descend and ascend and returns the fzf reload action.

**Invocation.** `fcb-reload ACTION [VALUE]`. No stdin. Run inside `transform(...)`.

**Inputs.** `descend VALUE` where `VALUE` is field 2, or `ascend`. Environment: `FCB_*`, `FCB_SESSION_DIR`, `FCB_BIN`, `FCB_WORD`, `FCB_CWD`.

**Behavior.** `descend`: if navigation is off or `VALUE` is not a directory, print `ignore`. Otherwise set the scan root to `VALUE` resolved with `pwd -P`, clear the prefix, and print `reload(<fcb-list path>)+clear-query+first`. `ascend`: if navigation is off, or the git plugin is active and the current root contains `.git`, print `ignore`. Otherwise set the scan root to the parent of the current root, clear the prefix, and print the same action. Any other action prints `ignore`. The list command path is quoted with `${variable@Q}`.

**Output.** One fzf action string.

**Exit status.** `0` always.

**Interaction with core.** None. Bindings reference it.

### fcb-pick

**Purpose.** Marks that survive reloads and directory changes.

**Invocation.** `fcb-pick ACTION [VALUE...]`. No stdin. Run with `execute-silent(...)` in a binding that also toggles or selects in fzf.

**Inputs.** Arguments and environment: `FCB_SESSION_DIR`, `FCB_BIN`.

| Action   | Arguments                  | Effect                                        |
| ---      | ---                        | ---                                           |
| `toggle` | one field 2 path           | Remove the path if present, otherwise add it. |
| `all`    | zero or more field 2 paths | Add each path that is not present.            |
| `clear`  | none                       | Empty the picks file.                         |

**Behavior.** It stores picks in `$FCB_SESSION_DIR/fs/picks`, one `size<TAB>path` line per pick. The size comes from `stat` when the path is picked. When a binding passes an unexpanded token such as `{+2}`, the helper does nothing and exits 0. In bookmark mode, `toggle` and `all` do nothing.

**Output.** None.

**Exit status.** `0` for normal operations and an unknown path. `2` for a missing or unknown action. `1` on a write error.

**Interaction with core.** None. Bindings reference it and `fcb-result-fs` reads the picks file.

### fcb-bookmarks

**Purpose.** Saved directories and bookmark mode. It owns the persistent bookmark file and the bookmark module state.

**Invocation.** `fcb-bookmarks ACTION [VALUE]`. No stdin.

**Inputs.** `FCB_*`, `FCB_SESSION_DIR`, `FCB_BIN`. The persistent file is `${FCB_BOOKMARKS:-${XDG_DATA_HOME:-$HOME/.local/share}/fzf-complete/bookmarks}`, one entry per line: an absolute directory path or `name  : directory`. Module state is `$FCB_SESSION_DIR/bm/state` with `mode=files` or `mode=bookmarks`.

**Behavior.**

| Action   | Arguments    | Behavior                                                                                     | Output                             |
| ---      | ---          | ---                                                                                          | ---                                |
| `list`   | none         | Print one record per bookmark; named: field 1 `name  : directory`, field 2 is the directory. | 3-field lines; field 3 is `0 0 d`. |
| `add`    | none         | In files mode, append the scan root if missing. Write status.                                | none.                              |
| `remove` | field 2 path | Remove the bookmark. In files mode, use the scan root.                                       | Reload, or `ignore` on error.      |
| `toggle` | none         | Flip `mode` in bookmark state.                                                               | Reload with `+clear-query+first`.  |
| `enter`  | field 2 path | In bookmarks mode, jump to the path and return to files. Else `accept`.                      | One fzf action string.             |
| `escape` | none         | In bookmarks mode, return to files and reload. Else `abort`.                                 | One fzf action string.             |

All command paths in output actions use `${variable@Q}`.

**Exit status.** `0` for transform actions, including errors (print `ignore`). `1` for a persistent file write failure. `2` for an unknown action.

**Interaction with core.** None. `fcb-bindings-fs` overrides Enter and Escape when bookmarks are enabled.

### fcb-preview

**Purpose.** Preview one focused record in the fzf preview window.

**Invocation.** `fcb-preview DISPLAY RETURN DATA`, normally `fcb-preview {1} {2} {3}` inside `FCB_PREVIEW_COMMAND`. No stdin.

**Inputs.** Arguments are the 3 fields. Environment: `FCB_*`, `FCB_SESSION_DIR`, `FCB_BIN`.

**Behavior.** It uses `$2` as the path and `$3` as a hint. For a directory it uses `FCB_PREVIEW_DIR`, else `ls -A -t -1 --color=always` (or `--color=never` when colour is off). For a binary file (checked with `file --mime`) it uses `FCB_PREVIEW_BINARY`, default `file -- {}; stat -- {}`. Otherwise it uses `FCB_PREVIEW_FILE`, else `bat`, else `head -n 200`. It replaces `{}` with the quoted path. `${path@Q}` quotes the path without a subshell. It runs the chosen command with `bash -c` because a preview command is shell text. A missing path prints nothing and exits 0.

**Output.** Preview text on stdout. ANSI colour is allowed.

**Exit status.** `0` on success and for a missing path. `1` on a setup error. `2` for fewer than 2 arguments.

**Interaction with core.** Core calls it only through `FCB_PREVIEW_COMMAND`.

### fcb-info

**Purpose.** One-line status for the fzf info bar: title, counts, and picked size.

**Invocation.** No arguments. No stdin. Run as `FCB_INFO_COMMAND`.

**Inputs.** `FCB_*`, `FCB_SESSION_DIR`, `FCB_BIN`, and fzf variables `FZF_POS`, `FZF_MATCH_COUNT`, `FZF_TOTAL_COUNT`, `FZF_SELECT_COUNT`, `FZF_QUERY`.

**Behavior.** It builds one line: the title from `$FCB_SESSION_DIR/fs/title` when `FCB_SHOW_TITLE=1`, then counts as `POS/MATCH (TOTAL)`, picked count and total size from `$FCB_SESSION_DIR/fs/picks` when non-empty, and bookmark status from `$FCB_SESSION_DIR/bm/status` when non-empty. The picked count and size are joined with `fcb_separator()` (default ` · `, or ` | ` with `FCB_ASCII=1`). It uses the real width from `FZF_COLUMNS`, subtracts a right-side preview pane, and shortens the title to the space left after the other items, so counts and picked size stay visible. Missing files and missing variables are tolerated. It never runs find and never scans a file list.

**Output.** One line on stdout.

**Exit status.** `0` always.

**Interaction with core.** Core calls it only through `FCB_INFO_COMMAND`. Core does not write title or picks files.

## Git plugin helpers

### fcb-git-source

**Purpose.** Git source. It prints tracked files and optional untracked files as 3-field records.

**Invocation.** No arguments. No stdin. Set as `FCB_SOURCE` by `fcb-git.conf`.

**Inputs.** `FCB_SESSION_DIR`, `FCB_BIN`, `FCB_CWD`, `FCB_WORD`, `FCB_SHOW_HIDDEN`, `FCB_GITIGNORE`, `$FCB_SESSION_DIR/gitignore`, `$FCB_SESSION_DIR/git/state`, and `$FCB_SESSION_DIR/fs/state`.

**Behavior.** It finds the repository root with `git -C "$FCB_CWD" rev-parse --show-toplevel`. It uses `fcb_split_word` and filters files under the scan roots by prefix or glob. It lists tracked files with `git ls-files -z`, and when `untracked=1` adds untracked files with `git ls-files -z --others --exclude-standard` when gitignore filtering is on, or `--others` without `--exclude-standard` when it is off. With `FCB_GIT_SHOW_STATUS=1` or `FCB_GIT_SHOW_CLEAN=0`, it also runs a scoped `git status --porcelain=v1 -z` and writes the status map (including `!!` for ignored files when filtering is off). It skips files that are not on disk. It reads `mtime` and `size` with `stat`.

**Output.** 3-field records with empty display field, absolute path in field 2, and `mtime size kind` in field 3.

**Exit status.** `0` on success and outside a repository (empty output). `2` for unexpected arguments.

**Interaction with core.** Core runs it as a source hook. It needs no core code.

### fcb-git-bindings

**Purpose.** Git bindings handler. It prints the default bindings plus the `FCB_BIND_GIT_UNTRACKED` toggle.

**Invocation.** No arguments. No stdin. Set as `FCB_BINDINGS` by `fcb-git.conf`.

**Inputs.** `FCB_BIN`, `FCB_BIND_GIT_UNTRACKED` (default `alt-u`).

**Behavior.** It calls `$FCB_BIN/../plugins/fs/fcb-bindings-fs`. When `FCB_BIND_GIT_UNTRACKED` is non-empty it adds one line with the quoted `fcb-git-state` path and the quoted `fcb-list` path. An empty value disables the extra binding.

**Output.** `key<TAB>action<TAB>label` lines.

**Exit status.** `0`. `2` for unexpected arguments.

**Interaction with core.** Core runs it once and passes each line as `--bind key:action`.

### fcb-git-state

**Purpose.** Git state helper. It flips the tracked-only and tracked-plus-untracked flag.

**Invocation.** `fcb-git-state toggle`. No stdin. Run with `execute-silent(...)`.

**Inputs.** `FCB_SESSION_DIR` and `$FCB_SESSION_DIR/git/state`.

**Behavior.** It creates `$FCB_SESSION_DIR/git/state`. It starts from `FCB_GIT_UNTRACKED` (default `1`) when the file is missing, reads the current value when the file exists, and writes the flipped value.

**Output.** None.

**Exit status.** `0` on success. `1` when `FCB_SESSION_DIR` is unset or the directory cannot be created. `2` for a missing or wrong action.

**Interaction with core.** None. `fcb-git-bindings` and `fcb-git-source` reference it.

### fcb-gitignore

**Purpose.** Session toggle for `.gitignore` filtering in the fs, fd, git, and rg plugins.

**Invocation.** `fcb-gitignore toggle`. No stdin. Run with `execute-silent(...)`.

**Inputs.** `FCB_SESSION_DIR`, `FCB_GITIGNORE`, and `$FCB_SESSION_DIR/gitignore`.

**Behavior.** It derives the current setting from `$FCB_SESSION_DIR/gitignore` when that file exists, else from `FCB_GITIGNORE` (default `1`). It writes the flipped value (`0` or `1`) to `$FCB_SESSION_DIR/gitignore`. A value of `1` means filtering is on.

**Output.** None.

**Exit status.** `0` on success. `1` when `FCB_SESSION_DIR` is unset or the write fails. `2` for a wrong action.

**Interaction with core.** None. `fcb-bindings-fs` and `fcb-rg-bindings` reference it.

## Commands

### fcb

**Purpose.** Run the same picker from a script and print selected paths.

**Invocation.** `fcb [OPTIONS] [DIR...]`. No stdin.

**Inputs.** Optional directory or `NAME:` bookmark arguments and environment configuration. `--query` sets `FCB_INITIAL_QUERY`; `--kind` sets `FCB_KIND_FILTER` when the plugin defines it.

**Behavior.** It locates `fcb-complete.bash`, sources it, resolves each `DIR` with `pwd -P`, sets `FCB_CWD` to the first root, sets `FCB_START_ROOTS` when directory arguments are given, and calls `fcb_complete_cli`. A `NAME:` root is looked up in the bookmark file. Bad options and non-directory arguments exit 2 before core is sourced. Core sets `FCB_MODE=cli`. The result hook prints raw paths. Core removes `FCB_SESSION_DIR` when the session ends.

**Output.** Absolute paths, one per line.

**Exit status.** `0` on success. `1` if core is missing or setup fails. `2` for bad usage or a bad directory. `130` if the user cancels.

**Interaction with core.** Calls the public `fcb_complete_cli` function. Does not call `_fcb_*` functions.

### fcb-ctl

**Purpose.** Config, plugin, and preset command line. It is not a runtime helper.

**Invocation.** `fcb-ctl [-f FILE] COMMAND [ARG]`. `-f FILE` or `--config-file FILE` works on `FILE` instead of the default config.

**Inputs.** Command arguments and environment. The config file is `${FCB_CONFIG:-${XDG_CONFIG_HOME:-$HOME/.config}/fzf-complete/config}`. Preset files are files in the config directory named by `FCB_PRESET_FILE`.

**Behavior.** It reads and writes the config file, shows effective settings, prints bindings, selects plugins with `plugin NAME|DIR...`, and selects a preset file with `preset NAME`. For several arguments, `plugin` writes the first to `FCB_PLUGIN` and all arguments in order to `FCB_PLUGINS`. For a name, `plugin` checks `plugins/NAME/fcb-NAME.conf` next to the scripts directory; for a directory, it resolves the path and finds the entry file. `preset NAME` writes `FCB_PRESET_FILE` in the config; `presets` lists the preset files (in the config directory, or in `presets/` for an uninstalled clone). A clone uses the same user config path and bookmark data path as an installed copy; its `fcb-complete.conf` is used only as the template. `check-config` checks the user config, `$FCB_BIN/../plugins/fs/fcb-fs.conf`, and the selected plugin entry file. It reports `version` as `3.0` with the commit SHA1 in parentheses. The Bash completion is in `scripts/fcb-ctl-completion.bash`, loaded by core.

**Output.** Text on stdout.

**Exit status.** `0` on success. `1` on a config or I/O error. `2` for bad usage.

**Interaction with core.** It sources core only to read effective settings for `get` and `bindings`. It does not call `_fcb_*` functions.
