# Makefile for fzf-complete
#
# Targets:
#   make check      verify dependencies (fzf, lscolors and GNU find are required)
#   make install    install script, config template, helpers, examples, docs, man pages, fcb and fcb-ctl
#   make uninstall  remove installed files (config left untouched; PURGE=1 deletes it)
#   make config     open the user config file in $EDITOR
#   make test       run the test suite
#   make help       this help
#   make book       build mdBook HTML docs into docs/book/
#   make book-serve build and serve mdBook (live reload)
#   make book-open  build mdBook and open it in a browser
#
# Variables:
#   PREFIX  = /usr/local
#   DESTDIR =           (empty by default; useful for packaging)
#   FZF_MIN = 0.70.0    minimum fzf version required by install
#
# Example: make install PREFIX=$HOME/.local

PREFIX  ?= /usr/local
DESTDIR ?=
INSTALL_DIR  = $(DESTDIR)$(PREFIX)/share/fzf-complete
SCRIPT       = fzf-complete.bash
CONF_EXAMPLE = fzf-complete.conf
FCB          = scripts/fcb
FCB_CTL      = scripts/fcb-ctl
HELPERS      = fcb-info fcb-sel-sync fcb-reload fcb-preview fcb-pick fcb-bookmarks
EXAMPLE_GIT  = examples/git-source.bash
MAN7         = docs/fzf-complete.7
MAN1         = docs/fcb.1 docs/fcb-ctl.1
FZF_MIN     ?= 0.70.0

XDG_CONFIG_HOME ?= $(HOME)/.config
USER_CONF_DIR    = $(XDG_CONFIG_HOME)/fzf-complete
USER_CONF        = $(USER_CONF_DIR)/config
EDITOR ?= vi

.PHONY: check _check_files install uninstall config test help book book-serve book-open

help:
	@echo "fzf-complete - available targets:"
	@echo "  make check       Verify that required dependencies are installed"
	@echo "  make install     Install to $(PREFIX)/share/fzf-complete and $(PREFIX)/bin/fcb, $(PREFIX)/bin/fcb-ctl"
	@echo "                   and create $(USER_CONF) if it does not exist"
	@echo "  make uninstall   Remove installed files (keeps user config)"
	@echo "  make uninstall PURGE=1  Also delete user config"
	@echo "  make config      Open $(USER_CONF) in \$$EDITOR ($(EDITOR))"
	@echo "  make test        Run the test suite"
	@echo "  make book        Build mdBook HTML docs into docs/book/"
	@echo "  make book-serve  Build and serve mdBook (live reload)"
	@echo "  make book-open   Build mdBook and open in a browser"
	@echo ""
	@echo "Override PREFIX (default: /usr/local) if desired:"
	@echo "  make install PREFIX=\$$HOME/.local"

check:
	@echo "==> Checking dependencies for fzf-complete"
	@missing=0; \
	if ! command -v bash >/dev/null 2>&1; then echo "  [MISSING] bash"; missing=1; \
	else echo "  [OK]      bash $$(bash --version | head -1)"; fi; \
	for c in awk sed sort cut paste tee; do \
	  command -v $$c >/dev/null 2>&1 || { echo "  [MISSING] $$c"; missing=1; }; \
	done; \
	if ! command -v find >/dev/null 2>&1; then echo "  [MISSING] find"; missing=1; \
	elif ! find --version 2>/dev/null | grep -qi 'GNU findutils'; then \
	  echo "  [MISSING] GNU find (findutils required)"; missing=1; \
	else echo "  [OK]      GNU find"; fi; \
	if ! command -v fzf >/dev/null 2>&1; then \
	  echo "  [MISSING] fzf  (https://github.com/junegunn/fzf)"; missing=1; \
	else \
	  v=$$(fzf --version 2>/dev/null | awk '{print $$1}'); \
	  if printf '%s\n%s\n' "$(FZF_MIN)" "$$v" | sort -V -C; then \
	    echo "  [OK]      fzf $$v"; \
	  else \
	    echo "  [TOO OLD] fzf $$v (need >= $(FZF_MIN); change-with-nth is required)"; missing=1; \
	  fi; \
	fi; \
	if command -v lscolors >/dev/null 2>&1; then echo "  [OK]      lscolors"; \
	else echo "  [MISSING] lscolors (required for colour)"; missing=1; fi; \
	for c in bat tree; do \
	  if command -v $$c >/dev/null 2>&1; then echo "  [OK]      $$c (optional preview)"; \
	  else echo "  [INFO]    $$c not found (optional preview fallback)"; fi; \
	done; \
	if [ "$$missing" -ne 0 ]; then \
	  echo ""; echo "Required dependencies are missing or too old."; \
	  echo "Install them and re-run 'make check' (or 'make install')."; exit 1; \
	fi; \
	echo "==> All required dependencies present."

_check_files:
	@missing=0; \
	for f in "$(SCRIPT)" "$(CONF_EXAMPLE)" "$(FCB)" "$(FCB_CTL)" "$(EXAMPLE_GIT)" "$(MAN7)" $(MAN1); do \
	  if [ ! -f "$$f" ]; then echo "  [MISSING] $$f"; missing=1; fi; \
	done; \
	if [ "$$missing" -ne 0 ]; then echo "Project files missing - run make from the repository root."; exit 1; fi

install: _check_files check
	@echo "==> Installing fzf-complete to $(INSTALL_DIR)"
	install -d "$(INSTALL_DIR)/scripts" "$(INSTALL_DIR)/examples" "$(INSTALL_DIR)/docs"
	install -m 644 "$(SCRIPT)" "$(INSTALL_DIR)/$(SCRIPT)"
	install -m 644 "$(CONF_EXAMPLE)" "$(INSTALL_DIR)/$(CONF_EXAMPLE)"
	for h in $(HELPERS); do install -m 755 "scripts/$$h" "$(INSTALL_DIR)/scripts/$$h"; done
	install -m 755 "$(FCB)" "$(INSTALL_DIR)/scripts/fcb"
	install -m 755 "$(FCB_CTL)" "$(INSTALL_DIR)/scripts/fcb-ctl"
	install -d "$(DESTDIR)$(PREFIX)/bin"
	install -m 755 "$(FCB)" "$(DESTDIR)$(PREFIX)/bin/fcb"
	install -m 755 "$(FCB_CTL)" "$(DESTDIR)$(PREFIX)/bin/fcb-ctl"
	install -m 644 "$(EXAMPLE_GIT)" "$(INSTALL_DIR)/examples/git-source.bash"
	install -d "$(INSTALL_DIR)/docs" "$(DESTDIR)$(PREFIX)/share/man/man7" "$(DESTDIR)$(PREFIX)/share/man/man1"
	install -m 644 "$(MAN7)" "$(INSTALL_DIR)/docs/fzf-complete.7"
	install -m 644 "$(MAN7)" "$(DESTDIR)$(PREFIX)/share/man/man7/fzf-complete.7"
	for m in $(MAN1); do \
	  install -m 644 "$$m" "$(INSTALL_DIR)/docs/$${m##*/}"; \
	  install -m 644 "$$m" "$(DESTDIR)$(PREFIX)/share/man/man1/$${m##*/}"; \
	done
	@if [ -f docs/book.toml ]; then \
	  install -m 644 docs/book.toml "$(INSTALL_DIR)/docs/book.toml"; \
	  cp -R docs/src "$(INSTALL_DIR)/docs/src"; \
	fi
	@if [ -d docs/book ]; then cp -R docs/book "$(INSTALL_DIR)/docs/book"; fi
	@echo ""
	@echo "==> User config"
	@if [ -f "$(USER_CONF)" ]; then \
	  echo "  Already exists: $(USER_CONF)"; \
	  echo "  (left unchanged - delete it and re-run install to recreate)"; \
	else \
	  install -d "$(USER_CONF_DIR)"; install -m 644 "$(CONF_EXAMPLE)" "$(USER_CONF)"; \
	  echo "  Created: $(USER_CONF)"; \
	fi
	@echo ""
	@echo "Installed."
	@echo ""
	@echo "Add the following line to your ~/.bashrc (or ~/.bash_profile):"
	@echo ""
	@echo "    source $(PREFIX)/share/fzf-complete/fzf-complete.bash"
	@echo ""
	@echo "Path picker:     fcb [DIR]   (prints selected paths; Ctrl-F inserts)"
	@echo "Presets helper:  S=? . $(PREFIX)/share/fzf-complete/scripts/fcb-ctl"
	@echo "Config command:  fcb-ctl get / fcb-ctl set / fcb-ctl bindings / fcb-ctl mdbook   ($(PREFIX)/bin/fcb-ctl)"
	@echo "Man pages:       man fzf-complete   man fcb   man fcb-ctl"
	@echo "Edit settings:   make config   (or edit $(USER_CONF))"
	@echo "Then reload your shell or open a new terminal."

uninstall:
	@echo "==> Removing fzf-complete from $(INSTALL_DIR)"
	rm -f "$(INSTALL_DIR)/$(SCRIPT)" "$(INSTALL_DIR)/$(CONF_EXAMPLE)"
	for h in $(HELPERS) fcb fcb-ctl; do rm -f "$(INSTALL_DIR)/scripts/$$h"; done
	rm -f "$(INSTALL_DIR)/examples/git-source.bash"
	rm -f "$(INSTALL_DIR)/docs/fzf-complete.7" "$(INSTALL_DIR)/docs/fcb.1" "$(INSTALL_DIR)/docs/fcb-ctl.1" "$(INSTALL_DIR)/docs/book.toml"
	rm -rf "$(INSTALL_DIR)/docs/src" "$(INSTALL_DIR)/docs/book"
	rm -f "$(DESTDIR)$(PREFIX)/share/man/man7/fzf-complete.7"
	rm -f "$(DESTDIR)$(PREFIX)/share/man/man1/fcb.1" "$(DESTDIR)$(PREFIX)/share/man/man1/fcb-ctl.1"
	rm -f "$(DESTDIR)$(PREFIX)/bin/fcb" "$(DESTDIR)$(PREFIX)/bin/fcb-ctl"
	rmdir "$(INSTALL_DIR)/scripts" "$(INSTALL_DIR)/examples" "$(INSTALL_DIR)/docs" "$(INSTALL_DIR)" 2>/dev/null || true
	@if [ "$(PURGE)" = "1" ]; then \
	  echo "==> PURGE=1: removing user config"; \
	  rm -f "$(USER_CONF)"; rmdir "$(USER_CONF_DIR)" 2>/dev/null || true; \
	  echo "  Removed $(USER_CONF) (and config dir if empty)"; \
	else \
	  echo "Uninstalled (user config at $(USER_CONF) was left untouched)."; \
	  echo "  Tip: make uninstall PURGE=1  to delete the config too."; \
	fi

test:
	bash t/run.bash

config:
	@if [ ! -f "$(USER_CONF)" ]; then \
	  echo "Config not found. Creating from template..."; \
	  install -d "$(USER_CONF_DIR)"; install -m 644 "$(CONF_EXAMPLE)" "$(USER_CONF)"; \
	fi
	@echo "Opening $(USER_CONF) with $(EDITOR)"
	$(EDITOR) "$(USER_CONF)"

book:
	@command -v mdbook >/dev/null 2>&1 || { \
	  echo "mdbook not found. Install with:  cargo install mdbook"; exit 1; }
	cd docs && mdbook build
	@echo "Built: docs/book/index.html"

book-serve:
	@command -v mdbook >/dev/null 2>&1 || { \
	  echo "mdbook not found. Install with:  cargo install mdbook"; exit 1; }
	cd docs && mdbook serve --open

book-open: book
	@index="docs/book/index.html"; \
	if command -v xdg-open >/dev/null 2>&1; then xdg-open "$$index"; \
	elif command -v open >/dev/null 2>&1; then open "$$index"; \
	else echo "Open $$index in your browser"; fi
