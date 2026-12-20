# Agent and contributor conventions

These rules keep Python tooling consistent on Linux and Windows.

## Python invocation

- Do not put shebang lines (`#!...`) at the top of Python files.
  Keep Python sources non-executable and start them with `python`
  (or `python -m`). Scripts must not rely on a shebang to pick an
  interpreter.
- Do not hardcode virtualenv interpreter paths such as
  `.venv/bin/python`, `.venv/Scripts/python.exe`, or similar in the
  Makefile, scripts, editor settings, or helper configs.
- Call the interpreter as `python` from `PATH`. In the Makefile use
  `$(PYTHON)` with `PYTHON ?= python`.
- Prefer `python -m <module>` over console-script wrappers (`peakrdl`,
  `pytest`, `flake8`, `sphinx-build`, `cocotb-config`, and similar).
  Wrapper scripts embed an absolute shebang to the venv Python. That
  shebang breaks if the venv is relocated or was created under another
  mount path, even when `.venv/bin/python` itself still runs.

Examples:

```text
python -m peakrdl --help
python -m pytest scripts/models
python -m flake8 scripts docs/conf.py
python -m sphinx.cmd.build -b html docs docs/_build/html
python -m cocotb_tools.config --version
python scripts/diagrams.py
python -m models.sinegen_dac
```

## Virtual environment workflows

Install dependencies from the repository root:

```text
uv sync --group dev
```

Then use either workflow. Both put the project environment on `PATH`,
so `python` resolves to the venv interpreter on Linux and Windows.

1. Activate the virtual environment, then run Make or Python directly:

   - Linux: `source .venv/bin/activate`
   - Windows: `.venv\Scripts\activate`

   ```text
   make <target>
   python -m pytest scripts/models
   ```

2. Leave the environment inactive and let `uv` inject it:

   ```text
   uv run make <target>
   uv run python -m pytest scripts/models
   ```

Do not mix in hardcoded venv paths, and do not require `uv run` inside
Makefile recipes. Recipes should work unchanged in both workflows.

On Windows, GNU Make recipes that use POSIX tools (`mkdir -p`, `rm -rf`,
`cd ... &&`) need a POSIX shell such as Git Bash. Python invocation
itself stays `python` / `python -m` in either shell.

## Makefile targets

Python-based targets include `gen`, `diagrams`, `doc`, `serve`, `test`,
and `%.sim`. Override the interpreter only with `PYTHON=...` when
needed; the default `python` is correct once the venv is on `PATH`.

Skip targets that need external EDA tools when those tools are missing
(`uvm.*` needs Verilator and UVM environment variables; `vivado.sim` is
a placeholder; `*.wave` needs gtkwave).
