# Agent and contributor conventions

These rules keep Python tooling consistent on Linux and Windows.

## Python invocation

- Do not put shebang lines (`#!...`) at the top of Python files.
  Keep Python sources non-executable and start them with `python`.
  Scripts must not rely on a shebang to pick an interpreter.
- Do not hardcode virtualenv interpreter paths such as
  `.venv/bin/python`, `.venv/Scripts/python.exe`, or similar in the
  Makefile, scripts, editor settings, or helper configs.
- Call the interpreter as `python` from `PATH`.
- Call installed CLI tools by name from `PATH`: `peakrdl`, `pytest`,
  `flake8`, `sphinx-build`, and similar. Makefile recipes invoke those
  tools directly.
- Run project `.py` scripts with plain `python`, for example
  `python scripts/diagrams.py`.

Examples:

```text
peakrdl --help
pytest scripts/models
flake8 scripts docs/conf.py
sphinx-build -b html docs docs/_build/html
python scripts/diagrams.py
python -m models.sinegen_dac
```

## Virtual environment workflows

Install dependencies from the repository root:

```text
uv sync --group dev
```

Then use either workflow. Both put the project environment on `PATH`,
so `python` and the venv console scripts resolve on Linux and Windows.

1. Activate the virtual environment, then run Make or the tools
   directly:

   - Linux: `source .venv/bin/activate`
   - Windows: `.venv\Scripts\activate`

   ```text
   make <target>
   pytest scripts/models
   ```

2. Leave the environment inactive and let `uv` inject it:

   ```text
   uv run make <target>
   uv run pytest scripts/models
   ```

Do not mix in hardcoded venv paths, and do not require `uv run` inside
Makefile recipes. Recipes should work unchanged in both workflows.

On Windows, GNU Make recipes that use POSIX tools (`mkdir -p`, `rm -rf`,
`cd ... &&`) need a POSIX shell such as Git Bash. Tool names themselves
stay `python`, `peakrdl`, `pytest`, and `sphinx-build`.

## Makefile targets

Python-based targets include `gen`, `diagrams`, `doc`, `serve`, `test`,
and `%.sim`. Those recipes call `python` for `.py` files and the
installed tools by name.

Skip targets that need external EDA tools when those tools are missing
(`uvm.*` needs Verilator and UVM environment variables; `vivado.*`
needs Vivado; `*.wave` needs gtkwave or XSim).

## Troubleshooting

If `.venv` was created at another mount path, wrapper shebangs and
`.venv/bin/activate` can still point at the old location. Recreate the
environment so both are rewritten:

```text
uv venv --clear
uv sync --group dev
```

`uv sync --reinstall` updates the wrapper shebangs, but it leaves the
stale `VIRTUAL_ENV=` path in `.venv/bin/activate`, so
`source .venv/bin/activate && peakrdl --version` can still fail with
`peakrdl: command not found`. On Windows the activate script is
`.venv\Scripts\activate`.
