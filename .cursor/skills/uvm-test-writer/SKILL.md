---
name: uvm-test-writer
description: Write UVM test stimulus for this repository. Use when adding or editing UVM tests, sequences, or dv_plan.yaml testcases.
---

# UVM test writer

Write test stimulus only. Do not change predictors, scoreboards, RTL, or scripts to make a test pass. A failing test that exposes a hole is an acceptable result. If infrastructure needed to run the test is missing, stop and flag it.

## Flow

- Do not define a task or function that exists only to make a single call site look shorter. A helper that is defined and called once makes the flow harder to trace.
- Prefer one test sequence in `main_phase`.
- A task or function is justified when the same operation is repeated, or when the test description requires concurrent threads.
- Raise and drop the phase objection around that sequence.

## Names

- Long, clear names are better than short, vague names.
- Tasks and functions are verbs that say what they do: `drive_dac_input()`, `read_dac_registers()`.
- Variables are nouns that say what they are: `register_bank_readback_values`.
- Vague names such as `bank`, `tmp`, `val`, `n`, or `ch` are not allowed. A reader should know what a name is for within five seconds.

## Doulos Easier UVM

Follow the Doulos Easier UVM Coding Guidelines (https://www.doulos.com/knowhow/systemverilog/uvm/easier-uvm/easier-uvm-coding-guidelines/). In particular:

- Register each test with the factory using `` `uvm_component_utils ``.
- Put stimulus in the test's run-time phase used by this bench (`main_phase`), and do not use ad hoc `$display` for check results. Report with `` `uvm_info ``, `` `uvm_error ``, and `` `uvm_fatal ``.
- Use the register model for register access. Check a readback against a predicted or expected value.
- Do not use deprecated UVM features or undocumented base-class internals.
- Keep comments for purpose, not for restating the code.
- Where this repository already generates stimulus from the test class, keep that structure. Do not rebuild the environment as part of writing a test.

## This bench

- Add the test class under `hdl_design/hdl_design.srcs/dv/tests/` and include it from `tests_pkg.sv`.
- Add the testcase to `hdl_design/hdl_design.srcs/dv/dv_plan.yaml` with the steps the test actually runs.
- DAC buffered registers take effect when `ENABLE` is written. Write the whole `ENABLE` register once per setting.
