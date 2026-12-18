# Two-key and longer bindings

## Behaviour

Support key sequences such as `alt-g` then `alt-t`, and sequences longer than two keys. The leader key and the sequences are configurable. The feature is optional.

## fzf constraint

fzf does not support multi-key chords natively. In `--bind`, a comma separates keys that share one action. `alt-g,alt-t:action` binds both `alt-g` and `alt-t` to `action`; it does not wait for `alt-g` then `alt-t`.

fzf 0.76 has `unbind(...)`, `rebind(...)`, and `toggle-bind(...)` actions. A leader mode is possible with these actions and a state marker:

1. The leader key runs `change-prompt(Leader> )+disable-search+unbind(<normal keys>)` and sets a marker in the query or prompt.
2. The next keys are collected in the query because search is disabled.
3. A `change` event transform matches the collected sequence. On a match it runs the action and restores the prompt, search, query, and bindings with `clear-query+enable-search+change-prompt(...)+rebind(<normal keys>)`.
4. `Escape` or an unknown sequence restores the normal state without an action.

This handles any sequence length. The alternative binds each second key explicitly with `unbind`/`rebind`; it is simpler for a fixed set but needs every normal key in the unbind list.

## Separate script

Implement this as a separate script, for example `scripts/fcb-keys`, optionally loaded by the core. The script has its own tests and documentation, separate from the core script.

The helper builds the leader binds and the sequence table from configuration, then adds them to the fzf arguments through a small hook in `_fc_fzf_args`. Without the helper, the core uses single-key bindings only.

Suggested configuration:

```sh
FZF_COMPLETE_LEADER=alt-g
FZF_COMPLETE_LEADER_BINDINGS='t=top b=bottom'
```

The values name actions or existing bindings. The helper maps them to fzf actions and to the existing `FZF_COMPLETE_BIND_*` keys.

## Bash `bind -x` question

Can `bind -x` widgets be bound to more than one key sequence? Yes. `bind -x` takes one key sequence per call, but you can call it several times for the same shell command:

```sh
bind -x '"\C-x\C-t":my_widget'
bind -x '"\C-x\C-b":my_widget'
```

Can `bind` implement a leader key model where a key waits for a second key and then calls the right binding? Yes, in two ways. Readline supports multi-key sequences directly, for example `bind -x '"\C-x\C-t":my_widget'`. When a sequence is a prefix of another binding, Readline waits `keyseq-timeout` milliseconds (default 500) for the next key. A macro can also rebind keys after the first key, but that is fragile and changes the user's keymap.

This applies to the Bash command line only. Inside fzf, Bash bindings do not run; fzf handles keys itself. The leader mode inside fzf must use fzf's `unbind`/`rebind`/`change` mechanism above.

## Edge cases

- The leader key must not be a key the user needs for typing. Default to an unused `alt-` key.
- Typing after the leader key must not filter the list. Disable search while the leader mode is active.
- `Escape` must cancel the leader mode and keep the list open.
- A sequence that is a prefix of another sequence must wait for the next key, or use a terminator.
- The restore action must rebind every key that was unbound, including `enter`, `esc`, and navigation keys.
- tmux popup mode uses the same fzf binds.

## Code touchpoints

New helper `scripts/fcb-keys`, a small hook in `_fc_fzf_args`, config variables in `fzf-complete.conf`, new tests, and a new documentation page.
