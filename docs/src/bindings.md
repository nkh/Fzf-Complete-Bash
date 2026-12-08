# Key bindings

## Readline

Default after sourcing:

```bash
bind -x '"\C-f": fzf_complete_path'
```

Override in `~/.bashrc` **after** sourcing the script if needed.

## Inside fzf

Configured via `FZF_COMPLETE_BIND_*` variables (see [Environment variables](variables.md)).

| Action | Default key |
|--------|-------------|
| Toggle hidden files | `alt-.` |
| Toggle subdirectory scan (rescan) | `alt-d` |
| Toggle preview window | `alt-h` |
| Toggle size column | `alt-z` |
| Toggle height HEIGHT ↔ 100% | `alt-f` |
| Toggle navigation on/off | `alt-n` |
| Select all | `alt-a` |
| Deselect all | `alt-A` |
| Descend into directory | `right` (when navigation is on) |
| Ascend to parent | `left` (when navigation is on) |

Set a bind variable to empty to disable it:

```bash
export FZF_COMPLETE_BIND_TOGGLE_HIDDEN=
```

Do not use `ctrl-a` / `ctrl-b` if you rely on tmux’s prefix keys.

## Shell helpers

These flip settings for the **next** Ctrl-F session:

```bash
fzf_complete_toggle_size
fzf_complete_toggle_fullscreen
fzf_complete_toggle_subdirs
fzf_complete_toggle_nav
```
