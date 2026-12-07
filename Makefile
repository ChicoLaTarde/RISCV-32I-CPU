IVERILOG ?= iverilog
VVP ?= vvp
PYTHON ?= python3
ECE552 ?= ece552
YOSYS ?= yosys
NEXTPNR ?= nextpnr-ecp5
NEXTPNR_FLAGS ?=
TIMING_FREQ ?= 100
TIMING_SEED ?= 1
ECP5_SPEED ?= 8
DCACHE_READ_AHEAD ?= 0
BUILD_DIR ?= build
RISCV_PREFIX ?= riscv64-unknown-elf-

# Canonical production source list, shared with regression and CPI runners.
RTL := $(shell cat rtl/files.f)
CACHE_RTL := rtl/cache.v
READ_AHEAD_SUFFIX := $(if $(filter 1,$(DCACHE_READ_AHEAD)),-read-ahead)
HART_TB := $(BUILD_DIR)/hart_tb$(READ_AHEAD_SUFFIX)
TIMING_NETLIST := $(BUILD_DIR)/hart-ecp5$(READ_AHEAD_SUFFIX).json
TIMING_REPORT := $(BUILD_DIR)/timing$(READ_AHEAD_SUFFIX)-$(TIMING_SEED)

.PHONY: compile lint test test-official assemble check cache-compile cache-test cache-check cpi predictor-test optimization-test advanced-cache-test four-feature-test alu-test area-stat timing

compile: $(HART_TB)

$(BUILD_DIR):
	mkdir -p $@

$(HART_TB): $(RTL) rtl/files.f tb/tb_memory.v tb/tb.v Makefile | $(BUILD_DIR)
	$(IVERILOG) -g2012 -s hart_tb -Phart_tb.DCACHE_READ_AHEAD=$(DCACHE_READ_AHEAD) -o $@ $(RTL) tb/tb_memory.v tb/tb.v

test:
	P8_DCACHE_READ_AHEAD=$(DCACHE_READ_AHEAD) $(PYTHON) tb/run_multicycle_tests.py

test-official: $(HART_TB)
	$(PYTHON) tb/run_official_tests.py $(HART_TB)

assemble:
	$(PYTHON) tb/assemble_tests.py "$(RISCV_PREFIX)"

check:
	$(ECE552) validate -w $(RTL)

lint: $(RTL) rtl/files.f | $(BUILD_DIR)
	$(IVERILOG) -g2012 -Wall -s hart -Phart.DCACHE_READ_AHEAD=$(DCACHE_READ_AHEAD) \
		-o $(BUILD_DIR)/hart-lint$(READ_AHEAD_SUFFIX) -f rtl/files.f

cache-compile: $(BUILD_DIR)/cache_tb

$(BUILD_DIR)/cache_tb: $(CACHE_RTL) tb/tb_memory.v tb/cache_tb.sv | $(BUILD_DIR)
	$(IVERILOG) -g2012 -s cache_tb -o $@ $^

cache-test: $(BUILD_DIR)/cache_tb
	$(PYTHON) tb/run_cache_tests.py $(BUILD_DIR)/cache_tb

cache-check:
	$(ECE552) validate -w $(CACHE_RTL)

cpi: $(HART_TB)
	$(PYTHON) tb/compare_cpi.py $(HART_TB) --output $(BUILD_DIR)/cpi$(READ_AHEAD_SUFFIX).json

predictor-test: | $(BUILD_DIR)
	$(IVERILOG) -g2012 -s branch_predictor_tb -o $(BUILD_DIR)/branch_predictor_tb rtl/branch_predictor.v tb/branch_predictor_tb.sv
	$(VVP) $(BUILD_DIR)/branch_predictor_tb
	$(IVERILOG) -g2012 -s hybrid_predictor_tb -o $(BUILD_DIR)/hybrid_predictor_tb rtl/branch_predictor.v tb/hybrid_predictor_tb.sv
	$(VVP) $(BUILD_DIR)/hybrid_predictor_tb

optimization-test:
	P8_OPTIMIZATION_REPORT=$(BUILD_DIR)/optimization_results.json $(PYTHON) tb/run_optimization_tests.py

advanced-cache-test:
	$(PYTHON) tb/run_advanced_cache_tests.py

four-feature-test:
	P8_FOUR_REPORT=$(BUILD_DIR)/four_feature_results.json $(PYTHON) tb/run_four_feature_tests.py

alu-test:
	$(PYTHON) tb/run_alu_tests.py

area-stat:
	$(PYTHON) tb/run_area_synthesis.py --yosys "$(YOSYS)" --output $(BUILD_DIR)/area_synthesis.json

$(TIMING_NETLIST): $(RTL) rtl/files.f Makefile | $(BUILD_DIR)
	$(YOSYS) -Q -q -l $(BUILD_DIR)/hart-ecp5$(READ_AHEAD_SUFFIX)-synth.log \
		-p 'read_verilog -sv $(RTL); $(if $(READ_AHEAD_SUFFIX),hierarchy -top hart -chparam DCACHE_READ_AHEAD 1; setattr -set ram_style "block" -set no_rw_check 1 m:sync_lines;) synth_ecp5 -top hart -json $@'

# Core-only place and route for comparing RTL, without board I/O constraints.
timing: $(TIMING_NETLIST)
	$(NEXTPNR) --85k --package CABGA381 --speed $(ECP5_SPEED) --out-of-context \
		--freq $(TIMING_FREQ) --seed $(TIMING_SEED) --json $< --timing-allow-fail \
		--report $(TIMING_REPORT).json -l $(TIMING_REPORT).log \
		$(NEXTPNR_FLAGS)
