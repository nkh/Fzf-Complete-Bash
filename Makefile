# Makefile for fzf-complete
#
# Targets:
#   make check      verify dependencies (fzf, lscolors and GNU find are required)
#   make install    install script, config template, helpers, docs, man pages, fcb and fcb-ctl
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
SCRIPT       = fcb-complete.bash
CONF_EXAMPLE = fcb-complete.conf
FCB          = scripts/fcb
FCB_CTL      = scripts/fcb-ctl
COMMON       = scripts/lib/fcb-common.bash
CONFIG_LIB   = scripts/lib/fcb-config.bash
BOOKMARK_LIB = scripts/lib/fcb-bookmarks.bash
OPTIONS_LIB  = scripts/lib/fcb-fzf-options.bash
PREVIEW_LIB  = scripts/lib/fcb-preview-defaults.bash
BINDINGS_GEN = scripts/fcb-bindings-doc
BINDINGS_DATA = scripts/lib/bindings.tsv
BINDINGS_DOC = BINDINGS.md
FS_CONF      = plugins/fs/fcb-fs.conf
FS_DEFAULTS  = plugins/fs/fcb-fs-defaults.bash
FS_HELPERS   = plugins/fs/fcb-source-fs plugins/fs/fcb-bookmarks plugins/fs/fcb-preview-zoom plugins/fs/fcb-preview
GIT_CONF     = plugins/git/fcb-git.conf
GIT_DEFAULTS = plugins/git/fcb-git-defaults.bash
GIT_HELPERS  = plugins/git/fcb-git-source plugins/git/fcb-git-filter plugins/git/fcb-git-bindings plugins/git/fcb-git-state
FD_SOURCE    = plugins/fd/fcb-fd-source
FD_FILTER    = plugins/fd/fcb-fd-filter
RG_SOURCE    = plugins/rg/fcb-rg-source
RG_FILTER    = plugins/rg/fcb-rg-filter
PLUGINS_HELPER = scripts/fcb-plugins
FCB_CTL_COMPLETION = scripts/fcb-ctl-completion.bash
PRESETS      = presets/default presets/reset presets/size-and-dirs presets/preview presets/navigation presets/git presets/exclude-junk presets/hide-hidden presets/files-only presets/dirs-only presets/depth-3 presets/subdirs presets/full-height presets/all
MAN7         = docs/fzf-complete.7
MAN1         = docs/fcb.1 docs/fcb-ctl.1
FZF_MIN     ?= 0.70.0
BASH_PATH   := $(shell command -v bash 2>/dev/null)
BASH_SHEBANG = $(if $(BASH_PATH),$(BASH_PATH),/usr/bin/env bash)
BUILD_SHA   := $(shell git rev-parse HEAD 2>/dev/null)

# Install an executable Bash script, use the local bash path in its shebang,
# and embed the commit SHA1 for installed copies without a git checkout.
define install_script
install -m 755 "$(1)" "$(2)" && sed -e '1s|^#!/usr/bin/env bash$$|#!$(BASH_SHEBANG)|' -e 's|__FCB_BUILD_SHA__|$(BUILD_SHA)|g' "$(2)" > "$(2).tmp" && mv -f "$(2).tmp" "$(2)" && chmod 755 "$(2)"
endef

XDG_CONFIG_HOME ?= $(HOME)/.config
USER_CONF_DIR    = $(XDG_CONFIG_HOME)/fzf-complete
USER_CONF        = $(USER_CONF_DIR)/config
EDITOR ?= vi

# Recipes stay quiet. Only target messages and errors are printed.
.SILENT:

.PHONY: check _check_files install uninstall config test test-time bindings help book book-serve book-open

help:
	@echo "fzf-complete - available targets:"
	@echo "  make check       Verify that required dependencies are installed"
	@echo "  make install     Install to $(PREFIX)/share/fzf-complete and $(PREFIX)/bin/fcb, $(PREFIX)/bin/fcb-ctl"
	@echo "                   and create $(USER_CONF) if it does not exist"
	@echo "  make uninstall   Remove installed files (keeps user config)"
	@echo "  make uninstall PURGE=1  Also delete user config"
	@echo "  make config      Open $(USER_CONF) in \$$EDITOR ($(EDITOR))"
	@echo "  make test        Run the test suite"
	@echo "  make test-time   Run tests and print the slowest ones"
	@echo "  make bindings    Regenerate BINDINGS.md from scripts/lib/bindings.tsv"
	@echo "  make book        Build mdBook HTML docs into docs/book/"
	@echo "  make book-serve  Build and serve mdBook (live reload)"
	@echo "  make book-open   Build mdBook and open in a browser"
	@echo ""
	@echo "Override PREFIX (default: /usr/local) if desired:"
	@echo "  make install PREFIX=\$$HOME/.local"

check:
	@missing=0; \
	if ! command -v bash >/dev/null 2>&1; then echo "Missing: bash"; missing=1; fi; \
	for c in awk sed sort cut paste tee; do \
	  command -v $$c >/dev/null 2>&1 || { echo "Missing: $$c"; missing=1; }; \
	done; \
	if ! command -v find >/dev/null 2>&1; then \
	  echo "Missing: find (GNU findutils required)"; missing=1; \
	elif ! find --version 2>/dev/null | grep -qi 'GNU findutils'; then \
	  echo "Missing: GNU find (findutils required)"; missing=1; \
	fi; \
	if ! command -v fzf >/dev/null 2>&1; then \
	  echo "Missing: fzf (https://github.com/junegunn/fzf)"; missing=1; \
	else \
	  v=$$(fzf --version 2>/dev/null | awk '{print $$1}'); \
	  if ! printf '%s\n%s\n' "$(FZF_MIN)" "$$v" | sort -V -C; then \
	    echo "fzf $$v is too old (need >= $(FZF_MIN))"; missing=1; \
	  fi; \
	fi; \
	if ! command -v lscolors >/dev/null 2>&1; then \
	  echo "Missing: lscolors (required for colour)"; missing=1; \
	fi; \
	if [ "$$missing" -ne 0 ]; then \
	  echo "Install the missing dependencies, then run make check again."; exit 1; \
	fi
	@echo "Dependencies OK."

_check_files:
	@missing=0; \
	for f in "$(SCRIPT)" "$(CONF_EXAMPLE)" "$(FCB)" "$(FCB_CTL)" "$(COMMON)" "$(CONFIG_LIB)" "$(BOOKMARK_LIB)" "$(OPTIONS_LIB)" "$(PREVIEW_LIB)" "$(BINDINGS_GEN)" "$(BINDINGS_DATA)" "$(FS_CONF)" "$(FS_DEFAULTS)" $(FS_HELPERS) plugins/fs/README.md \
	         "$(GIT_CONF)" "$(GIT_DEFAULTS)" $(GIT_HELPERS) plugins/git/README.md \
	         "$(FD_SOURCE)" "$(FD_FILTER)" plugins/fd/fcb-fd.conf plugins/fd/fcb-fd-defaults.bash plugins/fd/README.md \
	         "$(RG_SOURCE)" "$(RG_FILTER)" plugins/rg/fcb-rg.conf plugins/rg/fcb-rg-defaults.bash plugins/rg/README.md \
	         "$(PLUGINS_HELPER)" scripts/fcb-gitignore "$(FCB_CTL_COMPLETION)" $(PRESETS) "$(MAN7)" $(MAN1); do \
	  if [ ! -f "$$f" ]; then echo "  [MISSING] $$f"; missing=1; fi; \
	done; \
	if [ "$$missing" -ne 0 ]; then echo "Project files missing - run make from the repository root."; exit 1; fi

install: _check_files check
	@echo "Installing fzf-complete to $(INSTALL_DIR)"
	rm -f "$(INSTALL_DIR)/fzf-complete.bash" "$(INSTALL_DIR)/fzf-complete.conf"
	rm -f "$(INSTALL_DIR)/scripts"/fcb-bookmarks "$(INSTALL_DIR)/scripts"/fcb-info "$(INSTALL_DIR)/scripts"/fcb-pick "$(INSTALL_DIR)/scripts"/fcb-preview "$(INSTALL_DIR)/scripts"/fcb-reload "$(INSTALL_DIR)/scripts"/fcb-sel-*
	rm -rf "$(INSTALL_DIR)/examples"
	install -d "$(INSTALL_DIR)/plugins/fs" "$(INSTALL_DIR)/plugins/git" "$(INSTALL_DIR)/plugins/fd" "$(INSTALL_DIR)/plugins/rg" "$(INSTALL_DIR)/plugins/template" "$(INSTALL_DIR)/scripts/recipes" "$(INSTALL_DIR)/scripts/lib" "$(INSTALL_DIR)/docs"
	install -m 644 "$(SCRIPT)" "$(INSTALL_DIR)/$(SCRIPT)"
	install -m 644 "$(CONF_EXAMPLE)" "$(INSTALL_DIR)/$(CONF_EXAMPLE)"
	for h in plugins/fs/*; do \
	  case "$$h" in \
	    *.conf|*.bash|*.md|*/fcb-help) install -m 644 "$$h" "$(INSTALL_DIR)/plugins/fs/$${h##*/}" ;; \
	    *) $(call install_script,$$h,$(INSTALL_DIR)/plugins/fs/$${h##*/}) ;; \
	  esac; \
	done
	for h in plugins/template/*; do \
	  case "$$h" in \
	    *.conf|*.bash|*.md|*/fcb-help) install -m 644 "$$h" "$(INSTALL_DIR)/plugins/template/$${h##*/}" ;; \
	    *) $(call install_script,$$h,$(INSTALL_DIR)/plugins/template/$${h##*/}) ;; \
	  esac; \
	done
	for h in plugins/fd/* plugins/rg/*; do \
	  d=$${h%/*}; d=$${d##*/}; \
	  case "$$h" in \
	    *.conf|*.bash|*.md|*/fcb-help) install -m 644 "$$h" "$(INSTALL_DIR)/plugins/$$d/$${h##*/}" ;; \
	    *) $(call install_script,$$h,$(INSTALL_DIR)/plugins/$$d/$${h##*/}) ;; \
	  esac; \
	done
	$(call install_script,$(PLUGINS_HELPER),$(INSTALL_DIR)/scripts/fcb-plugins)
	$(call install_script,scripts/fcb-gitignore,$(INSTALL_DIR)/scripts/fcb-gitignore)
	install -m 644 "$(FCB_CTL_COMPLETION)" "$(INSTALL_DIR)/scripts/fcb-ctl-completion.bash"
	install -d "$(INSTALL_DIR)/presets"
	for p in presets/*; do install -m 644 "$$p" "$(INSTALL_DIR)/presets/$${p##*/}"; done
	install -m 644 scripts/recipes/git.bash "$(INSTALL_DIR)/scripts/recipes/git.bash"
	install -m 644 "$(COMMON)" "$(INSTALL_DIR)/scripts/lib/fcb-common.bash"
	install -m 644 "$(CONFIG_LIB)" "$(INSTALL_DIR)/scripts/lib/fcb-config.bash"
	install -m 644 "$(BOOKMARK_LIB)" "$(INSTALL_DIR)/scripts/lib/fcb-bookmarks.bash"
	install -m 644 "$(OPTIONS_LIB)" "$(INSTALL_DIR)/scripts/lib/fcb-fzf-options.bash"
	install -m 644 "$(PREVIEW_LIB)" "$(INSTALL_DIR)/scripts/lib/fcb-preview-defaults.bash"
	install -m 644 "$(GIT_CONF)" "$(INSTALL_DIR)/plugins/git/fcb-git.conf"
	install -m 644 "$(GIT_DEFAULTS)" "$(INSTALL_DIR)/plugins/git/fcb-git-defaults.bash"
	for h in $(GIT_HELPERS); do $(call install_script,$$h,$(INSTALL_DIR)/plugins/git/$${h##*/}); done
	install -m 644 plugins/git/README.md "$(INSTALL_DIR)/plugins/git/README.md"
	install -m 644 plugins/fs/README.md "$(INSTALL_DIR)/plugins/fs/README.md"
	$(call install_script,$(FCB),$(INSTALL_DIR)/scripts/fcb)
	$(call install_script,$(FCB_CTL),$(INSTALL_DIR)/scripts/fcb-ctl)
	install -d "$(DESTDIR)$(PREFIX)/bin"
	$(call install_script,$(FCB),$(DESTDIR)$(PREFIX)/bin/fcb)
	$(call install_script,$(FCB_CTL),$(DESTDIR)$(PREFIX)/bin/fcb-ctl)
	install -d "$(INSTALL_DIR)/docs" "$(DESTDIR)$(PREFIX)/share/man/man7" "$(DESTDIR)$(PREFIX)/share/man/man1"
	install -m 644 "$(MAN7)" "$(INSTALL_DIR)/docs/fzf-complete.7"
	install -m 644 "$(MAN7)" "$(DESTDIR)$(PREFIX)/share/man/man7/fzf-complete.7"
	"$(BINDINGS_GEN)" > "$(INSTALL_DIR)/BINDINGS.md"
	for m in $(MAN1); do \
	  install -m 644 "$$m" "$(INSTALL_DIR)/docs/$${m##*/}"; \
	  install -m 644 "$$m" "$(DESTDIR)$(PREFIX)/share/man/man1/$${m##*/}"; \
	done
	@if [ -f docs/book.toml ]; then \
	  if command -v mdbook >/dev/null 2>&1; then \
	    (cd docs && mdbook build >/dev/null 2>&1) || echo "Warning: mdbook build failed"; \
	  fi; \
	  install -m 644 docs/book.toml "$(INSTALL_DIR)/docs/book.toml"; \
	  rm -rf "$(INSTALL_DIR)/docs/src"; \
	  cp -R docs/src "$(INSTALL_DIR)/docs/src"; \
	fi
	@if [ -d docs/book ]; then \
	  rm -rf "$(INSTALL_DIR)/docs/book"; \
	  cp -R docs/book "$(INSTALL_DIR)/docs/book"; \
	fi
	@install -d "$(USER_CONF_DIR)"; \
	for p in presets/*; do \
	  name=$${p##*/}; \
	  if [ ! -e "$(USER_CONF_DIR)/$$name" ]; then \
	    install -m 644 "$$p" "$(USER_CONF_DIR)/$$name"; \
	  fi; \
	done
	@if [ -f "$(USER_CONF)" ]; then \
	  echo "Config kept: $(USER_CONF)"; \
	else \
	  install -m 644 "$(CONF_EXAMPLE)" "$(USER_CONF)"; \
	  echo "Config created: $(USER_CONF)"; \
	fi
	@echo "Installed."
	@echo "Add this line to your ~/.bashrc, then open a new terminal:"
	@echo "    source $(PREFIX)/share/fzf-complete/fcb-complete.bash"
	@echo "Man pages: man fzf-complete, man fcb, man fcb-ctl"

uninstall:
	@echo "==> Removing fzf-complete from $(INSTALL_DIR)"
	rm -f "$(INSTALL_DIR)/$(SCRIPT)" "$(INSTALL_DIR)/$(CONF_EXAMPLE)"
	rm -f "$(INSTALL_DIR)/fzf-complete.bash" "$(INSTALL_DIR)/fzf-complete.conf"
	rm -f "$(INSTALL_DIR)/scripts/fcb" "$(INSTALL_DIR)/scripts/fcb-ctl" "$(INSTALL_DIR)/scripts/fcb-plugins" "$(INSTALL_DIR)/scripts/fcb-gitignore" "$(INSTALL_DIR)/scripts/fcb-ctl-completion.bash"
	rm -f "$(INSTALL_DIR)/scripts"/fcb-bookmarks "$(INSTALL_DIR)/scripts"/fcb-info "$(INSTALL_DIR)/scripts"/fcb-pick "$(INSTALL_DIR)/scripts"/fcb-preview "$(INSTALL_DIR)/scripts"/fcb-reload "$(INSTALL_DIR)/scripts"/fcb-sel-*
	rm -rf "$(INSTALL_DIR)/examples" "$(INSTALL_DIR)/presets"
	rm -rf "$(INSTALL_DIR)/plugins/fs" "$(INSTALL_DIR)/plugins/git" "$(INSTALL_DIR)/plugins/fd" "$(INSTALL_DIR)/plugins/rg" "$(INSTALL_DIR)/plugins/template" "$(INSTALL_DIR)/scripts/recipes" "$(INSTALL_DIR)/scripts/lib"
	rm -f "$(INSTALL_DIR)/docs/fzf-complete.7" "$(INSTALL_DIR)/docs/fcb.1" "$(INSTALL_DIR)/docs/fcb-ctl.1" "$(INSTALL_DIR)/docs/book.toml"
	rm -rf "$(INSTALL_DIR)/docs/src" "$(INSTALL_DIR)/docs/book"
	rm -f "$(DESTDIR)$(PREFIX)/share/man/man7/fzf-complete.7"
	rm -f "$(DESTDIR)$(PREFIX)/share/man/man1/fcb.1" "$(DESTDIR)$(PREFIX)/share/man/man1/fcb-ctl.1"
	rm -f "$(DESTDIR)$(PREFIX)/bin/fcb" "$(DESTDIR)$(PREFIX)/bin/fcb-ctl"
	rmdir "$(INSTALL_DIR)/plugins" "$(INSTALL_DIR)/scripts" "$(INSTALL_DIR)/examples" "$(INSTALL_DIR)/docs" "$(INSTALL_DIR)" 2>/dev/null || true
	@if [ "$(PURGE)" = "1" ]; then \
	  echo "==> PURGE=1: removing user config"; \
	  rm -f "$(USER_CONF)"; \
	  for p in presets/*; do name=$${p##*/}; rm -f "$(USER_CONF_DIR)/$$name" 2>/dev/null || true; done; \
	  rmdir "$(USER_CONF_DIR)" 2>/dev/null || true; \
	  echo "  Removed $(USER_CONF) (and config dir if empty)"; \
	else \
	  echo "Uninstalled (user config at $(USER_CONF) was left untouched)."; \
	  echo "  Tip: make uninstall PURGE=1  to delete the config too."; \
	fi

test:
	bash t/run.bash

bindings:
	"$(BINDINGS_GEN)" > "$(BINDINGS_DOC)"
	@echo "Generated $(BINDINGS_DOC)"

test-time:
	@tmp=$$(mktemp); fail=0; \
	for t in t/[0-9]*.bash; do \
	  start=$$(date +%s%N); bash "$$t" >/dev/null 2>&1; rc=$$?; end=$$(date +%s%N); \
	  ms=$$(( (end - start) / 1000000 )); printf '%6d ms  %s\n' "$$ms" "$$t" >> "$$tmp"; \
	  if [ $$rc -ne 0 ]; then fail=1; fi; \
	done; \
	if command -v go >/dev/null 2>&1 && [ -d classic-go ]; then \
	  start=$$(date +%s%N); (cd classic-go && go test ./... >/dev/null 2>&1); rc=$$?; end=$$(date +%s%N); \
	  ms=$$(( (end - start) / 1000000 )); echo "$$ms classic-go go test" >> "$$tmp"; \
	  if [ $$rc -ne 0 ]; then fail=1; fi; \
	fi; \
	echo "--- slowest ---"; sort -rn "$$tmp" | head -10; rm -f "$$tmp"; exit $$fail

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
