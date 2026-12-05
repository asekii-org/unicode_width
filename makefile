CRYSTAL ?= crystal
THREADS ?= 2

.PHONY: all help spec bench ucd tables

all: help

help:               ## Show this help
	@grep -E '^[a-zA-Z_-]+:.*?## ' $(MAKEFILE_LIST) | awk 'BEGIN {FS = ":.*?## "}; {printf "  \033[36mmake %-18s\033[0m \033[2;37m%s\033[0m\n", $$1, $$2}'

spec:               ## Run spec suite
	$(CRYSTAL) spec --threads $(THREADS)

bench:              ## Run bench suite
	@rm -f bench-suite
	$(CRYSTAL) build --release --no-debug --threads $(THREADS) $(wildcard bench/*/*_bench.cr) -o bench-suite
	./bench-suite
	@rm -f bench-suite

ucd:                ## Replace the vendored Unicode files in .ucd/ with those of unicode.org
	$(CRYSTAL) run --threads $(THREADS) tools/gen_tables.cr -- --fetch

tables:             ## Regenerate src/unicode_width/data/tables.bin from .ucd/
	$(CRYSTAL) run --threads $(THREADS) tools/gen_tables.cr
