/*******************************************************************************
* PROJECT:              SimPathsFI
* DO-FILE NAME:         07B_reg_retirement_summary_FI.do
* DESCRIPTION:          Builds retirement_summary_FI.html - a standalone
* 						summary report for 07_reg_retirement_FI.do: an
* 						Overview of what that script estimates, a table of
* 						each model's own N/fit-stats/sample if-condition/
* 						full spec/VCV stability check (read from
* 						diag_07_regression_summary_FI.dta), and the
* 						predicted-probability diagnostic histograms
* 						07_reg_retirement_FI.do exports as PNGs.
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
* 		02_create_variables_FI.do) and already applied to
* 		01_reg_education_FI.do / 01B_reg_education_summary_FI.do here. This
* 		page becomes one tab of regression_estimates/FI/index_FI.do, the
* 		same way education_summary_FI.html does.
*
* 		HOW TO RUN
* 		----------
* 		Option A - automatically, at the end of 07_reg_retirement_FI.do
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
* 		Degrades gracefully: if diag_07_regression_summary_FI.dta or any of
* 		the PNGs don't exist yet (07 hasn't been (fully) run), the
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
* FI adaptation (2026-08-31, tiinasav): added - this file now also reads
* data_construction/FI's own diag_drtren_by_year.dta/
* diag_dlrtrd_bridge01_by_year.dta via $dir_input_data (fixed from the
* wrong $dir_reg_data further below), so it needs this global too.
if "${dir_input_data}" == "" local missing_globals "`missing_globals' dir_input_data"

if `"`missing_globals'"' != "" {
    display as error "ERROR: required global(s) not set:`missing_globals'"
    display as error "Run 00_master_regression_estimates_FI.do first (it sets dir_reg_out/dir_reg_data/dir_scripts/dir_input_data and calls 00A_master_conditions_FI.do, which sets country) - or at least set these globals yourself - then re-run this file."
    exit 198
}

local cc "${country}"
local ts = c(current_date) + " " + c(current_time)


/* ============================================================
   WRITE retirement_summary_FI.html
   ============================================================ */
local outfile "$dir_reg_out/retirement_summary_FI.html"
cap file close retsum
if fileexists("`outfile'") shell rm "`outfile'"

tempname retsum
file open `retsum' using "`outfile'", write replace

file write `retsum' `"<!DOCTYPE html><html lang=en><head><meta charset=utf-8>"' _n
file write `retsum' `"<title>SimPathsFI 07: Retirement Summary</title>"' _n
file write `retsum' "<style>" _n
file write `retsum' "body{font-family:system-ui,-apple-system,Segoe UI,Roboto,sans-serif;margin:0;padding:1.2rem 1.5rem;color:#212529;background:#fff}" _n
file write `retsum' "h1{font-size:1.3rem;margin:0 0 1rem}" _n
file write `retsum' "h2{font-size:1.05rem;margin:1.2rem 0 .5rem}" _n
file write `retsum' ".meta{font-size:12px;color:#555;max-width:900px}" _n
file write `retsum' "table{border-collapse:collapse;font-size:12px;width:100%;table-layout:fixed}" _n
file write `retsum' "th,td{padding:5px 8px;border:1px solid #dee2e6;text-align:left;vertical-align:top;word-wrap:break-word}" _n
file write `retsum' "th{background:#2c3e50;color:#fff;font-weight:500}" _n
file write `retsum' "td.r,th.r{text-align:right;font-variant-numeric:tabular-nums;width:70px}" _n
file write `retsum' "td.mono{font-family:ui-monospace,Consolas,monospace;font-size:11px}" _n
file write `retsum' "col.narrow{width:60px} col.num{width:88px} col.modeltype{width:120px} col.wide{width:auto}" _n
file write `retsum' ".missing-note{color:#c0392b;font-size:13px}" _n
* FI adaptation (2026-08-03, tiinasav): status badges, mirroring
* 05_reg_health_FI.do's health_summary_FI.html, at the user's request - so
* the model table's own check_status column reads as an at-a-glance
* PASS/FAIL signal instead of a plain text string.
file write `retsum' ".badge{display:inline-block;padding:.15rem .5rem;border-radius:4px;font-size:11px;font-weight:600;white-space:nowrap}" _n
file write `retsum' ".badge-pass{background:#dcfce7;color:#166534}" _n
file write `retsum' ".badge-fail{background:#fee2e2;color:#991b1b}" _n
* FI adaptation (2026-08-06, tiinasav): WARN badge, at the user's request -
* R1a/R1b's own stability checks are now gated by retirement_debug_mode
* (see 07_reg_retirement_FI.do's own note), same WARN-vs-FAIL semantics as
* 05_reg_health_FI.do's H1. Matches 05B_reg_health_summary_FI.do's own
* badge-warn colour exactly.
file write `retsum' ".badge-warn{background:#fef3c7;color:#92400e}" _n
* FI adaptation (2026-08-04, tiinasav): neutral badge for the new "Model
* type" column - see 01B_reg_education_summary_FI.do's own note.
file write `retsum' ".badge-model{background:#e0e7ff;color:#3730a3}" _n
* FI adaptation (2026-09-08, tiinasav): recolored from a single yellow
* tr.sig class to a blue-positive/red-negative split, at the user's
* request - same convention as 08B_reg_wages_summary_FI.do's own
* tr.sig-pos/tr.sig-neg, now applied project-wide.
file write `retsum' "tr.sig-pos td{background:#dbeafe}" _n
file write `retsum' "tr.sig-neg td{background:#fee2e2}" _n
* FI adaptation (2026-08-07, tiinasav): correlation-matrix view CSS, at the
* user's request - same rules as 05B_reg_health_summary_FI.do's own, for
* the new post-estimation coefficient correlation matrix below.
file write `retsum' ".matrixwrap{overflow-x:auto;margin-bottom:1rem}" _n
file write `retsum' "table.corrmatrix{table-layout:auto;width:auto;font-family:ui-monospace,Consolas,monospace}" _n
file write `retsum' "table.corrmatrix th,table.corrmatrix td{padding:3px 7px;text-align:center;white-space:nowrap;word-wrap:normal}" _n
file write `retsum' "table.corrmatrix th.corner{background:#fff;border:none}" _n
file write `retsum' "table.corrmatrix th.rowhead{text-align:left;background:#2c3e50;color:#fff}" _n
file write `retsum' "table.corrmatrix th.colhead{writing-mode:vertical-rl;transform:rotate(180deg);vertical-align:bottom;text-align:left;background:#2c3e50;color:#fff}" _n
file write `retsum' "table.corrmatrix td.diag{background:#eef2f7;color:#94a3b8}" _n
file write `retsum' "table.corrmatrix td.sig{background:#fef9c3;font-weight:600}" _n
file write `retsum' "details{margin:.4rem 0 1rem}" _n
file write `retsum' "summary{cursor:pointer;font-weight:600;color:#1d4ed8;font-size:12px}" _n
file write `retsum' "details ul{margin:.4rem 0 0;padding-left:1.1rem;font-size:12px;color:#333}" _n
file write `retsum' "details li{margin-bottom:.15rem}" _n
file write `retsum' ".wbhint{font-size:11px;color:#555;margin:.3rem 0 .8rem}" _n
file write `retsum' ".banner{border-radius:10px;margin:-1.2rem -1.5rem 1.5rem;padding:1.1rem 1.5rem;background:linear-gradient(115deg,#fff7ed 0%,#f9e6eb 20%,#f6e4f0 40%,#efe7f4 60%,#e9eaf8 80%,#dfe9f8 100%);color:#1e293b;box-shadow:0 1px 3px rgba(0,0,0,.08);border:1px solid #f0e4d3}" _n
file write `retsum' ".banner h1{margin:0}" _n
file write `retsum' "figure{display:inline-block;margin:.5rem 1rem 1rem 0;max-width:420px}" _n
file write `retsum' "figure img{max-width:100%;border:1px solid #dee2e6;border-radius:4px}" _n
file write `retsum' "figcaption{font-size:11px;color:#555;margin-top:.2rem}" _n
file write `retsum' "</style>" _n
file write `retsum' "</head><body>" _n

file write `retsum' `"<div class=banner><h1>07: Retirement (R1a / R1b)</h1></div>"' _n
file write `retsum' `"<p class=meta>Generated: `ts'</p>"' _n
* FI adaptation (2026-09-25, tiinasav): run time of 07_reg_retirement_FI.do, from the global
* rt_secs_re07 it sets right before calling this report.
if "${rt_secs_re07}" != "" {
    local rt_s = ${rt_secs_re07}
    local rt_txt "`rt_s' s"
    if `rt_s' >= 60 local rt_txt = trim(string(`rt_s' / 60, "%9.1f")) + " min (`rt_s' s)"
    file write `retsum' `"<p class=meta>Run time of 07_reg_retirement_FI.do: <b>`rt_txt'</b>.</p>"' _n
}

* FI adaptation (2026-12-11, tiinasav): list of the sections with links at
* the top of the page (user request 2026-12-11), as in 11B. toc_section_FI.do
* fills it from this page's own headings.
do "$dir_scripts/toc_section_FI.do" `retsum'

* --- Overview ---
file write `retsum' "<h2>Overview</h2>" _n
file write `retsum' `"<p class=meta>07_reg_retirement_FI.do estimates the retirement-transition parameters SimPathsFI uses to project each simulated person's probability of retiring, year to year, from age 50 onward. Two probit models, estimated in sequence on the pooled EU-SILC starting population (${country}_pooled_ipop.dta), split by partnership status:</p>"' _n
file write `retsum' `"<ul class=meta>"' _n
file write `retsum' `"<li><b>R1a</b> - probit, probability of retiring, single individuals aged 50+ not yet retired. Regressors: gender, age and age-squared, own pension-age eligibility (current and lagged), lagged education (medium/low), an indicator for having reached statutory retirement age, lagged not-employed status, lagged income quintile (2-5), lagged limiting long-standing illness, region (i.drgn1), a linear year trend and Y2020/Y2021 year dummies (PL's post-2015 dummy removed in FI). Sample restricted via \${r1a_if_condition}.</li>"' _n
file write `retsum' `"<li><b>R1b</b> - probit, probability of retiring, partnered individuals aged 50+ not yet retired. Same own-side regressors as R1a (gender, age/age-squared, pension eligibility, lagged education, reached-retirement-age, lagged not-employed status and its interaction with reached-retirement-age, lagged income quintile, lagged limiting illness, region, linear year trend, Y2020/Y2021) PLUS a parallel set of spouse-side regressors not in R1a: spouse's reached-retirement-age indicator, spouse's pension eligibility (current and lagged), spouse's lagged employment status (student / not employed), spouse's lagged limiting long-standing illness - and Y2022/Y2023 year dummies in place of R1a's single post-2015 dummy. Sample restricted via \${r1b_if_condition}.</li>"' _n
file write `retsum' `"</ul>"' _n
file write `retsum' `"<p class=meta>Full coefficient/label output for both models is in reg_retirement.xlsx (sheets Info/Gof/R1a/R1b) in $dir_reg_out; raw per-process dumps are in raw_results/retirement/.</p>"' _n

* --- Retirement transition rate by year (drtren) ---
* FI adaptation (2026-08-27, tiinasav): at the user's request - moved here
* from a TEMPORARY chart in data_construction/FI/02B_panel_summary_FI.do
* (built from MasterP.dta directly, which turned out to be misleading:
* it showed an artificial zero-rate gap at FI 2021 that a real run proved
* does NOT reflect drtren, the actual dependent variable R1a/R1b estimate
* on - see CHANGES_TO_CODE.md entries 258-275 for the full investigation).
* This is the same underlying computation, but belongs here instead: it
* is a property of the actual regression input, not of the raw EU-SILC
* panel construction this file has nothing to do with. Reads
* diag_drtren_by_year.dta, saved by 02_create_variables_FI.do right after
* building drtren, to ${dir_data} (data_construction/FI's own data
* folder). FI adaptation (2026-08-31, tiinasav): FIXED - this used to read
* from $dir_reg_data, which is a DIFFERENT, separate folder
* (regression_estimates/FI's own output data folder - see
* 00A_master_conditions_FI.do's "kept separate... to avoid colliding"
* note on that global), so this chart could never actually find the file;
* $dir_input_data is regression_estimates/FI's own name for
* data_construction/FI's data folder (confirmed identical to $dir_data,
* per 07_reg_retirement_FI.do's own header note and
* 00A_master_conditions_FI.do's global definitions) - that is what
* actually needs to be read here.
file write `retsum' "<h2>Retirement transition rate by year (drtren)</h2>" _n
file write `retsum' `"<p class=meta>Rate = n entered retirement (drtren==1) / (n not-retired (drtren==0) + n entered retirement (drtren==1)) &times; 100, i.e. the share of the AT-RISK population (drtren not missing) that transitioned into retirement that year - drtren itself needs the prior wave's row for the same idperson (=upid) to be non-missing, so this reflects the actual estimation-relevant population, not the raw EU-SILC survey/register variables' own coverage.</p>"' _n

local drtrenfile "$dir_input_data/diag_drtren_by_year.dta"
capture use "`drtrenfile'", clear
if _rc != 0 {
    file write `retsum' `"<p class=missing-note>diag_drtren_by_year.dta not found in $dir_input_data - run 02_create_variables_FI.do first to populate this chart.</p>"' _n
}
else {
    gen double pct_transition_drtren = cond(n_drtren_notret + n_drtren_ret > 0, ///
        n_drtren_ret / (n_drtren_notret + n_drtren_ret) * 100, .)
    sort year
    // FI adaptation (2026-10-02, tiinasav): Finnish Centre for Pensions (ETK)
    // new retirees drawn on top of the drtren bars, at the user's request, as
    // an external validation series. Read from
    // source_data_external/retirement/etk_new_retirees_FI.csv (built from the
    // archived raw ETK extract elsi_k01_laji_*.csv, see that folder's README).
    // ETK publishes counts, not a rate, so the line uses its own (right) axis:
    // thousands of persons who started an own pension that year, part-time
    // pensions (osa-aikaelake) excluded, at the user's request; partial early
    // old-age pensions are included in the solid line and excluded in the
    // dashed one. Compare the year-to-year pattern, not the level. The chart is
    // drawn as before (bars only) if the file is missing; graph bar was
    // replaced by twoway bar so lines can be overlaid.
    local etkfile "$dir_work/source_data_external/retirement/etk_new_retirees_${country}.csv"
    local has_etk 0
    capture confirm file "`etkfile'"
    if _rc == 0 {
        tempfile drtren_yr
        quietly save `drtren_yr'
        import delimited using "`etkfile'", clear case(lower) varnames(1)
        capture confirm variable year etk_own_excl_parttime etk_own_excl_parttime_ppe
        if _rc == 0 {
            gen double etk_k = etk_own_excl_parttime / 1000
            gen double etk_k_noppe = etk_own_excl_parttime_ppe / 1000
            keep year etk_k etk_k_noppe
            tempfile etk_yr
            quietly save `etk_yr'
            use `drtren_yr', clear
            quietly merge 1:1 year using `etk_yr', keep(master match) nogen
            local has_etk 1
        }
        else {
            use `drtren_yr', clear
            file write `retsum' `"<p class=missing-note>etk_new_retirees_${country}.csv found but lacks year / etk_own_excl_parttime / etk_own_excl_parttime_ppe - ETK series not drawn.</p>"' _n
        }
        sort year
    }
    local etk_plot ""
    local etk_leg "legend(off)"
    local etk_ax ""
    if `has_etk' == 1 {
        local etk_ax `"ytitle("New own pensions (1000s)", axis(2)) ylabel(0(20)100, angle(horizontal) axis(2))"'
        local etk_plot "(connected etk_k year, yaxis(2) lcolor(black) mcolor(black) msymbol(O) msize(small)) (line etk_k_noppe year, yaxis(2) lcolor(black) lpattern(dash))"
        local etk_leg `"legend(order(1 "EU-SILC panel: transition rate (%, left axis)" 2 "ETK: new own pensions excl. part-time pension (1000s, right axis)" 3 "ETK: same, also excl. partial early old-age pension") position(6) cols(1) size(small))"'
    }
    twoway (bar pct_transition_drtren year, barwidth(0.7) color("22 163 74") lcolor("21 128 61")) `etk_plot', ///
        `etk_leg' `etk_ax' ///
        xlabel(2004(1)2024, labsize(vsmall) angle(45)) xtitle("") ///
        ytitle("Transition rate (%)") ylabel(, angle(horizontal)) ///
        title("Retirement transition rate by year (drtren)", color("29 78 216") size(medium)) ///
        graphregion(color(white)) ///
        ysize(8) xsize(14)
    capture graph export "$dir_reg_out/graphs/drtren_transition_rate_`cc'.png", width(2200) replace
    if fileexists("$dir_reg_out/graphs/drtren_transition_rate_`cc'.png") {
        local etk_cap ""
        if `has_etk' == 1 local etk_cap " Black lines (right axis): Finnish Centre for Pensions (ETK), persons resident in Finland who started an own earnings-related or national pension that year, all ages, in thousands - part-time pensions excluded; solid line includes, dashed line excludes, the partial early old-age pension (from 2017). Source: ETK statistical database, table elsi_k01_laji (source_data_external/retirement/). ETK gives counts, the bars a rate, so compare the year-to-year pattern, not the level. EU-SILC retirement is self-reported (pl031 = retired), ETK counts pensions started; a partial early old-age pension recipient who keeps working may report employed in EU-SILC."
        file write `retsum' `"<figure><img src="graphs/drtren_transition_rate_`cc'.png" alt="Retirement transition rate by year (drtren)"><figcaption>Retirement transition rate (%) by year, from drtren - the actual dependent variable R1a/R1b estimate (source: graphs/drtren_transition_rate_`cc'.png).`etk_cap'</figcaption></figure>"' _n
    }
}

* --- dlrtrd "0 0 NA 1" bridge-gap resolution count by year ---
// FI adaptation (2026-08-31, tiinasav): at the user's request - originally
// (entry 279) this showed how many dlrtrd==-9 rows were "bridge" gaps
// (nearest earlier known year a confirmed 0, nearest later known year a
// confirmed 1) that entry 277's dlrtrd backfill and drtren fix
// deliberately left unresolved. As of this same day, 02_create_variables_FI.do
// now RESOLVES every such row instead - one random draw per gap, uniform
// over the candidate years within it (a fair coin flip for a
// single-missing-year gap) - flagged via flag_dlrtrd_bridge_imputed, since
// this is an assumption about timing, not a deduction (see chat discussion
// for why leaving it unresolved was itself found to be a systematic, not
// neutral, source of undercounted transitions - the years/people most
// likely to have this exact gap are, by construction, the ones actually
// transitioning). This table now shows how many rows were resolved this
// way each year, not how many remain open (there are none left). Reads
// diag_dlrtrd_bridge01_by_year.dta, saved by 02_create_variables_FI.do
// right after the dlrtrd backfill, to ${dir_data} via $dir_input_data
// (regression_estimates/FI's own name for that same folder - $dir_reg_data
// is a different, separate folder this file never gets saved to).
file write `retsum' `"<h2>dlrtrd "0 0 NA 1" bridge-gap resolution count by year</h2>"' _n
file write `retsum' `"<p class=meta>Per year: n bridge = rows where dlrtrd was missing (-9) but the nearest EARLIER known year for the same person was a confirmed 0 (not yet retired) and the nearest LATER known year a confirmed 1 (retired) - a genuine transition somewhere inside the gap. These are now RESOLVED in 02_create_variables_FI.do via one random draw per gap (uniform over the candidate years - see flag_dlrtrd_bridge_imputed), not left as -9, so this table shows how many rows were imputed this way each year. Avg gap (years) = mean number of years between the two known bookend years for that row's own bridge (2 = the minimal case, exactly one missing year in between, e.g. the chat's own "0 0 NA 1" example) - i.e. how many candidate years the random draw chose between.</p>"' _n

local bridgefile "$dir_input_data/diag_dlrtrd_bridge01_by_year.dta"
capture use "`bridgefile'", clear
if _rc != 0 {
    file write `retsum' `"<p class=missing-note>diag_dlrtrd_bridge01_by_year.dta not found in $dir_input_data - run 02_create_variables_FI.do first to populate this table.</p>"' _n
}
else {
    sort year
    file write `retsum' "<table><thead><tr><th>Year</th><th class=r>n bridge</th><th class=r>Avg gap (years)</th></tr></thead><tbody>" _n
    local nrows = _N
    forvalues i = 1/`nrows' {
        local yr    = year[`i']
        local nbr   = n_bridge_01[`i']
        local avgap = avg_gap_length_years[`i']
        local avgap_str = cond(missing(`avgap'), "—", strofreal(`avgap', "%9.1f"))
        file write `retsum' `"<tr><td>`yr'</td><td class=r>`nbr'</td><td class=r>`avgap_str'</td></tr>"' _n
    }
    file write `retsum' "</tbody></table>" _n
}

* --- dlrtrd bridge-gap: raw missing-row year vs. randomly landed year ---
// FI adaptation (2026-09-01, tiinasav): additional diagnostic requested by
// the user, to test whether the bridge-gap fix's small per-year effect
// (e.g. 2020's drtren transition rate only rose from 2.22% to 2.57%, well
// under the naive back-of-envelope projection from the 180 bridge rows
// dated 2020 above) is because a multi-year gap's single random draw can
// spread the resolved transition into a DIFFERENT calendar year than the
// one the raw missing rows were dated in. Reads
// diag_dlrtrd_bridge_landed_by_year.dta, saved by 02_create_variables_FI.do
// right after the bridge-gap resolution block.
file write `retsum' `"<h2>dlrtrd bridge-gap: raw missing-row year vs. randomly landed year</h2>"' _n
file write `retsum' `"<p class=meta>Per year Y: n rows dated Y = existing -9 rows that were part of a "0 0 NA 1" bridge gap and happened to be dated Y (same measure as "n bridge" in the table above). n landed Y = number of bridge GAP INSTANCES (not rows - a multi-year gap is one instance) whose random draw actually placed the transition in Y, i.e. the year dlrtrd first becomes 1 and drtren==1 fires. If a year's raw missingness (e.g. 2020) is much higher than its landed count, and neighbouring years' landed counts rise instead, that confirms the fix is spreading a concentrated raw-data gap across nearby years rather than resolving it into the year it likely belongs to.</p>"' _n

local landedfile "$dir_input_data/diag_dlrtrd_bridge_landed_by_year.dta"
capture use "`landedfile'", clear
if _rc != 0 {
    file write `retsum' `"<p class=missing-note>diag_dlrtrd_bridge_landed_by_year.dta not found in $dir_input_data - run 02_create_variables_FI.do first to populate this table.</p>"' _n
}
else {
    sort year
    file write `retsum' "<table><thead><tr><th>Year</th><th class=r>n rows dated Y</th><th class=r>n landed Y</th><th class=r>Difference</th></tr></thead><tbody>" _n
    local nrows = _N
    forvalues i = 1/`nrows' {
        local yr    = year[`i']
        local ndat  = n_bridge_rows_dated_year[`i']
        local nland = n_bridge_landed[`i']
        local diff  = `nland' - `ndat'
        file write `retsum' `"<tr><td>`yr'</td><td class=r>`ndat'</td><td class=r>`nland'</td><td class=r>`diff'</td></tr>"' _n
    }
    file write `retsum' "</tbody></table>" _n
}

* --- Model summary table ---
file write `retsum' "<h2>Model summary</h2>" _n
file write `retsum' `"<p class=meta>One row per model, exactly as recorded during the last run of 07_reg_retirement_FI.do - model type, N, fit statistic, the sample if-condition, the full estimation command, and the VCV eigenvalue stability-check result (max eigenvalue / min-max ratio) that script already computes and displays for each model. <b>Status</b> reflects that same check: PASS if both the largest eigenvalue of the model's own trimmed coefficient covariance matrix is at least 1e-12 (not near-singular) and the smallest/largest eigenvalue ratio is at least 1e-12 (not ill-conditioned); FAIL if either threshold is breached (halts the run in production mode) - or WARN instead of FAIL if retirement_debug_mode was 1 at estimation time (the check still ran and still failed, but the run was allowed to continue). For what to actually look at in these numbers from SimPaths's own perspective, see the "Models overview" tab on the index page.</p>"' _n

local modeltype_R1a "probit"
local modeltype_R1b "probit"

* FI adaptation (2026-08-19, tiinasav): collapsed "Variables" glossary for
* the Sample if-condition column, at the user's request - same pattern as
* 10B_parametric_matching_process_summary_FI.do's own prototype. Covers the
* variables in r1a_if_condition/r1b_if_condition (00A_master_conditions_FI.do);
* the age threshold those globals also reference (age_can_retire) resolves
* to a plain number in the if-condition text below, not a variable name.
* Definitions traced from data_construction/FI/02_create_variables_FI.do's
* own gen/rename/label var/label define statements.
file write `retsum' "<details><summary>Variables (Sample if-condition)</summary><ul>" _n
file write `retsum' `"<li><b>dag</b> - age (stm minus birth year).</li>"' _n
file write `retsum' `"<li><b>dcpst</b> - partnership status: 1 partnered, 2 single.</li>"' _n
file write `retsum' `"<li><b>ssscp</b> (R1b only) - indicator: partnership is same-sex (dcpst==1 and both partners share the same dgn).</li>"' _n
file write `retsum' `"<li><b>flag_deceased</b> - indicator: person has died (excluded from the estimation sample).</li>"' _n
file write `retsum' "</ul></details>" _n

file write `retsum' `"<p class=wbhint>Source: diag_07_regression_summary_FI.dta ($dir_reg_data)</p>"' _n

local diagfile "$dir_reg_data/diag_07_regression_summary_FI.dta"
capture use "`diagfile'", clear
if _rc != 0 {
    file write `retsum' `"<p class=missing-note>diag_07_regression_summary_FI.dta not found in $dir_reg_data - run 07_reg_retirement_${cc}.do first to populate this table.</p>"' _n
}
else if _N == 0 {
    file write `retsum' `"<p class=missing-note>diag_07_regression_summary_FI.dta exists but has no rows - the script ran but its own model block(s) may have errored before reaching the frame-append step.</p>"' _n
}
else {
    * FI adaptation (2026-08-03, tiinasav): a diag_07_regression_summary_FI.dta
    * saved by a run of 07_reg_retirement_FI.do from BEFORE today's edit
    * (which added the stability_max_eig/stability_min_ratio/corr_best_abs/
    * corr_pos_i/corr_pos_j/check_status columns) won't have them yet -
    * reading such a stale file would otherwise crash the loop below with
    * "stability_max_eig not found". Backfill all as missing/empty if not
    * already present, so this report still renders (showing "—" in those
    * columns) instead of erroring; re-run 07_reg_retirement_FI.do to get
    * real values.
    capture confirm variable stability_max_eig
    if _rc != 0 gen double stability_max_eig = .
    capture confirm variable stability_min_ratio
    if _rc != 0 gen double stability_min_ratio = .
    capture confirm variable corr_best_abs
    if _rc != 0 gen double corr_best_abs = .
    capture confirm variable corr_pos_i
    if _rc != 0 gen double corr_pos_i = .
    capture confirm variable corr_pos_j
    if _rc != 0 gen double corr_pos_j = .
    capture confirm variable check_status
    if _rc != 0 gen str64 check_status = ""

    * FI adaptation (2026-08-04, tiinasav): fixed a pre-existing off-by-one -
    * this colgroup had one fewer <col> than the thead below has <th> cells
    * even before today's edit (13 vs 14, now 14 vs 15 after adding "Model
    * type") - harmless in practice (browsers just default the width of the
    * uncovered trailing column) but not intentional; added the missing
    * <col class=narrow>.
    file write `retsum' `"<table><colgroup><col class=narrow><col class=modeltype><col class=narrow><col class=narrow><col class=narrow><col class=narrow><col class=narrow><col class=narrow><col class=narrow><col class=narrow><col class=narrow><col class=narrow><col class=narrow><col class=wide><col class=wide></colgroup>"' _n
    file write `retsum' `"<thead><tr><th>Process</th><th>Model type</th><th>Status</th><th class=r>N</th><th>Fit stat</th><th class=r>Value</th><th class=r>Chi2</th><th class=r>Log-lik</th><th class=r>Max eigenvalue</th><th class=r>Min/Max ratio</th><th class=r>Max |corr|</th><th class=r>Corr pos i</th><th class=r>Corr pos j</th><th>Sample if-condition</th><th>Full spec (e(cmdline))</th></tr></thead><tbody>"' _n

    local nrows = _N
    forvalues i = 1/`nrows' {
        local v_process = process[`i']
        local v_modeltype = "`modeltype_`v_process''"
        if `"`v_modeltype'"' == "" local v_modeltype "—"

        * FI adaptation (2026-08-03, tiinasav): render check_status as a
        * colour-coded badge, mirroring 05_reg_health_FI.do's health summary.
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

        local v_corrabs = "—"
        if !missing(corr_best_abs[`i']) local v_corrabs = string(corr_best_abs[`i'], "%9.4f")

        local v_corri = "—"
        if !missing(corr_pos_i[`i']) local v_corri = string(corr_pos_i[`i'], "%9.0f")

        local v_corrj = "—"
        if !missing(corr_pos_j[`i']) local v_corrj = string(corr_pos_j[`i'], "%9.0f")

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

        file write `retsum' `"<tr><td>`v_process'</td><td><span class="badge badge-model">`v_modeltype'</span></td><td>`v_status'</td><td class=r>`v_n'</td><td>`v_fitname'</td><td class=r>`v_fitval'</td><td class=r>`v_chi2'</td><td class=r>`v_ll'</td><td class=r>`v_maxeig'</td><td class=r>`v_minratio'</td><td class=r>`v_corrabs'</td><td class=r>`v_corri'</td><td class=r>`v_corrj'</td><td class=mono>`v_ifcond'</td><td class=mono>`v_spec'</td></tr>"' _n
    }
    file write `retsum' "</tbody></table>" _n

    * FI adaptation (2026-08-06, tiinasav): explicit, prominent warning, at
    * the user's request - see 05B_reg_health_summary_FI.do's own identical
    * addition for the full rationale (a WARN badge alone is too easy to
    * miss). R1a/R1b's own checks are gated by retirement_debug_mode.
    quietly count if regexm(check_status, "^WARN")
    if r(N) > 0 {
        file write `retsum' `"<p class=missing-note><b>Warning:</b> at least one model above ran with <code>retirement_debug_mode = 1</code> and had a numerical-stability check that would otherwise have HALTED the run (ill-conditioned or near-singular trimmed variance-covariance matrix) - downgraded to a warning instead of a hard stop. <b>This is not a production-quality result.</b> Hover the WARN badge above for the exact reason. Set <code>retirement_debug_mode = 0</code> in <code>00A_master_conditions_FI.do</code> and re-run before treating these coefficients as final.</p>"' _n
    }

    * FI adaptation (2026-08-07, tiinasav): "Tests for model" section, at the
    * user's request - see 01B_reg_education_summary_FI.do's own identical
    * addition for the full rationale. Both R1a and R1b have both tests in
    * this file, so both always get a heading here.
    file write `retsum' "<h2>Tests for model</h2>" _n
    forvalues i = 1/`nrows' {
        local t_process = process[`i']
        local t_rawstatus = check_status[`i']
        if regexm("`t_rawstatus'", "^PASS|^FAIL|^WARN") {
            file write `retsum' `"<h3>`t_process'</h3>"' _n
            file write `retsum' "<h4>Near-singularity / ill-conditioning</h4>" _n
            local t_maxeig = "—"
            if !missing(stability_max_eig[`i']) local t_maxeig = string(stability_max_eig[`i'], "%9.2e")
            local t_minratio = "—"
            if !missing(stability_min_ratio[`i']) local t_minratio = string(stability_min_ratio[`i'], "%9.2e")
            if regexm("`t_rawstatus'", "^PASS") local t_status `"<span class="badge badge-pass">PASS</span>"'
            else if regexm("`t_rawstatus'", "^FAIL") local t_status `"<span class="badge badge-fail" title="`t_rawstatus'">FAIL</span>"'
            else local t_status `"<span class="badge badge-warn" title="`t_rawstatus'">WARN</span>"'
            file write `retsum' `"<p class=meta>Max eigenvalue: <b>`t_maxeig'</b> (must be at least 1e-12) | Min/Max ratio: <b>`t_minratio'</b> (must be at least 1e-12) | Result: `t_status'</p>"' _n

            if !missing(corr_best_abs[`i']) {
                local t_corrabs = string(corr_best_abs[`i'], "%9.4f")
                file write `retsum' "<h4>Post-estimation coefficient correlation</h4>" _n
                file write `retsum' `"<p class=meta>Highest |correlation| between any two of this model's own trimmed coefficients: <b>`t_corrabs'</b> - see the full matrix below.</p>"' _n
            }
        }
    }
}

* --- R1a/R1b: post-estimation coefficient correlation matrix ---
* FI adaptation (2026-08-07, tiinasav): renders the FULL trimmed-coefficient
* correlation matrix computed by 07_reg_retirement_FI.do's own
* corr_best_abs diagnostic (persisted to
* diag_vtrimmed_corr_retirement_FI.dta), at the user's request, mirroring
* 05B_reg_health_summary_FI.do's own identical addition for H1 - R1a and
* R1b both have this diagnostic (plain probits, no pl()-structure to
* collapse, unlike H1).
file write `retsum' "<h2>Post-estimation coefficient correlation matrix</h2>" _n
file write `retsum' `"<p class=meta>Correlation between every pair of each model's own ESTIMATED COEFFICIENTS (from the trimmed <code>e(V)</code>) - the same object the Model summary table's own <code>Max |corr|</code> column already summarizes as a single highest-|correlation| pair; this shows the complete matrix behind that number. A high value here means two coefficients are hard for the model to tell apart empirically (near-collinear in estimation), which is what actually drives the near-singularity/ill-conditioning check above. Values are signed (this is a correlation, not |correlation|); a cell is highlighted at or above <b>${coef_corr_threshold_FI}</b> in absolute value.</p>"' _n

local vtrimdiagfile "$dir_reg_data/diag_vtrimmed_corr_retirement_FI.dta"
capture use "`vtrimdiagfile'", clear
if _rc != 0 {
    file write `retsum' `"<p class=missing-note>diag_vtrimmed_corr_retirement_FI.dta not found in $dir_reg_data - run 07_reg_retirement_${cc}.do first to populate this matrix.</p>"' _n
}
else if _N == 0 {
    file write `retsum' `"<p class=missing-note>diag_vtrimmed_corr_retirement_FI.dta exists but has no rows.</p>"' _n
}
else {
    foreach m in R1a R1b {
        file write `retsum' `"<h3>`m'</h3>"' _n
        quietly count if model == "`m'"
        if r(N) == 0 {
            file write `retsum' `"<p class=missing-note>No rows for `m' in diag_vtrimmed_corr_retirement_FI.dta - its corr_best_abs diagnostic in 07_reg_retirement_FI.do may not have run yet.</p>"' _n
        }
        else {
            preserve
            quietly keep if model == "`m'"
            local nf = _N

            * Reconstruct this model's own coefficient order (var1 always
            * precedes var2 within its own pair - see 07_reg_retirement_FI.do's
            * own i<j loop that built this file) via a first-appearance scan.
            local varorder ""
            forvalues i = 1/`nf' {
                local vv1 = var1[`i']
                local vv2 = var2[`i']
                local hasv1 : list vv1 in varorder
                if !`hasv1' local varorder `"`varorder' `vv1'"'
                local hasv2 : list vv2 in varorder
                if !`hasv2' local varorder `"`varorder' `vv2'"'
            }
            local nvars : word count `varorder'

            * Symmetric signed correlation matrix; diagonal fixed at 1.
            matrix Mvtrim3 = J(`nvars', `nvars', .)
            forvalues k = 1/`nvars' {
                matrix Mvtrim3[`k',`k'] = 1
            }
            forvalues i = 1/`nf' {
                local vv1 = var1[`i']
                local vv2 = var2[`i']
                local posi : list posof "`vv1'" in varorder
                local posj : list posof "`vv2'" in varorder
                if !missing(corr[`i']) {
                    matrix Mvtrim3[`posi',`posj'] = corr[`i']
                    matrix Mvtrim3[`posj',`posi'] = corr[`i']
                }
            }

            file write `retsum' `"<div class=matrixwrap>"' _n
            file write `retsum' `"<table class=corrmatrix><thead><tr><th class=corner></th>"' _n
            forvalues c = 1/`nvars' {
                local vc : word `c' of `varorder'
                file write `retsum' `"<th class=colhead>`vc'</th>"' _n
            }
            file write `retsum' "</tr></thead><tbody>" _n
            forvalues r = 1/`nvars' {
                local vr : word `r' of `varorder'
                file write `retsum' `"<tr><th class=rowhead>`vr'</th>"' _n
                forvalues c = 1/`nvars' {
                    local mval = Mvtrim3[`r',`c']
                    local cellcls ""
                    local celltxt "—"
                    if `r' == `c' {
                        local cellcls " class=diag"
                        local celltxt "1.000"
                    }
                    else if `mval' < . {
                        local celltxt = string(`mval', "%6.3f")
                        if abs(`mval') >= ${coef_corr_threshold_FI} local cellcls " class=sig"
                    }
                    file write `retsum' `"<td`cellcls'>`celltxt'</td>"' _n
                }
                file write `retsum' "</tr>" _n
            }
            file write `retsum' "</tbody></table>" _n
            file write `retsum' "</div>" _n
            restore
        }
    }
}

* --- Explanatory variables and outcome (effect sizes) ---
* FI adaptation (2026-08-04, tiinasav): at the user's request - see
* 01B_reg_education_summary_FI.do's own note for the full rationale.
file write `retsum' "<h2>Explanatory variables and outcome (effect sizes)</h2>" _n
file write `retsum' `"<p class=meta>Full per-regressor coefficient table for each model, read directly from raw_results/retirement/retirement.xlsx (the same effect-size table 07_reg_retirement_FI.do has always computed via r(table), for internal validation - this is not the same file as reg_retirement.xlsx's own point-estimate-only sheets used by SimPaths itself). Regressor names shown here are r(table)'s own colstripe, i.e. Dag_c (age centered at ${age_can_retire}) and Dag_c_sq (= Dag_c^2) - the actual, already-centered terms used in the estimation command - not raw Dag/Dag_sq; see this script's own header note on the age-centering reparameterisation and the Dag_sq to Dag_c_sq rename. Rows with P-value &lt; 0.05 are highlighted.</p>"' _n
file write `retsum' `"<p class=wbhint>Reading the variable names in the ESTIMATION COMMAND (as written in 07_reg_retirement_FI.do): a capitalized name (Dgn, Dag, ...) is this script's own copy of the lowercase EU-SILC source variable. Prefixes l./li. mean "lagged one period" (li. combines the lag with Stata's own factor operator, i.); an "_Sp" suffix marks the SPOUSE's own characteristic, not the respondent's. Suffix _sq means squared; _L1 on a variable built by this script (rather than via Stata's live operator) means the same "lagged one period".</p>"' _n
file write `retsum' `"<p class=wbhint>Reading the variable names in the TABLE BELOW: this is Stata's own r(table) column-name notation, not the source code above. A bare factor level with no lag looks like "1.Dgn" (level 1 of Dgn) or "0b.Dgn" (level 0, marked "b" for base - Stata's own placeholder for the omitted/reference category, its coefficient fixed at exactly 0 by construction, Std. Err./P-value/CI blank, not a real estimate). A plain lag (l., with no factor operator) would show no level digit at all, but this script has no such term directly in its estimation commands - every live lag here combines with Stata's OWN factor operator (li.), e.g. "1L.Deh_c4_Low" means Deh_c4_Low, lagged one period (the leading "1" is Stata's mechanical level marker on an already-binary variable, not a separate category to interpret). A name like Elig_pen_L1 is this script's own pre-baked lag instead - built with a plain _L1 suffix rather than Stata's live operator - so it carries no level digit either.</p>"' _n
file write `retsum' `"<p class=wbhint>Variable types: an indicator is Stata's own term (help fvvarlist) for a 0/1 variable representing one level of a factor - a name ending in a category label (e.g. _Low, _Student) is one of these; a bare name like Elig_pen or Reached_Retirement_Age is itself already a 0/1 indicator, not a level of some other factor. A factor is the underlying multi-level categorical variable a set of indicators are drawn from. Rather than a separate shared list, each model's own "Variables" glossary below gives the full level set for every factor it uses, right alongside the plain description of every other regressor (continuous or otherwise) - all of a model's variables in one place.</p>"' _n

local effect_sheet1 "Process R1a"
local effect_label1 "R1a - outcome: drtren (probability of retiring, single individuals)"
local effect_graph1 "r1a_effects"
local effect_graphtitle1 "R1a - outcome: drtren (single)"
local effect_sheet2 "Process R1b"
local effect_label2 "R1b - outcome: drtren (probability of retiring, partnered individuals)"
local effect_graph2 "r1b_effects"
local effect_graphtitle2 "R1b - outcome: drtren (partnered)"

* FI adaptation (2026-09-08, tiinasav): reg_retirement.xlsx's own sheet
* names (point-estimate+VCV layout, distinct from the "Process R1a"/
* "Process R1b" raw_results sheet names above) - used by the new FI-vs-PL
* comparison chart below.
local effect_sheet_reg1 "R1a"
local effect_sheet_reg2 "R1b"

* FI adaptation (2026-12-10, tiinasav): the histograms of the predicted values
* are drawn here from the saved sample files (before: in 07_reg_retirement_FI.do, so a
* standalone run of this report showed old figures).
do "$dir_scripts/pred_hist_FI.do" "R1a_sample" "p" "in_sample == 1" "R1a: predicted probability of retiring (single)" "Predicted probability" "0.02" "r1a_predicted_prob_`cc'.png"
do "$dir_scripts/pred_hist_FI.do" "R1b_sample" "p" "in_sample == 1" "R1b: predicted probability of retiring (partnered)" "Predicted probability" "0.02" "r1b_predicted_prob_`cc'.png"
* FI adaptation (2026-08-04, tiinasav): moved next to each model's own
* predictor-effect chart below, at the user's request - see
* 01B_reg_education_summary_FI.do's own note on this same move.
local imgfile1 "graphs/r1a_predicted_prob_`cc'.png"
local imgcap1  "R1a: predicted probability of retiring, single"
local imgfile2 "graphs/r1b_predicted_prob_`cc'.png"
local imgcap2  "R1b: predicted probability of retiring, partnered"

forvalues k = 1/2 {
    file write `retsum' `"<h3>`effect_label`k''</h3>"' _n

    * FI adaptation (2026-08-04, tiinasav): moved before the effect-size
    * table below, at the user's request, so the reader learns what each
    * regressor means before meeting it in the table.
    if `k' == 1 {
        file write `retsum' "<details><summary>Variables (R1a)</summary><ul>" _n
        file write `retsum' `"<li><b>drtren</b> (outcome, indicator) - retires this year.</li>"' _n
        file write `retsum' `"<li><b>Dgn</b> (factor: dgn, 2 levels) - gender: 0 Female (base), 1 Male.</li>"' _n
        file write `retsum' `"<li><b>Dag_c</b> (continuous) - age, centered at the eligible/statutory retirement age.</li>"' _n
        file write `retsum' `"<li><b>Dag_c_sq</b> (continuous) - centered age squared (not the raw Dag_sq used by every other model - see this script's own header note).</li>"' _n
        file write `retsum' `"<li><b>Elig_pen / Elig_pen_L1</b> (indicators) - pension eligibility, current period / lagged.</li>"' _n
        file write `retsum' `"<li><b>Deh_c4_Medium / Deh_c4_Low</b> (factor: deh_c4, lagged) - own education-level dummies for Medium and Low, relative to the omitted Na+High reference (deh_c4's other two levels; neither has its own dummy in this model).</li>"' _n
        file write `retsum' `"<li><b>Reached_Retirement_Age</b> (indicator) - has reached the statutory retirement age this period.</li>"' _n
        file write `retsum' `"<li><b>Les_c3_NotEmployed</b> (factor: les_c3, lagged) - own employment-status dummy for NotEmployed, built from les_c4 as Java reads it: 1 if not employed or retired, 0 if employed or a student; this model includes only this one dummy (not Student), so it contrasts NotEmployed against Employed+Student combined.</li>"' _n
        file write `retsum' `"<li><b>Ydses_c5_Q2-Q5</b> (factor: ydses_c5, lagged) - household income-quintile dummies for Q2-Q5, relative to the omitted Q1 (lowest) reference.</li>"' _n
        file write `retsum' `"<li><b>Dlltsd</b> (indicator, lagged) - had a limiting long-standing illness/disability last year.</li>"' _n
        // FI adaptation (2026-09-04, tiinasav): drgn1 restored to 4 NUTS2012 groups, numbered to match EUROMOD's own donor-file region variable - was 3.
        file write `retsum' `"<li><b>drgn1 region dummies</b> (factor: drgn1, 4 levels) - 1 Länsi-Suomi (FI19), 2 Helsinki-Uusimaa (FI1B), 3 Etelä-Suomi (FI18/FI1C), 4 Pohjois- ja Itä-Suomi (FI13/FI1A/FI1D); Stata picks its own omitted base.</li>"' _n
        file write `retsum' `"<li><b>Year_transformed</b> (continuous) - survey year, centered on 2000.</li>"' _n
        // FI adaptation (2026-10-01, tiinasav): Y2020/Y2021 added to the model (SimPathsEU's original COVID-year convention).
        file write `retsum' `"<li><b>Y2020 / Y2021</b> (indicators) - year dummies for 2020 and 2021 (COVID years; 2021 is also the EU-SILC register-based activity-status break). Added 2026-10-01.</li>"' _n
        file write `retsum' "</ul></details>" _n
    }
    else if `k' == 2 {
        file write `retsum' "<details><summary>Variables (R1b)</summary><ul>" _n
        file write `retsum' `"<li><b>drtren</b> (outcome, indicator) - retires this year. Same own-side regressors as R1a (Dgn, Dag_c, Dag_c_sq, Elig_pen, Elig_pen_L1, Deh_c4_Medium/Low, Reached_Retirement_Age, Les_c3_NotEmployed, Ydses_c5_Q2-Q5, Dlltsd, region, Year_transformed - same types and omitted references as R1a's own glossary above) plus:</li>"' _n
        file write `retsum' `"<li><b>Reached_Retirement_Age_Les</b> (interaction) - interaction of reached-retirement-age with own lagged not-employed status.</li>"' _n
        file write `retsum' `"<li><b>Reached_Retirement_Age_Sp / Elig_pen_Sp / Elig_pen_L1_Sp</b> (indicators) - the SPOUSE's own reached-retirement-age / pension-eligibility (current, lagged) indicators.</li>"' _n
        file write `retsum' `"<li><b>Lessp_c3_Student / Lessp_c3_NotEmployed</b> (factor: lessp_c3, lagged) - the SPOUSE's own employment-status dummies for Student and NotEmployed, relative to the omitted Employed reference (both non-Employed levels have their own dummy here, unlike the own-side Les_c3_NotEmployed above).</li>"' _n
        file write `retsum' `"<li><b>Dlltsdsp</b> (indicator, lagged) - the SPOUSE's own limiting long-standing illness/disability last year.</li>"' _n
        // FI adaptation (2026-10-01, tiinasav): Y2020/Y2021 added to the model (SimPathsEU's original COVID-year convention).
        file write `retsum' `"<li><b>Y2020 / Y2021</b> (indicators) - year dummies (COVID years; 2021 is also the EU-SILC register-based activity-status break), added 2026-10-01. PL's Y2022/Y2023 (last two sample years, added in its 2026-01 re-estimation with no documented reason) were removed from FI on 2026-10-01.</li>"' _n
        file write `retsum' "</ul></details>" _n
    }

    file write `retsum' `"<p class=wbhint>Source: reg_retirement.xlsx, sheet "`effect_sheet_reg`k''"</p>"' _n
    capture import excel "$dir_reg_out/reg_retirement.xlsx", sheet("`effect_sheet_reg`k''") clear
    if _rc != 0 {
        file write `retsum' `"<p class=missing-note>Sheet "`effect_sheet_reg`k''" not found in reg_retirement.xlsx - run 07_reg_retirement_${cc}.do first to populate it.</p>"' _n
    }
    else {
        * FI adaptation (2026-09-10, tiinasav): table switched from the raw
        * r(table) dump (raw_results/retirement/retirement.xlsx) to this
        * pipeline's own final Java-facing export (reg_retirement.xlsx), at
        * the user's request - see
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

        file write `retsum' `"<table><colgroup><col class=wide><col class=num><col class=num><col class=num></colgroup>"' _n
        file write `retsum' `"<thead><tr><th>Explanatory variable</th><th class=r>Coef. (b)</th><th class=r>SE</th><th class=r>z</th></tr></thead><tbody>"' _n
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

            file write `retsum' `"<tr`v_rowcls'><td class=mono>`v_reg'</td><td class=r>`v_b'</td><td class=r>`v_se'</td><td class=r>`v_z'</td></tr>"' _n
        }
        file write `retsum' "</tbody></table>" _n

        * FI adaptation (2026-09-10, tiinasav): predictor bar chart
        * re-derived from the same reg_retirement.xlsx sheet (coefficient +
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
            * short - see that file's own fuller note for the root cause;
            * applied here too for consistency across every *B script
            * sharing this same formula.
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
            file write `retsum' `"<figure><img src="graphs/`effect_graph`k''_`cc'.png" alt="Predictor effect sizes for `effect_graphtitle`k''"><figcaption>Predictor effect sizes (blue = significant positive (|z|&gt;1.96), red = significant negative, grey = not significant; source: graphs/`effect_graph`k''_`cc'.png)</figcaption></figure>"' _n
        }

        * FI adaptation (2026-09-08, tiinasav): FI-vs-PL comparison chart
        * (z-value scatter, symmetric-log axes, 1:1 reference line), at the
        * user's request - always sourced from reg_retirement.xlsx's
        * point-estimate+VCV sheet (never
        * raw_results/retirement/retirement.xlsx, even though this file's
        * own table above uses that richer dump), rendered as inline SVG
        * so each point's own regressor name shows on hover via a native
        * <title> tooltip.
        * FI adaptation (2026-09-08, tiinasav): matching is now fully
        * AUTOMATIC (exact string equality on each side's own cleaned
        * regressor name, via Stata's own merge), at the user's request -
        * replaces the earlier hand-typed per-equation cz_fi/cz_pl/cz_disp
        * mapping lists. See CLAUDE.md's own updated "Regression Summary
        * Report Design System" section for the full rationale. Point
        * tooltips show each side's own raw regressor name, not a
        * hand-written phrase.
        *
        * FI adaptation (2026-09-10, tiinasav): no denylist entry is needed
        * here any more. FI's own centered squared term was renamed from
        * Dag_sq to Dag_c_sq in 07_reg_retirement_FI.do (see that script's
        * own header note) specifically so it would stop colliding with
        * PL's raw Dag_sq - Dag_c_sq now falls out to the FI-only unmatched
        * list below by the same general mechanism as any other
        * FI-specific regressor (differing name), rather than needing a
        * forced exclusion. FI's own "Dag_c" (the centered linear term)
        * likewise never risks a false match against PL's plain "Dag".
        capture import excel "$dir_reg_out/reg_retirement.xlsx", sheet("`effect_sheet_reg`k''") clear
        local cz_import_rc = _rc
        if `cz_import_rc' != 0 {
            file write `retsum' `"<p class=missing-note>Sheet "`effect_sheet_reg`k''" not found in reg_retirement.xlsx - run 07_reg_retirement_${cc}.do first to populate it.</p>"' _n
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
            capture import excel "$dir_scripts/../../../input/PL/reg_retirement.xlsx", ///
                sheet("`effect_sheet_reg`k''") clear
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
            * off _merge, no manual loop needed. (No denylist entry is
            * needed for this model any more - see the note above on the
            * Dag_sq -> Dag_c_sq rename.)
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

                * FI adaptation (2026-09-10, tiinasav): standalone Source
                * line before the chart, at the user's request - mirrors
                * the table's own "<p class=wbhint>Source: ...</p>" line
                * above, for visual parity (previously this info was only
                * inside the long figcaption sentence below, trimmed there
                * now to avoid saying it twice).
                file write `retsum' `"<p class=wbhint>Source: reg_retirement.xlsx (FI) vs. input/PL/reg_retirement.xlsx (PL), sheet "`effect_sheet_reg`k''"</p>"' _n
                file write `retsum' `"<figure><svg viewBox="0 0 `cz_w' `cz_h'" style="max-width:420px" font-family="system-ui,-apple-system,Segoe UI,sans-serif">"' _n
                file write `retsum' `"<style>.cz-ax{stroke:#c3c2b7;stroke-width:1}.cz-sig{stroke:#c3c2b7;stroke-width:1;stroke-dasharray:2 3}.cz-ref{stroke:#989691;stroke-width:1.5;stroke-dasharray:5 4}.cz-tick{fill:#898781;font-size:9px}.cz-lab{fill:#52514e;font-size:10.5px}.cz-pt-pos{fill:#2a78d6;stroke:#ffffff;stroke-width:1.5;cursor:pointer}.cz-pt-neg{fill:#dc2626;stroke:#ffffff;stroke-width:1.5;cursor:pointer}.cz-pt-ns{fill:#9ca3af;stroke:#ffffff;stroke-width:1.5;cursor:pointer}.cz-title{fill:#1d4ed8;font-size:12px;font-weight:600}</style>"' _n
                file write `retsum' `"<text class="cz-title" x="`cz_ml'" y="12" text-anchor="start">`effect_sheet_reg`k'': FI vs. PL z-values</text>"' _n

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
                    file write `retsum' `"<line class="`cz_cls'" x1="`cz_px'" y1="`cz_y1'" x2="`cz_px'" y2="`cz_y2'"/>"' _n
                    file write `retsum' `"<line class="`cz_cls'" x1="`cz_x1'" y1="`cz_py'" x2="`cz_x2'" y2="`cz_py'"/>"' _n
                }

                local cz_d_x1 = string(`cz_ml', "%9.1f")
                local cz_d_y1 = string(`cz_mt' + `cz_ph', "%9.1f")
                local cz_d_x2 = string(`cz_ml' + `cz_pw', "%9.1f")
                local cz_d_y2 = string(`cz_mt', "%9.1f")
                file write `retsum' `"<line class="cz-ref" x1="`cz_d_x1'" y1="`cz_d_y1'" x2="`cz_d_x2'" y2="`cz_d_y2'"/>"' _n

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
                        file write `retsum' `"<line class="cz-ax" x1="`cz_pxs'" y1="`cz_ty1'" x2="`cz_pxs'" y2="`cz_ty2'"/>"' _n
                        file write `retsum' `"<text class="cz-tick" x="`cz_pxs'" y="`cz_tyl'" text-anchor="middle">`cz_lblnum'</text>"' _n

                        local cz_pys = string(`cz_py', "%9.1f")
                        local cz_tx1 = string(`cz_ml' - 3, "%9.1f")
                        local cz_tx2 = string(`cz_ml', "%9.1f")
                        local cz_txl = string(`cz_ml' - 6, "%9.1f")
                        local cz_pysl = string(`cz_py' + 3, "%9.1f")
                        file write `retsum' `"<line class="cz-ax" x1="`cz_tx1'" y1="`cz_pys'" x2="`cz_tx2'" y2="`cz_pys'"/>"' _n
                        file write `retsum' `"<text class="cz-tick" x="`cz_txl'" y="`cz_pysl'" text-anchor="end">`cz_lblnum'</text>"' _n
                    }
                }

                local cz_xt_x = string(`cz_ml' + `cz_pw'/2, "%9.1f")
                local cz_xt_y = string(`cz_h' - 4, "%9.1f")
                file write `retsum' `"<text class="cz-lab" x="`cz_xt_x'" y="`cz_xt_y'" text-anchor="middle">PL z-value</text>"' _n
                local cz_yt_y = string(`cz_mt' + `cz_ph'/2, "%9.1f")
                file write `retsum' `"<text class="cz-lab" x="10" y="`cz_yt_y'" text-anchor="middle" transform="rotate(-90 10 `cz_yt_y')">FI z-value</text>"' _n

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

                    file write `retsum' `"<circle class="`cz_ptcls'" cx="`cz_px'" cy="`cz_py'" r="5"><title>`cz_lbl_v': FI z=`cz_zfi_s', PL z=`cz_zpl_s'</title></circle>"' _n
                }

                file write `retsum' "</svg>" _n

                local cz_fi_disp = subinstr(trim("`cz_unmatched_fi'"), "&", "&amp;", .)
                local cz_fi_disp = subinstr("`cz_fi_disp'", "<", "&lt;", .)
                local cz_fi_disp = subinstr("`cz_fi_disp'", ">", "&gt;", .)
                if `"`cz_fi_disp'"' == "" local cz_fi_disp "(none)"
                local cz_pl_disp = subinstr(trim("`cz_unmatched_pl'"), "&", "&amp;", .)
                local cz_pl_disp = subinstr("`cz_pl_disp'", "<", "&lt;", .)
                local cz_pl_disp = subinstr("`cz_pl_disp'", ">", "&gt;", .)
                if `"`cz_pl_disp'"' == "" local cz_pl_disp "(none)"
                local cz_cap "Hover a point for its own variable name and exact z-values. Point color reflects FI's own coefficient: blue = significant (|z|&gt;1.96) positive, red = significant negative, grey = not significant. Dashed line = 1:1 (y=x); dotted lines = 0 and the +/-1.96 significance boundary on each axis. Regressors are matched automatically by exact name - not included in the comparison (differing name, threshold structure, country-only regressor, or a hand-kept denylist entry - see this section's own code comment) - FI: `cz_fi_disp'; PL: `cz_pl_disp'."
                file write `retsum' `"<figcaption>`cz_cap'</figcaption></figure>"' _n
            }
        }
        * FI adaptation (2026-08-04, tiinasav): predicted-probability
        * diagnostic image moved here, right after this model's own
        * effect-size chart, at the user's request.
        if fileexists("$dir_reg_out/`imgfile`k''") == 0 {
            file write `retsum' `"<p class=missing-note>`imgfile`k'' not found - run 07_reg_retirement_${cc}.do to generate it.</p>"' _n
        }
        else {
            file write `retsum' `"<figure><img src="`imgfile`k''" alt="`imgcap`k''"><figcaption>`imgcap`k'' (source: `imgfile`k'')</figcaption></figure>"' _n
        }
    }

}

// FI adaptation (2026-12-10, tiinasav): word clouds of the explanatory
// variables, one per equation (word size = |z|), written by
// wordcloud_section_FI.do from this run's point-estimate + VCV sheets.
do "$dir_scripts/wordcloud_section_FI.do" `retsum' "$dir_reg_out/reg_retirement.xlsx" "R1a" "" "R1a - retires (single)" "intro"
do "$dir_scripts/wordcloud_section_FI.do" `retsum' "$dir_reg_out/reg_retirement.xlsx" "R1b" "" "R1b - retires (partnered)" ""

// FI adaptation (2026-12-10, tiinasav): the year-by-year fit diagnostic
// is computed here, right before its section, from the saved estimation
// samples (before: in 07_reg_retirement_FI.do, so a standalone run of this report showed
// an old result).
do "$dir_scripts/diag_year_fit_${country}.do" "R1a R1b"

// FI adaptation (2026-10-01, tiinasav): year-by-year fit (time-trend check)
// section, written by diag_year_fit_section_FI.do from diag_year_fit_FI.do's
// results - shows whether the trend captures each year or a year dummy is needed.
do "$dir_scripts/diag_year_fit_section_${country}.do" `retsum' "R1a R1b"

file write `retsum' "</body></html>" _n
file close `retsum'

display "Retirement summary saved to:"
display "`outfile'"

* FI adaptation (2026-08-03, tiinasav): refresh the tabbed index so it
* always reflects whichever regression_estimates/FI summary pages exist
* on disk - same pattern as 01B_reg_education_summary_FI.do calling
* index_FI.do at its own end (see that file's own header note).
* Wrapped in capture so a failure here can never make this script's
* own already-saved report above look like a failed run.
capture noisily do "$dir_scripts/index_FI.do"
if _rc != 0 {
    display as error "WARNING: index_FI.do refresh failed (rc=" _rc ") - the summary report above was saved successfully; the shared index.html tab page was not refreshed this run."
}
