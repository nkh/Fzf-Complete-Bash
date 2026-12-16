# Examples cookbook

## Deep file search under a project

```bash
export FZF_COMPLETE_MAXDEPTH=5
export FZF_COMPLETE_FIND_TYPE=f
export FZF_COMPLETE_FILTER='grep -vE "(^|/)(node_modules|\\.git)(/|$)"'
```

## Directory picker for `cd`

```bash
export FZF_COMPLETE_FIND_TYPE=d
export FZF_COMPLETE_NAVIGATION=1
export FZF_COMPLETE_SHOW_SIZE=0
# insert relative dirs with trailing slash — type: cd <Ctrl-F>
```

## Large UI in tmux

```bash
export FZF_COMPLETE_TMUX=1
export FZF_COMPLETE_TMUX_OPTS="-p 90%,80%"
export FZF_COMPLETE_PREVIEW=1
```

## Always insert absolute paths

```bash
export FZF_COMPLETE_INSERT_FULL_PATH=1
export FZF_COMPLETE_SHOW_FULL_PATH=1
```

## Quiet title, only counts

```bash
export FZF_COMPLETE_SHOW_TITLE=0
# still shows 3/10 (25) on the right
```

## Git files only

```bash
export FZF_COMPLETE_SOURCE="bash ~/.local/share/fzf-complete/examples/git-source.bash"
```

## One-shot preset session

```bash
S=all . ~/.local/share/fzf-complete/scripts/fcs
# … use Ctrl-F …
S=0 . ~/.local/share/fzf-complete/scripts/fcs
```
