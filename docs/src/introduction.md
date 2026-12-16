# Introduction

**fzf-complete** is a Bash Readline widget that lists path candidates with
`find` (or `fd` when available) and lets you fuzzy-select one or more of them
with [fzf](https://github.com/junegunn/fzf).

Default binding: **Ctrl-F** on a path-like word.

Author: **Nadim Khemir**  
Repository: [github.com/nkh/fzf_file_complete](https://github.com/nkh/fzf_file_complete)

## What it does

1. Reads the word before the cursor (supports `~`, `$VAR`, and a pragmatic glob subset).
2. Discovers matching files, directories, and symlinks under a configurable depth.
3. Shows them in fzf (optional tmux popup, preview, size column, colours; runtime toggles for subdirs, preview, size, height, nav).
4. Inserts the selection(s) back into the command line — relative to `$PWD` when possible, with a trailing `/` on directories.

## Design priorities

- **Configurable**: almost every behaviour is an environment variable or config key.
- **Fast enough**: optional `fd`, batch colouring via `lscolors`, shallow depth by default.
- **Non-destructive defaults**: tmux popup off, navigation off, preview off — enable what you need.

## Related tools

| Tool | Role |
|------|------|
| `fzf` | Required — fuzzy UI |
| `find` (GNU) | Required — metadata (`-printf`) |
| `fd` | Optional — faster discovery |
| `lscolors` | Optional — path colouring |
| `bat` / `tree` | Optional — preview |
| `tmux` + `fzf-tmux` | Optional — popup mode |
