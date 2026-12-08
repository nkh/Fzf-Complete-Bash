# Configuration overview

## Priority (highest wins)

1. **Environment variables** already set when the script is sourced  
2. **Config file** `~/.config/fzf-complete/config` (or `$FZF_COMPLETE_CONFIG`)  
3. **Built-in defaults**

```bash
# force a custom config path
export FZF_COMPLETE_CONFIG=/path/to/my-fzf-complete.conf
source /path/to/fzf-complete.bash
```

## Config file format

```bash
# comments start with #
FZF_COMPLETE_HEIGHT=40%                 # inline comments are stripped
FZF_COMPLETE_NAVIGATION=1
```

Only keys matching `FZF_COMPLETE_*` are read. Values must not rely on shell expansion inside the file (they are taken literally after comment strip).

## Editing

```bash
make config                  # opens $USER config in $EDITOR
# or:
$EDITOR ~/.config/fzf-complete/config
```

After changes, **re-source** the script in each open shell:

```bash
source ~/.local/share/fzf-complete/fzf-complete.bash
```

## Presets without editing the file

```bash
S=1 . scripts/fcs            # size + dirs-first
S=? . scripts/fcs            # help + current values
```

See [Presets (`fcs`)](fcs.md).

## Shell helpers

Flip settings for the next Ctrl-F without editing the config:

```bash
fzf_complete_toggle_size
fzf_complete_toggle_fullscreen   # HEIGHT ↔ 100%
fzf_complete_toggle_subdirs
fzf_complete_toggle_nav
```
