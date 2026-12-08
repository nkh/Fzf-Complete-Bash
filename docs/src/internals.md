# Internals

## Record format

Discovery emits stable records:

```text
mtime_epoch<TAB>size_bytes<TAB>kind<TAB>path
```

## Display columns

Rows fed to fzf are always four fields so size can be toggled at runtime
(`change-with-nth`) without changing the accept field:

| `SHOW_SIZE` | Visible via `--with-nth` | `--with-nth` | `--accept-nth` |
|-------------|--------------------------|--------------|----------------|
| `0` | age, name | `1,3` | `4` |
| `1` | age, size, name | `1,2,3` | `4` |

Underlying columns: `age`, `size`, `name`, `fullpath`. The full path is always
the last field (never shown by `--with-nth`).

## Reload script

Session toggles write a temporary shell script that fzf `reload(...)` or
`execute-silent(...)` runs. State under the session temp directory includes:

`ROOT`, `HIDDEN`, `SCAN_SUBDIRS`, `MAXDEPTH`, `SHOW_SIZE`, `NAV`.

| Action | Mechanism |
|--------|-----------|
| Hidden / subdirs | `reload` + rescan |
| Size column | `change-with-nth(1,2,3\|1,3)` + state flip |
| Preview | fzf built-in `toggle-preview` (window always registered) |
| Height 100% | abort + outer restart loop with `--height=100%` |
| Navigation on/off | state flag; left/right no-op when off |

## Config load

`_fzf_complete_load_config` reads `KEY=value` lines, strips inline `#` comments when the value is unquoted, and skips keys already present in the environment.
