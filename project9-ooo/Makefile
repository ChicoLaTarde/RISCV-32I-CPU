IVERILOG ?= iverilog
PYTHON ?= python3
YOSYS ?= yosys
BUILD_DIR ?= build
RTL := $(shell cat rtl/files.f)
CASE ?= ooo-load-bypass
CPI_CASE ?= assembly-
TOP ?= dual_core

.PHONY: compile lint check test test-quick test-predict-off dual-test cpi dual-cpi debug synth

compile: $(BUILD_DIR)/hart $(BUILD_DIR)/dual_core

$(BUILD_DIR):
	mkdir -p $@

$(BUILD_DIR)/hart: $(RTL) rtl/files.f | $(BUILD_DIR)
	$(IVERILOG) -g2012 -Wall -s hart -o $@ -c rtl/files.f

$(BUILD_DIR)/dual_core: $(RTL) rtl/files.f | $(BUILD_DIR)
	$(IVERILOG) -g2012 -Wall -s dual_core -o $@ -c rtl/files.f

lint: compile
	$(PYTHON) tb/check_sources.py

check: lint test dual-test

test:
	$(PYTHON) tb/run_tests.py

test-quick:
	$(PYTHON) tb/run_tests.py --quick

test-predict-off:
	$(PYTHON) tb/run_tests.py --quick --no-predict

dual-test:
	$(PYTHON) tb/run_dual_tests.py

cpi: | $(BUILD_DIR)
	$(PYTHON) tb/run_cpi.py --case $(CPI_CASE) --config 5 --baseline docs/cpi-before.json --output $(BUILD_DIR)/cpi.json

dual-cpi: | $(BUILD_DIR)
	$(PYTHON) tb/run_dual_tests.py --case both-sort --config 0 --output $(BUILD_DIR)/dual-cpi.json

debug: | $(BUILD_DIR)
	$(PYTHON) tb/run_tests.py --case $(CASE) --config 1 --wave $(BUILD_DIR)/$(CASE).vcd --trace $(BUILD_DIR)/$(CASE).trace

# Requires a Yosys build with the slang SystemVerilog frontend.
synth: | $(BUILD_DIR)
	$(YOSYS) -Q -T -l $(BUILD_DIR)/synthesis-$(TOP).log -p "read_slang -j 1 --top $(TOP) -f rtl/files.f; hierarchy -check -top $(TOP); proc; opt; check -assert; stat"
