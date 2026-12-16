# fzf-complete

![fzf-complete in action](docs/screenshot.png)

**Fuzzy, multi-select path completion for Bash — ranked by modification time.**

Press **Ctrl-F** for an interactive fzf browser. Tab stays the normal completer.

- Prefix matches and partial paths  
- Glob expansion (`*.c`, `$NDO/*.md`, …)  
- Multi-select, mtime ranking, optional size column  
- Directories-first grouping, hidden-file toggle  
- User filter pipeline, preview window  
- Ascend/descend navigation  
- Custom candidate sources (e.g. git-tracked files)  
- tmux popup via **fzf-tmux** (shell pane is not cleared)

---

## Requirements

- Bash 4+ with Readline (`bind -x`)
- [fzf](https://github.com/junegunn/fzf) ≥ 0.30 (with `fzf-tmux` for popup mode)
- GNU `find` (`-printf`, `-maxdepth`, `-files0-from`)
- Optional: `lscolors`, `bat`, `tree`
- Utilities: `date`, `sort`, `sed`, `awk`, `paste`, `cut`, `mktemp`, `stat`, `compgen`

```bash
make check
make test
```

---

## Installation

```bash
git clone https://github.com/nkh/fzf_file_complete.git
cd fzf_file_complete
make install                 # or: make install PREFIX=$HOME/.local
```

`make install` installs the script and creates a documented config at  
`~/.config/fzf-complete/config` (if missing).

```bash
# ~/.bashrc
source /usr/local/share/fzf-complete/fzf-complete.bash
```

```bash
make config                  # edit config in $EDITOR
```

---

## Configuration

Priority (highest wins):

1. Environment variables set **before** sourcing the script  
2. Config file (`~/.config/fzf-complete/config`)  
3. Built-in defaults  

| Key | Default | Description |
|-----|---------|-------------|
| `FZF_COMPLETE_HEIGHT` | `12` | fzf height (non-tmux) |
| `FZF_COMPLETE_FULLSCREEN` | `0` | use height 100% (overrides HEIGHT) |
| `FZF_COMPLETE_LAYOUT` | `reverse` | fzf layout |
| `FZF_COMPLETE_BORDER` | `0` | border on/off |
| `FZF_COMPLETE_TMUX` | `0` | tmux popup (uses **fzf-tmux**) |
| `FZF_COMPLETE_TMUX_OPTS` | `-p 80%,60%` | fzf-tmux layout flags |
| `FZF_COMPLETE_SHOW_HIDDEN` | `1` | show hidden files by default |
| `FZF_COMPLETE_BIND_TOGGLE_HIDDEN` | `alt-.` | toggle hidden inside fzf |
| `FZF_COMPLETE_BIND_SELECT_ALL` | `alt-a` | select all entries |
| `FZF_COMPLETE_BIND_DESELECT_ALL` | `alt-A` | deselect all entries |
| `FZF_COMPLETE_COLOR` | `1` | pipe all paths through `lscolors` once |
| `FZF_COMPLETE_DIRS_FIRST` | `0` | list directories before files |
| `FZF_COMPLETE_SHOW_SIZE` | `0` | show size column |
| `FZF_COMPLETE_SELECTION_FEEDBACK` | `1` | live `· sel N · size` in the info line (needs fzf ≥ 0.75) |
| `FZF_COMPLETE_KIND_FILTER` | `all` | startup kind lens: `all` / `dirs` / `files` — cycle in-session with **alt-f** |
| `FZF_COMPLETE_MAX_ENTRIES` | `10000` | candidate cap per scan (`0` = unlimited); truncated scans show `[10000+]` and disable select-all |
| `FZF_COMPLETE_FILTER` | *(empty)* | filter pipeline on paths |
| `FZF_COMPLETE_EXCLUDE` | *(empty)* | one-off exclude globs, space-separated |
| `FZF_COMPLETE_FILTER_SETS_ACTIVE` | *(empty)* | named sets enabled at startup |
| `FZF_COMPLETE_FILTER_SET_<name>` | — | define a set: comma-separated globs (≤ 32/set) |
| `FZF_COMPLETE_GITIGNORE` | `1` | honor `.gitignore` files during traversal (works outside git) |
| `FZF_COMPLETE_PREVIEW` | `0` | start with preview window visible |
| `FZF_COMPLETE_PREVIEW_FILE` | auto | preview cmd for text files |
| `FZF_COMPLETE_PREVIEW_DIR` | auto | preview cmd for directories |
| `FZF_COMPLETE_PREVIEW_BINARY` | auto | preview cmd for binaries |
| `FZF_COMPLETE_NAVIGATION` | `0` | enable ascend/descend |
| `FZF_COMPLETE_BIND_DESCEND` | `right` | enter directory |
| `FZF_COMPLETE_BIND_ASCEND` | `left` | parent directory |
| `FZF_COMPLETE_SCAN_SUBDIRS` | `0` | scan subdirectories (uses SUBDIRS_DEPTH) |
| `FZF_COMPLETE_SUBDIRS_DEPTH` | `5` | maxdepth when subdirectory scan is on |
| `FZF_COMPLETE_BIND_TOGGLE_SUBDIRS` | `alt-d` | toggle subdir scan + rescan |
| `FZF_COMPLETE_BIND_TOGGLE_PREVIEW` | `alt-p` | show/hide preview |
| `FZF_COMPLETE_BIND_TOGGLE_SIZE` | `alt-z` | show/hide size column |
| `FZF_COMPLETE_BIND_KIND_FILTER` | `alt-f` | cycle kind lens all → dirs → files |
| `FZF_COMPLETE_BIND_SETS_CYCLE` | `alt-e` | cycle the named filter sets |
| `FZF_COMPLETE_BIND_HELP` | `alt-h` | toggle the bindings cheat-sheet header |
| `FZF_COMPLETE_BIND_TOGGLE_FULLSCREEN` | `alt-s` | toggle height HEIGHT ↔ 100% (restarts fzf) |
| `FZF_COMPLETE_BIND_TOGGLE_NAV` | `alt-n` | enable/disable ascend & descend |
| `FZF_COMPLETE_SOURCE` | *(empty)* | custom candidate source command |

Every key is documented in the config file.

### Runtime toggles (inside fzf)

| Key | Action |
|-----|--------|
| `alt-f` | Cycle the kind lens: all → dirs → files (no rescan, persists across navigation) |
| `alt-e` | Cycle the named filter sets: each press adds the next set; after all, clear (rescans) |
| `alt-h` | Toggle a bindings cheat sheet in the header (built from your configured keys) |
| `alt-d` | Toggle subdirectory scan (depth 1 ↔ `SUBDIRS_DEPTH`) and rescan |
| `alt-p` | Show / hide preview window |
| `alt-z` | Show / hide size column (`change-with-nth`; needs recent fzf) |
| `alt-s` | Toggle height between `HEIGHT` and `100%` (restarts list, keeps query) |
| `alt-n` | Enable / disable navigation (left/right) |
| `alt-.` | Toggle hidden files and rescan |
| `left` / `right` | Ascend / descend (when navigation is on) |
| `Tab` | Multi-select — the info line shows `sel N · total size` while you mark |

The info line (right of the query) is a live status strip: listing directory,
session state, `pos/matches (total)`, and — while items are marked — the
selection count and its total size (`sel 3 · 1.2M`). The size total covers the
selected entries themselves (directory contents are not walked); after
`select-all` over a very large list it may show `?` when the marked set was too
big to mirror.

When a scan is truncated by the candidate cap, the strip shows a persistent
`[10000+]` chip for the whole session (not just at load time) and `select-all`
is disabled — accepting every entry of an invisible truncated list would
select things you cannot see. Raise `FZF_COMPLETE_MAX_ENTRIES` or type a query
to narrow. Under the cap, enumeration is **breadth-first** (`fd` natively,
per-depth `find` passes, or `bfs` when installed), so a capped deep scan shows
the shallowest entries of the whole tree — depth 1 fully enumerated, then
depth 2, and so on — rather than one random-looking deep subtree.

Shell helpers (affect the next Ctrl-F):

```bash
fzf_complete_toggle_size
fzf_complete_toggle_fullscreen
fzf_complete_toggle_subdirs
fzf_complete_toggle_nav
```

### Examples

```bash
# Drop build artefacts
export FZF_COMPLETE_FILTER='grep -Ev "/(\.git|node_modules|build|dist|target)/"'

# Named filter sets (composable, runtime-toggleable with alt-e)
export FZF_COMPLETE_FILTER_SET_web='node_modules, dist, *.min.js'
export FZF_COMPLETE_FILTER_SET_python='__pycache__, *.pyc'
export FZF_COMPLETE_FILTER_SETS_ACTIVE='python build'   # enabled at startup

# One-off exclusion without config
export FZF_COMPLETE_EXCLUDE='*.log *.tmp'

# Directories first + sizes + preview
export FZF_COMPLETE_DIRS_FIRST=1
export FZF_COMPLETE_SHOW_SIZE=1
export FZF_COMPLETE_PREVIEW=1

# Git-tracked files ONLY — replaces filesystem scan entirely
export FZF_COMPLETE_SOURCE="bash /usr/local/share/fzf-complete/examples/git-source.bash"

# tmux popup without clearing the shell pane
export FZF_COMPLETE_TMUX=1
```

### Exclusions and .gitignore

Exclusions are additive across three sources, applied to the record stream:
**named sets** (`FZF_COMPLETE_FILTER_SET_<name>`), the **one-off variable**
(`FZF_COMPLETE_EXCLUDE`), and **native `.gitignore`** — honored during
traversal with `FZF_COMPLETE_GITIGNORE=1` (default). `.gitignore` support
works outside git and outside work trees: a `.gitignore` is just a file of
patterns. Negations (`!pattern`) are honored, deeper `.gitignore` files win,
and directory patterns (`dir/`) exclude the tree and its contents. A set
pattern with no slash matches the entry itself **and everything inside it**
(users mean "hide that tree"). Order in the pipeline: discovery → gitignore →
exclude sets → user `FZF_COMPLETE_FILTER` → sort → display.

---


### Find scope

| Variable | Default | Meaning |
|----------|---------|---------|
| `FZF_COMPLETE_MAXDEPTH` | `1` | Passed to `find -maxdepth` when subdirectory scan is **off**. |
| `FZF_COMPLETE_SCAN_SUBDIRS` | `0` | `1` = scan subdirectories (uses `SUBDIRS_DEPTH`). Toggle with **alt-d**. |
| `FZF_COMPLETE_SUBDIRS_DEPTH` | `5` | Depth used when subdirectory scan is on. |
| `FZF_COMPLETE_USE_FD` | `auto` | Use `fd` for discovery when installed (`auto`/`1`/`0`). |
| `FZF_COMPLETE_FIND_TYPE` | `fdl` | What to list, as letters: **`f`** file, **`d`** directory, **`l`** symlink. Combine freely (`f`, `d`, `fd`, `fdl`, …). |

Examples:

```bash
# Scan subdirectories by default
export FZF_COMPLETE_SCAN_SUBDIRS=1
export FZF_COMPLETE_SUBDIRS_DEPTH=5

# Or fixed deep maxdepth without the toggle
export FZF_COMPLETE_MAXDEPTH=4
export FZF_COMPLETE_FIND_TYPE=f

# Directories only (handy for cd-like workflows)
export FZF_COMPLETE_FIND_TYPE=d

# Or via fcs presets
S=7 . /path/to/scripts/fcs   # files only
S=8 . /path/to/scripts/fcs   # directories only
S=9 . /path/to/scripts/fcs   # MAXDEPTH=3
S=10 . /path/to/scripts/fcs  # SCAN_SUBDIRS=1
S=11 . /path/to/scripts/fcs  # height 100%
```


## Path display and insertion

Two independent options control what you **see** in fzf and what is **typed** on the line.

| `SHOW_FULL_PATH` | `INSERT_FULL_PATH` | List shows | Inserted on the command line |
|------------------|--------------------|------------|------------------------------|
| `0` (default) | `0` (default) | Relative to the current listing dir (`docs/`, `a.txt`) | Relative to shell `$PWD` when the path is under `$PWD`; otherwise absolute |
| `0` | `1` | Relative to the listing dir | Always absolute |
| `1` | `0` | Absolute paths in the list | Relative to `$PWD` when under `$PWD`; otherwise absolute |
| `1` | `1` | Absolute paths in the list | Always absolute |

Notes:

- The fzf **title** (right of the query) is the directory you navigated to; hide it with `FZF_COMPLETE_SHOW_TITLE=0`.
- `$HOME` → `~` in the title is controlled by `FZF_COMPLETE_PATH_TILDE` (default `1`).
- Internally the accept field is always the absolute path; only the visible columns and the final insert string change.

```bash
export FZF_COMPLETE_SHOW_FULL_PATH=0     # short names in the list (default)
export FZF_COMPLETE_INSERT_FULL_PATH=0   # prefer paths relative to $PWD (default)
```


### Window size (non-tmux)

`FZF_COMPLETE_HEIGHT` is passed to fzf as `--height`. Use a line count or a percentage:

```bash
export FZF_COMPLETE_HEIGHT=20      # 20 lines
export FZF_COMPLETE_HEIGHT=40%     # 40% of the terminal
```

When `FZF_COMPLETE_TMUX=1`, size comes from `FZF_COMPLETE_TMUX_OPTS` instead (e.g. `-p 80%,60%`).

## Usage

```text
vi ma<Ctrl-F>           prefix completion
ls *.zip<Ctrl-F>        glob browser (spaces in names OK)
ls $NDO/*.md<Ctrl-F>    variable + glob
```

Inside fzf (when enabled):

| Key | Action |
|-----|--------|
| `alt-f` | cycle kind lens: all → dirs → files |
| `alt-d` | toggle subdirectory scan + rescan |
| `alt-p` | show / hide preview |
| `alt-z` | show / hide size column |
| `alt-s` | toggle height HEIGHT ↔ 100% |
| `alt-n` | enable / disable navigation |
| `alt-.` | toggle hidden files + rescan |
| `right` | descend into selected directory (when nav on) |
| `left` | ascend to parent (when nav on) |
| `Tab` | multi-select |
| `Enter` | accept |

---

## Internal record format

Candidates are a stable four-field stream:

```text
mtime_epoch<TAB>size_bytes<TAB>kind<TAB>path
```

`kind` is `d` (directory), `f` (file), or `l` (symlink).

Display rows are always four columns so the size field can be shown or hidden
with fzf `change-with-nth` without changing `--accept-nth`:

| Size column | Display fields | `--with-nth` | `--accept-nth` |
|-------------|----------------|--------------|----------------|
| off | age, name, fullpath | `1,3` | `4` |
| on | age, size, name, fullpath | `1,2,3` | `4` |

Custom sources must emit the same four-field format. See `examples/git-source.bash`.

Filenames containing TAB or newline are not supported.

---

## Glob support (pragmatic subset)

| Pattern | Supported | Notes |
|---------|-----------|-------|
| `*`, `?`, `[…]` | yes | via `compgen -G` |
| `~`, `$VAR` | yes | expanded before globbing |
| `**` recursive | only if `shopt -s globstar` | not special-cased by this script |
| brace `{a,b}` | no | not expanded |
| extglob `?(…)` | only if `shopt -s extglob` | not special-cased |

---

## How it works

1. Extract the current word from the Readline buffer.  
2. Expand `$VAR` / `~` (command substitution is rejected).  
3. Discover candidates: custom source, or glob / prefix filesystem search.  
4. Apply `FZF_COMPLETE_FILTER` if set.  
5. Sort by mtime (optional directories-first).  
6. Build display rows (age, size, name, fullpath; size may be hidden via with-nth).  
7. Run fzf (or fzf-tmux).  
8. Insert shell-quoted selections back into the command line.

---


## Quick presets (`fcs`)

`scripts/fcs` is a small **sourceable** helper that exports settings into your current shell
(so the next Ctrl-F picks them up). Because a child process cannot change the
parent environment, it must be sourced:

```bash
S=0    . /path/to/scripts/fcs     # reset to defaults
S=1    . /path/to/scripts/fcs     # size column + directories first
S=2    . /path/to/scripts/fcs     # preview on
S=3    . /path/to/scripts/fcs     # navigation (right/left)
S=4    . /path/to/scripts/fcs     # git-tracked source
S=5    . /path/to/scripts/fcs     # filter node_modules/build/…
S=6    . /path/to/scripts/fcs     # hide hidden files by default
S=7    . /path/to/scripts/fcs     # files only
S=8    . /path/to/scripts/fcs     # directories only
S=9    . /path/to/scripts/fcs     # depth 3
S=10   . /path/to/scripts/fcs     # scan subdirectories
S=11   . /path/to/scripts/fcs     # height 100%
S=all  . /path/to/scripts/fcs     # size + dirs-first + preview + navigation + subdirs
S=?    . /path/to/scripts/fcs     # help + all options and bindings
```

Each call prints the active settings (including all runtime binds).

`fcs` also works as a **standalone command** — no sourcing, no make —
operating on the persistent config file (`~/.config/fzf-complete/config`):

```bash
fcs set FZF_COMPLETE_MAX_ENTRIES 5000   # write a key, no editor trip
fcs get FZF_COMPLETE_BIND_TOGGLE_SIZE   # effective value + where it comes from
fcs bindings                             # your effective key map
fcs config --key MAX_ENTRIES             # open the config at that key
fcs doc                                  # build/open the mdbook docs
fcs completion bash > ~/.local/share/bash-completion/completions/fcs
```

`fcs` with no arguments prints the subcommand list; see **fcs(1)**.

## Tests

```bash
make test
# or
bash t/run.bash
```

---

## License

MIT (or the license you choose when publishing).

---

## Acknowledgments

- [fzf](https://github.com/junegunn/fzf) by Junegunn Choi  
- Bash Readline `bind -x`
