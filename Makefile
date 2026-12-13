# GNU Make 3.82+ on Linux. Windows inherits the same targets and variables.
.DEFAULT_GOAL := help
PYTHON ?= python3
TEST ?= daq_functional_test
SEED ?= 17
ITERS ?= 12
JOBS ?= 4
XC_UVM ?= CDNS-1.2
XRUN ?= xrun
VERILATOR ?= verilator
SLANG ?= slang
COV ?= 0
DRY_RUN ?= 0
WSL ?= 0
export TEST SEED ITERS JOBS XC_UVM XRUN VERILATOR SLANG COV DRY_RUN WSL
export SEEDS ARGS VFLAGS XC_FLAGS UVM_HOME UVM12 WSL_DISTRO

TARGETS := help list check-plan static static-portable lint rtl-smoke xrun \
           regress-xrun verilator regress-verilator check-log
.PHONY: $(TARGETS) cadence self-test
self-test:
	@$(PYTHON) scripts/test_runner.py
cadence: xrun
$(TARGETS):
	@$(PYTHON) scripts/daq.py $@
export LOG
