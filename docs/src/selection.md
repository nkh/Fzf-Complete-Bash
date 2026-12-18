# Selection feedback

Marks are stored in `$FZF_COMPLETE_TMP/picked`, one `size<TAB>path` line per
marked item. The file survives directory changes and bookmark jumps, so you
can mark files in one directory, move to another, and insert both.

When `FZF_COMPLETE_SELECTION_FEEDBACK=1` (the default), the info line shows:

```text
path/to/dir  3/12 (40) · picked 2 · 1.0M
```

- `path/to/dir` comes from the prompt file (title path).
- `3/12 (40)` are fzf's own position, match and total counts, passed to
  `fcb-info` in `FZF_POS`, `FZF_MATCH_COUNT` and `FZF_TOTAL_COUNT`.
- `picked 2` and `1.0M` are the count and total size of the persistent marks.

`Tab` toggles fzf's default selection mark and calls `fcb-pick toggle` with
the focused display index. `Alt-A` calls `fcb-pick all` after fzf's
`select-all`. `Alt-Shift-A` calls `fcb-pick clear`.

The old fzf-mark feedback helper `fcb-sel-sync` remains installed for
compatibility. There is no scan-count or progress file. The counts come from
fzf.
