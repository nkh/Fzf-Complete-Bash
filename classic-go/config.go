package main

import (
	"bufio"
	"fmt"
	"os"
	"path/filepath"
	"regexp"
	"strconv"
	"strings"
)

// Config holds the classic fzf-complete options from the main branch.
type Config struct {
	Height            string              `json:"height"`
	Layout            string              `json:"layout"`
	Border            bool                `json:"border"`
	Tmux              bool                `json:"tmux"`
	TmuxOpts          string              `json:"tmux_opts"`
	ShowHidden        bool                `json:"show_hidden"`
	Color             bool                `json:"color"`
	DirsFirst         bool                `json:"dirs_first"`
	ShowSize          bool                `json:"show_size"`
	SelectionFeedback bool                `json:"selection_feedback"`
	MaxDepth          int                 `json:"max_depth"`
	ScanSubdirs       bool                `json:"scan_subdirs"`
	SubdirsDepth      int                 `json:"subdirs_depth"`
	FindType          string              `json:"find_type"`
	Filter            string              `json:"filter"`
	Exclude           string              `json:"exclude"`
	FilterSetsActive  string              `json:"filter_sets_active"`
	Source            string              `json:"source"`
	IgnoreJunk        bool                `json:"ignore_junk"`
	Junk              string              `json:"junk"`
	Gitignore         bool                `json:"gitignore"`
	KindFilter        string              `json:"kind_filter"`
	Navigation        bool                `json:"navigation"`
	Preview           bool                `json:"preview"`
	PreviewFile       string              `json:"preview_file"`
	PreviewDir        string              `json:"preview_dir"`
	PreviewBinary     string              `json:"preview_binary"`
	PathWidth         string              `json:"path_width"`
	PathMargin        int                 `json:"path_margin"`
	PathTilde         bool                `json:"path_tilde"`
	ShowTitle         bool                `json:"show_title"`
	ShowFullPath      bool                `json:"show_full_path"`
	InsertFullPath    bool                `json:"insert_full_path"`
	Help              string              `json:"help"`
	Bookmarks         string              `json:"bookmarks"`
	FilterSets        map[string][]string `json:"filter_sets"`

	Plugin             string            `json:"plugin"`
	Plugins            string            `json:"plugins"`
	StartRoots         string            `json:"start_roots"`
	SortMode           string            `json:"sort_mode"`
	GitUntracked       bool              `json:"git_untracked"`
	GitShowStatus      bool              `json:"git_show_status"`
	GitShowClean       bool              `json:"git_show_clean"`
	RgPattern          string            `json:"rg_pattern"`
	RgLive             bool              `json:"rg_live"`
	RgPath             string            `json:"rg_path"`
	RgCase             string            `json:"rg_case"`
	RgFixed            bool              `json:"rg_fixed"`
	RgWord             bool              `json:"rg_word"`
	RgGlob             string            `json:"rg_glob"`
	RgType             string            `json:"rg_type"`
	RgHidden           bool              `json:"rg_hidden"`
	RgNoIgnore         bool              `json:"rg_no_ignore"`
	RgFollow           bool              `json:"rg_follow"`
	RgMultiline        bool              `json:"rg_multiline"`
	RgMaxLines         int               `json:"rg_max_lines"`
	RgOnePerFile       bool              `json:"rg_one_per_file"`
	RgMaxCols          int               `json:"rg_max_cols"`
	RgExtraArgs        string            `json:"rg_extra_args"`
	RgBin              string            `json:"rg_bin"`
	RgColor            bool              `json:"rg_color"`
	RgColumn           bool              `json:"rg_column"`
	RgRelative         bool              `json:"rg_relative"`
	RgResultFormat     string            `json:"rg_result_format"`
	RgSeparator        string            `json:"rg_separator"`
	RgDedupe           bool              `json:"rg_dedupe"`
	RgPreview          bool              `json:"rg_preview"`
	RgPreviewWindow    string            `json:"rg_preview_window"`
	RgPreviewContext   int               `json:"rg_preview_context"`
	RgPreviewHighlight string            `json:"rg_preview_highlight"`
	RgInfo             bool              `json:"rg_info"`
	MatchColor         string            `json:"match_color"`
	SourceToggle       string            `json:"source_toggle"`
	Leader             string            `json:"leader"`
	LeaderBindings     string            `json:"leader_bindings"`
	ProjectConfig      bool              `json:"project_config"`
	ProjectConfigFile  string            `json:"project_config_file"`
	ProjectConfigRoot  bool              `json:"project_config_root"`
	Sources            map[string]string `json:"sources"`

	BindKey               string `json:"bind_key"`
	BindToggleHidden      string `json:"bind_toggle_hidden"`
	BindToggleSubdirs     string `json:"bind_toggle_subdirs"`
	BindTogglePreview     string `json:"bind_toggle_preview"`
	BindToggleSize        string `json:"bind_toggle_size"`
	BindToggleHeight      string `json:"bind_toggle_height"`
	BindKindFilter        string `json:"bind_kind_filter"`
	BindSetsCycle         string `json:"bind_sets_cycle"`
	BindToggleNav         string `json:"bind_toggle_nav"`
	BindHelp              string `json:"bind_help"`
	BindSelectAll         string `json:"bind_select_all"`
	BindDeselectAll       string `json:"bind_deselect_all"`
	BindTop               string `json:"bind_top"`
	BindBottom            string `json:"bind_bottom"`
	BindDescend           string `json:"bind_descend"`
	BindAscend            string `json:"bind_ascend"`
	BindToggleMark        string `json:"bind_toggle_mark"`
	BindToggleMarkUp      string `json:"bind_toggle_mark_up"`
	BindBookmarkAdd       string `json:"bind_bookmark_add"`
	BindBookmarkRemove    string `json:"bind_bookmark_remove"`
	BindBookmarks         string `json:"bind_bookmarks"`
	BindHistory           string `json:"bind_history"`
	BindToggleGitignore   string `json:"bind_toggle_gitignore"`
	BindTogglePreviewZoom string `json:"bind_toggle_preview_zoom"`
	BindFlipPreview       string `json:"bind_flip_preview"`
	PreviewZoomWindow     string `json:"preview_zoom_window"`
	BindGitUntracked      string `json:"bind_git_untracked"`
	BindRgReload          string `json:"bind_rg_reload"`
	BindRgPrompt          string `json:"bind_rg_prompt"`
	BindRgPreview         string `json:"bind_rg_preview"`
	BindRgContext         string `json:"bind_rg_context"`
	BindRgOnePerFile      string `json:"bind_rg_one_per_file"`
	BindRgJump            string `json:"bind_rg_jump"`
	RgJumpClearQuery      bool   `json:"rg_jump_clear_query"`
	BindSourceToggle      string `json:"bind_source_toggle"`
	BindSourceCycle       string `json:"bind_source_cycle"`
	BindSourcePicker      string `json:"bind_source_picker"`
	BindPluginCycle       string `json:"bind_plugin_cycle"`
	BindPluginPicker      string `json:"bind_plugin_picker"`
}

func defaultConfig() Config {
	home, _ := os.UserHomeDir()
	xdgData := os.Getenv("XDG_DATA_HOME")
	if xdgData == "" {
		xdgData = filepath.Join(home, ".local", "share")
	}
	return Config{
		Height:                "--height=50%",
		Layout:                "reverse",
		Border:                false,
		Tmux:                  false,
		TmuxOpts:              "-p 80%,60%",
		ShowHidden:            true,
		Color:                 true,
		DirsFirst:             true,
		ShowSize:              false,
		SelectionFeedback:     true,
		MaxDepth:              1,
		ScanSubdirs:           false,
		SubdirsDepth:          5,
		FindType:              "fdl",
		IgnoreJunk:            true,
		Junk:                  ".git node_modules",
		Gitignore:             true,
		KindFilter:            "all",
		Navigation:            true,
		Preview:               true,
		PreviewBinary:         "file -- {}; stat -- {}",
		PathWidth:             "auto",
		PathMargin:            24,
		PathTilde:             true,
		ShowTitle:             true,
		ShowFullPath:          false,
		InsertFullPath:        false,
		Bookmarks:             filepath.Join(xdgData, "fzf-complete", "bookmarks"),
		FilterSets:            map[string][]string{},
		Sources:               map[string]string{},
		Plugin:                "",
		SortMode:              "mtime",
		GitUntracked:          true,
		GitShowStatus:         true,
		GitShowClean:          true,
		RgCase:                "smart",
		RgMaxCols:             240,
		RgOnePerFile:          true,
		RgBin:                 "rg",
		RgColor:               true,
		RgColumn:              true,
		RgRelative:            true,
		RgResultFormat:        "path",
		RgSeparator:           ":",
		RgDedupe:              true,
		RgPreview:             true,
		RgPreviewWindow:       defaultRgPreviewWindow,
		RgPreviewContext:      10,
		RgPreviewHighlight:    "bat",
		RgInfo:                true,
		MatchColor:            "#FE9F14",
		PreviewZoomWindow:     defaultPreviewZoomWindow,
		ProjectConfig:         true,
		ProjectConfigFile:     ".fcb.conf",
		RgJumpClearQuery:      true,
		BindKey:               `\C-f`,
		BindToggleHidden:      "alt-.",
		BindToggleSubdirs:     "alt-d",
		BindTogglePreview:     "alt-v",
		BindToggleSize:        "alt-s",
		BindToggleHeight:      "alt-f",
		BindKindFilter:        "alt-k",
		BindSetsCycle:         "alt-e",
		BindToggleNav:         "alt-n",
		BindHelp:              "alt-?",
		BindSelectAll:         "alt-a",
		BindDeselectAll:       "alt-A",
		BindTop:               "alt-t",
		BindBottom:            "alt-b",
		BindDescend:           "right",
		BindAscend:            "left",
		BindToggleMark:        "tab",
		BindToggleMarkUp:      "btab",
		BindBookmarkAdd:       "alt-m",
		BindBookmarkRemove:    "alt-r",
		BindBookmarks:         "alt-l,alt-'",
		BindHistory:           "alt-h",
		BindToggleGitignore:   "alt-i,alt-I",
		BindTogglePreviewZoom: "alt-z",
		BindFlipPreview:       "alt-x",
		BindGitUntracked:      "alt-u",
		BindRgReload:          "ctrl-r",
		BindRgPrompt:          "alt-/",
		BindRgPreview:         "alt-v",
		BindRgContext:         "alt-c",
		BindRgOnePerFile:      "alt-o",
		BindRgJump:            "alt-/",
		BindSourceToggle:      "alt-o",
		BindSourceCycle:       "alt-c",
		BindSourcePicker:      "alt-C",
		BindPluginCycle:       "alt-p",
		BindPluginPicker:      "alt-P",
	}
}

// ignoreStaleTemplateConfig drops an FCB_CONFIG value that names the shipped
// fcb-complete.conf template, like the Bash core does.
func ignoreStaleTemplateConfig(raw string) string {
	if raw == "" || strings.Contains(raw, ":") {
		return raw
	}
	if raw == "fcb-complete.conf" || strings.HasSuffix(raw, "/fcb-complete.conf") {
		return ""
	}
	return raw
}

func configPath() string {
	raw := ignoreStaleTemplateConfig(os.Getenv("FCB_CONFIG"))
	if raw != "" {
		for _, p := range strings.Split(raw, ":") {
			if p != "" {
				return p
			}
		}
	}
	home, _ := os.UserHomeDir()
	base := os.Getenv("XDG_CONFIG_HOME")
	if base == "" {
		base = filepath.Join(home, ".config")
	}
	return filepath.Join(base, "fzf-complete", "config")
}

// configPaths returns the config files to load, in order.
func configPaths() []string {
	raw := ignoreStaleTemplateConfig(os.Getenv("FCB_CONFIG"))
	if raw == "" {
		return []string{configPath()}
	}
	var out []string
	for _, p := range strings.Split(raw, ":") {
		if p != "" {
			out = append(out, p)
		}
	}
	if len(out) == 0 {
		return []string{configPath()}
	}
	return out
}

var assignRe = regexp.MustCompile(`^(?:export[ \t]+)?(FCB_[A-Za-z0-9_]+)=(.*)$`)

func loadConfig() (Config, error) {
	return loadConfigFor("")
}

func loadConfigFor(projectDir string) (Config, error) {
	cfg := defaultConfig()
	paths := configPaths()
	vars := envMap()
	for i, path := range paths {
		if i == 0 {
			// The executable creates its own config file when it is missing.
			_ = ensureConfigFileAt(path, false)
		}
		if err := parseConfigFile(&cfg, path, vars); err != nil {
			return cfg, err
		}
	}

	// Environment variables set before the load win over the config files.
	applyEnv := func() {
		for _, kv := range os.Environ() {
			key, value, ok := strings.Cut(kv, "=")
			if !ok {
				continue
			}
			if !strings.HasPrefix(key, "FCB_") {
				continue
			}
			if key == "FCB_CONFIG" {
				continue
			}
			applyConfigValue(&cfg, key, value)
		}
	}

	// Let environment switches control whether project config is read.
	applyEnv()

	// Project config: read after user config, before final environment overrides.
	if projectDir != "" && cfg.ProjectConfig {
		if p := findProjectConfig(projectDir, cfg); p != "" {
			if err := parseConfigFile(&cfg, p, vars); err != nil {
				return cfg, err
			}
		}
	}

	// Environment variables win over project config too.
	applyEnv()
	if cfg.Plugin == "" {
		for _, name := range strings.Fields(cfg.Plugins) {
			if isBuiltinPlugin(name) {
				cfg.Plugin = name
				break
			}
		}
	}
	if cfg.Plugin == "" {
		cfg.Plugin = "fs"
	}
	return cfg, nil
}

func findProjectConfig(dir string, cfg Config) string {
	name := cfg.ProjectConfigFile
	if name == "" {
		name = ".fcb.conf"
	}
	cur, err := filepath.Abs(dir)
	if err != nil {
		return ""
	}
	for {
		candidate := filepath.Join(cur, name)
		if info, err := os.Stat(candidate); err == nil && !info.IsDir() {
			return candidate
		}
		if !cfg.ProjectConfigRoot {
			return ""
		}
		parent := filepath.Dir(cur)
		if parent == cur {
			return ""
		}
		cur = parent
	}
}

func parseConfigFile(cfg *Config, path string, vars map[string]string) error {
	info, statErr := os.Stat(path)
	if statErr != nil {
		if os.IsNotExist(statErr) {
			return nil
		}
		return fmt.Errorf("config is not readable: %s", path)
	}
	if info.IsDir() {
		return fmt.Errorf("config is not readable: %s", path)
	}
	f, err := os.Open(path)
	if err != nil {
		return fmt.Errorf("config is not readable: %s", path)
	}
	defer f.Close()
	scanner := bufio.NewScanner(f)
	scanner.Buffer(make([]byte, 0, 64*1024), 1024*1024)
	lineNo := 0
	for scanner.Scan() {
		lineNo++
		line := strings.TrimSpace(scanner.Text())
		if line == "" || strings.HasPrefix(line, "#") {
			continue
		}
		m := assignRe.FindStringSubmatch(line)
		if m == nil {
			// Allow simple shell lines, but reject an obvious malformed assignment.
			if strings.HasPrefix(line, "FCB_") {
				return fmt.Errorf("invalid Bash syntax in config: %s:%d", path, lineNo)
			}
			continue
		}
		origKey, raw := m[1], m[2]
		value, err := evalConfigValue(raw, vars)
		if err != nil {
			return fmt.Errorf("%s:%d: %v", path, lineNo, err)
		}
		applyConfigValue(cfg, origKey, value)
		vars[origKey] = value
	}
	if err := scanner.Err(); err != nil {
		return fmt.Errorf("failed to load config: %s", path)
	}
	return nil
}

func envMap() map[string]string {
	m := make(map[string]string, len(os.Environ()))
	for _, kv := range os.Environ() {
		if k, v, ok := strings.Cut(kv, "="); ok {
			m[k] = v
		}
	}
	return m
}

func applyConfigValue(cfg *Config, key, value string) {
	setBool := func(v string) bool { return strings.TrimSpace(v) == "1" }
	setInt := func(v string, dst *int) {
		if n, err := strconv.Atoi(strings.TrimSpace(v)); err == nil {
			*dst = n
		}
	}
	switch key {
	case "FCB_HEIGHT":
		cfg.Height = value
	case "FCB_LAYOUT":
		cfg.Layout = value
	case "FCB_BORDER":
		cfg.Border = setBool(value)
	case "FCB_TMUX":
		cfg.Tmux = setBool(value)
	case "FCB_TMUX_OPTS":
		cfg.TmuxOpts = value
	case "FCB_SHOW_HIDDEN":
		cfg.ShowHidden = setBool(value)
	case "FCB_COLOR":
		cfg.Color = setBool(value)
	case "FCB_DIRS_FIRST":
		cfg.DirsFirst = setBool(value)
	case "FCB_SHOW_SIZE":
		cfg.ShowSize = setBool(value)
	case "FCB_SELECTION_FEEDBACK":
		cfg.SelectionFeedback = setBool(value)
	case "FCB_MAXDEPTH":
		setInt(value, &cfg.MaxDepth)
	case "FCB_SCAN_SUBDIRS":
		cfg.ScanSubdirs = setBool(value)
	case "FCB_SUBDIRS_DEPTH":
		setInt(value, &cfg.SubdirsDepth)
	case "FCB_FIND_TYPE":
		cfg.FindType = value
	case "FCB_FILTER":
		cfg.Filter = value
	case "FCB_EXCLUDE":
		cfg.Exclude = value
	case "FCB_FILTER_SETS_ACTIVE":
		cfg.FilterSetsActive = value
	case "FCB_SOURCE":
		cfg.Source = value
	case "FCB_IGNORE_JUNK":
		cfg.IgnoreJunk = setBool(value)
	case "FCB_JUNK":
		cfg.Junk = value
	case "FCB_GITIGNORE":
		cfg.Gitignore = setBool(value)
	case "FCB_KIND_FILTER":
		cfg.KindFilter = value
	case "FCB_NAVIGATION":
		cfg.Navigation = setBool(value)
	case "FCB_PREVIEW":
		cfg.Preview = setBool(value)
	case "FCB_PREVIEW_FILE":
		cfg.PreviewFile = value
	case "FCB_PREVIEW_DIR":
		cfg.PreviewDir = value
	case "FCB_PREVIEW_BINARY":
		cfg.PreviewBinary = value
	case "FCB_PATH_WIDTH":
		cfg.PathWidth = value
	case "FCB_PATH_MARGIN":
		setInt(value, &cfg.PathMargin)
	case "FCB_PATH_TILDE":
		cfg.PathTilde = setBool(value)
	case "FCB_SHOW_TITLE":
		cfg.ShowTitle = setBool(value)
	case "FCB_SHOW_FULL_PATH":
		cfg.ShowFullPath = setBool(value)
	case "FCB_INSERT_FULL_PATH":
		cfg.InsertFullPath = setBool(value)
	case "FCB_HELP":
		cfg.Help = value
	case "FCB_BOOKMARKS":
		cfg.Bookmarks = value
	case "FCB_BIND_KEY":
		cfg.BindKey = value
	case "FCB_BIND_TOGGLE_HIDDEN":
		cfg.BindToggleHidden = value
	case "FCB_BIND_TOGGLE_SUBDIRS":
		cfg.BindToggleSubdirs = value
	case "FCB_BIND_TOGGLE_PREVIEW":
		cfg.BindTogglePreview = value
	case "FCB_BIND_TOGGLE_SIZE":
		cfg.BindToggleSize = value
	case "FCB_BIND_TOGGLE_HEIGHT":
		cfg.BindToggleHeight = value
	case "FCB_BIND_KIND_FILTER":
		cfg.BindKindFilter = value
	case "FCB_BIND_SETS_CYCLE":
		cfg.BindSetsCycle = value
	case "FCB_BIND_TOGGLE_NAV":
		cfg.BindToggleNav = value
	case "FCB_BIND_HELP":
		cfg.BindHelp = value
	case "FCB_BIND_SELECT_ALL":
		cfg.BindSelectAll = value
	case "FCB_BIND_DESELECT_ALL":
		cfg.BindDeselectAll = value
	case "FCB_BIND_TOP":
		cfg.BindTop = value
	case "FCB_BIND_BOTTOM":
		cfg.BindBottom = value
	case "FCB_BIND_DESCEND":
		cfg.BindDescend = value
	case "FCB_BIND_ASCEND":
		cfg.BindAscend = value
	case "FCB_BIND_TOGGLE_MARK":
		cfg.BindToggleMark = value
	case "FCB_BIND_TOGGLE_MARK_UP":
		cfg.BindToggleMarkUp = value
	case "FCB_BIND_BOOKMARK_ADD":
		cfg.BindBookmarkAdd = value
	case "FCB_BIND_BOOKMARK_REMOVE":
		cfg.BindBookmarkRemove = value
	case "FCB_BIND_BOOKMARKS":
		cfg.BindBookmarks = value
	case "FCB_BIND_HISTORY":
		cfg.BindHistory = value
	case "FCB_PLUGIN":
		cfg.Plugin = value
	case "FCB_PLUGINS":
		cfg.Plugins = value
	case "FCB_START_ROOTS":
		cfg.StartRoots = value
	case "FCB_SORT_MODE":
		cfg.SortMode = value
	case "FCB_GIT_UNTRACKED":
		cfg.GitUntracked = setBool(value)
	case "FCB_GIT_SHOW_STATUS":
		cfg.GitShowStatus = setBool(value)
	case "FCB_GIT_SHOW_CLEAN":
		cfg.GitShowClean = setBool(value)
	case "FCB_RG_PATTERN":
		cfg.RgPattern = value
	case "FCB_RG_LIVE":
		cfg.RgLive = setBool(value)
	case "FCB_RG_PATH":
		cfg.RgPath = value
	case "FCB_RG_CASE":
		cfg.RgCase = value
	case "FCB_RG_FIXED":
		cfg.RgFixed = setBool(value)
	case "FCB_RG_WORD":
		cfg.RgWord = setBool(value)
	case "FCB_RG_GLOB":
		cfg.RgGlob = value
	case "FCB_RG_TYPE":
		cfg.RgType = value
	case "FCB_RG_HIDDEN":
		cfg.RgHidden = setBool(value)
	case "FCB_RG_NO_IGNORE":
		cfg.RgNoIgnore = setBool(value)
	case "FCB_RG_FOLLOW":
		cfg.RgFollow = setBool(value)
	case "FCB_RG_MULTILINE":
		cfg.RgMultiline = setBool(value)
	case "FCB_RG_MAX_LINES":
		setInt(value, &cfg.RgMaxLines)
	case "FCB_RG_ONE_PER_FILE":
		cfg.RgOnePerFile = setBool(value)
	case "FCB_RG_MAX_COLS":
		setInt(value, &cfg.RgMaxCols)
	case "FCB_RG_EXTRA_ARGS":
		cfg.RgExtraArgs = value
	case "FCB_RG_BIN":
		cfg.RgBin = value
	case "FCB_RG_COLOR":
		cfg.RgColor = setBool(value)
	case "FCB_RG_COLUMN":
		cfg.RgColumn = setBool(value)
	case "FCB_RG_RELATIVE":
		cfg.RgRelative = setBool(value)
	case "FCB_RG_RESULT_FORMAT":
		cfg.RgResultFormat = value
	case "FCB_RG_SEPARATOR":
		cfg.RgSeparator = value
	case "FCB_RG_DEDUPE":
		cfg.RgDedupe = setBool(value)
	case "FCB_RG_PREVIEW":
		cfg.RgPreview = setBool(value)
	case "FCB_RG_PREVIEW_WINDOW":
		cfg.RgPreviewWindow = value
	case "FCB_RG_PREVIEW_CONTEXT":
		setInt(value, &cfg.RgPreviewContext)
	case "FCB_RG_PREVIEW_HIGHLIGHT":
		cfg.RgPreviewHighlight = value
	case "FCB_RG_INFO":
		cfg.RgInfo = setBool(value)
	case "FCB_MATCH_COLOR":
		cfg.MatchColor = value
	case "FCB_SOURCE_TOGGLE":
		cfg.SourceToggle = value
	case "FCB_LEADER":
		cfg.Leader = value
	case "FCB_LEADER_BINDINGS":
		cfg.LeaderBindings = value
	case "FCB_PROJECT_CONFIG":
		cfg.ProjectConfig = setBool(value)
	case "FCB_PROJECT_CONFIG_FILE":
		cfg.ProjectConfigFile = value
	case "FCB_PROJECT_CONFIG_ROOT":
		cfg.ProjectConfigRoot = setBool(value)
	case "FCB_BIND_TOGGLE_GITIGNORE":
		cfg.BindToggleGitignore = value
	case "FCB_BIND_TOGGLE_PREVIEW_ZOOM":
		cfg.BindTogglePreviewZoom = value
	case "FCB_BIND_FLIP_PREVIEW":
		cfg.BindFlipPreview = value
	case "FCB_PREVIEW_ZOOM_WINDOW":
		cfg.PreviewZoomWindow = value
	case "FCB_BIND_GIT_UNTRACKED":
		cfg.BindGitUntracked = value
	case "FCB_RG_BIND_RELOAD":
		cfg.BindRgReload = value
	case "FCB_RG_BIND_PROMPT":
		cfg.BindRgPrompt = value
	case "FCB_RG_BIND_PREVIEW":
		cfg.BindRgPreview = value
	case "FCB_RG_BIND_CONTEXT":
		cfg.BindRgContext = value
	case "FCB_RG_BIND_ONE_PER_FILE":
		cfg.BindRgOnePerFile = value
	case "FCB_BIND_RG_JUMP", "FCB_RG_JUMP_BIND":
		cfg.BindRgJump = value
	case "FCB_RG_JUMP_CLEAR_QUERY":
		cfg.RgJumpClearQuery = setBool(value)
	case "FCB_BIND_SOURCE_TOGGLE":
		cfg.BindSourceToggle = value
	case "FCB_BIND_SOURCE_CYCLE":
		cfg.BindSourceCycle = value
	case "FCB_BIND_SOURCE_PICKER":
		cfg.BindSourcePicker = value
	case "FCB_BIND_PLUGIN_CYCLE":
		cfg.BindPluginCycle = value
	case "FCB_BIND_PLUGIN_PICKER":
		cfg.BindPluginPicker = value
	default:
		if strings.HasPrefix(key, "FCB_FILTER_SET_") {
			name := strings.TrimPrefix(key, "FCB_FILTER_SET_")
			if name != "" {
				cfg.FilterSets[name] = splitCommaList(value)
			}
		} else if strings.HasPrefix(key, "FCB_SOURCES_") {
			name := strings.TrimPrefix(key, "FCB_SOURCES_")
			if name != "" {
				cfg.Sources[name] = value
			}
		}
	}
}

func splitCommaList(v string) []string {
	var out []string
	for _, part := range strings.Split(v, ",") {
		part = strings.TrimSpace(part)
		if part != "" {
			out = append(out, part)
		}
	}
	return out
}

// evalConfigValue parses the simple Bash assignments used by the classic
// config: quotes, comments, ~, $VAR, ${VAR:-default}, and $((arithmetic)).
func evalConfigValue(raw string, vars map[string]string) (string, error) {
	raw = strings.TrimSpace(raw)
	if raw == "" {
		return "", nil
	}

	// Trim an unquoted trailing comment.
	var b strings.Builder
	quote := byte(0)
	escaped := false
	for i := 0; i < len(raw); i++ {
		c := raw[i]
		if escaped {
			b.WriteByte(c)
			escaped = false
			continue
		}
		if quote == '\'' {
			b.WriteByte(c)
			if c == '\'' {
				quote = 0
			}
			continue
		}
		if c == '\\' {
			b.WriteByte(c)
			escaped = true
			continue
		}
		if c == '"' && quote != '\'' {
			if quote == '"' {
				quote = 0
			} else {
				quote = '"'
			}
			b.WriteByte(c)
			continue
		}
		if c == '\'' && quote == 0 {
			quote = '\''
			b.WriteByte(c)
			continue
		}
		if c == '#' && quote == 0 && (i == 0 || raw[i-1] == ' ' || raw[i-1] == '\t') {
			break
		}
		b.WriteByte(c)
	}
	value := strings.TrimSpace(b.String())
	if value == "" {
		return "", nil
	}

	// Reject the legacy unquoted values with spaces or globs. They look like
	// shell syntax and were never valid in the classic template.
	if value[0] != '\'' && value[0] != '"' && value[0] != '$' && value[0] != '~' {
		if strings.ContainsAny(value, " \t, *?[") {
			return "", fmt.Errorf("unquoted value contains shell metacharacters; quote it")
		}
	}
	if hasUnbalancedParen(value) {
		return "", fmt.Errorf("invalid Bash syntax")
	}

	out, err := expandConfigString(value, vars)
	if err != nil {
		return "", err
	}
	return out, nil
}

func hasUnbalancedParen(v string) bool {
	depth := 0
	quote := byte(0)
	escaped := false
	for i := 0; i < len(v); i++ {
		c := v[i]
		if escaped {
			escaped = false
			continue
		}
		if quote == '\'' {
			if c == '\'' {
				quote = 0
			}
			continue
		}
		if quote == '"' {
			if c == '\\' {
				escaped = true
			} else if c == '"' {
				quote = 0
			}
			continue
		}
		if c == '\\' {
			escaped = true
			continue
		}
		if c == '\'' || c == '"' {
			quote = c
			continue
		}
		if c == '(' {
			depth++
		} else if c == ')' {
			depth--
			if depth < 0 {
				return true
			}
		}
	}
	return depth != 0
}

func expandConfigString(s string, vars map[string]string) (string, error) {
	var out strings.Builder
	i := 0
	for i < len(s) {
		c := s[i]
		if c == '\'' {
			j := strings.IndexByte(s[i+1:], '\'')
			if j < 0 {
				out.WriteString(s[i+1:])
				break
			}
			out.WriteString(s[i+1 : i+1+j])
			i += j + 2
			continue
		}
		if c == '"' {
			i++
			for i < len(s) {
				if s[i] == '"' {
					i++
					break
				}
				if s[i] == '\\' && i+1 < len(s) {
					next := s[i+1]
					if strings.ContainsRune("$\"\\`", rune(next)) {
						out.WriteByte(next)
						i += 2
						continue
					}
				}
				if s[i] == '$' {
					val, n, err := expandDollar(s[i:], vars)
					if err != nil {
						return "", err
					}
					if n > 0 {
						out.WriteString(val)
						i += n
						continue
					}
				}
				out.WriteByte(s[i])
				i++
			}
			continue
		}
		if c == '\\' && i+1 < len(s) {
			out.WriteByte(s[i+1])
			i += 2
			continue
		}
		if c == '~' && out.Len() == 0 && (i+1 == len(s) || s[i+1] == '/') {
			out.WriteString(vars["HOME"])
			i++
			continue
		}
		if c == '$' {
			val, n, err := expandDollar(s[i:], vars)
			if err != nil {
				return "", err
			}
			if n > 0 {
				out.WriteString(val)
				i += n
				continue
			}
		}
		out.WriteByte(c)
		i++
	}
	return out.String(), nil
}

var varNameRe = regexp.MustCompile(`^[A-Za-z_][A-Za-z0-9_]*`)

func expandDollar(s string, vars map[string]string) (string, int, error) {
	if len(s) < 2 || s[0] != '$' {
		return "", 0, nil
	}
	if strings.HasPrefix(s, "$((") {
		end := strings.Index(s[3:], "))")
		if end < 0 {
			return "", 0, fmt.Errorf("invalid Bash syntax")
		}
		expr := s[3 : 3+end]
		n, err := evalArith(expr, vars)
		if err != nil {
			return "", 0, fmt.Errorf("invalid Bash syntax")
		}
		return strconv.FormatInt(n, 10), 3 + end + 2, nil
	}
	if s[1] == '{' {
		end := strings.IndexByte(s[2:], '}')
		if end < 0 {
			return "", 0, fmt.Errorf("invalid Bash syntax")
		}
		body := s[2 : 2+end]
		name := body
		val := vars[name]
		if idx := strings.Index(body, ":-"); idx >= 0 {
			name = body[:idx]
			val = vars[name]
			if val == "" {
				def, err := expandConfigString(body[idx+2:], vars)
				if err != nil {
					return "", 0, err
				}
				val = def
			}
		} else if idx := strings.IndexByte(body, '-'); idx > 0 {
			name = body[:idx]
			if v, ok := vars[name]; ok {
				val = v
			} else {
				def, err := expandConfigString(body[idx+1:], vars)
				if err != nil {
					return "", 0, err
				}
				val = def
			}
		}
		return val, 2 + end + 1, nil
	}
	m := varNameRe.FindString(s[1:])
	if m == "" {
		return "", 0, nil
	}
	return vars[m], 1 + len(m), nil
}

// Small integer arithmetic evaluator for $((...)) in config files.
type arithParser struct {
	s    string
	pos  int
	vars map[string]string
}

func evalArith(expr string, vars map[string]string) (int64, error) {
	p := &arithParser{s: strings.TrimSpace(expr), vars: vars}
	v, err := p.expr()
	if err != nil {
		return 0, err
	}
	p.skipSpace()
	if p.pos != len(p.s) {
		return 0, fmt.Errorf("arithmetic")
	}
	return v, nil
}

func (p *arithParser) skipSpace() {
	for p.pos < len(p.s) && (p.s[p.pos] == ' ' || p.s[p.pos] == '\t') {
		p.pos++
	}
}

func (p *arithParser) expr() (int64, error) {
	v, err := p.term()
	if err != nil {
		return 0, err
	}
	for {
		p.skipSpace()
		if p.pos >= len(p.s) || (p.s[p.pos] != '+' && p.s[p.pos] != '-') {
			return v, nil
		}
		op := p.s[p.pos]
		p.pos++
		r, err := p.term()
		if err != nil {
			return 0, err
		}
		if op == '+' {
			v += r
		} else {
			v -= r
		}
	}
}

func (p *arithParser) term() (int64, error) {
	v, err := p.factor()
	if err != nil {
		return 0, err
	}
	for {
		p.skipSpace()
		if p.pos >= len(p.s) || (p.s[p.pos] != '*' && p.s[p.pos] != '/') {
			return v, nil
		}
		op := p.s[p.pos]
		p.pos++
		r, err := p.factor()
		if err != nil {
			return 0, err
		}
		if op == '*' {
			v *= r
		} else {
			if r == 0 {
				return 0, fmt.Errorf("divide by zero")
			}
			v /= r
		}
	}
}

func (p *arithParser) factor() (int64, error) {
	p.skipSpace()
	if p.pos >= len(p.s) {
		return 0, fmt.Errorf("arithmetic")
	}
	if p.s[p.pos] == '(' {
		p.pos++
		v, err := p.expr()
		if err != nil {
			return 0, err
		}
		p.skipSpace()
		if p.pos >= len(p.s) || p.s[p.pos] != ')' {
			return 0, fmt.Errorf("arithmetic")
		}
		p.pos++
		return v, nil
	}
	if p.s[p.pos] == '-' {
		p.pos++
		v, err := p.factor()
		return -v, err
	}
	if p.s[p.pos] == '$' {
		// Simple $VAR in arithmetic.
		if m := varNameRe.FindString(p.s[p.pos+1:]); m != "" {
			p.pos += 1 + len(m)
			n, _ := strconv.ParseInt(strings.TrimSpace(p.vars[m]), 10, 64)
			return n, nil
		}
	}
	start := p.pos
	for p.pos < len(p.s) && p.s[p.pos] >= '0' && p.s[p.pos] <= '9' {
		p.pos++
	}
	if start == p.pos {
		m := varNameRe.FindString(p.s[p.pos:])
		if m == "" {
			return 0, fmt.Errorf("arithmetic")
		}
		p.pos += len(m)
		n, _ := strconv.ParseInt(strings.TrimSpace(p.vars[m]), 10, 64)
		return n, nil
	}
	return strconv.ParseInt(p.s[start:p.pos], 10, 64)
}
