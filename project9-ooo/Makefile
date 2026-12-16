IVERILOG ?= iverilog
PYTHON ?= python3
YOSYS ?= yosys
BUILD_DIR ?= build
RTL := $(shell cat rtl/files.f)
CASE ?= ooo-load-bypass
CPI_CASE ?= assembly-
BACKEND_WIDTH ?= 4
TOP ?= hart

.PHONY: compile lint check test test-quick test-predict-off test-narrow test-backend2 cpi cpi-narrow width-compare backend-compare debug synth

compile: $(BUILD_DIR)/hart

$(BUILD_DIR):
	mkdir -p $@

$(BUILD_DIR)/hart: $(RTL) rtl/files.f | $(BUILD_DIR)
	$(IVERILOG) -g2012 -Wall -s hart -o $@ -c rtl/files.f

lint: compile
	$(PYTHON) tb/check_sources.py

check: lint test test-backend2 test-narrow

test:
	$(PYTHON) tb/run_tests.py --backend-width $(BACKEND_WIDTH)

test-quick:
	$(PYTHON) tb/run_tests.py --quick --backend-width $(BACKEND_WIDTH)

test-predict-off:
	$(PYTHON) tb/run_tests.py --quick --no-predict --backend-width $(BACKEND_WIDTH)

test-narrow:
	$(PYTHON) tb/run_tests.py --quick --narrow

test-backend2:
	$(PYTHON) tb/run_tests.py --quick --backend-width 2

cpi: | $(BUILD_DIR)
	$(PYTHON) tb/run_cpi.py --case $(CPI_CASE) --config 5 --backend-width $(BACKEND_WIDTH) --baseline docs/cpi-before-exec4.json --output $(BUILD_DIR)/cpi.json

cpi-narrow: | $(BUILD_DIR)
	$(PYTHON) tb/run_cpi.py --case $(CPI_CASE) --config 5 --narrow --output $(BUILD_DIR)/cpi-narrow.json

width-compare: cpi-narrow
	$(PYTHON) tb/run_cpi.py --case $(CPI_CASE) --config 5 --backend-width $(BACKEND_WIDTH) --baseline $(BUILD_DIR)/cpi-narrow.json --output $(BUILD_DIR)/cpi.json

backend-compare: | $(BUILD_DIR)
	$(PYTHON) tb/run_cpi.py --case $(CPI_CASE) --config 5 --backend-width 2 --output $(BUILD_DIR)/cpi-backend2.json
	$(PYTHON) tb/run_cpi.py --case $(CPI_CASE) --config 5 --backend-width 4 --baseline $(BUILD_DIR)/cpi-backend2.json --output $(BUILD_DIR)/cpi.json

debug: | $(BUILD_DIR)
	$(PYTHON) tb/run_tests.py --case $(CASE) --config 1 --wave $(BUILD_DIR)/$(CASE).vcd --trace $(BUILD_DIR)/$(CASE).trace

# Requires a Yosys build with the slang SystemVerilog frontend.
synth: | $(BUILD_DIR)
	$(YOSYS) -Q -T -l $(BUILD_DIR)/synthesis-$(TOP).log -p "read_slang -j 1 --top $(TOP) -f rtl/files.f; hierarchy -check -top $(TOP); proc; opt; check -assert; stat"
