package main

import (
	"embed"
	"fmt"
	"html"
	"os"
	"os/exec"
	"path/filepath"
	"regexp"
	"sort"
	"strings"
)

//go:embed docs/src/*.md
var docsFS embed.FS

type docPage struct {
	file  string
	title string
	id    string
}

func bookPages() []docPage {
	data, err := docsFS.ReadFile("docs/src/SUMMARY.md")
	var pages []docPage
	if err == nil {
		re := regexp.MustCompile(`\[([^\]]+)\]\(([^)]+\.md)\)`)
		for _, m := range re.FindAllStringSubmatch(string(data), -1) {
			file := m[2]
			id := strings.TrimSuffix(file, ".md")
			pages = append(pages, docPage{file: file, title: m[1], id: id})
		}
	}
	if len(pages) == 0 {
		entries, _ := docsFS.ReadDir("docs/src")
		var names []string
		for _, e := range entries {
			if strings.HasSuffix(e.Name(), ".md") && e.Name() != "SUMMARY.md" {
				names = append(names, e.Name())
			}
		}
		sort.Strings(names)
		for _, n := range names {
			id := strings.TrimSuffix(n, ".md")
			pages = append(pages, docPage{file: n, title: strings.Title(strings.ReplaceAll(id, "-", " ")), id: id})
		}
	}
	return pages
}

func inlineMarkdown(s string) string {
	s = html.EscapeString(s)
	codeRe := regexp.MustCompile("`([^`]+)`")
	s = codeRe.ReplaceAllString(s, "<code>$1</code>")
	linkRe := regexp.MustCompile(`\[([^\]]+)\]\(([^)]+)\)`)
	s = linkRe.ReplaceAllString(s, `<a href="$2">$1</a>`)
	boldRe := regexp.MustCompile(`\*\*([^*]+)\*\*`)
	s = boldRe.ReplaceAllString(s, "<strong>$1</strong>")
	return s
}

func markdownToHTML(md string) string {
	lines := strings.Split(md, "\n")
	var b strings.Builder
	inCode := false
	inList := false
	inTable := false
	closeList := func() {
		if inList {
			b.WriteString("</ul>\n")
			inList = false
		}
	}
	closeTable := func() {
		if inTable {
			b.WriteString("</tbody></table>\n")
			inTable = false
		}
	}
	for i := 0; i < len(lines); i++ {
		line := lines[i]
		trim := strings.TrimSpace(line)
		if strings.HasPrefix(trim, "```") {
			closeList()
			closeTable()
			if inCode {
				b.WriteString("</code></pre>\n")
				inCode = false
			} else {
				b.WriteString("<pre><code>")
				inCode = true
			}
			continue
		}
		if inCode {
			b.WriteString(html.EscapeString(line) + "\n")
			continue
		}
		if trim == "" {
			closeList()
			closeTable()
			continue
		}
		if strings.HasPrefix(trim, "#") {
			closeList()
			closeTable()
			level := 0
			for level < len(trim) && trim[level] == '#' {
				level++
			}
			if level > 6 {
				level = 6
			}
			text := strings.TrimSpace(trim[level:])
			fmt.Fprintf(&b, "<h%d>%s</h%d>\n", level, inlineMarkdown(text), level)
			continue
		}
		if strings.HasPrefix(trim, "|") && strings.Contains(trim, "|") {
			closeList()
			if i+1 < len(lines) && strings.Contains(lines[i+1], "---") {
				if !inTable {
					b.WriteString("<table><tbody>\n")
					inTable = true
				}
				cells := strings.Split(strings.Trim(trim, "|"), "|")
				b.WriteString("<tr>")
				for _, c := range cells {
					fmt.Fprintf(&b, "<th>%s</th>", inlineMarkdown(strings.TrimSpace(c)))
				}
				b.WriteString("</tr>\n")
				i++
				continue
			}
			if inTable {
				cells := strings.Split(strings.Trim(trim, "|"), "|")
				b.WriteString("<tr>")
				for _, c := range cells {
					fmt.Fprintf(&b, "<td>%s</td>", inlineMarkdown(strings.TrimSpace(c)))
				}
				b.WriteString("</tr>\n")
				continue
			}
		}
		if strings.HasPrefix(trim, "- ") || strings.HasPrefix(trim, "* ") {
			if !inList {
				b.WriteString("<ul>\n")
				inList = true
			}
			b.WriteString("<li>" + inlineMarkdown(strings.TrimSpace(trim[2:])) + "</li>\n")
			continue
		}
		closeList()
		closeTable()
		b.WriteString("<p>" + inlineMarkdown(trim) + "</p>\n")
	}
	closeList()
	closeTable()
	if inCode {
		b.WriteString("</code></pre>\n")
	}
	return b.String()
}

func buildBookHTML() string {
	pages := bookPages()
	var nav strings.Builder
	var body strings.Builder
	for _, p := range pages {
		data, err := docsFS.ReadFile("docs/src/" + p.file)
		if err != nil {
			continue
		}
		fmt.Fprintf(&nav, `<a href="#%s">%s</a>`+"\n", p.id, html.EscapeString(p.title))
		fmt.Fprintf(&body, `<section id="%s"><h1 class="page-title">%s</h1>`+"\n%s</section>\n", p.id, html.EscapeString(p.title), markdownToHTML(string(data)))
	}
	return `<!doctype html>
<html lang="en"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>fzf-complete in Go</title>
<style>
body{margin:0;font:16px/1.55 system-ui,sans-serif;color:#1b1f23;background:#fff}
nav{position:fixed;top:0;left:0;bottom:0;width:250px;overflow:auto;padding:18px;background:#1c2a3a;color:#fff}
nav h2{font-size:18px;margin:0 0 12px}
nav a{display:block;color:#d7e4f2;text-decoration:none;padding:3px 0;font-size:14px}
nav a:hover{color:#fff;text-decoration:underline}
main{margin-left:290px;max-width:900px;padding:24px 24px 64px}
section{margin-bottom:48px;border-bottom:1px solid #d9e1e8;padding-bottom:24px}
h1,h2,h3,h4{line-height:1.25;color:#12324f}
code{background:#eef2f6;padding:1px 4px;border-radius:3px;font-size:90%}
pre{background:#0f1b26;color:#e6edf3;padding:12px;border-radius:6px;overflow:auto}
pre code{background:none;color:inherit;padding:0}
table{border-collapse:collapse;width:100%;margin:10px 0}
th,td{border:1px solid #cfd8e0;padding:5px 8px;text-align:left;vertical-align:top;font-size:14px}
th{background:#eef2f6}
a{color:#0b5cad}
</style></head>
<body>
<nav><h2>fzf-complete in Go</h2>` + nav.String() + `</nav>
<main>` + body.String() + `</main></body></html>
`
}

func openEmbeddedBook() int {
	cache := os.Getenv("XDG_CACHE_HOME")
	if cache == "" {
		home, _ := os.UserHomeDir()
		cache = filepath.Join(home, ".cache")
	}
	dir := filepath.Join(cache, "fzf-complete", "book")
	if err := os.MkdirAll(dir, 0o755); err != nil {
		fmt.Fprintf(os.Stderr, "fcb: cannot create docs directory: %v\n", err)
		return 1
	}
	index := filepath.Join(dir, "index.html")
	if err := os.WriteFile(index, []byte(buildBookHTML()), 0o644); err != nil {
		fmt.Fprintf(os.Stderr, "fcb: cannot write docs: %v\n", err)
		return 1
	}
	for _, opener := range []string{"xdg-open", "open"} {
		if p, err := exec.LookPath(opener); err == nil {
			if err := exec.Command(p, index).Start(); err == nil {
				return 0
			}
		}
	}
	fmt.Println(index)
	return 0
}
