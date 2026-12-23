#!/usr/bin/env python3
"""
EUROMOD invocation wrapper for the labour supply pipeline
(labour_supply/do-files_FI/, called by ADO/fi_run_euromod.ado; first written
for the old regression_estimates/FI/11_reg_labour_supply_FI.do, removed
2026-09-30).

Adapts PL's own real, proven mechanism (input_processing/labour_supply/
do-files/std singles and couples data preparation/1-input and output
data-std model.do, ~line 3737: `shell "${em_exe}" -emPath "${em_models}"
-sys PL_2018 -data PL_2019_b3 -forceOutputInEuro`) to FI's own EUROMOD
access point. PL's own call drives a native Windows console executable
that reads/writes fixed file paths; FI's build runs on Linux, where the
only EUROMOD access confirmed working is the `euromod` PyPI package (see
EUROMOD_FI.md section 2), not a native .exe/mono setup. Stata's own
`shell "${em_python}" "${em_script}" ...` call drives THIS script exactly
where PL's do-file drives EM_ExecutableCaller.exe: build an input file,
shell out, read the result back in.

Usage (mirrors 00A_master_conditions_FI.do's own em_* globals):
    python run_euromod_fi.py --model-path ... --system FI_2021
        --dataset FI_2022_b1_2015_03_e2 --input in.txt --output out.txt
"""
import argparse
import sys

import pandas as pd


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--model-path", required=True, help="EUROMOD MODEL_PATH (folder containing XMLParam/)")
    parser.add_argument("--country", default="FI")
    parser.add_argument("--system", required=True, help="e.g. FI_2021")
    parser.add_argument(
        "--dataset",
        required=True,
        help="EUROMOD dataset-name label passed to run() - selects which of the "
        "model's own variable-mapping configs applies to --input's columns; it is "
        "NOT a file path (00A_master_conditions_FI.do: file_input)",
    )
    parser.add_argument("--input", required=True, help="tab-delimited file, as written by Stata's own export delimited")
    parser.add_argument("--output", required=True, help="tab-delimited path this script writes EUROMOD's result to")
    args = parser.parse_args()

    try:
        import euromod
    except ImportError:
        sys.exit(
            f"run_euromod_fi.py: the 'euromod' package is not installed in this "
            f"Python environment ({sys.executable}). See EUROMOD_FI.md section 2."
        )

    data = pd.read_csv(args.input, sep="\t")

    # EUROMOD_FI.md section 2, pitfall 4: run() silently drops any column
    # that isn't already numeric - no warning. Convert explicitly here so a
    # column that fails to convert is a loud, named error now, not a
    # silently-missing EUROMOD input variable discovered much later.
    non_numeric_cols = [c for c in data.columns if not pd.api.types.is_numeric_dtype(data[c])]
    for col in non_numeric_cols:
        original = data[col]
        converted = pd.to_numeric(original, errors="coerce")
        newly_null = converted.isna() & original.notna() & (original.astype(str).str.strip() != "")
        if newly_null.any():
            bad_values = sorted(set(original[newly_null].astype(str)))[:5]
            sys.exit(
                f"run_euromod_fi.py: column '{col}' has non-numeric value(s) "
                f"(e.g. {bad_values}) that would be SILENTLY DROPPED by euromod's "
                f"own run() (see EUROMOD_FI.md section 2, pitfall 4) - fix the "
                f"Stata-side export before proceeding."
            )
        data[col] = converted

    mod = euromod.Model(args.model_path)
    system = mod.countries[args.country].systems[args.system]
    out = system.run(data, args.dataset)

    # FI adaptation (2026-09-18, tiinasav): fixed - a real run hit
    # "AttributeError: 'Simulation' object has no attribute 'to_csv'".
    # system.run() returns a euromod.Simulation object, not a DataFrame -
    # confirmed via the connector's own public documentation/example
    # (PythonConnectorEuromod on GitHub: `out=...run(data, name);
    # out.outputs[0]` - a pandas DataFrame containing exactly the columns
    # this script needs, including ils_dispy). Not directly testable in
    # this environment (no real EUROMOD model/package installed here) -
    # the length check below turns a wrong assumption about how many
    # output tables a run produces into a clear, named error instead of
    # silently writing the wrong table if the FI model ever configures
    # more than one.
    if len(out.outputs) != 1:
        sys.exit(
            f"run_euromod_fi.py: expected exactly 1 output table from "
            f"system.run(), got {len(out.outputs)}. This script assumes "
            f"out.outputs[0] is the single Output_Std-style table Stata "
            f"reads back (the one with ils_dispy) - if the FI model's own "
            f"system/dataset configuration defines more than one output, "
            f"this assumption needs revisiting before proceeding."
        )
    out.outputs[0].to_csv(args.output, sep="\t", index=False)


if __name__ == "__main__":
    main()
