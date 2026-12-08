# Presets (`fcs`)

`scripts/fcs` is **sourceable** (it exports variables into your current shell).

```bash
S=1 . /path/to/share/fzf-complete/scripts/fcs
```

| `S=` | Effect |
|------|--------|
| `0` | Reset to built-in defaults |
| `1` | Size column + directories first |
| `2` | Preview on |
| `3` | Navigation (left/right) |
| `4` | Git-tracked source |
| `5` | Filter node_modules/build/… |
| `6` | Hide hidden files by default |
| `7` | Files only (`FIND_TYPE=f`) |
| `8` | Directories only (`FIND_TYPE=d`) |
| `9` | `MAXDEPTH=3` |
| `10` | Scan subdirectories (`SCAN_SUBDIRS=1`) |
| `11` | Height 100% (`FULLSCREEN=1`) |
| `all` | Size + dirs-first + preview + navigation + subdirs |
| `?` | Help + sorted list of **all** current options and bindings |

```bash
S=? . scripts/fcs
S=0 . scripts/fcs                 # clean slate
S=7 . scripts/fcs                 # files only for this shell
S=10 . scripts/fcs                # subdirectory scan
```

`S=?` prints every known `FZF_COMPLETE_*` key (including runtime binds such as
`alt-d` / `alt-h` / `alt-z` / `alt-f` / `alt-n` / `alt-.`).
