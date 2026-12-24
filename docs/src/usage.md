# Usage

Source `fcb-complete.bash` from your shell rc file. In an interactive shell, this binds `Ctrl-F` to the completion widget.

Type a path word and press `Ctrl-F`:

```text
vim src/fi
         ^ cursor here, press Ctrl-F
```

The filesystem plugin splits the word under the cursor into a directory part and a file prefix. The picker lists matching entries in that directory.

- Press `Enter` to accept the focused entry.
- Press `Tab` to mark entries, then press `Enter` to accept all marks. Marked entries are inserted separated by one space.

Core replaces the word under the cursor with the result hook output and keeps the rest of the line. When a result hook prints several lines, the widget joins them with one space.

Directory names get a trailing `/` and no trailing space. File names get a trailing space, so you can keep typing. If the typed word starts with `~`, the inserted path uses `~`. If it starts with `/`, the inserted path is absolute.

## Word breaks

The word starts after the last space, tab, newline, `"`, `'`, `@`, `>`, `<`, `=`, `;`, `|`, `&`, `(`, or `:`. For example, in `echo file:src/fi` the word at the cursor is `fi`, because `:` breaks the word. In `echo src/fi` the word is the whole `src/fi`.

## Esc and cancel

Press `Esc` to close the picker without a change. The command line stays as it was.

## Multiple roots and fcb options

`fcb` accepts several directories and scans all of them in one picker:

```sh
fcb ~/work ~/notes
fcb --query TODO --kind files ~/work ~/notes
```

A root can also be a named bookmark: write `name  : directory` in the bookmark file, then use `name:` as a root:

```sh
fcb work:
```

Use `fcb-ctl bookmarks` to list or edit bookmarks. `--kind` accepts `all`, `dirs`, or `files`; the plugin must define `FCB_KIND_FILTER`. See [fcb](fcb.md) for all options.

## Plugins

Plugins change the source and other parts of the picker. Select one with:

```sh
fcb-ctl plugin git
```

- The filesystem plugin gives filesystem completion.
- The git plugin lists tracked and untracked files, and their directories, in the current directory. It shows the two-character git status by default (`FCB_GIT_SHOW_STATUS=0` hides it). Directories with changed files show a status glyph.

To use a plugin or another setting for one command without changing the config, put the assignments before the command:

```text
FCB_PLUGIN=git vim src/<Ctrl-F>
FCB_GIT_UNTRACKED=0 fcb -p git .
```

The widget applies leading `FCB_*` assignments on the current command line to that completion only. A repeated assignment on the same line uses the last value. The same assignments work before the `fcb` command.

To start several modes directly from two-key readline sequences, see [Direct mode keys in Bash](bindings.md#direct-mode-keys-in-bash). The default install binds only `Ctrl-F`; the direct sequences are optional.

For the rg plugin, the default result is the file path only, without the line number. Marked matches are inserted separated by one space. The rg plugin shows one match per file at first; press `Alt-O` to show all matches and press it again to return to one match per file.

For `fcb-ctl`, use `-f FILE` to load one or more config files and `-v KEY=VALUE` to set a variable for one command without editing a file:

```sh
fcb-ctl -f base.conf -f local.conf -v FCB_PLUGIN=git get FCB_SOURCE
```

See [Plugins](plugins.md) for plugin details and [fcb-ctl](fcb-ctl.md) for the config command.
