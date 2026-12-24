package main

import (
	"fmt"
	"os"
	"os/exec"
	"regexp"
	"sort"
	"strings"
)

const controlHelp = `Usage: fcb --control COMMAND [ARGS]

Commands:
  config              create the config file if needed and open it in $EDITOR
  get [KEY]           print all effective settings, or one KEY
  set KEY VALUE       write KEY=VALUE to the config file
  bindings            print effective key bindings
  presets             list presets (eval "$(fcb --control preset NAME)")
  preset NAME         print export lines for a preset; add --write to save it
  plugin [NAME...]    show or set the built-in plugin list in the config file
  plugins             list the built-in plugins
  completion bash     print the Bash completion script for fcb
  mdbook              build and open the embedded documentation
  install --print     print the shell lines to load the widget and completion
  check-config        check that the config file reads cleanly
  version             print version
  help                print this help
`

const presetsText = `  S=0  . fcb-ctl   reset to defaults
  S=1  . fcb-ctl   size column + directories first
  S=2  . fcb-ctl   preview visible
  S=3  . fcb-ctl   navigation (left/right) on
  S=4  . fcb-ctl   git-tracked source
  S=5  . fcb-ctl   ignore junk + common build directories
  S=6  . fcb-ctl   hide hidden files by default
  S=7  . fcb-ctl   files only (FIND_TYPE=f)
  S=8  . fcb-ctl   directories only (FIND_TYPE=d)
  S=9  . fcb-ctl   search depth 3 (MAXDEPTH=3)
  S=10 . fcb-ctl   scan subdirectories (SCAN_SUBDIRS=1)
  S=11 . fcb-ctl   height 100%
  S=all . fcb-ctl  size + dirs + preview + nav + subdirs
  S=?  . fcb-ctl   list presets and all settings
`

var keyRe = regexp.MustCompile(`^FCB_[A-Za-z0-9_]+$`)

func runControl(args []string) int {
	cmd := "help"
	var rest []string
	if len(args) > 0 {
		cmd = args[0]
		rest = args[1:]
	}
	cwd, _ := os.Getwd()
	switch cmd {
	case "", "help", "--help", "-h":
		fmt.Print(controlHelp)
		return 0
	case "version":
		fmt.Println(versionLine())
		return 0
	case "plugins":
		for _, p := range builtinPlugins {
			fmt.Println(p)
		}
		return 0
	case "plugin":
		if len(rest) == 0 {
			cfg, err := loadConfigFor(cwd)
			if err != nil {
				fmt.Fprintf(os.Stderr, "fcb: %v\n", err)
				return 1
			}
			fmt.Println(cfg.Plugin)
			return 0
		}
		var names []string
		for _, name := range rest {
			if !isBuiltinPlugin(name) {
				fmt.Fprintf(os.Stderr, "fcb: unknown plugin: %s\n", name)
				return 1
			}
			names = append(names, name)
		}
		path, err := ensureConfigFile()
		if err != nil {
			fmt.Fprintf(os.Stderr, "fcb: %v\n", err)
			return 1
		}
		if err := setConfigValue(path, "FCB_PLUGIN", names[0]); err != nil {
			fmt.Fprintf(os.Stderr, "fcb: %v\n", err)
			return 1
		}
		if err := setConfigValue(path, "FCB_PLUGINS", strings.Join(names, " ")); err != nil {
			fmt.Fprintf(os.Stderr, "fcb: %v\n", err)
			return 1
		}
		return 0
	case "config":
		path, err := ensureConfigFile()
		if err != nil {
			fmt.Fprintf(os.Stderr, "fcb: %v\n", err)
			return 1
		}
		editor := os.Getenv("EDITOR")
		if editor == "" {
			editor = "vi"
		}
		c := exec.Command("bash", "-c", editor+" "+shellSingleQuote(path))
		c.Stdin, c.Stdout, c.Stderr = os.Stdin, os.Stdout, os.Stderr
		if err := c.Run(); err != nil {
			if ee, ok := err.(*exec.ExitError); ok {
				return ee.ExitCode()
			}
			return 1
		}
		return 0
	case "get":
		cfg, err := loadConfigFor(cwd)
		if err != nil {
			fmt.Fprintf(os.Stderr, "fcb: %v\n", err)
			return 1
		}
		settings := effectiveSettings(cfg)
		if len(rest) > 0 {
			key := rest[0]
			if !strings.HasPrefix(key, "FCB_") {
				fmt.Fprintln(os.Stderr, "fcb: key must start with FCB_")
				return 1
			}
			fmt.Println(settings[key])
			return 0
		}
		for _, k := range sortedSettingKeys(settings) {
			fmt.Printf("%-42s = %s\n", k, settings[k])
		}
		return 0
	case "set":
		if len(rest) < 2 {
			fmt.Fprintln(os.Stderr, "fcb: usage: fcb --control set KEY VALUE")
			return 1
		}
		key, val := rest[0], rest[1]
		if !keyRe.MatchString(key) {
			fmt.Fprintln(os.Stderr, "fcb: key must start with FCB_ and use A-Z a-z 0-9 _")
			return 1
		}
		path, err := ensureConfigFile()
		if err != nil {
			fmt.Fprintf(os.Stderr, "fcb: %v\n", err)
			return 1
		}
		if err := setConfigValue(path, key, val); err != nil {
			fmt.Fprintf(os.Stderr, "fcb: %v\n", err)
			return 1
		}
		return 0
	case "bindings":
		cfg, err := loadConfigFor(cwd)
		if err != nil {
			fmt.Fprintf(os.Stderr, "fcb: %v\n", err)
			return 1
		}
		settings := effectiveSettings(cfg)
		var keys []string
		for k := range settings {
			if strings.HasPrefix(k, "FCB_BIND_") && k != "FCB_BIND_KEY" {
				keys = append(keys, k)
			}
		}
		sort.Strings(keys)
		for _, k := range keys {
			fmt.Printf("  %-38s %s\n", strings.TrimPrefix(k, "FCB_BIND_"), settings[k])
		}
		return 0
	case "presets":
		fmt.Print(presetsText)
		return 0
	case "preset":
		return runPreset(rest, cwd)
	case "completion":
		if len(rest) > 0 && rest[0] != "bash" {
			fmt.Fprintln(os.Stderr, "fcb: usage: fcb --control completion bash")
			return 1
		}
		fmt.Print(selfCompletion("fcb"))
		return 0
	case "mdbook", "docs":
		return openEmbeddedBook()
	case "install":
		if len(rest) == 0 || rest[0] != "--print" {
			fmt.Fprintln(os.Stderr, "fcb: usage: fcb --control install --print")
			return 1
		}
		exe := shellSingleQuote(executablePath())
		fmt.Printf("eval \"$(%s --shell-init)\"\n", exe)
		fmt.Printf("eval \"$(%s --completion bash)\"\n", exe)
		return 0
	case "check-config":
		if _, err := loadConfigFor(cwd); err != nil {
			fmt.Fprintf(os.Stderr, "fcb: %v\n", err)
			return 1
		}
		fmt.Println("ok")
		return 0
	default:
		fmt.Fprintf(os.Stderr, "fcb: unknown control command '%s'\n", cmd)
		fmt.Fprint(os.Stderr, controlHelp)
		return 1
	}
}

func configLineValue(v string) string {
	if v == "" {
		return ""
	}
	if strings.HasPrefix(v, "'") || strings.HasPrefix(v, `"`) || strings.HasPrefix(v, "$") || strings.HasPrefix(v, "~") {
		return v
	}
	if strings.ContainsAny(v, " \t,*?[#'\"") {
		return "'" + strings.ReplaceAll(v, "'", `'\''`) + "'"
	}
	return v
}

func setConfigValue(path, key, value string) error {
	data, err := os.ReadFile(path)
	if err != nil && !os.IsNotExist(err) {
		return err
	}
	lines := strings.Split(strings.TrimSuffix(string(data), "\n"), "\n")
	if string(data) == "" {
		lines = nil
	}
	found := false
	written := key + "=" + configLineValue(value)
	for i, line := range lines {
		trim := strings.TrimSpace(line)
		if strings.HasPrefix(trim, "export "+key+"=") || strings.HasPrefix(trim, key+"=") {
			lines[i] = written
			found = true
			break
		}
	}
	if !found {
		lines = append(lines, written)
	}
	out := strings.Join(lines, "\n") + "\n"
	return os.WriteFile(path, []byte(out), 0o644)
}

func presetValues(name string) (map[string]string, bool) {
	base := map[string]string{}
	switch strings.ToLower(strings.TrimSpace(name)) {
	case "0":
		base = map[string]string{
			"FCB_HEIGHT": "--height=50%", "FCB_SHOW_SIZE": "0", "FCB_DIRS_FIRST": "1",
			"FCB_PREVIEW": "1", "FCB_NAVIGATION": "1", "FCB_SCAN_SUBDIRS": "0",
			"FCB_KIND_FILTER": "all", "FCB_FIND_TYPE": "fdl", "FCB_SHOW_HIDDEN": "1",
			"FCB_MAXDEPTH": "1", "FCB_SUBDIRS_DEPTH": "5",
			"FCB_BIND_DESCEND": "right", "FCB_BIND_ASCEND": "left",
			"FCB_BIND_TOGGLE_HEIGHT": "alt-h", "FCB_BIND_SETS_CYCLE": "alt-e",
			"FCB_BIND_TOGGLE_PREVIEW": "alt-v", "FCB_BIND_FLIP_PREVIEW": "alt-X", "FCB_BIND_HELP": "alt-?",
			"FCB_SOURCE": "", "FCB_FILTER_SETS_ACTIVE": "", "FCB_EXCLUDE": "",
			"FCB_IGNORE_JUNK": "1",
		}
	case "1":
		base = map[string]string{"FCB_SHOW_SIZE": "1", "FCB_DIRS_FIRST": "1"}
	case "2":
		base = map[string]string{"FCB_PREVIEW": "1"}
	case "3":
		base = map[string]string{"FCB_NAVIGATION": "1", "FCB_BIND_DESCEND": "right", "FCB_BIND_ASCEND": "left"}
	case "4":
		base = map[string]string{"FCB_SOURCE": `git ls-files -z | xargs -0 stat -c "%Y\t%s\tf\t%n"`}
	case "5":
		base = map[string]string{"FCB_EXCLUDE": ".git node_modules build dist target __pycache__", "FCB_IGNORE_JUNK": "1"}
	case "6":
		base = map[string]string{"FCB_SHOW_HIDDEN": "0"}
	case "7":
		base = map[string]string{"FCB_FIND_TYPE": "f"}
	case "8":
		base = map[string]string{"FCB_FIND_TYPE": "d"}
	case "9":
		base = map[string]string{"FCB_MAXDEPTH": "3"}
	case "10":
		base = map[string]string{"FCB_SCAN_SUBDIRS": "1"}
	case "11":
		base = map[string]string{"FCB_HEIGHT": "--height=100%"}
	case "all":
		base = map[string]string{
			"FCB_SHOW_SIZE": "1", "FCB_DIRS_FIRST": "1", "FCB_PREVIEW": "1",
			"FCB_NAVIGATION": "1", "FCB_SCAN_SUBDIRS": "1", "FCB_SUBDIRS_DEPTH": "5",
			"FCB_BIND_DESCEND": "right", "FCB_BIND_ASCEND": "left",
		}
	default:
		return nil, false
	}
	return base, true
}

func runPreset(args []string, cwd string) int {
	write := false
	name := ""
	for _, a := range args {
		switch a {
		case "--write", "-w":
			write = true
		default:
			if name == "" {
				name = a
			}
		}
	}
	if name == "" {
		name = "?"
	}
	if name == "?" {
		fmt.Print(presetsText)
		cfg, err := loadConfigFor(cwd)
		if err != nil {
			fmt.Fprintf(os.Stderr, "fcb: %v\n", err)
			return 1
		}
		settings := effectiveSettings(cfg)
		fmt.Println()
		for _, k := range sortedSettingKeys(settings) {
			fmt.Printf("  %-36s = %s\n", k, settings[k])
		}
		return 0
	}
	values, ok := presetValues(name)
	if !ok {
		fmt.Fprintf(os.Stderr, "fcb: unknown preset %s\n", name)
		fmt.Fprint(os.Stderr, presetsText)
		return 1
	}
	if write {
		path, err := ensureConfigFile()
		if err != nil {
			fmt.Fprintf(os.Stderr, "fcb: %v\n", err)
			return 1
		}
		keys := make([]string, 0, len(values))
		for k := range values {
			keys = append(keys, k)
		}
		sort.Strings(keys)
		for _, k := range keys {
			if err := setConfigValue(path, k, values[k]); err != nil {
				fmt.Fprintf(os.Stderr, "fcb: %v\n", err)
				return 1
			}
		}
		fmt.Printf("fcb: wrote preset %s to %s\n", name, path)
		return 0
	}
	keys := make([]string, 0, len(values))
	for k := range values {
		keys = append(keys, k)
	}
	sort.Strings(keys)
	for _, k := range keys {
		fmt.Printf("export %s=%s\n", k, shellSingleQuote(values[k]))
	}
	return 0
}

func runCompletion(args []string) int {
	if len(args) == 0 || args[0] != "bash" {
		fmt.Fprintln(os.Stderr, "fcb: usage: fcb --completion bash")
		return 1
	}
	fmt.Print(selfCompletion("fcb"))
	return 0
}

func selfCompletion(prog string) string {
	return `# Bash completion for ` + prog + `
_fcb_completions() {
    local cur prev
    cur=${COMP_WORDS[COMP_CWORD]}
    prev=${COMP_WORDS[COMP_CWORD-1]}
    if [[ $prev == --plugin ]]; then
        COMPREPLY=($(compgen -W "fs git rg" -- "$cur"))
        return
    fi
    if [[ ${COMP_WORDS[1]} == --control ]]; then
        case ${COMP_WORDS[2]} in
            get|set)
                local keys
                keys=$(${COMP_WORDS[0]} --control get 2>/dev/null | awk '{print $1}')
                COMPREPLY=($(compgen -W "$keys" -- "$cur"))
                ;;
            preset)
                COMPREPLY=($(compgen -W "0 1 2 3 4 5 6 7 8 9 10 11 all" -- "$cur"))
                ;;
            plugin)
                COMPREPLY=($(compgen -W "fs git rg" -- "$cur"))
                ;;
            completion)
                COMPREPLY=($(compgen -W "bash" -- "$cur"))
                ;;
            *)
                COMPREPLY=($(compgen -W "help config get set bindings presets preset plugin plugins completion mdbook install check-config version" -- "$cur"))
                ;;
        esac
        return
    fi
    if [[ $cur == -* ]]; then
        COMPREPLY=($(compgen -W "--help --version --shell-init --completion --control --plugin" -- "$cur"))
        return
    fi
    COMPREPLY=($(compgen -d -- "$cur"))
}
complete -F _fcb_completions ` + prog + `
`
}
