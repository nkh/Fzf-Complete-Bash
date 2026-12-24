# Named sources, leader keys and project config

## Named sources

A named source is a shell command stored in `FCB_SOURCES_<name>`. You can have as many as you like.

```sh
FCB_SOURCES_tracked='git ls-files -z | xargs -0 stat -c "%Y\t%s\tf\t%n"'
FCB_SOURCES_recent='find . -maxdepth 2 -type f -printf "%T@\t%s\tf\t%p\n"'
```

The command runs with `bash -c`. It can print either format, one record per line, tab-separated:

- Classic four fields: `mtime`, `size`, `kind`, `path`
- Short three fields: `tag`, `path`, `mtime size kind`

The path is absolute (or relative to `$PWD`). Missing metadata falls back to `mtime=0`, `size=0`, `kind=f`. The result goes through `FCB_FILTER`, sorting, and the usual display.

Keys (shown only when at least one named source exists and the plugin is `fs` or `git`):

| Key     | Variable                 | Action                                                  |
| ---     | ---                      | ---                                                     |
| `Alt-s` | `FCB_BIND_SOURCE_TOGGLE` | Toggle `FCB_SOURCE_TOGGLE`, or the first source by name |
| `Alt-c` | `FCB_BIND_SOURCE_CYCLE`  | Cycle default, then each source in name order           |
| `Alt-S` | `FCB_BIND_SOURCE_PICKER` | Pick `default` or a source in a small fzf list          |

The prompt shows the active source as `<name>> `, for example `tracked> /work`.

If a source command exits non-zero, the picker shows `source failed: <name>` in the prompt and falls back to the plugin's normal listing for that reload. If a source contains no valid records, the list is empty.

## Leader keys

A leader key is a prefix key for short actions. It is off unless both settings are set:

```sh
FCB_LEADER=alt-g
FCB_LEADER_BINDINGS='top=top; h=hidden; p=plugin git; s=source tracked'
```

Bindings are separated by `;` or newlines. Each entry is `key=action`. The key is what you type after the leader; the action is one of these names or a raw fzf action string:

| Action                | Effect                                                    |
| ---                   | ---                                                       |
| `top`                 | Jump to the first match                                   |
| `bottom`              | Jump to the last match                                    |
| `hidden`              | Toggle hidden files and reload                            |
| `gitignore`           | Toggle `.gitignore` filtering and reload                  |
| `subdirs`             | Toggle deep scan and reload                               |
| `preview`             | Toggle the preview                                        |
| `zoom`                | Toggle preview zoom                                       |
| `size`                | Toggle the size column and reload rows                    |
| `kind`                | Cycle the kind lens                                       |
| `sets`                | Cycle named filter sets                                   |
| `nav`                 | Toggle navigation                                         |
| `untracked`           | Toggle git untracked files and reload                     |
| `bookmarks`           | Open or close the bookmarks list                          |
| `plugin NAME`         | Switch to a built-in plugin (restarts the picker)         |
| `source NAME`         | Switch to a named source; `source default` clears it      |
| `source` (empty name) | Clear the active source                                   |
| *anything else*       | Passed to fzf as the action, for example `toggle-preview` |

How it works:

- Press the leader key. fzf clears the query, disables search, and changes the prompt to `Leader> `.
- Type the short key. If it is a prefix of another binding, the picker waits. If it matches one binding exactly and is not a prefix of another, the action runs and the query and search are restored.
- If nothing matches, the picker leaves leader mode and restores the query.
- `Esc` leaves leader mode and restores the query without doing anything.
- `Enter` runs the action for the typed key if it matches; otherwise it restores the query.

When a leader is configured, `Enter` and `Esc` belong to the leader logic; bookmark jumping still works inside the bookmarks list through the leader handler.

## Cursor memory

For `fs` and `git`, the picker remembers an entry for each directory:

- When you leave a directory with `Right` or `Left`, the focused entry is saved for that directory.
- When you enter a directory you have visited before, the cursor moves to the remembered entry.
- When you go back up, the cursor moves to the directory you just left.
- On the first visit to a directory, the cursor goes to the first row.

The memory lives in the session (`state.json`), so it lasts until you close the picker. The hook command is `load:transform(fcb __cursor load)`; it returns `pos(N)`, `first`, or `ignore`.

## Project config

When `FCB_PROJECT_CONFIG=1` (default), `fcb` looks for `.fcb.conf` in the target directory. The file uses the same assignment format as the user config. Its values override the user config files. Environment variables still win.

Settings:

| Variable                  | Default     | Meaning                        |
| ---                       | ---         | ---                            |
| `FCB_PROJECT_CONFIG`      | `1`         | read `.fcb.conf`               |
| `FCB_PROJECT_CONFIG_FILE` | `.fcb.conf` | file name                      |
| `FCB_PROJECT_CONFIG_ROOT` | `0`         | also search parent directories |

Example project file:

```sh
FCB_SHOW_SIZE=1
FCB_PLUGIN=git
FCB_EXCLUDE='dist build'
```

Set `FCB_PROJECT_CONFIG=0` in the environment or user config to ignore project files. For example:

```sh
fcb --plugin git ~/project
FCB_PROJECT_CONFIG=0 fcb ~/project
```

## Runtime gitignore toggle

`Alt-I` (`FCB_BIND_TOGGLE_GITIGNORE`, default `alt-i,alt-I`) toggles `.gitignore` filtering for the current session. It affects `fs`, `git`, and `rg`. The prompt shows the rescan result; reopen the picker to go back to the configured value. The starting value is `FCB_GITIGNORE=1`.

For `fs`, each visited directory's `.gitignore` is read, including nested files, anchored patterns, `**`, trailing `/`, and `!` exceptions. For `git`, ignored files show with `!!`; for `rg`, `rg` runs with `--no-ignore`.

## Preview zoom

`Alt-Shift-Z` (`FCB_BIND_TOGGLE_PREVIEW_ZOOM`, default `alt-Z`) toggles the preview window between its normal size and `FCB_PREVIEW_ZOOM_WINDOW` (default `right:85%:wrap`). Press it again to return to the normal preview window.
