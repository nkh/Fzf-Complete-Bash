package main

import (
	"bytes"
	"fmt"
	"os"
	"os/exec"
	"path/filepath"
	"strings"
	"time"
)

func displayName(e Entry, root string, full bool) string {
	return displayNameRoots(e, []string{root}, full)
}

func displayNameRoots(e Entry, roots []string, full bool) string {
	var name string
	if full {
		name = e.Path
	} else if rel, ok := relUnder(e.Path, roots); ok {
		name = rel
	} else if e.Path == "/" {
		name = "."
	} else {
		name = e.Path
		if i := strings.LastIndex(name, "/"); i >= 0 {
			name = name[i+1:]
		}
	}
	if e.Kind == "d" && !strings.HasSuffix(name, "/") && name != "." {
		name += "/"
	}
	return name
}

func filterKind(entries []Entry, kind string) []Entry {
	switch kind {
	case "dirs":
		var out []Entry
		for _, e := range entries {
			if e.Kind == "d" {
				out = append(out, e)
			}
		}
		return out
	case "files":
		var out []Entry
		for _, e := range entries {
			if e.Kind != "d" {
				out = append(out, e)
			}
		}
		return out
	default:
		return entries
	}
}

// renderEntries formats 5-field entries into fzf display rows
// (age, size, name, index), optionally with lscolors colors.
func renderEntries(entries []Entry, cfg Config, root, kind string, full bool) string {
	return renderEntriesForRoots(entries, cfg, []string{root}, kind, full, cfg.Plugin, cfg.GitShowStatus)
}

func renderEntriesForRoots(entries []Entry, cfg Config, roots []string, kind string, full bool, plugin string, showStatus bool) string {
	entries = filterKind(entries, kind)
	now := time.Now().Unix()
	type row struct {
		age, size, name string
		index           int
	}
	rows := make([]row, 0, len(entries))
	names := make([]string, 0, len(entries))
	for _, e := range entries {
		name := displayNameRoots(e, roots, full)
		if showStatus && e.Status != "" {
			name = e.Status + " " + name
		}
		rows = append(rows, row{
			age:   ageString(e.Mtime, now),
			size:  sizeColumn(e.Size),
			name:  name,
			index: e.Index,
		})
		names = append(names, name)
	}
	colored := names
	if cfg.Color && len(rows) > 0 {
		if lp, err := exec.LookPath("lscolors"); err == nil {
			cmd := exec.Command(lp)
			cmd.Stdin = strings.NewReader(strings.Join(names, "\n") + "\n")
			if !full && len(roots) > 0 && isDir(roots[0]) {
				cmd.Dir = roots[0]
			}
			var out bytes.Buffer
			cmd.Stdout = &out
			cmd.Stderr = nil
			if err := cmd.Run(); err == nil {
				lines := strings.Split(strings.TrimSuffix(out.String(), "\n"), "\n")
				if len(lines) == len(names) {
					colored = lines
				}
			}
		}
	}
	var b strings.Builder
	for i, r := range rows {
		fmt.Fprintf(&b, "%s\t%s\t%s\t%d\n", r.age, r.size, colored[i], r.index)
	}
	return b.String()
}

func renderCurrent(st *State, dir string) (string, error) {
	entries, err := readEntries(dir)
	if err != nil {
		entries = []Entry{}
	}
	if st.Mode == "bookmarks" {
		return renderEntries(entries, st.Config, "/", "all", true), nil
	}
	full := st.Config.ShowFullPath && st.Plugin != "git"
	showStatus := st.Plugin == "git" && st.Config.GitShowStatus
	return renderEntriesForRoots(entries, st.Config, effectiveRoots(st), st.Kind, full, st.Plugin, showStatus), nil
}

func scanAndRender(st *State, dir string) (string, error) {
	if st.Mode != "bookmarks" && st.Plugin == "rg" && st.ActiveSource == "" {
		if err := writeEntries(dir, nil); err != nil {
			return "", err
		}
		rows, err := scanAndRenderRG(st, dir)
		if err != nil {
			return "", err
		}
		_ = saveState(dir, st)
		return rows, nil
	}
	entries, err := scanEntries(st)
	if err != nil {
		return "", err
	}
	if err := writeEntries(dir, entries); err != nil {
		return "", err
	}
	_ = saveState(dir, st)
	if st.Mode == "bookmarks" {
		writePrompt(dir, "bookmarks")
		return renderEntries(entries, st.Config, "/", "all", true), nil
	}
	if st.Plugin != "rg" {
		updatePromptFile(dir, st)
	}
	full := st.Config.ShowFullPath && st.Plugin != "git"
	showStatus := st.Plugin == "git" && st.Config.GitShowStatus
	return renderEntriesForRoots(entries, st.Config, effectiveRoots(st), st.Kind, full, st.Plugin, showStatus), nil
}

func promptForRoot(root string, cfg Config) string {
	return shortPath(root, cfg)
}

func statePrompt(st *State) string {
	if !st.Config.ShowTitle {
		return ""
	}
	title := promptForRoot(st.Root, st.Config)
	if st.ActiveSource != "" {
		title = st.ActiveSource + "> " + title
	}
	if st.Status != "" {
		title = st.Status + "  " + title
	}
	return title
}

func updatePromptFile(dir string, st *State) {
	if st.Mode == "bookmarks" {
		writePrompt(dir, "bookmarks")
		return
	}
	writePrompt(dir, statePrompt(st))
}

func bookmarksReloadAction(exe string) string {
	return "reload(" + actionQuote(exe) + " __reload list)+clear-query+first\n"
}

func writePromptFile(dir, text string) {
	_ = os.WriteFile(filepath.Join(dir, "prompt"), []byte(text), 0o600)
}
