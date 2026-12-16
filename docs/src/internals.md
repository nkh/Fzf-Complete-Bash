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

`ROOT`, `HIDDEN`, `SCAN_SUBDIRS`, `MAXDEPTH`, `SHOW_SIZE`, `NAV`, `KIND`.

Other session state under the temp directory:

| File | Meaning |
|------|---------|
| `prompt` | Listing path shown by the info line |
| `status` | Persistent state chips (kind lens, filter sets, truncation marker) |
| `selset` | Mirror of the currently marked paths (selection feedback) |
| `selall` | Present when the size total is unknown (oversized select-all) |
| `records` | Unfiltered sorted records of the last scan (kind lens source) |
| `state` | Session state (`ROOT`, `HIDDEN`, `SCAN_SUBDIRS`, `MAXDEPTH`, `SHOW_SIZE`, `NAV`, `KIND`) |
| `truncated` | `1` when the last scan tripped `MAX_ENTRIES` (select-all guard) |

## Info line

The `--info-command` child prints: path · status chips · `pos/matches (total)`
· `sel N · size`. Count comes from fzf's `FZF_SELECT_COUNT` (≥ 0.75). The
size total joins the `selset` mirror against `entries` in one awk pass; the
mirror is maintained by `tab`/`btab`/select-all wrappers (`execute-silent`)
and pruned on every reload. Select-all over a list whose `{+4}` expansion
would exceed the OS argument limit leaves the literal placeholder, which
marks the total as unknown (`?`).

| Action | Mechanism |
|--------|-----------|
| Hidden / subdirs | `reload` + rescan |
| Size column | `change-with-nth(1,2,3\|1,3)` + state flip |
| Preview | fzf built-in `toggle-preview` (window always registered) |
| Height 100% | abort + outer restart loop with `--height=100%` |
| Navigation on/off | state flag; left/right no-op when off |

## Config load

`_fzf_complete_load_config` reads `KEY=value` lines, strips inline `#` comments when the value is unquoted, and skips keys already present in the environment.
