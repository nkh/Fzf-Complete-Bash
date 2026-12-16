# Makefile for fzf-complete
#
# Targets:
#   make check      – verify required dependencies are present
#   make install    – install script + helpers + create user config (if missing)
#   make uninstall  – remove installed files (config is left untouched)
#   make config     – open the user config file in $EDITOR
#   make test       – run the non-interactive test suite
#   make help       – this help
#
# Variables (override on the command line if needed):
#   PREFIX  = /usr/local
#   DESTDIR =           (empty by default; useful for packaging)
#
# Example:
#   make install PREFIX=$HOME/.local

PREFIX  ?= /usr/local
DESTDIR ?=

SCRIPT       = fzf-complete.bash
CONF_EXAMPLE = fzf-complete.conf
INSTALL_DIR  = $(DESTDIR)$(PREFIX)/share/fzf-complete

# Project layout (paths relative to this Makefile)
FCS          = scripts/fcs
EXAMPLE_GIT  = examples/git-source.bash
DOC_ROADMAP  = docs/ROADMAP_V2.md

# User config location (XDG)
XDG_CONFIG_HOME ?= $(HOME)/.config
USER_CONF_DIR    = $(XDG_CONFIG_HOME)/fzf-complete
USER_CONF        = $(USER_CONF_DIR)/config

EDITOR ?= vi

.PHONY: check install uninstall config test help book book-serve book-open

help:
	@echo "fzf-complete – available targets:"
	@echo "  make check       Verify that required dependencies are installed"
	@echo "  make install     Install to $(PREFIX)/share/fzf-complete"
	@echo "                   and create $(USER_CONF) if it does not exist"
	@echo "  make uninstall   Remove installed files (keeps user config)"
	@echo "  make uninstall PURGE=1  Also delete user config"
	@echo "  make config      Open $(USER_CONF) in \$$EDITOR ($(EDITOR))"
	@echo "  make test        Run the non-interactive test suite"
	@echo "  make book        Build mdBook HTML docs into docs/book/"
	@echo "  make book-serve  Build and serve mdBook (live reload)"
	@echo "  make book-open   Build mdBook and open in a browser"
	@echo ""
	@echo "Override PREFIX (default: /usr/local) if desired:"
	@echo "  make install PREFIX=\$$HOME/.local"

# ---------------------------------------------------------------------------
# Dependency checks
# ---------------------------------------------------------------------------

check:
	@echo "==> Checking dependencies for fzf-complete"
	@missing=0; \
	if ! command -v bash >/dev/null 2>&1; then \
		echo "  [MISSING] bash"; missing=1; \
	else \
		echo "  [OK]      bash $$(bash --version | head -1)"; \
	fi; \
	if ! command -v fzf >/dev/null 2>&1; then \
		echo "  [MISSING] fzf  (https://github.com/junegunn/fzf)"; missing=1; \
	else \
		echo "  [OK]      fzf $$(fzf --version 2>/dev/null || echo '(version unknown)')"; \
	fi; \
	if ! command -v find >/dev/null 2>&1; then \
		echo "  [MISSING] find"; missing=1; \
	else \
		if find --version 2>/dev/null | grep -qi 'GNU findutils'; then \
			echo "  [OK]      GNU find"; \
		else \
			echo "  [WARN]    find is present but does not look like GNU findutils"; \
			echo "            ( -printf / -maxdepth are required )"; \
			missing=1; \
		fi; \
	fi; \
	if command -v lscolors >/dev/null 2>&1; then \
		echo "  [OK]      lscolors (optional)"; \
	else \
		echo "  [INFO]    lscolors not found (optional – path colouring disabled)"; \
	fi; \
	if command -v fd >/dev/null 2>&1; then \
		echo "  [OK]      fd (optional – faster discovery when FZF_COMPLETE_USE_FD=auto)"; \
	else \
		echo "  [INFO]    fd not found (optional – install fd for faster listings)"; \
	fi; \
	if command -v bat >/dev/null 2>&1; then \
		echo "  [OK]      bat (optional preview)"; \
	else \
		echo "  [INFO]    bat not found (optional – preview falls back to head)"; \
	fi; \
	if command -v tree >/dev/null 2>&1; then \
		echo "  [OK]      tree (optional preview)"; \
	else \
		echo "  [INFO]    tree not found (optional – dir preview falls back to ls)"; \
	fi; \
	if [ "$$missing" -ne 0 ]; then \
		echo ""; \
		echo "Required dependencies are missing."; \
		echo "Please install them and re-run 'make check'."; \
		exit 1; \
	fi; \
	echo "==> All required dependencies present."

# ---------------------------------------------------------------------------
# Install / uninstall
# ---------------------------------------------------------------------------

# Fail early if the project tree is incomplete (avoids cryptic install errors).
_check_files:
	@missing=0; \
	for f in "$(SCRIPT)" "$(CONF_EXAMPLE)" "$(FCS)" "$(EXAMPLE_GIT)"; do \
		if [ ! -f "$$f" ]; then \
			echo "  [MISSING] $$f"; missing=1; \
		fi; \
	done; \
	if [ "$$missing" -ne 0 ]; then \
		echo "Project files missing – run make from the repository root."; \
		exit 1; \
	fi

install: _check_files
	@-$(MAKE) -s check || echo "==> Warning: some runtime dependencies are missing (install will continue)"
	@echo "==> Installing fzf-complete to $(INSTALL_DIR)"
	install -d "$(INSTALL_DIR)"
	install -m 644 "$(SCRIPT)" "$(INSTALL_DIR)/$(SCRIPT)"
	install -m 644 "$(CONF_EXAMPLE)" "$(INSTALL_DIR)/$(CONF_EXAMPLE)"
	install -d "$(INSTALL_DIR)/scripts"
	install -m 755 "$(FCS)" "$(INSTALL_DIR)/scripts/fcs"
	install -d "$(INSTALL_DIR)/examples"
	install -m 644 "$(EXAMPLE_GIT)" "$(INSTALL_DIR)/examples/git-source.bash"
	@if [ -f "$(DOC_ROADMAP)" ]; then \
		install -d "$(INSTALL_DIR)/docs"; \
		install -m 644 "$(DOC_ROADMAP)" "$(INSTALL_DIR)/docs/ROADMAP_V2.md"; \
	fi
	@if [ -f docs/fzf-complete.7 ]; then \
		install -d "$(INSTALL_DIR)/docs"; \
		install -m 644 docs/fzf-complete.7 "$(INSTALL_DIR)/docs/fzf-complete.7"; \
		install -d "$(DESTDIR)$(PREFIX)/share/man/man7"; \
		install -m 644 docs/fzf-complete.7 "$(DESTDIR)$(PREFIX)/share/man/man7/fzf-complete.7"; \
	fi
	@if [ -f docs/fcs.1 ]; then \
		install -d "$(DESTDIR)$(PREFIX)/share/man/man1"; \
		install -m 644 docs/fcs.1 "$(DESTDIR)$(PREFIX)/share/man/man1/fcs.1"; \
	fi
	@if [ -f "$(FCS)" ]; then \
		install -d "$(DESTDIR)$(PREFIX)/bin"; \
		install -m 755 "$(FCS)" "$(DESTDIR)$(PREFIX)/bin/fcs"; \
	fi
	@echo ""
	@echo "==> User config"
	@if [ -f "$(USER_CONF)" ]; then \
		echo "  Already exists: $(USER_CONF)"; \
		echo "  (left unchanged — delete it and re-run install to recreate)"; \
	else \
		install -d "$(USER_CONF_DIR)"; \
		install -m 644 "$(CONF_EXAMPLE)" "$(USER_CONF)"; \
		echo "  Created: $(USER_CONF)"; \
	fi
	@echo ""
	@echo "Installed."
	@echo ""
	@echo "Add the following line to your ~/.bashrc (or ~/.bash_profile):"
	@echo ""
	@echo "    source $(PREFIX)/share/fzf-complete/fzf-complete.bash"
	@echo ""
	@echo "Presets helper:  S=? . $(PREFIX)/share/fzf-complete/scripts/fcs"
	@echo "Config command:  fcs get / fcs set / fcs bindings / fcs doc   ($(PREFIX)/bin/fcs)"
	@echo "Edit settings:   make config   (or edit $(USER_CONF))"
	@echo "Then reload your shell or open a new terminal."

uninstall:
	@echo "==> Removing fzf-complete from $(INSTALL_DIR)"
	rm -f "$(INSTALL_DIR)/$(SCRIPT)"
	rm -f "$(INSTALL_DIR)/$(CONF_EXAMPLE)"
	rm -f "$(INSTALL_DIR)/scripts/fcs"
	rm -f "$(INSTALL_DIR)/examples/git-source.bash"
	rm -f "$(INSTALL_DIR)/docs/ROADMAP_V2.md"
	rm -f "$(INSTALL_DIR)/docs/fzf-complete.7"
	rm -f "$(DESTDIR)$(PREFIX)/share/man/man7/fzf-complete.7"
	rm -f "$(DESTDIR)$(PREFIX)/share/man/man1/fcs.1"
	rm -f "$(DESTDIR)$(PREFIX)/bin/fcs"
	rmdir "$(INSTALL_DIR)/scripts" 2>/dev/null || true
	rmdir "$(INSTALL_DIR)/examples" 2>/dev/null || true
	rmdir "$(INSTALL_DIR)/docs" 2>/dev/null || true
	rmdir "$(INSTALL_DIR)" 2>/dev/null || true
	@if [ "$(PURGE)" = "1" ]; then \
		echo "==> PURGE=1: removing user config"; \
		rm -f "$(USER_CONF)"; \
		rmdir "$(USER_CONF_DIR)" 2>/dev/null || true; \
		echo "  Removed $(USER_CONF) (and config dir if empty)"; \
	else \
		echo "Uninstalled (user config at $(USER_CONF) was left untouched)."; \
		echo "  Tip: make uninstall PURGE=1  to delete the config too."; \
	fi

# ---------------------------------------------------------------------------
# Tests
# ---------------------------------------------------------------------------

test:
	bash t/run.bash

# ---------------------------------------------------------------------------
# Edit config
# ---------------------------------------------------------------------------

config:
	@if [ ! -f "$(USER_CONF)" ]; then \
		echo "Config not found. Creating from template..."; \
		install -d "$(USER_CONF_DIR)"; \
		install -m 644 "$(CONF_EXAMPLE)" "$(USER_CONF)"; \
	fi
	@echo "Opening $(USER_CONF) with $(EDITOR)"
	$(EDITOR) "$(USER_CONF)"

# ---------------------------------------------------------------------------
# Documentation (mdBook)
# ---------------------------------------------------------------------------

# Requires: cargo install mdbook
book:
	@command -v mdbook >/dev/null 2>&1 || { \
		echo "mdbook not found. Install with:  cargo install mdbook"; \
		echo "Or download from https://github.com/rust-lang/mdBook/releases"; \
		exit 1; \
	}
	cd docs && mdbook build
	@echo "Built: docs/book/index.html"

book-serve:
	@command -v mdbook >/dev/null 2>&1 || { \
		echo "mdbook not found. Install with:  cargo install mdbook"; \
		exit 1; \
	}
	cd docs && mdbook serve --open

book-open: book
	@index="docs/book/index.html"; \
	if command -v xdg-open >/dev/null 2>&1; then xdg-open "$$index"; \
	elif command -v open >/dev/null 2>&1; then open "$$index"; \
	else echo "Open $$index in your browser"; fi
