SHELL := /bin/bash
.DEFAULT_GOAL := build

MAIN := main.tex
BUILD_DIR := build
PDF_BASENAME ?= template_fs0000_hliddal
OUTPUT_PDF := $(PDF_BASENAME).pdf
OUTPUT_SYNC := $(PDF_BASENAME).synctex.gz
SYNCTEX ?= 1
LATEXMK_FORCE ?=
LATEXMK_FLAGS := -interaction=nonstopmode -file-line-error -lualatex
ifeq ($(SYNCTEX),1)
LATEXMK_FLAGS += -synctex=1
endif


# Identity (Forks überschreiben diese; müssen zu styles/75_pdf_identity.tex passen).
SUBJECT_TITLE ?= ZSF Template
LOCAL_BUILD_DATE ?= $(shell date +%Y-%m-%d)
RELEASE_ID ?= DEV-$(LOCAL_BUILD_DATE)
RELEASE_LABEL = $(subst DEV-,DEV\space\textperiodcentered\space ,$(RELEASE_ID))
BUILD_STAMP ?= $(shell date -u +%Y%m%dT%H%M%SZ)
GIT_COMMIT ?= $(shell git rev-parse --short HEAD 2>/dev/null || echo nogit)
LATEX_DEFS := \def\ZSFSubjectTitle{$(SUBJECT_TITLE)}\def\ZSFReleaseID{$(RELEASE_ID)}\def\ZSFReleaseLabel{$(RELEASE_LABEL)}\def\ZSFBuildStamp{$(BUILD_STAMP)}\def\ZSFGitCommit{$(GIT_COMMIT)}
IDENTITY_STAMP := $(BUILD_DIR)/.zsf-identity
IDENTITY_KEY := $(RELEASE_ID)|$(GIT_COMMIT)
IDENTITY_FORCE := $(shell if [ ! -f "$(IDENTITY_STAMP)" ] || [ "$$(cat "$(IDENTITY_STAMP)")" != "$(IDENTITY_KEY)" ]; then printf '%s' '-g'; fi)

# Optional local-only automation; Makefile.local is gitignored.
-include Makefile.local

.PHONY: build rebuild clean all release-proof print-pdf-basename print-release-id catalog catalog-rebuild catalog-status

build:
	INDEXSTYLE="$(CURDIR)/styles:" \
	latexmk $(LATEXMK_FORCE) $(IDENTITY_FORCE) $(LATEXMK_FLAGS) -outdir=$(BUILD_DIR) -auxdir=$(BUILD_DIR) \
		-e '$$makeindex = q{upmendex -r -s zsfindex.ist %O -o %D %S || { test ! -s %S && touch %D; }};' \
		-pdflualatex="lualatex %O '$(LATEX_DEFS)\input{%S}'" $(MAIN)
	@cp $(BUILD_DIR)/main.pdf "$(OUTPUT_PDF)"
	@if [ "$(SYNCTEX)" = "1" ] && [ -f "$(BUILD_DIR)/main.synctex.gz" ]; then cp "$(BUILD_DIR)/main.synctex.gz" "$(OUTPUT_SYNC)"; fi
	@printf '%s\n' "$(IDENTITY_KEY)" > "$(IDENTITY_STAMP)"

rebuild: LATEXMK_FORCE := -g
rebuild: build

# --- Baustein-Katalog ---------------------------------------------------
# Zweites Dokument neben main.tex: reiht jeden sichtbaren Baustein mit
# identischem Mustertext nebeneinander, damit Redundanz auffaellt. Nutzt
# dieselbe preamble.tex und dieselben styles/ wie die ZSF — sonst beurteilte
# man etwas anderes als das, was im Satz tatsaechlich passiert.
#
# Eigener outdir, damit die Aux-Dateien nicht mit denen von main.tex
# kollidieren. Laeuft aus dem Repo-Root, weil catalog.tex root-relativ
# inputtet. Der Katalog zeigt die verfügbaren Bausteine.
catalog:
	@mkdir -p $(BUILD_DIR)/catalog
	INDEXSTYLE="$(CURDIR)/styles:" \
	latexmk $(LATEXMK_FORCE) $(LATEXMK_FLAGS) -outdir=$(BUILD_DIR)/catalog -auxdir=$(BUILD_DIR)/catalog \
		-e '$$makeindex = q{upmendex -r -s zsfindex.ist %O -o %D %S || { test ! -s %S && touch %D; }};' \
		-pdflualatex="lualatex %O '$(LATEX_DEFS)\input{%S}'" catalog/catalog.tex
	@cp $(BUILD_DIR)/catalog/catalog.pdf catalog.pdf
	@echo "Katalog gebaut: catalog.pdf"

catalog-rebuild: LATEXMK_FORCE := -g
catalog-rebuild: catalog

# Frische-Hinweis, kein Gate. catalog.pdf ist versioniert und bildet damit
# einen Systemstand ab — ein veraltetes PDF im Repo behauptet etwas Falsches.
# Bewusst nur eine Meldung: Wer an der ZSF arbeitet, muss den Katalog nicht
# mitziehen, und ein Build im Alltags-Gate spraengte dessen Zeitbudget.
# Vergleicht mtime und ist damit groeber als latexmk (das Inhalte vergleicht) —
# ein Fehlalarm kostet nur ein 'make catalog', das dann nichts zu tun findet.
catalog-status:
	@if [ ! -f catalog.pdf ]; then \
	  echo "Katalog: catalog.pdf fehlt — 'make catalog'."; \
	elif [ -n "$$(find catalog preamble.tex styles -name '*.tex' -newer catalog.pdf -print -quit 2>/dev/null)" ]; then \
	  echo "Katalog: catalog.pdf ist VERALTET — 'make catalog' vor dem Commit."; \
	else \
	  echo "Katalog: catalog.pdf aktuell."; \
	fi

print-pdf-basename:
	@echo "$(PDF_BASENAME)"

print-release-id:
	@echo "$(RELEASE_ID)"

release-proof:
	@mkdir -p $(BUILD_DIR)
	@shasum -a 256 "$(OUTPUT_PDF)" > $(BUILD_DIR)/main.pdf.sha256
	@echo "Wrote $(BUILD_DIR)/main.pdf.sha256"

clean:
	rm -rf $(BUILD_DIR)
	rm -f *.aux *.fdb_latexmk *.fls *.log *.out *.synctex.gz *.toc *.bbl *.blg *.bcf *.run.xml *.idx *.ilg *.ind

all: build
