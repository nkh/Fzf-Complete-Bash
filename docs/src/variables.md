# Environment variables

Every setting is a `FZF_COMPLETE_*` variable.  
Type: unless noted, `0`/`1` are booleans. Empty string often means “default command” or “disabled”.

---

## Window and tmux

### `FZF_COMPLETE_HEIGHT`

Height of the fzf list when **not** using a tmux popup.

| Example | Meaning |
|---------|---------|
| `12` | 12 lines |
| `40%` | 40% of the terminal |

```bash
export FZF_COMPLETE_HEIGHT=40%
```

### `FZF_COMPLETE_LAYOUT`

fzf `--layout` value.

```bash
export FZF_COMPLETE_LAYOUT=reverse          # default
export FZF_COMPLETE_LAYOUT=reverse-list
export FZF_COMPLETE_LAYOUT=default
```

### `FZF_COMPLETE_BORDER`

Draw a border around the fzf window. Default: `0`.

```bash
export FZF_COMPLETE_BORDER=1
```

### `FZF_COMPLETE_FULLSCREEN`

Start with `--height=100%` instead of `FZF_COMPLETE_HEIGHT`. Default: `0`.
Toggle in-session with **alt-f** (restarts fzf, keeps the query). Does **not**
open a tmux popup; popup only when `FZF_COMPLETE_TMUX=1`.

```bash
export FZF_COMPLETE_FULLSCREEN=1
```

### `FZF_COMPLETE_TMUX`

Use `fzf-tmux` when inside tmux.

```bash
export FZF_COMPLETE_TMUX=1
```

### `FZF_COMPLETE_TMUX_OPTS`

Arguments passed to `fzf-tmux` (popup size/position).

```bash
export FZF_COMPLETE_TMUX_OPTS="-p 80%,60%"
export FZF_COMPLETE_TMUX_OPTS="-w 70% -h 50%"
```

---

## Discovery

### `FZF_COMPLETE_MAXDEPTH`

Passed to `find -maxdepth` / `fd --max-depth` when subdirectory scan is **off**.
Default `1` (current directory only).

```bash
export FZF_COMPLETE_MAXDEPTH=3              # search three levels deep
```

### `FZF_COMPLETE_SCAN_SUBDIRS`

`1` = scan with `FZF_COMPLETE_SUBDIRS_DEPTH` instead of `MAXDEPTH`. Default: `0`.
Toggle in-session with **alt-d**.

```bash
export FZF_COMPLETE_SCAN_SUBDIRS=1
```

### `FZF_COMPLETE_SUBDIRS_DEPTH`

Depth used when `SCAN_SUBDIRS=1` (or after **alt-d**). Default: `5`.

```bash
export FZF_COMPLETE_SUBDIRS_DEPTH=5
```

### `FZF_COMPLETE_FIND_TYPE`

Which entry kinds to list — letters combined freely:

| Letter | Kind |
|--------|------|
| `f` | regular file |
| `d` | directory |
| `l` | symlink |

```bash
export FZF_COMPLETE_FIND_TYPE=fdl           # default: all
export FZF_COMPLETE_FIND_TYPE=f             # files only
export FZF_COMPLETE_FIND_TYPE=d             # directories only
export FZF_COMPLETE_FIND_TYPE=fd            # files + dirs, no bare symlinks filter
```

Presets: `S=7` files, `S=8` dirs, `S=9` depth 3 — see [fcs](fcs.md).

### `FZF_COMPLETE_USE_FD`

| Value | Behaviour |
|-------|-----------|
| `auto` | Use `fd` if installed (default) |
| `1` | Prefer `fd` (fall back to find if missing) |
| `0` | Always GNU `find` |

```bash
export FZF_COMPLETE_USE_FD=0                # force find
```

### `FZF_COMPLETE_SHOW_HIDDEN`

| Value | Behaviour |
|-------|-----------|
| `1` | Always list dotfiles (default) |
| `0` | Hide dotfiles unless the typed prefix starts with `.` |

```bash
export FZF_COMPLETE_SHOW_HIDDEN=0
```

Toggle interactively with `FZF_COMPLETE_BIND_TOGGLE_HIDDEN` (default `alt-.`) when the list is open.

### `FZF_COMPLETE_DIRS_FIRST`

```bash
export FZF_COMPLETE_DIRS_FIRST=1            # directories above files
```

### `FZF_COMPLETE_SHOW_SIZE`

Show the size column. Default: `0`. Toggle in-session with **alt-z**
(`change-with-nth`; needs a recent fzf). Display rows always carry four fields;
when off, `--with-nth=1,3` hides the size field.

```bash
export FZF_COMPLETE_SHOW_SIZE=1             # age + size + name columns
```

### `FZF_COMPLETE_COLOR`

```bash
export FZF_COMPLETE_COLOR=1                 # colour via lscolors (or type fallback)
export FZF_COMPLETE_COLOR=0
```

### `FZF_COMPLETE_FILTER`

Shell pipeline: receives **full paths** on stdin, prints paths to keep on stdout.

```bash
# Drop common junk directories
export FZF_COMPLETE_FILTER="grep -vE '(^|/)(node_modules|\\.git|dist)(/|$)'"
```

### `FZF_COMPLETE_SOURCE`

If set, **replaces** filesystem discovery. Command must print records:

```text
mtime_epoch<TAB>size_bytes<TAB>kind<TAB>path
```

`kind` is `f`, `d`, or `l`.

```bash
export FZF_COMPLETE_SOURCE="bash /path/to/examples/git-source.bash"
```

---

## Path title (top line)

### `FZF_COMPLETE_SHOW_TITLE`

Show the current listing directory after the query (plus index counts).

```bash
export FZF_COMPLETE_SHOW_TITLE=1            # default: path  3/10 (25)
export FZF_COMPLETE_SHOW_TITLE=0            # counts only: 3/10 (25)
```

### `FZF_COMPLETE_PATH_TILDE`

Map `$HOME` → `~` in the title path.

```bash
export FZF_COMPLETE_PATH_TILDE=1
```

### `FZF_COMPLETE_PATH_WIDTH` / `FZF_COMPLETE_PATH_MARGIN`

Title path shortening:

```bash
export FZF_COMPLETE_PATH_WIDTH=auto         # COLUMNS - PATH_MARGIN
export FZF_COMPLETE_PATH_MARGIN=24
export FZF_COMPLETE_PATH_WIDTH=40           # fixed max characters
```

### `FZF_COMPLETE_HELP`

Optional header line inside fzf (empty = no header).

```bash
export FZF_COMPLETE_HELP='tab:select  alt-.:hidden  alt-d:subdirs  alt-h:preview  left/right:nav'
```

---

## Display & insertion

### `FZF_COMPLETE_SHOW_FULL_PATH`

| Value | List shows |
|-------|------------|
| `0` (default) | Paths relative to the current listing directory |
| `1` | Absolute paths |

```bash
export FZF_COMPLETE_SHOW_FULL_PATH=0
```

### `FZF_COMPLETE_INSERT_FULL_PATH`

| Value | Inserted text |
|-------|----------------|
| `0` (default) | Relative to shell `$PWD` when under `$PWD`, else absolute |
| `1` | Always absolute |

Directories always keep a trailing `/` and do **not** get a trailing space.

```bash
export FZF_COMPLETE_INSERT_FULL_PATH=0
```

---

## Preview

### `FZF_COMPLETE_PREVIEW`

Start with the preview window visible (`1`) or hidden (`0`, default). The window
is always registered so **alt-h** can toggle it (`toggle-preview`).

```bash
export FZF_COMPLETE_PREVIEW=1
```

### `FZF_COMPLETE_PREVIEW_FILE` / `_DIR` / `_BINARY`

Override preview commands. Use `{}` as the path placeholder.

```bash
export FZF_COMPLETE_PREVIEW_FILE='bat --style=numbers --color=always -- {}'
export FZF_COMPLETE_PREVIEW_DIR='tree -L 3 -a -C -- {}'
export FZF_COMPLETE_PREVIEW_BINARY='xxd -l 256 -- {}'
```

Defaults when empty:

- file → `bat` or `head -n 200`
- dir → `tree -L 2 -a -C` or `ls -la`
- binary → `file` + `stat`

---

## Navigation

### `FZF_COMPLETE_NAVIGATION`

Enable ascend/descend at session start. Default: `0`. Toggle in-session with **alt-n**.

```bash
export FZF_COMPLETE_NAVIGATION=1
```

Enables parent/child directory browsing inside the fzf session.

### `FZF_COMPLETE_BIND_ASCEND` / `BIND_DESCEND`

```bash
export FZF_COMPLETE_BIND_ASCEND=left
export FZF_COMPLETE_BIND_DESCEND=right
```

Empty value disables that key.

---

## Key bindings (fzf)

| Variable | Default | Action |
|----------|---------|--------|
| `FZF_COMPLETE_BIND_TOGGLE_HIDDEN` | `alt-.` | Toggle dotfiles |
| `FZF_COMPLETE_BIND_TOGGLE_SUBDIRS` | `alt-d` | Toggle subdirectory scan + rescan |
| `FZF_COMPLETE_BIND_TOGGLE_PREVIEW` | `alt-h` | Show / hide preview |
| `FZF_COMPLETE_BIND_TOGGLE_SIZE` | `alt-z` | Show / hide size column |
| `FZF_COMPLETE_BIND_TOGGLE_FULLSCREEN` | `alt-f` | Toggle height HEIGHT ↔ 100% (restarts fzf) |
| `FZF_COMPLETE_BIND_TOGGLE_NAV` | `alt-n` | Enable / disable navigation |
| `FZF_COMPLETE_BIND_SELECT_ALL` | `alt-a` | Select all |
| `FZF_COMPLETE_BIND_DESELECT_ALL` | `alt-A` | Deselect all |
| `FZF_COMPLETE_BIND_ASCEND` | `left` | Parent dir |
| `FZF_COMPLETE_BIND_DESCEND` | `right` | Enter dir |

```bash
# Avoid keys already used by tmux (ctrl-a, ctrl-b, …)
export FZF_COMPLETE_BIND_SELECT_ALL=alt-a
export FZF_COMPLETE_BIND_TOGGLE_HIDDEN=
# empty = disabled
```

---

## Config location

### `FZF_COMPLETE_CONFIG`

```bash
export FZF_COMPLETE_CONFIG=~/.config/fzf-complete/config   # default
```
