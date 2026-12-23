/*******************************************************************************
* PROJECT:              SimPathsFI
* DO-FILE NAME:         01B_reg_education_summary_FI.do
* DESCRIPTION:          Builds education_summary_FI.html - a standalone
* 						summary report for 01_reg_education_FI.do: an
* 						Overview of what that script estimates, a table of
* 						each model's own N/fit-stats/sample if-condition/
* 						full spec/VCV stability check (read from
* 						diag_01_regression_summary_FI.dta), and the
* 						predicted-probability diagnostic histograms
* 						01_reg_education_FI.do exports as PNGs.
********************************************************************************
* COUNTRY:              Finland
* AUTHORS: 				Tiina Sävilammi
* LAST UPDATE:          December 2026 TS
********************************************************************************
* NOTES:
* 		FI adaptation (2026-08-03, tiinasav): replaces the old monolithic
* 		11B_regression_summary_FI.do (one tab per script, all in a single
* 		HTML) with one summary script per regression script, at the user's
* 		request - matching the per-script summary pattern already used in
* 		data_construction/FI (e.g. 02B_panel_summary_FI.do for
* 		02_create_variables_FI.do). This page becomes one tab of the new
* 		regression_estimates/FI/index_FI.do, the same way panel_summary_FI.html
* 		becomes a tab of data_construction/FI/index_FI.do.
*
* 		HOW TO RUN
* 		----------
* 		Option A - automatically, at the end of 01_reg_education_FI.do
* 		(which calls this file right after its own "cap log close"), so
* 		this report always reflects the latest run - no manual step
* 		required.
*
* 		Option B - standalone, any time during development: run
* 		00_master_regression_estimates_FI.do's directory-setup section and
* 		00A_master_conditions_FI.do first in this Stata session (sets
* 		dir_reg_out/dir_reg_data/dir_scripts/country), then run this file directly. The
* 		CONFIGURATION section below checks these globals are present and
* 		stops with a clear error if not.
*
* 		Degrades gracefully: if diag_01_regression_summary_FI.dta or any of
* 		the PNGs don't exist yet (01 hasn't been (fully) run), the
* 		corresponding section shows a note instead of failing.
*******************************************************************************/

/* ============================================================
   CONFIGURATION
   ============================================================ */
local missing_globals ""
if "${dir_reg_out}"   == "" local missing_globals "`missing_globals' dir_reg_out"
if "${dir_reg_data}" == "" local missing_globals "`missing_globals' dir_reg_data"
if "${country}"  == "" local missing_globals "`missing_globals' country"
if "${dir_scripts}" == "" local missing_globals "`missing_globals' dir_scripts"

if `"`missing_globals'"' != "" {
    display as error "ERROR: required global(s) not set:`missing_globals'"
    display as error "Run 00_master_regression_estimates_FI.do first (it sets dir_reg_out/dir_reg_data/dir_scripts and calls 00A_master_conditions_FI.do, which sets country) - or at least set these globals yourself - then re-run this file."
    exit 198
}

local cc "${country}"
local ts = c(current_date) + " " + c(current_time)


/* ============================================================
   WRITE education_summary_FI.html
   ============================================================ */
local outfile "$dir_reg_out/education_summary_FI.html"
cap file close edusum
if fileexists("`outfile'") shell rm "`outfile'"

tempname edusum
file open `edusum' using "`outfile'", write replace

file write `edusum' `"<!DOCTYPE html><html lang=en><head><meta charset=utf-8>"' _n
file write `edusum' `"<title>SimPathsFI 01: Education Summary</title>"' _n
file write `edusum' "<style>" _n
file write `edusum' "body{font-family:system-ui,-apple-system,Segoe UI,Roboto,sans-serif;margin:0;padding:1.2rem 1.5rem;color:#212529;background:#fff}" _n
file write `edusum' "h1{font-size:1.3rem;margin:0 0 1rem}" _n
file write `edusum' "h2{font-size:1.05rem;margin:1.2rem 0 .5rem}" _n
file write `edusum' ".meta{font-size:12px;color:#555;max-width:900px}" _n
file write `edusum' "table{border-collapse:collapse;font-size:12px;width:100%;table-layout:fixed}" _n
file write `edusum' "th,td{padding:5px 8px;border:1px solid #dee2e6;text-align:left;vertical-align:top;word-wrap:break-word}" _n
file write `edusum' "th{background:#2c3e50;color:#fff;font-weight:500}" _n
file write `edusum' "td.r,th.r{text-align:right;font-variant-numeric:tabular-nums;width:70px}" _n
file write `edusum' "td.mono{font-family:ui-monospace,Consolas,monospace;font-size:11px}" _n
file write `edusum' "col.narrow{width:60px} col.num{width:88px} col.modeltype{width:120px} col.wide{width:auto}" _n
file write `edusum' ".missing-note{color:#c0392b;font-size:13px}" _n
* FI adaptation (2026-08-04, tiinasav): .badge/.badge-model added for the
* new "Model type" column (see the Model summary table below) - same badge
* shape as the PASS/FAIL/WARN status badges introduced in
* 05B_reg_health_summary_FI.do/07B_reg_retirement_summary_FI.do, reused
* here purely as a label chip since this script has no stability check of
* its own to report a status for.
file write `edusum' ".badge{display:inline-block;padding:.15rem .5rem;border-radius:4px;font-size:11px;font-weight:600;white-space:nowrap}" _n
file write `edusum' ".badge-model{background:#e0e7ff;color:#3730a3}" _n
* FI adaptation (2026-08-06, tiinasav): PASS/FAIL/WARN badges for the new
* "Status" column, at the user's request - mirrors
* 05_reg_health_summary_FI.do's own colours exactly.
file write `edusum' ".badge-pass{background:#dcfce7;color:#166534}" _n
file write `edusum' ".badge-fail{background:#fee2e2;color:#991b1b}" _n
file write `edusum' ".badge-warn{background:#fef3c7;color:#92400e}" _n
* FI adaptation (2026-08-04, tiinasav): highlight for statistically
* significant rows (P-value < 0.05) in the effect-size tables, at the
* user's request.
* FI adaptation (2026-09-08, tiinasav): recolored from a single yellow
* tr.sig class to a blue-positive/red-negative split, at the user's
* request - same convention (and same hex values) as
* 08B_reg_wages_summary_FI.do's own tr.sig-pos/tr.sig-neg, now applied
* project-wide.
file write `edusum' "tr.sig-pos td{background:#dbeafe}" _n
file write `edusum' "tr.sig-neg td{background:#fee2e2}" _n
* FI adaptation (2026-08-04, tiinasav): styling for the new per-model
* "Variable descriptions" glossary (collapsed by default via <details> - the
* lists can be long, so this keeps the page scannable while still letting
* the reader expand any model's own glossary on demand).
file write `edusum' "details{margin:.4rem 0 1rem}" _n
file write `edusum' "summary{cursor:pointer;font-weight:600;color:#1d4ed8;font-size:12px}" _n
file write `edusum' "details ul{margin:.4rem 0 0;padding-left:1.1rem;font-size:12px;color:#333}" _n
file write `edusum' "details li{margin-bottom:.15rem}" _n
file write `edusum' ".wbhint{font-size:11px;color:#555;margin:.3rem 0 .8rem}" _n
file write `edusum' ".banner{border-radius:10px;margin:-1.2rem -1.5rem 1.5rem;padding:1.1rem 1.5rem;background:linear-gradient(115deg,#fff7ed 0%,#f9e6eb 20%,#f6e4f0 40%,#efe7f4 60%,#e9eaf8 80%,#dfe9f8 100%);color:#1e293b;box-shadow:0 1px 3px rgba(0,0,0,.08);border:1px solid #f0e4d3}" _n
file write `edusum' ".banner h1{margin:0}" _n
file write `edusum' "figure{display:inline-block;margin:.5rem 1rem 1rem 0;max-width:420px}" _n
file write `edusum' "figure img{max-width:100%;border:1px solid #dee2e6;border-radius:4px}" _n
file write `edusum' "figcaption{font-size:11px;color:#555;margin-top:.2rem}" _n
file write `edusum' "</style>" _n
file write `edusum' "</head><body>" _n

file write `edusum' `"<div class=banner><h1>01: Education (E1a / E1b / E2a)</h1></div>"' _n
file write `edusum' `"<p class=meta>Generated: `ts'</p>"' _n
* FI adaptation (2026-09-25, tiinasav): run time of 01_reg_education_FI.do, from the global
* rt_secs_re01 it sets right before calling this report.
if "${rt_secs_re01}" != "" {
    local rt_s = ${rt_secs_re01}
    local rt_txt "`rt_s' s"
    if `rt_s' >= 60 local rt_txt = trim(string(`rt_s' / 60, "%9.1f")) + " min (`rt_s' s)"
    file write `edusum' `"<p class=meta>Run time of 01_reg_education_FI.do: <b>`rt_txt'</b>.</p>"' _n
}

* FI adaptation (2026-12-11, tiinasav): list of the sections with links at
* the top of the page (user request 2026-12-11), as in 11B. toc_section_FI.do
* fills it from this page's own headings.
do "$dir_scripts/toc_section_FI.do" `edusum'

* FI adaptation (2026-12-22, tiinasav): the school-leaving age of each
* year, read from the sheet 01_reg_education_FI.do uses
* (input/FI/scenario_minAgeLeaveEducation.xlsx), written as runs of equal
* ages, e.g. "16 in 2005-2020, 17 in 2021, 18 in 2022-2085". Read here rather
* than typed, so the text follows the file.
local mle_txt ""
local mle_xlsx "${dir_input_cc}/scenario_minAgeLeaveEducation.xlsx"
capture confirm file "`mle_xlsx'"
if _rc == 0 {
    preserve
    capture import excel "`mle_xlsx'", sheet("Min_age_leave_education") firstrow case(lower) clear
    if _rc == 0 {
        capture confirm numeric variable year value
        if _rc == 0 {
            drop if missing(year) | missing(value)
            sort year
            local i = 1
            while `i' <= _N {
                local j = `i'
                while `j' < _N & value[`j' + 1] == value[`i'] {
                    local ++j
                }
                local mle_run "`=value[`i']' in `=year[`i']'"
                if `j' > `i' local mle_run "`mle_run'-`=year[`j']'"
                if "`mle_txt'" == "" local mle_txt "`mle_run'"
                else local mle_txt "`mle_txt', `mle_run'"
                local i = `j' + 1
            }
        }
    }
    restore
}
if "`mle_txt'" == "" local mle_txt "not shown: scenario_minAgeLeaveEducation.xlsx was not found or not readable"

* --- Overview ---
file write `edusum' "<h2>Overview</h2>" _n
file write `edusum' `"<p class=meta>01_reg_education_FI.do estimates the education-transition parameters SimPathsFI uses to project each simulated person's education status year to year. Three models, estimated in sequence on the pooled EU-SILC starting population (${country}_pooled_ipop.dta):</p>"' _n
file write `edusum' `"<ul class=meta>"' _n
file write `edusum' `"<li><b>E1a</b> - probit, probability of remaining in education (students last year, from the school-leaving age of the year to 29), on age splines, lagged education/income-quintile, region and year.</li>"' _n
file write `edusum' `"<li><b>E1b</b> - probit, probability of returning to education after having left it (from the school-leaving age of the year), on age, lagged partnership/education/employment/children, region and year.</li>"' _n
file write `edusum' `"<li><b>E2a</b> - generalized ordered logit (gologit2, autofit), final educational attainment (Low/Medium/High) for those at or above the school-leaving age of the year who exit education, on gender, age, region and year.</li>"' _n
file write `edusum' `"</ul>"' _n
* FI adaptation (2026-12-22, tiinasav): the school-leaving age of the year.
file write `edusum' `"<p class=meta>The school-leaving age of the year (variable edu_min_leave_age) is the first age at which a person may leave education. It comes from input/FI/scenario_minAgeLeaveEducation.xlsx by interview year: `mle_txt'. The extended compulsory education (Oppivelvollisuuslaki 1214/2020, in force 1 Aug 2021) lasts until age 18 for those born in 2005 or later, so persons still in compulsory education are not in the E1a, E1b and E2a samples. Java does not read this file yet: it uses the constant MIN_AGE_TO_LEAVE_EDUCATION 16 (input/FI/parameters.xlsx) in every simulated year (TODO.md).</p>"' _n
file write `edusum' `"<p class=meta>Full coefficient/label output for all three models is in reg_education.xlsx (sheets Info/Gof/E1a/E1b/E2a_raw/E2a) in $dir_reg_out; raw per-process dumps are in raw_results/education/.</p>"' _n

* --- Model summary table ---
file write `edusum' "<h2>Model summary</h2>" _n
file write `edusum' `"<p class=meta>One row per model, exactly as recorded during the last run of 01_reg_education_FI.do - model type, N, fit statistic, the sample if-condition, the full estimation command, and the VCV eigenvalue stability-check result (max eigenvalue / min-max ratio) that script already computes and displays for each model. <b>Status</b> reflects that same check: PASS if both the largest eigenvalue of the model's own trimmed coefficient covariance matrix is at least 1e-12 (not near-singular) and the smallest/largest eigenvalue ratio is at least 1e-12 (not ill-conditioned); FAIL if either threshold is breached (halts the run in production mode) - or WARN instead of FAIL if education_debug_mode was 1 at estimation time (the check still ran and still failed, but the run was allowed to continue). For what to actually look at in these numbers from SimPaths's own perspective (not textbook significance testing), see the "Models overview" tab on the index page.</p>"' _n

* FI adaptation (2026-08-04, tiinasav): model type is a fixed fact about
* each process's own estimation command (see 01_reg_education_FI.do's own
* "probit"/"gologit2" calls) - not something read from the diagreg frame,
* since it never varies run to run. Hardcoded per process name.
local modeltype_E1a "probit"
local modeltype_E1b "probit"
local modeltype_E2a "gologit2"

* FI adaptation (2026-08-19, tiinasav): collapsed "Variables" glossary for
* the Sample if-condition column, at the user's request - same pattern as
* 10B_parametric_matching_process_summary_FI.do's own prototype. Covers the
* variables appearing in e1a_if_condition/e1b_if_condition/e2_if_condition
* (00A_master_conditions_FI.do) - the age threshold those globals also
* reference (age_force_leave_spell1_edu) resolves to a plain number in the
* if-condition text below, not a variable name, so isn't listed here.
* FI adaptation (2026-12-22, tiinasav): the school-leaving age is now the
* variable edu_min_leave_age (yearly), not the global age_leave_school, so it
* is listed.
* Definitions traced from data_construction/FI/02_create_variables_FI.do's
* own gen/rename/label var/label define statements.
file write `edusum' "<details><summary>Variables (Sample if-condition)</summary><ul>" _n
file write `edusum' `"<li><b>dag</b> - age (stm minus birth year).</li>"' _n
file write `edusum' `"<li><b>les_c4</b> (and its lag, l.les_c4) - labour/economic status: 1 Employed or self-employed, 2 Student, 3 Not employed, 4 Retired.</li>"' _n
file write `edusum' `"<li><b>edu_min_leave_age</b> - school-leaving age of the interview year (stm), from input/FI/scenario_minAgeLeaveEducation.xlsx: `mle_txt'. Created in 01_reg_education_FI.do.</li>"' _n
file write `edusum' `"<li><b>flag_deceased</b> - indicator: person has died (excluded from the estimation sample).</li>"' _n
file write `edusum' "</ul></details>" _n

* FI adaptation (2026-08-04, tiinasav): explicit source-file caption, at the
* user's request, so it's clear at a glance which .dta this table (and every
* other table/figure in this report) was generated from.
file write `edusum' `"<p class=wbhint>Source: diag_01_regression_summary_FI.dta ($dir_reg_data)</p>"' _n

local diagfile "$dir_reg_data/diag_01_regression_summary_FI.dta"
capture use "`diagfile'", clear
if _rc != 0 {
    file write `edusum' `"<p class=missing-note>diag_01_regression_summary_FI.dta not found in $dir_reg_data - run 01_reg_education_${cc}.do first to populate this table.</p>"' _n
}
else if _N == 0 {
    file write `edusum' `"<p class=missing-note>diag_01_regression_summary_FI.dta exists but has no rows - the script ran but its own model block(s) may have errored before reaching the frame-append step.</p>"' _n
}
else {
    * FI adaptation (2026-08-03, tiinasav): a diag_01_regression_summary_FI.dta
    * saved by a run of 01_reg_education_FI.do from BEFORE today's edit (which
    * added the stability_max_eig/stability_min_ratio columns) won't have
    * them yet - reading such a stale file would otherwise crash the loop
    * below with "stability_max_eig not found". Backfill both as missing if
    * they're not already present, so this report still renders (showing "—"
    * in those two columns) instead of erroring; re-run
    * 01_reg_education_FI.do to get real stability-check values.
    capture confirm variable stability_max_eig
    if _rc != 0 gen double stability_max_eig = .
    capture confirm variable stability_min_ratio
    if _rc != 0 gen double stability_min_ratio = .
    * FI adaptation (2026-08-06, tiinasav): check_status backfill, at the
    * user's request - same reasoning as the two backfills just above (a
    * pre-existing diag_01_regression_summary_FI.dta won't have this column
    * yet either).
    capture confirm variable check_status
    if _rc != 0 gen str64 check_status = ""

    file write `edusum' `"<table><colgroup><col class=narrow><col class=modeltype><col class=narrow><col class=narrow><col class=narrow><col class=narrow><col class=narrow><col class=narrow><col class=narrow><col class=narrow><col class=wide><col class=wide></colgroup>"' _n
    file write `edusum' `"<thead><tr><th>Process</th><th>Model type</th><th>Status</th><th class=r>N</th><th>Fit stat</th><th class=r>Value</th><th class=r>Chi2</th><th class=r>Log-lik</th><th class=r>Max eigenvalue</th><th class=r>Min/Max ratio</th><th>Sample if-condition</th><th>Full spec (e(cmdline))</th></tr></thead><tbody>"' _n

    local nrows = _N
    forvalues i = 1/`nrows' {
        local v_process = process[`i']
        local v_modeltype = "`modeltype_`v_process''"
        if `"`v_modeltype'"' == "" local v_modeltype "—"

        * FI adaptation (2026-08-06, tiinasav): render check_status as a
        * colour-coded badge, at the user's request - mirrors
        * 05_reg_health_summary_FI.do's own identical rendering.
        local v_rawstatus = check_status[`i']
        if "`v_rawstatus'" == "" local v_status `"<span class=badge>—</span>"'
        else if regexm("`v_rawstatus'", "^PASS") local v_status `"<span class="badge badge-pass">PASS</span>"'
        else if regexm("`v_rawstatus'", "^FAIL") local v_status `"<span class="badge badge-fail" title="`v_rawstatus'">FAIL</span>"'
        else if regexm("`v_rawstatus'", "^WARN") local v_status `"<span class="badge badge-warn" title="`v_rawstatus'">WARN</span>"'
        else local v_status `"<span class=badge>`v_rawstatus'</span>"'

        local v_n = "—"
        if !missing(n[`i']) local v_n = string(n[`i'], "%12.0fc")

        local v_fitname = fit_stat_name[`i']
        if "`v_fitname'" == "" local v_fitname "—"

        local v_fitval = "—"
        if !missing(fit_stat_value[`i']) local v_fitval = string(fit_stat_value[`i'], "%9.4f")

        local v_chi2 = "—"
        if !missing(chi2[`i']) local v_chi2 = string(chi2[`i'], "%9.2f")

        local v_ll = "—"
        if !missing(loglik[`i']) local v_ll = string(loglik[`i'], "%9.2f")

        local v_maxeig = "—"
        if !missing(stability_max_eig[`i']) local v_maxeig = string(stability_max_eig[`i'], "%9.2e")

        local v_minratio = "—"
        if !missing(stability_min_ratio[`i']) local v_minratio = string(stability_min_ratio[`i'], "%9.2e")

        * FI adaptation (2026-08-03, tiinasav): if_condition/spec_cmdline are
        * free-text Stata expressions that routinely contain "&", "<", ">" -
        * writing them into HTML unescaped would corrupt the table (a
        * literal "<" starts what the browser reads as a new tag). Escape
        * the three HTML-special characters before writing; "&" must be
        * replaced first, or the "&amp;"/"&lt;"/"&gt;" just inserted would
        * themselves get their "&" re-escaped on the next subinstr() call.
        local v_ifcond = if_condition[`i']
        local v_ifcond = subinstr("`v_ifcond'", "&", "&amp;", .)
        local v_ifcond = subinstr("`v_ifcond'", "<", "&lt;", .)
        local v_ifcond = subinstr("`v_ifcond'", ">", "&gt;", .)

        local v_spec = spec_cmdline[`i']
        local v_spec = subinstr("`v_spec'", "&", "&amp;", .)
        local v_spec = subinstr("`v_spec'", "<", "&lt;", .)
        local v_spec = subinstr("`v_spec'", ">", "&gt;", .)

        file write `edusum' `"<tr><td>`v_process'</td><td><span class="badge badge-model">`v_modeltype'</span></td><td>`v_status'</td><td class=r>`v_n'</td><td>`v_fitname'</td><td class=r>`v_fitval'</td><td class=r>`v_chi2'</td><td class=r>`v_ll'</td><td class=r>`v_maxeig'</td><td class=r>`v_minratio'</td><td class=mono>`v_ifcond'</td><td class=mono>`v_spec'</td></tr>"' _n
    }
    file write `edusum' "</tbody></table>" _n

    * FI adaptation (2026-08-06, tiinasav): explicit, prominent warning, at
    * the user's request - see 05B_reg_health_summary_FI.do's own identical
    * addition for the full rationale (a WARN badge alone is too easy to
    * miss). E1a/E1b/E2a's own checks are gated by education_debug_mode.
    quietly count if regexm(check_status, "^WARN")
    if r(N) > 0 {
        file write `edusum' `"<p class=missing-note><b>Warning:</b> at least one model above ran with <code>education_debug_mode = 1</code> and had a numerical-stability check that would otherwise have HALTED the run (ill-conditioned or near-singular trimmed variance-covariance matrix) - downgraded to a warning instead of a hard stop. <b>This is not a production-quality result.</b> Hover the WARN badge above for the exact reason. Set <code>education_debug_mode = 0</code> in <code>00A_master_conditions_FI.do</code> and re-run before treating these coefficients as final.</p>"' _n
    }

    * FI adaptation (2026-08-07, tiinasav): "Tests for model" section, at the
    * user's request - a compact per-process checklist of which numerical-
    * stability test(s) actually ran and their results, so it is unambiguous
    * from this report that a test was done, distinct from the wide table
    * above where a real value and a "not tested" dash can be easy to
    * conflate at a glance. Skips a process entirely (no heading at all) if
    * its own check_status is blank, "not yet checked", or N/A - per the
    * user's explicit instruction not to show a test that was not run.
    file write `edusum' "<h2>Tests for model</h2>" _n
    forvalues i = 1/`nrows' {
        local t_process = process[`i']
        local t_rawstatus = check_status[`i']
        if regexm("`t_rawstatus'", "^PASS|^FAIL|^WARN") {
            file write `edusum' `"<h3>`t_process'</h3>"' _n
            file write `edusum' "<h4>Near-singularity / ill-conditioning</h4>" _n
            local t_maxeig = "—"
            if !missing(stability_max_eig[`i']) local t_maxeig = string(stability_max_eig[`i'], "%9.2e")
            local t_minratio = "—"
            if !missing(stability_min_ratio[`i']) local t_minratio = string(stability_min_ratio[`i'], "%9.2e")
            if regexm("`t_rawstatus'", "^PASS") local t_status `"<span class="badge badge-pass">PASS</span>"'
            else if regexm("`t_rawstatus'", "^FAIL") local t_status `"<span class="badge badge-fail" title="`t_rawstatus'">FAIL</span>"'
            else local t_status `"<span class="badge badge-warn" title="`t_rawstatus'">WARN</span>"'
            file write `edusum' `"<p class=meta>Max eigenvalue: <b>`t_maxeig'</b> (must be at least 1e-12) | Min/Max ratio: <b>`t_minratio'</b> (must be at least 1e-12) | Result: `t_status'</p>"' _n
        }
    }
}

* --- Explanatory variables and outcome (effect sizes) ---
* FI adaptation (2026-08-04, tiinasav): at the user's request - this script
* has ALWAYS computed a full per-regressor effect-size table (coefficient,
* std. err., z, p-value, 95% CI) via "matrix results = r(table)" for every
* one of E1a/E1b/E2a (see 01_reg_education_FI.do's own "Save raw results"
* blocks) and written it to raw_results/education/education.xlsx, sheet
* "Process E1a"/"Process E1b"/"Process E2" - this was already true before
* today, inherited unchanged from the PL original. It was just never
* rendered anywhere in this HTML report; the only per-regressor output
* previously shown here was the reg_education.xlsx point-estimate-only
* sheets mentioned in the Overview above (coefficient value, no SE/p-value).
*
* FI adaptation (2026-09-10, tiinasav): SUPERSEDED - the table below no
* longer reads raw_results/education/education.xlsx at all (switched to
* reg_education.xlsx, the same sheet the FI-vs-PL comparison chart already
* uses - see 02B_reg_leave_parental_home_summary_FI.do's own note on this
* conversion for the full rationale). The column-layout note just below
* (r(table)'s own A/B row-name-pair convention, "keep A B C D E F G H",
* etc.) describes the OLD raw-dump reading code and is now historical -
* left in place since raw_results/education/education.xlsx itself is
* unchanged and this description remains accurate for anyone reading THAT
* file directly, but it no longer describes what this section's own code
* does.
*
* Column layout (historical, describes raw_results/education/education.xlsx
* itself, not this section's current code): "putexcel A3 = matrix(results),
* names" writes the matrix's
* import excel with only a start cell pulls in the sheet's entire used
* range, which would otherwise include it.
file write `edusum' "<h2>Explanatory variables and outcome (effect sizes)</h2>" _n
file write `edusum' `"<p class=meta>Full per-regressor coefficient table for each model, read directly from reg_education.xlsx (2026-09-10, tiinasav: switched from the raw r(table) dump in raw_results/education/education.xlsx - this is the same sheet the FI-vs-PL comparison chart below already uses, and the same file SimPaths itself reads at simulation time). No p-value/CI here (reg_education.xlsx carries only the point estimate and covariance matrix), so significance is |z|&gt;1.96 instead of P&lt;0.05; rows meeting that threshold are highlighted.</p>"' _n
* FI adaptation (2026-08-04, tiinasav): at the user's request - a one-time
* note on the naming conventions shared across nearly every regressor in
* this pipeline, so the per-model glossary below each table doesn't have to
* re-explain "li." etc. on every single row.
file write `edusum' `"<p class=wbhint>Reading the variable names in the ESTIMATION COMMAND (as written in 01_reg_education_FI.do): a capitalized name (Dgn, Dag, ...) is this script's own copy of the lowercase EU-SILC source variable (dgn, dag, ...). Prefixes l./li./lc. mean "lagged one period" (li./lc. combine the lag with Stata's own factor/continuous operators, i./c.); l2./l2c. mean "lagged two periods". Suffix _sq means squared; _L1/_L2 on a variable built by this script (rather than via Stata's live operator) mean the same "lagged one/two periods".</p>"' _n
file write `edusum' `"<p class=wbhint>Reading the variable names in the TABLE BELOW (2026-09-10, tiinasav: updated for the reg_education.xlsx switch above): these are reg_education.xlsx's own cleaned, Java-facing names, not Stata's raw r(table) notation any more. For E2a's own gologit2 rows: a variable satisfying the parallel-lines assumption (autofit-constrained) appears with a trailing underscore and no category suffix (e.g. "Dgn_") - it has ONE shared coefficient across every deh_c3_recoded threshold; a free (threshold-varying) covariate instead gets one row per threshold, each with its own category suffix (e.g. "Deh_c4_Low"). See this page's own pl()-note above the E2a table for the full explanation.</p>"' _n
file write `edusum' `"<p class=wbhint>Variable types: an indicator is Stata's own term (help fvvarlist) for a 0/1 variable representing one level of a factor - a name ending in a category label (e.g. _Low, _Medium, _Q2, _Student) is one of these. A factor is the underlying multi-level categorical variable a set of indicators are drawn from. Rather than a separate shared list, each model's own "Variables" glossary below gives the full level set for every factor it uses, right alongside the plain description of every other regressor (continuous or otherwise) - all of a model's variables in one place.</p>"' _n

local rawfile "$dir_raw_results/education/education.xlsx"

local effect_sheet1  "Process E1a"
local effect_label1  "E1a - outcome: Dst (probability of remaining in education)"
local effect_graph1  "e1a_effects"
local effect_graphtitle1 "E1a - outcome: Dst"
local effect_sheet2  "Process E1b"
local effect_label2  "E1b - outcome: der (probability of returning to education)"
local effect_graph2  "e1b_effects"
local effect_graphtitle2 "E1b - outcome: der"
local effect_sheet3  "Process E2"
* FI adaptation (2026-09-08, tiinasav): clarified why the table below never
* shows a "High" row, at the user's request after they asked why the
* explanatory-variable table has no effects for the High education level -
* gologit2 with K categories estimates K-1 threshold equations (here 2:
* Low, Medium), never one for the top category, since it needs no
* threshold above itself; its own effect is implicit in the other two.
local effect_label3  "E2a - outcome: deh_c3_recoded (final education level, Low/Medium/High - gologit2 has one coefficient row per category threshold, never for the top category (High) since it needs no threshold of its own - its effect shows up as the combination of the other thresholds)"
local effect_graph3  "e2a_effects"
local effect_graphtitle3 "E2a - outcome: deh_c3_recoded"

* FI adaptation (2026-09-10, tiinasav): reg_education.xlsx's own sheet
* names (point-estimate+VCV layout) - used by the table below (since
* entry 377's conversion) and by the FI-vs-PL comparison chart (`cz_regsheet'
* further below computes the same E1a/E1b/E2a mapping independently; kept
* as a separate local there rather than refactored to share this one, to
* avoid touching working chart code while making this change).
local effect_sheet_reg1 "E1a"
local effect_sheet_reg2 "E1b"
local effect_sheet_reg3 "E2a"

* FI adaptation (2026-12-10, tiinasav): the histograms of the predicted values
* are drawn here from the saved sample files (before: in 01_reg_education_FI.do, so a
* standalone run of this report showed old figures).
do "$dir_scripts/pred_hist_FI.do" "E1a_sample" "p" "in_sample == 1" "E1a: predicted probability of remaining in education" "Predicted probability" "0.02" "e1a_predicted_prob_`cc'.png"
do "$dir_scripts/pred_hist_FI.do" "E1b_sample" "p" "in_sample == 1" "E1b: predicted probability of returning to education" "Predicted probability" "0.02" "e1b_predicted_prob_`cc'.png"
do "$dir_scripts/pred_hist_FI.do" "E2a_sample" "p1" "in_sample == 1" "E2a: predicted probability of Low education" "Predicted probability" "0.02" "e2a_predicted_prob_low_`cc'.png"
do "$dir_scripts/pred_hist_FI.do" "E2a_sample" "p2" "in_sample == 1" "E2a: predicted probability of Medium education" "Predicted probability" "0.02" "e2a_predicted_prob_medium_`cc'.png"
do "$dir_scripts/pred_hist_FI.do" "E2a_sample" "p3" "in_sample == 1" "E2a: predicted probability of High education" "Predicted probability" "0.02" "e2a_predicted_prob_high_`cc'.png"
* FI adaptation (2026-08-04, tiinasav): moved next to each model's own
* predictor-effect chart below, at the user's request, instead of a
* separate "Diagnostic graphs" section at the end of the page - same
* portability convention (plain relative graphs/xxx.png filenames) as
* data_construction/FI's own diagnostic images - see CLAUDE.md. Each PNG
* is guarded with fileexists() since 01 may not have (fully) run yet.
local imgfile1 "graphs/e1a_predicted_prob_`cc'.png"
local imgcap1  "E1a: predicted probability of remaining in education"
local imgfile2 "graphs/e1b_predicted_prob_`cc'.png"
local imgcap2  "E1b: predicted probability of returning to education"
local imgfile3 "graphs/e2a_predicted_prob_low_`cc'.png"
local imgcap3  "E2a: predicted probability of Low education"
local imgfile4 "graphs/e2a_predicted_prob_medium_`cc'.png"
local imgcap4  "E2a: predicted probability of Medium education"
local imgfile5 "graphs/e2a_predicted_prob_high_`cc'.png"
local imgcap5  "E2a: predicted probability of High education"
local diagstart1 1
local diagend1   1
local diagstart2 2
local diagend2   2
local diagstart3 3
local diagend3   5

forvalues k = 1/3 {
    file write `edusum' `"<h3>`effect_label`k''</h3>"' _n

    * FI adaptation (2026-08-04, tiinasav): per-model variable-descriptions
    * glossary, at the user's request - moved to before the effect-size
    * table below (also at the user's request), so the reader learns what
    * each regressor means before meeting it in the table. Written
    * regardless of whether the table below actually renders (it's static
    * reference text, not something read from data), one <details> block
    * per process (E1a/E1b/E2a differ). Descriptions traced from this
    * script's own gen/rename statements plus general EU-SILC/SimPaths
    * variable-naming convention; see the "Reading the variable names" note
    * above for what the l./li./lc./_sq/_L1 etc. affixes mean (not repeated
    * per row here).
    if `k' == 1 {
        file write `edusum' "<details><summary>Variables (E1a)</summary><ul>" _n
        file write `edusum' `"<li><b>Dst</b> (outcome, indicator) - dummy = 1 if currently a student (les_c3 = Student), 0 otherwise.</li>"' _n
        file write `edusum' `"<li><b>Dgn</b> (factor: dgn, 2 levels) - gender: 0 Female (base), 1 Male.</li>"' _n
        file write `edusum' `"<li><b>Dag</b> (continuous) - age.</li>"' _n
        file write `edusum' `"<li><b>Dag_knot17 / Dag_knot23 / Dag_knot26</b> (continuous) - age spline terms, active only above age 17 / 23 / 26 respectively (max(0, age-knot)).</li>"' _n
        file write `edusum' `"<li><b>Ded_L1</b> (indicator, lagged) - disability indicator.</li>"' _n
        file write `edusum' `"<li><b>Ydses_c5_Q2-Q5</b> (factor: ydses_c5, 5 levels, lagged) - lagged household income-quintile dummies: Q1 lowest (base), Q2, Q3, Q4, Q5 highest.</li>"' _n
        // FI adaptation (2026-09-04, tiinasav): drgn1 restored to 4 NUTS2012 groups, numbered to match EUROMOD's own donor-file region variable - was 3.
        file write `edusum' `"<li><b>drgn1 region dummies</b> (factor: drgn1, 4 levels) - 1 Länsi-Suomi (FI19), 2 Helsinki-Uusimaa (FI1B), 3 Etelä-Suomi (FI18/FI1C), 4 Pohjois- ja Itä-Suomi (FI13/FI1A/FI1D); Stata picks its own omitted base.</li>"' _n
        file write `edusum' `"<li><b>Year_transformed</b> (continuous) - survey year, centered on 2000.</li>"' _n
        // FI adaptation (2026-10-01, tiinasav): Y2020/Y2021 added to the model (SimPathsEU's original COVID-year convention).
        file write `edusum' `"<li><b>Y2020/Y2021</b> (indicators) - individual year dummies; Y2020 added 2026-10-01 (SimPathsEU's original COVID-year convention). PL's Y2022/Y2023 were removed on 2026-10-02 (no documented reason); the year-fit section below shows whether 2022-2023 deviate in FI.</li>"' _n
        file write `edusum' "</ul></details>" _n
    }
    else if `k' == 2 {
        file write `edusum' "<details><summary>Variables (E1b)</summary><ul>" _n
        file write `edusum' `"<li><b>der</b> (outcome, indicator) - returns to education after having left it (EU-SILC source variable).</li>"' _n
        file write `edusum' `"<li><b>Dgn</b> (factor: dgn, 2 levels) - gender: 0 Female (base), 1 Male.</li>"' _n
        file write `edusum' `"<li><b>Dag</b> (continuous) - age.</li>"' _n
        file write `edusum' `"<li><b>Dag_sq</b> (continuous) - age squared.</li>"' _n
        file write `edusum' `"<li><b>Dcpst_Partnered</b> (indicator, lagged) - currently in a partnership; drawn from dcpst (factor, 2 levels, coded 1 Partnered/2 Single).</li>"' _n
        file write `edusum' `"<li><b>Deh_c4_High / Deh_c4_Low</b> (factor: deh_c4, lagged) - own education-level dummies for High and Low, relative to the omitted Na+Medium reference (deh_c4's other two levels; neither has its own dummy in this model).</li>"' _n
        file write `edusum' `"<li><b>Les_c3_NotEmployed / Les_c3_Employed</b> (factor: les_c3, lagged) - employment-status dummies for NotEmployed and Employed, relative to the omitted Student reference.</li>"' _n
        file write `edusum' `"<li><b>Dnc</b> (continuous, lagged) - number of children in the household.</li>"' _n
        file write `edusum' `"<li><b>Dnc02</b> (continuous, lagged) - number of children aged 0-2.</li>"' _n
        file write `edusum' `"<li><b>drgn1 region dummies</b> (factor: drgn1, 4 levels) - 1 Länsi-Suomi (FI19), 2 Helsinki-Uusimaa (FI1B), 3 Etelä-Suomi (FI18/FI1C), 4 Pohjois- ja Itä-Suomi (FI13/FI1A/FI1D); Stata picks its own omitted base.</li>"' _n
        file write `edusum' `"<li><b>Year_transformed / Year_transformed_sq</b> (continuous) - survey year (centered on 2000) and its square.</li>"' _n
        // FI adaptation (2026-10-01, tiinasav): Y2020/Y2021 added to the model (SimPathsEU's original COVID-year convention).
        file write `edusum' `"<li><b>Y2020 / Y2021</b> (indicators) - year dummies; Y2020 added 2026-10-01 (SimPathsEU's original COVID-year convention).</li>"' _n
        file write `edusum' "</ul></details>" _n
    }
    else if `k' == 3 {
        file write `edusum' "<details><summary>Variables (E2a)</summary><ul>" _n
        file write `edusum' `"<li><b>deh_c3_recoded</b> (outcome, factor, 3 levels) - final education attainment: 1 Low, 2 Medium, 3 High.</li>"' _n
        file write `edusum' `"<li><b>Dgn</b> (factor: dgn, 2 levels) - gender: 0 Female (base), 1 Male.</li>"' _n
        file write `edusum' `"<li><b>Dag</b> (continuous) - age.</li>"' _n
        file write `edusum' `"<li><b>Dag_sq</b> (continuous) - age squared.</li>"' _n
        file write `edusum' `"<li><b>drgn1 region dummies</b> (factor: drgn1, 4 levels) - 1 Länsi-Suomi (FI19), 2 Helsinki-Uusimaa (FI1B), 3 Etelä-Suomi (FI18/FI1C), 4 Pohjois- ja Itä-Suomi (FI13/FI1A/FI1D); Stata picks its own omitted base.</li>"' _n
        file write `edusum' `"<li><b>Year_transformed / Year_transformed_sq</b> (continuous) - survey year (centered on 2000) and its square.</li>"' _n
        // FI adaptation (2026-10-01, tiinasav): Y2020/Y2021 added to the model (SimPathsEU's original COVID-year convention).
        file write `edusum' `"<li><b>Y2020 / Y2021</b> (indicators) - year dummies; added 2026-10-01 (SimPathsEU's original COVID-year convention). PL's Y2022 was removed on 2026-10-01 (no documented reason); the year-fit section below shows whether 2022 deviates in FI. autofit decides whether each is shared across thresholds.</li>"' _n
        file write `edusum' "</ul></details>" _n
    }

    file write `edusum' `"<p class=wbhint>Source: reg_education.xlsx, sheet "`effect_sheet_reg`k''"</p>"' _n
    * FI adaptation (2026-09-10, tiinasav): one-sentence note for E2a
    * specifically, at the user's request - same idea as
    * 05B_reg_health_summary_FI.do's own H1 note. E2a uses gologit2's
    * "autofit", which picks the parallel-lines-constrained subset
    * automatically (data-dependent, no editable pl() list the way H1 has -
    * see CHANGES_TO_CODE.md entry 373 on this), so a constrained variable
    * appears once below with a trailing underscore and no category
    * suffix (e.g. "Dgn_"), while a free (threshold-varying) covariate gets
    * one row per threshold, each with its own category suffix.
    if `k' == 3 {
        file write `edusum' `"<p class=wbhint>gologit2's own autofit constrains some variables to the parallel-lines/proportional-odds assumption (a single shared coefficient across every deh_c3_recoded threshold) and leaves others free (one coefficient per threshold) - this choice is data-dependent, not an editable list. A constrained variable is shown ONCE below, without an outcome-category suffix; a free variable gets one row per threshold, each suffixed by its own category (e.g. "_Low", "_Medium").</p>"' _n
    }
    capture import excel "$dir_reg_out/reg_education.xlsx", sheet("`effect_sheet_reg`k''") clear
    if _rc != 0 {
        file write `edusum' `"<p class=missing-note>Sheet "`effect_sheet_reg`k''" not found in reg_education.xlsx - run 01_reg_education_${cc}.do first to populate it.</p>"' _n
    }
    else {
        * FI adaptation (2026-09-10, tiinasav): table switched from the raw
        * r(table) dump (raw_results/education/education.xlsx) to this
        * pipeline's own final Java-facing export (reg_education.xlsx), at
        * the user's request - see
        * 02B_reg_leave_parental_home_summary_FI.do's own note on this same
        * conversion for the full rationale. This sheet's own labels
        * already carry whatever "equation"/threshold information matters
        * (E2a's own label-cleanup preserves the threshold suffix on free
        * variables, drops it on pl()-constrained ones - see the note
        * above), so no separate equation-column/n_eq handling is needed
        * the way the old raw-dump table needed it. SE is sqrt of the VCV
        * diagonal (column i+1 for row i); no p-value/CI here, so
        * significance is |z|>1.96 instead of P<0.05.
        capture tostring A, replace force
        quietly ds
        local allvars `r(varlist)'
        local numvars ""
        foreach v of local allvars {
            if "`v'" != "A" local numvars "`numvars' `v'"
        }
        quietly destring `numvars', replace force

        file write `edusum' `"<table><colgroup><col class=wide><col class=num><col class=num><col class=num></colgroup>"' _n
        file write `edusum' `"<thead><tr><th>Explanatory variable</th><th class=r>Coef. (b)</th><th class=r>SE</th><th class=r>z</th></tr></thead><tbody>"' _n
        forvalues i = 2/`=_N' {
            local v_reg = A[`i']
            local v_reg = subinstr("`v_reg'", "&", "&amp;", .)
            local v_reg = subinstr("`v_reg'", "<", "&lt;", .)
            local v_reg = subinstr("`v_reg'", ">", "&gt;", .)

            local b_val = B[`i']
            local v_b = "—"
            if !missing(`b_val') local v_b = string(`b_val', "%9.4f")

            local diagidx = `i' + 1
            if `diagidx' <= 26 local diagcol = char(64 + `diagidx')
            else local diagcol = char(64 + int((`diagidx' - 1) / 26)) + char(65 + mod((`diagidx' - 1), 26))
            local var_val = `diagcol'[`i']

            local v_se = "—"
            local v_z  = "—"
            local v_rowcls ""
            if !missing(`var_val') & `var_val' > 0 {
                local se_val = sqrt(`var_val')
                local v_se = string(`se_val', "%9.4f")
                if !missing(`b_val') {
                    local z_val = `b_val' / `se_val'
                    local v_z = string(`z_val', "%9.2f")
                    if abs(`z_val') > 1.96 {
                        if `b_val' > 0 local v_rowcls " class=sig-pos"
                        else local v_rowcls " class=sig-neg"
                    }
                }
            }

            file write `edusum' `"<tr`v_rowcls'><td class=mono>`v_reg'</td><td class=r>`v_b'</td><td class=r>`v_se'</td><td class=r>`v_z'</td></tr>"' _n
        }
        file write `edusum' "</tbody></table>" _n

        * FI adaptation (2026-09-10, tiinasav): predictor bar chart
        * re-derived from the same reg_education.xlsx sheet (coefficient +
        * VCV diagonal), coloured by |z|>1.96 instead of P<0.05 - same
        * reasoning as the table switch above.
        preserve
        gen str60 hbar_lbl = ""
        gen double hbar_b = .
        gen double hbar_z = .
        forvalues i = 2/`=_N' {
            local hb_lbl = A[`i']
            local hb_b = B[`i']
            local hb_didx = `i' + 1
            if `hb_didx' <= 26 local hb_dcol = char(64 + `hb_didx')
            else local hb_dcol = char(64 + int((`hb_didx'-1)/26)) + char(65 + mod(`hb_didx'-1,26))
            local hb_v = `hb_dcol'[`i']
            quietly replace hbar_lbl = "`hb_lbl'" in `i'
            quietly replace hbar_b = `hb_b' in `i'
            if !missing(`hb_v') & `hb_v' > 0 & !missing(`hb_b') quietly replace hbar_z = `hb_b' / sqrt(`hb_v') in `i'
        }
        drop in 1
        gen order = _n
        gen double bar_possig = hbar_b if !missing(hbar_z) & abs(hbar_z) > 1.96 & hbar_b > 0
        gen double bar_negsig = hbar_b if !missing(hbar_z) & abs(hbar_z) > 1.96 & hbar_b < 0
        gen double bar_ns     = hbar_b if missing(hbar_z) | abs(hbar_z) <= 1.96
        drop if hbar_lbl == "Constant" | (hbar_b == 0 & missing(hbar_z))
        if _N > 0 {
            local n_bars = _N
            * FI adaptation (2026-08-06, tiinasav): cap raised 15 -> 30, at
            * the user's request after H1's own chart (05B) turned out too
            * short - see that file's own fuller note for the root cause
            * (gologit2's non-pl() terms get one bar per threshold; E2a here
            * is also gologit2, same latent risk).
            * FI adaptation (2026-09-10, tiinasav): taller bars + smaller
            * label above 20 bars - fixes HO1's overlapping-labels bug,
            * applied here too for consistency (see
            * 06B_reg_home_ownership_summary_FI.do's own fuller note).
            local hbar_lblsize = cond(`n_bars' > 20, "tiny", "vsmall")
            local gh = min(30, max(3.8, `n_bars' * 0.45 + 0.3))
            graph hbar bar_possig bar_negsig bar_ns, over(hbar_lbl, sort(order) label(labsize(`hbar_lblsize'))) scale(1.5) ///
                bar(1, color("219 234 254") lcolor("42 120 214")) ///
                bar(2, color("254 226 226") lcolor("220 38 38")) ///
                bar(3, color("229 231 235") lcolor("156 163 175")) ///
                legend(order(1 "Significant, positive" 2 "Significant, negative" 3 "Not significant (|z|<=1.96)") position(6) size(vsmall)) ///
                ytitle("Coefficient (b)") ///
                title("`effect_graphtitle`k''", color("29 78 216") size(medium)) ///
                graphregion(color(white)) plotregion(margin(zero)) ///
                ysize(`gh') xsize(10)
            capture graph export "$dir_reg_out/graphs/`effect_graph`k''_`cc'.png", width(2200) replace
        }
        restore
        if fileexists("$dir_reg_out/graphs/`effect_graph`k''_`cc'.png") {
            file write `edusum' `"<figure><img src="graphs/`effect_graph`k''_`cc'.png" alt="Predictor effect sizes for `effect_label`k''"><figcaption>Predictor effect sizes (blue = significant positive (|z|&gt;1.96), red = significant negative, grey = not significant; source: graphs/`effect_graph`k''_`cc'.png)</figcaption></figure>"' _n
        }

        * FI adaptation (2026-09-08, tiinasav): FI-vs-PL comparison chart
        * (z-value scatter, symmetric-log axes, 1:1 reference line), at the
        * user's request - always sourced from reg_education.xlsx's
        * point-estimate+VCV sheet (never raw_results/education/education.xlsx,
        * even though this file's own table above uses that richer dump),
        * rendered as inline SVG so each point's own regressor name shows on
        * hover via a native <title> tooltip.
        * FI adaptation (2026-09-08, tiinasav): matching is now fully
        * AUTOMATIC (exact string equality on each side's own cleaned
        * regressor name, via Stata's own merge), at the user's request -
        * replaces the earlier hand-typed per-equation cz_fi/cz_pl/cz_disp
        * mapping lists. See CLAUDE.md's own updated "Regression Summary
        * Report Design System" section for the full rationale: a naming
        * mismatch, a threshold-cardinality mismatch (E2a's own autofit
        * choice, data-dependent and unverifiable without a real run), or a
        * country-only regressor now resolves itself at runtime instead of
        * being hand-excluded - it simply fails to match and falls to the
        * unmatched-detection caption below. Point tooltips show each
        * side's own raw regressor name, not a hand-written phrase.
        if `k' == 1 local cz_regsheet "E1a"
        else if `k' == 2 local cz_regsheet "E1b"
        else local cz_regsheet "E2a"
        capture import excel "$dir_reg_out/reg_education.xlsx", sheet("`cz_regsheet'") clear
        local cz_import_rc = _rc
        if `cz_import_rc' != 0 {
            file write `edusum' `"<p class=missing-note>Sheet "`cz_regsheet'" not found in reg_education.xlsx - run 01_reg_education_${cc}.do first to populate it.</p>"' _n
        }
        else {
            capture tostring A, replace force
            quietly ds
            local cz_allvars0 `r(varlist)'
            local cz_numvars0 ""
            foreach cz_v0 of local cz_allvars0 {
                if "`cz_v0'" != "A" local cz_numvars0 "`cz_numvars0' `cz_v0'"
            }
            quietly destring `cz_numvars0', replace force

            gen str80 cz_name = A
            gen double cz_z = .
            forvalues i = 2/`=_N' {
                local cz_b = B[`i']
                local cz_didx = `i' + 1
                if `cz_didx' <= 26 local cz_dcol = char(64 + `cz_didx')
                else local cz_dcol = char(64 + int((`cz_didx'-1)/26)) + char(65 + mod(`cz_didx'-1,26))
                local cz_v = `cz_dcol'[`i']
                if !missing(`cz_v') & `cz_v' > 0 & !missing(`cz_b') quietly replace cz_z = `cz_b' / sqrt(`cz_v') in `i'
            }
            drop in 1
            keep cz_name cz_z
            drop if missing(cz_name) | cz_name == ""
            rename cz_name name
            rename cz_z z_fi
            tempfile cz_fi_data
            quietly save `cz_fi_data'

            * PL side: same computation, on PL's own real deployed
            * reference file (not a dev/training copy).
            capture import excel "$dir_scripts/../../../input/PL/reg_education.xlsx", ///
                sheet("`cz_regsheet'") clear
            if _rc == 0 {
                capture tostring A, replace force
                quietly ds
                local cz_allvars `r(varlist)'
                local cz_numvars ""
                foreach cz_v of local cz_allvars {
                    if "`cz_v'" != "A" local cz_numvars "`cz_numvars' `cz_v'"
                }
                quietly destring `cz_numvars', replace force

                gen str80 cz_name = A
                gen double cz_z = .
                forvalues i = 2/`=_N' {
                    local cz_b = B[`i']
                    local cz_didx = `i' + 1
                    if `cz_didx' <= 26 local cz_dcol = char(64 + `cz_didx')
                    else local cz_dcol = char(64 + int((`cz_didx'-1)/26)) + char(65 + mod(`cz_didx'-1,26))
                    local cz_v = `cz_dcol'[`i']
                    if !missing(`cz_v') & `cz_v' > 0 & !missing(`cz_b') quietly replace cz_z = `cz_b' / sqrt(`cz_v') in `i'
                }
                drop in 1
                keep cz_name cz_z
                drop if missing(cz_name) | cz_name == ""
                rename cz_name name
                rename cz_z z_pl
                merge 1:1 name using `cz_fi_data'
            }
            else {
                use `cz_fi_data', clear
                gen double z_pl = .
                gen byte _merge = 2
            }

            * _merge==3: matched on both sides (plotted). _merge==2: FI
            * only. _merge==1: PL only. Both unmatched lists read straight
            * off _merge, no manual loop needed.
            levelsof name if _merge == 2, local(cz_unmatched_fi) clean
            levelsof name if _merge == 1, local(cz_unmatched_pl) clean
            keep if _merge == 3
            drop _merge
            quietly drop if missing(z_fi) | missing(z_pl)
            rename name lbl

            * Inline SVG (not a static image): each point is a <circle>
            * holding a <title> child, shown as a native hover tooltip by
            * every modern browser with no JavaScript needed - lost the
            * moment an SVG is instead loaded via <img src=...>, which is
            * why this writes straight into `edusum' rather than to its
            * own file. Same symmetric-log transform, 1:1 line, and
            * +/-1.96 boundary as 08B_reg_wages_summary_FI.do's own chart.
            if _N > 0 {
                gen double t_fi = sign(z_fi) * log10(1 + abs(z_fi))
                gen double t_pl = sign(z_pl) * log10(1 + abs(z_pl))
                summarize t_fi
                local cz_amax = max(abs(r(min)), abs(r(max)))
                summarize t_pl
                local cz_amax = max(`cz_amax', abs(r(min)), abs(r(max))) + 0.15
                local cz_sig = log10(1 + 1.96)

                local cz_w  380
                local cz_h  380
                local cz_ml 46
                local cz_mr 14
                local cz_mt 20
                local cz_mb 34
                local cz_pw = `cz_w' - `cz_ml' - `cz_mr'
                local cz_ph = `cz_h' - `cz_mt' - `cz_mb'

                * FI adaptation (2026-09-10, tiinasav): standalone Source
                * line before the chart, at the user's request - mirrors
                * the table's own "<p class=wbhint>Source: ...</p>" line
                * above, for visual parity (previously this info was only
                * inside the long figcaption sentence below, trimmed there
                * now to avoid saying it twice).
                file write `edusum' `"<p class=wbhint>Source: reg_education.xlsx (FI) vs. input/PL/reg_education.xlsx (PL), sheet "`cz_regsheet'"</p>"' _n
                file write `edusum' `"<figure><svg viewBox="0 0 `cz_w' `cz_h'" style="max-width:420px" font-family="system-ui,-apple-system,Segoe UI,sans-serif">"' _n
                file write `edusum' `"<style>.cz-ax{stroke:#c3c2b7;stroke-width:1}.cz-sig{stroke:#c3c2b7;stroke-width:1;stroke-dasharray:2 3}.cz-ref{stroke:#989691;stroke-width:1.5;stroke-dasharray:5 4}.cz-tick{fill:#898781;font-size:9px}.cz-lab{fill:#52514e;font-size:10.5px}.cz-pt-pos{fill:#2a78d6;stroke:#ffffff;stroke-width:1.5;cursor:pointer}.cz-pt-neg{fill:#dc2626;stroke:#ffffff;stroke-width:1.5;cursor:pointer}.cz-pt-ns{fill:#9ca3af;stroke:#ffffff;stroke-width:1.5;cursor:pointer}.cz-title{fill:#1d4ed8;font-size:12px;font-weight:600}</style>"' _n
                file write `edusum' `"<text class="cz-title" x="`cz_ml'" y="12" text-anchor="start">`cz_regsheet': FI vs. PL z-values</text>"' _n

                foreach cz_t in 0 `cz_sig' -`cz_sig' {
                    local cz_frac = (`cz_t' + `cz_amax') / (2*`cz_amax')
                    local cz_px = string(`cz_ml' + `cz_frac'*`cz_pw', "%9.1f")
                    local cz_py = string(`cz_mt' + `cz_ph' - `cz_frac'*`cz_ph', "%9.1f")
                    local cz_y1 = string(`cz_mt', "%9.1f")
                    local cz_y2 = string(`cz_mt' + `cz_ph', "%9.1f")
                    local cz_x1 = string(`cz_ml', "%9.1f")
                    local cz_x2 = string(`cz_ml' + `cz_pw', "%9.1f")
                    local cz_cls "cz-sig"
                    if `cz_t' == 0 local cz_cls "cz-ax"
                    file write `edusum' `"<line class="`cz_cls'" x1="`cz_px'" y1="`cz_y1'" x2="`cz_px'" y2="`cz_y2'"/>"' _n
                    file write `edusum' `"<line class="`cz_cls'" x1="`cz_x1'" y1="`cz_py'" x2="`cz_x2'" y2="`cz_py'"/>"' _n
                }

                local cz_d_x1 = string(`cz_ml', "%9.1f")
                local cz_d_y1 = string(`cz_mt' + `cz_ph', "%9.1f")
                local cz_d_x2 = string(`cz_ml' + `cz_pw', "%9.1f")
                local cz_d_y2 = string(`cz_mt', "%9.1f")
                file write `edusum' `"<line class="cz-ref" x1="`cz_d_x1'" y1="`cz_d_y1'" x2="`cz_d_x2'" y2="`cz_d_y2'"/>"' _n

                foreach cz_zt in 0 1 2 5 10 20 50 100 200 {
                    local cz_tt = log10(1 + `cz_zt')
                    local cz_signs "1"
                    if `cz_zt' > 0 local cz_signs "1 -1"
                    foreach cz_sg of local cz_signs {
                        local cz_t = `cz_sg' * `cz_tt'
                        local cz_lblnum "`cz_zt'"
                        if `cz_sg' < 0 local cz_lblnum "-`cz_zt'"
                        local cz_frac = (`cz_t' + `cz_amax') / (2*`cz_amax')
                        local cz_px = `cz_ml' + `cz_frac'*`cz_pw'
                        local cz_py = `cz_mt' + `cz_ph' - `cz_frac'*`cz_ph'

                        local cz_pxs = string(`cz_px', "%9.1f")
                        local cz_ty1 = string(`cz_mt' + `cz_ph', "%9.1f")
                        local cz_ty2 = string(`cz_mt' + `cz_ph' + 3, "%9.1f")
                        local cz_tyl = string(`cz_mt' + `cz_ph' + 11, "%9.1f")
                        file write `edusum' `"<line class="cz-ax" x1="`cz_pxs'" y1="`cz_ty1'" x2="`cz_pxs'" y2="`cz_ty2'"/>"' _n
                        file write `edusum' `"<text class="cz-tick" x="`cz_pxs'" y="`cz_tyl'" text-anchor="middle">`cz_lblnum'</text>"' _n

                        local cz_pys = string(`cz_py', "%9.1f")
                        local cz_tx1 = string(`cz_ml' - 3, "%9.1f")
                        local cz_tx2 = string(`cz_ml', "%9.1f")
                        local cz_txl = string(`cz_ml' - 6, "%9.1f")
                        local cz_pysl = string(`cz_py' + 3, "%9.1f")
                        file write `edusum' `"<line class="cz-ax" x1="`cz_tx1'" y1="`cz_pys'" x2="`cz_tx2'" y2="`cz_pys'"/>"' _n
                        file write `edusum' `"<text class="cz-tick" x="`cz_txl'" y="`cz_pysl'" text-anchor="end">`cz_lblnum'</text>"' _n
                    }
                }

                local cz_xt_x = string(`cz_ml' + `cz_pw'/2, "%9.1f")
                local cz_xt_y = string(`cz_h' - 4, "%9.1f")
                file write `edusum' `"<text class="cz-lab" x="`cz_xt_x'" y="`cz_xt_y'" text-anchor="middle">PL z-value</text>"' _n
                local cz_yt_y = string(`cz_mt' + `cz_ph'/2, "%9.1f")
                file write `edusum' `"<text class="cz-lab" x="10" y="`cz_yt_y'" text-anchor="middle" transform="rotate(-90 10 `cz_yt_y')">FI z-value</text>"' _n

                forvalues i = 1/`=_N' {
                    local cz_lbl_v = lbl[`i']
                    local cz_lbl_v = subinstr("`cz_lbl_v'", "&", "&amp;", .)
                    local cz_lbl_v = subinstr("`cz_lbl_v'", "<", "&lt;", .)
                    local cz_lbl_v = subinstr("`cz_lbl_v'", ">", "&gt;", .)

                    local cz_frac_x = (t_pl[`i'] + `cz_amax') / (2*`cz_amax')
                    local cz_px = string(`cz_ml' + `cz_frac_x'*`cz_pw', "%9.1f")
                    local cz_frac_y = (t_fi[`i'] + `cz_amax') / (2*`cz_amax')
                    local cz_py = string(`cz_mt' + `cz_ph' - `cz_frac_y'*`cz_ph', "%9.1f")

                    local cz_zfi_s = string(z_fi[`i'], "%9.2f")
                    local cz_zpl_s = string(z_pl[`i'], "%9.2f")

                    local cz_ptcls "cz-pt-ns"
                    if abs(z_fi[`i']) > 1.96 {
                        if z_fi[`i'] > 0 local cz_ptcls "cz-pt-pos"
                        else local cz_ptcls "cz-pt-neg"
                    }

                    file write `edusum' `"<circle class="`cz_ptcls'" cx="`cz_px'" cy="`cz_py'" r="5"><title>`cz_lbl_v': FI z=`cz_zfi_s', PL z=`cz_zpl_s'</title></circle>"' _n
                }

                file write `edusum' "</svg>" _n

                local cz_fi_disp = subinstr(trim("`cz_unmatched_fi'"), "&", "&amp;", .)
                local cz_fi_disp = subinstr("`cz_fi_disp'", "<", "&lt;", .)
                local cz_fi_disp = subinstr("`cz_fi_disp'", ">", "&gt;", .)
                if `"`cz_fi_disp'"' == "" local cz_fi_disp "(none)"
                local cz_pl_disp = subinstr(trim("`cz_unmatched_pl'"), "&", "&amp;", .)
                local cz_pl_disp = subinstr("`cz_pl_disp'", "<", "&lt;", .)
                local cz_pl_disp = subinstr("`cz_pl_disp'", ">", "&gt;", .)
                if `"`cz_pl_disp'"' == "" local cz_pl_disp "(none)"
                local cz_cap "Hover a point for its own variable name and exact z-values. Point color reflects FI's own coefficient: blue = significant (|z|&gt;1.96) positive, red = significant negative, grey = not significant. Dashed line = 1:1 (y=x); dotted lines = 0 and the +/-1.96 significance boundary on each axis. Regressors are matched automatically by exact name - not included in the comparison (differing name, threshold structure, or country-only regressor) - FI: `cz_fi_disp'; PL: `cz_pl_disp'."
                file write `edusum' `"<figcaption>`cz_cap'</figcaption></figure>"' _n
            }
        }
        * FI adaptation (2026-08-04, tiinasav): predicted-probability
        * diagnostic image(s) moved here, right after this model's own
        * effect-size chart, at the user's request - see the "Diagnostic
        * images" note above (where imgfile/imgcap were moved from) for the
        * portability rationale.
        forvalues j = `diagstart`k''/`diagend`k'' {
            if fileexists("$dir_reg_out/`imgfile`j''") == 0 {
                file write `edusum' `"<p class=missing-note>`imgfile`j'' not found - run 01_reg_education_${cc}.do to generate it.</p>"' _n
            }
            else {
                file write `edusum' `"<figure><img src="`imgfile`j''" alt="`imgcap`j''"><figcaption>`imgcap`j'' (source: `imgfile`j'')</figcaption></figure>"' _n
            }
        }
    }

}

// FI adaptation (2026-12-10, tiinasav): word clouds of the explanatory
// variables, one per equation (word size = |z|), written by
// wordcloud_section_FI.do from this run's point-estimate + VCV sheets.
do "$dir_scripts/wordcloud_section_FI.do" `edusum' "$dir_reg_out/reg_education.xlsx" "E1a" "" "E1a - remains in education" "intro"
do "$dir_scripts/wordcloud_section_FI.do" `edusum' "$dir_reg_out/reg_education.xlsx" "E1b" "" "E1b - returns to education" ""
do "$dir_scripts/wordcloud_section_FI.do" `edusum' "$dir_reg_out/reg_education.xlsx" "E2a" "Low Medium" "E2a - education level" ""

// FI adaptation (2026-12-10, tiinasav): the year-by-year fit diagnostic
// is computed here, right before its section, from the saved estimation
// samples (before: in 01_reg_education_FI.do, so a standalone run of this report showed
// an old result).
do "$dir_scripts/diag_year_fit_${country}.do" "E1a E1b E2a"

// FI adaptation (2026-10-01, tiinasav): year-by-year fit (time-trend check)
// section, written by diag_year_fit_section_FI.do from diag_year_fit_FI.do's
// results - shows whether the trend captures each year or a year dummy is needed.
do "$dir_scripts/diag_year_fit_section_${country}.do" `edusum' "E1a E1b E2a"

file write `edusum' "</body></html>" _n
file close `edusum'

display "Education summary saved to:"
display "`outfile'"

* FI adaptation (2026-08-03, tiinasav): refresh the tabbed index so it
* always reflects whichever regression_estimates/FI summary pages exist
* on disk - same pattern as data_construction/FI's 02B calling its own
* index_FI.do at its own end (see that file's own header note).
* Wrapped in capture so a failure here can never make this script's
* own already-saved report above look like a failed run.
capture noisily do "$dir_scripts/index_FI.do"
if _rc != 0 {
    display as error "WARNING: index_FI.do refresh failed (rc=" _rc ") - the summary report above was saved successfully; the shared index.html tab page was not refreshed this run."
}
