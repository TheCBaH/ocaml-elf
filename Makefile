OPAM_EXEC = opam exec --
DUNE = $(OPAM_EXEC) dune

.PHONY: deps build test test-gnu test-system test-js fuzz fmt fmt-check ci install-test clean

deps:
	opam install . --deps-only --with-test -y

build:
	$(DUNE) build @all

test:
	$(DUNE) build @runtest

# Tests that need cross binutils or QEMU. A missing tool prints SKIP unless
# ELF_REQUIRE_TOOLCHAIN=1.
test-gnu:
	$(DUNE) build @test-gnu

test-system:
	$(DUNE) build @test-system

test-js:
	$(DUNE) build @test-js

fuzz:
	ELF_FUZZ_N=100000 $(DUNE) exec test/unit/test_fuzz.exe

fmt:
	$(DUNE) build @fmt --auto-promote

fmt-check:
	$(DUNE) build @fmt

ci: fmt-check build test

# `opam install` of a `git archive HEAD` in a new switch (nothing else installed): err_trace comes
# from elf.opam's pin-depends, as for a user. Checks the err_trace tag pin and that every installed
# compilation unit is named Elf or Elf_*.
install-test:
	nc=$$(opam var bin)/namespace-check && d=$$(mktemp -d /tmp/elf-install.XXXXXX) && git -c safe.directory='*' archive HEAD | tar -x -C "$$d" && cd "$$d" && \
	  opam switch create ./sw ocaml-base-compiler.$$(opam exec -- ocamlc -version) --yes --no-install && \
	  eval "$$(opam env --switch=./sw --set-switch)" && \
	  opam install ./elf.opam --yes --with-test && \
	  elf-inspect --help >/dev/null && \
	  opam list --installed --columns=name,version,pin err_trace && \
	  opam list --installed --columns=name,pin err_trace | grep -q "$$(sed -n 's/.*err_trace\.git#\([^"]*\)".*/\1/p' elf.opam)" && \
	  "$$nc" --fail --prefix Elf --expect-libs scripts/namespace.expect \
	    "install=$$(opam var lib)/elf"; rc=$$?; \
	  cd /; opam switch remove "$$d/sw" --yes; rm -rf "$$d"; exit $$rc

clean:
	$(DUNE) clean
