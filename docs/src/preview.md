# Preview

The preview window is registered on every open. It starts visible. Set
`FZF_COMPLETE_PREVIEW=0` to start with it hidden. Toggle it with `Alt-V`.

fzf passes the display index (field `{4}`) to `fcb-preview`. The helper reads
the entries file and resolves the index to a path, then runs one of:

| Type | Default command | Override |
| --- | --- | --- |
| directory | `tree -L 2 -a -C` if installed, else `ls -la` | `FZF_COMPLETE_PREVIEW_DIR` |
| binary | `file` and `stat` | `FZF_COMPLETE_PREVIEW_BINARY` |
| text | `bat` if installed, else `head -n 200` | `FZF_COMPLETE_PREVIEW_FILE` |

Custom commands receive the path as `"$1"`. `{}` in the command is replaced
with `"$1"`.

```sh
FZF_COMPLETE_PREVIEW_FILE='sed -n "1,80p" "$1"'
```
