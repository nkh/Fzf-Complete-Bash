# Custom sources & filters

## Filter

```bash
export FZF_COMPLETE_FILTER='grep -vE "(^|/)(node_modules|\\.git|dist|build)(/|$)"'
```

- Input: full paths, one per line  
- Output: paths to **keep**

## Source

```bash
export FZF_COMPLETE_SOURCE="bash /path/to/examples/git-source.bash"
```

Record format (tab-separated):

```text
1700000000	4096	d	/home/user/proj
1700000001	120	f	/home/user/proj/README.md
```

Example ideas:

- Git-tracked files only  
- Recent files from `locate` / a DB  
- Project-specific file lists  

See `examples/git-source.bash` in the repository.
