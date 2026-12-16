IVERILOG ?= iverilog
PYTHON ?= python3
YOSYS ?= yosys
BUILD_DIR ?= build
RTL := $(shell cat rtl/files.f)
CASE ?= ooo-load-bypass
CPI_CASE ?= assembly-
TOP ?= hart

.PHONY: compile lint check test test-quick test-predict-off test-narrow cpi cpi-narrow width-compare debug synth

compile: $(BUILD_DIR)/hart

$(BUILD_DIR):
	mkdir -p $@

$(BUILD_DIR)/hart: $(RTL) rtl/files.f | $(BUILD_DIR)
	$(IVERILOG) -g2012 -Wall -s hart -o $@ -c rtl/files.f

lint: compile
	$(PYTHON) tb/check_sources.py

check: lint test test-narrow

test:
	$(PYTHON) tb/run_tests.py

test-quick:
	$(PYTHON) tb/run_tests.py --quick

test-predict-off:
	$(PYTHON) tb/run_tests.py --quick --no-predict

test-narrow:
	$(PYTHON) tb/run_tests.py --quick --narrow

cpi: | $(BUILD_DIR)
	$(PYTHON) tb/run_cpi.py --case $(CPI_CASE) --config 5 --baseline docs/cpi-before-wide.json --output $(BUILD_DIR)/cpi.json

cpi-narrow: | $(BUILD_DIR)
	$(PYTHON) tb/run_cpi.py --case $(CPI_CASE) --config 5 --narrow --output $(BUILD_DIR)/cpi-narrow.json

width-compare: cpi-narrow
	$(PYTHON) tb/run_cpi.py --case $(CPI_CASE) --config 5 --baseline $(BUILD_DIR)/cpi-narrow.json --output $(BUILD_DIR)/cpi.json

debug: | $(BUILD_DIR)
	$(PYTHON) tb/run_tests.py --case $(CASE) --config 1 --wave $(BUILD_DIR)/$(CASE).vcd --trace $(BUILD_DIR)/$(CASE).trace

# Requires a Yosys build with the slang SystemVerilog frontend.
synth: | $(BUILD_DIR)
	$(YOSYS) -Q -T -l $(BUILD_DIR)/synthesis-$(TOP).log -p "read_slang -j 1 --top $(TOP) -f rtl/files.f; hierarchy -check -top $(TOP); proc; opt; check -assert; stat"
