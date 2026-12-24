package main

import (
	"fmt"
	"os"
	"runtime/debug"
	"strings"
)

func versionLine() string {
	sha := ""
	if info, ok := debug.ReadBuildInfo(); ok {
		for _, s := range info.Settings {
			if s.Key == "vcs.revision" && s.Value != "" {
				sha = s.Value
				break
			}
		}
	}
	if sha != "" {
		return "fcb 1.0 (" + sha + ")"
	}
	return "fcb 1.0"
}

func main() {
	os.Exit(run(os.Args[1:]))
}

func run(args []string) int {
	if len(args) > 0 {
		switch args[0] {
		case "--help", "-h":
			printHelp()
			return 0
		case "--version", "-V":
			fmt.Println(versionLine())
			return 0
		case "--shell-init":
			return runShellInit()
		case "--completion":
			return runCompletion(args[1:])
		case "--control":
			return runControl(args[1:])
		}
		if strings.HasPrefix(args[0], "__") {
			if args[0] == "__widget" {
				return runWidget()
			}
			return runHook(args[0], args[1:])
		}
	}
	plugin := ""
	configFile := ""
	var positional []string
	for i := 0; i < len(args); i++ {
		a := args[i]
		switch {
		case a == "--":
			positional = append(positional, args[i+1:]...)
			i = len(args)
		case a == "--plugin":
			if i+1 >= len(args) {
				fmt.Fprintln(os.Stderr, "fcb: usage: fcb [OPTIONS] [DIR...]")
				return 2
			}
			plugin = args[i+1]
			i++
		case strings.HasPrefix(a, "--plugin="):
			plugin = strings.TrimPrefix(a, "--plugin=")
		case a == "--config" || a == "-c":
			if i+1 >= len(args) {
				fmt.Fprintln(os.Stderr, "fcb: usage: fcb [OPTIONS] [DIR...]")
				return 2
			}
			configFile = args[i+1]
			i++
		case strings.HasPrefix(a, "--config="):
			configFile = strings.TrimPrefix(a, "--config=")
		case strings.HasPrefix(a, "-") && a != "-":
			fmt.Fprintln(os.Stderr, "fcb: usage: fcb [OPTIONS] [DIR...]")
			return 2
		default:
			positional = append(positional, a)
		}
	}
	for _, target := range positional {
		info, err := os.Stat(target)
		if err != nil || !info.IsDir() {
			fmt.Fprintf(os.Stderr, "fcb: not a directory: %s\n", target)
			return 2
		}
	}
	if plugin != "" && !isBuiltinPlugin(plugin) {
		fmt.Fprintf(os.Stderr, "fcb: unknown plugin: %s\n", plugin)
		return 2
	}
	if configFile != "" {
		_ = os.Setenv("FCB_CONFIG", configFile)
	}
	projectDir := "."
	if len(positional) > 0 {
		projectDir = positional[0]
	}
	cfg, err := loadConfigFor(projectDir)
	if err != nil {
		fmt.Fprintf(os.Stderr, "fcb: %v\n", err)
		return 1
	}
	if plugin != "" {
		cfg.Plugin = plugin
	}
	var roots []string
	if len(positional) > 0 {
		for _, target := range positional {
			roots = appendUniqueRoot(roots, physicalDirOrRaw(target))
		}
	} else if strings.TrimSpace(cfg.StartRoots) != "" {
		cwd, _ := os.Getwd()
		for _, line := range strings.Split(strings.ReplaceAll(cfg.StartRoots, "\r\n", "\n"), "\n") {
			line = strings.TrimSpace(line)
			if line == "" {
				continue
			}
			if !strings.HasPrefix(line, "/") {
				line = cwd + "/" + line
			}
			if !isDir(line) {
				fmt.Fprintf(os.Stderr, "fcb: not a directory: %s\n", line)
				return 2
			}
			roots = appendUniqueRoot(roots, physicalDirOrRaw(line))
		}
	}
	if len(roots) == 0 {
		roots = []string{physicalDirOrRaw(".")}
	}
	return runCLIWithConfig(cfg, roots)
}

func appendUniqueRoot(roots []string, root string) []string {
	for _, r := range roots {
		if r == root {
			return roots
		}
	}
	return append(roots, root)
}

func printHelp() {
	fmt.Print(`Usage: fcb [OPTIONS] [DIR...]
       fcb --plugin NAME [DIR...]
       fcb --shell-init
       fcb --completion bash
       fcb --control COMMAND [ARGS]
       fcb --version
       fcb --help

Choose files or directories below one or more DIRs (default: .) with fzf and
print one absolute path per line. Built-in plugins: fs, git, rg.

Shell widget:
  Add this line to ~/.bashrc:
    eval "$(fcb --shell-init)"
  Ctrl-F then inserts the marked paths at the cursor.

Control and completion:
  eval "$(fcb --completion bash)"   enable Bash completion for fcb
  fcb --control help                config, presets, bindings, docs
`)
}

func runShellInit() int {
	cfg, err := loadConfig()
	if err != nil {
		fmt.Fprintf(os.Stderr, "fzf-complete: failed to load config: %v\n", err)
		return 1
	}
	exe := executablePath()
	fmt.Print("# fzf-complete classic shell integration\n")
	fmt.Print("fzf_complete_path() {\n")
	fmt.Print("    local _fcb_out _fcb_v _fcb_env=()\n")
	fmt.Print("    while IFS= read -r _fcb_v; do\n")
	fmt.Print("        [[ -z $_fcb_v || $_fcb_v == FCB_SESSION_DIR ]] && continue\n")
	fmt.Print("        _fcb_env+=(\"$_fcb_v=${!_fcb_v}\")\n")
	fmt.Print("    done < <(compgen -v FCB_)\n")
	fmt.Printf("    _fcb_out=$(env \"${_fcb_env[@]}\" READLINE_LINE=\"$READLINE_LINE\" READLINE_POINT=\"$READLINE_POINT\" %s __widget) || return 0\n", shellSingleQuote(exe))
	fmt.Print("    [[ -n $_fcb_out ]] || return 0\n")
	fmt.Print("    eval \"$_fcb_out\"\n")
	fmt.Print("}\n")
	fmt.Print("fzf_complete_toggle_size() {\n")
	fmt.Print("    if [[ ${FCB_SHOW_SIZE:-0} == 1 ]]; then export FCB_SHOW_SIZE=0; echo \"fzf-complete: size OFF\"\n")
	fmt.Print("    else export FCB_SHOW_SIZE=1; echo \"fzf-complete: size ON\"; fi\n")
	fmt.Print("}\n")
	fmt.Print("fzf_complete_toggle_subdirs() {\n")
	fmt.Print("    if [[ ${FCB_SCAN_SUBDIRS:-0} == 1 ]]; then export FCB_SCAN_SUBDIRS=0; echo \"fzf-complete: subdirs OFF\"\n")
	fmt.Print("    else export FCB_SCAN_SUBDIRS=1; echo \"fzf-complete: subdirs ON\"; fi\n")
	fmt.Print("}\n")
	fmt.Print("fzf_complete_toggle_nav() {\n")
	fmt.Print("    if [[ ${FCB_NAVIGATION:-0} == 1 ]]; then export FCB_NAVIGATION=0; echo \"fzf-complete: nav OFF\"\n")
	fmt.Print("    else export FCB_NAVIGATION=1; echo \"fzf-complete: nav ON\"; fi\n")
	fmt.Print("}\n")
	fmt.Print("fcb_use_plugin() {\n")
	fmt.Print("    local name=${1:-fs}\n")
	fmt.Print("    export FCB_PLUGIN=\"$name\"\n")
	fmt.Print("    echo \"fzf-complete: plugin $name\"\n")
	fmt.Print("}\n")
	fmt.Print("fcb_git() { fcb_use_plugin git; }\n")
	if cfg.BindKey != "" {
		bindSpec := `"` + cfg.BindKey + `":fzf_complete_path`
		fmt.Printf("if [[ $- == *i* ]]; then bind -x %s; fi\n", shellSingleQuote(bindSpec))
	}
	return 0
}
