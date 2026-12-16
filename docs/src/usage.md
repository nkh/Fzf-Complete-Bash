# Usage

## Binding

When the shell is interactive, the script installs:

```bash
bind -x '"\C-f": fzf_complete_path'
```

Change the key in your `~/.bashrc` after sourcing if you prefer another chord.

## Word under the cursor

The widget takes the shell word before the cursor:

| You type | Behaviour |
|----------|-----------|
| *(empty)* | List current directory |
| `src/` | List under `src/` |
| `src/ma` | Prefix-filter basenames starting with `ma` |
| `*.md` | Glob (pragmatic subset; no recursive `**`) |
| `$HOME/pr` | Expands `$HOME` then completes |
| `~/pr` | Expands `~` then completes |

Command substitution in the word (`$(...)`, backticks) is **not** expanded (safety).

## Keys inside fzf

| Key | Action |
|-----|--------|
| **Tab** | Multi-select toggle |
| **Enter** | Accept |
| **Esc** / **Ctrl-C** | Abort |
| **alt-d** | Toggle subdirectory scan + rescan |
| **alt-p** | Show / hide preview |
| **alt-z** | Show / hide size column |
| **alt-f** | Cycle kind lens: all → dirs → files |
| **alt-s** | Toggle height `HEIGHT` ↔ `100%` (restarts list, keeps query) |
| **alt-n** | Enable / disable navigation |
| **alt-.** | Toggle hidden files + rescan |
| **right** | Descend into directory (when nav on) |
| **left** | Ascend to parent (when nav on) |
| **alt-a** / **alt-A** | Select all / deselect all |

Empty `FZF_COMPLETE_BIND_*` values disable the corresponding bind.

## What gets inserted

See [Path display & insertion](paths.md). Short version:

- Under `$PWD` → relative path
- Directory → trailing `/`, no trailing space
- File → trailing space
