# Run one cocotb toplevel through pytest.
#   make spi.sim
#   make test_dac_top.sim
#   make chip_top.sim

ROOT := $(abspath $(dir $(lastword $(MAKEFILE_LIST)))/../..)
PYTEST ?= $(ROOT)/.venv/bin/pytest

.PHONY: clean

%.sim:
	$(PYTEST) $(CURDIR)/test_$*.py

clean:
	rm -rf sim_build results.xml verilator.log
