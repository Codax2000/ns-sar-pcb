"""Build each HDL toplevel once per session, then run one cocotb test."""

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
MODULES = {
    "spi": "tb.spi",
    "chip_top": "tb.chip_top",
    "test_dac_top": "tb.dac_top",
}

if str(HDL_SIM) not in sys.path:
    sys.path.insert(0, str(HDL_SIM))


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
            test_module=MODULES[toplevel],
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
