package main

import (
	"fmt"
	"os"
	"os/exec"
	"path/filepath"
	"sort"
	"strconv"
	"strings"
)

func executablePath() string {
	exe, err := os.Executable()
	if err != nil {
		return "fcb"
	}
	if resolved, err := filepath.EvalSymlinks(exe); err == nil {
		return resolved
	}
	return exe
}

func ignoreAction() string {
	return "ignore\n"
}

func runReload(args []string) int {
	dir := sessionDir()
	if dir == "" {
		return 0
	}
	st, err := loadState(dir)
	if err != nil {
		return 1
	}
	exe := executablePath()
	action := "list"
	if len(args) > 0 && args[0] != "" {
		action = args[0]
	}
	arg := ""
	if len(args) > 1 {
		arg = args[1]
	}
	out := func(s string) { os.Stdout.WriteString(s) }
	switch action {
	case "kind":
		switch st.Kind {
		case "all":
			st.Kind = "dirs"
		case "dirs":
			st.Kind = "files"
		default:
			st.Kind = "all"
		}
		_ = saveState(dir, st)
		s, _ := renderCurrent(st, dir)
		out(s)
	case "toggle-sets":
		names := make([]string, 0, len(st.Config.FilterSets))
		for name := range st.Config.FilterSets {
			if name != "" {
				names = append(names, name)
			}
		}
		sort.Strings(names)
		current := map[string]bool{}
		for _, s := range st.Sets {
			current[s] = true
		}
		found := false
		for _, name := range names {
			if !current[name] {
				st.Sets = append(st.Sets, name)
				found = true
				break
			}
		}
		if !found {
			st.Sets = []string{}
		}
		_ = saveState(dir, st)
		if st.Mode == "files" {
			updatePromptFile(dir, st)
		}
		s, _ := scanAndRender(st, dir)
		out(s)
	case "toggle-hidden":
		st.Hidden = !st.Hidden
		_ = saveState(dir, st)
		if st.Mode == "files" {
			updatePromptFile(dir, st)
		}
		s, _ := scanAndRender(st, dir)
		out(s)
	case "toggle-subdirs":
		if st.Scan {
			st.Scan = false
			st.Depth = st.Config.MaxDepth
		} else {
			st.Scan = true
			st.Depth = st.Config.SubdirsDepth
		}
		_ = saveState(dir, st)
		if st.Mode == "files" {
			updatePromptFile(dir, st)
		}
		s, _ := scanAndRender(st, dir)
		out(s)
	case "toggle-size":
		st.ShowSize = !st.ShowSize
		_ = saveState(dir, st)
		if arg == "inplace" {
			return 0
		}
		s, _ := renderCurrent(st, dir)
		out(s)
	case "toggle-nav":
		st.Nav = !st.Nav
		_ = saveState(dir, st)
	case "descend":
		if !st.Nav {
			out(ignoreAction())
			return 0
		}
		selData, _ := os.ReadFile(filepath.Join(dir, "sel"))
		idx, _ := strconv.Atoi(strings.TrimSpace(string(selData)))
		entries, _ := readEntries(dir)
		e, ok := entryAt(entries, idx)
		oldRoot := st.Root
		if ok && e.Path != "" && !strings.ContainsAny(e.Path, "\t\n") {
			st.CursorMap[oldRoot] = e.Path
		}
		if ok && e.Path != "" && isDir(e.Path) {
			st.Root = physicalDir(e.Path)
			st.Roots = []string{st.Root}
			st.Mode = "files"
			st.CursorTarget = st.CursorMap[st.Root]
		} else {
			st.CursorTarget = ""
		}
		st.CursorPending = true
		st.Prefix = ""
		_ = saveState(dir, st)
		out(bookmarksReloadAction(exe))
	case "ascend":
		if !st.Nav {
			out(ignoreAction())
			return 0
		}
		oldRoot := st.Root
		selData, _ := os.ReadFile(filepath.Join(dir, "sel"))
		idx, _ := strconv.Atoi(strings.TrimSpace(string(selData)))
		entries, _ := readEntries(dir)
		if e, ok := entryAt(entries, idx); ok && e.Path != "" && !strings.ContainsAny(e.Path, "\t\n") {
			st.CursorMap[oldRoot] = e.Path
		}
		root := st.Root
		if root == "" {
			root, _ = os.Getwd()
		}
		if root != "/" {
			parent := filepath.Join(strings.TrimSuffix(root, "/"), "..")
			if p := physicalDir(parent); p != "" {
				root = p
			}
		}
		st.Root = root
		st.Roots = []string{root}
		st.Mode = "files"
		st.Prefix = ""
		st.CursorTarget = oldRoot
		st.CursorPending = true
		_ = saveState(dir, st)
		out(bookmarksReloadAction(exe))
	case "toggle-gitignore":
		st.Gitignore = !st.Gitignore
		_ = saveState(dir, st)
		if st.Mode == "files" {
			updatePromptFile(dir, st)
		}
		s, _ := scanAndRender(st, dir)
		out(s)
	case "git-untracked":
		st.GitUntracked = !st.GitUntracked
		_ = saveState(dir, st)
		s, _ := scanAndRender(st, dir)
		out(s)
	case "rg-context":
		rgContextHook(dir)
		return 0
	case "rg-one-per-file":
		st.Config.RgOnePerFile = !st.Config.RgOnePerFile
		_ = saveState(dir, st)
		s, _ := scanAndRender(st, dir)
		out(s)
	case "rglive":
		if len(args) > 1 {
			st.RgQuery = args[1]
		}
		_ = saveState(dir, st)
		s, _ := scanAndRender(st, dir)
		out(s)
	case "render":
		s, _ := renderCurrent(st, dir)
		out(s)
	default:
		if st.Mode == "files" {
			updatePromptFile(dir, st)
		}
		s, _ := scanAndRender(st, dir)
		out(s)
	}
	return 0
}

func readLinesExact(path string) []string {
	data, err := os.ReadFile(path)
	if err != nil || data == nil {
		return nil
	}
	s := string(data)
	if s == "" {
		return nil
	}
	s = strings.TrimSuffix(s, "\n")
	return strings.Split(s, "\n")
}

func containsExact(lines []string, target string) bool {
	for _, line := range lines {
		if line == target {
			return true
		}
	}
	return false
}

func writeLinesExact(path string, lines []string) error {
	content := ""
	if len(lines) > 0 {
		content = strings.Join(lines, "\n") + "\n"
	}
	return os.WriteFile(path, []byte(content), 0o644)
}

func runBookmarks(args []string) int {
	dir := sessionDir()
	if dir == "" {
		return 0
	}
	st, err := loadState(dir)
	if err != nil {
		return 1
	}
	exe := executablePath()
	action := ""
	if len(args) > 0 {
		action = args[0]
	}
	idx := ""
	if len(args) > 1 {
		idx = args[1]
	}
	file := st.Config.Bookmarks
	out := func(s string) { os.Stdout.WriteString(s) }
	writePromptText := func(text string) {
		writePromptFile(dir, text)
		// Keep a copy for the info line: reloading the bookmark list
		// overwrites the prompt file before the user sees the message.
		_ = os.WriteFile(filepath.Join(dir, "bookmark-status"), []byte(text), 0o600)
		_ = os.Remove(filepath.Join(dir, "bookmark-status-key"))
	}
	switch action {
	case "add":
		if st.Mode == "bookmarks" {
			return 0
		}
		root := st.Root
		if root == "" {
			root, _ = os.Getwd()
		}
		if !isDir(root) {
			return 0
		}
		_ = os.MkdirAll(filepath.Dir(file), 0o755)
		lines := readLinesExact(file)
		short := shortPath(root, st.Config)
		if fileExists(file) && containsExact(lines, root) {
			writePromptText("already bookmarked: " + short)
		} else {
			f, err := os.OpenFile(file, os.O_CREATE|os.O_WRONLY|os.O_APPEND, 0o644)
			if err == nil {
				info, _ := f.Stat()
				prefix := ""
				if info != nil && info.Size() > 0 {
					// If the file has no trailing newline, add one first.
					if data, rerr := os.ReadFile(file); rerr == nil && len(data) > 0 && data[len(data)-1] != '\n' {
						prefix = "\n"
					}
				}
				_, _ = f.WriteString(prefix + root + "\n")
				_ = f.Close()
			}
			writePromptText("bookmarked: " + short)
		}
	case "remove":
		target := ""
		if st.Mode == "bookmarks" {
			if idx != "" {
				n, _ := strconv.Atoi(strings.TrimSpace(idx))
				entries, _ := readEntries(dir)
				if e, ok := entryAt(entries, n); ok {
					target = e.Path
				}
			}
		} else {
			target = st.Root
			if target == "" {
				target, _ = os.Getwd()
			}
		}
		if target == "" {
			out(ignoreAction())
			return 0
		}
		short := shortPath(target, st.Config)
		lines := readLinesExact(file)
		if !fileExists(file) || !containsExact(lines, target) {
			writePromptText("not bookmarked: " + short)
		} else {
			var keep []string
			for _, line := range lines {
				if line != target {
					keep = append(keep, line)
				}
			}
			_ = writeLinesExact(file, keep)
			writePromptText("removed: " + short)
		}
		if st.Mode == "bookmarks" {
			out(bookmarksReloadAction(exe))
		} else {
			out("reload(" + actionQuote(exe) + " __reload render)\n")
		}
	case "toggle":
		if st.Mode == "bookmarks" {
			st.Mode = "files"
		} else {
			st.Mode = "bookmarks"
		}
		_ = saveState(dir, st)
		out(bookmarksReloadAction(exe))
	case "enter":
		if st.Mode != "bookmarks" {
			out("accept\n")
			return 0
		}
		if idx == "" {
			out(ignoreAction())
			return 0
		}
		n, _ := strconv.Atoi(strings.TrimSpace(idx))
		entries, _ := readEntries(dir)
		e, ok := entryAt(entries, n)
		if !ok || e.Path == "" {
			out(ignoreAction())
			return 0
		}
		root := e.Path
		if isDir(root) {
			root = physicalDir(root)
		}
		st.Root = root
		st.Roots = []string{root}
		st.Mode = "files"
		st.Prefix = ""
		st.CursorPending = false
		_ = saveState(dir, st)
		updatePromptFile(dir, st)
		out(bookmarksReloadAction(exe))
	case "escape":
		if st.Mode == "bookmarks" {
			st.Mode = "files"
			_ = saveState(dir, st)
			updatePromptFile(dir, st)
			out(bookmarksReloadAction(exe))
		} else {
			out("abort\n")
		}
	}
	return 0
}

func runHistory(dir string, args []string) int {
	action := ""
	if len(args) > 0 {
		action = args[0]
	}
	pickFile := filepath.Join(dir, "history-pick")
	switch action {
	case "pick":
		st, err := loadState(dir)
		if err != nil || len(st.DirHistory) == 0 {
			return 0
		}
		_ = os.Remove(pickFile)
		cmd := exec.Command("fzf", "--height=50%", "--layout=reverse", "--border", "--prompt=Dir> ", "--header=Visited directories", "--no-preview")
		cmd.Stdin = strings.NewReader(strings.Join(st.DirHistory, "\n") + "\n")
		cmd.Stderr = os.Stderr
		out, err := cmd.Output()
		if err != nil {
			return 0
		}
		chosen := strings.TrimSpace(string(out))
		if chosen != "" {
			_ = os.WriteFile(pickFile, []byte(chosen), 0o600)
		}
	case "check":
		data, err := os.ReadFile(pickFile)
		if err != nil {
			fmt.Println("ignore")
			return 0
		}
		_ = os.Remove(pickFile)
		chosen := strings.TrimSpace(string(data))
		if chosen == "" || !isDir(chosen) {
			fmt.Println("ignore")
			return 0
		}
		st, err := loadState(dir)
		if err != nil {
			fmt.Println("ignore")
			return 0
		}
		root := physicalDir(chosen)
		if root == "" {
			root = chosen
		}
		st.Root = root
		st.Roots = []string{root}
		st.Prefix = ""
		st.Mode = "files"
		st.CursorPending = false
		st.CursorTarget = ""
		_ = saveState(dir, st)
		updatePromptFile(dir, st)
		fmt.Print(bookmarksReloadAction(executablePath()))
	default:
		fmt.Println("ignore")
	}
	return 0
}

func runHook(name string, args []string) int {
	dir := sessionDir()
	switch name {
	case "__reload":
		return runReload(args)
	case "__preview":
		return runPreview(args)
	case "__info":
		return runInfo(args)
	case "__pick":
		return runPick(args)
	case "__bookmarks":
		return runBookmarks(args)
	case "__history":
		if dir == "" {
			return 0
		}
		return runHistory(dir, args)
	case "__zoom":
		if dir == "" {
			return 0
		}
		return runZoom(dir)
	case "__cursor":
		if dir == "" {
			return 0
		}
		action := ""
		if len(args) > 0 {
			action = args[0]
		}
		return runCursor(dir, action)
	case "__plugin":
		if dir == "" {
			return 0
		}
		return runPlugin(dir, args)
	case "__source":
		if dir == "" {
			return 0
		}
		return runSource(dir, args)
	case "__keys":
		if dir == "" {
			return 0
		}
		return runKeys(dir, args)
	case "__rg-prompt":
		if dir == "" {
			return 0
		}
		return runRGPrompt(dir)
	}
	return 2
}
