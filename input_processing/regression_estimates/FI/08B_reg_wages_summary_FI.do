/*******************************************************************************
* PROJECT:              SimPathsFI
* DO-FILE NAME:         08B_reg_wages_summary_FI.do
* DESCRIPTION:          Builds wages_summary_FI.html - a standalone summary
* 						report for 08_reg_wages_FI.do: an Overview of the
* 						Heckman two-step wage/selection design and why there
* 						are four separate models, a table of each model's own
* 						N/RMSE/sample if-condition/full spec (read from
* 						diag_08_regression_summary_FI.dta), and the predicted-
* 						hourly-wage diagnostic histograms 08_reg_wages_FI.do
* 						exports as PNGs.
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
* 		02_create_variables_FI.do) and in this same directory's own
* 		01B_reg_education_summary_FI.do (for 01_reg_education_FI.do), whose
* 		overall shape this file copies. This page becomes one tab of
* 		regression_estimates/FI/index_FI.do, the same way education_summary_FI.html
* 		becomes a tab of that same index.
*
* 		Unlike 01_reg_education_FI.do, this script's parent (08_reg_wages_FI.do)
* 		has no eigenvalue/VCV stability check (verified: no "matrix symeigen"
* 		call anywhere in that file) - so this report shows an RMSE column
* 		(already computed and displayed by 08_reg_wages_FI.do for each of its
* 		four models, and already written to reg_RMSE.xlsx) in place
* 		of 01B's stability-check columns.
*
* 		HOW TO RUN
* 		----------
* 		Option A - automatically, at the end of 08_reg_wages_FI.do (which
* 		calls this file right after its own "cap log close"), so this report
* 		always reflects the latest run - no manual step required.
*
* 		Option B - standalone, any time during development: run
* 		00_master_regression_estimates_FI.do's directory-setup section and
* 		00A_master_conditions_FI.do first in this Stata session (sets
* 		dir_reg_out/dir_reg_data/dir_scripts/country), then run this file directly. The
* 		CONFIGURATION section below checks these globals are present and
* 		stops with a clear error if not.
*
* 		Degrades gracefully: if diag_08_regression_summary_FI.dta or any of
* 		the PNGs don't exist yet (08 hasn't been (fully) run), the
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
   WRITE wages_summary_FI.html
   ============================================================ */
local outfile "$dir_reg_out/wages_summary_${country}.html"
cap file close wagesum
if fileexists("`outfile'") shell rm "`outfile'"

tempname wagesum
file open `wagesum' using "`outfile'", write replace

file write `wagesum' `"<!DOCTYPE html><html lang=en><head><meta charset=utf-8>"' _n
file write `wagesum' `"<title>SimPathsFI 08: Wages Summary</title>"' _n
file write `wagesum' "<style>" _n
file write `wagesum' "body{font-family:system-ui,-apple-system,Segoe UI,Roboto,sans-serif;margin:0;padding:1.2rem 1.5rem;color:#212529;background:#fff}" _n
file write `wagesum' "h1{font-size:1.3rem;margin:0 0 1rem}" _n
file write `wagesum' "h2{font-size:1.05rem;margin:1.2rem 0 .5rem}" _n
file write `wagesum' ".meta{font-size:12px;color:#555;max-width:900px}" _n
file write `wagesum' "table{border-collapse:collapse;font-size:12px;width:100%;table-layout:fixed}" _n
file write `wagesum' "th,td{padding:5px 8px;border:1px solid #dee2e6;text-align:left;vertical-align:top;word-wrap:break-word}" _n
file write `wagesum' "th{background:#2c3e50;color:#fff;font-weight:500}" _n
file write `wagesum' "td.r,th.r{text-align:right;font-variant-numeric:tabular-nums;width:70px}" _n
file write `wagesum' "td.mono{font-family:ui-monospace,Consolas,monospace;font-size:11px}" _n
file write `wagesum' "col.narrow{width:60px} col.num{width:88px} col.modeltype{width:120px} col.wide{width:auto}" _n
file write `wagesum' ".missing-note{color:#c0392b;font-size:13px}" _n
* FI adaptation (2026-09-07, tiinasav): |z|>1.96 row highlight for the
* effect-size tables below, keyed on the z-statistic since this table has
* no p-value column (see the section's own note on why). At the user's
* request, split into two directional classes rather than
* 01B_reg_education_summary_FI.do's own single pale-yellow tr.sig (P<0.05)
* convention: a significant POSITIVE coefficient gets a pale blue
* background, a significant NEGATIVE one a pale red/pink background - so
* the sign of the effect reads at a glance, not just its significance.
* This is the shared convention for every model in this report (and any
* future one that adds the same z-based highlight) - see the row-class
* logic below, applied identically to the wage- and selection-equation
* tables for all four W1fa/W1ma/W1fb/W1mb models.
file write `wagesum' "tr.sig-pos td{background:#dbeafe}" _n
file write `wagesum' "tr.sig-neg td{background:#fee2e2}" _n
* FI adaptation (2026-08-04, tiinasav): .badge/.badge-model for the new
* "Model type" column - see 01B_reg_education_summary_FI.do's own note.
file write `wagesum' ".badge{display:inline-block;padding:.15rem .5rem;border-radius:4px;font-size:11px;font-weight:600;white-space:nowrap}" _n
file write `wagesum' ".badge-model{background:#e0e7ff;color:#3730a3}" _n
file write `wagesum' "details{margin:.4rem 0 1rem}" _n
file write `wagesum' "summary{cursor:pointer;font-weight:600;color:#1d4ed8;font-size:12px}" _n
file write `wagesum' "details ul{margin:.4rem 0 0;padding-left:1.1rem;font-size:12px;color:#333}" _n
file write `wagesum' "details li{margin-bottom:.15rem}" _n
file write `wagesum' ".wbhint{font-size:11px;color:#555;margin:.3rem 0 .8rem}" _n
file write `wagesum' ".banner{border-radius:10px;margin:-1.2rem -1.5rem 1.5rem;padding:1.1rem 1.5rem;background:linear-gradient(115deg,#fff7ed 0%,#f9e6eb 20%,#f6e4f0 40%,#efe7f4 60%,#e9eaf8 80%,#dfe9f8 100%);color:#1e293b;box-shadow:0 1px 3px rgba(0,0,0,.08);border:1px solid #f0e4d3}" _n
file write `wagesum' ".banner h1{margin:0}" _n
file write `wagesum' "figure{display:inline-block;margin:.5rem 1rem 1rem 0;max-width:420px}" _n
file write `wagesum' "figure img{max-width:100%;border:1px solid #dee2e6;border-radius:4px}" _n
file write `wagesum' "figcaption{font-size:11px;color:#555;margin-top:.2rem}" _n
* FI adaptation (2026-11-24, tiinasav): external validation styling,
* CLAUDE.md "External validation colour" (the same in every 0XB report).
file write `wagesum' ".extval{background:#f5f3ff;border:1px solid #ddd6fe;border-left:5px solid #7c3aed;border-radius:8px;padding:.4rem 1rem .8rem;margin:1.4rem 0}" _n
file write `wagesum' ".extval-badge{display:inline-block;background:#7c3aed;color:#fff;font-size:11px;font-weight:600;border-radius:999px;padding:1px 9px;margin-right:8px;vertical-align:2px}" _n
file write `wagesum' "th.ext{background:#6d28d9;text-align:right} td.extr{background:#ede9fe;text-align:right;font-variant-numeric:tabular-nums} td.extflag{background:#c4b5fd;color:#3b0764;font-weight:700;text-align:right;font-variant-numeric:tabular-nums}" _n
file write `wagesum' "tr.catstart td{border-top:3px solid #2c3e50}" _n
file write `wagesum' ".pct{color:#6b7280;font-size:11px}" _n
file write `wagesum' "</style>" _n
file write `wagesum' "</head><body>" _n

file write `wagesum' `"<div class=banner><h1>08: Wages (W1fa / W1ma / W1fb / W1mb)</h1></div>"' _n
file write `wagesum' `"<p class=meta>Generated: `ts'</p>"' _n
* FI adaptation (2026-09-25, tiinasav): run time of 08_reg_wages_FI.do, from the global
* rt_secs_re08 it sets right before calling this report.
if "${rt_secs_re08}" != "" {
    local rt_s = ${rt_secs_re08}
    local rt_txt "`rt_s' s"
    if `rt_s' >= 60 local rt_txt = trim(string(`rt_s' / 60, "%9.1f")) + " min (`rt_s' s)"
    file write `wagesum' `"<p class=meta>Run time of 08_reg_wages_FI.do: <b>`rt_txt'</b>.</p>"' _n
}

* FI adaptation (2026-12-11, tiinasav): list of the sections with links at
* the top of the page (user request 2026-12-11), as in 11B. toc_section_FI.do
* fills it from this page's own headings.
do "$dir_scripts/toc_section_FI.do" `wagesum'

* --- Overview ---
file write `wagesum' "<h2>Overview</h2>" _n
file write `wagesum' `"<p class=meta>08_reg_wages_FI.do estimates the wage parameters SimPathsFI uses to project each simulated person's potential hourly wage. Wages are estimated with Heckman two-step selection models (heckman ..., select(...) twostep mills(lambda)) on the pooled EU-SILC starting population (${country}_pooled_ipop.dta): the selection equation models the probability of being observed working, and the wage equation - estimated only on the selected subsample, with an inverse-Mills-ratio correction - models the log hourly wage. Four separate models are estimated, split by gender x whether the person was employed in the previous period (the lagged-employment split matters because the employed-last-period wage equation can additionally control for the person's own lagged wage, which is unavailable for those not previously employed):</p>"' _n
file write `wagesum' `"<ul class=meta>"' _n
file write `wagesum' `"<li><b>W1fa</b> - women not employed in the previous period. Wage equation excludes lagged wage.</li>"' _n
file write `wagesum' `"<li><b>W1ma</b> - men not employed in the previous period. Wage equation excludes lagged wage.</li>"' _n
file write `wagesum' `"<li><b>W1fb</b> - women employed in the previous period. Wage equation includes a lagged log-wage control.</li>"' _n
file write `wagesum' `"<li><b>W1mb</b> - men employed in the previous period. Wage equation includes a lagged log-wage control.</li>"' _n
file write `wagesum' `"</ul>"' _n
* FI adaptation (2026-11-25, tiinasav): the sample changes of 2026-11-25. Written after
* the model list, since the overview sentence above ends with a colon that introduces it.
* FI adaptation (2026-11-30, tiinasav): the text follows w08_selfemp_terms (00A).
local w08b_se_txt "The self-employed stay in, with no self-employment term, as Java has no self-employment status"
if "${w08_selfemp_terms}" == "1" local w08b_se_txt "The self-employed stay in; the wage equations include a self-employment dummy and its shifts for part-time and long hours (w08_selfemp_terms = 1), which are left out of reg_wages.xlsx as Java has no self-employment status, so Java predicts every wage as an employee's and the RMSE is the employees'"
file write `wagesum' `"<p class=meta><b>FI sample choice (2026-11-25).</b> Hourly wages below the employees' ${w08_trim_lo_pct}st percentile (all years pooled) are left out of both stages, as measurement errors; most of the lowest wages are the self-employed's. `w08b_se_txt'; the part-time term is by the interview hours, as before. Background: diag_08_ot_test_FI.do (wages_ot_test_FI.html) and the report of the 08 experiments.</p>"' _n
file write `wagesum' `"<p class=meta>Full coefficient/label output for the wage-equation stage is in reg_wages.xlsx (sheets Info/W1fa/W1ma/W1fb/W1mb) and for the selection stage in reg_employmentSelection.xlsx (sheets Info/W1fa-sel/W1ma-sel/W1fb-sel/W1mb-sel), both in $dir_reg_out; each model's own RMSE (sqrt of mean squared residual on its own estimation sample) is also written to reg_RMSE.xlsx; raw per-process dumps are in raw_results/wages/.</p>"' _n
file write `wagesum' `"<p class=meta>Unlike 01_reg_education_FI.do (which reports a VCV eigenvalue stability check per model), this script has no such check - heckman's own two-step estimator does not produce the eigenvalue diagnostics that probit/gologit2 do in this pipeline. The model summary table below therefore reports each model's own RMSE in that column's place instead.</p>"' _n

* --- Model summary table ---
file write `wagesum' "<h2>Model summary</h2>" _n
file write `wagesum' `"<p class=meta>One row per model, exactly as recorded during the last run of 08_reg_wages_FI.do - model type, N, the sample if-condition, the full estimation command, and the RMSE (sqrt of mean squared residual) that script already computes and displays for each model. <b>N/A - not applicable for this model type:</b> unlike 01/03/04/05/06/07/09's own models, none of W1fa/W1ma/W1fb/W1mb has a VCV eigenvalue/stability-check block in this script (no "matrix symeigen" call anywhere in this file), so there is no Status column here and RMSE fills that role instead. For what to actually look at in these numbers from SimPaths's own perspective, see the "Models overview" tab on the index page.</p>"' _n

* FI adaptation (2026-08-04, tiinasav): each diagreg row here already covers
* one full heckman twostep call (wage equation + selection equation
* estimated jointly) - see 08_reg_wages_FI.do's own frame-append note - so
* "heckman twostep" is the single model type for all four processes.
local modeltype_W1fa "heckman twostep"
local modeltype_W1ma "heckman twostep"
local modeltype_W1fb "heckman twostep"
local modeltype_W1mb "heckman twostep"

* FI adaptation (2026-08-19, tiinasav): collapsed "Variables" glossary for
* the Sample if-condition column, at the user's request - same pattern as
* 10B_parametric_matching_process_summary_FI.do's own prototype. Covers the
* variables in W1fa_if_condition/W1ma_if_condition/W1fb_if_condition/
* W1mb_if_condition (00A_master_conditions_FI.do); the age thresholds those
* globals also reference (age_seek_employment, age_force_retire) resolve to
* plain numbers in the if-condition text below, not variable names.
* previouslyWorking is this script's own gen (not from 02_create_variables_FI.do);
* the rest are traced from that file's own gen/rename/label var/label
* define statements.
file write `wagesum' "<details><summary>Variables (Sample if-condition)</summary><ul>" _n
file write `wagesum' `"<li><b>dgn</b> - gender: 0 Female, 1 Male.</li>"' _n
file write `wagesum' `"<li><b>dag</b> - age (stm minus birth year).</li>"' _n
file write `wagesum' `"<li><b>deh_c4</b> - highest education level attained (reverse-coded): 0 na, 1 high, 2 medium, 3 low. This condition excludes na (deh_c4 != 0 below) - see the "deh_c4" entry in the "all four models" glossary further down for what that means for each model's own omitted reference category.</li>"' _n
file write `wagesum' `"<li><b>previouslyWorking</b> (W1fb/W1mb only) - indicator: had a non-missing lagged hourly wage (L1.lwage_hour) - was employed last period.</li>"' _n
file write `wagesum' `"<li><b>flag_deceased</b> - indicator: person has died (excluded from the estimation sample).</li>"' _n
file write `wagesum' "</ul></details>" _n

file write `wagesum' `"<p class=wbhint>Source: diag_08_regression_summary_FI.dta ($dir_reg_data); RMSE figures in this table also appear in reg_RMSE.xlsx.</p>"' _n

local diagfile "$dir_reg_data/diag_08_regression_summary_FI.dta"
capture use "`diagfile'", clear
if _rc != 0 {
    file write `wagesum' `"<p class=missing-note>diag_08_regression_summary_FI.dta not found in $dir_reg_data - run 08_reg_wages_${cc}.do first to populate this table.</p>"' _n
}
else if _N == 0 {
    file write `wagesum' `"<p class=missing-note>diag_08_regression_summary_FI.dta exists but has no rows - the script ran but its own model block(s) may have errored before reaching the frame-append step.</p>"' _n
}
else {
    * FI adaptation (2026-08-03, tiinasav): a diag_08_regression_summary_FI.dta
    * saved by a run of 08_reg_wages_FI.do from BEFORE today's edit (which
    * added the rmse column) won't have it yet - reading such a stale file
    * would otherwise crash the loop below with "rmse not found". Backfill
    * it as missing if not already present, so this report still renders
    * (showing "—" in that column) instead of erroring; re-run
    * 08_reg_wages_FI.do to get real RMSE values.
    capture confirm variable rmse
    if _rc != 0 gen double rmse = .

    file write `wagesum' `"<table><colgroup><col class=narrow><col class=modeltype><col class=narrow><col class=narrow><col class=wide><col class=wide></colgroup>"' _n
    file write `wagesum' `"<thead><tr><th>Process</th><th>Model type</th><th class=r>N</th><th class=r>RMSE</th><th>Sample if-condition</th><th>Full spec (e(cmdline))</th></tr></thead><tbody>"' _n

    local nrows = _N
    forvalues i = 1/`nrows' {
        local v_process = process[`i']
        local v_modeltype = "`modeltype_`v_process''"
        if `"`v_modeltype'"' == "" local v_modeltype "—"

        local v_n = "—"
        if !missing(n[`i']) local v_n = string(n[`i'], "%12.0fc")

        local v_rmse = "—"
        if !missing(rmse[`i']) local v_rmse = string(rmse[`i'], "%9.4f")

        * FI adaptation (2026-08-03, tiinasav): if_condition/spec_cmdline are
        * free-text Stata expressions that routinely contain "&", "<", ">" -
        * writing them into HTML unescaped would corrupt the table (a
        * literal "<" starts what the browser reads as a new tag). Escape
        * the three HTML-special characters before writing; "&" must be
        * replaced first, or the "&amp;"/"&lt;"/"&gt;" just inserted would
        * themselves get their "&" re-escaped on the next subinstr() call.
        * Copied exactly from 01B_reg_education_summary_FI.do - load-bearing.
        local v_ifcond = if_condition[`i']
        local v_ifcond = subinstr("`v_ifcond'", "&", "&amp;", .)
        local v_ifcond = subinstr("`v_ifcond'", "<", "&lt;", .)
        local v_ifcond = subinstr("`v_ifcond'", ">", "&gt;", .)

        local v_spec = spec_cmdline[`i']
        local v_spec = subinstr("`v_spec'", "&", "&amp;", .)
        local v_spec = subinstr("`v_spec'", "<", "&lt;", .)
        local v_spec = subinstr("`v_spec'", ">", "&gt;", .)

        file write `wagesum' `"<tr><td>`v_process'</td><td><span class="badge badge-model">`v_modeltype'</span></td><td class=r>`v_n'</td><td class=r>`v_rmse'</td><td class=mono>`v_ifcond'</td><td class=mono>`v_spec'</td></tr>"' _n
    }
    file write `wagesum' "</tbody></table>" _n
}

* --- Explanatory variables and outcome (effect sizes) ---
* FI adaptation (2026-08-04, tiinasav): at the user's request - see
* 01B_reg_education_summary_FI.do's own note for the full rationale, but
* NOTE the difference for this script specifically: 01-07/09 all capture
* "matrix results = r(table)" (coefficient + std. err. + z/t + p-value + 95%
* CI) for their raw_results/ effect-size dumps, but 08_reg_wages_FI.do's
* heckman twostep calls never did - this was already true in the inherited
* PL original, unrelated to today's heckman_extract() rewrite (entries
* 142-144). There is no separate, richer raw_results/ effect-size sheet to
* fall back to for this script the way there is for 01-07/09.
*
* FI adaptation (2026-09-07, tiinasav): SE and z are nonetheless available
* without any such dump - heckman_extract() already writes each
* regressor's own full covariance row onto reg_wages.xlsx/
* reg_employmentSelection.xlsx's own sheet, starting at column C (see
* 08_reg_wages_FI.do's own header comment on heckman_extract()'s output
* layout); a regressor's own variance is the diagonal element of that
* block, i.e. its own row's entry in ITS OWN column. Reading that
* diagonal - rather than a second, richer dump this model family has
* never had - is what the per-model code below now does, at the user's
* request (previously this table showed the point estimate only, per the
* "keep REGRESSOR COEFFICIENT" line this replaces).
* FI adaptation (2026-11-24, tiinasav): a plain-language explanation of the
* selection correction (user request 2026-11-24: written for adults, as
* easy to read as a text for 13-15-year-olds).
file write `wagesum' `"<h2 id=mills>Why the wage equations have a selection correction (the "Mills" term)</h2>"' _n
file write `wagesum' `"<div style="font-size:13px;max-width:900px;line-height:1.5">"' _n
file write `wagesum' `"<p><b>The problem.</b> We can only see the hourly wage of people who work. But the people who work are not a random group. Some people would earn a lot and therefore take a job. Others would earn little and stay at home, study or retire. If we used only the workers to learn how wages depend on age, education and so on, we could get the wrong answer for everyone else - and the model needs a wage for everyone, also for those who do not work now.</p>"' _n
file write `wagesum' `"<p><b>The fix (Heckman's method) works in two steps.</b></p><ol>"' _n
file write `wagesum' `"<li><b>Who works?</b> First the model estimates how likely each person is to work. This is the <i>selection equation</i> (the tables marked &quot;selection&quot; below, and reg_employmentSelection.xlsx).</li>"' _n
file write `wagesum' `"<li><b>One extra number per person.</b> From that likelihood the model computes a number called the <i>inverse Mills ratio</i>. It is close to zero for a person who was almost sure to work, and larger for a person who was unlikely to work but works anyway. It measures how &quot;unusual&quot; it is that we see this person's wage at all.</li>"' _n
file write `wagesum' `"<li><b>The wage equation uses it.</b> The wage equation gets this number as one more explanatory variable. Its coefficient (called <i>lambda</i>, written <code>InverseMillsRatio</code> in reg_wages.xlsx) tells how much the wages we see are pulled up or down by who chooses to work.</li></ol>"' _n
file write `wagesum' `"<p><b>What our estimates say.</b> Lambda is negative in all four equations (table below). In plain words: among people with the same age, education, health and region, those who are in work earn a little less per hour than the wage equation alone would suggest. So if the correction is left out, the predicted wage of people in work comes out a few per cent too high. In the test of the income year 2021 (diag_08_ot_test_FI.do, run 24 November 2026), the predicted median hourly wage of all employed was 8 % above Statistics Finland's figure without the correction and 2 % above with it; for full-time employees 6 % above without it and 1 % below with it.</p>"' _n
* FI adaptation (2026-11-24, tiinasav): the size of the correction in each
* equation, from 08_reg_wages_FI.do (fi08_mills, diag_08_mills_FI.dta).
capture use "$dir_reg_data/diag_08_mills_FI.dta", clear
if _rc != 0 | _N == 0 {
    file write `wagesum' `"<p class=missing-note>diag_08_mills_FI.dta not found in $dir_reg_data - 08_reg_wages_FI.do of 2026-11-24 or later writes it.</p>"' _n
}
else {
    sort row
    local ml_date = run_date[1]
    file write `wagesum' `"<table><thead><tr><th>Equation</th><th class=r>N employed</th><th class=r>N not employed</th><th class=r>lambda (SE)</th><th class=r>z</th><th class=r>rho</th><th class=r>sigma</th><th class=r>Mills ratio, employed</th><th class=r>Mills ratio, not employed</th><th class=r>Effect on the wage, employed</th><th class=r>Effect on the wage, not employed</th></tr></thead><tbody>"' _n
    forvalues i = 1/`=_N' {
        local z = .
        if !missing(se_lam[`i']) & se_lam[`i'] > 0 local z = lam[`i'] / se_lam[`i']
        local cls ""
        if !missing(`z') & abs(`z') > 1.96 local cls = cond(lam[`i'] > 0, " class=sig-pos", " class=sig-neg")
        local row = "<tr`cls'><td>" + model[`i'] + "</td>"
        local row = "`row'<td class=r>" + string(n_sel[`i'], "%9.0fc") + "</td><td class=r>" + string(n_nonsel[`i'], "%9.0fc") + "</td>"
        local row = "`row'<td class=r>" + string(lam[`i'], "%6.3f") + " <span class=pct>(" + string(se_lam[`i'], "%5.3f") + ")</span></td>"
        local row = "`row'<td class=r>" + cond(missing(`z'), "&ndash;", string(`z', "%6.1f")) + "</td>"
        foreach v in rho sigma imr_sel imr_non {
            local row = "`row'<td class=r>" + cond(missing(`v'[`i']), "&ndash;", string(`v'[`i'], "%5.3f")) + "</td>"
        }
        foreach v in eff_sel eff_non {
            local row = "`row'<td class=r>" + cond(missing(`v'[`i']), "&ndash;", string(100 * `v'[`i'], "%5.1f") + " %") + "</td>"
        }
        file write `wagesum' `"`row'</tr>"' _n
    }
    file write `wagesum' "</tbody></table>" _n
    file write `wagesum' `"<p class=meta><b>How to read the table.</b> <b>Employed / not employed</b> = the persons of the estimation sample with and without an observed wage. <b>lambda</b> = the coefficient of the inverse Mills ratio (InverseMillsRatio in reg_wages.xlsx); a red row is significantly negative (|z| &gt; 1.96). <b>rho</b> = the correlation of the unobserved parts of the selection and the wage equation (heckman twostep: lambda / sigma, cut at &plusmn;1); <b>sigma</b> = the standard deviation of the wage equation's error, the size of the random draw Java adds. <b>Mills ratio</b> = the average of the person's own ratio (normal density over normal distribution of the selection score, as Person.getInverseMillsRatio). <b>Effect on the wage</b> = the average of exp(lambda &times; ratio) &minus; 1, the change the correction makes to the hourly wage. Java adds the same correction to the potential wage of people not in work: their ratio is larger, so their potential wage is lowered more. This matters for the labour supply model, whose hours alternatives use this wage also for people who do not work now. Run `ml_date'.</p>"' _n
}
file write `wagesum' `"<p><b>How the simulation uses it.</b> Java does the same two steps every year: it computes each person's inverse Mills ratio from the selection equation (Person.getInverseMillsRatio) and multiplies it by the InverseMillsRatio coefficient of reg_wages.xlsx. If that row is missing, Java simply leaves the correction out.</p>"' _n
file write `wagesum' `"<p><b>Status in FI.</b> Until 24 November 2026 the InverseMillsRatio row was missing from FI's reg_wages.xlsx, although Poland's file has it on all four sheets: Stata names the equation of lambda &quot;/mills&quot; (with a slash), and 08_reg_wages_FI.do looked for &quot;mills&quot;. 08_reg_wages_FI.do now exports it. The predictions of this report (the validation sections and the predicted-wage graphs) always included the correction, as they come from Stata&#39;s own prediction (ycond): they show the wage Java computes once the row is in use. Copy the new reg_wages.xlsx to input/FI/ before a simulation run; the labour supply pipeline (add_wage08_FI.do) then also adds the correction to the wage of the hours alternatives, as Java does.</p>"' _n
file write `wagesum' "</div>" _n

file write `wagesum' "<h2>Explanatory variables and outcome (effect sizes)</h2>" _n
file write `wagesum' `"<p class=meta>Per-regressor coefficient, standard error, and z-statistic for each model's wage equation and selection equation, read directly from reg_wages.xlsx and reg_employmentSelection.xlsx: SE is the square root of that regressor's own variance in the covariance block heckman_extract() writes on the same sheet (see note above), and z = b / SE. A blank SE/z means that regressor's own variance was exactly 0 (SE undefined). P-value/95% CI are not shown here (not requested) - derive them from z the usual way if needed (p = 2*(1-normal(abs(z))), CI = b &plusmn; 1.96*SE). Rows with |z| &gt; 1.96 (significant at the conventional 5% two-sided level) are highlighted - blue for a significant positive coefficient, red for a significant negative one. Each table is followed by a bar chart of its own coefficients (same blue/red/grey convention, grey for a coefficient that is not significant) and, for the selection equation, an FI-vs-PL z-value comparison.</p>"' _n

* FI adaptation (2026-08-04, tiinasav): one shared glossary for all four
* W1fa/W1ma/W1fb/W1mb processes, at the user's request - moved to before the
* four models' own tables (also at the user's request), so the reader
* learns what each regressor means before meeting it in any of them. The
* wage/selection
* equation regressors are almost entirely the same set across all four (only
* the sample split and the presence/absence of L1.lwage_hour/L1les_c3
* differ, noted inline below), so a single combined list avoids repeating
* the same ~12 entries four times over.
* FI adaptation (2026-08-04, tiinasav): unlike 01-07/09 (which read r(table)'s
* own row stripe, rendered with Stata's raw "1L."-style lag+level notation),
* this table's labels come from heckman_extract()'s own cleanup code (see
* 08_reg_wages_FI.do's own header comment on that function) - it already
* replaces "." with "_" and "#" with "_" before writing the label, so these
* labels never show Stata's raw ts-operator/level notation to begin with.
file write `wagesum' `"<p class=wbhint>Variable types: an indicator is Stata's own term (help fvvarlist) for a 0/1 variable representing one level of a factor - a name ending in a category label (e.g. deh_c4's own Low/Medium/High part) is one of these. A factor is the underlying multi-level categorical variable a set of indicators are drawn from; the model's own "Variables" glossary below gives the full level set for every factor it uses, right alongside the plain description of every other regressor. Everything else (dag, dagsq, real_wage_growth) is continuous - a genuine numeric measurement, not a category.</p>"' _n

file write `wagesum' "<details><summary>Variables (all four models)</summary><ul>" _n
file write `wagesum' `"<li><b>lwage_hour</b> (outcome, continuous, wage equation) - log gross hourly wage.</li>"' _n
file write `wagesum' `"<li><b>L1.lwage_hour</b> (continuous, wage equation only, W1fb/W1mb only) - own log hourly wage lagged one year (unavailable for W1fa/W1ma, who were not employed last period).</li>"' _n
file write `wagesum' `"<li><b>dag / dagsq</b> (continuous) - age / age squared.</li>"' _n
* FI adaptation (2026-09-08, tiinasav): corrected the omitted-reference
* claim and added the actual numeric coding, at the user's request after
* they noticed the table/chart rows below are labelled by NUMBER (e.g.
* "2_deh_c4", "3_deh_c4") with no key tying that back to Na/Low/Medium/High.
* Coding is data_construction/FI/02_create_variables_FI.do's own "label
* define deh_c4 3 low 2 medium 1 high 0 na" - so "2_deh_c4" = Medium,
* "3_deh_c4" = Low, etc. The previous text claimed W1ma/W1fb/W1mb default
* to base=Na, but every one of these four models' own sample if-condition
* excludes Na already (deh_c4 != 0 - see the "Sample if-condition"
* variables note above), so Na has zero frequency in any of their
* estimation samples and Stata's own default base (the lowest CODED LEVEL
* PRESENT in-sample) falls through to High (1) regardless - the same
* level W1fa's own explicit "ib1.deh_c4" forces. All four models therefore
* share the same effective omitted reference, High, whether by explicit
* ib1. or Stata's own default.
file write `wagesum' `"<li><b>deh_c4</b> (factor, 4 levels: 0 na, 1 high, 2 medium, 3 low) - own education level. Na (0) is excluded from every one of these four models' own estimation sample by their shared if-condition (deh_c4 != 0), so the effective omitted reference is High (1) in all four - whether via W1fa's own explicit "ib1.deh_c4" or the other three models' Stata-default base (which, with Na absent from the sample, falls through to the same level). Table/chart rows below are labelled by Stata's own auto-generated dummy names, e.g. "2_deh_c4" = Medium, "3_deh_c4" = Low.</li>"' _n
file write `wagesum' `"<li><b>deh_c4#c.dag</b> (interaction) - interaction letting the age effect differ by education level.</li>"' _n
file write `wagesum' `"<li><b>dhe</b> (factor, 5 levels) - self-rated health: Poor (base), Fair, Good, VeryGood, Excellent.</li>"' _n
// FI adaptation (2026-09-04, tiinasav): drgn1 restored to 4 NUTS2012 groups,
// numbered to match EUROMOD's own donor-file region variable - was 3.
file write `wagesum' `"<li><b>drgn1</b> (factor, 4 levels) - region of residence: 1 L&auml;nsi-Suomi (FI19, base), 2 Helsinki-Uusimaa (FI1B), 3 Etel&auml;-Suomi (FI18/FI1C), 4 Pohjois- ja It&auml;-Suomi (FI13/FI1A/FI1D).</li>"' _n
// FI adaptation (2026-10-07, tiinasav): pt follows fi_hrs_cat_cutoffs (08).
local fi_pt_max : word 1 of ${fi_hrs_cat_cutoffs}
file write `wagesum' `"<li><b>pt</b> (indicator, wage equation only) - works part-time: FI's first hours category, 1-`fi_pt_max' weekly hours (the hours Java treats as part-time: its Pt compares the category's representative hours, 17 for FI, with 25).</li>"' _n
file write `wagesum' `"<li><b>real_wage_growth</b> (continuous, wage equation only) - aggregate real wage-growth index for the calendar year.</li>"' _n
file write `wagesum' `"<li><b>y2020 / y2021</b> (indicators) - year dummies for 2020 and 2021.</li>"' _n
file write `wagesum' `"<li><b>L1les_c3</b> (factor: les_c3, 3 levels, selection equation only, W1fa/W1ma only) - own employment status lagged one year: Employed (base), Student, NotEmployed.</li>"' _n
file write `wagesum' `"<li><b>mar</b> (indicator, selection equation only, lagged) - in a partnership; used as an exclusion restriction (affects selection into employment but not the wage itself).</li>"' _n
file write `wagesum' `"<li><b>child</b> (indicator, selection equation only, lagged) - has any children; also an exclusion restriction.</li>"' _n
file write `wagesum' "</ul></details>" _n


local effect_process1 "W1fa"
local effect_outcome1 "lwage_hour (women not employed last period)"
local effect_process2 "W1ma"
local effect_outcome2 "lwage_hour (men not employed last period)"
local effect_process3 "W1fb"
local effect_outcome3 "lwage_hour (women employed last period)"
local effect_process4 "W1mb"
local effect_outcome4 "lwage_hour (men employed last period)"

* FI adaptation (2026-12-10, tiinasav): the histograms of the predicted values
* are drawn here from the saved sample files (before: in 08_reg_wages_FI.do, so a
* standalone run of this report showed old figures).
do "$dir_scripts/pred_hist_FI.do" "Female_NPW_sample" "pred_hourly_wage" "in_sample_fnpw == 1" "W1fa: predicted hourly wage (not employed women)" "Predicted hourly wage" "" "w1fa_predicted_wage_`cc'.png"
do "$dir_scripts/pred_hist_FI.do" "Male_NPW_sample" "pred_hourly_wage" "in_sample_mnpw == 1" "W1ma: predicted hourly wage (not employed men)" "Predicted hourly wage" "" "w1ma_predicted_wage_`cc'.png"
do "$dir_scripts/pred_hist_FI.do" "Female_PW_sample" "pred_hourly_wage" "in_sample_fpw == 1" "W1fb: predicted hourly wage (employed women)" "Predicted hourly wage" "" "w1fb_predicted_wage_`cc'.png"
do "$dir_scripts/pred_hist_FI.do" "Male_PW_sample" "pred_hourly_wage" "in_sample_mpw == 1" "W1mb: predicted hourly wage (employed men)" "Predicted hourly wage" "" "w1mb_predicted_wage_`cc'.png"
* FI adaptation (2026-08-04, tiinasav): moved next to each model's own
* two tables below, at the user's request - see
* 01B_reg_education_summary_FI.do's own note on this same move (08 has no
* per-model effect-size chart of its own to sit next to, since this model
* family has no p-values to colour by - see the "predictor summary chart"
* note further up - so the diagnostic image goes right after each model's
* own wage+selection tables instead).
local imgfile1 "graphs/w1fa_predicted_wage_`cc'.png"
local imgcap1  "W1fa: predicted hourly wage (not employed women)"
local imgfile2 "graphs/w1ma_predicted_wage_`cc'.png"
local imgcap2  "W1ma: predicted hourly wage (not employed men)"
local imgfile3 "graphs/w1fb_predicted_wage_`cc'.png"
local imgcap3  "W1fb: predicted hourly wage (employed women)"
local imgfile4 "graphs/w1mb_predicted_wage_`cc'.png"
local imgcap4  "W1mb: predicted hourly wage (employed men)"

forvalues k = 1/4 {
    file write `wagesum' `"<h3>`effect_process`k'' - outcome: `effect_outcome`k''</h3>"' _n

    * Wage equation
    file write `wagesum' `"<p class=wbhint>Wage equation (reg_wages.xlsx, sheet "`effect_process`k''")</p>"' _n
    * FI adaptation (2026-09-07, tiinasav): predicted-outcome line, at the
    * user's request - what this table's own coefficients actually predict
    * (a continuous wage level here, a binary employment/wage-observed
    * indicator in the selection-equation table below - see that table's
    * own note) got lost once the section header above stopped repeating
    * "outcome: lwage_hour" per table.
    file write `wagesum' `"<p class=wbhint>Predicted outcome: <code>lwage_hour</code> - log gross hourly wage (continuous).</p>"' _n
    capture import excel "$dir_reg_out/reg_wages.xlsx", sheet("`effect_process`k''") clear
    * FI adaptation (2026-09-08, tiinasav): captured into its own local, at
    * the user's request while adding the wage-equation comparison chart
    * below - same "_rc gets overwritten by every later command" lesson
    * already applied to the selection equation's own sel_import_rc.
    local wage_import_rc = _rc
    if `wage_import_rc' != 0 {
        file write `wagesum' `"<p class=missing-note>Sheet "`effect_process`k''" not found in reg_wages.xlsx - run 08_reg_wages_${cc}.do first to populate it.</p>"' _n
    }
    else {
        * FI adaptation (2026-09-07, tiinasav): dropped "firstrow" - several
        * of the VCV block's own column headers (the regressor names
        * themselves, e.g. "2_deh_c4") start with a digit or contain "#"/
        * ".", which firstrow cannot turn into valid Stata variable names.
        * Stata's own default column-letter names (A, B, C, ...) always
        * exist and never collide, whatever a sheet's own text headers say.
        * Layout (unchanged from heckman_extract()'s own output, see
        * 08_reg_wages_FI.do's header comment on it): row 1 is the text
        * header row (skipped below, loop starts at 2); data row i is
        * regressor (i-1), with its point estimate at B[i] and its own
        * variance - the diagonal of the VCV block - at column (i+1) of
        * that SAME row (row i's covariance values start at column C for
        * regressor 1, so regressor (i-1)'s own variance sits (i-1)
        * columns right of C, i.e. column (i-1)+2 = i+1).
        quietly ds
        local allvars `r(varlist)'
        local numvars ""
        foreach v of local allvars {
            if "`v'" != "A" local numvars "`numvars' `v'"
        }
        quietly destring `numvars', replace force

        file write `wagesum' `"<table><colgroup><col class=wide><col class=num><col class=num><col class=num></colgroup>"' _n
        file write `wagesum' `"<thead><tr><th>Explanatory variable</th><th class=r>Coef. (b)</th><th class=r>SE</th><th class=r>z</th></tr></thead><tbody>"' _n
        forvalues i = 2/`=_N' {
            local v_reg = A[`i']
            local v_reg = subinstr("`v_reg'", "&", "&amp;", .)
            local v_reg = subinstr("`v_reg'", "<", "&lt;", .)
            local v_reg = subinstr("`v_reg'", ">", "&gt;", .)

            local b_val = B[`i']
            local v_b = "—"
            if !missing(`b_val') local v_b = string(`b_val', "%9.4f")

            * own-variance column = i+1 (see layout note above)
            local diagidx = `i' + 1
            if `diagidx' <= 26 {
                local diagcol = char(64 + `diagidx')
            }
            else {
                local diagcol = char(64 + int((`diagidx' - 1) / 26)) + char(65 + mod((`diagidx' - 1), 26))
            }
            local var_val = `diagcol'[`i']

            local v_se = "—"
            local v_z  = "—"
            * FI adaptation (2026-09-07, tiinasav): |z|>1.96 row highlight,
            * at the user's request - same tr.sig convention as
            * 01B_reg_education_summary_FI.do's own P<0.05 highlight (see
            * that file's own note), keyed on the z-statistic directly
            * since this table has no p-value column.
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

            file write `wagesum' `"<tr`v_rowcls'><td class=mono>`v_reg'</td><td class=r>`v_b'</td><td class=r>`v_se'</td><td class=r>`v_z'</td></tr>"' _n
        }
        file write `wagesum' "</tbody></table>" _n

        * FI adaptation (2026-09-08, tiinasav): per-regressor coefficient
        * bar chart, at the user's request - same shape as
        * 01B_reg_education_summary_FI.do's own "predictor summary chart"
        * (one horizontal bar per regressor), but colored by the same
        * blue-positive/red-negative significance convention as this
        * table's own row highlight above (01B's own chart instead colors
        * by P<0.05 alone, since it has a real p-value column this table
        * does not - see this section's own note on why). Re-scans the same
        * sheet already in memory rather than re-importing it.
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
            local hb_n = _N
            * FI adaptation (2026-09-10, tiinasav): taller bars + smaller
            * label above 20 bars - fixes HO1's overlapping-labels bug,
            * applied here too for consistency (see
            * 06B_reg_home_ownership_summary_FI.do's own fuller note).
            local hb_lblsize = cond(`hb_n' > 20, "tiny", "vsmall")
            local hb_gh = min(30, max(3.8, `hb_n' * 0.45 + 0.3))
            graph hbar bar_possig bar_negsig bar_ns, over(hbar_lbl, sort(order) label(labsize(`hb_lblsize'))) scale(1.5) ///
                bar(1, color("219 234 254") lcolor("42 120 214")) ///
                bar(2, color("254 226 226") lcolor("220 38 38")) ///
                bar(3, color("229 231 235") lcolor("156 163 175")) ///
                legend(order(1 "Significant, positive" 2 "Significant, negative" 3 "Not significant (|z|<=1.96)") position(6) size(vsmall)) ///
                ytitle("Coefficient (b)") ///
                title("`effect_process`k'' wage equation: coefficient estimates", color("29 78 216") size(medium)) ///
                graphregion(color(white)) plotregion(margin(zero)) ///
                ysize(`hb_gh') xsize(10)
            local hb_file "graphs/`effect_process`k''_wage_effects_`cc'.png"
            capture graph export "$dir_reg_out/`hb_file'", width(2200) replace
            if _rc == 0 {
                file write `wagesum' `"<figure><img src="`hb_file'" alt="`effect_process`k'' wage equation coefficient estimates"><figcaption>Coefficient estimates, `effect_process`k'' wage equation (source: `hb_file')</figcaption></figure>"' _n
            }
        }
        restore
    }

    * FI adaptation (2026-09-08, tiinasav): FI-vs-PL comparison chart for
    * the WAGE equation itself, at the user's request - this section
    * previously only added this chart after the selection-equation table
    * below, leaving the wage equation (this model family's own primary
    * outcome, lwage_hour) without one. Reuses reg_wages.xlsx's own sheet,
    * already imported/destringed above and still in memory (the hbar
    * chart's own preserve/restore, just above, leaves it untouched) - no
    * re-import needed for the FI side; only PL's own reg_wages.xlsx (the
    * real deployed file) is imported fresh, same as the selection
    * equation's own chart below.
    * FI adaptation (2026-09-08, tiinasav): matching is now fully AUTOMATIC
    * (exact string equality on each side's own cleaned regressor name, via
    * Stata's own merge), at the user's request - replaces the earlier
    * hand-typed czw_fi/czw_pl/czw_disp mapping lists. See CLAUDE.md's own
    * updated "Regression Summary Report Design System" section for the
    * full rationale. Point tooltips show each side's own raw regressor
    * name, not a hand-written phrase.
    *
    * FI adaptation (2026-09-08, tiinasav): the Lambda/InverseMillsRatio
    * alias this block used to need here is gone - 08_reg_wages_FI.do's
    * own heckman_extract() now renames the heckman twostep inverse-
    * Mills-ratio term (equation "mills", row name "lambda") to
    * "InverseMillsRatio" itself, at the source, matching both
    * Person.DoublesVariables (Java) and PL's own hand-typed name exactly
    * - so it is now the SAME literal string on both sides already, and
    * automatic matching picks up the pair on its own with no renaming
    * needed in this report at all. See CHANGES_TO_CODE.md for the fuller
    * investigation of why FI's own raw export needed this fix.
    if `wage_import_rc' == 0 {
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
        tempfile czw_fi_data
        quietly save `czw_fi_data'

        * PL side: same computation, on PL's own real deployed reference
        * file (not a dev/training copy).
        capture import excel "$dir_scripts/../../../input/PL/reg_wages.xlsx", ///
            sheet("`effect_process`k''") clear
        if _rc == 0 {
            capture tostring A, replace force
            quietly ds
            local czw_allvars `r(varlist)'
            local czw_numvars ""
            foreach czw_v0 of local czw_allvars {
                if "`czw_v0'" != "A" local czw_numvars "`czw_numvars' `czw_v0'"
            }
            quietly destring `czw_numvars', replace force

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
            merge 1:1 name using `czw_fi_data'
        }
        else {
            use `czw_fi_data', clear
            gen double z_pl = .
            gen byte _merge = 2
        }

        * _merge==3: matched on both sides (plotted). _merge==2: FI only.
        * _merge==1: PL only. Both unmatched lists read straight off
        * _merge, no manual loop needed.
        levelsof name if _merge == 2, local(czw_unmatched_fi) clean
        levelsof name if _merge == 1, local(czw_unmatched_pl) clean
        keep if _merge == 3
        drop _merge
        quietly drop if missing(z_fi) | missing(z_pl)
        rename name lbl

        if _N > 0 {
            gen double t_fi = sign(z_fi) * log10(1 + abs(z_fi))
            gen double t_pl = sign(z_pl) * log10(1 + abs(z_pl))
            summarize t_fi
            local czw_amax = max(abs(r(min)), abs(r(max)))
            summarize t_pl
            local czw_amax = max(`czw_amax', abs(r(min)), abs(r(max))) + 0.15
            local czw_sig = log10(1 + 1.96)

            local czw_w  380
            local czw_h  380
            local czw_ml 46
            local czw_mr 14
            local czw_mt 20
            local czw_mb 34
            local czw_pw = `czw_w' - `czw_ml' - `czw_mr'
            local czw_ph = `czw_h' - `czw_mt' - `czw_mb'

            file write `wagesum' `"<figure><svg viewBox="0 0 `czw_w' `czw_h'" style="max-width:420px" font-family="system-ui,-apple-system,Segoe UI,sans-serif">"' _n
            file write `wagesum' `"<style>.czw-ax{stroke:#c3c2b7;stroke-width:1}.czw-sig{stroke:#c3c2b7;stroke-width:1;stroke-dasharray:2 3}.czw-ref{stroke:#989691;stroke-width:1.5;stroke-dasharray:5 4}.czw-tick{fill:#898781;font-size:9px}.czw-lab{fill:#52514e;font-size:10.5px}.czw-pt-pos{fill:#2a78d6;stroke:#ffffff;stroke-width:1.5;cursor:pointer}.czw-pt-neg{fill:#dc2626;stroke:#ffffff;stroke-width:1.5;cursor:pointer}.czw-pt-ns{fill:#9ca3af;stroke:#ffffff;stroke-width:1.5;cursor:pointer}.czw-title{fill:#1d4ed8;font-size:12px;font-weight:600}</style>"' _n
            file write `wagesum' `"<text class="czw-title" x="`czw_ml'" y="12" text-anchor="start">`effect_process`k'': FI vs. PL z-values</text>"' _n

            foreach czw_t in 0 `czw_sig' -`czw_sig' {
                local czw_frac = (`czw_t' + `czw_amax') / (2*`czw_amax')
                local czw_px = string(`czw_ml' + `czw_frac'*`czw_pw', "%9.1f")
                local czw_py = string(`czw_mt' + `czw_ph' - `czw_frac'*`czw_ph', "%9.1f")
                local czw_y1 = string(`czw_mt', "%9.1f")
                local czw_y2 = string(`czw_mt' + `czw_ph', "%9.1f")
                local czw_x1 = string(`czw_ml', "%9.1f")
                local czw_x2 = string(`czw_ml' + `czw_pw', "%9.1f")
                local czw_cls "czw-sig"
                if `czw_t' == 0 local czw_cls "czw-ax"
                file write `wagesum' `"<line class="`czw_cls'" x1="`czw_px'" y1="`czw_y1'" x2="`czw_px'" y2="`czw_y2'"/>"' _n
                file write `wagesum' `"<line class="`czw_cls'" x1="`czw_x1'" y1="`czw_py'" x2="`czw_x2'" y2="`czw_py'"/>"' _n
            }

            local czw_d_x1 = string(`czw_ml', "%9.1f")
            local czw_d_y1 = string(`czw_mt' + `czw_ph', "%9.1f")
            local czw_d_x2 = string(`czw_ml' + `czw_pw', "%9.1f")
            local czw_d_y2 = string(`czw_mt', "%9.1f")
            file write `wagesum' `"<line class="czw-ref" x1="`czw_d_x1'" y1="`czw_d_y1'" x2="`czw_d_x2'" y2="`czw_d_y2'"/>"' _n

            foreach czw_zt in 0 1 2 5 10 20 50 100 200 {
                local czw_tt = log10(1 + `czw_zt')
                local czw_signs "1"
                if `czw_zt' > 0 local czw_signs "1 -1"
                foreach czw_sg of local czw_signs {
                    local czw_t = `czw_sg' * `czw_tt'
                    local czw_lblnum "`czw_zt'"
                    if `czw_sg' < 0 local czw_lblnum "-`czw_zt'"
                    local czw_frac = (`czw_t' + `czw_amax') / (2*`czw_amax')
                    local czw_px = `czw_ml' + `czw_frac'*`czw_pw'
                    local czw_py = `czw_mt' + `czw_ph' - `czw_frac'*`czw_ph'

                    local czw_pxs = string(`czw_px', "%9.1f")
                    local czw_ty1 = string(`czw_mt' + `czw_ph', "%9.1f")
                    local czw_ty2 = string(`czw_mt' + `czw_ph' + 3, "%9.1f")
                    local czw_tyl = string(`czw_mt' + `czw_ph' + 11, "%9.1f")
                    file write `wagesum' `"<line class="czw-ax" x1="`czw_pxs'" y1="`czw_ty1'" x2="`czw_pxs'" y2="`czw_ty2'"/>"' _n
                    file write `wagesum' `"<text class="czw-tick" x="`czw_pxs'" y="`czw_tyl'" text-anchor="middle">`czw_lblnum'</text>"' _n

                    local czw_pys = string(`czw_py', "%9.1f")
                    local czw_tx1 = string(`czw_ml' - 3, "%9.1f")
                    local czw_tx2 = string(`czw_ml', "%9.1f")
                    local czw_txl = string(`czw_ml' - 6, "%9.1f")
                    local czw_pysl = string(`czw_py' + 3, "%9.1f")
                    file write `wagesum' `"<line class="czw-ax" x1="`czw_tx1'" y1="`czw_pys'" x2="`czw_tx2'" y2="`czw_pys'"/>"' _n
                    file write `wagesum' `"<text class="czw-tick" x="`czw_txl'" y="`czw_pysl'" text-anchor="end">`czw_lblnum'</text>"' _n
                }
            }

            local czw_xt_x = string(`czw_ml' + `czw_pw'/2, "%9.1f")
            local czw_xt_y = string(`czw_h' - 4, "%9.1f")
            file write `wagesum' `"<text class="czw-lab" x="`czw_xt_x'" y="`czw_xt_y'" text-anchor="middle">PL z-value</text>"' _n
            local czw_yt_y = string(`czw_mt' + `czw_ph'/2, "%9.1f")
            file write `wagesum' `"<text class="czw-lab" x="10" y="`czw_yt_y'" text-anchor="middle" transform="rotate(-90 10 `czw_yt_y')">FI z-value</text>"' _n

            forvalues i = 1/`=_N' {
                local czw_lbl_v = lbl[`i']
                local czw_lbl_v = subinstr("`czw_lbl_v'", "&", "&amp;", .)
                local czw_lbl_v = subinstr("`czw_lbl_v'", "<", "&lt;", .)
                local czw_lbl_v = subinstr("`czw_lbl_v'", ">", "&gt;", .)

                local czw_frac_x = (t_pl[`i'] + `czw_amax') / (2*`czw_amax')
                local czw_px = string(`czw_ml' + `czw_frac_x'*`czw_pw', "%9.1f")
                local czw_frac_y = (t_fi[`i'] + `czw_amax') / (2*`czw_amax')
                local czw_py = string(`czw_mt' + `czw_ph' - `czw_frac_y'*`czw_ph', "%9.1f")

                local czw_zfi_s = string(z_fi[`i'], "%9.2f")
                local czw_zpl_s = string(z_pl[`i'], "%9.2f")

                local czw_ptcls "czw-pt-ns"
                if abs(z_fi[`i']) > 1.96 {
                    if z_fi[`i'] > 0 local czw_ptcls "czw-pt-pos"
                    else local czw_ptcls "czw-pt-neg"
                }

                file write `wagesum' `"<circle class="`czw_ptcls'" cx="`czw_px'" cy="`czw_py'" r="5"><title>`czw_lbl_v': FI z=`czw_zfi_s', PL z=`czw_zpl_s'</title></circle>"' _n
            }

            file write `wagesum' "</svg>" _n

            local czw_fi_disp = subinstr(trim("`czw_unmatched_fi'"), "&", "&amp;", .)
            local czw_fi_disp = subinstr("`czw_fi_disp'", "<", "&lt;", .)
            local czw_fi_disp = subinstr("`czw_fi_disp'", ">", "&gt;", .)
            if `"`czw_fi_disp'"' == "" local czw_fi_disp "(none)"
            local czw_pl_disp = subinstr(trim("`czw_unmatched_pl'"), "&", "&amp;", .)
            local czw_pl_disp = subinstr("`czw_pl_disp'", "<", "&lt;", .)
            local czw_pl_disp = subinstr("`czw_pl_disp'", ">", "&gt;", .)
            if `"`czw_pl_disp'"' == "" local czw_pl_disp "(none)"
            local czw_cap "Hover a point for its own variable name and exact z-values. Point color reflects FI's own coefficient: blue = significant (|z|&gt;1.96) positive, red = significant negative, grey = not significant. Dashed line = 1:1 (y=x); dotted lines = 0 and the +/-1.96 significance boundary on each axis. Source: reg_wages.xlsx vs. input/PL/reg_wages.xlsx. Regressors are matched automatically by exact name - not included in the comparison (differing name, threshold structure, or country-only regressor) - FI: `czw_fi_disp'; PL: `czw_pl_disp'. 'InverseMillsRatio' is heckman's own correction term for the wage equation, compensating for the fact that selection into having an observed wage (see the predicted-outcome note above) is not random."
            file write `wagesum' `"<figcaption>`czw_cap'</figcaption></figure>"' _n
        }
    }

    * Selection equation
    file write `wagesum' `"<p class=wbhint>Selection equation (reg_employmentSelection.xlsx, sheet "`effect_process`k''-sel")</p>"' _n
    * FI adaptation (2026-09-07, tiinasav): predicted-outcome line, at the
    * user's request. This equation's own outcome is NOT lwage_hour itself
    * (that is the wage equation's own outcome, above) - it is the binary
    * event of lwage_hour being OBSERVED at all: is this person employed
    * and reporting a wage this year (1) or not (0). heckman's own selection
    * equation is the probit driving that indicator, corrected for by the
    * wage equation's own inverse-Mills-ratio term above.
    file write `wagesum' `"<p class=wbhint>Predicted outcome: binary indicator - is <code>lwage_hour</code> observed this year, i.e. is the person employed and reporting a wage (1) or not (0).</p>"' _n
    capture import excel "$dir_reg_out/reg_employmentSelection.xlsx", sheet("`effect_process`k''-sel") clear
    * FI adaptation (2026-09-07, tiinasav): captured into its own local -
    * _rc gets overwritten by every command that runs after this one
    * (Stata updates it after each command, not just inside capture), and
    * the comparison-chart block below needs to know THIS import's own
    * outcome, not whatever the last command before it happened to return.
    local sel_import_rc = _rc
    if `sel_import_rc' != 0 {
        file write `wagesum' `"<p class=missing-note>Sheet "`effect_process`k''-sel" not found in reg_employmentSelection.xlsx - run 08_reg_wages_${cc}.do first to populate it.</p>"' _n
    }
    else {
        * FI adaptation (2026-09-07, tiinasav): same SE/z-from-VCV-diagonal
        * approach as the wage-equation table above - see its own comment
        * for the full layout rationale (dropped firstrow, own-variance at
        * column i+1 of row i, etc.); not repeated here.
        quietly ds
        local allvars `r(varlist)'
        local numvars ""
        foreach v of local allvars {
            if "`v'" != "A" local numvars "`numvars' `v'"
        }
        quietly destring `numvars', replace force

        file write `wagesum' `"<table><colgroup><col class=wide><col class=num><col class=num><col class=num></colgroup>"' _n
        file write `wagesum' `"<thead><tr><th>Explanatory variable</th><th class=r>Coef. (b)</th><th class=r>SE</th><th class=r>z</th></tr></thead><tbody>"' _n
        forvalues i = 2/`=_N' {
            local v_reg = A[`i']
            local v_reg = subinstr("`v_reg'", "&", "&amp;", .)
            local v_reg = subinstr("`v_reg'", "<", "&lt;", .)
            local v_reg = subinstr("`v_reg'", ">", "&gt;", .)

            local b_val = B[`i']
            local v_b = "—"
            if !missing(`b_val') local v_b = string(`b_val', "%9.4f")

            local diagidx = `i' + 1
            if `diagidx' <= 26 {
                local diagcol = char(64 + `diagidx')
            }
            else {
                local diagcol = char(64 + int((`diagidx' - 1) / 26)) + char(65 + mod((`diagidx' - 1), 26))
            }
            local var_val = `diagcol'[`i']

            local v_se = "—"
            local v_z  = "—"
            * FI adaptation (2026-09-07, tiinasav): |z|>1.96 row highlight,
            * at the user's request - same tr.sig convention as
            * 01B_reg_education_summary_FI.do's own P<0.05 highlight (see
            * that file's own note), keyed on the z-statistic directly
            * since this table has no p-value column.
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

            file write `wagesum' `"<tr`v_rowcls'><td class=mono>`v_reg'</td><td class=r>`v_b'</td><td class=r>`v_se'</td><td class=r>`v_z'</td></tr>"' _n
        }
        file write `wagesum' "</tbody></table>" _n

        * FI adaptation (2026-09-08, tiinasav): per-regressor coefficient
        * bar chart, at the user's request - same as the wage equation's
        * own chart above; not repeated here, see its own comment for the
        * full rationale.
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
            local hb_n = _N
            * FI adaptation (2026-09-10, tiinasav): taller bars + smaller
            * label above 20 bars - fixes HO1's overlapping-labels bug,
            * applied here too for consistency (see
            * 06B_reg_home_ownership_summary_FI.do's own fuller note).
            local hb_lblsize = cond(`hb_n' > 20, "tiny", "vsmall")
            local hb_gh = min(30, max(3.8, `hb_n' * 0.45 + 0.3))
            graph hbar bar_possig bar_negsig bar_ns, over(hbar_lbl, sort(order) label(labsize(`hb_lblsize'))) scale(1.5) ///
                bar(1, color("219 234 254") lcolor("42 120 214")) ///
                bar(2, color("254 226 226") lcolor("220 38 38")) ///
                bar(3, color("229 231 235") lcolor("156 163 175")) ///
                legend(order(1 "Significant, positive" 2 "Significant, negative" 3 "Not significant (|z|<=1.96)") position(6) size(vsmall)) ///
                ytitle("Coefficient (b)") ///
                title("`effect_process`k''-sel: coefficient estimates", color("29 78 216") size(medium)) ///
                graphregion(color(white)) plotregion(margin(zero)) ///
                ysize(`hb_gh') xsize(10)
            local hb_file "graphs/`effect_process`k''_sel_effects_`cc'.png"
            capture graph export "$dir_reg_out/`hb_file'", width(2200) replace
            if _rc == 0 {
                file write `wagesum' `"<figure><img src="`hb_file'" alt="`effect_process`k''-sel coefficient estimates"><figcaption>Coefficient estimates, `effect_process`k''-sel (source: `hb_file')</figcaption></figure>"' _n
            }
        }
        restore
    }

    * --- FI vs PL z-value comparison chart (selection equation) ---
    * FI adaptation (2026-09-07, tiinasav): at the user's request - the same
    * FI-vs-PL z-value scatter (symmetric-log axes, 1:1 reference line) she
    * built interactively from this exact sheet earlier this session, now
    * generated automatically as part of this report. Reuses the FI sheet
    * already imported/destringed above (still in memory, A/B/... columns);
    * only PL's own reference file (input/PL/reg_employmentSelection.xlsx -
    * the real deployed file, not a dev/training copy) is imported fresh
    * here, via $dir_scripts (always set - see this file's own CONFIGURATION
    * check) rather than $dir_reg_out, since the PL reference file is not a
    * country-specific output this run produces.
    *
    * FI adaptation (2026-09-08, tiinasav): matching is now fully AUTOMATIC
    * (exact string equality on each side's own cleaned regressor name, via
    * Stata's own merge), at the user's request - replaces the earlier
    * hand-typed per-model cz_fi/cz_pl/cz_disp mapping lists (FI's own
    * labels are Stata's auto-generated e(b) coefficient names, see
    * heckman_extract()'s own header comment, while PL's are the older
    * hand-typed names from that country's own original script - both
    * sides' label-cleanup code already produces identical strings
    * whenever a regressor genuinely corresponds). See CLAUDE.md's own
    * updated "Regression Summary Report Design System" section for the
    * full rationale. Point tooltips show each side's own raw regressor
    * name, not a hand-written phrase. Region dummies never need special-
    * casing (FI's own drgn1 has had both 3- and 4-level versions during
    * this project - see CHANGES_TO_CODE.md entries 331/339 - and PL's has
    * 5; neither ever coincides with the other's own naming, so both are
    * excluded by the same general mechanism, not a hardcoded region list).
    if `sel_import_rc' == 0 {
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

        * PL side: same computation, on PL's own reference file.
        capture import excel "$dir_scripts/../../../input/PL/reg_employmentSelection.xlsx", ///
            sheet("`effect_process`k''-sel") clear
        if _rc == 0 {
            capture tostring A, replace force
            quietly ds
            local cz_allvars `r(varlist)'
            local cz_numvars ""
            foreach v of local cz_allvars {
                if "`v'" != "A" local cz_numvars "`cz_numvars' `v'"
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

        * FI adaptation (2026-09-08, tiinasav): at the user's request - a
        * genuine per-point hover tooltip is not possible with a Stata
        * "graph export" PNG (a flat raster image once written), so this
        * chart is written as inline SVG directly into the HTML instead of
        * a twoway/graph-export image: each point is a <circle> holding a
        * <title> child, which every modern browser shows as its own
        * native hover tooltip with no JavaScript needed - lost the moment
        * an SVG is instead loaded via <img src=...>, which is why this
        * writes straight into `wagesum' rather than to its own file.
        * Same symmetric-log transform, 1:1 line, and +/-1.96 boundary as
        * originally planned for the twoway version; only the OUTPUT
        * mechanism changed, not the underlying values or their meaning.
        if _N > 0 {
            gen double t_fi = sign(z_fi) * log10(1 + abs(z_fi))
            gen double t_pl = sign(z_pl) * log10(1 + abs(z_pl))
            summarize t_fi
            local cz_amax = max(abs(r(min)), abs(r(max)))
            summarize t_pl
            local cz_amax = max(`cz_amax', abs(r(min)), abs(r(max))) + 0.15
            local cz_sig = log10(1 + 1.96)

            * Plot geometry, in SVG viewBox units (the SVG scales to
            * whatever width the page renders it at, so these are not
            * pixels on any particular screen).
            local cz_w  380
            local cz_h  380
            local cz_ml 46
            local cz_mr 14
            local cz_mt 20
            local cz_mb 34
            local cz_pw = `cz_w' - `cz_ml' - `cz_mr'
            local cz_ph = `cz_h' - `cz_mt' - `cz_mb'

            file write `wagesum' `"<figure><svg viewBox="0 0 `cz_w' `cz_h'" style="max-width:420px" font-family="system-ui,-apple-system,Segoe UI,sans-serif">"' _n
            * FI adaptation (2026-09-08, tiinasav): three point classes
            * instead of one, at the user's request - blue for a
            * significant (|z|>1.96) positive FI coefficient, red for a
            * significant negative one, grey when FI's own z does not
            * clearly show either (same threshold and blue/red/grey
            * convention as the row highlight and bar charts elsewhere in
            * this report).
            file write `wagesum' `"<style>.cz-ax{stroke:#c3c2b7;stroke-width:1}.cz-sig{stroke:#c3c2b7;stroke-width:1;stroke-dasharray:2 3}.cz-ref{stroke:#989691;stroke-width:1.5;stroke-dasharray:5 4}.cz-tick{fill:#898781;font-size:9px}.cz-lab{fill:#52514e;font-size:10.5px}.cz-pt-pos{fill:#2a78d6;stroke:#ffffff;stroke-width:1.5;cursor:pointer}.cz-pt-neg{fill:#dc2626;stroke:#ffffff;stroke-width:1.5;cursor:pointer}.cz-pt-ns{fill:#9ca3af;stroke:#ffffff;stroke-width:1.5;cursor:pointer}.cz-title{fill:#1d4ed8;font-size:12px;font-weight:600}</style>"' _n
            file write `wagesum' `"<text class="cz-title" x="`cz_ml'" y="12" text-anchor="start">`effect_process`k''-sel: FI vs. PL z-values</text>"' _n

            * Zero + +/-1.96 boundary lines, both axes (t -> viewBox
            * position: frac = (t+amax)/(2*amax); x = ml + frac*pw for PL
            * (x-axis); y = mt + ph - frac*ph for FI (y-axis)).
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
                file write `wagesum' `"<line class="`cz_cls'" x1="`cz_px'" y1="`cz_y1'" x2="`cz_px'" y2="`cz_y2'"/>"' _n
                file write `wagesum' `"<line class="`cz_cls'" x1="`cz_x1'" y1="`cz_py'" x2="`cz_x2'" y2="`cz_py'"/>"' _n
            }

            * 1:1 reference line (y=x): since both axes share the same
            * transform and range, this is exactly the plot box's own
            * bottom-left-to-top-right diagonal.
            local cz_d_x1 = string(`cz_ml', "%9.1f")
            local cz_d_y1 = string(`cz_mt' + `cz_ph', "%9.1f")
            local cz_d_x2 = string(`cz_ml' + `cz_pw', "%9.1f")
            local cz_d_y2 = string(`cz_mt', "%9.1f")
            file write `wagesum' `"<line class="cz-ref" x1="`cz_d_x1'" y1="`cz_d_y1'" x2="`cz_d_x2'" y2="`cz_d_y2'"/>"' _n

            * Ticks + labels, both axes, at the transformed position of
            * each round z-value (labelled with the original untransformed
            * number, so the axis reads in real z-units despite the
            * nonlinear spacing).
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
                    file write `wagesum' `"<line class="cz-ax" x1="`cz_pxs'" y1="`cz_ty1'" x2="`cz_pxs'" y2="`cz_ty2'"/>"' _n
                    file write `wagesum' `"<text class="cz-tick" x="`cz_pxs'" y="`cz_tyl'" text-anchor="middle">`cz_lblnum'</text>"' _n

                    local cz_pys = string(`cz_py', "%9.1f")
                    local cz_tx1 = string(`cz_ml' - 3, "%9.1f")
                    local cz_tx2 = string(`cz_ml', "%9.1f")
                    local cz_txl = string(`cz_ml' - 6, "%9.1f")
                    local cz_pysl = string(`cz_py' + 3, "%9.1f")
                    file write `wagesum' `"<line class="cz-ax" x1="`cz_tx1'" y1="`cz_pys'" x2="`cz_tx2'" y2="`cz_pys'"/>"' _n
                    file write `wagesum' `"<text class="cz-tick" x="`cz_txl'" y="`cz_pysl'" text-anchor="end">`cz_lblnum'</text>"' _n
                }
            }

            * Axis titles.
            local cz_xt_x = string(`cz_ml' + `cz_pw'/2, "%9.1f")
            local cz_xt_y = string(`cz_h' - 4, "%9.1f")
            file write `wagesum' `"<text class="cz-lab" x="`cz_xt_x'" y="`cz_xt_y'" text-anchor="middle">PL z-value</text>"' _n
            local cz_yt_y = string(`cz_mt' + `cz_ph'/2, "%9.1f")
            file write `wagesum' `"<text class="cz-lab" x="10" y="`cz_yt_y'" text-anchor="middle" transform="rotate(-90 10 `cz_yt_y')">FI z-value</text>"' _n

            * Points, each with a <title> child - the native hover tooltip.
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

                file write `wagesum' `"<circle class="`cz_ptcls'" cx="`cz_px'" cy="`cz_py'" r="5"><title>`cz_lbl_v': FI z=`cz_zfi_s', PL z=`cz_zpl_s'</title></circle>"' _n
            }

            file write `wagesum' "</svg>" _n

            local cz_fi_disp = subinstr(trim("`cz_unmatched_fi'"), "&", "&amp;", .)
            local cz_fi_disp = subinstr("`cz_fi_disp'", "<", "&lt;", .)
            local cz_fi_disp = subinstr("`cz_fi_disp'", ">", "&gt;", .)
            if `"`cz_fi_disp'"' == "" local cz_fi_disp "(none)"
            local cz_pl_disp = subinstr(trim("`cz_unmatched_pl'"), "&", "&amp;", .)
            local cz_pl_disp = subinstr("`cz_pl_disp'", "<", "&lt;", .)
            local cz_pl_disp = subinstr("`cz_pl_disp'", ">", "&gt;", .)
            if `"`cz_pl_disp'"' == "" local cz_pl_disp "(none)"
            local cz_cap "Hover a point for its own variable name and exact z-values. Point color reflects FI's own coefficient: blue = significant (|z|&gt;1.96) positive, red = significant negative, grey = not significant. Dashed line = 1:1 (y=x); dotted lines = 0 and the +/-1.96 significance boundary on each axis. Source: reg_employmentSelection.xlsx vs. input/PL/reg_employmentSelection.xlsx. Regressors are matched automatically by exact name - not included in the comparison (differing name, threshold structure, or country-only regressor) - FI: `cz_fi_disp'; PL: `cz_pl_disp'."
            file write `wagesum' `"<figcaption>`cz_cap'</figcaption></figure>"' _n
        }
    }

    * FI adaptation (2026-08-04, tiinasav): predicted-wage diagnostic image
    * moved here, right after this model's own two tables, at the user's
    * request.
    if fileexists("$dir_reg_out/`imgfile`k''") == 0 {
        file write `wagesum' `"<p class=missing-note>`imgfile`k'' not found - run 08_reg_wages_${cc}.do to generate it.</p>"' _n
    }
    else {
        file write `wagesum' `"<figure><img src="`imgfile`k''" alt="`imgcap`k''"><figcaption>`imgcap`k'' (source: `imgfile`k'')</figcaption></figure>"' _n
    }
}

// FI adaptation (2026-12-10, tiinasav): word clouds of the explanatory
// variables, one per equation (word size = |z|), written by
// wordcloud_section_FI.do from this run's point-estimate + VCV sheets.
do "$dir_scripts/wordcloud_section_FI.do" `wagesum' "$dir_reg_out/reg_wages.xlsx" "W1fa" "" "W1fa - wage equation" "intro"
do "$dir_scripts/wordcloud_section_FI.do" `wagesum' "$dir_reg_out/reg_wages.xlsx" "W1ma" "" "W1ma - wage equation" ""
do "$dir_scripts/wordcloud_section_FI.do" `wagesum' "$dir_reg_out/reg_wages.xlsx" "W1fb" "" "W1fb - wage equation" ""
do "$dir_scripts/wordcloud_section_FI.do" `wagesum' "$dir_reg_out/reg_wages.xlsx" "W1mb" "" "W1mb - wage equation" ""
do "$dir_scripts/wordcloud_section_FI.do" `wagesum' "$dir_reg_out/reg_employmentSelection.xlsx" "W1fa-sel" "" "W1fa-sel - selection equation" ""
do "$dir_scripts/wordcloud_section_FI.do" `wagesum' "$dir_reg_out/reg_employmentSelection.xlsx" "W1ma-sel" "" "W1ma-sel - selection equation" ""
do "$dir_scripts/wordcloud_section_FI.do" `wagesum' "$dir_reg_out/reg_employmentSelection.xlsx" "W1fb-sel" "" "W1fb-sel - selection equation" ""
do "$dir_scripts/wordcloud_section_FI.do" `wagesum' "$dir_reg_out/reg_employmentSelection.xlsx" "W1mb-sel" "" "W1mb-sel - selection equation" ""

// FI adaptation (2026-12-10, tiinasav): the year-by-year fit diagnostic
// is computed here, right before its section, from the saved estimation
// samples (before: in 08_reg_wages_FI.do, so a standalone run of this report showed
// an old result).
do "$dir_scripts/diag_year_fit_${country}.do" "W1fa W1ma W1fb W1mb"

// FI adaptation (2026-11-24, tiinasav): year-by-year fit (time-trend check)
// section for the four wage equations, written by diag_year_fit_section_FI.do
// from diag_year_fit_FI.do's results, as in the other regression reports.
do "$dir_scripts/diag_year_fit_section_${country}.do" `wagesum' "W1fa W1ma W1fb W1mb"

/* ============================================================
   External validation: Statistics Finland
   ============================================================ */
* FI adaptation (2026-11-24, tiinasav): no PL counterpart (user request
* 2026-11-24). The observed and predicted hourly wage of the estimation
* samples against Statistics Finland: (1) by sex and hours class against
* StatFin 15ax's part-time and full-time employees (00A's ls_wage_ref_*),
* (2) the yearly trend against StatFin 11py's average wage income (00A's
* avg_wage_YYYY). Data from 08_reg_wages_FI.do (diag_08_extval_level_FI.dta,
* diag_08_extval_year_FI.dta). Styled as an external validation (class
* extval, CLAUDE.md "External validation colour").
file write `wagesum' `"<div class=extval id=extval><h2><span class=extval-badge>External validation</span>Statistics Finland: hourly wage by sex and hours class, and the yearly trend</h2>"' _n
capture use "$dir_reg_data/diag_08_extval_level_FI.dta", clear
if _rc != 0 | _N == 0 {
    file write `wagesum' `"<p class=missing-note>diag_08_extval_level_FI.dta not found in $dir_reg_data (or empty) - 08_reg_wages_FI.do of 2026-11-24 or later writes it.</p>"' _n
}
else if "${ls_wage_ref_ft_med_all}" == "" | "${ls_wage_ref_pt_med_all}" == "" | "${ls_wage_ref_med_all}" == "" | "${fi_hrs_cat_cutoffs}" == "" {
    file write `wagesum' `"<p class=missing-note>Statistics Finland's figures (ls_wage_ref_*) or the hours categories (fi_hrs_cat_cutoffs) are not set (00A_master_conditions_FI.do) - run 00A first.</p>"' _n
}
else {
    local ev_ref = ref_year[1]
    local ev_yrs = years[1]
    local ev_date = run_date[1]
    local ev_c1 : word 1 of ${fi_hrs_cat_cutoffs}
    local ev_c2 : word 2 of ${fi_hrs_cat_cutoffs}
    local ev_c1p = `ev_c1' + 1
    local ev_c2p = `ev_c2' + 1
    file write `wagesum' `"<p class=meta><b>(1) Level by sex and hours class.</b> The employed of the four estimation samples (wage observed, hours above 0), weighted by dwt. <b>Observed</b> = the panel's hourly wage (the income year's earnings over the hours of that year's interview, 02_create_variables_FI.do); <b>predicted</b> = the 08 equations' prediction with a random draw of the equation's sigma, as Java adds it (Pt included for 1-`ev_c1' hours). Both in euros of `ev_ref', from the income years `ev_yrs' (consumer price index cpi_YYYY, then the earnings level index ati_YYYY to `ev_ref'). <b>StatFin</b> = StatFin 15ax (Palkkarakenne `ev_ref'): total earnings per paid hour of employees, whole country, all sectors; <i>part-time</i> employees for 1-`ev_c1' hours, <i>full-time</i> employees for `ev_c1p'-`ev_c2' and `ev_c2p'+ hours (StatFin does not split full-time work by hours), all employees for all hours. StatFin counts paid hours from employer data, the panel the usual weekly hours of the interview, so the panel's hourly wage is lower where hours are long and unpaid. <b>Predicted / StatFin</b> = the ratio of the medians; a violet cell is more than 10 % off. Run `ev_date'. Sources: diag_08_extval_level_FI.dta; StatFin 15ax (00A's ls_wage_ref_*, source_data_external/wages/15ax_tuntiansiot_tyoaika_2024.csv).</p>"' _n
    file write `wagesum' `"<table style="max-width:1200px"><thead><tr><th>Sex</th><th>Hours</th><th class=r>N</th><th class=r>Observed p10</th><th class=r>Predicted p10</th><th class=ext>StatFin p10</th><th class=r>Observed median</th><th class=r>Predicted median</th><th class=ext>StatFin median</th><th class=ext>Predicted / StatFin median</th></tr></thead><tbody>"' _n
    gen byte ev_so = cond(dgn == 9, 3, dgn + 1)
    sort ev_so hcat
    forvalues i = 1/`=_N' {
        local ev_g = dgn[`i']
        local ev_h = hcat[`i']
        local ev_sk = cond(`ev_g' == 0, "women", cond(`ev_g' == 1, "men", "all"))
        local ev_sl = cond(`ev_g' == 0, "Women", cond(`ev_g' == 1, "Men", "<b>All</b>"))
        local ev_hl = cond(`ev_h' == 1, "1-`ev_c1' h", cond(`ev_h' == 2, "`ev_c1p'-`ev_c2' h", cond(`ev_h' == 3, "`ev_c2p'+ h", "<b>all hours</b>")))
        local ev_pf = cond(`ev_h' == 1, "pt_", cond(`ev_h' == 9, "", "ft_"))
        local ev_r10 "${ls_wage_ref_`ev_pf'p10_`ev_sk'}"
        local ev_r50 "${ls_wage_ref_`ev_pf'med_`ev_sk'}"
        local ev_tr = cond(`ev_h' == 1 | (`ev_h' == 9 & `ev_g' == 0), "<tr class=catstart>", "<tr>")
        local ev_row = "`ev_tr'<td>`ev_sl'</td><td>`ev_hl'</td><td class=r>" + string(n[`i'], "%9.0fc") + "</td>"
        local ev_row = "`ev_row'<td class=r>" + string(o_p10[`i'], "%5.2f") + "</td><td class=r>" + string(p_p10[`i'], "%5.2f") + "</td><td class=extr>" + cond("`ev_r10'" == "", "&ndash;", string(real("`ev_r10'"), "%5.2f")) + "</td>"
        local ev_row = "`ev_row'<td class=r>" + string(o_p50[`i'], "%5.2f") + "</td><td class=r>" + string(p_p50[`i'], "%5.2f") + "</td><td class=extr>" + cond("`ev_r50'" == "", "&ndash;", string(real("`ev_r50'"), "%5.2f")) + "</td>"
        if "`ev_r50'" == "" local ev_row "`ev_row'<td class=extr>&ndash;</td>"
        else {
            local ev_rat = p_p50[`i'] / real("`ev_r50'")
            local ev_cls = cond(abs(`ev_rat' - 1) > 0.1, "extflag", "extr")
            local ev_row = "`ev_row'<td class=`ev_cls'>" + string(`ev_rat', "%5.2f") + "</td>"
        }
        file write `wagesum' `"`ev_row'</tr>"' _n
    }
    file write `wagesum' "</tbody></table>" _n
}

capture use "$dir_reg_data/diag_08_extval_year_FI.dta", clear
if _rc != 0 | _N == 0 {
    file write `wagesum' `"<p class=missing-note>diag_08_extval_year_FI.dta not found in $dir_reg_data (or empty) - 08_reg_wages_FI.do of 2026-11-24 or later writes it.</p>"' _n
}
else {
    quietly keep if dgn == 9
    sort year
    * index base: 2015 (the price year) if in the data, else the first year
    local ev_b = year[1]
    quietly count if year == 2015
    if r(N) > 0 local ev_b 2015
    foreach v in o_p50 p_p50 ext_real {
        quietly summarize `v' if year == `ev_b', meanonly
        gen double i_`v' = 100 * `v' / r(mean)
    }
    file write `wagesum' `"<p class=meta><b>(2) The yearly trend.</b> All employed of the four estimation samples, weighted by dwt, by income year: the median hourly wage in 2015 prices, observed and predicted, and Statistics Finland's average wage income of persons aged 18-64 (StatFin 11py, 00A's avg_wage_YYYY; real already, in the money of the table's latest year, so not deflated again), each as an index `ev_b' = 100. StatFin's series is monthly wage income per person, not an hourly wage, so only the direction and pace of the change are comparable: a panel series that turns away from StatFin's in some years points to the panel's composition or its year dummies (y2020, y2021 in the wage equations; Java sets them to 0 when it simulates). Source: diag_08_extval_year_FI.dta.</p>"' _n
    capture noisily twoway (line i_o_p50 year, lcolor("42 120 214") lwidth(medthick)) (line i_p_p50 year, lcolor("75 85 99") lwidth(medthick) lpattern(shortdash)) (line i_ext_real year, lcolor("124 58 237") lwidth(thick) lpattern(dash)), ///
        yline(100, lcolor(gs13)) xtitle("Income year") ytitle("Index, `ev_b' = 100") ///
        legend(order(1 "Panel, observed median" 2 "Panel, predicted median" 3 "StatFin 11py, average wage income") position(6) rows(1) size(small)) ///
        title("Hourly wage and Statistics Finland's wage income, real", size(medium)) graphregion(color(white)) xsize(10) ysize(5) name(ev_trend, replace)
    local ev_ok = (_rc == 0)
    if `ev_ok' {
        capture mkdir "$dir_reg_out/graphs"
        capture graph export "$dir_reg_out/graphs/wages_extval_trend_FI.png", width(2000) replace
        if _rc != 0 {
            shell rm "$dir_reg_out/graphs/wages_extval_trend_FI.png"
            capture graph export "$dir_reg_out/graphs/wages_extval_trend_FI.png", width(2000) replace
        }
        local ev_ok = (_rc == 0)
    }
    if `ev_ok' file write `wagesum' `"<figure style="max-width:900px;display:block"><img src="graphs/wages_extval_trend_FI.png" alt="Hourly wage trend against Statistics Finland"><figcaption>Blue = panel, observed median; grey dashed = panel, predicted median; violet dashed = Statistics Finland (external). graphs/wages_extval_trend_FI.png</figcaption></figure>"' _n
    else file write `wagesum' `"<p class=missing-note>The trend chart could not be drawn or exported - see the Stata log.</p>"' _n
    file write `wagesum' `"<table style="max-width:900px"><thead><tr><th>Income year</th><th class=r>N</th><th class=r>Observed median, EUR/h</th><th class=r>Predicted median, EUR/h</th><th class=r>Observed, index</th><th class=r>Predicted, index</th><th class=ext>StatFin, index</th></tr></thead><tbody>"' _n
    forvalues i = 1/`=_N' {
        local ev_row = "<tr><td>" + string(year[`i']) + "</td><td class=r>" + string(n[`i'], "%9.0fc") + "</td><td class=r>" + string(o_p50[`i'], "%5.2f") + "</td><td class=r>" + string(p_p50[`i'], "%5.2f") + "</td><td class=r>" + string(i_o_p50[`i'], "%5.1f") + "</td><td class=r>" + string(i_p_p50[`i'], "%5.1f") + "</td><td class=extr>" + cond(missing(i_ext_real[`i']), "&ndash;", string(i_ext_real[`i'], "%5.1f")) + "</td></tr>"
        file write `wagesum' `"`ev_row'"' _n
    }
    file write `wagesum' "</tbody></table>" _n
}
file write `wagesum' "</div>" _n
clear

file write `wagesum' "</body></html>" _n
file close `wagesum'

display "Wages summary saved to:"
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
