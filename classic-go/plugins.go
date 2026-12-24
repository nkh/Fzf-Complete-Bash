package main

import (
	"bytes"
	"os"
	"os/exec"
	"path/filepath"
	"strings"
)

// builtinPlugins lists the plugin names compiled into the binary.
var builtinPlugins = []string{"fs", "git", "rg"}

func isBuiltinPlugin(name string) bool {
	for _, p := range builtinPlugins {
		if p == name {
			return true
		}
	}
	return false
}

func kindOfMode(mode os.FileMode) string {
	switch {
	case mode.IsDir():
		return "d"
	case mode&os.ModeSymlink != 0:
		return "l"
	case mode.IsRegular():
		return "f"
	case mode&os.ModeNamedPipe != 0:
		return "p"
	case mode&os.ModeSocket != 0:
		return "s"
	case mode&os.ModeCharDevice != 0:
		return "c"
	case mode&os.ModeDevice != 0:
		return "b"
	}
	return "f"
}

func prefixPattern(prefix string) string {
	switch {
	case prefix == "":
		return "*"
	case strings.ContainsAny(prefix, "*?["):
		return prefix
	default:
		return prefix + "*"
	}
}

func prefixMatches(prefix, name string) bool {
	if prefix == "" {
		return true
	}
	if strings.ContainsAny(prefix, "*?[") {
		return matchName(prefix, name)
	}
	return strings.HasPrefix(name, prefix)
}

func hiddenComponent(rel string) bool {
	for _, part := range strings.Split(rel, "/") {
		if strings.HasPrefix(part, ".") {
			return true
		}
	}
	return false
}

func gitOutput(dir string, args ...string) ([]byte, error) {
	full := append([]string{"-C", dir}, args...)
	cmd := exec.Command("git", full...)
	var out bytes.Buffer
	cmd.Stdout = &out
	cmd.Stderr = nil
	err := cmd.Run()
	return out.Bytes(), err
}

func gitStatusMap(root, repo string, includeIgnored bool) map[string]string {
	args := []string{"status", "--porcelain", "-z", "--untracked-files=all"}
	if includeIgnored {
		args = append(args, "--ignored")
	}
	out, err := gitOutput(root, args...)
	if err != nil {
		return map[string]string{}
	}
	status := map[string]string{}
	parts := bytes.Split(out, []byte{0})
	for i := 0; i < len(parts); i++ {
		rec := string(parts[i])
		if len(rec) < 4 {
			continue
		}
		xy := rec[:2]
		rel := rec[3:]
		if strings.ContainsAny(xy, "RC") {
			i++ // skip the original path of a rename or copy
		}
		abs := rel
		if !filepath.IsAbs(abs) {
			abs = filepath.Join(repo, rel)
		}
		abs = filepath.Clean(abs)
		status[abs] = xy
	}
	return status
}

func gitDirStatus(status map[string]string, dir string) string {
	prefix := strings.TrimSuffix(dir, "/") + "/"
	untracked := false
	ignored := false
	var tracked string
	for p, xy := range status {
		if !strings.HasPrefix(p, prefix) {
			continue
		}
		switch xy {
		case "??":
			untracked = true
		case "!!":
			ignored = true
		default:
			if tracked == "" {
				tracked = xy
			}
		}
	}
	switch {
	case tracked != "":
		return tracked
	case untracked:
		return "??"
	case ignored:
		return "!!"
	default:
		return "  "
	}
}

// scanGit implements the built-in git plugin: tracked and untracked files and
// the directories that contain them, with an optional two-character status
// column.
func scanGit(st *State, scanRoot string) []Entry {
	cfg := st.Config
	if scanRoot == "" {
		return nil
	}
	top, err := gitOutput(scanRoot, "rev-parse", "--show-toplevel")
	if err != nil {
		return nil
	}
	repo := strings.TrimSpace(string(top))
	if repo == "" {
		return nil
	}
	root := filepath.Clean(scanRoot)
	args := []string{"ls-files", "-z", "--cached"}
	if st.GitUntracked {
		args = append(args, "--others")
		if st.Gitignore {
			args = append(args, "--exclude-standard")
		}
	}
	out, err := gitOutput(scanRoot, args...)
	if err != nil {
		return nil
	}
	status := gitStatusMap(scanRoot, repo, !st.Gitignore)
	if !st.GitUntracked {
		for p, xy := range status {
			if xy == "??" || xy == "!!" {
				delete(status, p)
			}
		}
	}
	entriesByPath := map[string]Entry{}
	addParents := func(abs string) {
		dir := filepath.Dir(abs)
		for {
			if dir == root || !strings.HasPrefix(dir, strings.TrimSuffix(root, "/")+"/") {
				break
			}
			rel, _ := filepath.Rel(root, dir)
			parts := strings.Split(rel, "/")
			if len(parts) > st.Depth {
				dir = filepath.Dir(dir)
				continue
			}
			hidden := !st.Hidden && !strings.HasPrefix(st.Prefix, ".") && hiddenComponent(rel)
			if !hidden && prefixMatches(st.Prefix, parts[len(parts)-1]) {
				if _, ok := entriesByPath[dir]; !ok {
					if info, err := os.Lstat(dir); err == nil {
						entriesByPath[dir] = Entry{
							Mtime: info.ModTime().Unix(),
							Size:  info.Size(),
							Kind:  "d",
							Path:  dir,
						}
					}
				}
			}
			dir = filepath.Dir(dir)
		}
	}
	for _, raw := range bytes.Split(out, []byte{0}) {
		relGit := string(raw)
		if relGit == "" {
			continue
		}
		abs := relGit
		if !filepath.IsAbs(abs) {
			abs = filepath.Join(repo, relGit)
		}
		abs = filepath.Clean(abs)
		rel, err := filepath.Rel(root, abs)
		if err != nil || rel == "." || strings.HasPrefix(rel, "..") {
			continue
		}
		addParents(abs)
		parts := strings.Split(rel, "/")
		if len(parts) > st.Depth {
			continue
		}
		if !st.Hidden && !strings.HasPrefix(st.Prefix, ".") && hiddenComponent(rel) {
			continue
		}
		if !prefixMatches(st.Prefix, parts[len(parts)-1]) {
			continue
		}
		info, err := os.Lstat(abs)
		if err != nil {
			continue
		}
		kind := kindOfMode(info.Mode())
		xy := status[abs]
		if !cfg.GitShowStatus {
			xy = ""
		}
		if cfg.GitShowStatus && !cfg.GitShowClean && kind != "d" && (xy == "" || xy == "  ") {
			continue
		}
		e := Entry{
			Mtime:  info.ModTime().Unix(),
			Size:   info.Size(),
			Kind:   kind,
			Path:   abs,
			Status: xy,
		}
		entriesByPath[abs] = e
	}
	// Directories get the aggregated status of the files inside them.
	for p, e := range entriesByPath {
		if e.Kind == "d" && cfg.GitShowStatus {
			e.Status = gitDirStatus(status, p)
			entriesByPath[p] = e
		}
	}
	entries := make([]Entry, 0, len(entriesByPath))
	for _, e := range entriesByPath {
		entries = append(entries, e)
	}
	return entries
}

// parseRGRecords is implemented in rg.go.
