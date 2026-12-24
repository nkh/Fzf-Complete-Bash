# fzf-complete requirements

This document states what the product does and which rules the code base keeps. It matches the current Bash implementation (version 3.0). The companion document [IMPLEMENTATION.md](IMPLEMENTATION.md) describes where and how the code does it.

## 1. Product

`fzf-complete` adds fuzzy, multi-select path completion to Bash. The user presses `Ctrl-F` on a path word, picks entries in fzf, and the selected entries replace the word on the command line. The `fcb` command opens the same picker from the shell and prints paths to standard output.

The core stays small: under 400 lines. Plugins own discovery, formatting, view state, preview, info, and insertion text. Bundled plugins are `fs`, `fd`, `git`, `rg`, and `template`.

## 2. Records and selection

A record is one line with at least three tab-separated fields: **display**, **return**, and **user data**.

- Field 1 is shown and searched by the user. It may contain spaces and ANSI colour codes.
- Field 2 is the value fzf returns when the user accepts the record. Core passes accepted field 2 values to the result hook.
- Field 3 is free text owned by scripts. Core never reads or changes it. Field 3 may contain tabs.
- Field 1 and field 2 must not contain tabs. No field may contain a newline.
- Plugins may add more fields and show them through fzf options. The rg plugin uses field 4 for the match text. Core still accepts field 2.

Core calls fzf with these fixed options:

```text
--multi --delimiter=$'\t' --with-nth=1 --nth=1 --accept-nth=2
```

It appends the fzf option strings from the configuration. fzf writes accepted field 2 values, one per line, to the session output file.

Selection is multi-select. With no marks, the focused entry is accepted. With marks, all marks are accepted in mark order. `Esc` closes the picker without a change. Cancellation in `fcb` exits with code 130.

## 3. Core scope

Core owns only:

- config loading, environment override rules, and project config loading,
- the session directory and its cleanup,
- context variables and the loaded config,
- the six hooks and the source/filter/result pipeline,
- the fzf window options (`height`, `layout`, `border`, `tmux`), the default bindings, and the merge of plugin bindings,
- the help sheet and the height toggle,
- the word span and the result text,
- the public widget, CLI, and plugin-selection entry points.

Core does not know about files, directories, toggles, kind, size, mtime, find, pruning, depth, limits, navigation, bookmarks, or picks. Core has no plugin option defaults, no config validation, and no plugin state handling. These belong to plugin files and helpers.

## 4. Hooks

Plugins provide any subset of six hooks. The plugin entry config sets the hook values. A user config or an environment variable can override them. A set empty value disables that hook.

| Hook                  | Role                                                | Empty value                |
| ---                   | ---                                                 | ---                        |
| `FCB_SOURCE`          | Prints records                                      | No source                  |
| `FCB_FILTER`          | Transforms records from the source                  | Pass source output through |
| `FCB_RESULT`          | Turns accepted field 2 values into replacement text | No result text             |
| `FCB_BINDINGS`        | Prints binding lines for fzf                        | Core bindings only         |
| `FCB_PREVIEW_COMMAND` | Complete fzf `--preview` option                     | No preview                 |
| `FCB_INFO_COMMAND`    | Complete fzf `--info-command` option                | No info command            |

Hook values are commands. Core runs them directly, without an extra `bash -c` wrapper. A hook that needs shell syntax must be a script.

The bindings hook prints one line per binding:

```text
key<TAB>fzf-action<TAB>help label
```

Core reads the key and action and ignores the label. Lines with an empty key or action are skipped. The label is used by documentation tools. Core adds its own bindings first, then the hook lines. For the same key, a later fzf binding replaces an earlier one.

The help key opens the file named by `FCB_HELP` in a pager (`FCB_HELP_PAGER`, default `less`). With `FCB_HELP_INLINE=1`, core also shows the file text as an fzf header.

## 5. Configuration

The config file is Bash. The default path is `${XDG_CONFIG_HOME:-~/.config}/fzf-complete/config`. `FCB_CONFIG` can list colon-separated files. An uninstalled clone uses the same user config and bookmarks, and takes plugins and presets from the clone. Its `fcb-complete.conf` is only the template.

The shipped template `fcb-complete.conf` sets the core defaults, loads a preset, selects a plugin, and sources that plugin's entry config. A plugin entry is `<dir>/fcb-<basename>.conf`, or the only `fcb-*.conf` in the directory when there is exactly one. `FCB_PLUGIN` takes a bundled plugin name or a directory path. A missing plugin prints an error on stderr.

Presets are Bash files in the config directory, or in `presets/` in a clone. `FCB_PRESET_FILE` selects one; its default is `default`. The template loads the preset before the plugin entry and the plugin defaults, so preset values win over defaults. The shipped presets are `default`, `reset`, `size-and-dirs`, `preview`, `navigation`, `git`, `exclude-junk`, `hide-hidden`, `files-only`, `dirs-only`, `depth-3`, `subdirs`, `full-height`, and `all`.

Configuration rules:

- The config reloads on every picker open, and again after an in-session plugin switch. Edits apply at the next picker open.
- `FCB_*` values exported before core is sourced win over the config on every load. Values exported or changed later in the shell are detected as overrides at the next picker open.
- Leading `FCB_*` assignments on the command line (`FCB_PLUGIN=git vim file` then `Ctrl-F`) apply to that completion only.
- A project file `.fcb.conf` in the current directory overrides user settings. Set `FCB_PROJECT_CONFIG=0` to disable it. `FCB_PROJECT_CONFIG_ROOT=1` walks parent directories. A project file cannot change context variables. A project file with invalid Bash syntax is ignored with one warning.
- Config values are exported to hooks during a session but are not left in the interactive shell environment after the session.
- Config loading does not validate syntax or required variables. `fcb-ctl check-config` does that on request.

## 6. Session flow

For each widget call or `fcb` call:

1. Core loads the config and exports it.
2. Core creates a private session directory and exports `FCB_SESSION_DIR`.
3. Core builds the fzf option string from the fixed options and the config options.
4. Core streams `FCB_SOURCE | FCB_FILTER | tee "$FCB_SESSION_DIR/list" | fzf ...` into fzf. Empty hooks are skipped. With both hooks empty, fzf gets an empty list.
5. fzf writes accepted field 2 values to `$FCB_SESSION_DIR/out`.
6. On success, core sends those values to `FCB_RESULT` on stdin and captures its stdout.
7. In widget mode, core replaces the word span with the result text. In CLI mode, core prints the result text.
8. Core removes the session directory and restores the shell state for config overrides.

Start-up rules: no temporary file is written before fzf starts; the source and filter stream into fzf through one pipeline; `tee` saves the list for a height-toggle restart without delaying fzf; the filesystem filter uses no shell loops.

A height toggle saves the query, aborts fzf, and restarts it with `--height=100%` or the normal height, using the saved list and query. It does not run the source or filter again. Inside tmux with `FCB_TMUX_OPTS` set, core uses the tmux popup option instead of a height option.

A plugin switch aborts fzf, reloads the config with the new plugin, and restarts fzf in the same session directory. Marks and session state are kept. A source switch and navigation reloads happen inside the running fzf.

## 7. Word span and path split

Word breaks are space, tab, newline, `"`, `'`, `@`, `>`, `<`, `=`, `;`, `|`, `&`, `(`, and `:`.

Core finds the word under the cursor and the start of that word. It replaces the span from the word start to the next word break with the result hook output and keeps the rest of the line. Core does not expand or split the word; the filesystem plugin does that.

The default filesystem split:

1. Expand a leading `~` or `~/` with `$HOME`, and `$NAME` with the environment value. Keep command substitution literal.
2. Split at the last `/` into a directory part and a file prefix.
3. Resolve a relative directory part against `FCB_CWD`.
4. Expand glob characters in the directory part. No match gives an empty list.
5. Resolve relative entries against the scan root. Match a literal prefix by name prefix, or pass a glob prefix as a name pattern.
6. Hide dotfiles when hidden is off, unless the prefix starts with `.` or has a glob character.
7. Emit one record per match: empty display, absolute path, and `mtime size kind` in field 3.

## 8. Bundled plugins

**fs** is the default filesystem plugin. It lists entries under the path word, with hidden, deep scan, junk pruning, excludes, `.gitignore` filtering, named filter sets, kind lens, size column, sorting by mtime or alphabetically, directories first, colour from `lscolors`, preview, info, navigation, cursor memory, bookmarks, named sources, leader keys, persistent marks, height/zoom/flip controls, and the default result formatting.

**fd** uses fd-find for listing. It keeps the fs result, preview, info, help, bookmarks, bindings, and state helpers. It lists alphabetically. `FCB_FD_BIN` selects the executable; `fdfind` is tried when `fd` is missing.

**git** lists files known to git, plus untracked files unless disabled, and the directories that contain them, in the current scan root. It reuses the fs result, preview, info, help, and other shared hooks, and replaces the source, filter, and bindings. The two-character status column is on by default (`FCB_GIT_SHOW_STATUS=0` hides it); directories show the strongest status of files below them. `FCB_GIT_SHOW_CLEAN=0` hides unchanged files. `Alt-U` toggles untracked files. Outside a git repository it prints nothing and exits 0. `.gitignore` filtering follows the session toggle; when it is off, ignored untracked files are listed with `!!`.

**rg** searches file contents with ripgrep. It sets its own source, result, bindings, preview, info, and help; its filter hook is empty. Records have four fields: display prefix, absolute path, `line column`, and match text. It searches one pattern from config or state, can run live search on the typed query, and shows one match per file by default (`Alt-O` toggles all matches). The preview centers the matching line with context (`FCB_RG_PREVIEW_CONTEXT`, toggled by `Alt-C`). The default result is the file path only (`FCB_RG_RESULT_FORMAT` changes it). The optional `fcb-rg-jump` helper lets the filesystem plugin open a nested rg picker; the default filesystem key opens the rg plugin instead. The bundled `fcb-rg` command starts a standalone rg picker.

**template** is an empty starting point with every optional file, comments, a sample state helper, and all six hooks. It is not loaded by default.

Each bundled plugin has an entry config, a defaults file, its helpers, a README, and tests. Plugin option defaults live in the plugin defaults file, not in core.

## 9. CLI and tooling

`fcb [OPTIONS] [DIR...]` opens the picker in CLI mode and prints selected paths, one absolute path per line. Options: `-p/--plugin`, `--preset`, `-c/--config` (repeatable), `-q/--query`, `-k/--kind all|dirs|files`, `-h/--help`, `-V/--version`, and `--`. A `DIR` can be a directory or `NAME:` for a named bookmark. Multiple roots scan together. Exit codes: `0` success, `1` setup failure, `2` bad usage or argument, `130` cancel.

`fcb-ctl` manages config, plugins, presets, bookmarks, bindings, config checks, completion, version, and docs. It accepts `-f/--config-file FILE` (repeatable) and `-v/--var KEY=VALUE` (repeatable). It writes errors to stderr and exits non-zero on failure. See [fcb-ctl](src/fcb-ctl.md) for the command list. `fcb-ctl version` and `fcb --version` report version 3.0 with the commit SHA1.

Bash completion for `fcb-ctl` and `fcb` loads when core is sourced. Shell recipes load with core; `fcb_git` switches the shell to the git plugin and `fcb_use_plugin NAME` selects a plugin.

`make install PREFIX=...` checks dependencies (Bash, GNU find, awk, sed, sort, cut, paste, tee, fzf 0.70 or newer, lscolors), then installs the core, template, plugins, libraries, helpers, presets, docs, man pages, and the `fcb` and `fcb-ctl` commands. It creates the user config and missing presets. `make uninstall` removes installed files and keeps the user config; `PURGE=1` removes the config too.

## 10. Helpers contract

Helpers are standalone Bash scripts. They do not source `fcb-complete.bash` and do not call core functions. They may source `scripts/lib/fcb-common.bash` and plugin defaults or common files. They read context and config from the environment.

- Helpers check required variables once at start and exit 1 with a message on stderr when one is missing.
- stdout carries only the contract output. Diagnostics go to stderr or a session file.
- Helpers do not read from the terminal.
- Helpers write only inside `FCB_SESSION_DIR`, except `fcb-bookmarks` and `fcb-ctl`, which own persistent bookmark data, and `fcb-ctl`, which edits config files.
- Helpers handle empty stdin, missing state, and a first run without state files.
- Exit code `0` means success, including empty output and an `ignore` action. `1` means setup, config, or I/O failure. `2` means bad usage. `130` is used by `fcb` for cancel.
- A helper inside `transform(...)` must print one valid fzf action and exit 0 even on an internal error. It prints `ignore` and writes the error to stderr.
- Command paths in fzf actions are quoted with `${variable@Q}`.

Core owns `query`, `list`, `out`, and `result` in the session directory, plus `plugin-current`. Scripts own the rest, under `fs/`, `bm/`, `git/`, `rg/`, `keys/`, `template/`, and the files `gitignore`, `plugin`, and `fs/state`. Core never reads plugin state files.

## 11. Documentation, tests, and static checks

Documentation ships as mdBook pages under `docs/src/` and man pages `fzf-complete.7`, `fcb.1`, and `fcb-ctl.1`. `README.md` is the user entry point. `BINDINGS.md` lists keys per mode and is checked against the bindings metadata and Bash defaults. `docs/REQUIREMENTS.md` and `docs/IMPLEMENTATION.md` are a pair.

The test suite runs each `t/[0-9]*.bash` file and requires zero failures. It covers the word and glob algorithm, records, sort, display and colour, config and project config, reloads, the `fcb` CLI, helpers, bookmarks, hooks, git, fd, rg, template, cursor memory, bindings, sources, plugins, git status, preview zoom, accessibility, multi-root, gitignore toggle, and local clone behavior.

Static checks in `t/08-requirements.bash` enforce these rules:

- Core is under 400 lines and contains no find, awk, lscolors, file-type, toggle, path-insert, or plugin-specific logic.
- Helpers are standalone: no `_fc_*` calls, no sourcing of `fcb-complete.bash`, and no plugin option fallback defaults in scripts.
- `fcb-common.bash` does not mention session, config, or state files.
- No old configuration variable prefix from the previous release remains in the repository.
- Required bundled files and presets exist and helpers are executable.
- `BINDINGS.md` matches the generator output.
- The Makefile installs man pages, plugins, helpers, libraries, presets, and completion, and requires `check` for `install`.

## 12. Compatibility

The implementation needs Bash 4 (it uses `printf %q`, `${var@Q}`, associative arrays, and `mapfile` in tools), GNU findutils for `find -printf` and `stat`, and fzf 0.70 or newer. `lscolors`, `bat`, `tree`, `tmux`, `git`, `fd-find`, `ripgrep`, and `mdbook` enable optional features and are checked only where used.
