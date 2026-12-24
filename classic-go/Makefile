GO ?= go
PREFIX ?= $(HOME)/.local
BIN ?= fcb

.PHONY: build test check install book book-serve book-open clean

build:
	$(GO) build -trimpath -o bin/fcb .

test: build
	$(GO) test ./... -count=1
	bash t/01-cli.bash
	bash t/02-widget.bash
	bash t/03-hooks.bash
	bash t/04-control.bash
	bash t/05-plugins.bash
	bash t/06-features.bash

check: test
	$(GO) vet ./...

install: build
	install -Dm755 bin/fcb "$(DESTDIR)$(PREFIX)/bin/$(BIN)"
	install -Dm644 man/fcb.1 "$(DESTDIR)$(PREFIX)/share/man/man1/fcb.1"

book:
	@command -v mdbook >/dev/null 2>&1 || { echo "mdbook not found. Install with: cargo install mdbook"; exit 1; }
	cd docs && mdbook build

book-serve:
	@command -v mdbook >/dev/null 2>&1 || { echo "mdbook not found. Install with: cargo install mdbook"; exit 1; }
	cd docs && mdbook serve --open

book-open: book
	@index="docs/book/index.html"; \
	if command -v xdg-open >/dev/null 2>&1; then xdg-open "$$index"; \
	elif command -v open >/dev/null 2>&1; then open "$$index"; \
	else echo "Open $$index in your browser"; fi

clean:
	rm -rf bin docs/book
