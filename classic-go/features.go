package main

import (
	"fmt"
	"os"
	"os/exec"
	"path/filepath"
	"sort"
	"strings"
)

func runZoom(dir string) int {
	st, err := loadState(dir)
	if err != nil {
		fmt.Println("ignore")
		return 0
	}
	st.PreviewZoom = !st.PreviewZoom
	_ = saveState(dir, st)
	window := defaultFSPreviewWindow
	if st.PreviewZoom {
		window = st.Config.PreviewZoomWindow
		if window == "" {
			window = defaultPreviewZoomWindow
		}
	}
	fmt.Printf("change-preview-window(%s)\n", window)
	return 0
}

func rowVisible(st *State, e Entry) bool {
	if st.Mode == "bookmarks" {
		return true
	}
	switch st.Kind {
	case "dirs":
		return e.Kind == "d"
	case "files":
		return e.Kind != "d"
	}
	return true
}

func runCursor(dir, action string) int {
	if action != "load" {
		return 0
	}
	st, err := loadState(dir)
	if err != nil {
		fmt.Println("ignore")
		return 0
	}
	if !st.CursorPending {
		fmt.Println("ignore")
		return 0
	}
	st.CursorPending = false
	target := st.CursorTarget
	st.CursorTarget = ""
	_ = saveState(dir, st)
	if target == "" || st.Mode == "bookmarks" {
		fmt.Println("first")
		return 0
	}
	entries, _ := readEntries(dir)
	pos := 0
	for _, e := range entries {
		if !rowVisible(st, e) {
			continue
		}
		pos++
		if e.Path == target {
			fmt.Printf("pos(%d)\n", pos)
			return 0
		}
	}
	fmt.Println("first")
	return 0
}

func pluginList(cfg Config) []string {
	var list []string
	seen := map[string]bool{}
	for _, name := range strings.Fields(cfg.Plugins) {
		if name != "" && isBuiltinPlugin(name) && !seen[name] {
			seen[name] = true
			list = append(list, name)
		}
	}
	if len(list) == 1 && list[0] != "fs" {
		list = append(list, "fs")
	}
	return list
}

func runPlugin(dir string, args []string) int {
	action := ""
	if len(args) > 0 {
		action = args[0]
	}
	switch action {
	case "select":
		if len(args) < 2 {
			return 0
		}
		name := args[1]
		allowed := isBuiltinPlugin(name)
		for _, p := range pluginListFromState(dir) {
			if p == name {
				allowed = true
			}
		}
		if !allowed {
			return 0
		}
		_ = os.WriteFile(filepath.Join(dir, "plugin"), []byte(name+"\n"), 0o600)
		if len(args) > 2 && args[2] != "" {
			if !(name == "rg" && configFromState(dir).RgJumpClearQuery) {
				_ = os.WriteFile(filepath.Join(dir, "query"), []byte(args[2]), 0o600)
			}
		}
	case "cycle":
		plugins := pluginListFromState(dir)
		if len(plugins) == 0 {
			return 0
		}
		st, err := loadState(dir)
		if err != nil {
			return 0
		}
		current := st.Plugin
		next := plugins[0]
		for i, p := range plugins {
			if p == current {
				next = plugins[(i+1)%len(plugins)]
				break
			}
		}
		if next != current {
			_ = os.WriteFile(filepath.Join(dir, "plugin"), []byte(next+"\n"), 0o600)
			if len(args) > 1 && args[1] != "" {
				_ = os.WriteFile(filepath.Join(dir, "query"), []byte(args[1]), 0o600)
			}
		}
	case "picker":
		plugins := pluginListFromState(dir)
		if len(plugins) == 0 {
			return 0
		}
		cmd := exec.Command("fzf", "--height=50%", "--layout=reverse", "--border", "--prompt=Plugin> ", "--header=Select a plugin", "--no-preview")
		cmd.Stdin = strings.NewReader(strings.Join(plugins, "\n") + "\n")
		cmd.Stderr = os.Stderr
		out, err := cmd.Output()
		if err == nil {
			name := strings.TrimSpace(string(out))
			if name != "" {
				_ = os.WriteFile(filepath.Join(dir, "plugin"), []byte(name+"\n"), 0o600)
			}
		}
	case "check":
		if fileExists(filepath.Join(dir, "plugin")) {
			fmt.Println("abort")
		} else {
			fmt.Println("ignore")
		}
	}
	return 0
}

func pluginListFromState(dir string) []string {
	st, err := loadState(dir)
	if err != nil {
		return nil
	}
	return pluginList(st.Config)
}

func configFromState(dir string) Config {
	if st, err := loadState(dir); err == nil {
		return st.Config
	}
	cfg, err := loadConfig()
	if err != nil {
		cfg = defaultConfig()
	}
	return cfg
}

func sourceNames(cfg Config) []string {
	var names []string
	for name := range cfg.Sources {
		if name != "" {
			names = append(names, name)
		}
	}
	sort.Strings(names)
	return names
}

func runSource(dir string, args []string) int {
	if len(args) == 0 {
		return 0
	}
	action := args[0]
	st, err := loadState(dir)
	if err != nil {
		return 0
	}
	names := sourceNames(st.Config)
	if action == "picker" {
		lines := append([]string{"default"}, names...)
		cmd := exec.Command("fzf", "--height=50%", "--layout=reverse", "--border", "--prompt=Source> ",
			"--header=Select a source (current: "+sourceLabel(st.ActiveSource)+")", "--no-preview")
		cmd.Stdin = strings.NewReader(strings.Join(lines, "\n") + "\n")
		cmd.Stderr = os.Stderr
		out, err := cmd.Output()
		if err != nil {
			return 0
		}
		chosen := strings.TrimSpace(string(out))
		if chosen == "" {
			return 0
		}
		_ = os.WriteFile(filepath.Join(dir, "source-pick"), []byte(chosen), 0o600)
		return 0
	}
	if action == "check" {
		pick := filepath.Join(dir, "source-pick")
		if !fileExists(pick) {
			fmt.Println("ignore")
			return 0
		}
		chosen := strings.TrimSpace(readTextFile(pick))
		_ = os.Remove(pick)
		if chosen == "default" || chosen == "" {
			st.ActiveSource = ""
		} else {
			st.ActiveSource = chosen
		}
		st.Status = ""
		st.Prefix = ""
		_ = saveState(dir, st)
		fmt.Printf("reload(%s __reload list)+clear-query+first\n", actionQuote(executablePath()))
		return 0
	}
	switch action {
	case "toggle":
		target := st.Config.SourceToggle
		if target == "" && len(names) > 0 {
			target = names[0]
		}
		if target == "" {
			return 0
		}
		if _, ok := st.Config.Sources[target]; !ok {
			st.Status = "source not defined: " + target
		} else if st.ActiveSource == target {
			st.ActiveSource = ""
			st.Status = ""
		} else {
			st.ActiveSource = target
			st.Status = ""
		}
		st.Prefix = ""
		_ = saveState(dir, st)
	case "cycle":
		options := append([]string{""}, names...)
		idx := -1
		for i, n := range options {
			if n == st.ActiveSource {
				idx = i
				break
			}
		}
		next := options[(idx+1)%len(options)]
		st.ActiveSource = next
		st.Status = ""
		st.Prefix = ""
		_ = saveState(dir, st)
	}
	return 0
}

func sourceLabel(name string) string {
	if name == "" {
		return "default"
	}
	return name
}

type leaderBinding struct {
	key  string
	spec string
}

func parseLeaderBindings(raw string) []leaderBinding {
	var out []leaderBinding
	for _, part := range strings.FieldsFunc(raw, func(r rune) bool { return r == ';' || r == '\n' }) {
		part = strings.TrimSpace(part)
		if part == "" {
			continue
		}
		k, v, ok := strings.Cut(part, "=")
		if !ok {
			continue
		}
		k = strings.TrimSpace(k)
		v = strings.TrimSpace(v)
		if k == "" {
			continue
		}
		out = append(out, leaderBinding{key: k, spec: v})
	}
	return out
}

func escapeActionArg(s string) string {
	s = strings.ReplaceAll(s, `\`, `\\`)
	s = strings.ReplaceAll(s, ")", `\)`)
	return s
}

func leaderRestore(st *State) string {
	exe := actionQuote(executablePath())
	_ = exe
	q := escapeActionArg(st.LeaderQuery)
	restore := "enable-search+change-prompt(> )"
	if st.LeaderQuery != "" {
		restore += "+change-query(" + q + ")"
	}
	return restore
}

func resolveLeaderAction(st *State, dir, spec string) string {
	exe := actionQuote(executablePath())
	rb := exe + " __reload"
	bm := exe + " __bookmarks"
	trimmed := strings.TrimSpace(spec)
	if strings.HasPrefix(trimmed, "plugin ") {
		name := strings.TrimSpace(strings.TrimPrefix(trimmed, "plugin "))
		if isBuiltinPlugin(name) {
			return "execute-silent(" + exe + " __plugin select " + name + " " + escapeActionArg(st.LeaderQuery) + ")+abort"
		}
		return "ignore"
	}
	if strings.HasPrefix(trimmed, "source ") {
		name := strings.TrimSpace(strings.TrimPrefix(trimmed, "source "))
		cfg := st.Config
		if _, ok := cfg.Sources[name]; ok {
			st.ActiveSource = name
			st.Prefix = ""
			st.Status = ""
			_ = saveState(dir, st)
			return "reload(" + rb + " list)+clear-query+first"
		}
		if name == "" || name == "default" {
			st.ActiveSource = ""
			_ = saveState(dir, st)
			return "reload(" + rb + " list)+clear-query+first"
		}
		st.Status = "source not defined: " + name
		_ = saveState(dir, st)
		return "ignore"
	}
	switch strings.ToLower(trimmed) {
	case "top":
		return "first"
	case "bottom":
		return "last"
	case "hidden":
		return "reload(" + rb + " toggle-hidden)+top"
	case "gitignore":
		return "reload(" + rb + " toggle-gitignore)+top"
	case "subdirs":
		return "reload(" + rb + " toggle-subdirs)+top"
	case "preview":
		return "toggle-preview"
	case "zoom":
		return "transform(" + exe + " __zoom)"
	case "size":
		return "reload(" + rb + " toggle-size)"
	case "kind":
		return "reload(" + rb + " kind)"
	case "sets":
		return "reload(" + rb + " toggle-sets)"
	case "nav":
		return "execute-silent(" + rb + " toggle-nav)"
	case "untracked":
		return "reload(" + rb + " git-untracked)+top"
	case "bookmarks":
		return "transform(" + bm + " toggle)"
	}
	if trimmed == "" {
		return "ignore"
	}
	return trimmed
}

func runKeys(dir string, args []string) int {
	if len(args) == 0 {
		return 0
	}
	action := args[0]
	st, err := loadState(dir)
	if err != nil {
		return 0
	}
	binds := parseLeaderBindings(st.Config.LeaderBindings)
	commit := func(query string) string {
		restore := leaderRestore(st)
		st.LeaderActive = false
		st.LeaderQuery = ""
		for _, b := range binds {
			if b.key == query {
				act := resolveLeaderAction(st, dir, b.spec)
				_ = saveState(dir, st)
				return restore + "+" + act + "\n"
			}
		}
		_ = saveState(dir, st)
		return restore + "+ignore\n"
	}
	switch action {
	case "start":
		st.LeaderActive = true
		if len(args) > 1 {
			st.LeaderQuery = args[1]
		} else {
			st.LeaderQuery = ""
		}
		_ = saveState(dir, st)
	case "change":
		query := ""
		if len(args) > 1 {
			query = args[1]
		}
		if !st.LeaderActive || query == "" {
			fmt.Println("ignore")
			return 0
		}
		exact := false
		prefix := false
		for _, b := range binds {
			if b.key == query {
				exact = true
			} else if strings.HasPrefix(b.key, query) {
				prefix = true
			}
		}
		if exact && !prefix {
			fmt.Print(commit(query))
		} else if prefix {
			fmt.Println("ignore")
		} else {
			fmt.Print(commit(""))
		}
	case "enter":
		if st.LeaderActive {
			query := st.LeaderQuery
			for _, b := range binds {
				if b.key == query {
					fmt.Print(commit(query))
					return 0
				}
			}
			fmt.Print(commit(""))
			return 0
		}
		if st.Mode == "bookmarks" {
			arg := ""
			if len(args) > 1 {
				arg = args[1]
			}
			return runBookmarks([]string{"enter", arg})
		}
		fmt.Println("accept")
	case "escape":
		if st.LeaderActive {
			restore := leaderRestore(st)
			st.LeaderActive = false
			st.LeaderQuery = ""
			_ = saveState(dir, st)
			fmt.Print(restore + "+ignore\n")
			return 0
		}
		if st.Mode == "bookmarks" {
			return runBookmarks([]string{"escape"})
		}
		fmt.Println("abort")
	}
	return 0
}

func runRGPrompt(dir string) int {
	tmp := filepath.Join(dir, "rg-pattern")
	_ = os.Remove(tmp)
	cmd := exec.Command("bash", "-c", `printf 'Pattern> ' > /dev/tty; IFS= read -r p < /dev/tty; printf %s "$p" > "$1"`, "_", tmp)
	cmd.Stderr = os.Stderr
	_ = cmd.Run()
	if data, err := os.ReadFile(tmp); err == nil {
		if st, err := loadState(dir); err == nil {
			st.RgQuery = string(data)
			_ = saveState(dir, st)
		}
	}
	_ = os.Remove(tmp)
	return 0
}

var _ = filepath.Join
