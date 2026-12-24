package main

import (
	"fmt"
	"os"
	"strings"
)

func formatInsertPath(p string, cfg Config) string {
	trimmed := strings.TrimRight(p, "/")
	if trimmed == "" {
		return "."
	}
	var rel string
	if cfg.InsertFullPath {
		rel = trimmed
	} else {
		pwd := os.Getenv("PWD")
		if pwd == "" {
			pwd, _ = os.Getwd()
		}
		cwd := strings.TrimSuffix(physicalDir(pwd), "/")
		if trimmed == cwd {
			rel = "."
		} else if strings.HasPrefix(trimmed, cwd+"/") {
			rel = trimmed[len(cwd)+1:]
		} else {
			rel = trimmed
		}
	}
	if isDir(p) && !strings.HasSuffix(rel, "/") {
		rel += "/"
	}
	return rel
}

func buildReplacement(paths []string, cfg Config) string {
	var replacement strings.Builder
	first := true
	lastFile := false
	for _, p := range paths {
		if p == "" {
			continue
		}
		fmtPath := formatInsertPath(p, cfg)
		quoted := bashQuote(fmtPath)
		if !first {
			replacement.WriteByte(' ')
		}
		replacement.WriteString(quoted)
		first = false
		lastFile = !isDir(p)
	}
	if lastFile {
		replacement.WriteByte(' ')
	}
	return replacement.String()
}

func runWidget() int {
	line := os.Getenv("READLINE_LINE")
	point := envIntDefault("READLINE_POINT", 0)
	start, after, dir, prefix := parseWord(line, point)
	root := physicalDirOrRaw(dir)
	cfg, err := loadConfigFor(root)
	if err != nil {
		fmt.Fprintf(os.Stderr, "fzf-complete: failed to load config: %v\n", err)
		return 0
	}
	res, cleanup, err := executePicker(cfg, []string{root}, prefix)
	if err != nil {
		return 0
	}
	defer cleanup()
	if res.RC != 0 || res.Out == "" {
		return 0
	}
	paths := selectedPaths(res.Dir, res.Out)
	replacement := buildReplacement(paths, cfg)
	lineRunes := []rune(line)
	if start > len(lineRunes) {
		start = len(lineRunes)
	}
	newLine := string(lineRunes[:start]) + replacement + after
	newPoint := start + runeLen(replacement)
	fmt.Printf("READLINE_LINE=%s\nREADLINE_POINT=%d\n", shellSingleQuote(newLine), newPoint)
	return 0
}

func runCLIWithConfig(cfg Config, roots []string) int {
	res, cleanup, err := executePicker(cfg, roots, "")
	if err != nil {
		fmt.Fprintf(os.Stderr, "fcb: %v\n", err)
		return 1
	}
	defer cleanup()
	if res.RC != 0 {
		return 130
	}
	for _, p := range selectedPaths(res.Dir, res.Out) {
		fmt.Println(p)
	}
	return 0
}
