# GNU Make on a POSIX host. Invoke from the repository root.
SHELL := /bin/bash
.SHELLFLAGS := -eu -o pipefail -c
.DEFAULT_GOAL := help

TEST ?= daq_functional_test
SEED ?= 17
ITERS ?= 12
ARGS ?=
XRUN ?= xrun
XC_UVM ?= CDNS-1.2
XC_FLAGS ?=
VERILATOR ?= verilator
VFLAGS ?=
JOBS ?= 4
UVM_HOME ?=
SLANG ?= slang
TESTS := daq_functional_test daq_reset_test daq_prediction_test daq_auto_prediction_test \
         daq_fifo_test daq_strict_test daq_lock_test daq_negative_test daq_collision_test daq_random_test
PLUS := +UVM_TESTNAME=$(TEST) +DAQ_ITERS=$(ITERS) $(ARGS)
LOG := $(TEST)-$(SEED).log
SRC := $(shell find tb rtl -type f \( -name '*.sv' -o -name '*.svh' \)) filelist.f Makefile
UVM_SRC := $(UVM_HOME)/src
XC_COMPAT := $(if $(filter CDNS-1.2,$(XC_UVM)),+define+DAQ_UVM12,)
VOBJ := build/verilator/obj
VBIN := $(VOBJ)/daq_sim

.PHONY: help list xrun cadence regress-xrun verilator regress-verilator rtl-smoke lint check-uvm static clean
help:
	@echo 'make list | xrun | regress-xrun | lint | rtl-smoke | verilator | regress-verilator | static'
	@echo 'TEST=daq_functional_test SEED=17 ITERS=12 ARGS=+DAQ_TRACE'
	@echo 'Set UVM_HOME to the UVM tree (containing src/) for verilator and static.'
list:
	@printf '%s\n' $(TESTS) daq_backdoor_test

cadence: xrun
xrun:
	@mkdir -p build/xrun
	$(XRUN) -64bit -sv -uvm -uvmhome $(XC_UVM) $(XC_COMPAT) -access +rwc \
	  -timescale 1ns/1ps -xmlibdirname build/xrun/xcelium.d -top tb_top \
	  -f filelist.f -seed $(SEED) $(XC_FLAGS) $(PLUS) 2>&1 | tee build/xrun/$(LOG)
	@awk -f scripts/check_uvm.awk build/xrun/$(LOG)

regress-xrun:
	@for t in $(TESTS) daq_backdoor_test; do $(MAKE) xrun TEST=$$t; done

lint:
	$(VERILATOR) --lint-only --top-module daq_controller -Wall $(VFLAGS) rtl/daq_controller.sv

rtl-smoke:
	@mkdir -p build/smoke
	$(VERILATOR) --binary --timing -j $(JOBS) --Mdir build/smoke --top-module rtl_smoke \
	  $(VFLAGS) rtl/daq_controller.sv sim/rtl_smoke.sv
	build/smoke/Vrtl_smoke

check-uvm:
	@test -f "$(UVM_SRC)/uvm_pkg.sv" || { echo 'Set UVM_HOME to a UVM source tree'; exit 2; }

static: check-uvm
	$(SLANG) --timescale 1ns/1ps --top tb_top -I "$(UVM_SRC)" "$(UVM_SRC)/uvm_pkg.sv" -f filelist.f

# Portable profile deliberately excludes HDL backdoor, covergroups and SVA.
# Key the build on the library path and flags as well as project sources.
.PHONY: vconfig
vconfig: check-uvm
	@mkdir -p build/verilator
	@printf '%s\n' "$(UVM_HOME)" "$(VFLAGS)" "$$($(VERILATOR) --version)" > build/verilator/flags.new
	@cmp -s build/verilator/flags.new build/verilator/flags || cp build/verilator/flags.new build/verilator/flags

build/verilator/flags: vconfig
	@test -f $@

$(VBIN): $(SRC) build/verilator/flags
	$(VERILATOR) --binary --timing --assert -j $(JOBS) -Wno-fatal --top-module tb_top \
	  --Mdir $(VOBJ) -o daq_sim +define+DAQ_PORTABLE +define+UVM_NO_DPI \
	  +incdir+$(UVM_SRC) $(UVM_SRC)/uvm_pkg.sv -f filelist.f $(VFLAGS)

verilator: $(VBIN)
	@test "$(TEST)" != daq_backdoor_test || { echo 'Backdoor needs Xcelium with HDL access'; exit 2; }
	$(VBIN) +verilator+seed+$(SEED) $(PLUS) 2>&1 | tee build/verilator/$(LOG)
	@awk -f scripts/check_uvm.awk build/verilator/$(LOG)

regress-verilator:
	@for t in $(TESTS); do $(MAKE) verilator TEST=$$t; done

clean:
	rm -rf build/xrun build/verilator build/smoke
