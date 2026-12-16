# Quick start

```bash
# after install + source
cd ~/projects
# type a command, then Ctrl-F on the path word:
cp <Ctrl-F>
```

## Useful first settings

```bash
# Show sizes, dirs first, preview, navigation, and subdirectory scan
export FZF_COMPLETE_SHOW_SIZE=1
export FZF_COMPLETE_DIRS_FIRST=1
export FZF_COMPLETE_PREVIEW=1
export FZF_COMPLETE_NAVIGATION=1
export FZF_COMPLETE_SCAN_SUBDIRS=1

# Or use the preset helper (must be sourced):
S=all . /path/to/share/fzf-complete/scripts/fcs
```

## Keys worth knowing

| Key | Action |
|-----|--------|
| **alt-d** | Toggle subdirectory scan |
| **alt-p** | Preview on/off |
| **alt-z** | Size column on/off |
| **alt-f** | Kind lens: all → dirs → files |
| **alt-s** | Height `HEIGHT` ↔ `100%` |
| **alt-n** | Navigation on/off |
| **alt-.** | Hidden files on/off |

## Minimal config file

`~/.config/fzf-complete/config`:

```bash
FZF_COMPLETE_HEIGHT=40%
FZF_COMPLETE_SHOW_SIZE=1
FZF_COMPLETE_NAVIGATION=1
FZF_COMPLETE_PREVIEW=1
FZF_COMPLETE_SCAN_SUBDIRS=1
```

Reload after edits:

```bash
source ~/.local/share/fzf-complete/fzf-complete.bash
```
