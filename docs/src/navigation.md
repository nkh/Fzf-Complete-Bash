# Navigation

Enable at start:

```bash
export FZF_COMPLETE_NAVIGATION=1
export FZF_COMPLETE_BIND_DESCEND=right
export FZF_COMPLETE_BIND_ASCEND=left
```

Or toggle during a session with **alt-n** (`FZF_COMPLETE_BIND_TOGGLE_NAV`).

## Behaviour

- **Right** (descend): enter the highlighted directory; listing root updates; query is cleared so the filter does not hide new entries.
- **Left** (ascend): go to the parent directory.
- When navigation is **off**, left/right are true no-ops: the keypress resolves to the fzf `ignore` action (via `transform(...)`, needs fzf ≥ 0.45), so the query, the selection and the cursor position are all preserved.
- The title path tracks the current listing root.
- Display names stay relative to that root (`SHOW_FULL_PATH=0`).

## Notes

- Symlink directories are entered if `find`/`fd` listed them as directories.
- Ascending from `/` stays at `/`.
- Custom `FZF_COMPLETE_SOURCE` replaces filesystem discovery for the initial list; navigation reload still uses `find`/`fd` under the new root unless you only use a fixed source without nav.
