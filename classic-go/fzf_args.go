package main

import (
	"os"
	"strings"
)

func readTextFile(path string) string {
	data, err := os.ReadFile(path)
	if err != nil {
		return ""
	}
	return string(data)
}

func heightOption(height string) string {
	if height == "" {
		return "--height=50%"
	}
	if strings.HasPrefix(height, "--height=") {
		return height
	}
	return "--height=" + height
}

func appendLayout(args []string, cfg Config, height string) []string {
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
	return args
}

// previewFlipWindow returns the same preview window spec on the opposite
// side: right to down, down to right, left to up, up to left.
func previewFlipWindow(window string) string {
	window = strings.TrimPrefix(window, "--preview-window=")
	for _, pair := range [][2]string{{"right", "down"}, {"down", "right"}, {"left", "up"}, {"up", "left"}} {
		if window == pair[0] {
			return pair[1]
		}
		for _, sep := range []string{":", ","} {
			if strings.HasPrefix(window, pair[0]+sep) {
				return pair[1] + window[len(pair[0]):]
			}
		}
	}
	return ""
}

func appendPreviewFlipBind(binds []string, cfg Config, window string) []string {
	if cfg.BindFlipPreview == "" {
		return binds
	}
	flipped := previewFlipWindow(window)
	if flipped == "" {
		return binds
	}
	return append(binds, cfg.BindFlipPreview+":change-preview-window("+window+"|"+flipped+")")
}

// appendPluginSwitchBinds adds the in-session plugin cycle and picker binds
// when the configured plugin list can switch to another plugin.
func appendPluginSwitchBinds(binds []string, cfg Config, exe, current string) []string {
	if cfg.Plugins == "" {
		return binds
	}
	var list []string
	for _, p := range strings.Fields(cfg.Plugins) {
		if p != "" && isBuiltinPlugin(p) {
			list = append(list, p)
		}
	}
	if len(list) == 1 && list[0] != "fs" {
		list = append(list, "fs")
	}
	canSwitch := false
	for _, p := range list {
		if p != current {
			canSwitch = true
			break
		}
	}
	if !canSwitch {
		return binds
	}
	if cfg.BindPluginCycle != "" {
		binds = append(binds, cfg.BindPluginCycle+":execute-silent("+actionQuote(exe)+" __plugin cycle {q})+abort")
	}
	if cfg.BindPluginPicker != "" {
		binds = append(binds, cfg.BindPluginPicker+":execute("+actionQuote(exe)+" __plugin picker)+transform("+actionQuote(exe)+" __plugin check)")
	}
	return binds
}

func buildRGArgs(st *State, dir, exe, height, query string) []string {
	cfg := st.Config
	args := []string{
		"--multi",
		"--delimiter=\t",
		"--accept-nth=3",
		"--with-nth=1,2",
		"--nth=2",
		"--prompt", "rg> ",
		"--separator=",
		"--info=inline-right",
	}
	if cfg.MatchColor != "" {
		args = append(args, "--color=hl:"+cfg.MatchColor+",hl+:"+cfg.MatchColor)
	}
	args = append(args, "--preview", actionQuote(exe)+" __preview {3}")
	window := cfg.RgPreviewWindow
	if window == "" {
		window = defaultRgPreviewWindow
	}
	if !cfg.RgPreview {
		window += ":hidden"
	}
	args = append(args, "--preview-window", window)
	if rgColorOn(cfg) {
		args = append(args, "--ansi")
	}
	if cfg.RgInfo {
		args = append(args, "--info-command", actionQuote(exe)+" __info")
	} else {
		args = append(args, "--info=hidden")
	}
	if cfg.RgLive {
		args = append(args, "--disabled")
		if cfg.RgPattern != "" {
			args = append(args, "--query="+cfg.RgPattern)
		}
	}
	rb := actionQuote(exe) + " __reload"
	var binds []string
	if cfg.RgLive {
		binds = append(binds, "change:reload("+rb+" rglive {q})")
	}
	if cfg.BindRgReload != "" {
		binds = append(binds, cfg.BindRgReload+":reload("+rb+" list)")
	}
	if cfg.BindRgPrompt != "" {
		binds = append(binds, cfg.BindRgPrompt+":execute("+actionQuote(exe)+" __rg-prompt)+reload("+rb+" list)+clear-query+first")
	}
	if cfg.BindRgPreview != "" {
		binds = append(binds, cfg.BindRgPreview+":toggle-preview")
	}
	if cfg.BindRgContext != "" {
		binds = append(binds, cfg.BindRgContext+":execute-silent("+rb+" rg-context)+reload("+rb+" list)")
	}
	if cfg.BindRgOnePerFile != "" {
		binds = append(binds, cfg.BindRgOnePerFile+":execute-silent("+rb+" rg-one-per-file)+reload("+rb+" list)")
	}
	if cfg.BindToggleGitignore != "" {
		binds = append(binds, cfg.BindToggleGitignore+":execute-silent("+rb+" toggle-gitignore)+reload("+rb+" list)")
	}
	binds = appendPreviewFlipBind(binds, cfg, window)
	binds = appendPluginSwitchBinds(binds, cfg, exe, "rg")
	for _, b := range binds {
		args = append(args, "--bind", b)
	}
	args = appendLayout(args, cfg, height)
	if query != "" {
		args = append(args, "--query="+query)
	}
	return args
}

func buildFzfArgs(st *State, dir, exe, height, query string) []string {
	cfg := st.Config
	plugin := st.Plugin
	if plugin == "" {
		plugin = "fs"
	}
	if plugin == "rg" && st.Mode != "bookmarks" && st.ActiveSource == "" {
		return buildRGArgs(st, dir, exe, height, query)
	}
	args := []string{
		"--multi",
		"--delimiter=\t",
		"--accept-nth=4",
		"--prompt", "> ",
		"--separator=",
		"--info=inline-right",
	}
	if cfg.Color || rgColorOn(cfg) {
		args = append(args, "--ansi")
	}
	if st.ShowSize {
		args = append(args, "--with-nth=1,2,3")
	} else {
		args = append(args, "--with-nth=1,3")
	}
	if cfg.MatchColor != "" {
		args = append(args, "--color=hl:"+cfg.MatchColor+",hl+:"+cfg.MatchColor)
	}
	args = append(args,
		"--preview", actionQuote(exe)+" __preview {4}",
		"--info-command", actionQuote(exe)+" __info",
	)
	previewWindow := defaultFSPreviewWindow
	if !cfg.Preview {
		previewWindow += ":hidden"
	}
	args = append(args, "--preview-window", previewWindow)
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
	if cfg.BindToggleGitignore != "" {
		binds = append(binds, cfg.BindToggleGitignore+":reload("+rb+" toggle-gitignore)+top")
	}
	if cfg.BindToggleSubdirs != "" {
		binds = append(binds, cfg.BindToggleSubdirs+":reload("+rb+" toggle-subdirs)+top")
	}
	if cfg.BindTogglePreview != "" {
		binds = append(binds, cfg.BindTogglePreview+":toggle-preview")
	}
	if cfg.BindTogglePreviewZoom != "" {
		binds = append(binds, cfg.BindTogglePreviewZoom+":transform("+actionQuote(exe)+" __zoom)")
	}
	binds = appendPreviewFlipBind(binds, cfg, previewWindow)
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
	if plugin == "git" && cfg.BindGitUntracked != "" {
		binds = append(binds, cfg.BindGitUntracked+":reload("+rb+" git-untracked)+first")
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
		binds = append(binds, cfg.BindBookmarks+":transform("+bm+" toggle)")
	}
	if cfg.BindHistory != "" {
		binds = append(binds, cfg.BindHistory+":execute("+hist+" pick)+transform("+hist+" check)")
	}
	leaderOn := cfg.Leader != "" && cfg.LeaderBindings != ""
	if cfg.BindBookmarks != "" && !leaderOn {
		binds = append(binds,
			"enter:transform("+bm+" enter {4})",
			"esc:transform("+bm+" escape || echo abort)",
		)
	}
	if leaderOn {
		keys := actionQuote(exe) + " __keys"
		binds = append(binds,
			cfg.Leader+":execute-silent("+keys+" start {q})+change-prompt(Leader> )+clear-query+disable-search",
			"change:transform("+keys+" change {q})",
			"enter:transform("+keys+" enter {4})",
			"esc:transform("+keys+" escape)",
		)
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
		binds = append(binds, ascendKey+":execute-silent(printf %s {4} > '"+dir+"/sel')+transform("+rb+" ascend)")
	}
	if plugin == "fs" || plugin == "git" {
		binds = append(binds, "load:transform("+actionQuote(exe)+" __cursor load)")
	}
	binds = appendPluginSwitchBinds(binds, cfg, exe, plugin)
	if cfg.BindRgJump != "" && plugin != "rg" {
		binds = append(binds, cfg.BindRgJump+":execute-silent("+actionQuote(exe)+" __plugin select rg {q})+abort")
	}
	if len(cfg.Sources) > 0 && (plugin == "fs" || plugin == "git") {
		src := actionQuote(exe) + " __source"
		if cfg.BindSourceToggle != "" {
			binds = append(binds, cfg.BindSourceToggle+":execute-silent("+src+" toggle)+reload("+rb+" list)+clear-query+first")
		}
		if cfg.BindSourceCycle != "" {
			binds = append(binds, cfg.BindSourceCycle+":execute-silent("+src+" cycle)+reload("+rb+" list)+clear-query+first")
		}
		if cfg.BindSourcePicker != "" {
			binds = append(binds, cfg.BindSourcePicker+":execute("+src+" picker)+transform("+src+" check)")
		}
	}
	if cfg.BindHelp != "" {
		type label struct{ key, label string }
		labels := []label{
			{"TOGGLE_HIDDEN", "hidden"},
			{"TOGGLE_GITIGNORE", "gitignore"},
			{"TOGGLE_SUBDIRS", "subdirs"},
			{"TOGGLE_PREVIEW", "preview"},
			{"TOGGLE_PREVIEW_ZOOM", "zoom"},
			{"FLIP_PREVIEW", "preview-pos"},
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
			{"GIT_UNTRACKED", "untracked"},
		}
		values := map[string]string{
			"TOGGLE_HIDDEN":       cfg.BindToggleHidden,
			"TOGGLE_GITIGNORE":    cfg.BindToggleGitignore,
			"TOGGLE_SUBDIRS":      cfg.BindToggleSubdirs,
			"TOGGLE_PREVIEW":      cfg.BindTogglePreview,
			"TOGGLE_PREVIEW_ZOOM": cfg.BindTogglePreviewZoom,
			"FLIP_PREVIEW":        cfg.BindFlipPreview,
			"TOGGLE_SIZE":         cfg.BindToggleSize,
			"TOGGLE_HEIGHT":       cfg.BindToggleHeight,
			"TOGGLE_NAV":          cfg.BindToggleNav,
			"KIND_FILTER":         cfg.BindKindFilter,
			"SETS_CYCLE":          cfg.BindSetsCycle,
			"SELECT_ALL":          cfg.BindSelectAll,
			"DESELECT_ALL":        cfg.BindDeselectAll,
			"TOGGLE_MARK":         cfg.BindToggleMark,
			"BOOKMARK_ADD":        cfg.BindBookmarkAdd,
			"BOOKMARK_REMOVE":     cfg.BindBookmarkRemove,
			"BOOKMARKS":           cfg.BindBookmarks,
			"HISTORY":             cfg.BindHistory,
			"TOP":                 cfg.BindTop,
			"BOTTOM":              cfg.BindBottom,
			"GIT_UNTRACKED":       cfg.BindGitUntracked,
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
	args = appendLayout(args, cfg, height)
	if query != "" {
		args = append(args, "--query="+query)
	}
	return args
}
