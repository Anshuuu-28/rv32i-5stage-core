SHELL := /bin/bash
SEEDS ?= 100

.PHONY: all build lint test perf cov synth mutation hex clean

all: lint build test

lint:
	scripts/lint.sh

build:
	scripts/vbuild.sh 0
	scripts/vbuild.sh 1

test: build
	python3 tools/run_tests.py --bp 1 --suite all --seeds $(SEEDS)
	python3 tools/run_tests.py --bp 0 --suite all --seeds $(SEEDS)

perf: build
	@python3 tools/run_tests.py --bp 0 --suite bench | grep BENCH | sed 's/^/bp=0 /'
	@python3 tools/run_tests.py --bp 1 --suite bench | grep BENCH | sed 's/^/bp=1 /'

cov: test
	verilator_coverage --annotate build/cov_annot --annotate-all --annotate-min 1 build/cov/rv_*.dat

synth:
	python3 scripts/synth_check.py

mutation:
	python3 scripts/mutation_check.py

hex:
	python3 tools/rvasm.py sw/asm/demo_fpga.s sw/hello

clean:
	rm -rf build fpga/out_* fpga/ooc
