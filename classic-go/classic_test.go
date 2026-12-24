package main

import (
	"os"
	"os/exec"
	"path/filepath"
	"strings"
	"testing"
	"time"
)

func writeTemp(t *testing.T, path, content string) {
	t.Helper()
	if err := os.MkdirAll(filepath.Dir(path), 0o755); err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(path, []byte(content), 0o644); err != nil {
		t.Fatal(err)
	}
}

func touchTime(t *testing.T, path string, unix int64) {
	t.Helper()
	if err := os.Chtimes(path, time.Unix(unix, 0), time.Unix(unix, 0)); err != nil {
		t.Fatal(err)
	}
}

func testConfig(t *testing.T) Config {
	cfg := defaultConfig()
	cfg.Color = false
	cfg.Gitignore = false
	cfg.Bookmarks = filepath.Join(t.TempDir(), "bookmarks")
	return cfg
}

func entryPaths(entries []Entry) []string {
	var out []string
	for _, e := range entries {
		out = append(out, e.Path)
	}
	return out
}

func hasPath(paths []string, want string) bool {
	for _, p := range paths {
		if p == want {
			return true
		}
	}
	return false
}

func relPaths(entries []Entry, root string) map[string]bool {
	out := map[string]bool{}
	for _, e := range entries {
		out[strings.TrimPrefix(e.Path, root+"/")] = true
	}
	return out
}

func TestConfigParseAndPrecedence(t *testing.T) {
	home := t.TempDir()
	t.Setenv("HOME", home)
	t.Setenv("XDG_DATA_HOME", "")
	t.Setenv("XDG_CONFIG_HOME", "")
	t.Setenv("FCB_SHOW_SIZE", "")
	// Present-but-empty env vars are unset-like for loadConfig only when the
	// test removes them; use Env unset by setting valid overrides instead.
	os.Unsetenv("FCB_SHOW_SIZE")
	t.Setenv("FCB_HEIGHT", "20%")
	conf := filepath.Join(t.TempDir(), "config")
	writeTemp(t, conf, strings.Join([]string{
		"# sample config",
		"FCB_HEIGHT='15' # trailing comment",
		"FCB_MAXDEPTH=$((2 + 3))",
		"FCB_SUBDIRS_DEPTH=$((10 - 4))",
		"FCB_PATH_MARGIN=$((10 * 2))",
		"FCB_FILTER_SET_web='node_modules, dist, *.min.js'",
		"FCB_BOOKMARKS=${XDG_DATA_HOME:-$HOME/.local/share}/fzf-complete/bookmarks",
		"FCB_BOOKMARKS=${XDG_DATA_HOME:-$HOME/.local/share}/fzf-complete/bookmarks",
		`FCB_TMUX_OPTS="-p 90%,50%"`,
		"FCB_JUNK='.git node_modules .cache'",
		"FCB_SHOW_HIDDEN=0",
		"FCB_BIND_HELP=",
	}, "\n"))
	t.Setenv("FCB_CONFIG", conf)
	t.Setenv("FCB_SHOW_HIDDEN", "1")
	t.Setenv("FCB_BIND_KEY", "alt-x")
	t.Setenv("FCB_FILTER_SET_py", "__pycache__, *.pyc")
	cfg, err := loadConfig()
	if err != nil {
		t.Fatal(err)
	}
	if cfg.Height != "20%" {
		t.Errorf("env should win over config: height=%q", cfg.Height)
	}
	if cfg.MaxDepth != 5 || cfg.SubdirsDepth != 6 || cfg.PathMargin != 20 {
		t.Errorf("arithmetic parse failed: %+v", cfg)
	}
	if cfg.TmuxOpts != "-p 90%,50%" {
		t.Errorf("double quote parse failed: %q", cfg.TmuxOpts)
	}
	if cfg.Junk != ".git node_modules .cache" {
		t.Errorf("single quote parse failed: %q", cfg.Junk)
	}
	if !cfg.ShowHidden {
		t.Errorf("env SHOW_HIDDEN should win")
	}
	if cfg.BindKey != "alt-x" {
		t.Errorf("env bind key: %q", cfg.BindKey)
	}
	if cfg.BindHelp != "" {
		t.Errorf("empty config binding should disable help: %q", cfg.BindHelp)
	}
	wantBookmarks := filepath.Join(home, ".local", "share", "fzf-complete", "bookmarks")
	if cfg.Bookmarks != wantBookmarks {
		t.Errorf("bookmarks=%q want %q", cfg.Bookmarks, wantBookmarks)
	}
	if got := cfg.FilterSets["web"]; len(got) != 3 || got[0] != "node_modules" || got[2] != "*.min.js" {
		t.Errorf("filter set web=%v", got)
	}
	if got := cfg.FilterSets["py"]; len(got) != 2 || got[0] != "__pycache__" || got[1] != "*.pyc" {
		t.Errorf("env filter set py=%v", got)
	}
}

func TestConfigErrors(t *testing.T) {
	home := t.TempDir()
	t.Setenv("HOME", home)
	for _, env := range []string{
		"FCB_HEIGHT", "FCB_BOOKMARKS", "FCB_SHOW_SIZE",
		"FCB_TMUX_OPTS", "FCB_BIND_HELP", "FCB_FILTER_SET_web",
	} {
		os.Unsetenv(env)
	}
	t.Setenv("FCB_CONFIG", filepath.Join(t.TempDir(), "missing"))
	cfg, err := loadConfig()
	if err != nil {
		t.Fatalf("missing config should use defaults: %v", err)
	}
	if cfg.Height != "--height=50%" || cfg.MaxDepth != 1 || cfg.Bookmarks != filepath.Join(home, ".local", "share", "fzf-complete", "bookmarks") {
		t.Errorf("bad defaults: %+v", cfg)
	}

	bad := filepath.Join(t.TempDir(), "config")
	t.Setenv("FCB_CONFIG", bad)
	writeTemp(t, bad, "FCB_TMUX_OPTS=-p 80%,60%\n")
	if _, err := loadConfig(); err == nil || !strings.Contains(err.Error(), "quote it") {
		t.Errorf("expected quote error, got %v", err)
	}
	writeTemp(t, bad, "FCB_HEIGHT=(\n")
	if _, err := loadConfig(); err == nil || !strings.Contains(err.Error(), "invalid Bash syntax") {
		t.Errorf("expected syntax error, got %v", err)
	}
	dirConf := filepath.Join(t.TempDir(), "dir")
	_ = os.Mkdir(dirConf, 0o755)
	t.Setenv("FCB_CONFIG", dirConf)
	if _, err := loadConfig(); err == nil {
		t.Errorf("expected error for config directory")
	}
}

func TestExpandWordAndWordParse(t *testing.T) {
	home := t.TempDir()
	t.Setenv("HOME", home)
	t.Setenv("NDO", "/work/sub")
	if got := expandWord("~/docs"); got != home+"/docs" {
		t.Errorf("tilde=%q", got)
	}
	if got := expandWord("$NDO/*.md"); got != "/work/sub/*.md" {
		t.Errorf("var=%q", got)
	}
	if got := expandWord("a$UNSET_X/c"); got != "a$UNSET_X/c" {
		t.Errorf("unset=%q", got)
	}
	if got := expandWord("$(whoami)/x"); got != "$(whoami)/x" {
		t.Errorf("cmdsubst=%q", got)
	}
	if got := expandWord("`id`/x"); got != "`id`/x" {
		t.Errorf("backtick=%q", got)
	}

	line := "cat src/fi rest"
	start, after, dir, prefix := parseWord(line, 10)
	if start != 4 || after != " rest" || dir != "src" || prefix != "fi" {
		t.Errorf("parseWord=%d %q %q %q", start, after, dir, prefix)
	}
	homeWord := "cd ~/doc"
	_, _, hdir, hpre := parseWord(homeWord, len(homeWord))
	if hdir != home || hpre != "doc" {
		t.Errorf("parseWord home dir=%q prefix=%q", hdir, hpre)
	}
}

func TestShortPathAndFormatting(t *testing.T) {
	home := t.TempDir()
	t.Setenv("HOME", home)
	cfg := defaultConfig()
	cfg.PathWidth = "10"
	cfg.PathTilde = true
	cfg.Color = false
	got := shortPath(home+"/a/b/c/d/e", cfg)
	if !strings.HasPrefix(got, "~/") || !strings.Contains(got, "…") || runeLen(got) != 10 {
		t.Errorf("shortPath=%q", got)
	}
	cfg.PathWidth = "1"
	if got := shortPath(home+"/abc", cfg); got != "…" {
		t.Errorf("width 1=%q", got)
	}
	if got := shortPath("", cfg); got != "." {
		t.Errorf("empty=%q", got)
	}
	cfg.PathWidth = "auto"
	t.Setenv("COLUMNS", "20")
	cfg.PathMargin = 24
	if got := shortPath("/abcdefghijklmnopqrstuvwxyz", cfg); runeLen(got) != 16 {
		t.Errorf("auto min width=%q len=%d", got, runeLen(got))
	}
	if ageString(0, 59) != "  59s" || ageString(0, 3600) != "   1h" || ageString(0, 86400*2) != "   2d" {
		t.Errorf("age formatting")
	}
	if sizeColumn(5) != "    5B" || sizeColumn(2048) != "    2K" || sizeColumn(1048576) != "  1.0M" {
		t.Errorf("size formatting: %q %q %q", sizeColumn(5), sizeColumn(2048), sizeColumn(1048576))
	}
}

func TestBashQuoteMatchesPrintfQ(t *testing.T) {
	samples := []string{"a.txt", "sub/", "my file", "a'b", "a$b", `a"b`, `a\b`, "a;b", "a*b", "a?b", "a[b]", "~", "a~b", "a:b", "", "a=b", "a,b", "a@b", "a%b", "a+b", "a!b", "a#b", "a^b", "a{b}", "a(b)"}
	for _, s := range samples {
		cmd := exec.Command("bash", "-c", `printf '%q' "$1"`, "_", s)
		want, err := cmd.Output()
		if err != nil {
			t.Fatal(err)
		}
		if got := bashQuote(s); got != string(want) {
			t.Errorf("bashQuote(%q)=%q want %q", s, got, want)
		}
	}
}

func TestScanFiltersAndSort(t *testing.T) {
	root := t.TempDir()
	cfg := testConfig(t)
	cfg.Gitignore = true
	// Build the same shape as the classic list test.
	for _, d := range []string{"sub/deep", ".git", "node_modules", "web/node_modules", "web/dist", "ignored_dir", "keep", ".hidden_dir"} {
		_ = os.MkdirAll(filepath.Join(root, d), 0o755)
	}
	for _, f := range []string{
		"a.txt", "b.log", ".hidden", ".git/config", "node_modules/x.js",
		"web/node_modules/y.js", "web/app.js", "web/a.min.js", "web/a.o", "web/dist/z.js",
		"ignored_dir/z", "ignored_dir/inner", "secret.log", "neg.log", "visible.txt", "skip.o",
		"sub/deep/c.txt",
	} {
		writeTemp(t, filepath.Join(root, f), "x")
	}
	writeTemp(t, filepath.Join(root, ".gitignore"),
		"secret.log\n*.log\n!neg.log\nignored_dir/\n!keep\n# comment\n")
	touchTime(t, filepath.Join(root, "a.txt"), 1000)
	touchTime(t, filepath.Join(root, "b.log"), 2000)
	touchTime(t, filepath.Join(root, "sub"), 1500)
	touchTime(t, filepath.Join(root, "sub", "deep"), 1400)
	touchTime(t, filepath.Join(root, "sub", "deep", "c.txt"), 1300)

	// depth one default; hidden on by default.
	st := newState(cfg, root, "")
	entries, err := scanEntries(st)
	if err != nil {
		t.Fatal(err)
	}
	rel := relPaths(entries, root)
	if !rel["a.txt"] || !rel["sub"] || rel["sub/deep"] {
		t.Errorf("depth one entries: %v", rel)
	}
	if entries[0].Kind != "d" {
		t.Errorf("dirs first failed: first kind=%s path=%s", entries[0].Kind, entries[0].Path)
	}
	for i, e := range entries {
		if e.Index != i+1 {
			t.Errorf("index %d != %d", e.Index, i+1)
		}
	}

	// hidden off prunes dot entries unless prefix starts with '.'
	st = newState(cfg, root, "")
	st.Hidden = false
	entries, _ = scanEntries(st)
	rel = relPaths(entries, root)
	if rel[".hidden"] || rel[".hidden_dir"] || rel[".git"] {
		t.Errorf("hidden should be pruned: %v", rel)
	}
	st = newState(cfg, root, ".")
	st.Hidden = false
	entries, _ = scanEntries(st)
	rel = relPaths(entries, root)
	if !rel[".hidden"] || !rel[".hidden_dir"] {
		t.Errorf("dot prefix should show hidden: %v", rel)
	}

	// prefix output filter, still depth one
	st = newState(cfg, root, "a")
	entries, _ = scanEntries(st)
	if got := relPaths(entries, root); len(got) != 1 || !got["a.txt"] {
		t.Errorf("prefix entries: %v", got)
	}

	// deep scan
	st = newState(cfg, root, "")
	st.Depth = 2
	cfg2 := cfg
	cfg2.ScanSubdirs = true
	cfg2.SubdirsDepth = 2
	st = newState(cfg2, root, "")
	entries, _ = scanEntries(st)
	rel = relPaths(entries, root)
	if !rel["sub/deep"] || rel["sub/deep/c.txt"] {
		t.Errorf("depth 2 entries: %v", rel)
	}

	// junk/exclude/gitignore
	cfg3 := cfg
	cfg3.IgnoreJunk = true
	cfg3.Exclude = "*.o"
	st = newState(cfg3, root, "")
	st.Sets = nil
	entries, _ = scanEntries(st)
	rel = relPaths(entries, root)
	for _, bad := range []string{".git", "node_modules", "secret.log", "b.log", "ignored_dir", "skip.o", "web/a.o", ".gitignore"} {
		// .gitignore itself is not in the prune list and stays.
		if bad == ".gitignore" {
			continue
		}
		if rel[bad] {
			t.Errorf("should be pruned: %s in %v", bad, rel)
		}
	}
	if !rel["neg.log"] || !rel["visible.txt"] || !rel["keep"] || !rel["a.txt"] {
		t.Errorf("expected files missing: %v", rel)
	}

	// junk off, gitignore off
	cfg4 := cfg
	cfg4.IgnoreJunk = false
	cfg4.Gitignore = false
	st = newState(cfg4, root, "")
	entries, _ = scanEntries(st)
	rel = relPaths(entries, root)
	if !rel[".git"] || !rel["secret.log"] || !rel["node_modules"] {
		t.Errorf("off toggles should keep entries: %v", rel)
	}

	// named filter sets
	cfg5 := cfg
	cfg5.IgnoreJunk = false
	cfg5.Gitignore = false
	cfg5.FilterSets = map[string][]string{"web": splitCommaList("node_modules, dist, *.min.js")}
	cfg5.FilterSetsActive = "web"
	cfg5.ScanSubdirs = true
	cfg5.SubdirsDepth = 2
	st = newState(cfg5, root, "")
	entries, _ = scanEntries(st)
	rel = relPaths(entries, root)
	if rel["web/node_modules"] || rel["web/dist"] || rel["web/a.min.js"] {
		t.Errorf("active set not pruned: %v", rel)
	}
	if !rel["web/app.js"] || !rel["web/a.o"] {
		t.Errorf("active set removed too much: %v", rel)
	}
	cfg6 := cfg5
	cfg6.FilterSetsActive = ""
	st = newState(cfg6, root, "")
	entries, _ = scanEntries(st)
	rel = relPaths(entries, root)
	if !rel["web/node_modules"] || !rel["web/a.min.js"] {
		t.Errorf("inactive set should keep: %v", rel)
	}
	// Clearing active sets must not fall back to the configured startup set.
	cfgX := cfg5
	stX := newState(cfgX, root, "")
	stX.Sets = []string{}
	entries, _ = scanEntries(stX)
	rel = relPaths(entries, root)
	if !rel["web/node_modules"] || !rel["web/a.min.js"] {
		t.Errorf("cleared sets should keep entries: %v", rel)
	}

	// find type and sorting
	cfg7 := testConfig(t)
	cfg7.FindType = "f"
	st = newState(cfg7, root, "")
	entries, _ = scanEntries(st)
	for _, e := range entries {
		if e.Kind != "f" {
			t.Errorf("find type f returned %s", e.Kind)
		}
	}
	cfg8 := testConfig(t)
	cfg8.FindType = "d"
	cfg8.ScanSubdirs = true
	cfg8.SubdirsDepth = 2
	st = newState(cfg8, root, "")
	entries, _ = scanEntries(st)
	if len(entries) == 0 {
		t.Errorf("expected dirs")
	}
	for _, e := range entries {
		if e.Kind != "d" {
			t.Errorf("find type d returned %s", e.Kind)
		}
	}
	// mtime sort newest first when dirs first is off
	cfg9 := testConfig(t)
	cfg9.DirsFirst = false
	st = newState(cfg9, root, "")
	entries, _ = scanEntries(st)
	if len(entries) < 2 || entries[0].Path != filepath.Join(root, "a.txt") {
		// a.txt was touched old; find two newest known files by checking descending mtime
		for i := 1; i < len(entries); i++ {
			if entries[i-1].Mtime < entries[i].Mtime {
				t.Errorf("not sorted by mtime: %v", entryPaths(entries))
			}
		}
	}
	for i := 1; i < len(entries); i++ {
		if entries[i-1].Mtime < entries[i].Mtime {
			t.Errorf("mtime order broken")
		}
	}
}

func TestScanSourceAndFilter(t *testing.T) {
	root := t.TempDir()
	writeTemp(t, filepath.Join(root, "a.txt"), "a")
	writeTemp(t, filepath.Join(root, "b.log"), "b")
	cfg := testConfig(t)
	cfg.Gitignore = false
	cfg.Filter = `grep -v '\.log$'`
	st := newState(cfg, root, "")
	entries, err := scanEntries(st)
	if err != nil {
		t.Fatal(err)
	}
	rel := relPaths(entries, root)
	if rel["b.log"] || !rel["a.txt"] {
		t.Errorf("filter failed: %v", rel)
	}
	cfg.Source = `printf '2000\t7\tf\t/source/x.txt\n1000\t3\td\t/source/dir\nbad\n'`
	st = newState(cfg, root, "")
	entries, err = scanEntries(st)
	if err != nil {
		t.Fatal(err)
	}
	if len(entries) != 2 || entries[0].Path != "/source/dir" || entries[1].Path != "/source/x.txt" {
		t.Errorf("source entries: %+v", entries)
	}
	if entries[0].Size != 3 || entries[1].Size != 7 || entries[1].Index != 2 {
		t.Errorf("source fields: %+v", entries)
	}
}

func TestDisplayRowsAndBookmarksScan(t *testing.T) {
	cfg := testConfig(t)
	entries := []Entry{
		{Mtime: 1000, Size: 2048, Kind: "d", Path: "/r/sub", Index: 1},
		{Mtime: 900, Size: 5, Kind: "f", Path: "/r/a.txt", Index: 2},
	}
	rows := renderEntries(entries, cfg, "/r", "all", false)
	lines := strings.Split(strings.TrimSuffix(rows, "\n"), "\n")
	if len(lines) != 2 || !strings.Contains(lines[0], "\tsub/\t1") || !strings.Contains(lines[1], "\ta.txt\t2") {
		t.Errorf("rows=%q", rows)
	}
	rows = renderEntries(entries, cfg, "/r", "dirs", false)
	if len(strings.Split(strings.TrimSuffix(rows, "\n"), "\n")) != 1 {
		t.Errorf("dirs rows=%q", rows)
	}
	rows = renderEntries(entries, cfg, "/r", "all", true)
	if !strings.Contains(rows, "\t/r/sub/\t1") || !strings.Contains(rows, "\t/r/a.txt\t2") {
		t.Errorf("full rows=%q", rows)
	}

	bookmarks := filepath.Join(t.TempDir(), "bookmarks")
	writeTemp(t, bookmarks, "/tmp/one\n\n/tmp/two\n")
	cfg.Bookmarks = bookmarks
	st := newState(cfg, "/", "")
	st.Mode = "bookmarks"
	got, err := scanEntries(st)
	if err != nil {
		t.Fatal(err)
	}
	if len(got) != 2 || got[0].Path != "/tmp/one" || got[1].Path != "/tmp/two" || got[0].Index != 1 || got[0].Size != 0 {
		t.Errorf("bookmark entries: %+v", got)
	}
}

func TestFormatInsert(t *testing.T) {
	root := t.TempDir()
	t.Setenv("PWD", root)
	_ = os.Mkdir(filepath.Join(root, "sub"), 0o755)
	writeTemp(t, filepath.Join(root, "a.txt"), "x")
	writeTemp(t, filepath.Join(root, "my file"), "x")
	outside := filepath.Join(t.TempDir(), "out.txt")
	writeTemp(t, outside, "x")
	cfg := testConfig(t)
	if got := formatInsertPath(filepath.Join(root, "a.txt"), cfg); got != "a.txt" {
		t.Errorf("file rel=%q", got)
	}
	if got := formatInsertPath(filepath.Join(root, "sub"), cfg); got != "sub/" {
		t.Errorf("dir rel=%q", got)
	}
	if got := formatInsertPath(root, cfg); got != "./" {
		t.Errorf("root rel=%q", got)
	}
	if got := formatInsertPath("/", cfg); got != "." {
		t.Errorf("slash rel=%q", got)
	}
	if got := formatInsertPath(outside, cfg); got != outside {
		t.Errorf("outside=%q", got)
	}
	cfg.InsertFullPath = true
	if got := formatInsertPath(filepath.Join(root, "sub"), cfg); got != filepath.Join(root, "sub")+"/" {
		t.Errorf("full=%q", got)
	}
	cfg.InsertFullPath = false
	rep := buildReplacement([]string{filepath.Join(root, "a.txt"), filepath.Join(root, "my file")}, cfg)
	if rep != `a.txt my\ file ` {
		t.Errorf("replacement=%q", rep)
	}
	rep = buildReplacement([]string{filepath.Join(root, "sub"), filepath.Join(root, "a.txt")}, cfg)
	if rep != `sub/ a.txt ` {
		t.Errorf("replacement2=%q", rep)
	}
	rep = buildReplacement([]string{filepath.Join(root, "sub")}, cfg)
	if rep != `sub/` {
		t.Errorf("replacement3=%q", rep)
	}
}
