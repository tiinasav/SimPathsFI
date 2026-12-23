*! fi_run_euromod - FI replacement for PL's EUROMOD shell call
* FI adaptation (2026-09-28, tiinasav): no PL counterpart. Every one of
* PL's six EUROMOD calls is the same single line:
*     shell "${em_exe}" -emPath "${em_models}" -sys PL_2018 -data PL_2019_b3 -forceOutputInEuro
* i.e. the native Windows EM_ExecutableCaller.exe, reading the input file
* the script just exported to ${em_input}/${file_input}.txt and writing
* ${em_output}/${file_output}.txt. FI's build runs on Linux, where the only
* EUROMOD access confirmed working is the `euromod' Python package (see
* EUROMOD_FI.md section 2 and 00A_master_conditions_FI.do's em_* notes),
* driven by input_processing/labour_supply/run_euromod_fi.py. This program
* is that one line for FI, so each PL call site changes by exactly one line
* and the surrounding export -> call -> import structure stays PL's own.
* -forceOutputInEuro has no FI counterpart: FI's system is already in euro.
* `shell' never reports a failure back to Stata, so this program checks that
* the output file really exists afterwards and stops with a named error if
* not - otherwise the next `import delimited' would fail with a less
* telling "file not found", or (if the capture erase before the call did
* not manage to remove it on the FUSE mount) silently read a stale output
* file from an earlier run. The old output is removed with shell rm -f
* first for the same reason: Stata's own erase is blocked on a read-only
* file and fails silently under capture.
* Globals (set by FI master-elast.do): em_python em_script em_models
* policy_year file_input em_input file_output em_output
program define fi_run_euromod
    version 14
    foreach g in em_python em_script em_models policy_year file_input em_input file_output em_output {
        if "${`g'}" == "" {
            display as error "fi_run_euromod: global `g' is not set - run FI master-elast.do first."
            exit 198
        }
    }
    shell rm -f "${em_output}/${file_output}.txt"
    shell "${em_python}" "${em_script}" --model-path "${em_models}" --system "${policy_year}" --dataset "${file_input}" --input "${em_input}/${file_input}.txt" --output "${em_output}/${file_output}.txt"
    capture confirm file "${em_output}/${file_output}.txt"
    if _rc != 0 {
        display as error "fi_run_euromod: EUROMOD produced no output file ${em_output}/${file_output}.txt - see run_euromod_fi.py's own message printed above (system ${policy_year}, dataset ${file_input}, input ${em_input}/${file_input}.txt)."
        exit 601
    }
end
