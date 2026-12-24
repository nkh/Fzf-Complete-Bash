package main

import (
	"os"
	"os/exec"
	"path/filepath"
	"strconv"
	"strings"
)

func entryAt(entries []Entry, idx int) (Entry, bool) {
	if e, ok := findEntry(entries, idx); ok {
		return e, true
	}
	if idx >= 1 && idx <= len(entries) {
		return entries[idx-1], true
	}
	return Entry{}, false
}

func runPreview(args []string) int {
	dir := sessionDir()
	if dir == "" {
		return 0
	}
	if st, err := loadState(dir); err == nil && st.Plugin == "rg" && st.Mode != "bookmarks" {
		rgPreview(dir, firstArg(args))
		return 0
	}
	idx, _ := strconv.Atoi(strings.TrimSpace(firstArg(args)))
	entries, _ := readEntries(dir)
	e, ok := entryAt(entries, idx)
	if !ok || e.Path == "" {
		return 0
	}
	st := stateOrConfig(dir)
	cfg := st.Config
	p := e.Path
	var cmdline string
	if isDir(p) {
		cmdline = cfg.PreviewDir
		if cmdline == "" {
			if _, err := exec.LookPath("tree"); err == nil {
				cmdline = `tree -L 2 -a -C -- "$1"`
			} else {
				cmdline = `ls -la -- "$1"`
			}
		}
	} else {
		binary := false
		if out, err := exec.Command("file", "--mime", p).Output(); err == nil {
			binary = strings.Contains(string(out), "charset=binary")
		}
		if binary {
			cmdline = cfg.PreviewBinary
			if cmdline == "" {
				cmdline = `file -- "$1"; stat -- "$1"`
			}
		} else {
			cmdline = cfg.PreviewFile
			if cmdline == "" {
				if _, err := exec.LookPath("bat"); err == nil {
					cmdline = `bat --style=plain --color=always --line-range=:200 -- "$1"`
				} else {
					cmdline = `head -n 200 -- "$1"`
				}
			}
		}
	}
	cmdline = strings.ReplaceAll(cmdline, "{}", "$1")
	cmd := exec.Command("bash", "-c", cmdline, "_", p)
	cmd.Stdout = os.Stdout
	cmd.Stderr = os.Stderr
	_ = cmd.Run()
	return 0
}

func firstArg(args []string) string {
	if len(args) == 0 {
		return ""
	}
	return args[0]
}

func runInfo(args []string) int {
	dir := sessionDir()
	if dir == "" {
		return 0
	}
	out := ""
	if data, err := os.ReadFile(filepath.Join(dir, "prompt")); err == nil {
		out = string(data)
	}
	viewPrompt := out
	if out != "" {
		out += "  "
	}
	pos := os.Getenv("FZF_POS")
	if pos == "" {
		pos = "?"
	}
	match := os.Getenv("FZF_MATCH_COUNT")
	if match == "" {
		match = "?"
	}
	total := os.Getenv("FZF_TOTAL_COUNT")
	if total == "" {
		total = "?"
	}
	out += pos + "/" + match + " (" + total + ")"

	pickedPath := filepath.Join(dir, "picked")
	pickedData, _ := os.ReadFile(pickedPath)
	if strings.TrimSpace(string(pickedData)) != "" {
		lines := nonemptyLines(string(pickedData))
		var sum int64
		for _, line := range lines {
			parts := strings.SplitN(line, "\t", 2)
			n, _ := strconv.ParseInt(strings.TrimSpace(parts[0]), 10, 64)
			sum += n
		}
		out += " · picked " + strconv.Itoa(len(lines)) + " · " + infoSize(sum)
	} else {
		sel := envIntDefault("FZF_SELECT_COUNT", 0)
		if sel > 0 {
			sz := "?"
			if !fileExists(filepath.Join(dir, "selall")) {
				entries, _ := readEntries(dir)
				selset := map[int]bool{}
				if data, err := os.ReadFile(filepath.Join(dir, "selset")); err == nil {
					for _, line := range nonemptyLines(string(data)) {
						if n, err := strconv.Atoi(strings.TrimSpace(line)); err == nil {
							selset[n] = true
						}
					}
				}
				var sum int64
				for _, e := range entries {
					if selset[e.Index] {
						sum += e.Size
					}
				}
				if sum > 0 {
					sz = infoSize(sum)
				}
			}
			out += " · sel " + strconv.Itoa(sel) + " · " + sz
		}
	}
	statusPath := filepath.Join(dir, "bookmark-status")
	keyPath := filepath.Join(dir, "bookmark-status-key")
	if data, err := os.ReadFile(statusPath); err == nil && strings.TrimSpace(string(data)) != "" {
		viewKey := pos + "|" + total + "|" + viewPrompt
		oldKey, _ := os.ReadFile(keyPath)
		if len(oldKey) > 0 && strings.TrimSpace(string(oldKey)) != viewKey {
			_ = os.Remove(statusPath)
			_ = os.Remove(keyPath)
		} else {
			out += "  " + strings.TrimSpace(string(data))
			_ = os.WriteFile(keyPath, []byte(viewKey), 0o600)
		}
	}
	plugin := "fs"
	if st, err := loadState(dir); err == nil && st.Plugin != "" {
		plugin = st.Plugin
	}
	if plugin != "rg" {
		out = plugin + ": " + out
	}
	os.Stdout.WriteString(out)
	return 0
}

func fileExists(p string) bool {
	_, err := os.Stat(p)
	return err == nil
}

func nonemptyLines(s string) []string {
	var out []string
	for _, line := range strings.Split(s, "\n") {
		if strings.TrimSpace(line) != "" {
			out = append(out, line)
		}
	}
	return out
}

func runPick(args []string) int {
	dir := sessionDir()
	if dir == "" || len(args) == 0 {
		return 0
	}
	st := stateOrConfig(dir)
	pickedPath := filepath.Join(dir, "picked")
	if !fileExists(pickedPath) {
		_ = os.WriteFile(pickedPath, nil, 0o600)
	}
	entries, _ := readEntries(dir)
	action := args[0]
	rest := args[1:]
	readPicked := func() []string {
		data, _ := os.ReadFile(pickedPath)
		return nonemptyLines(string(data))
	}
	writePicked := func(lines []string) {
		data := ""
		if len(lines) > 0 {
			data = strings.Join(lines, "\n") + "\n"
		}
		_ = os.WriteFile(pickedPath, []byte(data), 0o600)
	}
	switch action {
	case "toggle":
		if st.Mode == "bookmarks" {
			return 0
		}
		idx, _ := strconv.Atoi(strings.TrimSpace(firstArg(rest)))
		e, ok := findEntry(entries, idx)
		if !ok || e.Path == "" {
			return 0
		}
		lines := readPicked()
		found := false
		var keep []string
		for _, line := range lines {
			parts := strings.SplitN(line, "\t", 2)
			if len(parts) == 2 && parts[1] == e.Path {
				found = true
				continue
			}
			keep = append(keep, line)
		}
		if !found {
			keep = append(keep, strconv.FormatInt(e.Size, 10)+"\t"+e.Path)
		}
		writePicked(keep)
	case "all":
		indices := rest
		if len(indices) == 1 && strings.TrimSpace(indices[0]) == "{+4}" {
			indices = nil
			for _, e := range entries {
				indices = append(indices, strconv.Itoa(e.Index))
			}
		} else if len(indices) == 1 && strings.Contains(indices[0], " ") {
			indices = strings.Fields(indices[0])
		}
		lines := readPicked()
		present := map[string]bool{}
		for _, line := range lines {
			parts := strings.SplitN(line, "\t", 2)
			if len(parts) == 2 {
				present[parts[1]] = true
			}
		}
		for _, a := range indices {
			idx, err := strconv.Atoi(strings.TrimSpace(a))
			if err != nil {
				continue
			}
			e, ok := findEntry(entries, idx)
			if !ok || e.Path == "" || present[e.Path] {
				continue
			}
			lines = append(lines, strconv.FormatInt(e.Size, 10)+"\t"+e.Path)
			present[e.Path] = true
		}
		writePicked(lines)
	case "clear":
		writePicked(nil)
	}
	return 0
}
