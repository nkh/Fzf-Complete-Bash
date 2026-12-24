package main

import (
	"bytes"
	"encoding/json"
	"fmt"
	"os"
	"os/exec"
	"path/filepath"
	"regexp"
	"strconv"
	"strings"
)

// RGEntry is one ripgrep match for the built-in rg plugin.
type RGEntry struct {
	Index    int    `json:"index"`
	Path     string `json:"path"`
	Line     int    `json:"line"`
	Col      int    `json:"col"`
	Text     string `json:"text"`
	Location string `json:"location"`
}

func rgFile(dir string) string {
	return filepath.Join(dir, "rg.json")
}

func writeRGEntries(dir string, entries []RGEntry) error {
	data, err := json.Marshal(entries)
	if err != nil {
		return err
	}
	return os.WriteFile(rgFile(dir), data, 0o600)
}

func readRGEntries(dir string) []RGEntry {
	data, err := os.ReadFile(rgFile(dir))
	if err != nil {
		return nil
	}
	var entries []RGEntry
	if json.Unmarshal(data, &entries) != nil {
		return nil
	}
	return entries
}

func rgColorOn(cfg Config) bool {
	if os.Getenv("FCB_FORCE_COLOR") == "1" {
		return true
	}
	if os.Getenv("NO_COLOR") != "" {
		return false
	}
	if os.Getenv("TERM") == "dumb" {
		return false
	}
	return cfg.RgColor && cfg.Color
}

var ansiRe = regexp.MustCompile(`\x1b\[[0-9;]*[A-Za-z]`)

func stripANSI(s string) string {
	if !strings.Contains(s, "\x1b[") {
		return s
	}
	return ansiRe.ReplaceAllString(s, "")
}

func rgRoots(st *State, cfg Config) []string {
	var roots []string
	for _, r := range effectiveRoots(st) {
		if r == "" {
			continue
		}
		abs := r
		if !filepath.IsAbs(abs) {
			if a, err := filepath.Abs(abs); err == nil {
				abs = a
			}
		}
		abs = filepath.Clean(abs)
		roots = append(roots, abs)
	}
	cwd, _ := os.Getwd()
	defaultRoot := physicalDirOrRaw(cwd)
	if cfg.RgPath != "" && len(roots) == 1 && roots[0] == defaultRoot {
		p := cfg.RgPath
		if !filepath.IsAbs(p) {
			p = filepath.Join(cwd, p)
		}
		roots = []string{filepath.Clean(p)}
	}
	if len(roots) == 0 {
		roots = []string{defaultRoot}
	}
	return roots
}

func runRGSource(st *State) ([]RGEntry, error) {
	st.Status = ""
	cfg := st.Config
	rgBin := cfg.RgBin
	if rgBin == "" {
		rgBin = "rg"
	}
	if _, err := exec.LookPath(rgBin); err != nil {
		st.Status = "rg not found"
		return nil, nil
	}
	roots := rgRoots(st, cfg)
	for _, r := range roots {
		if !isDir(r) {
			st.Status = "not a directory: " + r
			return nil, nil
		}
	}
	pattern := cfg.RgPattern
	if st.RgQuery != "" {
		pattern = st.RgQuery
	}
	args := []string{"--null", "--no-heading", "--line-number", "--column", "--with-filename", "--no-messages"}
	if rgColorOn(cfg) {
		args = append(args, "--color=always")
	} else {
		args = append(args, "--color=never")
	}
	switch cfg.RgCase {
	case "sensitive":
		args = append(args, "-s")
	case "insensitive":
		args = append(args, "-i")
	default:
		args = append(args, "-S")
	}
	if cfg.RgFixed {
		args = append(args, "-F")
	}
	if cfg.RgWord {
		args = append(args, "-w")
	}
	if cfg.RgHidden {
		args = append(args, "--hidden")
	}
	if cfg.RgNoIgnore || !st.Gitignore {
		args = append(args, "--no-ignore")
	}
	if cfg.RgFollow {
		args = append(args, "-L")
	}
	if cfg.RgMultiline {
		args = append(args, "-U")
	}
	for _, g := range strings.Fields(cfg.RgGlob) {
		args = append(args, "-g", g)
	}
	if cfg.RgType != "" {
		args = append(args, "-t", cfg.RgType)
	}
	if cfg.RgMaxCols > 0 {
		args = append(args, "--max-columns="+strconv.Itoa(cfg.RgMaxCols), "--max-columns-preview")
	}
	if cfg.RgMaxLines > 0 {
		args = append(args, "-m", strconv.Itoa(cfg.RgMaxLines))
	}
	if cfg.RgExtraArgs != "" {
		args = append(args, strings.Fields(cfg.RgExtraArgs)...)
	}
	args = append(args, "-e", pattern, "--")
	args = append(args, roots...)
	cmd := exec.Command(rgBin, args...)
	var out, errb bytes.Buffer
	cmd.Stdout = &out
	cmd.Stderr = &errb
	err := cmd.Run()
	if err != nil {
		if ee, ok := err.(*exec.ExitError); ok && ee.ExitCode() == 1 {
			return nil, nil // no matches
		}
		st.Status = "rg failed"
		return nil, nil
	}
	cwd, _ := os.Getwd()
	var entries []RGEntry
	seen := map[string]bool{}
	seenFiles := map[string]bool{}
	for _, raw := range strings.Split(string(out.Bytes()), "\n") {
		if raw == "" {
			continue
		}
		raw = stripANSI(raw)
		nul := strings.IndexByte(raw, 0)
		if nul < 0 {
			continue
		}
		path := raw[:nul]
		rest := raw[nul+1:]
		parts := strings.SplitN(rest, ":", 3)
		if len(parts) < 3 {
			continue
		}
		line, _ := strconv.Atoi(parts[0])
		col, _ := strconv.Atoi(parts[1])
		text := parts[2]
		if path == "" || line == 0 {
			continue
		}
		abs := path
		if !filepath.IsAbs(abs) {
			abs = filepath.Join(cwd, abs)
		}
		abs = filepath.Clean(abs)
		key := abs + "\t" + strconv.Itoa(line) + "\t" + strconv.Itoa(col)
		if cfg.RgDedupe && seen[key] {
			continue
		}
		seen[key] = true
		if cfg.RgOnePerFile {
			if seenFiles[abs] {
				continue
			}
			seenFiles[abs] = true
		}
		loc := abs
		if cfg.RgRelative {
			if rel, ok := relUnder(abs, roots); ok {
				loc = rel
			} else if rel, err := filepath.Rel(cwd, abs); err == nil {
				loc = filepath.ToSlash(rel)
			}
		}
		loc += ":" + strconv.Itoa(line)
		if cfg.RgColumn {
			loc += ":" + strconv.Itoa(col)
		}
		entries = append(entries, RGEntry{
			Index:    len(entries) + 1,
			Path:     abs,
			Line:     line,
			Col:      col,
			Text:     text,
			Location: loc,
		})
	}
	return entries, nil
}

func renderRGRows(entries []RGEntry) string {
	var b strings.Builder
	for _, e := range entries {
		fmt.Fprintf(&b, "%s\t%s\t%d\n", e.Location, e.Text, e.Index)
	}
	return b.String()
}

func scanAndRenderRG(st *State, dir string) (string, error) {
	entries, err := runRGSource(st)
	if err != nil {
		return "", err
	}
	if err := writeRGEntries(dir, entries); err != nil {
		return "", err
	}
	writePromptFile(dir, rgPrompt(st, len(entries)))
	return renderRGRows(entries), nil
}

func rgPrompt(st *State, count int) string {
	pattern := st.Config.RgPattern
	if st.RgQuery != "" {
		pattern = st.RgQuery
	}
	label := "rg"
	if pattern != "" {
		label += ": " + pattern
	}
	label += fmt.Sprintf(" (%d)", count)
	if st.Status != "" {
		label = st.Status + "  " + label
	}
	return label
}

func formatRGResult(cfg Config, e RGEntry) string {
	sep := cfg.RgSeparator
	if sep == "" {
		sep = ":"
	}
	switch cfg.RgResultFormat {
	case "path-line":
		return e.Path + sep + strconv.Itoa(e.Line)
	case "path-line-column":
		return e.Path + sep + strconv.Itoa(e.Line) + sep + strconv.Itoa(e.Col)
	default: // path
		return e.Path
	}
}

func selectedRGPaths(dir, out string) []string {
	st, err := loadState(dir)
	if err != nil {
		return nil
	}
	entries := readRGEntries(dir)
	byIndex := map[int]RGEntry{}
	for _, e := range entries {
		byIndex[e.Index] = e
	}
	var paths []string
	for _, line := range strings.Split(out, "\n") {
		cleaned := strings.TrimSpace(line)
		if cleaned == "" {
			continue
		}
		idx, err := strconv.Atoi(cleaned)
		if err != nil {
			continue
		}
		if e, ok := byIndex[idx]; ok {
			paths = append(paths, formatRGResult(st.Config, e))
		}
	}
	return paths
}

func findBat() string {
	for _, name := range []string{"bat", "batcat"} {
		if p, err := exec.LookPath(name); err == nil {
			return p
		}
	}
	return ""
}

// simpleHighlight adds basic ANSI syntax colours for common source files.
// It is the fallback when bat/batcat is not installed.
func simpleHighlight(line, path string) string {
	ext := strings.ToLower(filepath.Ext(path))
	keywords := map[string]bool{}
	switch ext {
	case ".go":
		for _, k := range strings.Fields("break case chan const continue default defer else fallthrough for func go goto if import interface map package range return select struct switch type var") {
			keywords[k] = true
		}
	case ".c", ".h", ".cc", ".cpp", ".hpp", ".java", ".js", ".ts", ".rs", ".swift", ".kt":
		for _, k := range strings.Fields("auto break case char class const continue default do double else enum extern float for if import int long namespace new package private public return short static struct switch template this throw try type typedef union using var void while") {
			keywords[k] = true
		}
	case ".py", ".sh", ".bash":
		for _, k := range strings.Fields("and as assert async await break case class continue def do done elif else esac export fi for from function if import in local nil not or pass return then while") {
			keywords[k] = true
		}
	default:
		return line
	}
	var b strings.Builder
	i := 0
	for i < len(line) {
		c := line[i]
		if c == '#' && (ext == ".py" || ext == ".sh" || ext == ".bash") {
			b.WriteString("\x1b[32m" + line[i:] + "\x1b[0m")
			break
		}
		if c == '/' && i+1 < len(line) && line[i+1] == '/' {
			b.WriteString("\x1b[32m" + line[i:] + "\x1b[0m")
			break
		}
		if c == '"' || c == '\'' || c == '`' {
			j := i + 1
			for j < len(line) {
				if line[j] == '\\' {
					j += 2
					continue
				}
				if line[j] == c {
					j++
					break
				}
				j++
			}
			if j > len(line) {
				j = len(line)
			}
			b.WriteString("\x1b[33m" + line[i:j] + "\x1b[0m")
			i = j
			continue
		}
		if (c >= '0' && c <= '9') && (i == 0 || !isIdentByte(line[i-1])) {
			j := i
			for j < len(line) && ((line[j] >= '0' && line[j] <= '9') || line[j] == '.') {
				j++
			}
			b.WriteString("\x1b[36m" + line[i:j] + "\x1b[0m")
			i = j
			continue
		}
		if isIdentStart(c) {
			j := i + 1
			for j < len(line) && isIdentByte(line[j]) {
				j++
			}
			word := line[i:j]
			if keywords[word] {
				b.WriteString("\x1b[35m" + word + "\x1b[0m")
			} else {
				b.WriteString(word)
			}
			i = j
			continue
		}
		b.WriteByte(c)
		i++
	}
	return b.String()
}

func isIdentStart(c byte) bool {
	return c == '_' || (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z')
}

func isIdentByte(c byte) bool {
	return isIdentStart(c) || (c >= '0' && c <= '9')
}

func rgPreview(dir, index string) {
	st, err := loadState(dir)
	if err != nil {
		return
	}
	if st.Plugin != "rg" {
		return
	}
	n, _ := strconv.Atoi(strings.TrimSpace(index))
	var found *RGEntry
	for _, e := range readRGEntries(dir) {
		if e.Index == n {
			ee := e
			found = &ee
			break
		}
	}
	if found == nil {
		return
	}
	data, err := os.ReadFile(found.Path)
	if err != nil {
		return
	}
	lines := strings.Split(string(data), "\n")
	ctx := st.RgContext
	if ctx < 0 {
		ctx = 0
	}
	start := found.Line - ctx
	if start < 1 {
		start = 1
	}
	end := found.Line + ctx
	pad := 0
	if previewLines := envIntDefault("FZF_PREVIEW_LINES", 0); previewLines > 1 {
		half := (previewLines - 1) / 2
		start = found.Line - half
		end = found.Line + half
		if start < 1 {
			pad = 1 - start
			start = 1
		}
	}
	if end > len(lines) {
		end = len(lines)
	}
	color := rgColorOn(st.Config)
	highlight := st.Config.RgPreviewHighlight
	if highlight == "" {
		highlight = "bat"
	}
	if highlight == "bat" {
		if bat := findBat(); bat != "" {
			args := []string{"--style=numbers", "--paging=never"}
			if color {
				args = append(args, "--color=always", "--highlight-line", strconv.Itoa(found.Line))
			} else {
				args = append(args, "--color=never")
			}
			args = append(args, "--line-range", fmt.Sprintf("%d:%d", start, end), "--", found.Path)
			if out, err := exec.Command(bat, args...).Output(); err == nil && len(out) > 0 {
				for i := 0; i < pad; i++ {
					fmt.Println()
				}
				os.Stdout.Write(out)
				if out[len(out)-1] != '\n' {
					fmt.Println()
				}
				return
			}
		}
	}
	for i := 0; i < pad; i++ {
		fmt.Println()
	}
	for i := start; i <= end; i++ {
		prefix := "  "
		if i == found.Line {
			prefix = "> "
		}
		text := lines[i-1]
		if color {
			text = simpleHighlight(text, found.Path)
			if i == found.Line {
				text = "\x1b[7m" + text + "\x1b[0m"
			}
		}
		fmt.Printf("%s%5d  %s\n", prefix, i, text)
	}
}

func rgContextHook(dir string) string {
	st, err := loadState(dir)
	if err != nil {
		return ""
	}
	switch st.RgContext {
	case 3:
		st.RgContext = 6
	case 6:
		st.RgContext = 15
	case 15:
		st.RgContext = 30
	default:
		st.RgContext = 3
	}
	_ = saveState(dir, st)
	return ""
}
