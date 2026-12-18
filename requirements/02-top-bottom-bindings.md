# Top and bottom bindings

## Behaviour

Add two bindings:

- `FZF_COMPLETE_BIND_TOP=alt-t` maps to fzf `first`.
- `FZF_COMPLETE_BIND_BOTTOM=alt-b` maps to fzf `last`.

`first` and `last` mean first and last match in the list. With `--layout=reverse` this is the top and bottom line. If the layout changes, the meaning follows the list order, not the screen position.

`alt-b` is fzf's default `backward-word` binding. Overriding it is allowed, but users lose that word motion. Document the change. Empty values disable the bindings, as with other bindings.

## Design

These are single-key bindings. Add them to `_fc_fzf_args` in the core, next to the other `FZF_COMPLETE_BIND_*` entries. The core is close to its 400-line limit, so compress two existing lines or move the help block to the optional bindings helper when this is implemented.

Add the two variables to the defaults in `_fc_load_config`, to `fzf-complete.conf`, and to the help cheat sheet labels (`top`, `bottom`).

## Edge cases

- `FZF_COMPLETE_LAYOUT=default` puts the prompt at the bottom. `first` and `last` still follow list order; document that they are list ends, not screen ends.
- A user who wants `alt-b` for `backward-word` can set `FZF_COMPLETE_BIND_BOTTOM=''`.
- The bindings do nothing when the list is empty.

## Code touchpoints

`fzf-complete.bash` (`_fc_load_config`, `_fc_fzf_args`), `fzf-complete.conf`, `docs/src/bindings.md`, `docs/fzf-complete.7`, and tests for the generated fzf arguments.
