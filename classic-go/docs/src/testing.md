# Testing

Run all checks from `classic-go/`:

```sh
make test     # Go unit tests and shell integration tests with a fake fzf
make check    # make test, then go vet ./...
```

## Go tests

`classic_test.go` covers:

- config defaults, file values, environment priority, quoting, expansion, arithmetic, and parser errors
- discovery, hidden/junk/exclude pruning, gitignore rules and exceptions, filter sets, kind filter, depth, sorting, custom source, filter pipeline
- display rows, path titles, age and size formatting
- widget insertion, quoting, relative and full paths, trailing slash and space rules
- bookmarks listing and helpers

Run them alone with `go test ./... -count=1`.

## Shell integration tests

The shell tests use `t/fzf`, a fake `fzf` placed first on `PATH`. It logs arguments and stdin, and returns a selected row without opening a terminal. Modes: `first`, `last`, `none`, `cancel`, and `script` (runs a shell snippet that can call the binary's hooks). `FAKE_FZF_FIELD` sets the tab field used by `first`/`last` (default 4; use 3 for `rg` rows).

`t/helpers.bash` sets up a temporary `HOME`, work directory, and log directory.

| Test file            | Coverage                                                                                                                       |
| ---                  | ---                                                                                                                            |
| `t/01-cli.bash`      | CLI selection, fzf args, config/env precedence, bad config, tmux, picks, height toggle                                         |
| `t/02-widget.bash`   | Widget line/point updates, insert and quotes, full paths, cancel, picked rows, config errors, shell init                       |
| `t/03-hooks.bash`    | Reload, picks, info, kind lens, size/hidden/subdirs/nav toggles, descend/ascend, previews, bookmarks, filter sets              |
| `t/04-control.bash`  | Config creation, `--control` commands, `FCB_*` settings, completion                                                            |
| `t/05-plugins.bash`  | `git` and `rg` plugins, removed fd/template, toggles, nested gitignore, roots, rg formats, previews, switching, project config |
| `t/06-features.bash` | Gitignore toggle, preview zoom, cursor memory, sources and fallback, leader keys, shell recipes                                |

The tests do not open a real fzf terminal UI. Check real fzf behavior by hand after changing fzf arguments or bindings.
