# Source switching

The filesystem plugin can switch its listing source while the picker is open. The default source is the filesystem find. Named sources are `FCB_SOURCES_*` commands:

```sh
FCB_SOURCES_git="$FCB_BIN/../plugins/git/fcb-git-source"
FCB_SOURCES_todo="$HOME/bin/todo-source"
FCB_SOURCE_TOGGLE=git
FCB_BIND_SOURCE_TOGGLE=alt-o
FCB_BIND_SOURCE_CYCLE=alt-c
FCB_BIND_SOURCE_PICKER=alt-C
```

Each named source is a command path with optional arguments. It prints the normal 3-field records: display, absolute path, and user data. The filesystem filter still runs on the records.

## Bindings

- `FCB_BIND_SOURCE_TOGGLE` toggles between the default find and `FCB_SOURCE_TOGGLE`. When `FCB_SOURCE_TOGGLE` is empty, the first defined `FCB_SOURCES_*` name is used.
- `FCB_BIND_SOURCE_CYCLE` cycles through the default source and every defined named source.
- `FCB_BIND_SOURCE_PICKER` opens a nested fzf list with `default` and every defined source name. Cancelling keeps the current source.
- A leader mapping such as `s=source git` switches directly to one source. See [Leader keys](leader-keys.md).

Source bindings appear only when at least one `FCB_SOURCES_*` variable is defined. Empty binding values disable the key.

## State and info line

The active source name is saved in `$FCB_SESSION_DIR/fs/state` as `source`. Reloads, toggles, navigation, and plugin switches in the same session keep it. The info line shows the active name before the path, for example `git> src`.

The previous source is saved as `source_prev`. When a named source fails, the helper writes an error to `$FCB_SESSION_DIR/fs/status`, restores the previous source, and runs the default find. The info line shows the error message. An undefined source name is rejected with `source not defined: NAME`.

Switching a source clears the query so the new list is visible. A failing source may already have printed nothing; its output is buffered and only shown when the command exits 0.

## Picker details

`fcb-source-picker pick` runs the nested fzf and writes the chosen name to `$FCB_SESSION_DIR/fs/source-pick`. `fcb-source-picker check` applies the choice through `fcb-fs-state set-source` and returns `reload(<fcb-list>)+clear-query+first`, or `ignore` when nothing was chosen.

## Tests

`t/18-sources.bash` checks set, toggle, cycle, picker with a fake fzf, cancel, failure fallback, status text, info label, and bindings.
