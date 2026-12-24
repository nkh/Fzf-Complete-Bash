# Leader keys and sequences

fzf does not have multi-key chords. `alt-g,alt-t:action` binds both keys to one action; it does not wait for `alt-g` then `alt-t`. The filesystem plugin adds a leader mode with fzf's `disable-search`, `change` event, and `transform` actions.

The helper is `plugins/fs/fcb-keys`, owned by the filesystem plugin. It is optional: when `FCB_LEADER` or `FCB_LEADER_BINDINGS` is empty, no leader bindings are emitted.

## Configuration

```sh
FCB_LEADER=alt-g
FCB_LEADER_BINDINGS='t=top; b=bottom; g=plugin git; s=source git'
```

- `FCB_LEADER` is the leader key. Use an unused `alt-` key.
- `FCB_LEADER_BINDINGS` is a list of `key=action` entries separated by `;` or newlines. A key is one or more typed characters. Longer sequences work.
- An action can be a label or key from `FCB_BINDINGS` (for example `top`, `bottom`, `hidden`, `preview`), a raw fzf action (`first`), `plugin NAME` to switch plugins in the current session, or `source NAME` to switch a named filesystem source.

When a sequence is a strict prefix of a longer sequence, the helper waits for more keys. Press `Enter` to commit the shorter sequence, or `Esc` to cancel. An unknown sequence leaves leader mode without an action.

## How it works

1. The leader key saves the query to `$FCB_SESSION_DIR/keys/query`, clears the query, changes the prompt to `Leader> `, and disables search. Typing still updates the query, but does not filter the list.
2. The `change` event runs `fcb-keys change {q}`. The helper matches the typed query against the configured keys and prints fzf actions.
3. On a match it prints steps that enable search, restore the prompt, restore the saved query, and run the action. On an unknown sequence it prints the restore steps and `ignore`.
4. `Esc` cancels leader mode. Outside leader mode the same binding delegates to bookmarks escape when bookmark mode is open, otherwise to `abort`.

The saved query is restored with `change-query` and a delimiter selected to avoid characters in the query. The core is not changed for leader keys.

## Notes

Bash `bind -x` can bind Readline key sequences outside fzf. Those bindings do not run inside fzf; fzf handles keys itself. The leader helper applies in inline mode and in tmux popup mode because it uses the same fzf bindings.

## Tests

`t/17-bindings.bash` checks emit output, query save and restore, waiting on prefixes, exact commit with `Enter`, unknown sequences, `Esc`, bookmark delegation, plugin and source actions, newline-separated config, and empty top/bottom bindings.
