# fcb command

`fcb` opens the picker and prints the selected paths to standard output, one
absolute path per line. Use it in scripts and command substitutions:

```sh
vim "$(fcb)"
cd "$(fcb ~/projects)"
mapfile -t files < <(fcb)
```

`fcb [DIR]` starts in `DIR` (default: the current directory). It uses the
same config, keys, preview, marks and navigation as `Ctrl-F`.

- `Tab` marks stay active across directories and are printed too.
- Without marks, the focused entry is printed.
- Exit status is 0 on selection, 130 on cancel, and 2 on invalid arguments.

`fcb` prints paths. It does not insert them into the command line that
started it: Bash submits that line before the command runs. Press `Ctrl-F`
to insert paths into the line you are typing.

The configuration and preset command is [`fcb-ctl`](fcb-ctl.md).
