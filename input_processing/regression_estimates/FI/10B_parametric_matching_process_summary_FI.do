/*******************************************************************************
* PROJECT:              SimPathsFI
* DO-FILE NAME:         10B_parametric_matching_process_summary_FI.do
* DESCRIPTION:          Builds parametric_matching_summary_FI.html - a
* 						standalone summary report for
* 						10_parametric_matching_process_FI.do: an Overview of
* 						what that script computes, a table of each summary
* 						statistic it derives (read from
* 						diag_10_regression_summary_FI.dta), and the
* 						age/wage-differential diagnostic histograms
* 						10_parametric_matching_process_FI.do exports as PNGs.
********************************************************************************
* COUNTRY:              Finland
* AUTHORS: 				Tiina Sävilammi
* LAST UPDATE:          December 2026 TS
********************************************************************************
* NOTES:
* 		FI adaptation (2026-08-03, tiinasav): one of ten per-script summary
* 		reports replacing the old monolithic 11B_regression_summary_FI.do
* 		(which never covered script 10 at all) - matching the per-script
* 		summary pattern already used in data_construction/FI (e.g.
* 		02B_panel_summary_FI.do for 02_create_variables_FI.do) and in this
* 		directory's own 01B_reg_education_summary_FI.do. This page becomes
* 		one tab of regression_estimates/FI/index_FI.do.
*
* 		UNLIKE 01-09, 10_parametric_matching_process_FI.do has no
* 		e(b)/e(V) regression command at all (no probit/logit/regress/etc.)
* 		- it computes sample moments (mean/variance/covariance of the age
* 		and predicted-wage differentials between newly matched partners)
* 		and a correlation, corrected for small-sample bias, then writes
* 		them via putexcel for use as SimPathsFI's parametric couple-matching
* 		parameters. So its own diag_10_regression_summary_FI.dta holds one
* 		row per computed statistic (not one row per model as in 01-09's own
* 		diag_0N files) - see 10_parametric_matching_process_FI.do's own
* 		frame-setup note near its top. The table below reuses the same
* 		column layout as 01B's own table for consistency, but chi2/loglik/
* 		stability columns are always blank here since there is no e(V) to
* 		check.
*
* 		HOW TO RUN
* 		----------
* 		Option A - automatically, at the end of
* 		10_parametric_matching_process_FI.do (which calls this file right
* 		after appending its own diagreg rows and saving them), so this
* 		report always reflects the latest run - no manual step required.
*
* 		Option B - standalone, any time during development: run
* 		00_master_regression_estimates_FI.do's directory-setup section and
* 		00A_master_conditions_FI.do first in this Stata session (sets
* 		dir_reg_out/dir_reg_data/dir_scripts/country), then run this file directly. The
* 		CONFIGURATION section below checks these globals are present and
* 		stops with a clear error if not.
*
* 		Degrades gracefully: if diag_10_regression_summary_FI.dta or any of
* 		the PNGs don't exist yet (10 hasn't been (fully) run), the
* 		corresponding section shows a note instead of failing.
*
* 		FI adaptation (2026-12-11, tiinasav): user request 2026-12-11 (the
* 		report had no result statistics, validation or model name, and no
* 		list of sections). Added: the model's name and its use in Java in
* 		the Overview; a list of the sections (toc_section_FI.do); and, from
* 		the couple-level sample 10 now saves (diag_10_couples_FI.dta), the
* 		sections "New partnerships or first panel wave", "Distribution of
* 		the gaps", "Tests for model" (normal quantiles, shares within 1-3
* 		SD, sktest, normal Q-Q plots), "Year by year" and an external
* 		validation of the age gap against Statistics Finland's marriages
* 		(StatFin 121m, 00A's statfin_marr_age_m_YYYY / _f_YYYY). Word clouds
* 		need coefficients, so this model has none; the section on
* 		explanatory variables says so. Also corrected the output file name
* 		(10 writes scenario_parametricMatching.xlsx, without the country
* 		suffix, since 2026-08-17) and the input folder ($dir_reg_data).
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
   WRITE parametric_matching_summary_FI.html
   ============================================================ */
local outfile "$dir_reg_out/parametric_matching_summary_FI.html"
cap file close matchsum
if fileexists("`outfile'") shell rm "`outfile'"

tempname matchsum
file open `matchsum' using "`outfile'", write replace

file write `matchsum' `"<!DOCTYPE html><html lang=en><head><meta charset=utf-8>"' _n
file write `matchsum' `"<title>SimPathsFI 10: Partner Matching Summary</title>"' _n
file write `matchsum' "<style>" _n
file write `matchsum' "body{font-family:system-ui,-apple-system,Segoe UI,Roboto,sans-serif;margin:0;padding:1.2rem 1.5rem;color:#212529;background:#fff}" _n
file write `matchsum' "h1{font-size:1.3rem;margin:0 0 1rem}" _n
file write `matchsum' "h2{font-size:1.05rem;margin:1.2rem 0 .5rem}" _n
file write `matchsum' ".meta{font-size:12px;color:#555;max-width:900px}" _n
file write `matchsum' "table{border-collapse:collapse;font-size:12px;width:100%;table-layout:fixed}" _n
file write `matchsum' "th,td{padding:5px 8px;border:1px solid #dee2e6;text-align:left;vertical-align:top;word-wrap:break-word}" _n
file write `matchsum' "th{background:#2c3e50;color:#fff;font-weight:500}" _n
file write `matchsum' "td.r,th.r{text-align:right;font-variant-numeric:tabular-nums;width:70px}" _n
file write `matchsum' "td.mono{font-family:ui-monospace,Consolas,monospace;font-size:11px}" _n
file write `matchsum' "col.narrow{width:60px} col.wide{width:auto}" _n
file write `matchsum' ".missing-note{color:#c0392b;font-size:13px}" _n
* FI adaptation (2026-08-04, tiinasav): .badge/.badge-model for the new
* "Model type" column - see 01B_reg_education_summary_FI.do's own note.
file write `matchsum' ".badge{display:inline-block;padding:.15rem .5rem;border-radius:4px;font-size:11px;font-weight:600;white-space:nowrap}" _n
file write `matchsum' ".badge-model{background:#e0e7ff;color:#3730a3}" _n
* FI adaptation (2026-08-19, tiinasav): details/summary styling for the new
* "Variables (Sample if-condition)" glossary - copied verbatim from
* 01B_reg_education_summary_FI.do's own identical rules.
file write `matchsum' "details{margin:.4rem 0 1rem}" _n
file write `matchsum' "summary{cursor:pointer;font-weight:600;color:#1d4ed8;font-size:12px}" _n
file write `matchsum' "details ul{margin:.4rem 0 0;padding-left:1.1rem;font-size:12px;color:#333}" _n
file write `matchsum' "details li{margin-bottom:.15rem}" _n
file write `matchsum' ".wbhint{font-size:11px;color:#555;margin:.3rem 0 .8rem}" _n
file write `matchsum' ".banner{border-radius:10px;margin:-1.2rem -1.5rem 1.5rem;padding:1.1rem 1.5rem;background:linear-gradient(115deg,#fff7ed 0%,#f9e6eb 20%,#f6e4f0 40%,#efe7f4 60%,#e9eaf8 80%,#dfe9f8 100%);color:#1e293b;box-shadow:0 1px 3px rgba(0,0,0,.08);border:1px solid #f0e4d3}" _n
file write `matchsum' ".banner h1{margin:0}" _n
file write `matchsum' "figure{display:inline-block;margin:.5rem 1rem 1rem 0;max-width:420px}" _n
file write `matchsum' "figure img{max-width:100%;border:1px solid #dee2e6;border-radius:4px}" _n
file write `matchsum' "figcaption{font-size:11px;color:#555;margin-top:.2rem}" _n
* FI adaptation (2026-12-11, tiinasav): styles of the new sections: small
* auto-width tables, a warning box (amber), and the external validation
* styles of CLAUDE.md "External validation colour" (copied from 08B/11B).
file write `matchsum' ".sm{color:#6b7280;font-size:11px} table.auto{width:auto;table-layout:auto;margin:.4rem 0 1rem} table.auto td.r,table.auto th.r{width:auto} tr.pool td{font-weight:600;background:#f1f5f9}" _n
file write `matchsum' ".warnbox{background:#fffbeb;border:1px solid #fde68a;border-left:5px solid #d97706;border-radius:8px;padding:.4rem 1rem .6rem;margin:.8rem 0;max-width:1100px}" _n
file write `matchsum' ".extval{background:#f5f3ff;border:1px solid #ddd6fe;border-left:5px solid #7c3aed;border-radius:8px;padding:.4rem 1rem .8rem;margin:1.4rem 0}" _n
file write `matchsum' ".extval-badge{display:inline-block;background:#7c3aed;color:#fff;font-size:11px;font-weight:600;border-radius:999px;padding:1px 9px;margin-right:8px;vertical-align:2px}" _n
file write `matchsum' "th.ext{background:#6d28d9;text-align:right} td.extr{background:#ede9fe;text-align:right;font-variant-numeric:tabular-nums} td.extflag{background:#c4b5fd;color:#3b0764;font-weight:700;text-align:right;font-variant-numeric:tabular-nums}" _n
file write `matchsum' "</style>" _n
file write `matchsum' "</head><body>" _n

file write `matchsum' `"<div class=banner><h1>10: Parametric partner matching (age gap and wage gap of new couples)</h1></div>"' _n
file write `matchsum' `"<p class=meta>Generated: `ts'</p>"' _n
* FI adaptation (2026-09-25, tiinasav): run time of 10_parametric_matching_process_FI.do, from the global
* rt_secs_re10 it sets right before calling this report.
if "${rt_secs_re10}" != "" {
    local rt_s = ${rt_secs_re10}
    local rt_txt "`rt_s' s"
    if `rt_s' >= 60 local rt_txt = trim(string(`rt_s' / 60, "%9.1f")) + " min (`rt_s' s)"
    file write `matchsum' `"<p class=meta>Run time of 10_parametric_matching_process_FI.do: <b>`rt_txt'</b>.</p>"' _n
}

* FI adaptation (2026-12-11, tiinasav): list of the sections with links at
* the top of the page (user request 2026-12-11), as in 11B. toc_section_FI.do
* fills it from this page's own headings.
do "$dir_scripts/toc_section_FI.do" `matchsum'

* --- Overview ---
file write `matchsum' "<h2>Overview</h2>" _n
file write `matchsum' `"<p class=meta><b>Model: parametric partner matching</b> - a bivariate normal distribution of two gaps between a newly matched man and woman: the age gap (man minus woman, dagDifference) and the gap in predicted hourly wage (man minus woman, predictedWageDifference). 10_parametric_matching_process_FI.do estimates its five parameters (two means, two variances, the covariance) as sample moments; unlike scripts 01-09 it fits no regression model (no e(b)/e(V)).</p>"' _n
* FI adaptation (2026-12-11, tiinasav): how Java uses the parameters, read
* from Parameters.java, Person.java (setMarriageTargets), UnionMatching.java
* and SimPathsModel.java (unionMatchingMethod).
file write `matchsum' `"<p class=meta><b>In SimPathsFI (Java):</b> Parameters.java reads scenario_parametricMatching.xlsx (sheet Parameters) into wageAndAgeDifferentialMultivariateNormalDistribution. With the matching method Parametric or ParametricNoRegion (SimPathsModel.unionMatchingMethod, default ParametricNoRegion), every man looking for a partner draws a desired age gap and every woman a desired gap in full-time hourly earnings potential from it (Person.setMarriageTargets). UnionMatching scores each man-woman pair by the squared distance of the pair's actual age gap from the man's draw plus that of the actual earnings gap from the woman's draw, and matches the pairs with the lowest scores; a pair farther than AGE_DIFFERENCE_INITIAL_BOUND or POTENTIAL_EARNINGS_DIFFERENCE_INITIAL_BOUND from the draws is not matched.</p>"' _n
file write `matchsum' `"<ul class=meta>"' _n
file write `matchsum' `"<li>Loads $dir_reg_data/${country}-_pooled_ipop2.dta - 08_reg_wages_FI.do's own Heckman-predicted-wage output (do-call order enforced by 00_master_regression_estimates_FI.do).</li>"' _n
file write `matchsum' `"<li>Flags newMarriage (a within-person switch from no partner to a partner between consecutive waves) and keeps individuals aged ${age_form_partnership}+ (the simulation's minimum partnership-formation age). newMarriage is also 1 when the previous wave is not observed - see <a href="#newpart">New partnerships or first panel wave</a>.</li>"' _n
file write `matchsum' `"<li>Merges each newly-partnered man (dgn==1) to his female partner (dgn==0) in the same wave/household, then computes the age difference (dagDifference) and predicted-wage difference (predictedWageDifference) between the two.</li>"' _n
file write `matchsum' `"<li>Computes the mean, variance and covariance of these two differentials, plus their raw and small-sample (Bessel) corrected correlation - the parameters of a bivariate normal distribution used to draw partner age/wage gaps in the simulation.</li>"' _n
file write `matchsum' `"</ul>"' _n
file write `matchsum' `"<p class=meta>Output is written to scenario_parametricMatching.xlsx (sheet Parameters) in $dir_reg_out - mean_dag_diff, mean_wage_diff, var_dag_diff, var_wage_diff and cov_dag_wage_diff. The corrected correlation is displayed (di) during the run but not currently written to the xlsx; it is captured in the table below for reference.</p>"' _n

* --- Model summary table ---
file write `matchsum' "<h2>Model summary: the parameters</h2>" _n
file write `matchsum' `"<p class=meta>One row per computed summary statistic, exactly as recorded during the last run of 10_parametric_matching_process_FI.do. Since this script fits no formal model (moment calculation only - no e(b)/e(V)), N is the same analysis-sample size throughout, and the Chi2/Log-lik/Max eigenvalue/Min-Max ratio columns are always <b>N/A - not applicable for this model type</b> (kept here only for layout consistency with the other nine scripts' own tables, none of which is this script's own health check - there simply is no such check to run for a moment calculation). For what to actually look at in these numbers from SimPaths's own perspective, see the "Models overview" tab on the index page.</p>"' _n

local modeltype_ParametricMatching "moment calculation (no e(b)/e(V))"

* FI adaptation (2026-08-19, tiinasav): collapsed "Variables" glossary for
* the Sample if-condition column, at the user's request - same <details>
* pattern already used for each model's own regressor glossary (see
* 01B_reg_education_summary_FI.do's own "Variables (E1a)" etc.), but placed
* next to the Model summary table itself rather than down by an effect-size
* table, since here it explains the SAMPLE column, not a model's regressors
* (script 10 has none of the latter - see the Explanatory variables section
* below). Definitions traced from data_construction/FI/02_create_variables_FI.do's
* own gen/rename/label var statements and this script's own gen statements
* (dagDifference/predictedWageDifference/newMarriage), not re-derived here.
file write `matchsum' "<details><summary>Variables (Sample if-condition)</summary><ul>" _n
file write `matchsum' `"<li><b>dag</b> - age (stm minus birth year).</li>"' _n
file write `matchsum' `"<li><b>dgn</b> - gender: 0 Female, 1 Male.</li>"' _n
file write `matchsum' `"<li><b>newMarriage</b> - indicator: has a partner this wave (idpartner&gt;0) who they did not have last wave (l.idpartner&lt;=0 or missing) - a newly formed partnership.</li>"' _n
file write `matchsum' `"<li><b>idpartner</b> - unique cross-wave identifier of the person's partner (missing or &lt;=0 if none).</li>"' _n
file write `matchsum' `"<li><b>stm</b> - interview year (the survey wave).</li>"' _n
file write `matchsum' `"<li><b>dagDifference</b> - dag minus the partner's own dag (age gap between the two newly matched partners).</li>"' _n
file write `matchsum' `"<li><b>predictedWageDifference</b> - predictedWage minus the partner's own predictedWage (Heckman-predicted hourly wage gap, from 08_reg_wages_FI.do's own output).</li>"' _n
file write `matchsum' "</ul></details>" _n

file write `matchsum' `"<p class=wbhint>Source: diag_10_regression_summary_FI.dta ($dir_reg_data); the underlying matching parameters are also written to scenario_parametricMatching.xlsx, sheet Parameters.</p>"' _n

local diagfile "$dir_reg_data/diag_10_regression_summary_FI.dta"
capture use "`diagfile'", clear
if _rc != 0 {
    file write `matchsum' `"<p class=missing-note>diag_10_regression_summary_FI.dta not found in $dir_reg_data - run 10_parametric_matching_process_${cc}.do first to populate this table.</p>"' _n
}
else if _N == 0 {
    file write `matchsum' `"<p class=missing-note>diag_10_regression_summary_FI.dta exists but has no rows - the script ran but its own frame-append step may have errored before completing.</p>"' _n
}
else {
    * FI adaptation (2026-08-18, tiinasav): switched this colgroup from the
    * shared col.narrow(60px)/col.wide(auto) classes to explicit per-column
    * percentage widths, at the user's request - the generic 60px "narrow"
    * badly mid-word-wrapped this table's own longer content ("Process" =
    * "ParametricMatching" every row, "Model type" badge = "moment
    * calculation (no e(b)/e(V))", "Statistic" values up to
    * "corr_bessel_corrected_rho"), while Chi2/Log-lik/Max eigenvalue/Min-Max
    * ratio are always "-" for this script (see the p.meta note above) and
    * so need far less than 60px each. Same fix, same rationale as
    * index_FI.do's own "Models overview" table colgroup - scoped to only
    * this table's own colgroup, not the shared classes themselves.
    file write `matchsum' `"<table><colgroup><col style="width:9%"><col style="width:26%"><col style="width:6%"><col style="width:13%"><col style="width:7%"><col style="width:5%"><col style="width:5%"><col style="width:6%"><col style="width:6%"><col style="width:20%"><col style="width:10%"></colgroup>"' _n
    * FI adaptation (2026-08-19, tiinasav): "Sample" -> "Sample if-condition",
    * at the user's request - matches 01B/05B/08B's own header exactly for
    * the same column (the if_condition value plays the identical role: the
    * analysis-sample restriction). "Command" is kept as its own, genuinely
    * different label rather than matching those scripts' "Full spec
    * (e(cmdline))" - this column holds a plain Stata command
    * (spec_cmdline, e.g. "corr dagDifference predictedWageDifference,
    * cov"), not an e(cmdline) value, since script 10 fits no e(b)/e(V)
    * model to have one; labelling it "e(cmdline)" would be factually wrong.
    file write `matchsum' `"<thead><tr><th>Process</th><th>Model type</th><th class=r>N</th><th>Statistic</th><th class=r>Value</th><th class=r>Chi2</th><th class=r>Log-lik</th><th class=r>Max eigenvalue</th><th class=r>Min/Max ratio</th><th>Sample if-condition</th><th>Command</th></tr></thead><tbody>"' _n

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

        local v_maxeig = "—"
        if !missing(stability_max_eig[`i']) local v_maxeig = string(stability_max_eig[`i'], "%9.2e")

        local v_minratio = "—"
        if !missing(stability_min_ratio[`i']) local v_minratio = string(stability_min_ratio[`i'], "%9.2e")

        * FI adaptation (2026-08-03, tiinasav): if_condition/spec_cmdline are
        * free-text (a sample description and a literal Stata command
        * respectively) that may contain "&", "<", ">" - escape the three
        * HTML-special characters before writing, "&" first, exactly as
        * 01B_reg_education_summary_FI.do does for its own equivalent
        * columns (this logic is copied verbatim from there).
        local v_ifcond = if_condition[`i']
        local v_ifcond = subinstr("`v_ifcond'", "&", "&amp;", .)
        local v_ifcond = subinstr("`v_ifcond'", "<", "&lt;", .)
        local v_ifcond = subinstr("`v_ifcond'", ">", "&gt;", .)

        local v_spec = spec_cmdline[`i']
        local v_spec = subinstr("`v_spec'", "&", "&amp;", .)
        local v_spec = subinstr("`v_spec'", "<", "&lt;", .)
        local v_spec = subinstr("`v_spec'", ">", "&gt;", .)

        * FI adaptation (2026-12-11, tiinasav): the model's name under the
        * process, and a note on the two rows Java does not read.
        local v_pname "`v_process'"
        if "`v_process'" == "ParametricMatching" local v_pname "ParametricMatching<br><span class=sm>bivariate normal: age gap and wage gap</span>"
        if inlist("`v_fitname'", "corr_raw_rho", "corr_bessel_corrected_rho") local v_fitname "`v_fitname'<br><span class=sm>not in the xlsx: Java uses the covariance</span>"
        file write `matchsum' `"<tr><td>`v_pname'</td><td><span class="badge badge-model">`v_modeltype'</span></td><td class=r>`v_n'</td><td>`v_fitname'</td><td class=r>`v_fitval'</td><td class=r>`v_chi2'</td><td class=r>`v_ll'</td><td class=r>`v_maxeig'</td><td class=r>`v_minratio'</td><td class=mono>`v_ifcond'</td><td class=mono>`v_spec'</td></tr>"' _n
    }
    file write `matchsum' "</tbody></table>" _n
}

/* ============================================================
   COUPLE-LEVEL SECTIONS (diag_10_couples_FI.dta)
   ============================================================ */
* FI adaptation (2026-12-11, tiinasav): result statistics and validation
* from the couple-level sample that 10_parametric_matching_process_FI.do
* saves (user request 2026-12-11: the report had no result statistics or
* validation). Each section shows a note instead if the file is missing,
* e.g. after a run of 10 older than this change.

* pm10_fmt: c_local <name> = the value in format <fmt>, or a dash if missing
capture program drop pm10_fmt
program define pm10_fmt
    args lname val fmt
    if `"`val'"' == "" | `"`val'"' == "." {
        c_local `lname' "&ndash;"
    }
    else {
        c_local `lname' = strtrim(string(`val', "`fmt'"))
    }
end
* pm10_pval: as pm10_fmt for a p-value, "<0.001" for the smallest
capture program drop pm10_pval
program define pm10_pval
    args lname val
    if `"`val'"' == "" | `"`val'"' == "." {
        c_local `lname' "&ndash;"
    }
    else if `val' < 0.001 {
        c_local `lname' "&lt;0.001"
    }
    else {
        c_local `lname' = strtrim(string(`val', "%6.3f"))
    }
end

local cfile "$dir_reg_data/diag_10_couples_FI.dta"
local have_c = 0
capture confirm file "`cfile'"
if _rc == 0 {
    use "`cfile'", clear
    capture confirm variable stm newm_prevobs dag dagPartner dagDifference predictedWageDifference
    if _rc == 0 & _N > 1 local have_c = 1
}
local c_missing `"<p class=missing-note>diag_10_couples_FI.dta not found in $dir_reg_data, or older than this report - rerun 10_parametric_matching_process_FI.do to fill this section.</p>"'
if `have_c' {
    * 08 stores stm as year - 2000; the tables show the calendar year
    quietly replace stm = stm + 2000 if stm < 100
}


* --- New partnerships or first panel wave ---
file write `matchsum' `"<h2 id=newpart>New partnerships or first panel wave</h2>"' _n
if !`have_c' {
    file write `matchsum' `"`c_missing'"' _n
}
else {
    * g 0: all couples (the parameters), 1: previous wave observed, 2: not
    forvalues g = 0/2 {
        local gc ""
        if `g' == 1 local gc "if newm_prevobs == 1"
        if `g' == 2 local gc "if newm_prevobs == 0"
        quietly count `gc'
        local gN_`g' = r(N)
        foreach k in ma va mw vw cv ro am af {
            local g`k'_`g' = .
        }
        if `gN_`g'' > 1 {
            quietly summarize dagDifference `gc'
            local gma_`g' = r(mean)
            local gva_`g' = r(Var)
            quietly summarize predictedWageDifference `gc'
            local gmw_`g' = r(mean)
            local gvw_`g' = r(Var)
            quietly corr dagDifference predictedWageDifference `gc', cov
            local gcv_`g' = r(cov_12)
            quietly corr dagDifference predictedWageDifference `gc'
            local gro_`g' = r(rho)
            quietly summarize dag `gc'
            local gam_`g' = r(mean)
            quietly summarize dagPartner `gc'
            local gaf_`g' = r(mean)
        }
    }
    file write `matchsum' `"<div class=warnbox><b>Check the sample.</b> newMarriage (inherited unchanged from PL) is 1 when a man has a partner in this wave and either had none in the previous wave or <b>has no row in the previous wave</b>. In the rotating panel no one has a row before their first wave, so a couple that may have lived together for years counts as newly matched in its first wave. Only the second row below is a partnership formed between two observed waves. The parameters in the xlsx come from all couples (the first row). Restricting them to the second row would change scenario_parametricMatching.xlsx and is a separate decision; it is not done here.</div>"' _n
    file write `matchsum' `"<table class=auto><thead><tr><th>Couples</th><th class=r>N</th><th class=r>Share %</th><th class=r>Age gap: mean</th><th class=r>Age gap: variance</th><th class=r>Wage gap: mean</th><th class=r>Wage gap: variance</th><th class=r>Covariance</th><th class=r>Correlation</th><th class=r>Mean age, man</th><th class=r>Mean age, woman</th></tr></thead><tbody>"' _n
    local glab_0 "All couples of the sample (used for the parameters)"
    local glab_1 "Previous wave observed, no partner then: partnership formed between the waves"
    local glab_2 "Previous wave not observed: first panel wave or a gap"
    forvalues g = 0/2 {
        local gsh = .
        if `gN_0' > 0 local gsh = 100 * `gN_`g'' / `gN_0'
        pm10_fmt c1 `gN_`g'' "%12.0fc"
        pm10_fmt c2 `gsh' "%5.1f"
        pm10_fmt c3 `gma_`g'' "%6.2f"
        pm10_fmt c4 `gva_`g'' "%7.2f"
        pm10_fmt c5 `gmw_`g'' "%7.2f"
        pm10_fmt c6 `gvw_`g'' "%8.2f"
        pm10_fmt c7 `gcv_`g'' "%7.2f"
        pm10_fmt c8 `gro_`g'' "%6.3f"
        pm10_fmt c9 `gam_`g'' "%5.1f"
        pm10_fmt c10 `gaf_`g'' "%5.1f"
        local rcl ""
        if `g' == 0 local rcl " class=pool"
        file write `matchsum' `"<tr`rcl'><td>`glab_`g''</td><td class=r>`c1'</td><td class=r>`c2'</td><td class=r>`c3'</td><td class=r>`c4'</td><td class=r>`c5'</td><td class=r>`c6'</td><td class=r>`c7'</td><td class=r>`c8'</td><td class=r>`c9'</td><td class=r>`c10'</td></tr>"' _n
    }
    file write `matchsum' `"</tbody></table><p class=meta>Gaps are man minus woman: age in years, wage in the unit of 08's predicted hourly wage (pred_hourly_wage). Variances and the covariance as in the xlsx (sample moments). If the second and third rows differ clearly, the parameters describe existing couples more than new ones.</p>"' _n
}


* --- Distribution of the gaps ---
file write `matchsum' `"<h2 id=dist>Distribution of the gaps</h2>"' _n
if !`have_c' {
    file write `matchsum' `"`c_missing'"' _n
}
else {
    file write `matchsum' `"<p class=meta>All couples of the parameters (the first row above). Man minus woman: age in years, wage in the unit of 08's predicted hourly wage.</p>"' _n
    file write `matchsum' `"<table class=auto><thead><tr><th>Gap</th><th class=r>N</th><th class=r>Mean</th><th class=r>SD</th><th class=r>Min</th><th class=r>p1</th><th class=r>p5</th><th class=r>p25</th><th class=r>Median</th><th class=r>p75</th><th class=r>p95</th><th class=r>p99</th><th class=r>Max</th><th class=r>Skewness</th><th class=r>Kurtosis</th></tr></thead><tbody>"' _n
    local vlist "dagDifference predictedWageDifference"
    local vl_1 "Age gap (years)"
    local vl_2 "Wage gap (predicted hourly wage)"
    local vf_1 "%6.2f"
    local vf_2 "%7.2f"
    forvalues i = 1/2 {
        local v : word `i' of `vlist'
        quietly summarize `v', detail
        foreach k in N mean sd min max p1 p5 p25 p50 p75 p95 p99 skewness kurtosis {
            local d`i'_`k' = r(`k')
        }
        file write `matchsum' `"<tr><td>`vl_`i''</td>"'
        pm10_fmt cc1 `d`i'_N' "%12.0fc"
        file write `matchsum' `"<td class=r>`cc1'</td>"'
        foreach k in mean sd min p1 p5 p25 p50 p75 p95 p99 max {
            pm10_fmt cc1 `d`i'_`k'' "`vf_`i''"
            file write `matchsum' `"<td class=r>`cc1'</td>"'
        }
        pm10_fmt cc1 `d`i'_skewness' "%6.2f"
        pm10_fmt cc2 `d`i'_kurtosis' "%6.2f"
        file write `matchsum' `"<td class=r>`cc1'</td><td class=r>`cc2'</td></tr>"' _n
    }
    file write `matchsum' "</tbody></table>" _n
    * shares by the sign of the gap
    quietly count
    local nall = r(N)
    quietly count if dagDifference >= 0.5
    local s_mo = 100 * r(N) / `nall'
    quietly count if abs(dagDifference) < 0.5
    local s_sa = 100 * r(N) / `nall'
    quietly count if dagDifference <= -0.5
    local s_wo = 100 * r(N) / `nall'
    quietly count if predictedWageDifference > 0
    local s_mw = 100 * r(N) / `nall'
    pm10_fmt c1 `s_mo' "%5.1f"
    pm10_fmt c2 `s_sa' "%5.1f"
    pm10_fmt c3 `s_wo' "%5.1f"
    pm10_fmt c4 `s_mw' "%5.1f"
    file write `matchsum' `"<p class=meta>The man is older in <b>`c1' %</b> of the couples, the partners are of the same age in <b>`c2' %</b> and the woman is older in <b>`c3' %</b>. The man's predicted hourly wage is higher in <b>`c4' %</b>. Skewness 0 and kurtosis 3 are the values of a normal distribution.</p>"' _n
}


* --- Tests for model ---
file write `matchsum' `"<h2 id=tests>Tests for model: does a normal distribution fit?</h2>"' _n
if !`have_c' {
    file write `matchsum' `"`c_missing'"' _n
}
else {
    file write `matchsum' `"<p class=meta>SimPathsFI draws the gaps from a normal distribution with the means and variances above. The first table compares the observed quantiles with those of that normal distribution, the second the shares within 1, 2 and 3 standard deviations of the mean with the normal 68.3 %, 95.4 % and 99.7 %. With thousands of couples the formal test (sktest) rejects normality for even small departures, so the quantiles tell more about whether the simulated gaps look like the observed ones. A Q-Q plot follows the straight line where the distribution is normal.</p>"' _n
    file write `matchsum' `"<table class=auto><thead><tr><th>Gap</th><th>Quantiles</th><th class=r>p1</th><th class=r>p5</th><th class=r>p25</th><th class=r>p50</th><th class=r>p75</th><th class=r>p95</th><th class=r>p99</th></tr></thead><tbody>"' _n
    forvalues i = 1/2 {
        file write `matchsum' `"<tr><td rowspan=2>`vl_`i''</td><td>observed</td>"'
        foreach q in 1 5 25 50 75 95 99 {
            pm10_fmt cc1 `d`i'_p`q'' "`vf_`i''"
            file write `matchsum' `"<td class=r>`cc1'</td>"'
        }
        file write `matchsum' `"</tr><tr><td>normal (mean, SD as above)</td>"'
        foreach q in 1 5 25 50 75 95 99 {
            local nq = `d`i'_mean' + invnormal(`q' / 100) * `d`i'_sd'
            pm10_fmt cc1 `nq' "`vf_`i''"
            file write `matchsum' `"<td class=r>`cc1'</td>"'
        }
        file write `matchsum' "</tr>" _n
    }
    file write `matchsum' "</tbody></table>" _n
    file write `matchsum' `"<table class=auto><thead><tr><th>Gap</th><th class=r>Within 1 SD % (normal 68.3)</th><th class=r>Within 2 SD % (normal 95.4)</th><th class=r>Within 3 SD % (normal 99.7)</th><th class=r>sktest p: skewness</th><th class=r>sktest p: kurtosis</th><th class=r>sktest p: joint</th></tr></thead><tbody>"' _n
    forvalues i = 1/2 {
        local v : word `i' of `vlist'
        file write `matchsum' `"<tr><td>`vl_`i''</td>"'
        forvalues k = 1/3 {
            quietly count if abs(`v' - `d`i'_mean') <= `k' * `d`i'_sd'
            local wk = 100 * r(N) / `d`i'_N'
            pm10_fmt cc1 `wk' "%5.1f"
            file write `matchsum' `"<td class=r>`cc1'</td>"'
        }
        local ps = .
        local pk = .
        local pj = .
        capture quietly sktest `v'
        if _rc == 0 {
            local ps = r(P_skew)
            local pk = r(P_kurt)
            local pj = r(P_chi2)
        }
        pm10_pval cc1 `ps'
        pm10_pval cc2 `pk'
        pm10_pval cc3 `pj'
        file write `matchsum' `"<td class=r>`cc1'</td><td class=r>`cc2'</td><td class=r>`cc3'</td></tr>"' _n
    }
    file write `matchsum' "</tbody></table>" _n
    * normal Q-Q plots
    capture quietly qnorm dagDifference, title("Age gap: normal Q-Q plot", size(medium)) ///
        ytitle("Observed age gap (years)") xtitle("Normal quantile") graphregion(color(white)) name(pm10_qq1, replace)
    capture graph export "$dir_reg_out/graphs/matching_age_diff_qnorm_`cc'.png", replace width(900)
    capture quietly qnorm predictedWageDifference, title("Wage gap: normal Q-Q plot", size(medium)) ///
        ytitle("Observed wage gap") xtitle("Normal quantile") graphregion(color(white)) name(pm10_qq2, replace)
    capture graph export "$dir_reg_out/graphs/matching_wage_diff_qnorm_`cc'.png", replace width(900)
    local qqf_1 "graphs/matching_age_diff_qnorm_`cc'.png"
    local qqf_2 "graphs/matching_wage_diff_qnorm_`cc'.png"
    forvalues i = 1/2 {
        if fileexists("$dir_reg_out/`qqf_`i''") {
            file write `matchsum' `"<figure><img src="`qqf_`i''" alt="`vl_`i'': normal Q-Q plot"><figcaption>`vl_`i'': normal Q-Q plot (source: `qqf_`i'')</figcaption></figure>"' _n
        }
        else {
            file write `matchsum' `"<p class=missing-note>`qqf_`i'' could not be made (graph export failed).</p>"' _n
        }
    }
}


* --- Year by year, and the external validation ---
file write `matchsum' `"<h2 id=years>Year by year</h2>"' _n
if !`have_c' {
    file write `matchsum' `"`c_missing'"' _n
    file write `matchsum' `"<div class=extval><h2 id=extval><span class=extval-badge>External validation</span> Age gap compared with Statistics Finland's marriages</h2>`c_missing'</div>"' _n
}
else {
    file write `matchsum' `"<p class=meta>The parameters are pooled over all waves. The table and the charts show whether the gaps stay stable over the years (an internal check, like the year-fit diagnostic of the other reports). Wave t is the EU-SILC survey year; the partnership began between the interviews of waves t-1 and t. 95 % confidence intervals from the mean and SD of the wave. The dotted line is the pooled mean of the parameters.</p>"' _n
    preserve
        gen byte pm10_one = 1
        gen double pm10_ddnew = dagDifference if newm_prevobs == 1
        collapse (sum) n = pm10_one n_prev = newm_prevobs ///
            (mean) ma = dagDifference ma_new = pm10_ddnew mw = predictedWageDifference am = dag af = dagPartner ///
            (sd) sa = dagDifference sw = predictedWageDifference, by(stm)
        sort stm
        gen double lo_a = ma - 1.96 * sa / sqrt(n)
        gen double hi_a = ma + 1.96 * sa / sqrt(n)
        gen double lo_w = mw - 1.96 * sw / sqrt(n)
        gen double hi_w = mw + 1.96 * sw / sqrt(n)
        * Statistics Finland's marriages in year t-1 (00A globals)
        gen double sf_m = .
        gen double sf_f = .
        forvalues i = 1/`=_N' {
            local yy = stm[`i'] - 1
            if "${statfin_marr_age_m_`yy'}" != "" & "${statfin_marr_age_f_`yy'}" != "" {
                quietly replace sf_m = ${statfin_marr_age_m_`yy'} in `i'
                quietly replace sf_f = ${statfin_marr_age_f_`yy'} in `i'
            }
        }
        gen double sf_gap = sf_m - sf_f
        quietly count if sf_gap < .
        local n_sf = r(N)

        * charts; the external series is violet and dashed (CLAUDE.md)
        local sfplot ""
        local sflegend ""
        if `n_sf' > 0 {
            local sfplot `"(connected sf_gap stm, lcolor("124 58 237") mcolor("124 58 237") msymbol(D) lpattern(dash))"'
            local sflegend `"4 "StatFin 121m marriages, year t-1""'
        }
        capture noisily twoway (rcap lo_a hi_a stm, lcolor("44 62 80")) ///
            (connected ma stm, lcolor("44 62 80") mcolor("44 62 80") msymbol(O)) ///
            (connected ma_new stm, lcolor("100 116 139") mcolor("100 116 139") msymbol(Oh) lpattern(shortdash)) ///
            `sfplot', ///
            yline(`gma_0', lpattern(dot) lcolor(gs8)) ///
            legend(order(2 "EU-SILC, all couples (95 % CI)" 3 "EU-SILC, previous wave observed" `sflegend') cols(1) size(small)) ///
            ytitle("Age gap, man minus woman (years)") xtitle("EU-SILC wave (t)") ///
            title("Age gap of the couples by wave", size(medium)) graphregion(color(white)) name(pm10_ya, replace)
        capture graph export "$dir_reg_out/graphs/matching_age_gap_by_year_`cc'.png", replace width(1000)
        capture noisily twoway (rcap lo_w hi_w stm, lcolor("44 62 80")) ///
            (connected mw stm, lcolor("44 62 80") mcolor("44 62 80") msymbol(O)), ///
            yline(`gmw_0', lpattern(dot) lcolor(gs8)) ///
            legend(order(2 "EU-SILC, all couples (95 % CI)") size(small)) ///
            ytitle("Wage gap, man minus woman") xtitle("EU-SILC wave (t)") ///
            title("Predicted wage gap of the couples by wave", size(medium)) graphregion(color(white)) name(pm10_yw, replace)
        capture graph export "$dir_reg_out/graphs/matching_wage_gap_by_year_`cc'.png", replace width(1000)

        * table by wave
        file write `matchsum' `"<table class=auto><thead><tr><th>Wave t</th><th class=r>Couples</th><th class=r>of which previous wave observed</th><th class=r>Age gap: mean (SD)</th><th class=r>Age gap, previous wave observed</th><th class=r>Wage gap: mean (SD)</th><th class=r>Mean age, man</th><th class=r>Mean age, woman</th></tr></thead><tbody>"' _n
        forvalues i = 1/`=_N' {
            local yr = stm[`i']
            pm10_fmt c1 `=n[`i']' "%12.0fc"
            pm10_fmt c2 `=n_prev[`i']' "%12.0fc"
            pm10_fmt c3 `=ma[`i']' "%6.2f"
            pm10_fmt c4 `=sa[`i']' "%6.2f"
            pm10_fmt c5 `=ma_new[`i']' "%6.2f"
            pm10_fmt c6 `=mw[`i']' "%7.2f"
            pm10_fmt c7 `=sw[`i']' "%7.2f"
            pm10_fmt c8 `=am[`i']' "%5.1f"
            pm10_fmt c9 `=af[`i']' "%5.1f"
            file write `matchsum' `"<tr><td>`yr'</td><td class=r>`c1'</td><td class=r>`c2'</td><td class=r>`c3' (`c4')</td><td class=r>`c5'</td><td class=r>`c6' (`c7')</td><td class=r>`c8'</td><td class=r>`c9'</td></tr>"' _n
        }
        pm10_fmt c1 `gN_0' "%12.0fc"
        pm10_fmt c2 `gN_1' "%12.0fc"
        pm10_fmt c3 `gma_0' "%6.2f"
        pm10_fmt c4 `=sqrt(`gva_0')' "%6.2f"
        pm10_fmt c5 `gma_1' "%6.2f"
        pm10_fmt c6 `gmw_0' "%7.2f"
        pm10_fmt c7 `=sqrt(`gvw_0')' "%7.2f"
        pm10_fmt c8 `gam_0' "%5.1f"
        pm10_fmt c9 `gaf_0' "%5.1f"
        file write `matchsum' `"<tr class=pool><td>All waves</td><td class=r>`c1'</td><td class=r>`c2'</td><td class=r>`c3' (`c4')</td><td class=r>`c5'</td><td class=r>`c6' (`c7')</td><td class=r>`c8'</td><td class=r>`c9'</td></tr>"' _n
        file write `matchsum' "</tbody></table>" _n
        local yf_1 "graphs/matching_age_gap_by_year_`cc'.png"
        local yc_1 "Age gap of the couples by wave"
        local yf_2 "graphs/matching_wage_gap_by_year_`cc'.png"
        local yc_2 "Predicted wage gap of the couples by wave"
        forvalues k = 1/2 {
            if fileexists("$dir_reg_out/`yf_`k''") {
                file write `matchsum' `"<figure style="max-width:520px"><img src="`yf_`k''" alt="`yc_`k''"><figcaption>`yc_`k'' (source: `yf_`k'')</figcaption></figure>"' _n
            }
            else {
                file write `matchsum' `"<p class=missing-note>`yf_`k'' could not be made (graph export failed).</p>"' _n
            }
        }

        * external validation: the age gap against StatFin 121m (CLAUDE.md
        * "External validation colour")
        file write `matchsum' `"<div class=extval><h2 id=extval><span class=extval-badge>External validation</span> Age gap compared with Statistics Finland's marriages</h2>"' _n
        file write `matchsum' `"<p class=meta>Statistics Finland, StatFin 121m (Avioliiton solmineet iän ja aikaisemman siviilisäädyn mukaan, 2006-2025): the mean age of the men and of the women who married a spouse of the other sex in year t-1; their difference is the mean age gap within the couples (approximately: a spouse living abroad is not counted). The concepts differ: EU-SILC counts every new co-residential partnership, most of them cohabitations, while marriages include couples who have lived together before. Mean ages are therefore not expected to agree; the age gap should be of the same size. A difference of more than 1 year from the EU-SILC gap of all couples is highlighted. The figures are 00A's statfin_marr_age_m_YYYY and statfin_marr_age_f_YYYY; extract in input_processing/source_data_external/partnership/.</p>"' _n
        if `n_sf' == 0 {
            file write `matchsum' `"<p class=missing-note>No StatFin 121m year matches the waves t-1 of this sample (globals statfin_marr_age_m_YYYY / _f_YYYY not set - run 00A_master_conditions_FI.do).</p>"' _n
        }
        else {
            file write `matchsum' `"<table class=auto><thead><tr><th>Wave t</th><th class=r>Couples</th><th class=r>EU-SILC: mean age, man</th><th class=r>EU-SILC: mean age, woman</th><th class=r>EU-SILC: age gap, all couples</th><th class=r>EU-SILC: age gap, previous wave observed</th><th class=ext>StatFin year</th><th class=ext>StatFin: mean age, men</th><th class=ext>StatFin: mean age, women</th><th class=ext>StatFin: age gap</th><th class=ext>EU-SILC all minus StatFin</th></tr></thead><tbody>"' _n
            forvalues i = 1/`=_N' {
                local yr = stm[`i']
                local yy = `yr' - 1
                pm10_fmt c1 `=n[`i']' "%12.0fc"
                pm10_fmt c2 `=am[`i']' "%5.1f"
                pm10_fmt c3 `=af[`i']' "%5.1f"
                pm10_fmt c4 `=ma[`i']' "%6.2f"
                pm10_fmt c5 `=ma_new[`i']' "%6.2f"
                pm10_fmt c6 `=sf_m[`i']' "%5.1f"
                pm10_fmt c7 `=sf_f[`i']' "%5.1f"
                pm10_fmt c8 `=sf_gap[`i']' "%6.2f"
                local dif = ma[`i'] - sf_gap[`i']
                pm10_fmt c9 `dif' "%6.2f"
                local fcl "extr"
                if `dif' < . & abs(`dif') > 1 local fcl "extflag"
                file write `matchsum' `"<tr><td>`yr'</td><td class=r>`c1'</td><td class=r>`c2'</td><td class=r>`c3'</td><td class=r>`c4'</td><td class=r>`c5'</td><td class=extr>`yy'</td><td class=extr>`c6'</td><td class=extr>`c7'</td><td class=extr>`c8'</td><td class=`fcl'>`c9'</td></tr>"' _n
            }
            * pooled row: EU-SILC pooled moments, StatFin mean over the
            * matched years
            quietly summarize sf_m
            local sfm_all = r(mean)
            quietly summarize sf_f
            local sff_all = r(mean)
            quietly summarize sf_gap
            local sfg_all = r(mean)
            local dif = `gma_0' - `sfg_all'
            pm10_fmt c1 `gN_0' "%12.0fc"
            pm10_fmt c2 `gam_0' "%5.1f"
            pm10_fmt c3 `gaf_0' "%5.1f"
            pm10_fmt c4 `gma_0' "%6.2f"
            pm10_fmt c5 `gma_1' "%6.2f"
            pm10_fmt c6 `sfm_all' "%5.1f"
            pm10_fmt c7 `sff_all' "%5.1f"
            pm10_fmt c8 `sfg_all' "%6.2f"
            pm10_fmt c9 `dif' "%6.2f"
            local fcl "extr"
            if `dif' < . & abs(`dif') > 1 local fcl "extflag"
            file write `matchsum' `"<tr class=pool><td>All waves</td><td class=r>`c1'</td><td class=r>`c2'</td><td class=r>`c3'</td><td class=r>`c4'</td><td class=r>`c5'</td><td class=extr>mean of years</td><td class=extr>`c6'</td><td class=extr>`c7'</td><td class=extr>`c8'</td><td class=`fcl'>`c9'</td></tr>"' _n
            file write `matchsum' "</tbody></table>" _n
        }
        file write `matchsum' "</div>" _n
    restore
}


* --- Explanatory variables, effect sizes and word clouds ---
* FI adaptation (2026-08-04, tiinasav): at the user's request, for
* consistency with the equivalent section now added to every other
* regression_estimates/FI summary (01B-09B) - but this script genuinely has
* no regressors/coefficients to show, unlike those (see the Overview
* section above and this script's own header note: no e(b)/e(V), only
* sample moments), so a short explanatory note replaces the per-regressor
* table used elsewhere.
* FI adaptation (2026-12-11, tiinasav): the word clouds of the other reports
* (wordcloud_section_FI.do) need coefficients too, so the note covers them.
file write `matchsum' "<h2>Explanatory variables, effect sizes and word clouds</h2>" _n
file write `matchsum' `"<p class=meta>Not applicable to this model. 10_parametric_matching_process_FI.do fits no regression model, so there are no explanatory variables, coefficients or z-values, and nothing for a word cloud (the other reports size the words by |z| of the coefficients). The model's content is the five parameters in the Model summary, and its fit is checked in the sections above: the distribution of the gaps, the normal fit, the years and Statistics Finland's marriages.</p>"' _n


* --- Diagnostic images ---
* FI adaptation (2026-08-03, tiinasav): linked with plain relative
* filenames (graphs/xxx.png), same portability convention as
* data_construction/FI's own diagnostic images and 01B's own images - see
* CLAUDE.md. Each PNG is guarded with fileexists() since 10 may not have
* (fully) run yet.
file write `matchsum' "<h2>Diagnostic graphs</h2>" _n
file write `matchsum' `"<p class=meta>Distribution of the age and predicted-wage differentials between newly matched partners, within the final analysis sample - a quick sanity check that the bivariate normal parameters above are being fit on a sensible-looking distribution, not a formal test.</p>"' _n

local imgfile1 "graphs/matching_age_diff_`cc'.png"
local imgcap1  "Age difference of newly matched partners (dag - dagPartner)"
local imgfile2 "graphs/matching_wage_diff_`cc'.png"
local imgcap2  "Predicted wage difference of newly matched partners"

forvalues k = 1/2 {
    if fileexists("$dir_reg_out/`imgfile`k''") == 0 {
        file write `matchsum' `"<p class=missing-note>`imgfile`k'' not found - run 10_parametric_matching_process_${cc}.do to generate it.</p>"' _n
    }
    else {
        file write `matchsum' `"<figure><img src="`imgfile`k''" alt="`imgcap`k''"><figcaption>`imgcap`k'' (source: `imgfile`k'')</figcaption></figure>"' _n
    }
}

file write `matchsum' "</body></html>" _n
file close `matchsum'

display "Parametric matching summary saved to:"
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
