# Navigation cursor memory

## Behaviour

When the user ascends from a child directory to its parent, the cursor must be on the child directory they came from. When the user descends into a directory they visited before, the cursor must be on the entry they last focused in that directory. This applies to every directory in the session.

## Design

Keep a per-session map from directory path to focused entry path. A simple file is enough, for example `$FZF_COMPLETE_TMP/cursor`, with one `directory<TAB>entry` record per line.

On every navigation step, save the focused entry for the directory being left. On descend, look up the remembered entry for the new directory. On ascend, the target is the child directory that was just left. After the new list is loaded, find the target path in the new entries file and move the cursor to its index.

Store the entry path, not the index. The index changes when the sort order, filters, hidden setting, or kind lens changes. The path is stable.

Clear the query on navigation, as the code does today. With an empty query the target entry is visible. If the target is missing from the new list, fall back to the first entry. A missing target is normal when the entry is hidden, pruned, or excluded by a filter.

## Separate script

Implement this as a separate script, for example `scripts/fcb-cursor`, optionally loaded by the core. The script has its own tests and documentation, separate from the core script.

The core keeps a small hook: when the helper is executable next to the library, the widget adds the `load` event bind and calls the helper from the `descend` and `ascend` actions. Without the helper, navigation works as it does today and the cursor goes to the first entry.

The helper owns the cursor file and the lookup. It reads `$FZF_COMPLETE_TMP/entries` and `$FZF_COMPLETE_TMP/state`, so it does not need new core functions.

## fzf timing

`reload(...)` is asynchronous. Do not rely on `reload(...)+pos(N)` to move the cursor after the new list arrives. Use the `load` event to run a helper that prints `pos(N)` through `transform`, or use a `result` event with an empty query. The helper reads the target path, finds its index in `$FZF_COMPLETE_TMP/entries`, and prints `pos(N)` or `first`. Consume the target after use so the action runs only once.

## Edge cases

- The target is a directory and `FZF_COMPLETE_DIRS_FIRST=1`: lookup by path still works.
- The target is hidden and `HIDDEN=0`: the target is absent; fall back to first.
- The target is excluded by a filter set or `.gitignore`: the target is absent; fall back to first.
- The user changes the kind lens: the target may be absent; fall back to first.
- Bookmarks mode: navigation is a separate mode; keep the cursor memory for files mode only unless bookmarks also need it.
- Picks: picks are persistent and independent of the cursor memory.

## Code touchpoints

`_fc_save_state`, `_fc_scan`, `_fc_fzf_args`, `_fc_run_fzf`, and the `descend` and `ascend` actions in `scripts/fcb-reload`. The new helper is `scripts/fcb-cursor`. New tests in `t/` and a new page in `docs/src/`.
