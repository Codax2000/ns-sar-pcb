"""Run the UVM plan once per seed and write the docs report."""

from __future__ import annotations

import csv
import re
import subprocess
from datetime import datetime
from pathlib import Path
from zoneinfo import ZoneInfo

import yaml

ROOT = Path(__file__).resolve().parents[1]
PLAN = ROOT / "hdl_design" / "hdl_design.srcs" / "dv" / "dv_plan.yaml"
SIM_DIR = ROOT / "hdl_design" / "hdl_design.sim" / "tb_top" / "behav" / "verilator"
RST = ROOT / "docs" / "dv_coverage.rst"
CSV_PATH = ROOT / "docs" / "dv_regression.csv"

ERROR_LINE = re.compile(r"^UVM_ERROR\s*:\s*(\d+)\s*$", re.M)
FATAL_LINE = re.compile(r"^UVM_FATAL\s*:\s*(\d+)\s*$", re.M)
COV_LINE = re.compile(r"^.*COV\s+(\S+)\s+([0-9]+(?:\.[0-9]+)?)\s*$", re.M)


def sim_binary() -> Path:
    """Return the Verilator testbench executable."""
    for name in ("uvm_tb", "uvm_tb.exe"):
        path = SIM_DIR / name
        if path.is_file():
            return path
    raise SystemExit(f"missing simulator under {SIM_DIR}")


def parse_log(text: str) -> tuple[int | None, int | None, dict[str, float]]:
    """Return error count, fatal count, and coverpoint percents."""
    errors = [int(item) for item in ERROR_LINE.findall(text)]
    fatals = [int(item) for item in FATAL_LINE.findall(text)]
    coverage = {name: float(pct) for name, pct in COV_LINE.findall(text)}
    error_count = errors[-1] if errors else None
    fatal_count = fatals[-1] if fatals else None
    return error_count, fatal_count, coverage


def run_case(binary: Path, name: str, seed: int) -> dict[str, object]:
    """Run one test at one seed and collect its result."""
    command = [
        str(binary),
        f"+UVM_TESTNAME={name}",
        "+UVM_NO_RELNOTES",
        f"+verilator+seed+{seed}",
    ]
    completed = subprocess.run(
        command,
        cwd=SIM_DIR,
        capture_output=True,
        text=True,
        check=False,
    )
    log = completed.stdout + completed.stderr
    errors, fatals, coverage = parse_log(log)
    percent = 0.0
    if coverage:
        percent = sum(coverage.values()) / len(coverage)
    passed = (
        completed.returncode == 0
        and errors == 0
        and fatals == 0
    )
    return {
        "test": name,
        "seed": seed,
        "result": "pass" if passed else "fail",
        "uvm_error": "" if errors is None else errors,
        "uvm_fatal": "" if fatals is None else fatals,
        "coverage_pct": f"{percent:.2f}",
        "points": coverage,
    }


def max_points(rows: list[dict[str, object]]) -> dict[str, float]:
    """Keep the highest percent seen for each coverpoint."""
    merged: dict[str, float] = {}
    for row in rows:
        points = row["points"]
        if not isinstance(points, dict):
            continue
        for name, percent in points.items():
            merged[name] = max(merged.get(name, 0.0), float(percent))
    return merged


def point_percent(name: str, merged: dict[str, float]) -> float:
    """Use a coverpoint's group percent when the point is not logged."""
    if name in merged:
        return merged[name]
    group = name.rsplit(".", 1)[0]
    return merged.get(group, 0.0)


def feature_percent(
    names: list[str],
    merged: dict[str, float],
) -> str:
    """Average the merged coverpoints listed by one feature."""
    if not names:
        return "n/a"
    total = sum(point_percent(name, merged) for name in names)
    return f"{total / len(names):.2f}"


def write_csv(rows: list[dict[str, object]]) -> None:
    """Write one row per simulation."""
    with CSV_PATH.open("w", encoding="utf-8", newline="") as handle:
        writer = csv.DictWriter(
            handle,
            fieldnames=[
                "test",
                "seed",
                "result",
                "uvm_error",
                "uvm_fatal",
                "coverage_pct",
            ],
        )
        writer.writeheader()
        for row in rows:
            writer.writerow({key: row[key] for key in writer.fieldnames})


def bullet_block(steps: list[str]) -> list[str]:
    """Format a test's steps as an RST bullet list."""
    lines = []
    for step in steps:
        lines.append(f"* {step}")
    return lines


def write_rst(
    plan: dict[str, dict[str, object]],
    rows: list[dict[str, object]],
    merged: dict[str, float],
    stamp: str,
) -> None:
    """Write the page Sphinx publishes."""
    features = plan["features"]
    cases = plan["testcases"]
    lines = [
        "DV regression",
        "=============",
        "",
        f"Run on {stamp}.",
        "",
        "Coverage across runs keeps the highest percent for each",
        "coverpoint. A feature percent is the average of those.",
        "Verilator reports a covergroup, not each coverpoint, so a",
        "coverpoint uses its group's percent.",
        "A run percent is the average of the groups in that log.",
        "",
        "Test plan",
        "---------",
        "",
    ]
    for name, case in cases.items():
        steps = case["description"]
        feature_names = case["features"]
        lines.append(name)
        lines.append("~" * len(name))
        lines.append("")
        lines.append(f"Runs: {case['runs']}")
        lines.append("")
        if isinstance(steps, list):
            lines.extend(bullet_block([str(step) for step in steps]))
        lines.append("")
        joined = ", ".join(str(item) for item in feature_names) or "none"
        lines.append(f"Features: {joined}")
        lines.append("")
    lines.extend(["Features", "--------", ""])
    for name, feature in features.items():
        lines.append(f"**{name}**")
        lines.append("")
        lines.append(str(feature["description"]).strip())
        lines.append("")
        bins = feature["coverage"]
        if isinstance(bins, list) and bins:
            for item in bins:
                lines.append(f"* ``{item}``")
        else:
            lines.append("* none")
        lines.append("")
    lines.extend(
        [
            "Latest regression",
            "-----------------",
            "",
            ".. csv-table:: Per-run results",
            "   :file: dv_regression.csv",
            "   :header-rows: 1",
            "",
            "Feature summary",
            "---------------",
            "",
            ".. list-table::",
            "   :header-rows: 1",
            "   :widths: 18 42 15 15",
            "",
            "   * - Feature",
            "     - Description",
            "     - Passed",
            "     - Coverage %",
        ]
    )
    for name, feature in features.items():
        related = [
            row for row in rows
            if name in cases[str(row["test"])]["features"]
        ]
        passed = sum(row["result"] == "pass" for row in related)
        total = len(related)
        bins = feature["coverage"]
        percent = feature_percent(
            [str(item) for item in bins] if isinstance(bins, list) else [],
            merged,
        )
        description = " ".join(str(feature["description"]).split())
        lines.append(f"   * - {name}")
        lines.append(f"     - {description}")
        lines.append(f"     - {passed} / {total}")
        lines.append(f"     - {percent}")
    lines.extend(
        [
            "",
            "Test summary",
            "------------",
            "",
            ".. list-table::",
            "   :header-rows: 1",
            "   :widths: 28 12 12 48",
            "",
            "   * - Testcase",
            "     - Runs",
            "     - Passed",
            "     - Features",
        ]
    )
    for name, case in cases.items():
        related = [row for row in rows if row["test"] == name]
        passed = sum(row["result"] == "pass" for row in related)
        feature_names = case["features"]
        joined = ", ".join(str(item) for item in feature_names) or "none"
        lines.append(f"   * - {name}")
        lines.append(f"     - {case['runs']}")
        lines.append(f"     - {passed}")
        lines.append(f"     - {joined}")
    lines.append("")
    RST.write_text("\n".join(lines), encoding="utf-8")


def main() -> None:
    """Run the plan and refresh the docs report."""
    plan = yaml.safe_load(PLAN.read_text(encoding="utf-8"))
    binary = sim_binary()
    rows: list[dict[str, object]] = []
    seed = 1
    cases = plan["testcases"]
    for name, case in cases.items():
        for _ in range(int(case["runs"])):
            rows.append(run_case(binary, str(name), seed))
            seed += 1
    write_csv(rows)
    stamp = datetime.now(ZoneInfo("America/Los_Angeles")).strftime(
        "%A, %B %d, %Y, %I:%M %p Pacific"
    )
    write_rst(plan, rows, max_points(rows), stamp)


if __name__ == "__main__":
    main()
