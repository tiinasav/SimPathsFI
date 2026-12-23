/*******************************************************************************
* PROJECT:  		SimPathsFI
* DO-FILE NAME:     06B_reg_home_ownership_summary_FI.do
* DESCRIPTION:      Builds home_ownership_summary_FI.html - a standalone
* 					summary report for 06_reg_home_ownership_FI.do: an
* 					Overview of what that script estimates, a sample
* 					integrity check (benefit-unit x wave counts before/after
* 					collapsing to the benefit-unit head, read from
* 					diag_06_sample_integrity.dta), a table of the model's own
* 					N/fit-stats/sample if-condition/full spec/VCV stability
* 					check (read from diag_06_regression_summary_FI.dta), and
* 					the predicted-probability diagnostic histogram
* 					06_reg_home_ownership_FI.do exports as a PNG.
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
* 		02_create_variables_FI.do) and already applied to this same
* 		directory in 01B_reg_education_summary_FI.do (copied here). This
* 		page becomes one tab of regression_estimates/FI/index_FI.do, the
* 		same way panel_summary_FI.html becomes a tab of
* 		data_construction/FI/index_FI.do.
*
* 		HOW TO RUN
* 		----------
* 		Option A - automatically, at the end of 06_reg_home_ownership_FI.do
* 		(which calls this file right after its own "capture log close"), so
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
* 		Degrades gracefully: if diag_06_sample_integrity.dta,
* 		diag_06_regression_summary_FI.dta, or the PNG don't exist yet (06
* 		hasn't been (fully) run), the corresponding section shows a note
* 		instead of failing.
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
   WRITE home_ownership_summary_FI.html
   ============================================================ */
local outfile "$dir_reg_out/home_ownership_summary_FI.html"
cap file close hosum
if fileexists("`outfile'") shell rm "`outfile'"

tempname hosum
file open `hosum' using "`outfile'", write replace

file write `hosum' `"<!DOCTYPE html><html lang=en><head><meta charset=utf-8>"' _n
file write `hosum' `"<title>SimPathsFI 06: Home Ownership Summary</title>"' _n
file write `hosum' "<style>" _n
file write `hosum' "body{font-family:system-ui,-apple-system,Segoe UI,Roboto,sans-serif;margin:0;padding:1.2rem 1.5rem;color:#212529;background:#fff}" _n
file write `hosum' "h1{font-size:1.3rem;margin:0 0 1rem}" _n
file write `hosum' "h2{font-size:1.05rem;margin:1.2rem 0 .5rem}" _n
file write `hosum' ".meta{font-size:12px;color:#555;max-width:900px}" _n
file write `hosum' "table{border-collapse:collapse;font-size:12px;width:100%;table-layout:fixed}" _n
file write `hosum' "th,td{padding:5px 8px;border:1px solid #dee2e6;text-align:left;vertical-align:top;word-wrap:break-word}" _n
file write `hosum' "th{background:#2c3e50;color:#fff;font-weight:500}" _n
file write `hosum' "td.r,th.r{text-align:right;font-variant-numeric:tabular-nums;width:70px}" _n
file write `hosum' "td.mono{font-family:ui-monospace,Consolas,monospace;font-size:11px}" _n
file write `hosum' "col.narrow{width:60px} col.num{width:88px} col.modeltype{width:120px} col.wide{width:auto}" _n
file write `hosum' ".missing-note{color:#c0392b;font-size:13px}" _n
* FI adaptation (2026-08-04, tiinasav): .badge/.badge-model for the new
* "Model type" column - see 01B_reg_education_summary_FI.do's own note.
file write `hosum' ".badge{display:inline-block;padding:.15rem .5rem;border-radius:4px;font-size:11px;font-weight:600;white-space:nowrap}" _n
file write `hosum' ".badge-model{background:#e0e7ff;color:#3730a3}" _n
* FI adaptation (2026-08-06, tiinasav): PASS/FAIL/WARN badges for the new
* "Status" column, at the user's request - mirrors
* 05_reg_health_summary_FI.do's own colours exactly.
file write `hosum' ".badge-pass{background:#dcfce7;color:#166534}" _n
file write `hosum' ".badge-fail{background:#fee2e2;color:#991b1b}" _n
file write `hosum' ".badge-warn{background:#fef3c7;color:#92400e}" _n
* FI adaptation (2026-09-08, tiinasav): recolored from a single yellow
* tr.sig class to a blue-positive/red-negative split, at the user's
* request - same convention as 08B_reg_wages_summary_FI.do's own
* tr.sig-pos/tr.sig-neg, now applied project-wide.
file write `hosum' "tr.sig-pos td{background:#dbeafe}" _n
file write `hosum' "tr.sig-neg td{background:#fee2e2}" _n
file write `hosum' "details{margin:.4rem 0 1rem}" _n
file write `hosum' "summary{cursor:pointer;font-weight:600;color:#1d4ed8;font-size:12px}" _n
file write `hosum' "details ul{margin:.4rem 0 0;padding-left:1.1rem;font-size:12px;color:#333}" _n
file write `hosum' "details li{margin-bottom:.15rem}" _n
file write `hosum' ".wbhint{font-size:11px;color:#555;margin:.3rem 0 .8rem}" _n
file write `hosum' ".banner{border-radius:10px;margin:-1.2rem -1.5rem 1.5rem;padding:1.1rem 1.5rem;background:linear-gradient(115deg,#fff7ed 0%,#f9e6eb 20%,#f6e4f0 40%,#efe7f4 60%,#e9eaf8 80%,#dfe9f8 100%);color:#1e293b;box-shadow:0 1px 3px rgba(0,0,0,.08);border:1px solid #f0e4d3}" _n
file write `hosum' ".banner h1{margin:0}" _n
file write `hosum' "figure{display:inline-block;margin:.5rem 1rem 1rem 0;max-width:420px}" _n
file write `hosum' "figure img{max-width:100%;border:1px solid #dee2e6;border-radius:4px}" _n
file write `hosum' "figcaption{font-size:11px;color:#555;margin-top:.2rem}" _n
file write `hosum' "</style>" _n
file write `hosum' "</head><body>" _n

file write `hosum' `"<div class=banner><h1>06: Home ownership (HO1)</h1></div>"' _n
file write `hosum' `"<p class=meta>Generated: `ts'</p>"' _n
* FI adaptation (2026-09-25, tiinasav): run time of 06_reg_home_ownership_FI.do, from the global
* rt_secs_re06 it sets right before calling this report.
if "${rt_secs_re06}" != "" {
    local rt_s = ${rt_secs_re06}
    local rt_txt "`rt_s' s"
    if `rt_s' >= 60 local rt_txt = trim(string(`rt_s' / 60, "%9.1f")) + " min (`rt_s' s)"
    file write `hosum' `"<p class=meta>Run time of 06_reg_home_ownership_FI.do: <b>`rt_txt'</b>.</p>"' _n
}

* FI adaptation (2026-12-11, tiinasav): list of the sections with links at
* the top of the page (user request 2026-12-11), as in 11B. toc_section_FI.do
* fills it from this page's own headings.
do "$dir_scripts/toc_section_FI.do" `hosum'

* --- Overview ---
file write `hosum' "<h2>Overview</h2>" _n
file write `hosum' `"<p class=meta>06_reg_home_ownership_FI.do estimates the home-ownership parameters SimPathsFI uses to project each simulated benefit unit's home-ownership status year to year. One model, estimated on the pooled EU-SILC starting population (${country}_pooled_ipop.dta), restricted to persons aged 16+ and to benefit unit heads:</p>"' _n
file write `hosum' `"<ul class=meta>"' _n
file write `hosum' `"<li><b>HO1</b> - probit, probability of being a home owner, on gender, age, household-type (dhhtp_c8, combining dhhtp_c4 and lessp_c3 into 8 categories), lagged employment status, education, self-rated health (own and spouse's), lagged income quintile, lagged partner's other income, lagged home-ownership status, region and year. Estimated with vce(cluster idperson).</li>"' _n
file write `hosum' `"</ul>"' _n
file write `hosum' `"<p class=meta>Full coefficient/label output is in reg_home_ownership_${cc}.xlsx (sheets Info/Gof/HO1) in $dir_reg_out; raw per-process dump is in raw_results/home_ownership/.</p>"' _n

* --- Sample integrity check ---
file write `hosum' "<h2>Sample integrity check</h2>" _n
file write `hosum' `"<p class=meta>06_reg_home_ownership_FI.do estimates HO1 on the sample of benefit unit heads only. Before dropping non-head members, the script counts benefit-unit x wave combinations, then recounts after collapsing to one head per benefit-unit-wave, and asserts the two counts match (i.e. exactly one head is selected per benefit-unit-wave, none are lost or duplicated). This table reports the two counts and the match outcome from the last run.</p>"' _n
file write `hosum' `"<p class=wbhint>Source: diag_06_sample_integrity.dta ($dir_reg_data)</p>"' _n

local intfile "$dir_reg_data/diag_06_sample_integrity.dta"
capture use "`intfile'", clear
if _rc != 0 {
    file write `hosum' `"<p class=missing-note>diag_06_sample_integrity.dta not found in $dir_reg_data - run 06_reg_home_ownership_${cc}.do first to populate this table.</p>"' _n
}
else if _N == 0 {
    file write `hosum' `"<p class=missing-note>diag_06_sample_integrity.dta exists but has no rows - the script ran but did not reach the sample-integrity capture step.</p>"' _n
}
else {
    local v_nbefore = "—"
    if !missing(n_before[1]) local v_nbefore = string(n_before[1], "%12.0fc")

    local v_nafter = "—"
    if !missing(n_after[1]) local v_nafter = string(n_after[1], "%12.0fc")

    local v_match = "—"
    if !missing(match_flag[1]) {
        if match_flag[1] == 1 local v_match "Yes"
        else local v_match "No"
    }

    file write `hosum' "<table><colgroup><col class=wide><col class=narrow></colgroup>" _n
    file write `hosum' "<thead><tr><th>Check</th><th class=r>Value</th></tr></thead><tbody>" _n
    file write `hosum' `"<tr><td>Benefit unit x wave combinations, before head selection</td><td class=r>`v_nbefore'</td></tr>"' _n
    file write `hosum' `"<tr><td>Benefit unit x wave combinations, after head selection</td><td class=r>`v_nafter'</td></tr>"' _n
    file write `hosum' `"<tr><td>Counts match (assert passed)</td><td class=r>`v_match'</td></tr>"' _n
    file write `hosum' "</tbody></table>" _n
}

* FI adaptation (2026-09-25, tiinasav): Ded x Deh_c4_Na cross-tab, at the
* user's request, read from diag_06_ho1_ded_na_FI.dta (computed in
* 06_reg_home_ownership_FI.do right after the HO1 probit). Shows that the
* two dummies are the same group in HO1's input (both off-diagonal cells 0),
* so replacing Deh_c4_Na with Ded does not change the estimates.
file write `hosum' "<h2>In education (Ded) vs. education level Na (Deh_c4_Na)</h2>" _n
local v_ho1_ifcond "${ho1_if_condition}"
local v_ho1_ifcond = subinstr("`v_ho1_ifcond'", "&", "&amp;", .)
local v_ho1_ifcond = subinstr("`v_ho1_ifcond'", "<", "&lt;", .)
local v_ho1_ifcond = subinstr("`v_ho1_ifcond'", ">", "&gt;", .)
file write `hosum' `"<p class=meta>HO1 uses Ded (in the initial education spell) in place of Deh_c4_Na. Unweighted cross-tabulations in two samples: <b>at risk</b> = HO1's if-condition (`v_ho1_ifcond') with a non-missing outcome, and HO1's own <b>estimation sample</b> (e(sample)). deh_c4 is set to Na only if age is under 16 or the person is in the initial education spell (ded = 1, 02_create_variables_FI.do); HO1's sample starts at age 18, so the two dummies should coincide. In the simulation Java computes them differently: Deh_c4_Na only up to age 18 (Person.java, getDoubleValue, case Deh_c4_Na), Ded for the whole initial education spell (case Ded), so only Ded gives students aged 19+ the same effect as in estimation.</p>"' _n
capture confirm file "$dir_reg_data/diag_06_ho1_ded_na_FI.dta"
if _rc != 0 {
    file write `hosum' `"<p class=missing-note>diag_06_ho1_ded_na_FI.dta not found in $dir_reg_data - run 06_reg_home_ownership_${cc}.do first to populate this table.</p>"' _n
}
else {
    preserve
    quietly use "$dir_reg_data/diag_06_ho1_ded_na_FI.dta", clear
    foreach s in risk est {
        local slbl = cond("`s'" == "risk", "At risk", "Estimation sample")
        local n00 = 0
        local n01 = 0
        local n10 = 0
        local n11 = 0
        forvalues i = 1/`=_N' {
            if sample[`i'] == "`s'" local n`=ded[`i']'`=deh_c4_na[`i']' = n[`i']
        }
        file write `hosum' `"<h3>`slbl'</h3>"' _n
        file write `hosum' `"<table style="max-width:420px"><colgroup><col class=wide><col class=narrow><col class=narrow></colgroup>"' _n
        file write `hosum' `"<thead><tr><th></th><th class=r>Deh_c4_Na = 0</th><th class=r>Deh_c4_Na = 1</th></tr></thead><tbody>"' _n
        file write `hosum' `"<tr><td>Ded = 0</td><td class=r>`=string(`n00', "%12.0fc")'</td><td class=r>`=string(`n01', "%12.0fc")'</td></tr>"' _n
        file write `hosum' `"<tr><td>Ded = 1</td><td class=r>`=string(`n10', "%12.0fc")'</td><td class=r>`=string(`n11', "%12.0fc")'</td></tr>"' _n
        file write `hosum' "</tbody></table>" _n
        if `n01' == 0 & `n10' == 0 {
            file write `hosum' `"<p class=meta>Both off-diagonal cells are 0: in this sample Deh_c4_Na is identical to Ded.</p>"' _n
        }
        else {
            file write `hosum' `"<p class=missing-note>Off-diagonal cells are not 0: Deh_c4_Na and Ded differ for `=`n01'+`n10'' observations in this sample.</p>"' _n
        }
    }
    restore
}

* --- Model summary table ---
file write `hosum' "<h2>Model summary</h2>" _n
file write `hosum' `"<p class=meta>One row for HO1, exactly as recorded during the last run of 06_reg_home_ownership_FI.do - model type, N, fit statistic, the sample if-condition, the full estimation command, and the VCV eigenvalue stability-check result (max eigenvalue / min-max ratio) that script already computes and displays. <b>Status</b> reflects that same check: PASS if both the largest eigenvalue of HO1's own trimmed coefficient covariance matrix is at least 1e-12 (not near-singular) and the smallest/largest eigenvalue ratio is at least 1e-12 (not ill-conditioned); FAIL if either threshold is breached (halts the run in production mode) - or WARN instead of FAIL if home_ownership_debug_mode was 1 at estimation time (the check still ran and still failed, but the run was allowed to continue). For what to actually look at in these numbers from SimPaths's own perspective, see the "Models overview" tab on the index page.</p>"' _n

local modeltype_HO1 "probit"

* FI adaptation (2026-08-19, tiinasav): collapsed "Variables" glossary for
* the Sample if-condition column, at the user's request - same pattern as
* 10B_parametric_matching_process_summary_FI.do's own prototype. Covers the
* variables in ho1_if_condition (00A_master_conditions_FI.do); the age
* threshold that global also references (age_own_home) resolves to a plain
* number in the if-condition text below, not a variable name. Definitions
* traced from data_construction/FI/02_create_variables_FI.do's own
* gen/rename/label var statements.
file write `hosum' "<details><summary>Variables (Sample if-condition)</summary><ul>" _n
file write `hosum' `"<li><b>dag</b> - age (stm minus birth year).</li>"' _n
file write `hosum' `"<li><b>flag_deceased</b> - indicator: person has died (excluded from the estimation sample).</li>"' _n
file write `hosum' "</ul></details>" _n

file write `hosum' `"<p class=wbhint>Source: diag_06_regression_summary_FI.dta ($dir_reg_data)</p>"' _n

local diagfile "$dir_reg_data/diag_06_regression_summary_FI.dta"
capture use "`diagfile'", clear
if _rc != 0 {
    file write `hosum' `"<p class=missing-note>diag_06_regression_summary_FI.dta not found in $dir_reg_data - run 06_reg_home_ownership_${cc}.do first to populate this table.</p>"' _n
}
else if _N == 0 {
    file write `hosum' `"<p class=missing-note>diag_06_regression_summary_FI.dta exists but has no rows - the script ran but its own model block may have errored before reaching the frame-append step.</p>"' _n
}
else {
    * FI adaptation (2026-08-03, tiinasav): a diag_06_regression_summary_FI.dta
    * saved by a run of 06_reg_home_ownership_FI.do from BEFORE today's edit
    * (which added the stability_max_eig/stability_min_ratio columns) won't
    * have them yet - reading such a stale file would otherwise crash the
    * loop below with "stability_max_eig not found". Backfill both as
    * missing if not already present, so this report still renders (showing
    * "—" in those two columns) instead of erroring; re-run
    * 06_reg_home_ownership_FI.do to get real stability-check values.
    capture confirm variable stability_max_eig
    if _rc != 0 gen double stability_max_eig = .
    capture confirm variable stability_min_ratio
    if _rc != 0 gen double stability_min_ratio = .
    * FI adaptation (2026-08-06, tiinasav): check_status backfill, at the
    * user's request - same reasoning as the two backfills just above.
    capture confirm variable check_status
    if _rc != 0 gen str64 check_status = ""

    file write `hosum' `"<table><colgroup><col class=narrow><col class=modeltype><col class=narrow><col class=narrow><col class=narrow><col class=narrow><col class=narrow><col class=narrow><col class=narrow><col class=narrow><col class=wide><col class=wide></colgroup>"' _n
    file write `hosum' `"<thead><tr><th>Process</th><th>Model type</th><th>Status</th><th class=r>N</th><th>Fit stat</th><th class=r>Value</th><th class=r>Chi2</th><th class=r>Log-lik</th><th class=r>Max eigenvalue</th><th class=r>Min/Max ratio</th><th>Sample if-condition</th><th>Full spec (e(cmdline))</th></tr></thead><tbody>"' _n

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
        * Copied verbatim from 01B_reg_education_summary_FI.do - load-bearing.
        local v_ifcond = if_condition[`i']
        local v_ifcond = subinstr("`v_ifcond'", "&", "&amp;", .)
        local v_ifcond = subinstr("`v_ifcond'", "<", "&lt;", .)
        local v_ifcond = subinstr("`v_ifcond'", ">", "&gt;", .)

        local v_spec = spec_cmdline[`i']
        local v_spec = subinstr("`v_spec'", "&", "&amp;", .)
        local v_spec = subinstr("`v_spec'", "<", "&lt;", .)
        local v_spec = subinstr("`v_spec'", ">", "&gt;", .)

        file write `hosum' `"<tr><td>`v_process'</td><td><span class="badge badge-model">`v_modeltype'</span></td><td>`v_status'</td><td class=r>`v_n'</td><td>`v_fitname'</td><td class=r>`v_fitval'</td><td class=r>`v_chi2'</td><td class=r>`v_ll'</td><td class=r>`v_maxeig'</td><td class=r>`v_minratio'</td><td class=mono>`v_ifcond'</td><td class=mono>`v_spec'</td></tr>"' _n
    }
    file write `hosum' "</tbody></table>" _n

    * FI adaptation (2026-08-06, tiinasav): explicit, prominent warning, at
    * the user's request - see 05B_reg_health_summary_FI.do's own identical
    * addition for the full rationale. HO1's own checks are gated by
    * home_ownership_debug_mode.
    quietly count if regexm(check_status, "^WARN")
    if r(N) > 0 {
        file write `hosum' `"<p class=missing-note><b>Warning:</b> at least one model above ran with <code>home_ownership_debug_mode = 1</code> and had a numerical-stability check that would otherwise have HALTED the run (ill-conditioned or near-singular trimmed variance-covariance matrix) - downgraded to a warning instead of a hard stop. <b>This is not a production-quality result.</b> Hover the WARN badge above for the exact reason. Set <code>home_ownership_debug_mode = 0</code> in <code>00A_master_conditions_FI.do</code> and re-run before treating these coefficients as final.</p>"' _n
    }

    * FI adaptation (2026-08-07, tiinasav): "Tests for model" section, at the
    * user's request - see 01B_reg_education_summary_FI.do's own identical
    * addition for the full rationale. Skips a process entirely if its own
    * check_status is blank, "not yet checked", or N/A.
    file write `hosum' "<h2>Tests for model</h2>" _n
    forvalues i = 1/`nrows' {
        local t_process = process[`i']
        local t_rawstatus = check_status[`i']
        if regexm("`t_rawstatus'", "^PASS|^FAIL|^WARN") {
            file write `hosum' `"<h3>`t_process'</h3>"' _n
            file write `hosum' "<h4>Near-singularity / ill-conditioning</h4>" _n
            local t_maxeig = "—"
            if !missing(stability_max_eig[`i']) local t_maxeig = string(stability_max_eig[`i'], "%9.2e")
            local t_minratio = "—"
            if !missing(stability_min_ratio[`i']) local t_minratio = string(stability_min_ratio[`i'], "%9.2e")
            if regexm("`t_rawstatus'", "^PASS") local t_status `"<span class="badge badge-pass">PASS</span>"'
            else if regexm("`t_rawstatus'", "^FAIL") local t_status `"<span class="badge badge-fail" title="`t_rawstatus'">FAIL</span>"'
            else local t_status `"<span class="badge badge-warn" title="`t_rawstatus'">WARN</span>"'
            file write `hosum' `"<p class=meta>Max eigenvalue: <b>`t_maxeig'</b> (must be at least 1e-12) | Min/Max ratio: <b>`t_minratio'</b> (must be at least 1e-12) | Result: `t_status'</p>"' _n
        }
    }
}

* --- Explanatory variables and outcome (effect sizes) ---
* FI adaptation (2026-08-04, tiinasav): at the user's request - see
* 01B_reg_education_summary_FI.do's own note for the full rationale.
file write `hosum' "<h2>Explanatory variables and outcome (effect sizes)</h2>" _n
file write `hosum' `"<p class=meta>Full per-regressor coefficient table, read directly from raw_results/home_ownership/home_ownership.xlsx (the same effect-size table 06_reg_home_ownership_FI.do has always computed via r(table), for internal validation - this is not the same file as reg_home_ownership_${cc}.xlsx's own point-estimate-only sheet used by SimPaths itself). Rows with P-value &lt; 0.05 are highlighted.</p>"' _n
file write `hosum' `"<p class=wbhint>Reading the variable names in the ESTIMATION COMMAND (as written in 06_reg_home_ownership_FI.do): a capitalized name (Dgn, Dag, ...) is this script's own copy of the lowercase EU-SILC source variable. Prefixes l./li./il. mean "lagged one period" - Stata accepts the lag (l.) and factor (i.) operators combined in either order, so this script's own command line uses "il." and "li." interchangeably (e.g. il.Dhhtp_c8_2 alongside li.Ydses_c5_Q2 in the very same command) - both mean exactly the same thing. Suffix _sq means squared.</p>"' _n
file write `hosum' `"<p class=wbhint>Reading the variable names in the TABLE BELOW: this is Stata's own r(table) column-name notation, not the source code above. A bare factor level with no lag looks like "1.Dgn" (level 1 of Dgn) or "0b.Dgn" (level 0, marked "b" for base - Stata's own placeholder for the omitted/reference category, its coefficient fixed at exactly 0 by construction, Std. Err./P-value/CI blank, not a real estimate). Lagging a variable that is ALREADY its own 0/1 indicator shows no level digit at all - just "L.varname". Only when the source code combines the lag with Stata's OWN factor operator (li./il., used interchangeably in this script) does a level digit appear on a lagged term too, e.g. "1L.Dhhtp_c8_2" means Dhhtp_c8_2, lagged one period (the leading "1" is Stata's mechanical level marker on an already-binary variable, not a separate category to interpret).</p>"' _n
file write `hosum' `"<p class=wbhint>Variable types: an indicator is Stata's own term (help fvvarlist) for a 0/1 variable representing one level of a factor - a name ending in a category label (e.g. _2, _Low, _Student) is one of these. A factor is the underlying multi-level categorical variable a set of indicators are drawn from. Rather than a separate shared list, the model's own "Variables" glossary below gives the full level set for every factor it uses, right alongside the plain description of every other regressor (continuous or otherwise) - all of the model's variables in one place.</p>"' _n
file write `hosum' "<h3>HO1 - outcome: dhh_owned_ind (probability of being a home owner)</h3>" _n

* FI adaptation (2026-08-04, tiinasav): moved before the effect-size table
* below, at the user's request, so the reader learns what each regressor
* means before meeting it in the table.
file write `hosum' "<details><summary>Variables (HO1)</summary><ul>" _n
file write `hosum' `"<li><b>dhh_owned_ind</b> (outcome, indicator) - the benefit unit owns its home (outright or with a mortgage).</li>"' _n
file write `hosum' `"<li><b>Dgn</b> (factor: dgn, 2 levels) - gender: 0 Female (base), 1 Male.</li>"' _n
file write `hosum' `"<li><b>Dag / Dag_sq</b> (continuous) - age / age squared.</li>"' _n
file write `hosum' `"<li><b>Dhhtp_c8_2-8</b> (factor: dhhtp_c8, 8 levels, lagged) - 8-category household type, combining household composition (couple/single, with/without children) with the partner's employment status: 1 couple/no children/partner employed (base), 2 couple/no children/partner student, 3 couple/no children/partner not employed, 4 couple with children/partner employed, 5 couple with children/partner student, 6 couple with children/partner not employed, 7 single/no children, 8 single with children.</li>"' _n
file write `hosum' `"<li><b>Les_c3_Student / Les_c3_NotEmployed</b> (factor: les_c3, lagged) - own employment-status dummies for Student and NotEmployed, relative to the omitted Employed reference.</li>"' _n
// FI adaptation (2026-09-25, tiinasav): Ded replaces Deh_c4_Na in HO1.
file write `hosum' `"<li><b>Ded</b> (indicator) - in the initial education spell. Replaces Deh_c4_Na, which is the same group in HO1's sample (see the table "In education (Ded) vs. education level Na" above) but which Java computes only up to age 18; relative to the omitted High reference.</li>"' _n
file write `hosum' `"<li><b>Deh_c4_Medium / Deh_c4_Low</b> (factor: deh_c4) - own education-level dummies for Medium and Low, relative to the omitted High reference (persons not in education; students are covered by Ded).</li>"' _n
file write `hosum' `"<li><b>Dhe_Fair / Dhe_Good / Dhe_VeryGood / Dhe_Excellent</b> (factor: dhe, lagged) - self-rated health dummies (own and spouse's), relative to the omitted Poor reference.</li>"' _n
file write `hosum' `"<li><b>Ydses_c5_Q2-Q5</b> (factor: ydses_c5, lagged) - household income-quintile dummies for Q2-Q5, relative to the omitted Q1 (lowest) reference.</li>"' _n
file write `hosum' `"<li><b>Yptciihs_dv</b> (continuous, lagged) - partner's gross monthly non-employment, non-benefit income.</li>"' _n
file write `hosum' `"<li><b>Dhh_owned</b> (indicator, lagged) - own home-ownership status last year.</li>"' _n
// FI adaptation (2026-09-04, tiinasav): drgn1 restored to 4 NUTS2012 groups, numbered to match EUROMOD's own donor-file region variable - was 3.
file write `hosum' `"<li><b>drgn1 region dummies</b> (factor: drgn1, 4 levels) - 1 Länsi-Suomi (FI19), 2 Helsinki-Uusimaa (FI1B), 3 Etelä-Suomi (FI18/FI1C), 4 Pohjois- ja Itä-Suomi (FI13/FI1A/FI1D); Stata picks its own omitted base.</li>"' _n
file write `hosum' `"<li><b>Year_transformed</b> (continuous) - survey year, centered on 2000.</li>"' _n
file write `hosum' `"<li><b>Y2020 / Y2021</b> (indicators) - individual year dummies.</li>"' _n
file write `hosum' "</ul></details>" _n

file write `hosum' `"<p class=wbhint>Source: reg_home_ownership.xlsx, sheet "HO1"</p>"' _n

capture import excel "$dir_reg_out/reg_home_ownership.xlsx", sheet("HO1") clear
if _rc != 0 {
    file write `hosum' `"<p class=missing-note>Sheet "HO1" not found in reg_home_ownership.xlsx - run 06_reg_home_ownership_${cc}.do first to populate it.</p>"' _n
}
else {
    * FI adaptation (2026-09-10, tiinasav): table switched from the raw
    * r(table) dump (raw_results/home_ownership/home_ownership.xlsx) to
    * this pipeline's own final Java-facing export
    * (reg_home_ownership.xlsx), at the user's request - see
    * 02B_reg_leave_parental_home_summary_FI.do's own note on this same
    * conversion for the full rationale. SE is sqrt of the VCV diagonal
    * (column i+1 for row i); no p-value/CI here, so significance is
    * |z|>1.96 instead of P<0.05.
    capture tostring A, replace force
    quietly ds
    local allvars `r(varlist)'
    local numvars ""
    foreach v of local allvars {
        if "`v'" != "A" local numvars "`numvars' `v'"
    }
    quietly destring `numvars', replace force

    file write `hosum' `"<table><colgroup><col class=wide><col class=num><col class=num><col class=num></colgroup>"' _n
    file write `hosum' `"<thead><tr><th>Explanatory variable</th><th class=r>Coef. (b)</th><th class=r>SE</th><th class=r>z</th></tr></thead><tbody>"' _n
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

        file write `hosum' `"<tr`v_rowcls'><td class=mono>`v_reg'</td><td class=r>`v_b'</td><td class=r>`v_se'</td><td class=r>`v_z'</td></tr>"' _n
    }
    file write `hosum' "</tbody></table>" _n

    * FI adaptation (2026-09-10, tiinasav): predictor bar chart re-derived
    * from the same reg_home_ownership.xlsx sheet (coefficient + VCV
    * diagonal), coloured by |z|>1.96 instead of P<0.05 - same reasoning as
    * the table switch above.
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
        * FI adaptation (2026-08-06, tiinasav): cap raised 15 -> 30, at the
        * user's request after H1's own chart (05B) turned out too short -
        * see that file's own fuller note for the root cause; applied here
        * too for consistency across every *B script sharing this formula.
        * FI adaptation (2026-09-10, tiinasav): HO1's own chart (31
        * regressors) showed overlapping y-axis category labels - the
        * shared 0.32in/bar height budget and vsmall label size (further
        * enlarged by scale(1.5)) weren't enough room once the bar count
        * got this high. Bumped the per-bar height to 0.45in and step the
        * label size down to tiny above 20 bars; applied identically to
        * every *B script sharing this formula, for the same consistency
        * reason as the original 15->30 cap fix (see that fix's own note
        * above). Not verified against a real re-run (no Stata engine in
        * this sandbox) - re-check the rendered PNG after the next real run.
        local hbar_lblsize = cond(`n_bars' > 20, "tiny", "vsmall")
        local gh = min(30, max(3.8, `n_bars' * 0.45 + 0.3))
        graph hbar bar_possig bar_negsig bar_ns, over(hbar_lbl, sort(order) label(labsize(`hbar_lblsize'))) scale(1.5) ///
            bar(1, color("219 234 254") lcolor("42 120 214")) ///
            bar(2, color("254 226 226") lcolor("220 38 38")) ///
            bar(3, color("229 231 235") lcolor("156 163 175")) ///
            legend(order(1 "Significant, positive" 2 "Significant, negative" 3 "Not significant (|z|<=1.96)") position(6) size(vsmall)) ///
            ytitle("Coefficient (b)") ///
            title("HO1 - outcome: dhh_owned_ind", color("29 78 216") size(medium)) ///
            graphregion(color(white)) plotregion(margin(zero)) ///
            ysize(`gh') xsize(10)
        capture graph export "$dir_reg_out/graphs/ho1_effects_`cc'.png", width(2200) replace
    }
    restore
    if fileexists("$dir_reg_out/graphs/ho1_effects_`cc'.png") {
        file write `hosum' `"<figure><img src="graphs/ho1_effects_`cc'.png" alt="Predictor effect sizes for HO1"><figcaption>Predictor effect sizes (blue = significant positive (|z|&gt;1.96), red = significant negative, grey = not significant; source: graphs/ho1_effects_`cc'.png)</figcaption></figure>"' _n
    }

    * FI adaptation (2026-09-08, tiinasav): FI-vs-PL comparison chart
    * (z-value scatter, symmetric-log axes, 1:1 reference line), at the
    * user's request - always sourced from reg_home_ownership.xlsx's
    * point-estimate+VCV sheet (never
    * raw_results/home_ownership/home_ownership.xlsx, even though this
    * file's own table above uses that richer dump), rendered as inline
    * SVG so each point's own regressor name shows on hover via a native
    * <title> tooltip.
    * FI adaptation (2026-09-08, tiinasav): matching is now fully
    * AUTOMATIC (exact string equality on each side's own cleaned
    * regressor name, via Stata's own merge), at the user's request -
    * replaces the earlier hand-typed cz_fi/cz_pl/cz_disp mapping list.
    * See CLAUDE.md's own updated "Regression Summary Report Design
    * System" section for the full rationale. Point tooltips show each
    * side's own raw regressor name, not a hand-written phrase.
    capture import excel "$dir_reg_out/reg_home_ownership.xlsx", sheet("HO1") clear
    local cz_import_rc = _rc
    if `cz_import_rc' != 0 {
        file write `hosum' `"<p class=missing-note>Sheet "HO1" not found in reg_home_ownership.xlsx - run 06_reg_home_ownership_${cc}.do first to populate it.</p>"' _n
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

        * PL side: same computation, on PL's own real deployed reference
        * file (not a dev/training copy).
        capture import excel "$dir_scripts/../../../input/PL/reg_home_ownership.xlsx", ///
            sheet("HO1") clear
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

        * _merge==3: matched on both sides (plotted). _merge==2: FI only.
        * _merge==1: PL only. Both unmatched lists read straight off
        * _merge, no manual loop needed.
        levelsof name if _merge == 2, local(cz_unmatched_fi) clean
        levelsof name if _merge == 1, local(cz_unmatched_pl) clean
        keep if _merge == 3
        drop _merge
        quietly drop if missing(z_fi) | missing(z_pl)
        rename name lbl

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

            * FI adaptation (2026-09-10, tiinasav): standalone Source line
            * before the chart, at the user's request - mirrors the
            * table's own "<p class=wbhint>Source: ...</p>" line above, for
            * visual parity (previously this info was only inside the long
            * figcaption sentence below, trimmed there now to avoid saying
            * it twice).
            file write `hosum' `"<p class=wbhint>Source: reg_home_ownership.xlsx (FI) vs. input/PL/reg_home_ownership.xlsx (PL), sheet "HO1"</p>"' _n
            file write `hosum' `"<figure><svg viewBox="0 0 `cz_w' `cz_h'" style="max-width:420px" font-family="system-ui,-apple-system,Segoe UI,sans-serif">"' _n
            file write `hosum' `"<style>.cz-ax{stroke:#c3c2b7;stroke-width:1}.cz-sig{stroke:#c3c2b7;stroke-width:1;stroke-dasharray:2 3}.cz-ref{stroke:#989691;stroke-width:1.5;stroke-dasharray:5 4}.cz-tick{fill:#898781;font-size:9px}.cz-lab{fill:#52514e;font-size:10.5px}.cz-pt-pos{fill:#2a78d6;stroke:#ffffff;stroke-width:1.5;cursor:pointer}.cz-pt-neg{fill:#dc2626;stroke:#ffffff;stroke-width:1.5;cursor:pointer}.cz-pt-ns{fill:#9ca3af;stroke:#ffffff;stroke-width:1.5;cursor:pointer}.cz-title{fill:#1d4ed8;font-size:12px;font-weight:600}</style>"' _n
            file write `hosum' `"<text class="cz-title" x="`cz_ml'" y="12" text-anchor="start">HO1: FI vs. PL z-values</text>"' _n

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
                file write `hosum' `"<line class="`cz_cls'" x1="`cz_px'" y1="`cz_y1'" x2="`cz_px'" y2="`cz_y2'"/>"' _n
                file write `hosum' `"<line class="`cz_cls'" x1="`cz_x1'" y1="`cz_py'" x2="`cz_x2'" y2="`cz_py'"/>"' _n
            }

            local cz_d_x1 = string(`cz_ml', "%9.1f")
            local cz_d_y1 = string(`cz_mt' + `cz_ph', "%9.1f")
            local cz_d_x2 = string(`cz_ml' + `cz_pw', "%9.1f")
            local cz_d_y2 = string(`cz_mt', "%9.1f")
            file write `hosum' `"<line class="cz-ref" x1="`cz_d_x1'" y1="`cz_d_y1'" x2="`cz_d_x2'" y2="`cz_d_y2'"/>"' _n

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
                    file write `hosum' `"<line class="cz-ax" x1="`cz_pxs'" y1="`cz_ty1'" x2="`cz_pxs'" y2="`cz_ty2'"/>"' _n
                    file write `hosum' `"<text class="cz-tick" x="`cz_pxs'" y="`cz_tyl'" text-anchor="middle">`cz_lblnum'</text>"' _n

                    local cz_pys = string(`cz_py', "%9.1f")
                    local cz_tx1 = string(`cz_ml' - 3, "%9.1f")
                    local cz_tx2 = string(`cz_ml', "%9.1f")
                    local cz_txl = string(`cz_ml' - 6, "%9.1f")
                    local cz_pysl = string(`cz_py' + 3, "%9.1f")
                    file write `hosum' `"<line class="cz-ax" x1="`cz_tx1'" y1="`cz_pys'" x2="`cz_tx2'" y2="`cz_pys'"/>"' _n
                    file write `hosum' `"<text class="cz-tick" x="`cz_txl'" y="`cz_pysl'" text-anchor="end">`cz_lblnum'</text>"' _n
                }
            }

            local cz_xt_x = string(`cz_ml' + `cz_pw'/2, "%9.1f")
            local cz_xt_y = string(`cz_h' - 4, "%9.1f")
            file write `hosum' `"<text class="cz-lab" x="`cz_xt_x'" y="`cz_xt_y'" text-anchor="middle">PL z-value</text>"' _n
            local cz_yt_y = string(`cz_mt' + `cz_ph'/2, "%9.1f")
            file write `hosum' `"<text class="cz-lab" x="10" y="`cz_yt_y'" text-anchor="middle" transform="rotate(-90 10 `cz_yt_y')">FI z-value</text>"' _n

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

                file write `hosum' `"<circle class="`cz_ptcls'" cx="`cz_px'" cy="`cz_py'" r="5"><title>`cz_lbl_v': FI z=`cz_zfi_s', PL z=`cz_zpl_s'</title></circle>"' _n
            }

            file write `hosum' "</svg>" _n

            local cz_fi_disp = subinstr(trim("`cz_unmatched_fi'"), "&", "&amp;", .)
            local cz_fi_disp = subinstr("`cz_fi_disp'", "<", "&lt;", .)
            local cz_fi_disp = subinstr("`cz_fi_disp'", ">", "&gt;", .)
            if `"`cz_fi_disp'"' == "" local cz_fi_disp "(none)"
            local cz_pl_disp = subinstr(trim("`cz_unmatched_pl'"), "&", "&amp;", .)
            local cz_pl_disp = subinstr("`cz_pl_disp'", "<", "&lt;", .)
            local cz_pl_disp = subinstr("`cz_pl_disp'", ">", "&gt;", .)
            if `"`cz_pl_disp'"' == "" local cz_pl_disp "(none)"
            local cz_cap "Hover a point for its own variable name and exact z-values. Point color reflects FI's own coefficient: blue = significant (|z|&gt;1.96) positive, red = significant negative, grey = not significant. Dashed line = 1:1 (y=x); dotted lines = 0 and the +/-1.96 significance boundary on each axis. Regressors are matched automatically by exact name - not included in the comparison (differing name, threshold structure, or country-only regressor) - FI: `cz_fi_disp'; PL: `cz_pl_disp'."
            file write `hosum' `"<figcaption>`cz_cap'</figcaption></figure>"' _n
        }
    }
    * FI adaptation (2026-12-10, tiinasav): the histograms of the predicted values
    * are drawn here from the saved sample files (before: in 06_reg_home_ownership_FI.do, so a
    * standalone run of this report showed old figures).
    do "$dir_scripts/pred_hist_FI.do" "HO1a_sample" "p" "in_sample == 1" "HO1: predicted probability of home ownership" "Predicted probability" "0.02" "ho1_predicted_prob_`cc'.png"
    * FI adaptation (2026-08-04, tiinasav): predicted-probability diagnostic
    * image moved here, right after the effect-size chart, at the user's
    * request - see 01B_reg_education_summary_FI.do's own note on this same
    * move.
    local imgfile1 "graphs/ho1_predicted_prob_`cc'.png"
    local imgcap1  "HO1: predicted probability of home ownership"
    if fileexists("$dir_reg_out/`imgfile1'") == 0 {
        file write `hosum' `"<p class=missing-note>`imgfile1' not found - run 06_reg_home_ownership_${cc}.do to generate it.</p>"' _n
    }
    else {
        file write `hosum' `"<figure><img src="`imgfile1'" alt="`imgcap1'"><figcaption>`imgcap1' (source: `imgfile1')</figcaption></figure>"' _n
    }
}

// FI adaptation (2026-12-10, tiinasav): word clouds of the explanatory
// variables, one per equation (word size = |z|), written by
// wordcloud_section_FI.do from this run's point-estimate + VCV sheets.
do "$dir_scripts/wordcloud_section_FI.do" `hosum' "$dir_reg_out/reg_home_ownership.xlsx" "HO1" "" "HO1 - home ownership" "intro"

// FI adaptation (2026-12-10, tiinasav): the year-by-year fit diagnostic
// is computed here, right before its section, from the saved estimation
// samples (before: in 06_reg_home_ownership_FI.do, so a standalone run of this report showed
// an old result).
do "$dir_scripts/diag_year_fit_${country}.do" "HO1"

// FI adaptation (2026-10-01, tiinasav): year-by-year fit (time-trend check)
// section, written by diag_year_fit_section_FI.do from diag_year_fit_FI.do's
// results - shows whether the trend captures each year or a year dummy is needed.
do "$dir_scripts/diag_year_fit_section_${country}.do" `hosum' "HO1"

file write `hosum' "</body></html>" _n
file close `hosum'

display "Home ownership summary saved to:"
display "`outfile'"

* FI adaptation (2026-08-03, tiinasav): refresh the tabbed index so it
* always reflects whichever regression_estimates/FI summary pages exist
* on disk - same pattern as 01B_reg_education_summary_FI.do calling its own
* index_FI.do at its own end (see that file's own header note).
* Wrapped in capture so a failure here can never make this script's
* own already-saved report above look like a failed run.
capture noisily do "$dir_scripts/index_FI.do"
if _rc != 0 {
    display as error "WARNING: index_FI.do refresh failed (rc=" _rc ") - the summary report above was saved successfully; the shared index.html tab page was not refreshed this run."
}
