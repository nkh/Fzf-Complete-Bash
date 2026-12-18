# Remaining requirements

These documents analyse the requested changes to fzf-complete that are not implemented yet. The rename of `scripts/fcb` to `scripts/fcb-ctl` and the new path-printing `fcb` command are implemented and documented elsewhere.

Each document covers one feature: behaviour, design, notes from review, edge cases, and code touchpoints. The documents do not implement the changes.

## Documents

| Document | Requirement | Main constraint |
| --- | --- | --- |
| [01-cursor-memory.md](01-cursor-memory.md) | Restore cursor after ascending; remember focused entry per directory | `reload` is asynchronous; position the cursor on the `load` event |
| [02-top-bottom-bindings.md](02-top-bottom-bindings.md) | `alt-t` top line and `alt-b` bottom line bindings | `alt-b` overrides fzf's default `backward-word` |
| [03-two-key-bindings.md](03-two-key-bindings.md) | Two-key and longer key sequences, leader key | fzf has no native key chords; use `unbind`/`rebind` and a leader mode |
| [04-help.md](04-help.md) | Roomier help with descriptions per command | fzf 0.76 has multi-line header/footer and `toggle-header` |
| [05-source-switching.md](05-source-switching.md) | Switch source on the fly | Save source in session state; toggle or picker, configurable |
| [06-git-source.md](06-git-source.md) | Git source with status glyphs and subdirectory changes | Git-specific code stays outside the core |
| [07-rg-filter.md](07-rg-filter.md) | Dynamic content filter with `rg` | Separate script and a generic path-return contract |

## Decisions from review notes

- Cursor memory is a separate script, optionally loaded by the core. It has its own tests and documentation.
- Two-key bindings are a separate script, optionally loaded by the core. It has its own tests and documentation. Sequences can be longer than two keys.
- The default help is a toggleable multi-line header. The help type is an option. The preview help and external help are also implemented.
- Source switching supports a toggle and a picker, both configurable. Specific source bindings can use the configurable leader key.
- All git-specific behaviour goes into its own document and its own script or example.
- `fcb` prints selections to stdout. It is not a dual-mode shell function. The Ctrl-F binding calls a separate function that inserts into the command line.
- The `rg` filter can return one file or several files. This is an option.
- When a path returned by a filter is hidden or excluded by the current filters, show an error message and do nothing.

## Suggested order

1. Cursor memory.
2. Top and bottom bindings.
3. Two-key leader bindings.
4. Help types.
5. Source switching.
6. Git source.
7. `rg` filter and the path-filter hook.
