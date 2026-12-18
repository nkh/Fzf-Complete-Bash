# Examples

## Show size and put directories first

```sh
S=1 . fcb-ctl
```

## Browse a project tree

```sh
S=all . fcb-ctl
# or set in the config file:
FZF_COMPLETE_SUBDIRS_DEPTH=4
```

## Hide build noise

```sh
FZF_COMPLETE_EXCLUDE='node_modules dist target *.o'
```

or use the preset:

```sh
S=5 . fcb-ctl
```

## Named filter sets

```sh
FZF_COMPLETE_FILTER_SET_web='node_modules, dist, *.min.js'
FZF_COMPLETE_FILTER_SET_python='__pycache__, *.pyc'
FZF_COMPLETE_FILTER_SETS_ACTIVE='web python'
```

Active set patterns go into `find` as prune rules. Inside fzf, `Alt-E`
cycles the active sets for this session when sets are defined.

## Root .gitignore with negation

```gitignore
*.log
!keep.log
ignored_dir/
```

With `FZF_COMPLETE_GITIGNORE=1`, `find` prunes other log files and
`ignored_dir`, and keeps `keep.log`.

## Hide hidden files

```sh
S=6 . fcb-ctl
```

## Files or directories only

```sh
S=7 . fcb-ctl      # files only
S=8 . fcb-ctl      # directories only
# or:
FZF_COMPLETE_FIND_TYPE=d
```

## Depth and subdirectories

```sh
S=9 . fcb-ctl      # search depth 3
S=10 . fcb-ctl     # scan subdirectories
S=11 . fcb-ctl     # height 100%
```

## Git-tracked files only

```sh
S=4 . fcb-ctl
# equivalent explicit setting:
FZF_COMPLETE_SOURCE="bash $PWD/examples/git-source.bash"
```

`FZF_COMPLETE_SOURCE` replaces `find` discovery. The command prints
`mtime<TAB>size<TAB>kind<TAB>path` records. The shipped example uses
`git ls-files` and works only inside a git work tree.

## Start with a kind lens

```sh
FZF_COMPLETE_KIND_FILTER=dirs
```

Inside fzf, `Alt-F` cycles all, dirs, files. The lens is display-only and
does not rescan.

## Custom filter pipeline

```sh
FZF_COMPLETE_FILTER="grep -Ev '(^|/)(\\.cache|tmp)(/|$)'"
```

## Custom key

```sh
FZF_COMPLETE_BIND_KEY='\C-g'
source ~/.local/share/fzf-complete/fzf-complete.bash
bind -x '"\C-g":fzf_complete_path'
```

Set the variable before sourcing the library.
