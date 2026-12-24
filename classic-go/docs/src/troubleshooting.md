# Troubleshooting

## Error message format

Every tool writes errors to standard error as `program: message`. The message starts with a lowercase word. `fcb:` is used by `fcb` and the picker runtime. `fcb-ctl:` is used by the control command. Plugin helpers use their own command name, for example `fcb-rg:` or `fcb-source-fs:`.

Exit code `0` means success. Exit code `1` means a runtime or config error. Exit code `2` means a usage error, such as an unknown option or a missing argument.


## `fcb: fzf: command not found`

The binary cannot find `fzf`. Install fzf 0.70 or newer and check `fzf --version`.

## `quote it` config error

The config has an unquoted value with a space, comma, or glob character, such as:

```sh
FCB_TMUX_OPTS=-p 80%,60%
```

Quote the value:

```sh
FCB_TMUX_OPTS='-p 80%,60%'
FCB_FILTER_SET_web='node_modules, dist'
```

## `invalid Bash syntax` config error

A `FCB_*` assignment is malformed, or parentheses are not balanced. The error names the file and line. Remember that the parser does not run Bash code; it only reads assignments. Move shell logic into a custom source, filter, named source, or preview command, or use environment variables.

## `config is not readable`

The config path is a directory, or the file cannot be opened. Check `FCB_CONFIG` and the file permissions. Run `fcb --control check-config` for a quick check.

## Where is my config file?

`fcb` creates it from the built-in template on first use at `${XDG_CONFIG_HOME:-~/.config}/fzf-complete/config`. Run `fcb --control config` to open it for editing. If a project has a `.fcb.conf`, its values override the user config; set `FCB_PROJECT_CONFIG=0` to ignore project files.

## Ctrl-F does nothing

1. Check that the shell integration is loaded:

   ```sh
   eval "$(fcb --shell-init)"
   bind -X | grep fzf_complete || bind -m emacs | grep fzf_complete
   ```

2. Check the key: `FCB_BIND_KEY` defaults to `\C-f`. An empty value disables the bind.
3. Check that the shell is interactive; the bind line runs only when `$-` contains `i`.
4. Run `fcb` in the directory to test the picker directly.

## Completion does not work

Load the completion script in an interactive Bash shell:

```sh
source <(fcb --completion bash)
complete -p fcb
```

If you installed the binary under another name, generate completion from that name or adjust the `complete` line in the script.

## Config changes do not apply

The config is reloaded on each picker open, not on each key press inside an open picker. Close and reopen the picker. Also check exported `FCB_*` variables; they win over the config file. In the shell, `compgen -e | grep '^FCB_'` lists exported ones. Project `.fcb.conf` files also override the user config.

## No colours

Install `lscolors` and put it on `PATH`. Colour also needs `FCB_COLOR=1` (default).

## Preview does not work

Preview commands use `bash`. Install `tree` or `ls`, `bat` or `head`, and `file`/`stat` for the default previews. For custom previews, keep the command compatible with `bash -c <command> _ <path>` and use `$1` or `{}` for the path.

## tmux popup does not open

Set `FCB_TMUX=1` and run inside tmux (`TMUX` must be set). Check `FCB_TMUX_OPTS`: `-p 80%,60%` becomes `--tmux=80%,60%`, and a value that already starts with `--tmux` is passed as is.

## Bookmark changes do not appear

`Alt-M` and `Alt-R` update the file and the info line. The bookmark list reloads when you toggle it or remove an entry. If the bookmark file is not writable, adding fails silently; check the path in `FCB_BOOKMARKS` and its directory permissions.

## Command substitution in a typed path

`$(...)` and backticks are not expanded and not executed, by design. Type a literal path or use a variable.

## Plugin problems

- **`rg not found`**: install ripgrep or set `FCB_RG_BIN`.
- **`rg` lists nothing**: set `FCB_RG_PATTERN`, or press `Alt-/` in the picker to enter a pattern. `FCB_RG_NO_IGNORE=1` and `FCB_RG_HIDDEN=1` widen the search.
- **`git` plugin is empty**: run it inside a git work tree. Check that untracked files are enabled (`FCB_GIT_UNTRACKED=1` or `Alt-U`) and that the status filter is not hiding clean files (`FCB_GIT_SHOW_CLEAN=1`).
- **Running `fcb --plugin git` prints paths but `Ctrl-F` still uses another plugin**: `--plugin` applies to that CLI run only. Use `fcb --control plugin git`, `FCB_PLUGIN=git`, or `fcb_git` to change the default.
- **Plugin keys are missing**: `Alt-p` and `Alt-Shift-P` need a non-empty `FCB_PLUGINS`. Source keys need at least one `FCB_SOURCES_<name>`. `Alt-U` appears only in the `git` plugin.

## A named source fails

The prompt shows `source failed: <name>` and the picker falls back to the plugin's normal listing. Run the command from the config with `bash -c` to see its error. The command must exit `0` and print tab-separated records.

## Leader keys do nothing

Both `FCB_LEADER` and `FCB_LEADER_BINDINGS` must be set. The leader key is added to fzf's bindings; it is separate from the binding variables in `FCB_BIND_*`. While leader mode is active the prompt shows `Leader> `.
