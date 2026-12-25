package main

import (
	"fmt"
	"os"
	"os/exec"
	"strconv"
	"strings"
)

func buildFzfArgsLegacy(st *State, dir, exe, height, query string) []string {
	cfg := st.Config
	args := []string{
		"--multi",
		"--delimiter=\t",
		"--accept-nth=4",
		"--prompt", "> ",
		"--separator=",
		"--info=inline-right",
	}
	if cfg.Color {
		args = append(args, "--ansi")
	}
	if st.ShowSize {
		args = append(args, "--with-nth=1,2,3")
	} else {
		args = append(args, "--with-nth=1,3")
	}
	args = append(args,
		"--preview", actionQuote(exe)+" __preview {4}",
		"--info-command", actionQuote(exe)+" __info",
	)
	if cfg.Preview {
		args = append(args, "--preview-window", defaultFSPreviewWindow)
	} else {
		args = append(args, "--preview-window", defaultFSPreviewWindow+":hidden")
	}
	if cfg.Help != "" {
		args = append(args, "--header", cfg.Help)
	}

	rb := actionQuote(exe) + " __reload"
	bm := actionQuote(exe) + " __bookmarks"
	hist := actionQuote(exe) + " __history"
	pk := actionQuote(exe) + " __pick"
	var binds []string
	if cfg.BindToggleHidden != "" {
		binds = append(binds, cfg.BindToggleHidden+":reload("+rb+" toggle-hidden)+top")
	}
	if cfg.BindToggleSubdirs != "" {
		binds = append(binds, cfg.BindToggleSubdirs+":reload("+rb+" toggle-subdirs)+top")
	}
	if cfg.BindTogglePreview != "" {
		binds = append(binds, cfg.BindTogglePreview+":toggle-preview")
	}
	if cfg.BindToggleSize != "" {
		b := "1,2,3|1,3"
		if st.ShowSize {
			b = "1,3|1,2,3"
		}
		binds = append(binds, cfg.BindToggleSize+":change-with-nth("+b+")+execute-silent("+rb+" toggle-size inplace)")
	}
	if cfg.BindToggleHeight != "" {
		binds = append(binds, cfg.BindToggleHeight+":execute-silent(printf '%s' {q} > '"+dir+"/query'; : > '"+dir+"/height')+abort")
	}
	if cfg.BindToggleNav != "" {
		binds = append(binds, cfg.BindToggleNav+":execute-silent("+rb+" toggle-nav)")
	}
	if cfg.BindKindFilter != "" {
		binds = append(binds, cfg.BindKindFilter+":reload("+rb+" kind)")
	}
	if len(cfg.FilterSets) > 0 && cfg.BindSetsCycle != "" {
		binds = append(binds, cfg.BindSetsCycle+":reload("+rb+" toggle-sets)")
	}
	markKey := cfg.BindToggleMark
	if markKey == "" {
		markKey = "tab"
	}
	markUpKey := cfg.BindToggleMarkUp
	if markUpKey == "" {
		markUpKey = "btab"
	}
	binds = append(binds,
		markKey+":toggle+execute-silent("+pk+" toggle {4})+down",
		markUpKey+":toggle+execute-silent("+pk+" toggle {4})+up",
	)
	if cfg.BindSelectAll != "" {
		binds = append(binds, cfg.BindSelectAll+":select-all+execute-silent("+pk+" all {+4})")
	}
	if cfg.BindDeselectAll != "" {
		binds = append(binds, cfg.BindDeselectAll+":deselect-all+execute-silent("+pk+" clear)")
	}
	if cfg.BindTop != "" {
		binds = append(binds, cfg.BindTop+":first")
	}
	if cfg.BindBottom != "" {
		binds = append(binds, cfg.BindBottom+":last")
	}
	if cfg.BindBookmarkAdd != "" {
		binds = append(binds, cfg.BindBookmarkAdd+":execute-silent("+bm+" add)+reload("+rb+" render)")
	}
	if cfg.BindBookmarkRemove != "" {
		binds = append(binds, cfg.BindBookmarkRemove+":transform("+bm+" remove {4})")
	}
	if cfg.BindBookmarks != "" {
		binds = append(binds,
			cfg.BindBookmarks+":transform("+bm+" toggle)",
			"enter:transform("+bm+" enter {4})",
			"esc:transform("+bm+" escape || echo abort)",
		)
	}
	if cfg.BindHistory != "" {
		binds = append(binds, cfg.BindHistory+":execute("+hist+" pick)+transform("+hist+" check)")
	}
	descendKey := cfg.BindDescend
	if descendKey == "" {
		descendKey = "right"
	}
	ascendKey := cfg.BindAscend
	if ascendKey == "" {
		ascendKey = "left"
	}
	if descendKey != "" {
		binds = append(binds, descendKey+":execute-silent(printf %s {4} > '"+dir+"/sel')+transform("+rb+" descend)")
	}
	if ascendKey != "" {
		binds = append(binds, ascendKey+":transform("+rb+" ascend)")
	}
	if cfg.BindHelp != "" {
		type label struct{ key, label string }
		labels := []label{
			{"TOGGLE_HIDDEN", "hidden"},
			{"TOGGLE_SUBDIRS", "subdirs"},
			{"TOGGLE_PREVIEW", "preview"},
			{"TOGGLE_SIZE", "size"},
			{"TOGGLE_HEIGHT", "height"},
			{"TOGGLE_NAV", "nav"},
			{"KIND_FILTER", "kind"},
			{"SETS_CYCLE", "sets"},
			{"SELECT_ALL", "all"},
			{"DESELECT_ALL", "none"},
			{"TOGGLE_MARK", "mark"},
			{"BOOKMARK_ADD", "bm-add"},
			{"BOOKMARK_REMOVE", "bm-rm"},
			{"BOOKMARKS", "bookmarks"},
			{"HISTORY", "history"},
			{"TOP", "top"},
			{"BOTTOM", "bottom"},
		}
		values := map[string]string{
			"TOGGLE_HIDDEN":   cfg.BindToggleHidden,
			"TOGGLE_SUBDIRS":  cfg.BindToggleSubdirs,
			"TOGGLE_PREVIEW":  cfg.BindTogglePreview,
			"TOGGLE_SIZE":     cfg.BindToggleSize,
			"TOGGLE_HEIGHT":   cfg.BindToggleHeight,
			"TOGGLE_NAV":      cfg.BindToggleNav,
			"KIND_FILTER":     cfg.BindKindFilter,
			"SETS_CYCLE":      cfg.BindSetsCycle,
			"SELECT_ALL":      cfg.BindSelectAll,
			"DESELECT_ALL":    cfg.BindDeselectAll,
			"TOGGLE_MARK":     cfg.BindToggleMark,
			"BOOKMARK_ADD":    cfg.BindBookmarkAdd,
			"BOOKMARK_REMOVE": cfg.BindBookmarkRemove,
			"BOOKMARKS":       cfg.BindBookmarks,
			"HISTORY":         cfg.BindHistory,
			"TOP":             cfg.BindTop,
			"BOTTOM":          cfg.BindBottom,
		}
		var bits []string
		for _, l := range labels {
			if l.key == "SETS_CYCLE" && len(cfg.FilterSets) == 0 {
				continue
			}
			if values[l.key] != "" {
				bits = append(bits, values[l.key]+":"+l.label)
			}
		}
		if descendKey != "" {
			bits = append(bits, descendKey+":descend")
		}
		if ascendKey != "" {
			bits = append(bits, ascendKey+":ascend")
		}
		sheet := strings.Join(bits, "  ")
		sheet = strings.ReplaceAll(sheet, `\`, `\\`)
		sheet = strings.ReplaceAll(sheet, `"`, `\"`)
		sheet = strings.ReplaceAll(sheet, `$`, `\$`)
		binds = append(binds, cfg.BindHelp+`:change-header("`+sheet+`"|)`)
	}
	for _, b := range binds {
		args = append(args, "--bind", b)
	}

	if cfg.Tmux && os.Getenv("TMUX") != "" {
		po := cfg.TmuxOpts
		if po == "" {
			po = "-p 80%,60%"
		}
		if !strings.HasPrefix(po, "--tmux") {
			po = "--tmux=" + strings.TrimPrefix(po, "-p ")
		}
		po = strings.Replace(po, "--tmux= ", "--tmux=", 1)
		args = append(args, po)
	} else {
		layout := cfg.Layout
		if layout == "" {
			layout = "reverse"
		}
		args = append(args, "--layout="+layout, heightOption(height))
		if cfg.Border {
			args = append(args, "--border")
		}
	}
	if query != "" {
		args = append(args, "--query="+query)
	}
	return args
}

func configEnv(cfg Config) map[string]string {
	b := func(v bool) string {
		if v {
			return "1"
		}
		return "0"
	}
	env := map[string]string{
		"FCB_HEIGHT":               cfg.Height,
		"FCB_LAYOUT":               cfg.Layout,
		"FCB_BORDER":               b(cfg.Border),
		"FCB_TMUX":                 b(cfg.Tmux),
		"FCB_TMUX_OPTS":            cfg.TmuxOpts,
		"FCB_SHOW_HIDDEN":          b(cfg.ShowHidden),
		"FCB_COLOR":                b(cfg.Color),
		"FCB_DIRS_FIRST":           b(cfg.DirsFirst),
		"FCB_SHOW_SIZE":            b(cfg.ShowSize),
		"FCB_SELECTION_FEEDBACK":   b(cfg.SelectionFeedback),
		"FCB_MAXDEPTH":             fmt.Sprint(cfg.MaxDepth),
		"FCB_SCAN_SUBDIRS":         b(cfg.ScanSubdirs),
		"FCB_SUBDIRS_DEPTH":        fmt.Sprint(cfg.SubdirsDepth),
		"FCB_FIND_TYPE":            cfg.FindType,
		"FCB_FILTER":               cfg.Filter,
		"FCB_EXCLUDE":              cfg.Exclude,
		"FCB_FILTER_SETS_ACTIVE":   cfg.FilterSetsActive,
		"FCB_SOURCE":               cfg.Source,
		"FCB_IGNORE_JUNK":          b(cfg.IgnoreJunk),
		"FCB_JUNK":                 cfg.Junk,
		"FCB_GITIGNORE":            b(cfg.Gitignore),
		"FCB_KIND_FILTER":          cfg.KindFilter,
		"FCB_NAVIGATION":           b(cfg.Navigation),
		"FCB_PREVIEW":              b(cfg.Preview),
		"FCB_PREVIEW_FILE":         cfg.PreviewFile,
		"FCB_PREVIEW_DIR":          cfg.PreviewDir,
		"FCB_PREVIEW_BINARY":       cfg.PreviewBinary,
		"FCB_PATH_WIDTH":           cfg.PathWidth,
		"FCB_PATH_MARGIN":          fmt.Sprint(cfg.PathMargin),
		"FCB_PATH_TILDE":           b(cfg.PathTilde),
		"FCB_SHOW_TITLE":           b(cfg.ShowTitle),
		"FCB_SHOW_FULL_PATH":       b(cfg.ShowFullPath),
		"FCB_INSERT_FULL_PATH":     b(cfg.InsertFullPath),
		"FCB_HELP":                 cfg.Help,
		"FCB_BOOKMARKS":            cfg.Bookmarks,
		"FCB_BIND_KEY":             cfg.BindKey,
		"FCB_BIND_TOGGLE_HIDDEN":   cfg.BindToggleHidden,
		"FCB_BIND_TOGGLE_SUBDIRS":  cfg.BindToggleSubdirs,
		"FCB_BIND_TOGGLE_PREVIEW":  cfg.BindTogglePreview,
		"FCB_BIND_FLIP_PREVIEW":    cfg.BindFlipPreview,
		"FCB_BIND_TOGGLE_SIZE":     cfg.BindToggleSize,
		"FCB_BIND_TOGGLE_HEIGHT":   cfg.BindToggleHeight,
		"FCB_BIND_KIND_FILTER":     cfg.BindKindFilter,
		"FCB_BIND_SETS_CYCLE":      cfg.BindSetsCycle,
		"FCB_BIND_TOGGLE_NAV":      cfg.BindToggleNav,
		"FCB_BIND_HELP":            cfg.BindHelp,
		"FCB_BIND_SELECT_ALL":      cfg.BindSelectAll,
		"FCB_BIND_DESELECT_ALL":    cfg.BindDeselectAll,
		"FCB_BIND_TOP":             cfg.BindTop,
		"FCB_BIND_BOTTOM":          cfg.BindBottom,
		"FCB_BIND_DESCEND":         cfg.BindDescend,
		"FCB_BIND_ASCEND":          cfg.BindAscend,
		"FCB_BIND_TOGGLE_MARK":     cfg.BindToggleMark,
		"FCB_BIND_TOGGLE_MARK_UP":  cfg.BindToggleMarkUp,
		"FCB_BIND_BOOKMARK_ADD":    cfg.BindBookmarkAdd,
		"FCB_BIND_BOOKMARK_REMOVE": cfg.BindBookmarkRemove,
		"FCB_BIND_BOOKMARKS":       cfg.BindBookmarks,
	}
	for name, patterns := range cfg.FilterSets {
		env["FCB_FILTER_SET_"+name] = strings.Join(patterns, ", ")
	}
	return env
}

func buildFzfEnv(st *State, dir string) []string {
	envMap := map[string]string{}
	var order []string
	for _, kv := range os.Environ() {
		if k, v, ok := strings.Cut(kv, "="); ok {
			if _, seen := envMap[k]; !seen {
				order = append(order, k)
			}
			envMap[k] = v
		}
	}
	set := func(k, v string) {
		if _, seen := envMap[k]; !seen {
			order = append(order, k)
		}
		envMap[k] = v
	}
	for k, v := range effectiveSettings(st.Config) {
		set(k, v)
	}
	set("FCB_SESSION_DIR", dir)
	out := make([]string, 0, len(order))
	for _, k := range order {
		out = append(out, k+"="+envMap[k])
	}
	return out
}

type pickResult struct {
	Dir string
	RC  int
	Out string
}

func exitCodeOf(err error) int {
	if err == nil {
		return 0
	}
	if ee, ok := err.(*exec.ExitError); ok {
		if code := ee.ExitCode(); code >= 0 {
			return code
		}
	}
	return 130
}

func executePicker(cfg Config, roots []string, prefix string) (*pickResult, func(), error) {
	dir, err := os.MkdirTemp("", "fzf-complete-*")
	if err != nil {
		return nil, nil, err
	}
	cleanup := func() { _ = os.RemoveAll(dir) }
	st := newStateRoots(cfg, roots, prefix)
	if err := saveState(dir, st); err != nil {
		cleanup()
		return nil, nil, err
	}
	updatePromptFile(dir, st)
	_ = os.WriteFile(dir+"/selset", nil, 0o600)
	exe := executablePath()
	height := cfg.Height
	if height == "" {
		height = "--height=50%"
	}
	query := ""
	rc := 130
	out := ""
	for {
		if latest, err := loadState(dir); err == nil {
			st = latest
		}
		updatePromptFile(dir, st)
		rows, err := scanAndRender(st, dir)
		if err != nil {
			cleanup()
			return nil, nil, err
		}
		args := buildFzfArgs(st, dir, exe, height, query)
		cmd := exec.Command("fzf", args...)
		cmd.Stdin = strings.NewReader(rows)
		var stdout strings.Builder
		cmd.Stdout = &stdout
		cmd.Stderr = os.Stderr
		cmd.Env = buildFzfEnv(st, dir)
		err = cmd.Run()
		if err != nil {
			if _, ok := err.(*exec.Error); ok && strings.Contains(err.Error(), "executable file not found") {
				fmt.Fprintln(os.Stderr, "fcb: fzf: command not found")
				cleanup()
				return nil, nil, err
			}
		}
		rc = exitCodeOf(err)
		out = stdout.String()
		if fileExists(dir + "/plugin") {
			name := strings.TrimSpace(readTextFile(dir + "/plugin"))
			_ = os.Remove(dir + "/plugin")
			if name != "" {
				st.Plugin = name
				if latest, err := loadState(dir); err == nil {
					latest.Plugin = name
					st = latest
				}
				// Persist the new plugin so the next loop iteration, which
				// reloads state from disk, keeps it.
				_ = saveState(dir, st)
			}
			if data, err := os.ReadFile(dir + "/query"); err == nil {
				query = string(data)
				_ = os.Remove(dir + "/query")
			} else {
				query = ""
			}
			continue
		}
		if fileExists(dir + "/height") {
			_ = os.Remove(dir + "/height")
			if data, err := os.ReadFile(dir + "/query"); err == nil {
				query = string(data)
			} else {
				query = ""
			}
			if heightOption(height) == "--height=100%" {
				height = cfg.Height
				if height == "" {
					height = "--height=50%"
				}
			} else {
				height = "--height=100%"
			}
			continue
		}
		break
	}
	return &pickResult{Dir: dir, RC: rc, Out: out}, cleanup, nil
}

func selectedPaths(dir, out string) []string {
	if st, err := loadState(dir); err == nil && st.Plugin == "rg" && st.Mode != "bookmarks" {
		return selectedRGPaths(dir, out)
	}
	pickedData, _ := os.ReadFile(dir + "/picked")
	if strings.TrimSpace(string(pickedData)) != "" {
		var paths []string
		for _, line := range nonemptyLines(string(pickedData)) {
			parts := strings.SplitN(line, "\t", 2)
			if len(parts) == 2 {
				paths = append(paths, parts[1])
			} else {
				paths = append(paths, line)
			}
		}
		return paths
	}
	entries, _ := readEntries(dir)
	var paths []string
	for _, line := range strings.Split(out, "\n") {
		cleaned := strings.Map(func(r rune) rune {
			if r == ' ' || r == '\t' || r == '\r' || r == '\n' {
				return -1
			}
			return r
		}, line)
		if cleaned == "" {
			continue
		}
		idx, err := strconv.Atoi(cleaned)
		if err != nil {
			continue
		}
		if e, ok := findEntry(entries, idx); ok {
			paths = append(paths, e.Path)
		} else if e, ok := entryAt(entries, idx); ok {
			paths = append(paths, e.Path)
		}
	}
	return paths
}
