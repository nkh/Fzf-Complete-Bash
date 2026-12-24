# Architecture

`classic-go` is one Go module in package `main`, with no third-party Go dependencies. From `classic-go/`:

```sh
go build -trimpath -o bin/fcb .
```

The markdown pages in `docs/src/` are embedded into the binary with `go:embed`, so `fcb --control mdbook` works without files next to the executable.

## Source files

| File              | Responsibility                                                                                       |
| ---               | ---                                                                                                  |
| `main.go`         | CLI dispatch, options, internal `__*` hooks, root resolution and validation                          |
| `config.go`       | Defaults, config files, safe parser, `FCB_*` settings, env and project config, expansion, arithmetic |
| `config_extra.go` | Embedded default config template, automatic config creation, settings list                           |
| `control.go`      | `--control` commands: get/set, config, bindings, presets, plugins, completion, docs, install, checks |
| `book.go`         | Embedded docs reader and single-page HTML builder/opener                                             |
| `state.go`        | Session state (`state.json`), session helpers, entry lookup                                          |
| `scan.go`         | Directory walk, pruning, `.gitignore`, depth and type filters, sources, plugins, filtering, sorting  |
| `render.go`       | Display rows, kind lens, full paths, `lscolors` colour, prompt text                                  |
| `plugins.go`      | Built-in plugin list; `git` backend with status and directory aggregation                            |
| `rg.go`           | `rg` backend, `rg.json` records, rows, prompt, results, `bat` preview and fallback highlighter       |
| `features.go`     | `__zoom`, `__cursor`, `__plugin`, `__source`, `__keys`, and `__rg-prompt` hooks                      |
| `fzf.go`          | Picker loop, environment export, selected path resolution, legacy argument builder                   |
| `fzf_args.go`     | fzf arguments and all bindings: gitignore, zoom, plugins, sources, leader keys, rg, cursor           |
| `preview.go`      | Default and custom previews, info line, pick toggle/all/clear                                        |
| `hooks.go`        | `__reload` actions, bookmark actions, hook dispatch                                                  |
| `widget.go`       | Word parsing, path formatting, quoting, widget output, CLI output                                    |
| `util.go`         | Record helpers, glob matching, path shortening, word expansion, Bash quoting, age/size format        |

## Flow of one picker run

1. `fcb [DIR...]` or `fcb __widget` loads the config. If the first config file is missing, the binary creates it from the embedded template first.
2. The widget parses the typed word, expands `~` and `$NAME`, and finds the target directory and name prefix.
3. A temporary session directory is created and the initial state is saved.
4. The picker loop scans with the active plugin/source, writes `entries` (or `rg.json`), renders rows, and builds the fzf arguments.
5. fzf runs with the rows on stdin and calls back into the binary for reload, preview, info, picks, bookmarks, plugins, sources, leader keys, and cursor memory.
6. When fzf exits, the loop checks for marker files. A height marker swaps the height and reruns fzf with the saved query. A plugin marker updates the session plugin, removes the marker, and reruns fzf with the new plugin. Both can happen in one session.
7. On accept, selected paths are read from `picked` when marks exist, or resolved from the accepted row's index. The `rg` plugin resolves its own index and formats the result. The CLI prints paths; the widget prints shell assignments for the new line and cursor point.
8. The temporary session directory is removed.

## Config parsing and creation

The parser reads Bash-style assignment by assignment. It keeps a map of variables for expansion and applies each `FCB_*` value to the `Config` struct. Dynamic `FCB_FILTER_SET_<name>` and `FCB_SOURCES_<name>` variables fill their maps.

The load order is: defaults, user config files, project config, then the environment. Environment switches for project config are applied once before reading project config and all environment values are applied again after, so the environment always wins. `FCB_CONFIG` chooses the file list and is not applied as an option.

When the first config file is missing, `ensureConfigFileAt` writes `defaultConfigTemplate` to it. This runs on normal picker runs and on control commands. The parser never executes config lines.

## Differences from the classic Bash design

- One binary replaces `fzf-complete.bash`, all helper scripts, and the separate control tool. `--control` provides config, presets, bindings, checks, and docs.
- Directory discovery is a Go walk, not GNU `find`. Glob matching uses an internal matcher with `find`-like behavior.
- The config parser is a safe subset of Bash, not a Bash interpreter.
- Plugins are built into the binary; there are no external plugin files.
- `fcb --completion bash` generates completion for the binary itself.
- `FCB_FILTER` applies to `fs`, `git`, and named sources, not to the custom `FCB_SOURCE` command or the `rg` plugin.
- `FCB_SELECTION_FEEDBACK` is accepted but feedback is always shown.
- Internal hooks use subcommands (`__reload`, `__preview`, `__info`, `__pick`, `__bookmarks`, `__zoom`, `__cursor`, `__plugin`, `__source`, `__keys`, `__rg-prompt`) instead of separate scripts.
