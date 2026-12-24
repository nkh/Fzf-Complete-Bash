# fzf-complete implementation

This document describes how the current Bash implementation works. It is the companion to [REQUIREMENTS.md](REQUIREMENTS.md). The Go program in `classic-go/` is a separate implementation and is not covered here.

## 1. Layout

| Path                | Contents                                                                                                                             |
| ---                 | ---                                                                                                                                  |
| `fcb-complete.bash` | Core: config loader, session loop, fzf options, word span, result return, public entry points. 381 lines.                            |
| `fcb-complete.conf` | Config template: core defaults, preset loading, plugin selection and entry sourcing. Installed as the user's initial config.         |
| `scripts/lib/`      | `fcb-common.bash`, `fcb-fzf-options.bash`, `fcb-preview-defaults.bash`, `fcb-config.bash`, `fcb-bookmarks.bash`, `bindings.tsv`.     |
| `scripts/`          | `fcb` (CLI), `fcb-ctl` (config), `fcb-plugins`, `fcb-gitignore`, `fcb-bindings-doc`, `fcb-ctl-completion.bash`, `recipes/git.bash`.  |
| `plugins/fs/`       | FS plugin: source, filter, result, bindings, list, state, reload, pick, bookmarks, preview, zoom, info, cursor, keys, source picker. |
| `plugins/fd/`       | fd-find source and filter wrapper.                                                                                                   |
| `plugins/git/`      | Git source, filter, bindings, state. Reuses the fs plugin.                                                                           |
| `plugins/rg/`       | Ripgrep source, result, bindings, preview, info, state, pattern, query, jump, standalone `fcb-rg`, optional filter.                  |
| `plugins/template/` | Copyable plugin skeleton with all six hooks and a sample state helper.                                                               |
| `presets/`          | Shipped preset files.                                                                                                                |
| `docs/`             | `REQUIREMENTS.md`, `IMPLEMENTATION.md`, `src/` (mdBook), man pages, `book.toml`.                                                     |
| `t/`                | Bash test files, helpers, and manual testing notes.                                                                                  |
| `Makefile`          | Install, uninstall, test, time tests, bindings generation, dependency check, docs targets.                                           |

## 2. Core

### Boot and public functions

`fcb-complete.bash` resolves `FCB_BIN` from its own path, sources `fcb-common.bash` and `fcb-fzf-options.bash`, and sets `FCB_CONFIG` with `fcb_resolve_config_path`. It loads config once at source time with `_fcb_load_config`.

Public functions:

- `fzf_complete_path` — the readline widget. It syncs environment overrides, applies leading `FCB_*` assignments from `READLINE_LINE`, sets `FCB_CWD`, reloads config, parses the word span with `fcb_parse_word`, sets context, runs `_fcb_run_session`, restores overrides, and replaces the word span in `READLINE_LINE`.
- `fcb_complete_cli` — CLI entry used by `scripts/fcb`. It reloads config, sets `FCB_MODE=cli` and empty widget context, runs `_fcb_run_session`, and prints `_FCB_SESSION_RESULT`.
- `fcb_use_plugin NAME` — sets `FCB_PLUGIN` as an environment override and reloads config.

At the bottom, core sources `scripts/recipes/*.bash`, sources `fcb-ctl-completion.bash` when present, and installs the widget binding only in an interactive shell when `FCB_BIND_KEY` is non-empty.

### Config loading

`_FCB_CONTEXT_NAMES` lists variables that are never treated as config overrides: `FCB_CONFIG`, `FCB_BIN`, `FCB_SESSION_DIR`, `FCB_MODE`, `FCB_LINE`, `FCB_POINT`, `FCB_WORD`, `FCB_CWD`, and `FCB_INITIAL_QUERY`.

`_fcb_load_config`:

1. On first call, copies every non-context `FCB_*` value from the environment into the associative array `_FCB_ENV_OVERRIDES`.
2. Unsets non-context `FCB_*` values that came from the previous load and have no override.
3. Finds a project config file when `FCB_PROJECT_CONFIG=1`, using `fcb_find_project_config` with `FCB_PROJECT_CONFIG_FILE` and `FCB_PROJECT_CONFIG_ROOT`.
4. Applies a plugin override so the template sources that plugin entry.
5. Sources the `FCB_CONFIG` list from left to right with `fcb_source_config_files`. If no plugin entry loaded, sources the shipped `fcb-complete.conf`.
6. Sources the plugin entry when `FCB_PLUGIN` differs from `_FCB_PLUGIN_LOADED`, using `fcb_source_plugin_entry`.
7. Sources the project config, then the plugin entry again if the project changed the plugin, then the project config again.
8. Restores context variables. Project files cannot change them.
9. Restores and exports the environment overrides.
10. Saves the resulting non-context values in `_FCB_LOADED_VALUES`.

`_fcb_sync_env_overrides` runs before each widget and CLI call. It adds new or changed exported `FCB_*` values to `_FCB_ENV_OVERRIDES` and removes overrides whose variable was unset.

`_fcb_apply_line_overrides` parses leading `FCB_*` assignments from the current command line into `_FCB_ENV_OVERRIDES` and exports them. `_fcb_restore_line_overrides` restores the old override state and reloads config.

### Config template and plugin selection

`fcb-complete.conf` is normal Bash and is sourced as part of the config. It:

- sets project config defaults and selects the preset file `FCB_PRESET_FILE` (default `default`), sourcing it from the config directory or its `presets/` subdirectory;
- defaults `FCB_PLUGIN` to `fs`;
- resolves the plugin directory: bundled name under `plugins/`, else a directory path, else `plugins/NAME`;
- picks the entry file `fcb-<basename>.conf`, or the only `fcb-*.conf` in the directory;
- sources the entry file and sets `_FCB_PLUGIN_LOADED`, or prints `fzf-complete: plugin entry not found ...` on stderr;
- sets `FCB_PLUGINS`, plugin-switch bindings, core fzf options, help settings, and core bindings.

Plugin entry files resolve their own directory, source their defaults, set `FCB_*` hooks, and expose a plugin directory variable such as `FCB_FS_DIR`, `FCB_FD_DIR`, `FCB_RG_DIR`, `FCB_TEMPLATE_DIR` (the git plugin uses `FCB_FS_DIR`). Settings in a preset override plugin defaults because plugin defaults use `: "${VAR=value}"` and run after the preset.

### Session loop

`_fcb_run_session` is the heart of core:

1. Calls `fcb_normalize_fzf_options`.
2. Creates `$TMPDIR/fzf-complete.<shell-pid>.<random>` with `mkdir -m 700`, exports it as `FCB_SESSION_DIR`, and uses `query` and `plugin` files inside it.
3. Writes the current plugin to `plugin-current`.
4. Runs a loop that exports every `FCB_*` value, builds fzf arguments with `_fcb_build_fzf_options`, appends tmux or height options, and appends a saved or initial query.
5. Runs fzf through one of four paths: reuse `$FCB_SESSION_DIR/list` after a height toggle; `SOURCE | FILTER | tee list | fzf`; filter only; or an empty input list. If `FCB_FORCE_COLOR=1`, it removes `NO_COLOR` for the fzf process.
6. After fzf exits, checks the `plugin` file. If a plugin switch was requested, it removes the file, sets `FCB_PLUGIN`, reloads config, updates `plugin-current`, clears the query and saved list, and loops.
7. Checks the `query` file. A saved query flips the height mode (`--height=100%` or normal height), clears the file, and loops with the saved list.
8. On normal fzf success with a result hook, sends the output file to `$FCB_RESULT` and stores its stdout in `_FCB_SESSION_RESULT`.
9. Restores a temporary plugin override, unexports non-override config values, reloads config, unsets `FCB_SESSION_DIR`, and removes the session directory.

The shell variable `_FCB_SESSION_RESULT` carries the result to the widget or CLI caller.

### fzf options

`_fcb_build_fzf_options` lives in `scripts/lib/fcb-fzf-options.bash`. It builds one option string and caches it with `_FCB_OPTIONS_CACHE` and `_FCB_OPTIONS_SIG`. The signature covers every non-context `FCB_*` value, so repeated picker opens skip the bindings hook until config changes.

The string starts with the fixed options `--multi --delimiter=$'\t' --with-nth=1 --nth=1 --accept-nth=2`, then appends `FCB_FZF_OPTS`, `FCB_FZF_OPTS_EXTRA`, `FCB_LAYOUT`, `FCB_BORDER`, an optional match colour, `FCB_PREVIEW_COMMAND`, `FCB_PREVIEW`, and `FCB_INFO_COMMAND`. It adds the help header when `FCB_HELP_INLINE=1`, the help pager binding, the height-toggle binding (which writes the query to the session query file), the preview flip binding using `fcb_preview_flip_window`, `enter:accept`, `esc:abort`, each line from `$FCB_BINDINGS`, and plugin cycle/picker bindings when `FCB_PLUGINS` is set.

`fcb_normalize_fzf_options` in `fcb-common.bash` converts legacy bare values to complete options: layout, height, border, preview window, preview/info commands, and tmux options. `fcb-preview-defaults.bash` holds the shared preview window defaults and the flip helper.

### Hooks and pipeline

Core runs hook values directly, without `bash -c`. Source, filter, result, and bindings are separate command strings. The pipeline is one shell pipeline; `tee` saves the list while fzf reads it. A height toggle reuses the list instead of rerunning source and filter.

The result hook receives field 2 values on stdin. Core writes its stdout to `$FCB_SESSION_DIR/result` and treats a non-zero status or empty output as no result.

## 3. Shared libraries

`scripts/lib/fcb-common.bash` provides preview defaults loading, `fcb_color_enabled`, `fcb_ellipsis`, `fcb_separator`, `fcb_resolve_config_path`, `fcb_gitignore_on`, `fcb_normalize_fzf_options`, `fcb_source_config_files`, `fcb_find_project_config`, `fcb_source_plugin_entry`, `fcb_source_project_config`, `fcb_require`, `fcb_parse_word`, `fcb_expand_word`, and `fcb_split_word`. It does not read config, session files, or core state.

`fcb_parse_word` splits `LINE` at `POINT` using the word break set and returns the word, start index, and trailing text. `fcb_expand_word` expands `~`, `~/`, and `$NAME`, but leaves command substitution text alone.

`fcb_split_word` sets `FCB_PREFIX`, `FCB_ROOTS`, `FCB_ROOT`, and `FCB_DIR_GLOB`. It resolves a literal directory against the current directory with `pwd -P`; for a glob directory it expands against the current directory with `compgen -G`.

`scripts/lib/fcb-config.bash` gives `fcb-ctl` its config checks. `fcb_check_config_file` checks existence, readability, `bash -n` syntax, and unquoted metacharacters in `FCB_*` lines. `fcb_check_config_vars` checks that required core variables are set and that `FCB_PLUGIN`, `FCB_BIND_KEY`, `FCB_HEIGHT`, and `FCB_LAYOUT` are non-empty.

`scripts/lib/fcb-bookmarks.bash` parses and edits bookmark files. It separates fields with ASCII 034 internally, accepts plain path lines and `name : directory` lines, and provides lookup, duplicate detection, removal through a temporary file and rename, and a non-mutating validator.

## 4. Bundled plugins

### fs

`fcb-fs.conf` resolves its directory, sets `FCB_FS_DIR`, sources `fcb-fs-defaults.bash`, and sets `FCB_SOURCE`, `FCB_FILTER`, `FCB_RESULT`, `FCB_BINDINGS`, `FCB_PREVIEW_COMMAND`, `FCB_INFO_COMMAND`, and `FCB_HELP`.

`fcb-fs-defaults.bash` sets all filesystem defaults with `: "${VAR=value}"` and selects status colours for the default or `high-contrast` palette. `fcb-fs-common.bash` holds view state load and save, path display helpers, and title writing. State fields are `roots`, `root`, `prefix`, `hidden`, `subdirs`, `depth`, `sets`, `kind`, `size`, `nav`, `source`, and `source_prev`, stored in `$FCB_SESSION_DIR/fs/state`. State is derived from the typed word or `FCB_START_ROOTS` on first use, then updated by helpers.

- `fcb-source-fs` loads state, supports a named source command `FCB_SOURCES_<name>`, and otherwise builds one find expression for all roots. Predicates cover hidden names, junk, excludes, active filter sets, root and nested `.gitignore` rules with `!` exceptions, type, and prefix/glob. find prints records directly with `-printf`: empty display, absolute path, and `mtime size kind`.
- `fcb-filter-fs` loads state, writes the title, then uses awk to drop non-matching kinds, compute relative/full names against the longest matching root, add age and optional size, and build sort keys. Sort modes are mtime or `alpha`, with directories first by default. With colour off it streams `awk | sort | awk`. With colour on it writes `$FCB_SESSION_DIR/fs/filter.$$`, then joins three process substitutions with `paste`: prefix, one `lscolors` call for all names, and the rest. The temporary file is removed before exit. Malformed input produces one warning on stderr.
- `fcb-result-fs` prefers the picks file when non-empty, otherwise stdin. In CLI mode it prints raw paths. In widget mode it formats paths as absolute, `~`, or relative to `FCB_CWD`, adds a directory slash, shell-quotes each word with `printf -v`/`%q`, keeps a leading `~/` unquoted, joins with spaces, and adds a trailing space when the last entry is a file.
- `fcb-bindings-fs` emits the default key lines with `key<TAB>action<TAB>label`. Empty key variables are skipped. It adds the sets cycle only when an `FCB_FILTER_SET_*` variable exists, adds Enter/Escape overrides for bookmark mode, adds the rg jump binding when the rg plugin exists, adds source bindings only when named sources exist, and appends leader bindings from `fcb-keys emit`. Paths in actions are quoted with `${var@Q}`.
- `fcb-list` initializes state on first use, writes the title, and reruns `$FCB_SOURCE | $FCB_FILTER` through `tee` to the session list.
- `fcb-fs-state` is the owner of view state changes: hidden, gitignore via `fcb-gitignore`, subdirs, sets, size, nav, kind cycle, source toggle/cycle/set, root and prefix setters. It saves state after each action.
- `fcb-reload` implements descend and ascend transforms. It updates the root in state, updates cursor memory through `fcb-cursor`, and prints `reload(<fcb-list>)+clear-query+first` or `ignore`. Git mode blocks ascend at a root that contains `.git`.
- `fcb-pick` maintains `$FCB_SESSION_DIR/fs/picks` as `size<TAB>path` lines. It ignores operations in bookmark mode and ignores unexpanded tokens such as `{+2}`.
- `fcb-bookmarks` owns the persistent bookmark file and bookmark mode state under `$FCB_SESSION_DIR/bm/`. List mode prints bookmark records; toggle, enter, and escape return fzf actions; add and remove update the file and status message.
- `fcb-cursor` keeps a `directory<TAB>entry` map in `fs/cursor` and a pending target in `fs/cursor-target`; `load` emits `pos(N)`, `first`, or `ignore`.
- `fcb-keys` implements the leader key state machine in `$FCB_SESSION_DIR/keys/`, resolving configured actions to fzf actions and handling enter/escape delegation.
- `fcb-source-picker` shows a nested fzf list of `FCB_SOURCES_*` names and uses `fs/source-pick` for the selection.
- `fcb-preview` is a fast path that sources nothing. It reads `FCB_PREVIEW_*` values directly, chooses `ls`, `bat`, `head`, or the custom `FCB_PREVIEW_DIR`/`FCB_PREVIEW_FILE`/`FCB_PREVIEW_BINARY` commands, colours according to `NO_COLOR`, `TERM`, `FCB_COLOR`, `FCB_FORCE_COLOR`, and `lscolors`, and runs the chosen command with `{}` replaced by the quoted path.
- `fcb-preview-zoom` toggles `fs/preview-zoom` between normal and zoom and prints `change-preview-window(...)`; it returns `ignore` when preview is disabled.
- `fcb-info` reads the title, state, picks, zoom marker, and bookmark status, takes `FZF_POS`, `FZF_MATCH_COUNT`, `FZF_TOTAL_COUNT`, and `FZF_COLUMNS`, and fits the title into the left pane when needed.

### fd

`fcb-fd.conf` sources the fs entry from a sibling or bundled location, then sets `FCB_SOURCE` and `FCB_FILTER` to the fd helpers and loads `fcb-fd-defaults.bash`. `FCB_FD_BIN` defaults to `fd`; the source falls back to `fdfind`. `fcb-fd-source` builds fd arguments for depth, hidden, gitignore, type, junk, excludes, filter sets, and prefix, then stats results and prints the same 3-field records. `fcb-fd-filter` exports `FCB_SORT_MODE=alpha` and execs the fs filter.

### git

`fcb-git.conf` sources the fs entry, then replaces `FCB_SOURCE`, `FCB_FILTER`, and `FCB_BINDINGS` with git helpers while keeping the fs result, preview, info, help, bookmarks, and shared bindings. `fcb-git-defaults.bash` holds untracked, status, show-clean, and binding defaults.

`fcb-git-source` finds the repository for each scan root with `git rev-parse --show-toplevel`, runs `git ls-files` for cached and optional untracked files, and runs `git status --porcelain=v1 -z` when status or clean filtering needs it. Parallel process substitutions feed one awk join pass that applies depth, prefix, hidden rules, derives directories from existing files, aggregates directory status by severity, and stats files and directories in batches. It writes the status map to `$FCB_SESSION_DIR/git/status` and prints records. `fcb-git-filter` forces relative paths, execs the fs filter when status is off, and otherwise prefixes each display field with the coloured two-character status from the map. `fcb-git-state` toggles `untracked` in `git/state`. `.gitignore` state is shared through `gitignore` and `fcb_gitignore_on`.

### rg

`fcb-rg.conf` sets `FCB_RG_DIR`, sources defaults, adds fzf delimiter/with-nth/nth options for the 4-field records, optionally enables live search (`--disabled`, initial query), sets source/result/bindings/preview/info/help, and leaves `FCB_FILTER` empty. The `fcb-rg-filter` helper exists as an optional streaming filter for tests and custom setups; it is not wired by the default entry.

`fcb-rg-source` resolves the pattern from state or config, roots from `FCB_START_ROOTS`, `FCB_RG_PATH`, the typed directory, or `FCB_CWD`, builds rg arguments for colour, case, fixed, word, hidden, no-ignore, follow, multiline, globs, type, columns, lines, and extra args, then runs rg with `--null`. One awk pass converts rg output into 4-field records, counts unique files in `rg/files`, and enforces one match per file, line and column limits, and relative display paths. `fcb-rg-pattern` prompts on the terminal or stdin and saves `rg/pattern`; `fcb-rg-query` saves the live query and runs the source. `fcb-rg-state` owns `rg/preview-context`, `rg/one-per-file`, and generic state keys. `fcb-rg-result` formats accepted paths as path, path-line, or path-line-column, looks up line data from the session list when needed, and dedupes. `fcb-rg-preview` previews around the match line with bat or awk/sed. `fcb-rg-info` shows pattern, match and file counts, and line number. `fcb-rg-jump` implements the optional nested picker and reload. `fcb-rg` is a standalone CLI with its own temporary session directory and a focused option parser.

### template

The template plugin has an entry config, defaults, all six hook scripts, `fcb-list-template`, `fcb-template-state`, and a common library with `template_state_load`, `template_state_save`, and `template_record`. It is a pass-through example and uses `$FCB_SESSION_DIR/template/state`.

## 5. Session files

Core owns `query`, `list`, `out`, `result`, and writes `plugin-current`. Scripts own the rest:

| Path                                                                                            | Owner               | Content                              |
| ---                                                                                             | ---                 | ---                                  |
| `gitignore`                                                                                     | `fcb-gitignore`     | Session override `0` or `1`          |
| `plugin`                                                                                        | `fcb-plugins`/core  | Requested plugin switch              |
| `fs/state`                                                                                      | fs helpers          | View state                           |
| `fs/title`                                                                                      | fs filter/list      | Display title                        |
| `fs/status`                                                                                     | fs source/state     | Source error message                 |
| `fs/picks`                                                                                      | `fcb-pick`          | Marked paths with sizes              |
| `fs/preview-zoom`                                                                               | `fcb-preview-zoom`  | `normal` or `zoom`                   |
| `fs/cursor`, `fs/cursor-target`                                                                 | `fcb-cursor`        | Cursor memory and pending target     |
| `fs/source-pick`                                                                                | `fcb-source-picker` | Selected source name                 |
| `fs/filter.$$`                                                                                  | fs filter           | Temp sorted file; removed at exit    |
| `bm/state`, `bm/status`, `bm/status-key`                                                        | `fcb-bookmarks`     | Bookmark mode and status             |
| `git/state`, `git/status`, `git/dirs.$$`, `git/dstat.$$`                                        | git helpers         | Untracked toggle, status, temp files |
| `keys/active`, `keys/query`                                                                     | `fcb-keys`          | Leader mode state                    |
| `rg/pattern`, `rg/state`, `rg/files`, `rg/preview-context`, `rg/one-per-file`, `rg/jump-target` | rg helpers          | Search and view state                |
| `template/state`                                                                                | template helpers    | Sample plugin state                  |

Temporary files with `$$` are removed by their owner before exit.

## 6. Tools

`scripts/fcb` parses options, resolves roots and bookmarks, locates the core file and config, sets `FCB_*` variables for the run, sources core, and calls `fcb_complete_cli`. It exits 2 for bad options or arguments, 1 for setup errors, and 130 for cancel.

`scripts/fcb-ctl` locates the scripts directory, plugins, core, template, and presets in a clone or installed layout. It parses `-f/--config-file` and `-v/--var` before the command. Commands are implemented in one case block: `help`, `version`, `presets`, `preset`, `mdbook`, `config`, `get`, `set`, `bookmarks`, `check-config`, `bindings`, `plugin`, `completion`, and `install --print`. `_fcb_set_line` replaces or appends a `KEY=VALUE` line with `awk` through a temporary file. `set` writes to the plugin config when the key exists in that plugin entry; otherwise it writes to the user config. `check-config` uses the two functions in `fcb-config.bash` and loads the effective config in a subshell for the variable check. `plugin` validates one or more names or directories, rejects entries with spaces or single quotes, and writes `FCB_PLUGIN` and `FCB_PLUGINS`.

`scripts/fcb-plugins` reads the current plugin from `plugin-current`, handles cycle/picker/check/select, and writes the request to the `plugin` file for core. `scripts/fcb-gitignore` flips the `gitignore` session file.

`scripts/fcb-bindings-doc` reads `scripts/lib/bindings.tsv` (section, key, variable, description), sources the config and defaults in a clean environment to get default values, and writes `BINDINGS.md`. `make bindings` refreshes the file; `t/08-requirements.bash` checks that it matches.

`fcb-ctl-completion.bash` provides completion for `fcb-ctl` commands, keys, plugins, presets, bookmarks, and files. It is sourced by core.

## 7. Install and Makefile

`make install` depends on `check`. `check` verifies Bash, the required text tools, GNU find, fzf with version at least `FZF_MIN` (0.70.0), and lscolors. Install copies the core and template, plugins, libraries, helpers, presets, recipes, completion, docs, and man pages into `share/fzf-complete` and `bin`, rewrites helper shebangs to the local Bash path, and replaces the `__FCB_BUILD_SHA__` placeholder with the current commit SHA. It writes `BINDINGS.md` from the generator, copies the mdBook when possible, and creates the user config and missing presets. `uninstall` removes installed files and keeps user config unless `PURGE=1`.

The install-time categories are `*.conf`, `*.bash`, `*.md`, and `fcb-help` for data; other plugin files are installed as executable scripts.

## 8. Tests and static checks

`t/run.bash` runs every `t/[0-9]*.bash` file and requires zero failures. `t/helpers.bash` provides `assert_eq`, `assert_contains`, `assert_not_contains`, `_test_setup`, `_test_teardown`, `scan`, `source_records`, and `paths`. Tests call helpers directly with a temporary `FCB_SESSION_DIR`, `FCB_BIN`, `FCB_CWD`, `FCB_WORD`, and `FCB_MODE` set, and simulate fzf environment variables such as `FZF_POS`, `FZF_MATCH_COUNT`, `FZF_TOTAL_COUNT`, `FZF_COLUMNS`, and `FZF_PREVIEW_LINES`.

`t/08-requirements.bash` writes the static checks: core line count and forbidden symbols, helper independence, absence of the old configuration variable prefix, file presence, executable bits, `BINDINGS.md` freshness, docs presence, and Makefile install coverage. `make test-time` runs each test file, records its time, and prints the slowest.

## 9. Behaviour details worth knowing

- Core has no hook defaults; hooks exist only when config or a plugin entry sets them.
- Config loading does not check syntax; a bad config fails when Bash sources it. Project config syntax is checked with `bash -n` and skipped with a warning on failure.
- The template's plugin entry error message uses the `fzf-complete:` prefix; `fcb_source_plugin_entry` uses `fcb:`.
- `FCB_FZF_OPTS_EXTRA` is how plugins change fzf field handling, as rg does for its 4-field records.
- Widget mode joins multi-line result output with one space; CLI mode prints the result as is with a newline.
- `NO_COLOR` disables colour for names, previews, the fzf UI, and rg unless `FCB_FORCE_COLOR=1`; core unsets `NO_COLOR` only for the fzf process in that forced case.
