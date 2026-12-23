/*******************************************************************************
* PROJECT:              SimPathsFI
* DO-FILE NAME:         02B_reg_leave_parental_home_summary_FI.do
* DESCRIPTION:          Builds leave_parental_home_summary_FI.html - a
* 						standalone summary report for
* 						02_reg_leave_parental_home_FI.do: an Overview of what
* 						that script estimates, a table of the model's own
* 						N/fit-stats/sample if-condition/full spec (read from
* 						diag_02_regression_summary_FI.dta), and the
* 						predicted-probability diagnostic histogram
* 						02_reg_leave_parental_home_FI.do exports as a PNG.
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
* 		02_create_variables_FI.do) and in this directory's own
* 		01B_reg_education_summary_FI.do. This page becomes one tab of
* 		regression_estimates/FI/index_FI.do, the same way
* 		education_summary_FI.html becomes a tab of that same index.
*
* 		Unlike 01_reg_education_FI.do's models, 02_reg_leave_parental_home_FI.do's
* 		single P1 probit has no VCV eigenvalue/stability-check block, so
* 		diag_02_regression_summary_FI.dta carries only the base diag columns
* 		(process/n/fit_stat_name/fit_stat_value/chi2/loglik/if_condition/
* 		spec_cmdline) - no stability_max_eig/stability_min_ratio columns are
* 		read or shown here, unlike 01B's own table.
*
* 		HOW TO RUN
* 		----------
* 		Option A - automatically, at the end of 02_reg_leave_parental_home_FI.do
* 		(which calls this file right after its own "cap log close" /
* 		"cap erase temp.dta"), so this report always reflects the latest
* 		run - no manual step required.
*
* 		Option B - standalone, any time during development: run
* 		00_master_regression_estimates_FI.do's directory-setup section and
* 		00A_master_conditions_FI.do first in this Stata session (sets
* 		dir_reg_out/dir_reg_data/dir_scripts/country), then run this file directly. The
* 		CONFIGURATION section below checks these globals are present and
* 		stops with a clear error if not.
*
* 		Degrades gracefully: if diag_02_regression_summary_FI.dta or the PNG
* 		don't exist yet (02 hasn't been (fully) run), the corresponding
* 		section shows a note instead of failing.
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
   WRITE leave_parental_home_summary_FI.html
   ============================================================ */
local outfile "$dir_reg_out/leave_parental_home_summary_FI.html"
cap file close lphsum
if fileexists("`outfile'") shell rm "`outfile'"

tempname lphsum
file open `lphsum' using "`outfile'", write replace

file write `lphsum' `"<!DOCTYPE html><html lang=en><head><meta charset=utf-8>"' _n
file write `lphsum' `"<title>SimPathsFI 02: Leave Parental Home Summary</title>"' _n
file write `lphsum' "<style>" _n
file write `lphsum' "body{font-family:system-ui,-apple-system,Segoe UI,Roboto,sans-serif;margin:0;padding:1.2rem 1.5rem;color:#212529;background:#fff}" _n
file write `lphsum' "h1{font-size:1.3rem;margin:0 0 1rem}" _n
file write `lphsum' "h2{font-size:1.05rem;margin:1.2rem 0 .5rem}" _n
file write `lphsum' ".meta{font-size:12px;color:#555;max-width:900px}" _n
file write `lphsum' "table{border-collapse:collapse;font-size:12px;width:100%;table-layout:fixed}" _n
file write `lphsum' "th,td{padding:5px 8px;border:1px solid #dee2e6;text-align:left;vertical-align:top;word-wrap:break-word}" _n
file write `lphsum' "th{background:#2c3e50;color:#fff;font-weight:500}" _n
file write `lphsum' "td.r,th.r{text-align:right;font-variant-numeric:tabular-nums;width:70px}" _n
file write `lphsum' "td.mono{font-family:ui-monospace,Consolas,monospace;font-size:11px}" _n
file write `lphsum' "col.narrow{width:60px} col.num{width:88px} col.modeltype{width:120px} col.wide{width:auto}" _n
file write `lphsum' ".missing-note{color:#c0392b;font-size:13px}" _n
* FI adaptation (2026-08-04, tiinasav): .badge/.badge-model for the new
* "Model type" column - see 01B_reg_education_summary_FI.do's own note.
file write `lphsum' ".badge{display:inline-block;padding:.15rem .5rem;border-radius:4px;font-size:11px;font-weight:600;white-space:nowrap}" _n
file write `lphsum' ".badge-model{background:#e0e7ff;color:#3730a3}" _n
* FI adaptation (2026-09-08, tiinasav): recolored from a single yellow
* tr.sig class to a blue-positive/red-negative split, at the user's
* request - same convention as 08B_reg_wages_summary_FI.do's own
* tr.sig-pos/tr.sig-neg, now applied project-wide.
file write `lphsum' "tr.sig-pos td{background:#dbeafe}" _n
file write `lphsum' "tr.sig-neg td{background:#fee2e2}" _n
file write `lphsum' "details{margin:.4rem 0 1rem}" _n
file write `lphsum' "summary{cursor:pointer;font-weight:600;color:#1d4ed8;font-size:12px}" _n
file write `lphsum' "details ul{margin:.4rem 0 0;padding-left:1.1rem;font-size:12px;color:#333}" _n
file write `lphsum' "details li{margin-bottom:.15rem}" _n
file write `lphsum' ".wbhint{font-size:11px;color:#555;margin:.3rem 0 .8rem}" _n
file write `lphsum' ".banner{border-radius:10px;margin:-1.2rem -1.5rem 1.5rem;padding:1.1rem 1.5rem;background:linear-gradient(115deg,#fff7ed 0%,#f9e6eb 20%,#f6e4f0 40%,#efe7f4 60%,#e9eaf8 80%,#dfe9f8 100%);color:#1e293b;box-shadow:0 1px 3px rgba(0,0,0,.08);border:1px solid #f0e4d3}" _n
file write `lphsum' ".banner h1{margin:0}" _n
file write `lphsum' "figure{display:inline-block;margin:.5rem 1rem 1rem 0;max-width:420px}" _n
file write `lphsum' "figure img{max-width:100%;border:1px solid #dee2e6;border-radius:4px}" _n
file write `lphsum' "figcaption{font-size:11px;color:#555;margin-top:.2rem}" _n
file write `lphsum' "</style>" _n
file write `lphsum' "</head><body>" _n

file write `lphsum' `"<div class=banner><h1>02: Leave Parental Home (P1)</h1></div>"' _n
file write `lphsum' `"<p class=meta>Generated: `ts'</p>"' _n
* FI adaptation (2026-09-25, tiinasav): run time of 02_reg_leave_parental_home_FI.do, from the global
* rt_secs_re02 it sets right before calling this report.
if "${rt_secs_re02}" != "" {
    local rt_s = ${rt_secs_re02}
    local rt_txt "`rt_s' s"
    if `rt_s' >= 60 local rt_txt = trim(string(`rt_s' / 60, "%9.1f")) + " min (`rt_s' s)"
    file write `lphsum' `"<p class=meta>Run time of 02_reg_leave_parental_home_FI.do: <b>`rt_txt'</b>.</p>"' _n
}

* FI adaptation (2026-12-11, tiinasav): list of the sections with links at
* the top of the page (user request 2026-12-11), as in 11B. toc_section_FI.do
* fills it from this page's own headings.
do "$dir_scripts/toc_section_FI.do" `lphsum'

* --- Overview ---
file write `lphsum' "<h2>Overview</h2>" _n
file write `lphsum' `"<p class=meta>02_reg_leave_parental_home_FI.do estimates the single parameter set SimPathsFI uses to project whether a simulated adult child leaves the parental home in a given year. One model, estimated on the pooled EU-SILC starting population (${country}_pooled_ipop.dta):</p>"' _n
file write `lphsum' `"<ul class=meta>"' _n
file write `lphsum' `"<li><b>P1</b> - probit, probability of leaving the parental home (sample restricted to those still resident with parents, aged 18+), on gender, age and age squared, lagged education/employment/income-quintile category, region and year (with a quadratic year trend and two individual year dummies).</li>"' _n
file write `lphsum' `"</ul>"' _n
file write `lphsum' `"<p class=meta>Full coefficient/label output is in reg_leave_parental_home_${cc}.xlsx (sheets Info/Gof/P1) in $dir_reg_out; the raw per-process dump is in raw_results/leave_parental_home/.</p>"' _n

* --- Model summary table ---
file write `lphsum' "<h2>Model summary</h2>" _n
file write `lphsum' `"<p class=meta>One row, exactly as recorded during the last run of 02_reg_leave_parental_home_FI.do - model type, N, fit statistic, the sample if-condition, and the full estimation command. <b>N/A - not applicable for this model type:</b> unlike 01/03/04/05/06/07/09's own models, P1 has no VCV eigenvalue/stability-check block in this script, so no Status/stability columns are shown here. For what to actually look at in these numbers from SimPaths's own perspective, see the "Models overview" tab on the index page.</p>"' _n

local modeltype_P1 "probit"

* FI adaptation (2026-08-19, tiinasav): collapsed "Variables" glossary for
* the Sample if-condition column, at the user's request - same pattern as
* 10B_parametric_matching_process_summary_FI.do's own prototype. Covers the
* variables in p1_if_condition (00A_master_conditions_FI.do); the age
* threshold that global also references (age_leave_parental_home) resolves
* to a plain number in the if-condition text below, not a variable name.
* Definitions traced from data_construction/FI/02_create_variables_FI.do's
* own gen/rename/label var/label define statements.
file write `lphsum' "<details><summary>Variables (Sample if-condition)</summary><ul>" _n
file write `lphsum' `"<li><b>ded</b> - indicator: currently in continuous education (in full-time education both this wave and the previous one).</li>"' _n
file write `lphsum' `"<li><b>dag</b> - age (stm minus birth year).</li>"' _n
file write `lphsum' `"<li><b>flag_deceased</b> - indicator: person has died (excluded from the estimation sample).</li>"' _n
file write `lphsum' "</ul></details>" _n

file write `lphsum' `"<p class=wbhint>Source: diag_02_regression_summary_FI.dta ($dir_reg_data)</p>"' _n

local diagfile "$dir_reg_data/diag_02_regression_summary_FI.dta"
capture use "`diagfile'", clear
if _rc != 0 {
    file write `lphsum' `"<p class=missing-note>diag_02_regression_summary_FI.dta not found in $dir_reg_data - run 02_reg_leave_parental_home_${cc}.do first to populate this table.</p>"' _n
}
else if _N == 0 {
    file write `lphsum' `"<p class=missing-note>diag_02_regression_summary_FI.dta exists but has no rows - the script ran but its own model block may have errored before reaching the frame-append step.</p>"' _n
}
else {
    file write `lphsum' `"<table><colgroup><col class=narrow><col class=modeltype><col class=narrow><col class=narrow><col class=narrow><col class=narrow><col class=narrow><col class=wide><col class=wide></colgroup>"' _n
    file write `lphsum' `"<thead><tr><th>Process</th><th>Model type</th><th class=r>N</th><th>Fit stat</th><th class=r>Value</th><th class=r>Chi2</th><th class=r>Log-lik</th><th>Sample if-condition</th><th>Full spec (e(cmdline))</th></tr></thead><tbody>"' _n

    local nrows = _N
    forvalues i = 1/`nrows' {
        local v_process = process[`i']
        local v_modeltype = "`modeltype_`v_process''"
        if `"`v_modeltype'"' == "" local v_modeltype "—"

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

        file write `lphsum' `"<tr><td>`v_process'</td><td><span class="badge badge-model">`v_modeltype'</span></td><td class=r>`v_n'</td><td>`v_fitname'</td><td class=r>`v_fitval'</td><td class=r>`v_chi2'</td><td class=r>`v_ll'</td><td class=mono>`v_ifcond'</td><td class=mono>`v_spec'</td></tr>"' _n
    }
    file write `lphsum' "</tbody></table>" _n
}

* --- Explanatory variables and outcome (effect sizes) ---
* FI adaptation (2026-08-04, tiinasav): at the user's request - see
* 01B_reg_education_summary_FI.do's own note for the full rationale (this
* effect-size table has always existed in raw_results/, just never rendered
* in this HTML report before today).
file write `lphsum' "<h2>Explanatory variables and outcome (effect sizes)</h2>" _n
file write `lphsum' `"<p class=meta>Full per-regressor coefficient table, read directly from raw_results/leave_parental_home/leave_parental_home.xlsx (the same effect-size table 02_reg_leave_parental_home_FI.do has always computed via r(table), for internal validation - this is not the same file as reg_leave_parental_home_${cc}.xlsx's own point-estimate-only sheet used by SimPaths itself). Rows with P-value &lt; 0.05 are highlighted.</p>"' _n
file write `lphsum' `"<p class=wbhint>Reading the variable names in the ESTIMATION COMMAND (as written in 02_reg_leave_parental_home_FI.do): a capitalized name (Dgn, Dag, ...) is this script's own copy of the lowercase EU-SILC source variable. Prefixes l./li./lc. mean "lagged one period" (li./lc. combine the lag with Stata's own factor/continuous operators, i./c.). Suffix _sq means squared.</p>"' _n
file write `lphsum' `"<p class=wbhint>Reading the variable names in the TABLE BELOW: this is Stata's own r(table) column-name notation, not the source code above. A bare factor level with no lag looks like "1.Dgn" (level 1 of Dgn) or "0b.Dgn" (level 0, marked "b" for base - Stata's own placeholder for the omitted/reference category, its coefficient fixed at exactly 0 by construction, Std. Err./P-value/CI blank, not a real estimate). A plain lag (l., with no factor operator) would show no level digit at all, but every lagged category dummy in this script's own estimation command combines the lag with Stata's OWN factor operator (li.), so a level digit appears on each of them, e.g. "1L.Deh_c4_Low" means Deh_c4_Low, lagged one period (the leading "1" is Stata's mechanical level marker on an already-binary variable, not a separate category to interpret).</p>"' _n
file write `lphsum' `"<p class=wbhint>Variable types: an indicator is Stata's own term (help fvvarlist) for a 0/1 variable representing one level of a factor - a name ending in a category label (e.g. _Low, _Medium, _Q2, _Student) is one of these. A factor is the underlying multi-level categorical variable a set of indicators are drawn from. Rather than a separate shared list, the model's own "Variables" glossary below gives the full level set for every factor it uses, right alongside the plain description of every other regressor (continuous or otherwise) - all of the model's variables in one place.</p>"' _n
file write `lphsum' "<h3>P1 - outcome: dlftphm (probability of leaving the parental home)</h3>" _n

* FI adaptation (2026-08-04, tiinasav): moved before the effect-size table
* below, at the user's request, so the reader learns what each regressor
* means before meeting it in the table.
file write `lphsum' "<details><summary>Variables (P1)</summary><ul>" _n
file write `lphsum' `"<li><b>dlftphm</b> (outcome, indicator) - an adult child living with parents has exited that status this year (left the parental home).</li>"' _n
file write `lphsum' `"<li><b>Dgn</b> (factor: dgn, 2 levels) - gender: 0 Female (base), 1 Male.</li>"' _n
file write `lphsum' `"<li><b>Dag</b> (continuous) - age.</li>"' _n
file write `lphsum' `"<li><b>Dag_sq</b> (continuous) - age squared.</li>"' _n
file write `lphsum' `"<li><b>Deh_c4_Medium / Deh_c4_Low</b> (factor: deh_c4, lagged) - own education-level dummies for Medium and Low, relative to the omitted Na+High reference (deh_c4's other two levels; neither has its own dummy in this model).</li>"' _n
file write `lphsum' `"<li><b>Les_c3_Student / Les_c3_NotEmployed</b> (factor: les_c3, lagged) - employment-status dummies for Student and NotEmployed, relative to the omitted Employed reference.</li>"' _n
file write `lphsum' `"<li><b>Ydses_c5_Q2-Q5</b> (factor: ydses_c5, 5 levels, lagged) - household income-quintile dummies: Q1 lowest (base), Q2, Q3, Q4, Q5 highest.</li>"' _n
// FI adaptation (2026-09-04, tiinasav): drgn1 restored to 4 NUTS2012 groups, numbered to match EUROMOD's own donor-file region variable - was 3.
file write `lphsum' `"<li><b>drgn1 region dummies</b> (factor: drgn1, 4 levels) - 1 Länsi-Suomi (FI19), 2 Helsinki-Uusimaa (FI1B), 3 Etelä-Suomi (FI18/FI1C), 4 Pohjois- ja Itä-Suomi (FI13/FI1A/FI1D); Stata picks its own omitted base.</li>"' _n
file write `lphsum' `"<li><b>Year_transformed / Year_transformed_sq</b> (continuous) - survey year (centered on 2000) and its square (quadratic year trend).</li>"' _n
// FI adaptation (2026-10-01, tiinasav): Y2020/Y2021 added to the model (SimPathsEU's original COVID-year convention).
file write `lphsum' `"<li><b>Y2020 / Y2021</b> (indicators) - year dummies (COVID years; 2021 is also the EU-SILC register-based activity-status break), added 2026-10-01. PL's Y2016/Y2018 (added in its 2026-01 re-estimation with no documented reason) were removed from FI on 2026-10-01.</li>"' _n
file write `lphsum' "</ul></details>" _n

file write `lphsum' `"<p class=wbhint>Source: reg_leave_parental_home.xlsx, sheet "P1"</p>"' _n

capture import excel "$dir_reg_out/reg_leave_parental_home.xlsx", sheet("P1") clear
if _rc != 0 {
    file write `lphsum' `"<p class=missing-note>Sheet "P1" not found in reg_leave_parental_home.xlsx - run 02_reg_leave_parental_home_${cc}.do first to populate it.</p>"' _n
}
else {
    * FI adaptation (2026-09-10, tiinasav): table switched from the raw
    * r(table) dump (raw_results/leave_parental_home/leave_parental_home.xlsx)
    * to this pipeline's own final Java-facing export
    * (reg_leave_parental_home.xlsx), at the user's request, so the table
    * shows the SAME regressor names the FI-vs-PL comparison chart below
    * already uses - avoids a table/chart name mismatch like the one found
    * in H1 (see CHANGES_TO_CODE.md). Coefficient (column B) and SE (sqrt of
    * that regressor's own variance, the diagonal of the VCV block starting
    * at column C) are read the same way the comparison chart already
    * computes them; reg_<model>.xlsx carries only the point estimate and
    * covariance matrix, not a p-value/CI, so significance here is
    * |z|>1.96 instead of P<0.05 - same convention
    * 08B_reg_wages_summary_FI.do already uses for the same reason.
    capture tostring A, replace force
    quietly ds
    local allvars `r(varlist)'
    local numvars ""
    foreach v of local allvars {
        if "`v'" != "A" local numvars "`numvars' `v'"
    }
    quietly destring `numvars', replace force

    file write `lphsum' `"<table><colgroup><col class=wide><col class=num><col class=num><col class=num></colgroup>"' _n
    file write `lphsum' `"<thead><tr><th>Explanatory variable</th><th class=r>Coef. (b)</th><th class=r>SE</th><th class=r>z</th></tr></thead><tbody>"' _n
    forvalues i = 2/`=_N' {
        local v_reg = A[`i']
        local v_reg = subinstr("`v_reg'", "&", "&amp;", .)
        local v_reg = subinstr("`v_reg'", "<", "&lt;", .)
        local v_reg = subinstr("`v_reg'", ">", "&gt;", .)

        local b_val = B[`i']
        local v_b = "—"
        if !missing(`b_val') local v_b = string(`b_val', "%9.4f")

        * own-variance column = i+1 (row i's covariance values start at
        * column C for regressor 1, so regressor (i-1)'s own variance sits
        * (i-1) columns right of C, i.e. column (i-1)+2 = i+1).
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

        file write `lphsum' `"<tr`v_rowcls'><td class=mono>`v_reg'</td><td class=r>`v_b'</td><td class=r>`v_se'</td><td class=r>`v_z'</td></tr>"' _n
    }
    file write `lphsum' "</tbody></table>" _n

    * FI adaptation (2026-09-10, tiinasav): predictor bar chart re-derived
    * from the same reg_leave_parental_home.xlsx sheet (coefficient + VCV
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
        * see that file's own fuller note for the root cause (gologit2's
        * non-pl() terms get one bar per equation) - applied here too for
        * consistency across every *B script sharing this same formula.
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
            title("P1 - outcome: dlftphm", color("29 78 216") size(medium)) ///
            graphregion(color(white)) plotregion(margin(zero)) ///
            ysize(`gh') xsize(10)
        capture graph export "$dir_reg_out/graphs/p1_effects_`cc'.png", width(2200) replace
    }
    restore
    if fileexists("$dir_reg_out/graphs/p1_effects_`cc'.png") {
        file write `lphsum' `"<figure><img src="graphs/p1_effects_`cc'.png" alt="Predictor effect sizes for P1"><figcaption>Predictor effect sizes (blue = significant positive (|z|&gt;1.96), red = significant negative, grey = not significant; source: graphs/p1_effects_`cc'.png)</figcaption></figure>"' _n
    }

    * FI adaptation (2026-09-08, tiinasav): FI-vs-PL comparison chart
    * (z-value scatter, symmetric-log axes, 1:1 reference line), at the
    * user's request - always sourced from reg_leave_parental_home.xlsx's
    * point-estimate+VCV sheet (never
    * raw_results/leave_parental_home/leave_parental_home.xlsx, even
    * though this file's own table above uses that richer dump), rendered
    * as inline SVG so each point's own regressor name shows on hover via
    * a native <title> tooltip.
    * FI adaptation (2026-09-08, tiinasav): matching is now fully
    * AUTOMATIC (exact string equality on each side's own cleaned
    * regressor name, via Stata's own merge), at the user's request -
    * replaces the earlier hand-typed cz_fi/cz_pl/cz_disp mapping lists.
    * See CLAUDE.md's own updated "Regression Summary Report Design
    * System" section for the full rationale. Point tooltips show each
    * side's own raw regressor name, not a hand-written phrase.
    capture import excel "$dir_reg_out/reg_leave_parental_home.xlsx", sheet("P1") clear
    local cz_import_rc = _rc
    if `cz_import_rc' != 0 {
        file write `lphsum' `"<p class=missing-note>Sheet "P1" not found in reg_leave_parental_home.xlsx - run 02_reg_leave_parental_home_${cc}.do first to populate it.</p>"' _n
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
        capture import excel "$dir_scripts/../../../input/PL/reg_leave_parental_home.xlsx", ///
            sheet("P1") clear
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
            * before the chart, at the user's request - mirrors the table's
            * own "<p class=wbhint>Source: ...</p>" line above, for visual
            * parity (previously this info was only inside the long
            * figcaption sentence below, trimmed there now to avoid saying
            * it twice).
            file write `lphsum' `"<p class=wbhint>Source: reg_leave_parental_home.xlsx (FI) vs. input/PL/reg_leave_parental_home.xlsx (PL), sheet "P1"</p>"' _n
            file write `lphsum' `"<figure><svg viewBox="0 0 `cz_w' `cz_h'" style="max-width:420px" font-family="system-ui,-apple-system,Segoe UI,sans-serif">"' _n
            file write `lphsum' `"<style>.cz-ax{stroke:#c3c2b7;stroke-width:1}.cz-sig{stroke:#c3c2b7;stroke-width:1;stroke-dasharray:2 3}.cz-ref{stroke:#989691;stroke-width:1.5;stroke-dasharray:5 4}.cz-tick{fill:#898781;font-size:9px}.cz-lab{fill:#52514e;font-size:10.5px}.cz-pt-pos{fill:#2a78d6;stroke:#ffffff;stroke-width:1.5;cursor:pointer}.cz-pt-neg{fill:#dc2626;stroke:#ffffff;stroke-width:1.5;cursor:pointer}.cz-pt-ns{fill:#9ca3af;stroke:#ffffff;stroke-width:1.5;cursor:pointer}.cz-title{fill:#1d4ed8;font-size:12px;font-weight:600}</style>"' _n
            file write `lphsum' `"<text class="cz-title" x="`cz_ml'" y="12" text-anchor="start">P1: FI vs. PL z-values</text>"' _n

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
                file write `lphsum' `"<line class="`cz_cls'" x1="`cz_px'" y1="`cz_y1'" x2="`cz_px'" y2="`cz_y2'"/>"' _n
                file write `lphsum' `"<line class="`cz_cls'" x1="`cz_x1'" y1="`cz_py'" x2="`cz_x2'" y2="`cz_py'"/>"' _n
            }

            local cz_d_x1 = string(`cz_ml', "%9.1f")
            local cz_d_y1 = string(`cz_mt' + `cz_ph', "%9.1f")
            local cz_d_x2 = string(`cz_ml' + `cz_pw', "%9.1f")
            local cz_d_y2 = string(`cz_mt', "%9.1f")
            file write `lphsum' `"<line class="cz-ref" x1="`cz_d_x1'" y1="`cz_d_y1'" x2="`cz_d_x2'" y2="`cz_d_y2'"/>"' _n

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
                    file write `lphsum' `"<line class="cz-ax" x1="`cz_pxs'" y1="`cz_ty1'" x2="`cz_pxs'" y2="`cz_ty2'"/>"' _n
                    file write `lphsum' `"<text class="cz-tick" x="`cz_pxs'" y="`cz_tyl'" text-anchor="middle">`cz_lblnum'</text>"' _n

                    local cz_pys = string(`cz_py', "%9.1f")
                    local cz_tx1 = string(`cz_ml' - 3, "%9.1f")
                    local cz_tx2 = string(`cz_ml', "%9.1f")
                    local cz_txl = string(`cz_ml' - 6, "%9.1f")
                    local cz_pysl = string(`cz_py' + 3, "%9.1f")
                    file write `lphsum' `"<line class="cz-ax" x1="`cz_tx1'" y1="`cz_pys'" x2="`cz_tx2'" y2="`cz_pys'"/>"' _n
                    file write `lphsum' `"<text class="cz-tick" x="`cz_txl'" y="`cz_pysl'" text-anchor="end">`cz_lblnum'</text>"' _n
                }
            }

            local cz_xt_x = string(`cz_ml' + `cz_pw'/2, "%9.1f")
            local cz_xt_y = string(`cz_h' - 4, "%9.1f")
            file write `lphsum' `"<text class="cz-lab" x="`cz_xt_x'" y="`cz_xt_y'" text-anchor="middle">PL z-value</text>"' _n
            local cz_yt_y = string(`cz_mt' + `cz_ph'/2, "%9.1f")
            file write `lphsum' `"<text class="cz-lab" x="10" y="`cz_yt_y'" text-anchor="middle" transform="rotate(-90 10 `cz_yt_y')">FI z-value</text>"' _n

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

                file write `lphsum' `"<circle class="`cz_ptcls'" cx="`cz_px'" cy="`cz_py'" r="5"><title>`cz_lbl_v': FI z=`cz_zfi_s', PL z=`cz_zpl_s'</title></circle>"' _n
            }

            file write `lphsum' "</svg>" _n

            local cz_fi_disp = subinstr(trim("`cz_unmatched_fi'"), "&", "&amp;", .)
            local cz_fi_disp = subinstr("`cz_fi_disp'", "<", "&lt;", .)
            local cz_fi_disp = subinstr("`cz_fi_disp'", ">", "&gt;", .)
            if `"`cz_fi_disp'"' == "" local cz_fi_disp "(none)"
            local cz_pl_disp = subinstr(trim("`cz_unmatched_pl'"), "&", "&amp;", .)
            local cz_pl_disp = subinstr("`cz_pl_disp'", "<", "&lt;", .)
            local cz_pl_disp = subinstr("`cz_pl_disp'", ">", "&gt;", .)
            if `"`cz_pl_disp'"' == "" local cz_pl_disp "(none)"
            local cz_cap "Hover a point for its own variable name and exact z-values. Point color reflects FI's own coefficient: blue = significant (|z|&gt;1.96) positive, red = significant negative, grey = not significant. Dashed line = 1:1 (y=x); dotted lines = 0 and the +/-1.96 significance boundary on each axis. Regressors are matched automatically by exact name - not included in the comparison (differing name, threshold structure, or country-only regressor) - FI: `cz_fi_disp'; PL: `cz_pl_disp'."
            file write `lphsum' `"<figcaption>`cz_cap'</figcaption></figure>"' _n
        }
    }
    * FI adaptation (2026-12-10, tiinasav): the histograms of the predicted values
    * are drawn here from the saved sample files (before: in 02_reg_leave_parental_home_FI.do, so a
    * standalone run of this report showed old figures).
    do "$dir_scripts/pred_hist_FI.do" "P1_sample" "p" "in_sample == 1" "P1: predicted probability of leaving the parental home" "Predicted probability" "0.02" "p1_predicted_prob_`cc'.png"
    * FI adaptation (2026-08-04, tiinasav): predicted-probability diagnostic
    * image moved here, right after the effect-size chart, at the user's
    * request - instead of a separate "Diagnostic graphs" section at the
    * end of the page. Same portability convention (plain relative
    * graphs/xxx.png filename) as data_construction/FI's own diagnostic
    * images - see CLAUDE.md. Guarded with fileexists() since 02 may not
    * have (fully) run yet.
    local imgfile1 "graphs/p1_predicted_prob_`cc'.png"
    local imgcap1  "P1: predicted probability of leaving the parental home"
    if fileexists("$dir_reg_out/`imgfile1'") == 0 {
        file write `lphsum' `"<p class=missing-note>`imgfile1' not found - run 02_reg_leave_parental_home_${cc}.do to generate it.</p>"' _n
    }
    else {
        file write `lphsum' `"<figure><img src="`imgfile1'" alt="`imgcap1'"><figcaption>`imgcap1' (source: `imgfile1')</figcaption></figure>"' _n
    }
}

// FI adaptation (2026-12-10, tiinasav): word clouds of the explanatory
// variables, one per equation (word size = |z|), written by
// wordcloud_section_FI.do from this run's point-estimate + VCV sheets.
do "$dir_scripts/wordcloud_section_FI.do" `lphsum' "$dir_reg_out/reg_leave_parental_home.xlsx" "P1" "" "P1 - leaves the parental home" "intro"

// FI adaptation (2026-12-10, tiinasav): the year-by-year fit diagnostic
// is computed here, right before its section, from the saved estimation
// samples (before: in 02_reg_leave_parental_home_FI.do, so a standalone run of this report showed
// an old result).
do "$dir_scripts/diag_year_fit_${country}.do" "P1"

// FI adaptation (2026-10-01, tiinasav): year-by-year fit (time-trend check)
// section, written by diag_year_fit_section_FI.do from diag_year_fit_FI.do's
// results - shows whether the trend captures each year or a year dummy is needed.
do "$dir_scripts/diag_year_fit_section_${country}.do" `lphsum' "P1"

file write `lphsum' "</body></html>" _n
file close `lphsum'

display "Leave parental home summary saved to:"
display "`outfile'"

* FI adaptation (2026-08-03, tiinasav): refresh the tabbed index so it
* always reflects whichever regression_estimates/FI summary pages exist
* on disk - same pattern as data_construction/FI's 02B calling its own
* index_FI.do at its own end, and this directory's own
* 01B_reg_education_summary_FI.do calling index_FI.do at its own end (see
* that file's own header note).
* Wrapped in capture so a failure here can never make this script's
* own already-saved report above look like a failed run.
capture noisily do "$dir_scripts/index_FI.do"
if _rc != 0 {
    display as error "WARNING: index_FI.do refresh failed (rc=" _rc ") - the summary report above was saved successfully; the shared index.html tab page was not refreshed this run."
}
