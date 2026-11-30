"""Write a short dac_ref_model vector file from generate_dac_values."""

import sys
import types
from pathlib import Path

# sinegen_dac decorates the modulator with numba. The arithmetic is unchanged
# without it, and numba is not required to regenerate these vectors.
if "numba" not in sys.modules:
    numba = types.ModuleType("numba")

    def njit(func=None, **_kwargs):
        if callable(func):
            return func

        def wrap(fn):
            return fn

        return wrap

    numba.njit = njit
    sys.modules["numba"] = numba

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from models.sinegen_dac import generate_dac_values


CASES = [
    dict(n_samples=16, frequency=1, amplitude_div_linear=8, amplitude_div_log=15,
         dsm_enable=False, dacp_mode="AC", dacn_mode="AC", dacp_dc_value=0, dacn_dc_value=0),
    dict(n_samples=8, frequency=16384, amplitude_div_linear=8, amplitude_div_log=14,
         dsm_enable=False, dacp_mode="AC", dacn_mode="AC", dacp_dc_value=0, dacn_dc_value=0),
    dict(n_samples=4, frequency=1, amplitude_div_linear=8, amplitude_div_log=15,
         dsm_enable=False, dacp_mode="DC", dacn_mode="DC", dacp_dc_value=10, dacn_dc_value=20),
    dict(n_samples=4, frequency=1, amplitude_div_linear=8, amplitude_div_log=15,
         dsm_enable=False, dacp_mode="DC", dacn_mode="AC", dacp_dc_value=10, dacn_dc_value=20),
    dict(n_samples=24, frequency=257, amplitude_div_linear=8, amplitude_div_log=15,
         dsm_enable=True, dacp_mode="AC", dacn_mode="AC", dacp_dc_value=0, dacn_dc_value=0),
    dict(n_samples=32, frequency=1, amplitude_div_linear=15, amplitude_div_log=15,
         dsm_enable=False, dacp_mode="AC", dacn_mode="AC", dacp_dc_value=0, dacn_dc_value=0),
    dict(n_samples=8, frequency=32768, amplitude_div_linear=15, amplitude_div_log=15,
         dsm_enable=False, dacp_mode="AC", dacn_mode="AC", dacp_dc_value=0, dacn_dc_value=0),
    dict(n_samples=8, frequency=65535, amplitude_div_linear=8, amplitude_div_log=15,
         dsm_enable=True, dacp_mode="AC", dacn_mode="AC", dacp_dc_value=3, dacn_dc_value=4),
    dict(n_samples=4, frequency=100, amplitude_div_linear=0, amplitude_div_log=15,
         dsm_enable=False, dacp_mode="AC", dacn_mode="AC", dacp_dc_value=0, dacn_dc_value=0),
    dict(n_samples=4, frequency=100, amplitude_div_linear=8, amplitude_div_log=0,
         dsm_enable=False, dacp_mode="AC", dacn_mode="DC", dacp_dc_value=1, dacn_dc_value=255),
]


def main() -> None:
    out = Path(__file__).resolve().parents[2] / (
        "hdl_design/hdl_design.srcs/dv/models/dac_ref_vectors.txt"
    )
    lines = []
    for case in CASES:
        frame = generate_dac_values(**case)
        mode = {"DC": 0, "AC": 1}
        lines.append(
            "{linear} {log} {freq} {dsm} {pmode} {nmode} {pdc} {ndc} {count}".format(
                linear=case["amplitude_div_linear"],
                log=case["amplitude_div_log"],
                freq=case["frequency"],
                dsm=int(case["dsm_enable"]),
                pmode=mode[case["dacp_mode"]],
                nmode=mode[case["dacn_mode"]],
                pdc=case["dacp_dc_value"],
                ndc=case["dacn_dc_value"],
                count=case["n_samples"],
            )
        )
        for dacp, dacn in zip(frame["dacp_value"], frame["dacn_value"]):
            lines.append(f"{int(dacp)} {int(dacn)}")
    out.write_text("\n".join(lines) + "\n")
    print(f"wrote {len(lines)} lines to {out}")


if __name__ == "__main__":
    main()
