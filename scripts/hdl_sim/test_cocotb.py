"""Pytest entry for all cocotb HDL tests.

Builds each HDL toplevel once per session, then runs one cocotb testcase.
"""

from __future__ import annotations

import sys
from pathlib import Path

import pytest
from cocotb_tools.runner import get_runner

HDL_SIM = Path(__file__).resolve().parent
RTL = (
    HDL_SIM.parents[1]
    / "hdl_design"
    / "hdl_design.srcs"
    / "rtl"
)

SOURCES = [
    RTL / "registers" / "sync_nstage.sv",
    RTL / "posedge_detector.sv",
    RTL / "registers" / "spi.sv",
    RTL / "registers" / "dac" / "dac_regs_mod_pkg.sv",
    RTL / "registers" / "dac" / "dac_regs_mod.sv",
    RTL / "registers" / "adc" / "adc_regs_mod_pkg.sv",
    RTL / "registers" / "adc" / "adc_regs_mod.sv",
    RTL / "data_mem" / "adc_output_mem.sv",
    RTL / "adc_top.sv",
    RTL / "dac_datapath.sv",
    RTL / "dac_datapath_submodules" / "phase_accumulator.sv",
    RTL / "dac_datapath_submodules" / "cordic_glue_logic.sv",
    RTL / "dac_datapath_submodules" / "cordic.sv",
    RTL / "dac_datapath_submodules" / "cordic_rom.sv",
    RTL / "dac_datapath_submodules" / "bypass_mux.sv",
    RTL / "dac_datapath_submodules" / "dsm_error_feedback.sv",
    RTL / "dac_datapath_submodules" / "dac5311_shift_reg.sv",
    RTL / "dac_datapath_submodules" / "dac5311_ctrl.sv",
    RTL / "test_dac_top.sv",
    RTL / "chip_top.sv",
]

BUILD_ARGS = [
    "--trace-structs",
    "-Wno-MULTIDRIVEN",
    "-Wno-PINMISSING",
]

TESTCASES = [
    ("spi", "test_write_then_read"),
    ("chip_top", "test_chip_top_dac_connectivity"),
    ("test_dac_top", "test_frequency_write_read"),
    ("test_dac_top", "test_frequency_sweep"),
    ("test_dac_top", "test_amplitude_sweep"),
    ("test_dac_top", "test_ac_dc_mode"),
]

# Cocotb copies sys.path into the sim's PYTHONPATH. Include hdl_sim for
# ``tb`` / ``utils``, and scripts/ so ``models`` resolves without relying
# on the editable install (whose .pth can point at a stale absolute path).
for _path in (HDL_SIM, HDL_SIM.parent):
    if str(_path) not in sys.path:
        sys.path.insert(0, str(_path))


class CocotbSession:
    """One Verilator build per toplevel, shared by the tests that use it."""

    def __init__(self) -> None:
        self._runners = {}

    def run(self, toplevel: str, testcase: str) -> None:
        runner = self._runners.get(toplevel)
        build_dir = HDL_SIM / "sim_build" / toplevel
        if runner is None:
            runner = get_runner("verilator")
            runner.build(
                sources=SOURCES,
                hdl_toplevel=toplevel,
                build_args=BUILD_ARGS,
                build_dir=build_dir,
                timescale=("1ns", "1ps"),
                waves=True,
            )
            self._runners[toplevel] = runner
        runner.test(
            test_module=f'tb.{toplevel}',
            hdl_toplevel=toplevel,
            testcase=testcase,
            build_dir=build_dir,
            test_dir=build_dir,
            results_xml=str(build_dir / "results.xml"),
            waves=True,
        )


@pytest.fixture(scope="session")
def cocotb_session() -> CocotbSession:
    return CocotbSession()


@pytest.mark.parametrize(
    ("toplevel", "testcase"),
    TESTCASES,
    ids=[f"{toplevel}.{testcase}" for toplevel, testcase in TESTCASES],
)


def test_cocotb(cocotb_session, toplevel: str, testcase: str) -> None:
    cocotb_session.run(toplevel, testcase)
