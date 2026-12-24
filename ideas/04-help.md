# Help line

## Behaviour

The current help is one `change-header` line built from `key:label` pairs. It is crowded and has no room for descriptions. The new help has more room, more commands, and a short help text per command. The binding toggles it.

## Help types

The help type is an option. The default is a toggleable multi-line header. The preview help and the external help are also implemented.

| Type               | How it works                                                                             |
| ---                | ---                                                                                      |
| `header` (default) | Multi-line header: one binding per line with a short note. Toggles with `toggle-header`. |
| `preview`          | Shows help in the preview window with `change-preview-window` and `change-preview`.      |
| `external`         | Runs `execute(less help.txt)` or a tmux popup. Returns to fzf on exit.                   |

Suggested configuration:

```sh
FCB_HELP_TYPE=header
FCB_BIND_HELP='alt-?'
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

For the preview type, write the help text to `$FCB_SESSION_DIR/help` and use `change-preview-window(right:50%:wrap)+change-preview(cat ...)`. The second press restores the normal preview command and window.

For the external type, write the help text to `$FCB_SESSION_DIR/help` and run `execute(less ...)` or `execute(tmux display-popup ...)` when inside tmux.

## Edge cases

- The list is short: a multi-line header takes space. The toggle lets the user hide it.
- The preview type replaces the file preview while open. Restore it on the second press and on reload.
- The external pager needs the terminal. Test it in inline mode and in tmux popup mode.
- A binding with an empty value is not shown in the help.
- The help must show the user's configured keys, not the shipped defaults.

## Code touchpoints

`_fc_fzf_args` in `fcb-complete.bash`, `fcb-complete.conf`, `docs/src/bindings.md`, `docs/fzf-complete.7`, and tests for the generated help text and binds.
## Review notes (3.0 architecture)

- Status in 3.0: the help key now opens the static help file named by `FCB_HELP` in a pager (`execute($FCB_HELP_PAGER -- <file>)`, default `less`). `FCB_HELP_INLINE=1` also adds the file text as an inline header. The preview help type and the header toggle type are not implemented. The original status text that says preview and external help are also implemented is still wrong for preview.
- Outdated design: it builds help from active bindings in core and adds `_fc_fzf_args`. Core ignores field 3 (help label) of binding lines and has no help builder. Core owns `FCB_HELP` and `FCB_BIND_HELP`; plugin bindings provide the keys and labels.
- Where it fits: keep the static help file in the corresponding plugin (`plugins/fs/fcb-help` for the filesystem plugin, and a file in a plugin directory for another plugin). `FCB_HELP`, `FCB_HELP_INLINE`, `FCB_HELP_PAGER`, and `FCB_BIND_HELP` are core config options, so core must change if help types change. A plugin can override the help key via `FCB_BINDINGS` for preview or external help without a core help type.
- Problem: generating help from active bindings requires reading the label field that core currently discards. Either add a core help option that receives help lines from the bindings hook (larger core change) or let the filesystem plugin generate the help file or transform action. Choose one and document it.
- Problem: `toggle-header` is listed as an option. Check the supported fzf version (minimum 0.70.0). `change-header`, `transform-header`, and `toggle-header` have version constraints. Raise `FZF_MIN` if needed.
- Problem: preview help conflicts with the configured preview command and preview window. The document mentions restore on reload but not on closing the help preview. Define where the saved preview state lives (plugin state under `$FCB_SESSION_DIR`).
- Problem: external help with `execute(less ...)` needs terminal control. Test inline and tmux popup modes. In tmux popup mode, `execute` runs inside the popup. State what happens in each mode.
- Edge cases (configured keys, empty bind hiding entries, short lists) are clear. The help must show configured keys, not shipped defaults; the current static file does not do that. Mention this gap.
