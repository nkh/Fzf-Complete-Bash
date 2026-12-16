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
| Cycle kind lens (all → dirs → files) | `alt-f` |
| Cycle named filter sets (rescan) | `alt-e` |
| Toggle bindings cheat-sheet header | `alt-h` |
| Toggle hidden files | `alt-.` |
| Toggle subdirectory scan (rescan) | `alt-d` |
| Toggle preview window | `alt-p` |
| Toggle size column | `alt-z` |
| Toggle height HEIGHT ↔ 100% | `alt-s` |
| Toggle navigation on/off | `alt-n` |
| Select all | `alt-a` |
| Deselect all | `alt-A` |
| Descend into directory | `right` (when navigation is on) |
| Ascend to parent | `left` (when navigation is on) |
| Mark / unmark (multi-select) | `tab` |

## Kind lens (alt-f)

One key cycles three states — **all → dirs → files → all** — narrowing the
live list to directories or to non-directories (files and symlinks) without a
rescan. The active lens shows as a chip (`[dirs]`, `[files]`) in the info line.

- The lens is a **display-layer filter**: it re-filters the cached records of
  the current scan, so it is instant and works with custom sources too
  (every record carries its kind field).
- It **persists across navigation**: descending in dirs-only mode keeps
  showing only subdirectories of the new root. The query resets on
  navigation; the lens does not.
- It resets only on a new session, starting from `FZF_COMPLETE_KIND_FILTER`.
- `select-all` under an active lens selects every visible entry of that kind
  — the selection count in the info line makes the scope visible.
- Complements `FZF_COMPLETE_FIND_TYPE` (which filters at scan time and stays
  fixed for the session).

## Help header (alt-h)

**alt-h** toggles a one-line cheat sheet in the fzf header, built from your
*configured* keys (rebound keys show their new names). With a custom
`FZF_COMPLETE_HELP` line the key cycles: your line → cheat sheet → empty;
without one: cheat sheet → empty.

## Filter sets (alt-e)

Named filter sets (defined via `FZF_COMPLETE_FILTER_SET_<name>`, see
[Environment variables](variables.md)) are cycled with **alt-e**: each press
enables the next defined set — a rescan-style action, exactly like the
hidden-files toggle in feel. Once every set is active, the next press clears
back to none. Active sets render as `set:name` chips in the info line.

## The info line (status strip)

The line to the right of the query is a live status strip, refreshed on every
keystroke by fzf's `--info-command`:

```text
~/proj  4/40 (200) · sel 3 · 1.2M
└ path   └ pos/matches (total)  └ selection: count + total size
```

- The selection segment (`· sel N · SIZE`) appears only while entries are
  marked, so single-select workflows see no change.
- The size total covers the selected entries themselves (directories count
  their own `stat` size, not their contents).
- After `select-all` over a very large list, the size may show `?` — fzf drops
  the `{+n}` placeholder expansion when it would exceed the OS argument limit,
  so the mirror cannot be built.
- The count requires fzf ≥ 0.75 (`FZF_SELECT_COUNT`); on older fzf the segment
  never appears (the rest of the strip still works).
- Disable the whole segment with `FZF_COMPLETE_SELECTION_FEEDBACK=0`.

Later features render persistent state chips (kind filter, filter sets,
truncation marker) into the same strip.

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
