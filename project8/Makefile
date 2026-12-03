IVERILOG ?= iverilog
VVP ?= vvp
PYTHON ?= python3
ECE552 ?= ece552
BUILD_DIR ?= build
RISCV_PREFIX ?= riscv64-unknown-elf-

# Canonical production source list, shared with regression and CPI runners.
RTL := $(shell cat rtl/files.f)
CACHE_RTL := rtl/cache.v

.PHONY: compile lint test test-official assemble check cache-compile cache-test cache-check cpi

compile: $(BUILD_DIR)/hart_tb

$(BUILD_DIR):
	mkdir -p $@

$(BUILD_DIR)/hart_tb: $(RTL) rtl/files.f tb/tb_memory.v tb/tb.v | $(BUILD_DIR)
	$(IVERILOG) -g2012 -s hart_tb -o $@ $(RTL) tb/tb_memory.v tb/tb.v

test:
	$(PYTHON) tb/run_multicycle_tests.py

test-official: $(BUILD_DIR)/hart_tb
	$(PYTHON) tb/run_official_tests.py $(BUILD_DIR)/hart_tb

assemble:
	$(PYTHON) tb/assemble_tests.py "$(RISCV_PREFIX)"

check:
	$(ECE552) validate -w $(RTL)

lint: $(RTL) rtl/files.f | $(BUILD_DIR)
	$(IVERILOG) -g2012 -Wall -s hart -o $(BUILD_DIR)/hart-lint -f rtl/files.f

cache-compile: $(BUILD_DIR)/cache_tb

$(BUILD_DIR)/cache_tb: $(CACHE_RTL) tb/tb_memory.v tb/cache_tb.sv | $(BUILD_DIR)
	$(IVERILOG) -g2012 -s cache_tb -o $@ $^

cache-test: $(BUILD_DIR)/cache_tb
	$(PYTHON) tb/run_cache_tests.py $(BUILD_DIR)/cache_tb

cache-check:
	$(ECE552) validate -w $(CACHE_RTL)

cpi: $(BUILD_DIR)/hart_tb
	$(PYTHON) tb/compare_cpi.py $(BUILD_DIR)/hart_tb --output $(BUILD_DIR)/cpi.json
