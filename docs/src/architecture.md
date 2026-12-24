# Architecture

`fcb-complete.bash` is a small core. It shows records in fzf, reads the accepted value, and returns the result text to its caller. All discovery, formatting, view state, and insertion text live in plugin scripts.

## Records

A record has three tab-separated fields:

```text
display<TAB>return<TAB>user data
```

- `display` is shown in fzf and searched by the user. It may contain ANSI colour codes and spaces.
- `return` is what fzf prints when the user accepts a line.
- `user data` is free text owned by scripts. Core never reads or changes field 3. Field 3 may contain tabs because core splits a record at the first two tabs only.

No field may contain a newline. Field 1 and field 2 may not contain a tab.

Core displays field 1, returns field 2, and sends accepted field 2 values to the result hook.

Core passes these fixed options to fzf:

```text
--multi --delimiter=$'\t' --with-nth=1 --nth=1 --accept-nth=2
```

Core also appends the fzf option variables from config. Each config value is a complete fzf option.

## What core owns

Core owns only:

- the config loader and the environment override rules,
- the session directory `FCB_SESSION_DIR` and its cleanup,
- the context variables and the loaded configuration,
- the six hooks and their pipeline,
- the fzf option assembly and the default bindings (`enter`, `accept`, `esc`, `abort`, help, height),
- the word span in the command line,
- the return of result text to the widget or the `fcb` command.

Core does not know about files, directories, toggles, kind, size, mtime, find, pruning, depth, limits, navigation, bookmarks, or picks. Core does not read plugin options or plugin state files.

## Config loading

Core has no built-in defaults and no config checks. `_fcb_load_config` sources the colon-separated `$FCB_CONFIG` list from left to right, then the project config file when enabled. It keeps config variables set in the environment before core was sourced, and it keeps the context variables during a reload. Project files override user settings but cannot change context variables.

The shipped template `fcb-complete.conf` holds the core defaults and sources one plugin entry file:

```sh
FCB_PLUGIN=${FCB_PLUGIN:-fs}

if [[ -n $FCB_BIN && $FCB_BIN == */scripts ]]; then
    _fcb_plugins_dir=${FCB_BIN%/scripts}/plugins
elif [[ -n $FCB_BIN ]]; then
    _fcb_plugins_dir=$FCB_BIN/../plugins
else
    _fcb_plugins_dir=''
fi

if [[ -n $_fcb_plugins_dir && $FCB_PLUGIN =~ ^[A-Za-z0-9_.-]+$ &&
      $FCB_PLUGIN != . && $FCB_PLUGIN != .. &&
      -d "$_fcb_plugins_dir/$FCB_PLUGIN" ]]; then
    _fcb_plugin_dir="$_fcb_plugins_dir/$FCB_PLUGIN"
elif [[ -d $FCB_PLUGIN ]]; then
    _fcb_plugin_dir=$(cd -- "$FCB_PLUGIN" && pwd)
else
    _fcb_plugin_dir="${_fcb_plugins_dir:+$_fcb_plugins_dir/}$FCB_PLUGIN"
fi

_fcb_plugin_entry="$_fcb_plugin_dir/fcb-${_fcb_plugin_dir##*/}.conf"
if [[ ! -f $_fcb_plugin_entry ]]; then
    _fcb_plugin_candidates=("$_fcb_plugin_dir"/fcb-*.conf)
    (( ${#_fcb_plugin_candidates[@]} == 1 )) &&
        _fcb_plugin_entry=${_fcb_plugin_candidates[0]}
fi
source "$_fcb_plugin_entry"
```

The plugin entry file sources its defaults file and any other files it needs. The filesystem plugin entry is `plugins/fs/fcb-fs.conf`. The git plugin entry is `plugins/git/fcb-git.conf`. `fcb-ctl check-config` owns syntax, quoting, and required-variable checks in `scripts/lib/fcb-config.bash`.

Plugin options are not known to core. Each plugin has a defaults file that sets defaults for unset options when a helper runs alone.

## Hooks

| Variable              | Filesystem plugin value                                      | Empty value                |
| ---                   | ---                                                          | ---                        |
| `FCB_SOURCE`          | `$FCB_BIN/../plugins/fs/fcb-source-fs`                       | no source                  |
| `FCB_FILTER`          | `$FCB_BIN/../plugins/fs/fcb-filter-fs`                       | pass source output through |
| `FCB_RESULT`          | `$FCB_BIN/../plugins/fs/fcb-result-fs`                       | no result text             |
| `FCB_BINDINGS`        | `$FCB_BIN/../plugins/fs/fcb-bindings-fs`                     | core bindings only         |
| `FCB_PREVIEW_COMMAND` | `--preview "$FCB_BIN/../plugins/fs/fcb-preview {1} {2} {3}"` | no preview                 |
| `FCB_INFO_COMMAND`    | `--info-command "$FCB_BIN/../plugins/fs/fcb-info"`           | no info command            |

The selected plugin config sets the hooks. A core config line or an environment value can override them. A set empty value disables the feature.

Hook values are commands. Core runs them directly. Core does not wrap them in `bash -c`.

## Context exported by core

| Variable            | Meaning                                                                            |
| ---                 | ---                                                                                |
| `FCB_SESSION_DIR`   | New temp directory for this run. Core removes it when the session ends.            |
| `FCB_BIN`           | Scripts directory. Bundled plugins live in `$FCB_BIN/../plugins/<plugin>/`.        |
| `FCB_MODE`          | `widget` or `cli`.                                                                 |
| `FCB_LINE`          | Full `READLINE_LINE` in widget mode. Empty in cli mode.                            |
| `FCB_POINT`         | Cursor position in `FCB_LINE`. `0` in cli mode.                                    |
| `FCB_WORD`          | The raw word under the cursor, before expansion. Empty in cli mode.                |
| `FCB_CWD`           | Current working directory in widget mode. The resolved `DIR` argument in cli mode. |
| `FCB_INITIAL_QUERY` | Initial fzf query for cli mode. Empty in widget mode.                              |
| `FCB_*`             | The loaded configuration. Core exports it when it loads the config.                |

## Flow

Core runs this sequence once per widget call or once per `fcb` CLI call:

1. `_fcb_load_config` loads and exports the config.
2. The caller sets the context variables. The widget parses the word at the cursor.
3. `_fcb_run_session` makes a temp directory with one `mkdir` call, exports it as `FCB_SESSION_DIR`, and removes it before return.
4. Core builds one fzf option string from the fixed options and the config option variables. It adds the help bind (and the inline header when `FCB_HELP_INLINE=1`), height toggle bind, and binding hook lines. The shell keeps the result and reuses it while every `FCB_*` value except the context variables stays the same.
5. Core streams source and filter output into fzf: `$FCB_SOURCE | $FCB_FILTER | tee "$FCB_SESSION_DIR/list" | fzf ...`. fzf writes field 2 values to `$FCB_SESSION_DIR/out`.
6. On acceptance, core sends the field 2 values to `$FCB_RESULT` on stdin and captures its stdout.
7. `_fcb_run_session` sets the result text in `_FCB_SESSION_RESULT`, removes the session directory, and returns the fzf exit status.
8. The widget replaces the word span in `READLINE_LINE` with the result and moves `READLINE_POINT` to the end. `fcb_complete_cli` prints the result.

If the source is empty, core skips it. If the filter is empty, core skips it. If both are empty, fzf gets an empty list. If the result hook is empty, exits non-zero, or prints nothing, the caller gets no result text and leaves the command line or output unchanged.

## Height toggle

The height toggle bind saves the current fzf query to `$FCB_SESSION_DIR/query` and aborts fzf. The session loop sees that file, flips a local `use_full_height` flag, and restarts fzf with `--height=100%` or the normal height. It uses the saved list file and the saved query. It does not run the source or filter again. Inside tmux with `FCB_TMUX_OPTS` set, core uses the tmux popup option instead of a height option.

## Word span

Word breaks are space, tab, newline, `"`, `'`, `@`, `>`, `<`, `=`, `;`, `|`, `&`, `(`, and `:`.

`fcb_parse_word` in `$FCB_BIN/lib/fcb-common.bash` parses the line at the cursor. It fills three caller-named variables: word, start, and trailing text.

- The word is the text between the last word break before the cursor and the cursor.
- The start index is where that word starts.
- The trailing text is the rest of the line from the next word break.

The widget keeps start and trailing as local variables. It replaces the span from start to trailing with the session result. Core does not expand or split `FCB_WORD`; plugin scripts do that.

## Result handling

fzf prints accepted field 2 values, one per line, to `$FCB_SESSION_DIR/out`.

- If fzf exits non-zero or prints nothing, core returns no result text.
- Otherwise core runs `$FCB_RESULT` with those values on stdin and sends its stdout to `$FCB_SESSION_DIR/result`.
- If the result hook exits non-zero or prints nothing, core returns no result text. Hook stderr is shown as is.
- The session stores non-empty result text in `_FCB_SESSION_RESULT` and returns the fzf exit status.
- The widget replaces the word span with the result text. The CLI prints the result text with a newline.

## Reloads

Core does not rescan except for the height toggle.

- A binding that reloads the list uses `reload(<command>)`. The command prints 3-field records. Default bindings call `$FCB_BIN/../plugins/fs/fcb-list`.
- A binding that needs a computed fzf action uses `transform(<command>)`. The command prints one fzf action string. Default bindings call `$FCB_BIN/../plugins/fs/fcb-reload` and `$FCB_BIN/../plugins/fs/fcb-bookmarks`.

## Bindings format

The bindings hook prints one line per binding:

```text
key<TAB>fzf-action<TAB>help label
```

Core uses the first two fields and ignores the label. It adds the core bindings first, then each hook line as `--bind key:action`. fzf accepts several `--bind` options, and a later option for the same key replaces the earlier one. Lines with an empty key or action are skipped.

The help text is a file named by `FCB_HELP`. The help key runs the pager (`FCB_HELP_PAGER`, default `less`) on that file. With `FCB_HELP_INLINE=1`, core also adds the file text as an fzf header. The file is shown as is and needs no escaping.
