# Help line

## Behaviour

The current help is one `change-header` line built from `key:label` pairs. It is crowded and has no room for descriptions. The new help has more room, more commands, and a short help text per command. The binding toggles it.

## Help types

The help type is an option. The default is a toggleable multi-line header. The preview help and the external help are also implemented.

| Type | How it works |
| --- | --- |
| `header` (default) | Multi-line header with one binding per line and a short description. The help binding toggles it with `toggle-header` or `change-header`. |
| `preview` | The help binding switches the preview window to a help page with `change-preview-window` and `change-preview`. Pressing it again restores the file preview. |
| `external` | The help binding runs `execute(less help.txt)` or a tmux popup. It gives full-screen help and returns to fzf when the pager exits. |

Suggested configuration:

```sh
FZF_COMPLETE_HELP_TYPE=header
FZF_COMPLETE_BIND_HELP='alt-?'
```

## fzf support

fzf 0.76 provides these options:

- `--header` and `--footer` accept multi-line strings.
- `--header-border`, `--footer-border`, `--header-label`, and `--footer-label` separate and label the areas.
- `toggle-header`, `change-header`, `change-footer`, `transform-header`, and `transform-footer` change the text at runtime.
- `execute(...)` can run an interactive pager or a help popup.

Check the minimum fzf version in the Makefile before using newer options. Raise `FZF_MIN` if needed.

## Design

Build the help text from the active bindings, one line per command, with the key and a short description. Use `--header-border=line` or `--footer-border=line` for separation. Keep a compact one-line hint visible when the full help is hidden.

For the preview type, write the help text to `$FZF_COMPLETE_TMP/help` and use `change-preview-window(right:50%:wrap)+change-preview(cat ...)`. The second press restores the normal preview command and window.

For the external type, write the help text to `$FZF_COMPLETE_TMP/help` and run `execute(less ...)` or `execute(tmux display-popup ...)` when inside tmux.

## Edge cases

- The list is short: a multi-line header takes space. The toggle lets the user hide it.
- The preview type replaces the file preview while open. Restore it on the second press and on reload.
- The external pager needs the terminal. Test it in inline mode and in tmux popup mode.
- A binding with an empty value is not shown in the help.
- The help must show the user's configured keys, not the shipped defaults.

## Code touchpoints

`_fc_fzf_args` in `fzf-complete.bash`, `fzf-complete.conf`, `docs/src/bindings.md`, `docs/fzf-complete.7`, and tests for the generated help text and binds.
