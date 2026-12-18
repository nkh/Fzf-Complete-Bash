# Static helpers

The widget does not write helper scripts at runtime. These scripts are
installed once next to the library and called by fzf binds:

| Script | Role |
| --- | --- |
| `fcb-reload ACTION [ARG]` | reload/transform helper: `list`, `render`, `kind`, `toggle-hidden`, `toggle-subdirs`, `toggle-size`, `toggle-nav`, `toggle-sets`, `descend`, `ascend` |
| `fcb-info` | `--info-command` helper: title, counts, picked size |
| `fcb-pick ACTION` | `toggle`, `all`, `clear`: persistent marks across directories |
| `fcb-bookmarks ACTION [INDEX]` | `add`, `remove`, `toggle`, `enter`, `escape`: directory bookmarks |
| `fcb-sel-sync` | records marked indices from `{+4}` (legacy helper) |
| `fcb-preview INDEX` | preview helper: resolves the index and runs the preview command |

The commands `fcb` (path picker, prints selected paths) and `fcb-ctl` (config
and presets) are installed in `$PREFIX/bin` and under `scripts/`.

Each helper uses `FZF_COMPLETE_TMP`, which the widget exports. That directory
holds:

| File | Content |
| --- | --- |
| `entries` | plain 5-field records with index |
| `state` | `MODE`, `ROOT`, `PREFIX`, `HIDDEN`, `SCAN`, `DEPTH`, `KIND`, `SHOW_SIZE`, `NAV`, `SETS` |
| `prompt` | shortened title path |
| `picked` | persistent marks: `size<TAB>path` per line |
| `selset` | marked indices (legacy helper) |
| `selall` | marker for an oversized selection (legacy helper) |
| `plain` | uncoloured display rows when colour is on |

`fcb-reload` finds the library next to itself, or one directory up. This
covers both the installed layout and the repository layout.
