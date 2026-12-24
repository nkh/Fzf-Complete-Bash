package main

import (
	"bytes"
	"fmt"
	"io"
	"os"
	"os/exec"
	"path/filepath"
	"regexp"
	"sort"
	"strconv"
	"strings"
	"time"
)

type pruneRule struct {
	pattern string
	isPath  bool
	neg     bool
}

func (r pruneRule) matches(abs, rel, name string) bool {
	if r.isPath {
		return globMatch(r.pattern, abs) || globMatch(r.pattern, rel)
	}
	return globMatch(r.pattern, name)
}

// globMatch implements find-like fnmatch where '*' also matches '/'.
func globMatch(pattern, name string) bool {
	re, err := globToRegexp(pattern)
	if err != nil {
		return pattern == name
	}
	return re.MatchString(name)
}

func globToRegexp(pattern string) (*regexp.Regexp, error) {
	var b strings.Builder
	b.WriteString("^")
	rs := []rune(pattern)
	for i := 0; i < len(rs); i++ {
		switch rs[i] {
		case '*':
			b.WriteString(".*")
		case '?':
			b.WriteString(".")
		case '[':
			j := i + 1
			if j < len(rs) && (rs[j] == '!' || rs[j] == '^') {
				j++
			}
			if j < len(rs) && rs[j] == ']' {
				j++
			}
			for j < len(rs) && rs[j] != ']' {
				j++
			}
			if j >= len(rs) {
				b.WriteString(`\[`)
			} else {
				class := string(rs[i+1 : j])
				if strings.HasPrefix(class, "!") {
					class = "^" + class[1:]
				}
				b.WriteString("[" + class + "]")
				i = j
			}
		default:
			b.WriteString(regexp.QuoteMeta(string(rs[i])))
		}
	}
	b.WriteString("$")
	return regexp.Compile(b.String())
}

// --- .gitignore support ---

type ignoreRule struct {
	re       *regexp.Regexp
	neg      bool
	dirOnly  bool
	baseOnly bool // pattern has no slash: match the base name at any depth
}

type ignoreLayer struct {
	dir   string
	rules []ignoreRule
}

// gitignorePatternRegexp turns a gitignore-style pattern into a regexp.
// '*' and '?' do not match '/'; '**' matches across directories.
func gitignorePatternRegexp(pattern string) (*regexp.Regexp, error) {
	var b strings.Builder
	b.WriteString("^")
	rs := []rune(pattern)
	for i := 0; i < len(rs); i++ {
		switch rs[i] {
		case '*':
			if i+1 < len(rs) && rs[i+1] == '*' {
				j := i + 2
				if j < len(rs) && rs[j] == '/' {
					b.WriteString("(?:.*/)?")
					i = j
				} else {
					b.WriteString(".*")
					i++
				}
			} else {
				b.WriteString("[^/]*")
			}
		case '?':
			b.WriteString("[^/]")
		case '[':
			j := i + 1
			if j < len(rs) && (rs[j] == '!' || rs[j] == '^') {
				j++
			}
			if j < len(rs) && rs[j] == ']' {
				j++
			}
			for j < len(rs) && rs[j] != ']' {
				j++
			}
			if j >= len(rs) {
				b.WriteString(`\[`)
			} else {
				class := string(rs[i+1 : j])
				if strings.HasPrefix(class, "!") {
					class = "^" + class[1:]
				}
				b.WriteString("[" + class + "]")
				i = j
			}
		default:
			b.WriteString(regexp.QuoteMeta(string(rs[i])))
		}
	}
	b.WriteString("$")
	return regexp.Compile(b.String())
}

func parseGitignoreFile(dir string) []ignoreRule {
	data, err := os.ReadFile(filepath.Join(dir, ".gitignore"))
	if err != nil {
		return nil
	}
	var rules []ignoreRule
	for _, raw := range strings.Split(string(data), "\n") {
		line := strings.TrimRight(raw, "\r")
		line = strings.TrimSpace(line)
		if line == "" || strings.HasPrefix(line, "#") {
			continue
		}
		if strings.HasPrefix(line, `\#`) || strings.HasPrefix(line, `\!`) {
			line = line[1:]
		}
		neg := false
		if strings.HasPrefix(line, "!") {
			neg = true
			line = line[1:]
		}
		dirOnly := strings.HasSuffix(line, "/")
		line = strings.TrimSuffix(line, "/")
		if line == "" {
			continue
		}
		anchored := strings.Contains(line, "/")
		line = strings.TrimPrefix(line, "/")
		if line == "" {
			continue
		}
		re, err := gitignorePatternRegexp(line)
		if err != nil {
			continue
		}
		rules = append(rules, ignoreRule{
			re:       re,
			neg:      neg,
			dirOnly:  dirOnly,
			baseOnly: !anchored,
		})
	}
	return rules
}

// gitignored reports whether abs is ignored by the .gitignore layers that
// apply to it. Later layers and later rules win, like git.
func gitignored(layers []ignoreLayer, abs, name string, isDir bool) bool {
	ignored := false
	for _, layer := range layers {
		if len(layer.rules) == 0 {
			continue
		}
		rel, err := filepath.Rel(layer.dir, abs)
		if err != nil || rel == ".." || strings.HasPrefix(rel, ".."+string(filepath.Separator)) {
			continue
		}
		relSlash := filepath.ToSlash(rel)
		for _, r := range layer.rules {
			if r.dirOnly && !isDir {
				continue
			}
			target := name
			if !r.baseOnly {
				target = relSlash
			}
			if r.re.MatchString(target) {
				ignored = !r.neg
			}
		}
	}
	return ignored
}

func scanEntryRules(st *State) []pruneRule {
	cfg := st.Config
	var positives []pruneRule

	if !st.Hidden && !strings.HasPrefix(st.Prefix, ".") {
		positives = append(positives, pruneRule{pattern: ".*"})
	}
	if cfg.IgnoreJunk {
		for _, pat := range splitFields(cfg.Junk) {
			positives = append(positives, pruneRule{pattern: pat})
		}
	}
	addPatterns := func(patterns []string) {
		for _, pat := range patterns {
			if pat == "" {
				continue
			}
			if strings.Contains(pat, "/") {
				positives = append(positives, pruneRule{pattern: pat, isPath: true})
			} else {
				positives = append(positives, pruneRule{pattern: pat})
			}
		}
	}
	if cfg.Exclude != "" {
		addPatterns(splitFields(cfg.Exclude))
	}
	sets := st.Sets
	if sets == nil {
		sets = splitFields(cfg.FilterSetsActive)
	}
	for _, setName := range sets {
		if patterns, ok := cfg.FilterSets[setName]; ok {
			addPatterns(patterns)
		}
	}
	return positives
}

func runShell(command string, stdin string, discardErr bool) ([]byte, error) {
	cmd := exec.Command("bash", "-c", command)
	if stdin != "" {
		cmd.Stdin = strings.NewReader(stdin)
	}
	var out bytes.Buffer
	cmd.Stdout = &out
	if discardErr {
		cmd.Stderr = io.Discard
	} else {
		cmd.Stderr = os.Stderr
	}
	err := cmd.Run()
	return out.Bytes(), err
}

func parseSourceOutput(data []byte) []Entry {
	var entries []Entry
	for _, line := range strings.Split(strings.ReplaceAll(string(data), "\r\n", "\n"), "\n") {
		if line == "" {
			continue
		}
		parts := strings.Split(line, "\t")
		if len(parts) < 4 {
			continue
		}
		mt := parseLeadingInt(parts[0])
		size := parseLeadingInt(parts[1])
		entries = append(entries, Entry{
			Mtime: mt,
			Size:  size,
			Kind:  parts[2],
			Path:  parts[3],
		})
	}
	return entries
}

func parseLeadingInt(s string) int64 {
	s = strings.TrimSpace(s)
	if n, err := strconv.ParseInt(s, 10, 64); err == nil {
		return n
	}
	if f, err := strconv.ParseFloat(s, 64); err == nil {
		return int64(f)
	}
	return 0
}

func scanEntries(st *State) ([]Entry, error) {
	if st.Mode == "bookmarks" {
		return scanBookmarks(st)
	}
	st.Status = ""
	cfg := st.Config
	if st.Plugin == "rg" {
		// The rg plugin keeps its own record file; see rg.go.
		return nil, nil
	}
	var entries []Entry
	plugin := st.Plugin
	if plugin == "" {
		plugin = "fs"
	}
	switch {
	case st.ActiveSource != "":
		var err error
		entries, err = scanNamedSource(st)
		if err != nil {
			st.Status = "source failed: " + st.ActiveSource
			st.ActiveSource = ""
			entries, err = scanDefaultEntries(st)
			if err != nil {
				return nil, err
			}
		}
	case plugin == "git":
		seen := map[string]bool{}
		for _, root := range effectiveRoots(st) {
			for _, e := range scanGit(st, root) {
				if seen[e.Path] {
					continue
				}
				seen[e.Path] = true
				entries = append(entries, e)
			}
		}
		entries = applyFilterPipeline(entries, cfg)
	default:
		var err error
		entries, err = scanDefaultEntries(st)
		if err != nil {
			return nil, err
		}
	}
	sortEntriesMode(entries, cfg.DirsFirst, cfg.SortMode)
	for i := range entries {
		entries[i].Index = i + 1
	}
	return entries, nil
}

func scanDefaultEntries(st *State) ([]Entry, error) {
	cfg := st.Config
	if cfg.Source != "" {
		out, _ := runShell(cfg.Source, "", true)
		return parseSourceOutput(out), nil
	}
	entries := nativeScan(st)
	entries = applyFilterPipeline(entries, cfg)
	return entries, nil
}

func applyFilterPipeline(entries []Entry, cfg Config) []Entry {
	if cfg.Filter == "" || len(entries) == 0 {
		return entries
	}
	var paths strings.Builder
	for _, e := range entries {
		paths.WriteString(e.Path)
		paths.WriteByte('\n')
	}
	out, _ := runShell(cfg.Filter, paths.String(), true)
	ok := map[string]bool{}
	for _, line := range strings.Split(string(out), "\n") {
		if line != "" {
			ok[line] = true
		}
	}
	filtered := entries[:0]
	for _, e := range entries {
		if ok[e.Path] {
			filtered = append(filtered, e)
		}
	}
	return filtered
}

func scanNamedSource(st *State) ([]Entry, error) {
	cmd := st.Config.Sources[st.ActiveSource]
	if cmd == "" {
		return nil, fmt.Errorf("source not defined: %s", st.ActiveSource)
	}
	out, err := runShell(cmd, "", false)
	if err != nil {
		return nil, err
	}
	entries := parseNamedSourceOutput(out)
	return applyFilterPipeline(entries, st.Config), nil
}

// parseNamedSourceOutput reads either the classic 4-field source records or
// the plugins 3-field records: display<TAB>path<TAB>"mtime size kind".
func parseNamedSourceOutput(data []byte) []Entry {
	var entries []Entry
	for _, line := range strings.Split(strings.ReplaceAll(string(data), "\r\n", "\n"), "\n") {
		if line == "" {
			continue
		}
		parts := strings.Split(line, "\t")
		if len(parts) >= 4 {
			if _, err := strconv.ParseInt(strings.TrimSpace(parts[0]), 10, 64); err == nil && len(parts[2]) <= 1 {
				entries = append(entries, Entry{
					Mtime: parseLeadingInt(parts[0]),
					Size:  parseLeadingInt(parts[1]),
					Kind:  parts[2],
					Path:  parts[3],
				})
				continue
			}
		}
		if len(parts) >= 3 && parts[1] != "" {
			meta := strings.Fields(parts[2])
			e := Entry{Path: parts[1], Kind: "f"}
			if len(meta) > 0 {
				e.Mtime = parseLeadingInt(meta[0])
			}
			if len(meta) > 1 {
				e.Size = parseLeadingInt(meta[1])
			}
			if len(meta) > 2 {
				e.Kind = meta[2]
			}
			entries = append(entries, e)
		}
	}
	return entries
}

func sortEntries(entries []Entry, dirsFirst bool) {
	sortEntriesMode(entries, dirsFirst, "mtime")
}

func sortEntriesMode(entries []Entry, dirsFirst bool, mode string) {
	sort.SliceStable(entries, func(i, j int) bool {
		a, b := entries[i], entries[j]
		if mode == "alpha" {
			if dirsFirst && (a.Kind == "d") != (b.Kind == "d") {
				return a.Kind == "d"
			}
			an, bn := filepath.Base(a.Path), filepath.Base(b.Path)
			if an != bn {
				return an < bn
			}
			return a.Path < b.Path
		}
		if dirsFirst && a.Kind != b.Kind {
			return a.Kind < b.Kind
		}
		if a.Mtime != b.Mtime {
			return a.Mtime > b.Mtime
		}
		if a.Path != b.Path {
			return a.Path < b.Path
		}
		return false
	})
}

func nativeScan(st *State) []Entry {
	cfg := st.Config
	generic := scanEntryRules(st)
	allowed := func(kind string) bool {
		return strings.Contains(cfg.FindType, kind)
	}
	prefixPat := ""
	if st.Prefix != "" {
		prefixPat = st.Prefix + "*"
	}
	var out []Entry
	seen := map[string]bool{}
	roots := effectiveRoots(st)
	if len(roots) == 0 {
		return out
	}

	var walk func(root, dir string, depth int, layers []ignoreLayer)
	walk = func(root, dir string, depth int, layers []ignoreLayer) {
		if st.Gitignore {
			if rules := parseGitignoreFile(dir); len(rules) > 0 {
				next := make([]ignoreLayer, len(layers), len(layers)+1)
				copy(next, layers)
				next = append(next, ignoreLayer{dir: dir, rules: rules})
				layers = next
			}
		}
		items, err := os.ReadDir(dir)
		if err != nil {
			return
		}
		for _, item := range items {
			name := item.Name()
			abs := filepath.Join(dir, name)
			rel := strings.TrimPrefix(abs, strings.TrimSuffix(root, "/")+"/")
			if root == "/" {
				rel = strings.TrimPrefix(abs, "/")
			}
			info, err := item.Info()
			if err != nil {
				continue
			}
			kind := "f"
			mode := info.Mode()
			switch {
			case mode.IsDir():
				kind = "d"
			case mode&os.ModeSymlink != 0:
				kind = "l"
			case mode.IsRegular():
				kind = "f"
			case mode&os.ModeNamedPipe != 0:
				kind = "p"
			case mode&os.ModeSocket != 0:
				kind = "s"
			case mode&os.ModeCharDevice != 0:
				kind = "c"
			case mode&os.ModeDevice != 0:
				kind = "b"
			}
			pruned := false
			for _, r := range generic {
				if r.matches(abs, rel, name) {
					pruned = true
					break
				}
			}
			if !pruned && st.Gitignore && gitignored(layers, abs, name, kind == "d") {
				pruned = true
			}
			if !pruned && depth <= st.Depth {
				if allowed(kind) && (prefixPat == "" || matchName(prefixPat, name)) && !seen[abs] {
					seen[abs] = true
					out = append(out, Entry{
						Mtime: info.ModTime().Unix(),
						Size:  info.Size(),
						Kind:  kind,
						Path:  abs,
					})
				}
			}
			if kind == "d" && !pruned && depth < st.Depth {
				walk(root, abs, depth+1, layers)
			}
		}
	}

	for _, root := range roots {
		if root == "" {
			continue
		}
		if info, err := os.Stat(root); err != nil || !info.IsDir() {
			continue
		}
		walk(root, root, 1, nil)
	}
	return out
}

func scanBookmarks(st *State) ([]Entry, error) {
	now := time.Now().Unix()
	var entries []Entry
	file := st.Config.Bookmarks
	data, err := os.ReadFile(file)
	if err == nil {
		idx := 0
		for _, line := range strings.Split(string(data), "\n") {
			if strings.TrimSpace(line) == "" {
				continue
			}
			idx++
			entries = append(entries, Entry{
				Mtime: now,
				Size:  0,
				Kind:  "d",
				Path:  line,
				Index: idx,
			})
		}
	}
	return entries, nil
}

func writeEntries(dir string, entries []Entry) error {
	return os.WriteFile(filepath.Join(dir, "entries"), []byte(formatEntries(entries)), 0o600)
}
