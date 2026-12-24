package main

import (
	"fmt"
	"os"
	"path"
	"path/filepath"
	"strconv"
	"strings"
	"unicode"
	"unicode/utf8"
)

// Entry is one plain record from the entries file: mtime, size, kind, path.
type Entry struct {
	Mtime  int64
	Size   int64
	Kind   string
	Path   string
	Index  int
	Status string
}

func splitFields(s string) []string {
	return strings.Fields(s)
}

func matchName(pattern, name string) bool {
	ok, err := path.Match(pattern, name)
	if err != nil {
		return pattern == name
	}
	return ok
}

func isDir(p string) bool {
	st, err := os.Stat(p)
	return err == nil && st.IsDir()
}

func physicalDir(dir string) string {
	if dir == "" {
		dir = "."
	}
	abs, err := filepath.Abs(dir)
	if err != nil {
		return dir
	}
	if resolved, err := filepath.EvalSymlinks(abs); err == nil {
		return resolved
	}
	return abs
}

// effectiveRoots returns the active scan roots for a state.
func effectiveRoots(st *State) []string {
	var roots []string
	seen := map[string]bool{}
	add := func(r string) {
		if r == "" || seen[r] {
			return
		}
		seen[r] = true
		roots = append(roots, r)
	}
	for _, r := range st.Roots {
		add(r)
	}
	add(st.Root)
	return roots
}

// relUnder reports the path relative to the longest matching root.
func relUnder(path string, roots []string) (string, bool) {
	best := ""
	for _, r := range roots {
		if r == "" {
			continue
		}
		clean := strings.TrimSuffix(r, "/")
		if clean == "" {
			clean = "/"
		}
		if path == clean {
			return ".", true
		}
		prefix := clean + "/"
		if strings.HasPrefix(path, prefix) && len(prefix) > len(best) {
			best = prefix
		}
	}
	if best == "" {
		return "", false
	}
	return strings.TrimPrefix(path, best), true
}

func physicalDirOrRaw(dir string) string {
	abs, err := filepath.Abs(dir)
	if err != nil {
		return dir
	}
	if resolved, err := filepath.EvalSymlinks(abs); err == nil {
		return resolved
	}
	// Classic bash falls back to the raw relative directory.
	return dir
}

func envInt(key string, def int) int {
	if v := os.Getenv(key); v != "" {
		if n, err := strconv.Atoi(v); err == nil {
			return n
		}
	}
	return def
}

func envIntDefault(key string, def int) int {
	if v, ok := os.LookupEnv(key); ok {
		if n, err := strconv.Atoi(v); err == nil {
			return n
		}
		return def
	}
	return def
}

func shortPath(p string, cfg Config) string {
	if p == "" {
		return "."
	}
	home, _ := os.UserHomeDir()
	if cfg.PathTilde && home != "" && (p == home || strings.HasPrefix(p, home+"/")) {
		p = "~" + strings.TrimPrefix(p, home)
	}
	max := 50
	if cfg.PathWidth == "auto" || cfg.PathWidth == "" {
		cols := envIntDefault("COLUMNS", 80)
		margin := cfg.PathMargin
		if margin == 0 {
			margin = 24
		}
		max = cols - margin
		if max < 16 {
			max = 16
		}
	} else if n, err := strconv.Atoi(cfg.PathWidth); err == nil {
		max = n
	}
	runes := []rune(p)
	if len(runes) > max {
		if max < 2 {
			return "…"
		}
		keep := max - 1
		head := keep / 4
		tail := keep - head
		p = string(runes[:head]) + "…" + string(runes[len(runes)-tail:])
	}
	return p
}

// expandWord expands ~, ~/, and $NAME. Unset variables stay literal and
// command substitution is rejected, like the classic _fc_expand.
func expandWord(in string) string {
	if strings.Contains(in, "$(") || strings.Contains(in, "`") {
		return in
	}
	home, _ := os.UserHomeDir()
	if in == "~" {
		in = home
	} else if strings.HasPrefix(in, "~/") {
		in = home + "/" + in[2:]
	}
	var out strings.Builder
	for i := 0; i < len(in); {
		if in[i] != '$' {
			out.WriteByte(in[i])
			i++
			continue
		}
		m := varNameRe.FindString(in[i+1:])
		if m == "" {
			out.WriteByte('$')
			i++
			continue
		}
		if v, ok := os.LookupEnv(m); ok {
			out.WriteString(v)
		} else {
			out.WriteString("$" + m)
		}
		i += 1 + len(m)
	}
	return out.String()
}

// parseWord splits READLINE_LINE at READLINE_POINT into the replaced span and
// the directory/prefix shown in the picker.
func parseWord(line string, point int) (start int, after string, dir string, prefix string) {
	breaks := " \t\n\"'@><=;|&(:"
	runes := []rune(line)
	if point < 0 {
		point = 0
	}
	if point > len(runes) {
		point = len(runes)
	}
	start = point
	for start > 0 && !strings.ContainsRune(breaks, runes[start-1]) {
		start--
	}
	end := point
	for end < len(runes) && !strings.ContainsRune(breaks, runes[end]) {
		end++
	}
	word := string(runes[start:point])
	after = string(runes[end:])
	expanded := expandWord(word)
	if strings.Contains(expanded, "/") {
		idx := strings.LastIndex(expanded, "/")
		dir = expanded[:idx]
		prefix = expanded[idx+1:]
		if dir == "" {
			dir = "/"
		}
	} else {
		dir = "."
		prefix = expanded
	}
	return start, after, dir, prefix
}

// bashQuote quotes a word for insertion into a Bash command line, close to
// Bash's printf %q.
func bashQuote(s string) string {
	if s == "" {
		return "''"
	}
	for _, r := range s {
		if r < 0x20 || r == 0x7f {
			return ansiCQuote(s)
		}
	}
	var b strings.Builder
	for i, r := range []rune(s) {
		if isSafeWordRune(r) && !(r == '~' && i == 0) {
			b.WriteRune(r)
		} else {
			b.WriteByte('\\')
			b.WriteRune(r)
		}
	}
	return b.String()
}

func isSafeWordRune(r rune) bool {
	return unicode.IsLetter(r) || unicode.IsDigit(r) ||
		strings.ContainsRune("_@%+=:./-#~", r)
}

func ansiCQuote(s string) string {
	var b strings.Builder
	b.WriteString("$'")
	for _, r := range s {
		switch r {
		case '\n':
			b.WriteString(`\n`)
		case '\t':
			b.WriteString(`\t`)
		case '\r':
			b.WriteString(`\r`)
		case '\\':
			b.WriteString(`\\`)
		case '\'':
			b.WriteString(`\'`)
		default:
			if r < 0x20 || r == 0x7f {
				fmt.Fprintf(&b, `\x%02x`, r)
			} else {
				b.WriteRune(r)
			}
		}
	}
	b.WriteByte('\'')
	return b.String()
}

// shellSingleQuote is used to print shell code for the widget wrapper.
func shellSingleQuote(s string) string {
	return "'" + strings.ReplaceAll(s, "'", `'\''`) + "'"
}

// actionQuote quotes a path inside an fzf action command.
func actionQuote(s string) string {
	return bashQuote(s)
}

func formatEntries(entries []Entry) string {
	var b strings.Builder
	for _, e := range entries {
		if e.Status != "" {
			fmt.Fprintf(&b, "%d\t%d\t%s\t%s\t%d\t%s\n", e.Mtime, e.Size, e.Kind, e.Path, e.Index, e.Status)
		} else {
			fmt.Fprintf(&b, "%d\t%d\t%s\t%s\t%d\n", e.Mtime, e.Size, e.Kind, e.Path, e.Index)
		}
	}
	return b.String()
}

func parseEntries(data string) ([]Entry, error) {
	var entries []Entry
	for _, line := range strings.Split(strings.TrimRight(data, "\n"), "\n") {
		if line == "" {
			continue
		}
		parts := strings.Split(line, "\t")
		if len(parts) < 5 {
			continue
		}
		mt, _ := strconv.ParseInt(parts[0], 10, 64)
		size, _ := strconv.ParseInt(parts[1], 10, 64)
		idx, _ := strconv.Atoi(parts[4])
		status := ""
		if len(parts) >= 6 {
			status = parts[5]
		}
		entries = append(entries, Entry{Mtime: mt, Size: size, Kind: parts[2], Path: parts[3], Index: idx, Status: status})
	}
	return entries, nil
}

func readEntries(dir string) ([]Entry, error) {
	data, err := os.ReadFile(filepath.Join(dir, "entries"))
	if err != nil {
		return nil, err
	}
	return parseEntries(string(data))
}

func ageString(mtime, now int64) string {
	a := now - mtime
	switch {
	case a < 60:
		return fmt.Sprintf("%4ds", a)
	case a < 3600:
		return fmt.Sprintf("%4dm", a/60)
	case a < 86400:
		return fmt.Sprintf("%4dh", a/3600)
	case a < 2592000:
		return fmt.Sprintf("%4dd", a/86400)
	case a < 31536000:
		return fmt.Sprintf("%4dM", a/2592000)
	default:
		return fmt.Sprintf("%4dY", a/31536000)
	}
}

func sizeColumn(n int64) string {
	switch {
	case n < 1024:
		return fmt.Sprintf("%5dB", n)
	case n < 1048576:
		return fmt.Sprintf("%5dK", n/1024)
	case n < 1073741824:
		return fmt.Sprintf("%5.1fM", float64(n)/1048576)
	default:
		return fmt.Sprintf("%5.1fG", float64(n)/1073741824)
	}
}

func infoSize(n int64) string {
	switch {
	case n >= 1073741824:
		return fmt.Sprintf("%.1fG", float64(n)/1073741824)
	case n >= 1048576:
		return fmt.Sprintf("%.1fM", float64(n)/1048576)
	case n >= 1024:
		return fmt.Sprintf("%.1fK", float64(n)/1024)
	default:
		return fmt.Sprintf("%dB", n)
	}
}

func runeLen(s string) int {
	return utf8.RuneCountInString(s)
}
