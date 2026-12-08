# Preview

```bash
export FZF_COMPLETE_PREVIEW=1   # start with the preview window visible
```

The preview window is **always registered** so it can be toggled in-session.
When `PREVIEW=0`, it starts **hidden**. Toggle with **alt-h**
(`FZF_COMPLETE_BIND_TOGGLE_PREVIEW`, fzf `toggle-preview`).

## Per-type commands

| Variable | Default when empty |
|----------|-------------------|
| `FZF_COMPLETE_PREVIEW_FILE` | `bat …` or `head -n 200` |
| `FZF_COMPLETE_PREVIEW_DIR` | `tree -L 2 -a -C` or `ls -la` |
| `FZF_COMPLETE_PREVIEW_BINARY` | `file` + `stat` |

`{}` is replaced by the fzf path field placeholder (always field **4**).

```bash
export FZF_COMPLETE_PREVIEW_FILE='bat --style=plain --color=always --line-range=:120 -- {}'
export FZF_COMPLETE_PREVIEW_DIR='eza -la --tree --level=2 -- {}'
export FZF_COMPLETE_PREVIEW_BINARY='hexdump -C -n 256 -- {}'
```

The widget picks dir vs binary vs text using `test -d` and `file --mime`.
