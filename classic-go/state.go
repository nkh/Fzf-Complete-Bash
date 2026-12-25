package main

import (
	"encoding/json"
	"fmt"
	"os"
	"path/filepath"
	"strings"
	"time"
)

// State is the session state shared by the picker and its hooks.
type State struct {
	Mode           string            `json:"mode"`
	Root           string            `json:"root"`
	Roots          []string          `json:"roots"`
	Prefix         string            `json:"prefix"`
	Hidden         bool              `json:"hidden"`
	Scan           bool              `json:"scan"`
	Depth          int               `json:"depth"`
	Kind           string            `json:"kind"`
	ShowSize       bool              `json:"show_size"`
	Nav            bool              `json:"nav"`
	Sets           []string          `json:"sets"`
	Config         Config            `json:"config"`
	Plugin         string            `json:"plugin"`
	ActiveSource   string            `json:"active_source"`
	Status         string            `json:"status"`
	Gitignore      bool              `json:"gitignore"`
	GitUntracked   bool              `json:"git_untracked"`
	PreviewZoom    bool              `json:"preview_zoom"`
	CursorMap      map[string]string `json:"cursor_map"`
	DirHistory     []string          `json:"dir_history"`
	CursorTarget   string            `json:"cursor_target"`
	CursorPending  bool              `json:"cursor_pending"`
	LeaderActive   bool              `json:"leader_active"`
	LeaderQuery    string            `json:"leader_query"`
	RgQuery        string            `json:"rg_query"`
	RgContext      int               `json:"rg_context"`
	RgSearch       string            `json:"rg_search"`
	RgRestartQuery string            `json:"rg_restart_query"`
}

func sessionDir() string {
	return os.Getenv("FCB_SESSION_DIR")
}

func stateFile(dir string) string {
	return filepath.Join(dir, "state.json")
}

func saveState(dir string, st *State) error {
	recordDirHistory(st)
	data, err := json.Marshal(st)
	if err != nil {
		return err
	}
	return os.WriteFile(stateFile(dir), data, 0o600)
}

// recordDirHistory puts the current root at the front of the session
// directory history. Repeated visits are kept, newest first, up to 100.
func recordDirHistory(st *State) {
	if st == nil || st.Root == "" || !isDir(st.Root) {
		return
	}
	if len(st.DirHistory) > 0 && st.DirHistory[0] == st.Root {
		return
	}
	hist := []string{st.Root}
	for _, d := range st.DirHistory {
		if d == "" {
			continue
		}
		if len(hist) >= 100 {
			break
		}
		hist = append(hist, d)
	}
	st.DirHistory = hist
}

func loadState(dir string) (*State, error) {
	data, err := os.ReadFile(stateFile(dir))
	if err != nil {
		return nil, err
	}
	var st State
	if err := json.Unmarshal(data, &st); err != nil {
		return nil, err
	}
	if st.Config.FilterSets == nil {
		st.Config.FilterSets = map[string][]string{}
	}
	if len(st.Roots) == 0 && st.Root != "" {
		st.Roots = []string{st.Root}
	}
	if st.Root == "" && len(st.Roots) > 0 {
		st.Root = st.Roots[0]
	}
	if st.Mode == "" {
		st.Mode = "files"
	}
	if st.Kind == "" {
		st.Kind = "all"
	}
	if st.Sets == nil {
		st.Sets = []string{}
	}
	if st.Plugin == "" {
		st.Plugin = "fs"
	}
	if st.CursorMap == nil {
		st.CursorMap = map[string]string{}
	}
	if st.Config.Sources == nil {
		st.Config.Sources = map[string]string{}
	}
	if st.RgContext == 0 {
		st.RgContext = st.Config.RgPreviewContext
	}
	return &st, nil
}

func newState(cfg Config, root, prefix string) *State {
	return newStateRoots(cfg, []string{root}, prefix)
}

func newStateRoots(cfg Config, roots []string, prefix string) *State {
	var clean []string
	seen := map[string]bool{}
	for _, r := range roots {
		if r == "" || seen[r] {
			continue
		}
		seen[r] = true
		clean = append(clean, r)
	}
	if len(clean) == 0 {
		clean = []string{""}
	}
	plugin := cfg.Plugin
	if plugin == "" {
		plugin = "fs"
	}
	st := &State{
		Mode:         "files",
		Root:         clean[0],
		Roots:        clean,
		Prefix:       prefix,
		Hidden:       cfg.ShowHidden,
		Scan:         cfg.ScanSubdirs,
		Depth:        cfg.MaxDepth,
		Kind:         cfg.KindFilter,
		ShowSize:     cfg.ShowSize,
		Nav:          cfg.Navigation,
		Sets:         append([]string{}, strings.Fields(cfg.FilterSetsActive)...),
		Config:       cfg,
		Plugin:       plugin,
		Gitignore:    cfg.Gitignore,
		GitUntracked: cfg.GitUntracked,
		CursorMap:    map[string]string{},
		RgContext:    cfg.RgPreviewContext,
	}
	if st.Kind == "" {
		st.Kind = "all"
	}
	if cfg.ScanSubdirs {
		st.Depth = cfg.SubdirsDepth
	}
	return st
}

func writePrompt(dir, text string) {
	_ = os.WriteFile(filepath.Join(dir, "prompt"), []byte(text), 0o600)
}

func updatePrompt(dir string, st *State) {
	if st.Mode == "bookmarks" {
		writePrompt(dir, "bookmarks")
		return
	}
	if st.Config.ShowTitle {
		writePrompt(dir, shortPath(st.Root, st.Config))
	} else {
		writePrompt(dir, "")
	}
}

func nowUnix() int64 {
	return time.Now().Unix()
}

func findEntry(entries []Entry, index int) (Entry, bool) {
	for _, e := range entries {
		if e.Index == index {
			return e, true
		}
	}
	return Entry{}, false
}

func entryByPath(entries []Entry, p string) (Entry, bool) {
	for _, e := range entries {
		if e.Path == p {
			return e, true
		}
	}
	return Entry{}, false
}

func mustState() (*State, string, error) {
	dir := sessionDir()
	if dir == "" {
		return nil, "", fmt.Errorf("FCB_SESSION_DIR is not set")
	}
	st, err := loadState(dir)
	if err != nil {
		return nil, dir, err
	}
	return st, dir, nil
}

func stateOrConfig(dir string) *State {
	if st, err := loadState(dir); err == nil {
		return st
	}
	cfg, err := loadConfig()
	if err != nil {
		cfg = defaultConfig()
	}
	wd, _ := os.Getwd()
	st := newState(cfg, wd, "")
	return st
}
