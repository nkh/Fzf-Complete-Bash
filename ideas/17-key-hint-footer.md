# Configurable key-hint footer

## Purpose

Show a small footer with friendly key hints inside the picker, for example `Tab mark · Enter accept · Alt-? help · Esc cancel`. Users discover keys without memorising the help table. A small plugin helper (Perl is acceptable for the text builder if chosen) turns binding labels into footer text.

## Behaviour

- Options (core window options, like `FCB_HELP`):
  - `FCB_FOOTER=1|0` (default `1`): show the key-hint footer when the terminal has enough rows.
  - `FCB_FOOTER_TEMPLATE`: optional override; default uses the active bindings and their labels.
  - `FCB_FOOTER_MIN_HEIGHT=15`: hide the footer when the fzf window height in rows is less than this value. `auto` reads `FCB_HEIGHT`; `--height=50%` hides it on short terminals.
  - `FCB_FOOTER_SEPARATOR=' · '`: text between hints.
  - `FCB_FOOTER_HINTS`: space-separated binding labels to show, in order. Default for fs: `mark accept help`; for other plugins the first three labels plus `accept help`.
- Footer format: compact labels, for example `Tab mark · Enter accept · Alt-? help · Esc cancel`. Key names come from config, not hard-coded; labels come from the `FCB_BINDINGS` third field (core reads it only for the footer builder if core builds it; otherwise a helper receives the binding lines).
- Disabled by `FCB_FOOTER=0` or empty `FCB_FOOTER_HINTS`.
- The footer is a plain fzf option `--footer=...` (fzf supports `--footer` and `--footer-border` from 0.50+, verify against the Makefile minimum before use; raise `FZF_MIN` if needed, or only use `--footer` when a runtime version check is not allowed—use the version already required).

## Design and touchpoints

- Core builds the footer from core default labels and binding hook lines, or calls a helper command set by config. To keep core small, prefer a config option `FCB_FOOTER_COMMAND`: if set, core runs it once at startup with the binding lines on stdin or env and appends its stdout as `--footer=...`; empty output skips the footer. The helper is standalone and may be written in Perl if that keeps parsing simple; put it under `scripts/` (not in a bundled plugin) or inside the fs plugin if it is fs-only. Recommended: core exposes `FCB_FOOTER` and `FCB_FOOTER_COMMAND`; the default helper is `$FCB_BIN/fcb-footer` implemented in Perl (or Bash if shorter), reading `FCB_FOOTER_HINTS` and binding labels from a session file written by core only when the footer is enabled.
- `fcb-bindings-fs` already emits labels; core currently discards them. If the helper needs labels, core saves the `FCB_BINDINGS` output to `$FCB_SESSION_DIR/bindings` once and passes the path; this is core-owned temp data and does not delay fzf.
- Docs: `docs/src/configuration.md`, `docs/src/bindings.md`, `docs/src/architecture.md`, `docs/fzf-complete.7`; tests in `t/23-footer.bash`.

## Edge cases

- Small terminal: check `COLUMNS`/`LINES` and `FCB_HEIGHT`; hide footer rather than wrapping into the list. If height is a percentage, estimate rows from `LINES` or just show when `LINES >= FCB_FOOTER_MIN_HEIGHT`.
- `tmux` popup height: `LINES` inside the popup is the popup height; use the same rule.
- Unicode separator `·` may not render; tied to the ASCII-only accessibility option (`FCB_ASCII=1` uses ` | `).
- Missing binding labels: skip those hints, do not print empty separators.
- Core default `FCB_FOOTER_COMMAND` empty disables without a helper (backwards compatible).
- A helper failure prints nothing and leaves the picker without a footer; errors go to stderr only in debug mode.

## Acceptance checks

- With fake fzf, `--footer` contains configured key names and labels.
- `FCB_FOOTER=0` or `FCB_FOOTER_HINTS=''` removes `--footer`.
- Small `FCB_HEIGHT` hides the footer.
- The footer helper handles zero, one, and many bindings and missing labels.
- Core stays under 400 lines; no plugin option names appear in core.
