package main

import (
	"fmt"
	"os"
	"path/filepath"
	"sort"
	"strings"
)

// defaultConfigTemplate is written when the config file does not exist yet.
// The executable carries its own template; no file next to the binary is
// needed.
const defaultConfigTemplate = `# fzf-complete config
# Path: ${XDG_CONFIG_HOME:-~/.config}/fzf-complete/config
# Exported FCB_* variables win over this file.
# Empty bind value = disabled.

# --- listing / pipeline ---
#FCB_HEIGHT=--height=50%
#FCB_LAYOUT=reverse
#FCB_BORDER=0
#FCB_TMUX=0
#FCB_TMUX_OPTS='-p 80%,60%'
#FCB_SHOW_HIDDEN=1
#FCB_MAXDEPTH=1
#FCB_SCAN_SUBDIRS=0
#FCB_SUBDIRS_DEPTH=5
#FCB_FIND_TYPE=fdl
#FCB_DIRS_FIRST=1
#FCB_COLOR=1
#FCB_FILTER=
#FCB_IGNORE_JUNK=1
#FCB_JUNK='.git node_modules'
#FCB_EXCLUDE=
#FCB_GITIGNORE=1
#FCB_KIND_FILTER=all
#FCB_SORT_MODE=mtime

# Named filter sets and custom sources:
#FCB_FILTER_SETS_ACTIVE=
#FCB_FILTER_SET_web='node_modules, dist, *.min.js'
#FCB_SOURCE=
#FCB_SOURCES_git='git ls-files -z | xargs -0 stat -c "%Y\t%s\tf\t%n"'
#FCB_SOURCE_TOGGLE=

# --- built-in plugins: fs git rg ---
#FCB_PLUGIN=fs
#FCB_PLUGINS='fs git rg'
#FCB_START_ROOTS=
#FCB_GIT_UNTRACKED=1
#FCB_GIT_SHOW_STATUS=1
#FCB_GIT_SHOW_CLEAN=1
#FCB_RG_PATTERN=
#FCB_RG_LIVE=0
#FCB_RG_PATH=
#FCB_RG_CASE=smart
#FCB_RG_ONE_PER_FILE=1
#FCB_RG_RESULT_FORMAT=path
#FCB_RG_SEPARATOR=:
#FCB_RG_PREVIEW=1
#FCB_RG_PREVIEW_WINDOW=down:50%:wrap
#FCB_RG_PREVIEW_HIGHLIGHT=bat
#FCB_RG_BIN=rg

# --- header / insert ---
#FCB_SHOW_TITLE=1
#FCB_SHOW_FULL_PATH=0
#FCB_INSERT_FULL_PATH=0
#FCB_PATH_WIDTH=auto
#FCB_PATH_MARGIN=24
#FCB_PATH_TILDE=1
#FCB_HELP=

# --- features ---
#FCB_PREVIEW=1
#FCB_PREVIEW_FILE=
#FCB_PREVIEW_DIR=
#FCB_PREVIEW_BINARY=
#FCB_NAVIGATION=1
#FCB_SELECTION_FEEDBACK=1
#FCB_SHOW_SIZE=0
#FCB_PREVIEW_ZOOM_WINDOW=right:85%:wrap
#FCB_LEADER=
#FCB_LEADER_BINDINGS=

# --- project config ---
#FCB_PROJECT_CONFIG=1
#FCB_PROJECT_CONFIG_FILE=.fcb.conf
#FCB_PROJECT_CONFIG_ROOT=0

# --- bookmarks ---
#FCB_BOOKMARKS=${XDG_DATA_HOME:-$HOME/.local/share}/fzf-complete/bookmarks
#FCB_BIND_BOOKMARK_ADD=alt-m
#FCB_BIND_BOOKMARK_REMOVE=alt-r
#FCB_BIND_BOOKMARKS="alt-l,alt-'"
#FCB_BIND_HISTORY=alt-h

# --- bindings (empty = disabled) ---
#FCB_BIND_KEY='\C-f'
#FCB_BIND_TOGGLE_HIDDEN=alt-.
#FCB_BIND_TOGGLE_GITIGNORE=alt-i,alt-I
#FCB_BIND_TOGGLE_SUBDIRS=alt-d
#FCB_BIND_TOGGLE_PREVIEW=alt-v
#FCB_BIND_TOGGLE_PREVIEW_ZOOM=alt-z
#FCB_BIND_FLIP_PREVIEW=alt-x
#FCB_BIND_TOGGLE_SIZE=alt-s
#FCB_BIND_TOGGLE_HEIGHT=alt-f
#FCB_BIND_KIND_FILTER=alt-k
#FCB_BIND_SETS_CYCLE=alt-e
#FCB_BIND_TOGGLE_NAV=alt-n
#FCB_BIND_HELP='alt-?'
#FCB_BIND_SELECT_ALL=alt-a
#FCB_BIND_DESELECT_ALL=alt-A
#FCB_BIND_TOP=alt-t
#FCB_BIND_BOTTOM=alt-b
#FCB_BIND_DESCEND=right
#FCB_BIND_ASCEND=left
#FCB_BIND_TOGGLE_MARK=tab
#FCB_BIND_TOGGLE_MARK_UP=btab
#FCB_BIND_GIT_UNTRACKED=alt-u
#FCB_BIND_RG_JUMP=alt-/
#FCB_RG_JUMP_BIND=alt-/
#FCB_RG_BIND_RELOAD=ctrl-r
#FCB_RG_BIND_PROMPT=alt-/
#FCB_RG_BIND_PREVIEW=alt-v
#FCB_RG_BIND_CONTEXT=alt-c
#FCB_RG_BIND_ONE_PER_FILE=alt-o
#FCB_BIND_SOURCE_TOGGLE=alt-o
#FCB_BIND_SOURCE_CYCLE=alt-c
#FCB_BIND_SOURCE_PICKER=alt-C
#FCB_BIND_PLUGIN_CYCLE=alt-p
#FCB_BIND_PLUGIN_PICKER=alt-P
`

// ensureConfigFileAt creates the config file from the embedded template when
// it is missing. When must is false, write errors are ignored.
func ensureConfigFileAt(path string, must bool) error {
	info, err := os.Stat(path)
	if err == nil {
		if info.IsDir() {
			return fmt.Errorf("config is not readable: %s", path)
		}
		return nil
	}
	if !os.IsNotExist(err) {
		if must {
			return fmt.Errorf("config is not readable: %s", path)
		}
		return nil
	}
	if err := os.MkdirAll(filepath.Dir(path), 0o755); err != nil {
		if must {
			return fmt.Errorf("cannot create config directory: %s", filepath.Dir(path))
		}
		return nil
	}
	if err := os.WriteFile(path, []byte(defaultConfigTemplate), 0o644); err != nil {
		if must {
			return fmt.Errorf("cannot create config: %s", path)
		}
		return nil
	}
	return nil
}

func ensureConfigFile() (string, error) {
	path := configPath()
	if err := ensureConfigFileAt(path, true); err != nil {
		return "", err
	}
	return path, nil
}

func boolStr(v bool) string {
	if v {
		return "1"
	}
	return "0"
}

// effectiveSettings returns all FCB_* settings with their values.
func effectiveSettings(cfg Config) map[string]string {
	m := map[string]string{
		"FCB_HEIGHT":                   cfg.Height,
		"FCB_LAYOUT":                   cfg.Layout,
		"FCB_BORDER":                   boolStr(cfg.Border),
		"FCB_TMUX":                     boolStr(cfg.Tmux),
		"FCB_TMUX_OPTS":                cfg.TmuxOpts,
		"FCB_SHOW_HIDDEN":              boolStr(cfg.ShowHidden),
		"FCB_COLOR":                    boolStr(cfg.Color),
		"FCB_DIRS_FIRST":               boolStr(cfg.DirsFirst),
		"FCB_SHOW_SIZE":                boolStr(cfg.ShowSize),
		"FCB_SELECTION_FEEDBACK":       boolStr(cfg.SelectionFeedback),
		"FCB_MAXDEPTH":                 fmt.Sprint(cfg.MaxDepth),
		"FCB_SCAN_SUBDIRS":             boolStr(cfg.ScanSubdirs),
		"FCB_SUBDIRS_DEPTH":            fmt.Sprint(cfg.SubdirsDepth),
		"FCB_FIND_TYPE":                cfg.FindType,
		"FCB_FILTER":                   cfg.Filter,
		"FCB_EXCLUDE":                  cfg.Exclude,
		"FCB_FILTER_SETS_ACTIVE":       cfg.FilterSetsActive,
		"FCB_SOURCE":                   cfg.Source,
		"FCB_SOURCE_TOGGLE":            cfg.SourceToggle,
		"FCB_IGNORE_JUNK":              boolStr(cfg.IgnoreJunk),
		"FCB_JUNK":                     cfg.Junk,
		"FCB_GITIGNORE":                boolStr(cfg.Gitignore),
		"FCB_KIND_FILTER":              cfg.KindFilter,
		"FCB_NAVIGATION":               boolStr(cfg.Navigation),
		"FCB_PREVIEW":                  boolStr(cfg.Preview),
		"FCB_PREVIEW_FILE":             cfg.PreviewFile,
		"FCB_PREVIEW_DIR":              cfg.PreviewDir,
		"FCB_PREVIEW_BINARY":           cfg.PreviewBinary,
		"FCB_PATH_WIDTH":               cfg.PathWidth,
		"FCB_PATH_MARGIN":              fmt.Sprint(cfg.PathMargin),
		"FCB_PATH_TILDE":               boolStr(cfg.PathTilde),
		"FCB_SHOW_TITLE":               boolStr(cfg.ShowTitle),
		"FCB_SHOW_FULL_PATH":           boolStr(cfg.ShowFullPath),
		"FCB_INSERT_FULL_PATH":         boolStr(cfg.InsertFullPath),
		"FCB_HELP":                     cfg.Help,
		"FCB_BOOKMARKS":                cfg.Bookmarks,
		"FCB_PLUGIN":                   cfg.Plugin,
		"FCB_PLUGINS":                  cfg.Plugins,
		"FCB_START_ROOTS":              cfg.StartRoots,
		"FCB_SORT_MODE":                cfg.SortMode,
		"FCB_GIT_UNTRACKED":            boolStr(cfg.GitUntracked),
		"FCB_GIT_SHOW_STATUS":          boolStr(cfg.GitShowStatus),
		"FCB_GIT_SHOW_CLEAN":           boolStr(cfg.GitShowClean),
		"FCB_RG_PATTERN":               cfg.RgPattern,
		"FCB_RG_LIVE":                  boolStr(cfg.RgLive),
		"FCB_RG_PATH":                  cfg.RgPath,
		"FCB_RG_CASE":                  cfg.RgCase,
		"FCB_RG_FIXED":                 boolStr(cfg.RgFixed),
		"FCB_RG_WORD":                  boolStr(cfg.RgWord),
		"FCB_RG_GLOB":                  cfg.RgGlob,
		"FCB_RG_TYPE":                  cfg.RgType,
		"FCB_RG_HIDDEN":                boolStr(cfg.RgHidden),
		"FCB_RG_NO_IGNORE":             boolStr(cfg.RgNoIgnore),
		"FCB_RG_FOLLOW":                boolStr(cfg.RgFollow),
		"FCB_RG_MULTILINE":             boolStr(cfg.RgMultiline),
		"FCB_RG_MAX_LINES":             fmt.Sprint(cfg.RgMaxLines),
		"FCB_RG_ONE_PER_FILE":          boolStr(cfg.RgOnePerFile),
		"FCB_RG_MAX_COLS":              fmt.Sprint(cfg.RgMaxCols),
		"FCB_RG_EXTRA_ARGS":            cfg.RgExtraArgs,
		"FCB_RG_BIN":                   cfg.RgBin,
		"FCB_RG_COLOR":                 boolStr(cfg.RgColor),
		"FCB_RG_COLUMN":                boolStr(cfg.RgColumn),
		"FCB_RG_RELATIVE":              boolStr(cfg.RgRelative),
		"FCB_RG_RESULT_FORMAT":         cfg.RgResultFormat,
		"FCB_RG_SEPARATOR":             cfg.RgSeparator,
		"FCB_RG_DEDUPE":                boolStr(cfg.RgDedupe),
		"FCB_RG_PREVIEW":               boolStr(cfg.RgPreview),
		"FCB_RG_PREVIEW_WINDOW":        cfg.RgPreviewWindow,
		"FCB_RG_PREVIEW_CONTEXT":       fmt.Sprint(cfg.RgPreviewContext),
		"FCB_RG_PREVIEW_HIGHLIGHT":     cfg.RgPreviewHighlight,
		"FCB_RG_INFO":                  boolStr(cfg.RgInfo),
		"FCB_MATCH_COLOR":              cfg.MatchColor,
		"FCB_LEADER":                   cfg.Leader,
		"FCB_LEADER_BINDINGS":          cfg.LeaderBindings,
		"FCB_PROJECT_CONFIG":           boolStr(cfg.ProjectConfig),
		"FCB_PROJECT_CONFIG_FILE":      cfg.ProjectConfigFile,
		"FCB_PROJECT_CONFIG_ROOT":      boolStr(cfg.ProjectConfigRoot),
		"FCB_PREVIEW_ZOOM_WINDOW":      cfg.PreviewZoomWindow,
		"FCB_RG_JUMP_CLEAR_QUERY":      boolStr(cfg.RgJumpClearQuery),
		"FCB_BIND_KEY":                 cfg.BindKey,
		"FCB_BIND_TOGGLE_HIDDEN":       cfg.BindToggleHidden,
		"FCB_BIND_TOGGLE_SUBDIRS":      cfg.BindToggleSubdirs,
		"FCB_BIND_TOGGLE_PREVIEW":      cfg.BindTogglePreview,
		"FCB_BIND_TOGGLE_SIZE":         cfg.BindToggleSize,
		"FCB_BIND_TOGGLE_HEIGHT":       cfg.BindToggleHeight,
		"FCB_BIND_KIND_FILTER":         cfg.BindKindFilter,
		"FCB_BIND_SETS_CYCLE":          cfg.BindSetsCycle,
		"FCB_BIND_TOGGLE_NAV":          cfg.BindToggleNav,
		"FCB_BIND_HELP":                cfg.BindHelp,
		"FCB_BIND_SELECT_ALL":          cfg.BindSelectAll,
		"FCB_BIND_DESELECT_ALL":        cfg.BindDeselectAll,
		"FCB_BIND_TOP":                 cfg.BindTop,
		"FCB_BIND_BOTTOM":              cfg.BindBottom,
		"FCB_BIND_DESCEND":             cfg.BindDescend,
		"FCB_BIND_ASCEND":              cfg.BindAscend,
		"FCB_BIND_TOGGLE_MARK":         cfg.BindToggleMark,
		"FCB_BIND_TOGGLE_MARK_UP":      cfg.BindToggleMarkUp,
		"FCB_BIND_BOOKMARK_ADD":        cfg.BindBookmarkAdd,
		"FCB_BIND_BOOKMARK_REMOVE":     cfg.BindBookmarkRemove,
		"FCB_BIND_BOOKMARKS":           cfg.BindBookmarks,
		"FCB_BIND_HISTORY":             cfg.BindHistory,
		"FCB_BIND_TOGGLE_GITIGNORE":    cfg.BindToggleGitignore,
		"FCB_BIND_TOGGLE_PREVIEW_ZOOM": cfg.BindTogglePreviewZoom,
		"FCB_BIND_FLIP_PREVIEW":        cfg.BindFlipPreview,
		"FCB_BIND_GIT_UNTRACKED":       cfg.BindGitUntracked,
		"FCB_RG_BIND_RELOAD":           cfg.BindRgReload,
		"FCB_RG_BIND_PROMPT":           cfg.BindRgPrompt,
		"FCB_RG_BIND_PREVIEW":          cfg.BindRgPreview,
		"FCB_RG_BIND_CONTEXT":          cfg.BindRgContext,
		"FCB_RG_BIND_ONE_PER_FILE":     cfg.BindRgOnePerFile,
		"FCB_BIND_RG_JUMP":             cfg.BindRgJump,
		"FCB_RG_JUMP_BIND":             cfg.BindRgJump,
		"FCB_BIND_SOURCE_TOGGLE":       cfg.BindSourceToggle,
		"FCB_BIND_SOURCE_CYCLE":        cfg.BindSourceCycle,
		"FCB_BIND_SOURCE_PICKER":       cfg.BindSourcePicker,
		"FCB_BIND_PLUGIN_CYCLE":        cfg.BindPluginCycle,
		"FCB_BIND_PLUGIN_PICKER":       cfg.BindPluginPicker,
	}
	for name, patterns := range cfg.FilterSets {
		m["FCB_FILTER_SET_"+name] = strings.Join(patterns, ", ")
	}
	for name, cmd := range cfg.Sources {
		m["FCB_SOURCES_"+name] = cmd
	}
	return m
}

func sortedSettingKeys(m map[string]string) []string {
	keys := make([]string, 0, len(m))
	for k := range m {
		keys = append(keys, k)
	}
	sort.Strings(keys)
	return keys
}
