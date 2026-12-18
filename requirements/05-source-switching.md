# Switch source on the fly

## Behaviour

The user can switch the listing source while the picker is open. The active source is visible. The source survives reloads and navigation.

## Current state

`FZF_COMPLETE_SOURCE` is a shell command that replaces `find` discovery. It is not saved in the session state today. `_fc_save_state` saves mode, root, prefix, hidden, scan, depth, kind, size, nav, and sets, but not source.

## Design

- Add `SOURCE` to the session state. `_fc_scan` uses `${SOURCE:-$FZF_COMPLETE_SOURCE}`.
- Add named sources in the config, for example `FZF_COMPLETE_SOURCE_GIT='bash .../git-source.bash'`. Keep `FZF_COMPLETE_SOURCE` as the default or initial source.
- Support a toggle and a picker, both configurable by the user. A toggle switches between the filesystem find and one named source. A picker shows a small fzf list of source names.
- Allow specific bindings for named sources. They can use the configurable leader key from [03-two-key-bindings.md](03-two-key-bindings.md).
- Show the active source in the prompt or info line, for example `git>` or a short label.
- Save the source in state so reloads and navigation keep it.

Suggested configuration:

```sh
FZF_COMPLETE_SOURCE_MODE=toggle
FZF_COMPLETE_SOURCE_GIT='bash ~/.local/share/fzf-complete/examples/git-source.bash'
FZF_COMPLETE_BIND_SOURCE_TOGGLE=alt-s
FZF_COMPLETE_BIND_SOURCE_PICKER=alt-S
```

## Caveats

- `examples/git-source.bash` runs `git ls-files` from the current shell directory and ignores `ROOT` and `PREFIX`. It lists the whole repository, not the current directory. The git source should respect `ROOT`; see [06-git-source.md](06-git-source.md).
- `FZF_COMPLETE_SOURCE` is run with `bash -c` from the shell's current directory, not from `ROOT`. Document the source contract: output `mtime<TAB>size<TAB>kind<TAB>path` per line.
- Switching source should clear or preserve the query deliberately. Reloading with a query can hide the target entry. Clear the query on switch.
- A source that fails should show an error message and keep the previous source.

## Edge cases

- The picker is a nested fzf. Test it in inline mode and in tmux popup mode.
- The active source label must update after a switch and after navigation.
- A named source that is not defined is not offered.
- The source command may print paths outside `ROOT`. The git source handles this with its own directory rule.

## Code touchpoints

`_fc_save_state`, `_fc_scan`, `_fc_fzf_args`, `scripts/fcb-reload`, `fzf-complete.conf`, docs, and tests.
