/*******************************************************************************
* PROJECT:  		SimPathsFI
* DO-FILE NAME:  	03B_reg_partnership_summary_FI.do
* DESCRIPTION:  	Builds partnership_summary_FI.html - a standalone
* 					summary report for 03_reg_partnership_FI.do: an
* 					Overview of what that script estimates, a table of
* 					each model's own N/fit-stats/sample if-condition/
* 					full spec/VCV stability check (read from
* 					diag_03_regression_summary_FI.dta), and the
* 					predicted-probability diagnostic histograms
* 					03_reg_partnership_FI.do exports as PNGs.
********************************************************************************
* COUNTRY:  		Finland
* AUTHORS: 			Tiina Sävilammi
* LAST UPDATE:  	December 2026 TS
********************************************************************************
* NOTES:
* 		FI adaptation (2026-08-03, tiinasav): replaces the old monolithic
* 		11B_regression_summary_FI.do (one tab per script, all in a single
* 		HTML) with one summary script per regression script, at the user's
* 		request - matching the per-script summary pattern already used in
* 		data_construction/FI (e.g. 02B_panel_summary_FI.do for
* 		02_create_variables_FI.do) and 01B_reg_education_summary_FI.do for
* 		01_reg_education_FI.do. This page becomes one tab of
* 		regression_estimates/FI/index_FI.do, the same way
* 		education_summary_FI.html becomes a tab of that same index.
*
* 		HOW TO RUN
* 		----------
* 		Option A - automatically, at the end of 03_reg_partnership_FI.do
* 		(which calls this file right after its own "capture log close"),
* 		so this report always reflects the latest run - no manual step
* 		required.
*
* 		Option B - standalone, any time during development: run
* 		00_master_regression_estimates_FI.do's directory-setup section and
* 		00A_master_conditions_FI.do first in this Stata session (sets
* 		dir_reg_out/dir_reg_data/dir_scripts/country), then run this file directly. The
* 		CONFIGURATION section below checks these globals are present and
* 		stops with a clear error if not.
*
* 		Degrades gracefully: if diag_03_regression_summary_FI.dta or any of
* 		the PNGs don't exist yet (03 hasn't been (fully) run), the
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
   WRITE partnership_summary_FI.html
   ============================================================ */
local outfile "$dir_reg_out/partnership_summary_FI.html"
cap file close ptnsum
if fileexists("`outfile'") shell rm "`outfile'"

tempname ptnsum
file open `ptnsum' using "`outfile'", write replace

file write `ptnsum' `"<!DOCTYPE html><html lang=en><head><meta charset=utf-8>"' _n
file write `ptnsum' `"<title>SimPathsFI 03: Partnership Summary</title>"' _n
file write `ptnsum' "<style>" _n
file write `ptnsum' "body{font-family:system-ui,-apple-system,Segoe UI,Roboto,sans-serif;margin:0;padding:1.2rem 1.5rem;color:#212529;background:#fff}" _n
file write `ptnsum' "h1{font-size:1.3rem;margin:0 0 1rem}" _n
file write `ptnsum' "h2{font-size:1.05rem;margin:1.2rem 0 .5rem}" _n
file write `ptnsum' ".meta{font-size:12px;color:#555;max-width:900px}" _n
file write `ptnsum' "table{border-collapse:collapse;font-size:12px;width:100%;table-layout:fixed}" _n
file write `ptnsum' "th,td{padding:5px 8px;border:1px solid #dee2e6;text-align:left;vertical-align:top;word-wrap:break-word}" _n
file write `ptnsum' "th{background:#2c3e50;color:#fff;font-weight:500}" _n
file write `ptnsum' "td.r,th.r{text-align:right;font-variant-numeric:tabular-nums;width:70px}" _n
file write `ptnsum' "td.mono{font-family:ui-monospace,Consolas,monospace;font-size:11px}" _n
file write `ptnsum' "col.narrow{width:60px} col.num{width:88px} col.modeltype{width:120px} col.wide{width:auto}" _n
file write `ptnsum' ".missing-note{color:#c0392b;font-size:13px}" _n
* FI adaptation (2026-08-04, tiinasav): .badge/.badge-model for the new
* "Model type" column - see 01B_reg_education_summary_FI.do's own note.
file write `ptnsum' ".badge{display:inline-block;padding:.15rem .5rem;border-radius:4px;font-size:11px;font-weight:600;white-space:nowrap}" _n
file write `ptnsum' ".badge-model{background:#e0e7ff;color:#3730a3}" _n
* FI adaptation (2026-08-06, tiinasav): PASS/FAIL/WARN badges for the new
* "Status" column, at the user's request - mirrors
* 05_reg_health_summary_FI.do's own colours exactly.
file write `ptnsum' ".badge-pass{background:#dcfce7;color:#166534}" _n
file write `ptnsum' ".badge-fail{background:#fee2e2;color:#991b1b}" _n
file write `ptnsum' ".badge-warn{background:#fef3c7;color:#92400e}" _n
* FI adaptation (2026-09-08, tiinasav): recolored from a single yellow
* tr.sig class to a blue-positive/red-negative split, at the user's
* request - same convention as 08B_reg_wages_summary_FI.do's own
* tr.sig-pos/tr.sig-neg, now applied project-wide.
file write `ptnsum' "tr.sig-pos td{background:#dbeafe}" _n
file write `ptnsum' "tr.sig-neg td{background:#fee2e2}" _n
file write `ptnsum' "details{margin:.4rem 0 1rem}" _n
file write `ptnsum' "summary{cursor:pointer;font-weight:600;color:#1d4ed8;font-size:12px}" _n
file write `ptnsum' "details ul{margin:.4rem 0 0;padding-left:1.1rem;font-size:12px;color:#333}" _n
file write `ptnsum' "details li{margin-bottom:.15rem}" _n
file write `ptnsum' ".wbhint{font-size:11px;color:#555;margin:.3rem 0 .8rem}" _n
file write `ptnsum' ".banner{border-radius:10px;margin:-1.2rem -1.5rem 1.5rem;padding:1.1rem 1.5rem;background:linear-gradient(115deg,#fff7ed 0%,#f9e6eb 20%,#f6e4f0 40%,#efe7f4 60%,#e9eaf8 80%,#dfe9f8 100%);color:#1e293b;box-shadow:0 1px 3px rgba(0,0,0,.08);border:1px solid #f0e4d3}" _n
file write `ptnsum' ".banner h1{margin:0}" _n
file write `ptnsum' "figure{display:inline-block;margin:.5rem 1rem 1rem 0;max-width:420px}" _n
file write `ptnsum' "figure img{max-width:100%;border:1px solid #dee2e6;border-radius:4px}" _n
file write `ptnsum' "figcaption{font-size:11px;color:#555;margin-top:.2rem}" _n
file write `ptnsum' "</style>" _n
file write `ptnsum' "</head><body>" _n

file write `ptnsum' `"<div class=banner><h1>03: Partnership (U1 / U2)</h1></div>"' _n
file write `ptnsum' `"<p class=meta>Generated: `ts'</p>"' _n
* FI adaptation (2026-09-25, tiinasav): run time of 03_reg_partnership_FI.do, from the global
* rt_secs_re03 it sets right before calling this report.
if "${rt_secs_re03}" != "" {
    local rt_s = ${rt_secs_re03}
    local rt_txt "`rt_s' s"
    if `rt_s' >= 60 local rt_txt = trim(string(`rt_s' / 60, "%9.1f")) + " min (`rt_s' s)"
    file write `ptnsum' `"<p class=meta>Run time of 03_reg_partnership_FI.do: <b>`rt_txt'</b>.</p>"' _n
}

* FI adaptation (2026-12-11, tiinasav): list of the sections with links at
* the top of the page (user request 2026-12-11), as in 11B. toc_section_FI.do
* fills it from this page's own headings.
do "$dir_scripts/toc_section_FI.do" `ptnsum'

* --- Overview ---
file write `ptnsum' "<h2>Overview</h2>" _n
file write `ptnsum' `"<p class=meta>03_reg_partnership_FI.do estimates the partnership-transition parameters SimPathsFI uses to project each simulated person's relationship status year to year. Two probit models, estimated in sequence on the pooled EU-SILC starting population (${country}_pooled_ipop.dta):</p>"' _n
file write `ptnsum' `"<ul class=meta>"' _n
file write `ptnsum' `"<li><b>U1</b> - probit, probability of entering a partnership (single respondents aged 18+), on age and age squared, gender, lagged number of children/children aged 0-2, lagged income quintile, education level and its interactions with age/gender, lagged employment status and its interaction with gender, lagged self-rated health, region and year.</li>"' _n
file write `ptnsum' `"<li><b>U2</b> - probit, probability of exiting/dissolving a partnership (cohabiting women aged 18+, not in a same-sex relationship), on age, age-education interactions, lagged partner's education/self-rated health/own self-rated health, lagged relationship duration and partnership variables (new relationship flag, age difference with partner, number of children), lagged differential employment status, lagged personal and differential non-benefit income, region and year.</li>"' _n
file write `ptnsum' `"</ul>"' _n
file write `ptnsum' `"<p class=meta>Full coefficient/label output for both models is in reg_partnership.xlsx (sheets Info/Gof/U1/U2) in $dir_reg_out; raw per-process dumps are in raw_results/partnership/.</p>"' _n

* FI adaptation (2026-09-15, tiinasav): small descriptive table, at the
* user's request - counts and shares of persons who started cohabitation
* (dcpen==1) within U1's own estimation sample, by education level.
* Computed in 03_reg_partnership_FI.do itself (same u1_if_condition sample
* U1 estimates on), saved to diag_03_u1_education_partnership_FI.dta, and
* just rendered here - same "compute upstream, render downstream" split as
* every other diag_*.dta table in this report.
file write `ptnsum' "<h2>Education level and partnership formation</h2>" _n
* FI adaptation (2026-09-15, tiinasav): escape "&"/"<"/">" before writing
* u1_if_condition into HTML - same reasoning as the Model summary table's
* own if_condition escaping below ("&" routinely appears in this
* expression and must be escaped first, or the entity just inserted gets
* re-escaped by the next subinstr() call).
local v_edu_ifcond "${u1_if_condition}"
local v_edu_ifcond = subinstr("`v_edu_ifcond'", "&", "&amp;", .)
local v_edu_ifcond = subinstr("`v_edu_ifcond'", "<", "&lt;", .)
local v_edu_ifcond = subinstr("`v_edu_ifcond'", ">", "&gt;", .)
* FI adaptation (2026-09-15, tiinasav): added a Gender column, at the
* user's request - each education level now shows its own Female/Male row
* (matches the u1_edu_partnership frame's own new "gender" field in
* 03_reg_partnership_FI.do).
file write `ptnsum' `"<p class=meta>Persons who started cohabitation (dcpen==1) within U1's own estimation sample (`v_edu_ifcond'), by education level (deh_c4) and gender (dgn). Unweighted counts - describes the estimation sample's own composition, not a population estimate.</p>"' _n
capture confirm file "$dir_reg_data/diag_03_u1_education_partnership_FI.dta"
if _rc != 0 {
    file write `ptnsum' `"<p class=missing-note>diag_03_u1_education_partnership_FI.dta not found in $dir_reg_data - run 03_reg_partnership_${cc}.do first to populate this table.</p>"' _n
}
else {
    preserve
    quietly use "$dir_reg_data/diag_03_u1_education_partnership_FI.dta", clear
    file write `ptnsum' `"<table style="max-width:560px"><colgroup><col class=wide><col class=narrow><col class=narrow><col class=narrow><col class=narrow></colgroup>"' _n
    file write `ptnsum' `"<thead><tr><th>Education level</th><th>Gender</th><th class=r>N (sample)</th><th class=r>N started</th><th class=r>Share (%)</th></tr></thead><tbody>"' _n
    local nedurows = _N
    forvalues i = 1/`nedurows' {
        local v_edu = education_level[`i']
        local v_gender = gender[`i']
        local v_ntot = "—"
        if !missing(n_total[`i']) local v_ntot = string(n_total[`i'], "%12.0fc")
        local v_nstart = "—"
        if !missing(n_started[`i']) local v_nstart = string(n_started[`i'], "%12.0fc")
        local v_pct = "—"
        if !missing(share_pct[`i']) local v_pct = string(share_pct[`i'], "%9.1f")
        file write `ptnsum' `"<tr><td>`v_edu'</td><td>`v_gender'</td><td class=r>`v_ntot'</td><td class=r>`v_nstart'</td><td class=r>`v_pct'</td></tr>"' _n
    }
    file write `ptnsum' "</tbody></table>" _n
    restore
}

* FI adaptation (2026-09-15, tiinasav): second descriptive table, at the
* user's request - gender x lagged activity status x partnership
* formation, same shape and same "compute upstream, render downstream"
* split as the education-level table above. Reads
* diag_03_u1_gender_lesc4_partnership_FI.dta, computed alongside the first
* table in 03_reg_partnership_FI.do.
file write `ptnsum' "<h2>Gender and lagged activity status, and partnership formation</h2>" _n
file write `ptnsum' `"<p class=meta>Persons who started cohabitation (dcpen==1) within U1's own estimation sample (`v_edu_ifcond'), by gender (dgn) and lagged activity status (l.les_c4). Unweighted cell frequencies - describes the estimation sample's own composition, not a population estimate.</p>"' _n
capture confirm file "$dir_reg_data/diag_03_u1_gender_lesc4_partnership_FI.dta"
if _rc != 0 {
    file write `ptnsum' `"<p class=missing-note>diag_03_u1_gender_lesc4_partnership_FI.dta not found in $dir_reg_data - run 03_reg_partnership_${cc}.do first to populate this table.</p>"' _n
}
else {
    preserve
    quietly use "$dir_reg_data/diag_03_u1_gender_lesc4_partnership_FI.dta", clear
    file write `ptnsum' `"<table style="max-width:560px"><colgroup><col class=narrow><col class=wide><col class=narrow><col class=narrow><col class=narrow></colgroup>"' _n
    file write `ptnsum' `"<thead><tr><th>Gender</th><th>Lagged activity status</th><th class=r>N (sample)</th><th class=r>N started</th><th class=r>Share (%)</th></tr></thead><tbody>"' _n
    local nlesrows = _N
    forvalues i = 1/`nlesrows' {
        local v_gender = gender[`i']
        local v_les = lagged_activity_status[`i']
        local v_ntot = "—"
        if !missing(n_total[`i']) local v_ntot = string(n_total[`i'], "%12.0fc")
        local v_nstart = "—"
        if !missing(n_started[`i']) local v_nstart = string(n_started[`i'], "%12.0fc")
        local v_pct = "—"
        if !missing(share_pct[`i']) local v_pct = string(share_pct[`i'], "%9.1f")
        file write `ptnsum' `"<tr><td>`v_gender'</td><td>`v_les'</td><td class=r>`v_ntot'</td><td class=r>`v_nstart'</td><td class=r>`v_pct'</td></tr>"' _n
    }
    file write `ptnsum' "</tbody></table>" _n
    restore
}

* FI adaptation (2026-09-25, tiinasav): third table, at the user's request -
* in-education (Ded) x lagged income quintile x partnership formation, read
* from diag_03_u1_ded_ydses_partnership_FI.dta (computed in
* 03_reg_partnership_FI.do right after the U1 probit). Two samples side by
* side: persons at risk (single last year, dcpen non-missing) and U1's own
* estimation sample. The "Estimated in U1" column is read from the probit's
* own e(b); a Ded==1 row whose interaction was not estimated is
* highlighted.
* FI adaptation (2026-09-25, tiinasav): added the "lived with a parent
* last year" columns, at the user's request - checks whether a student's
* lagged quintile mostly reflects living with parents (see the note
* written under the table).
file write `ptnsum' "<h2>In education, lagged income quintile and partnership formation</h2>" _n
file write `ptnsum' `"<p class=meta>Persons who started cohabitation (dcpen==1), by in-education status (Ded) and lagged household income quintile (l.ydses_c5). Unweighted cell frequencies. <b>At risk</b> = U1's if-condition (`v_edu_ifcond') with non-missing dcpen, i.e. persons who were single last year. <b>Estimation sample</b> = observations U1's probit actually used (e(sample)): rows with any missing regressor drop out, including every row with a missing lagged quintile.</p>"' _n
file write `ptnsum' `"<p class=meta>A highlighted row (Ded = 1, excluded or not estimated) is a combination with practically no partnership starters. Students in lagged quintiles Q3-Q5 are excluded from U1 explicitly (they lived with their parents last year almost without exception, see the columns on the right), so students' partnership formation is estimated from Q1-Q2 only and <b>no estimate is produced for Q3-Q5</b> - reg_partnership.xlsx has no Ded_Ydses_c5_Q3-Q5_L1 rows. Before this exclusion, probit dropped the same interactions and observations for perfect prediction, so the estimates are unchanged. Q1 is the reference quintile (ref.). The Ded = 0 rows correspond to the main quintile effects Ydses_c5_Q2-Q5_L1.</p>"' _n
file write `ptnsum' `"<p class=meta><b>Lived with a parent last year</b> (at risk): a parent (idmother or idfather) was in the same household in the previous year. The share is computed over at-risk persons with a known previous-year household. Why this matters: the quintile is based on the person's own benefit unit, and a household's capital income (rent, interest, dividends, inter-household transfers) is split equally between all its adults (02_create_variables_FI.do), while study grants and housing allowances are excluded from non-benefit income. A student living with well-off parents therefore tends to land in a high quintile, and a student living independently in a low one.</p>"' _n
capture confirm file "$dir_reg_data/diag_03_u1_ded_ydses_partnership_FI.dta"
if _rc != 0 {
    file write `ptnsum' `"<p class=missing-note>diag_03_u1_ded_ydses_partnership_FI.dta not found in $dir_reg_data - run 03_reg_partnership_${cc}.do first to populate this table.</p>"' _n
}
else {
    preserve
    quietly use "$dir_reg_data/diag_03_u1_ded_ydses_partnership_FI.dta", clear
    file write `ptnsum' `"<table style="max-width:1000px"><colgroup><col class=narrow><col class=narrow><col class=narrow><col class=narrow><col class=narrow><col class=narrow><col class=narrow><col class=narrow><col class=narrow><col class=narrow></colgroup>"' _n
    file write `ptnsum' `"<thead><tr><th>Ded</th><th>Lagged quintile</th><th class=r>N at risk</th><th class=r>Started (at risk)</th><th class=r>N estimation sample</th><th class=r>Started (estimation sample)</th><th>Interaction estimated in U1</th><th class=r>Lived with parent (at risk)</th><th class=r>% lived with parent</th><th class=r>Started, lived with parent</th></tr></thead><tbody>"' _n
    local ndyrows = _N
    forvalues i = 1/`ndyrows' {
        local v_ded = ded[`i']
        local v_q = lagged_quintile[`i']
        local v_c1 = string(n_risk[`i'], "%12.0fc")
        local v_c2 = string(n_risk_started[`i'], "%12.0fc")
        local v_c3 = string(n_est[`i'], "%12.0fc")
        local v_c4 = string(n_est_started[`i'], "%12.0fc")
        local v_est = estimated[`i']
        local v_c5 = string(n_par[`i'], "%12.0fc")
        local v_c6 = "—"
        if n_par_known[`i'] > 0 & !missing(n_par_known[`i']) local v_c6 = string(100 * n_par[`i'] / n_par_known[`i'], "%9.1f")
        local v_c7 = string(n_par_started[`i'], "%12.0fc")
        local v_rowcls ""
        if "`v_est'" == "no" | "`v_est'" == "excluded" local v_rowcls " class=sig-neg"
        file write `ptnsum' `"<tr`v_rowcls'><td>`v_ded'</td><td>`v_q'</td><td class=r>`v_c1'</td><td class=r>`v_c2'</td><td class=r>`v_c3'</td><td class=r>`v_c4'</td><td>`v_est'</td><td class=r>`v_c5'</td><td class=r>`v_c6'</td><td class=r>`v_c7'</td></tr>"' _n
    }
    file write `ptnsum' "</tbody></table>" _n
    restore
}

* FI adaptation (2026-09-25, tiinasav): fourth table, at the user's request
* - Ded x Deh_c4_Na cross-tab in U1's own sample, read from
* diag_03_u1_ded_na_FI.dta. Shows whether the two dummies coincide in this
* sample (both off-diagonal cells 0), and says so in one line under the
* table.
file write `ptnsum' "<h2>In education (Ded) vs. education level Na (Deh_c4_Na)</h2>" _n
file write `ptnsum' `"<p class=meta>Cross-tabulation of persons at risk (U1's if-condition `v_edu_ifcond' with non-missing dcpen), unweighted. deh_c4 is set to Na only if age is under 16 or the person is in the initial education spell (ded = 1, 02_create_variables_FI.do); U1's sample starts at age 18, so Deh_c4_Na and Ded should coincide here. In the simulation Java computes them differently: Deh_c4_Na only up to age 18, Ded for the whole initial education spell.</p>"' _n
capture confirm file "$dir_reg_data/diag_03_u1_ded_na_FI.dta"
if _rc != 0 {
    file write `ptnsum' `"<p class=missing-note>diag_03_u1_ded_na_FI.dta not found in $dir_reg_data - run 03_reg_partnership_${cc}.do first to populate this table.</p>"' _n
}
else {
    preserve
    quietly use "$dir_reg_data/diag_03_u1_ded_na_FI.dta", clear
    local n00 = 0
    local n01 = 0
    local n10 = 0
    local n11 = 0
    forvalues i = 1/`=_N' {
        local n`=ded[`i']'`=deh_c4_na[`i']' = n[`i']
    }
    file write `ptnsum' `"<table style="max-width:420px"><colgroup><col class=wide><col class=narrow><col class=narrow></colgroup>"' _n
    file write `ptnsum' `"<thead><tr><th></th><th class=r>Deh_c4_Na = 0</th><th class=r>Deh_c4_Na = 1</th></tr></thead><tbody>"' _n
    file write `ptnsum' `"<tr><td>Ded = 0</td><td class=r>`=string(`n00', "%12.0fc")'</td><td class=r>`=string(`n01', "%12.0fc")'</td></tr>"' _n
    file write `ptnsum' `"<tr><td>Ded = 1</td><td class=r>`=string(`n10', "%12.0fc")'</td><td class=r>`=string(`n11', "%12.0fc")'</td></tr>"' _n
    file write `ptnsum' "</tbody></table>" _n
    if `n01' == 0 & `n10' == 0 {
        file write `ptnsum' `"<p class=meta>Both off-diagonal cells are 0: in this sample Deh_c4_Na is identical to Ded.</p>"' _n
    }
    else {
        file write `ptnsum' `"<p class=missing-note>Off-diagonal cells are not 0: Deh_c4_Na and Ded differ for `=`n01'+`n10'' observations in this sample.</p>"' _n
    }
    restore
}

* FI adaptation (2026-09-25, tiinasav): U2 check table, at the user's
* request - read from diag_03_u2_edu_dissolution_FI.dta (computed in
* 03_reg_partnership_FI.do right after the U2 probit). Shows whether U2's
* in-education and Na terms could be estimated at all.
file write `ptnsum' "<h2>U2: education status and partnership dissolution</h2>" _n
file write `ptnsum' `"<p class=meta>Women in a partnership who dissolved it (dcpex==1), by own and partner's education status. Unweighted counts. <b>At risk</b> = U2's if-condition with non-missing dcpex; <b>estimation sample</b> = observations U2's probit actually used (e(sample)). U2's command includes li.Deh_c4_Na, li.Dehsp_c4_Na, the Ded_* interactions and l.Dnc02 (number of children aged 0-2 last year; its row overlaps the others). A group with no dissolutions makes its dummies predict dcpex = 0 perfectly, so probit drops them together with their observations (estimation-sample N 0) and <b>no estimate is produced</b> - reg_partnership.xlsx has no row for them. In the simulation such women still get a U2 prediction: NotAssigned education sets every education dummy to 0, so they are treated as the reference category (own: Medium, partner: High). A highlighted row is a group whose terms were not estimated.</p>"' _n
capture confirm file "$dir_reg_data/diag_03_u2_edu_dissolution_FI.dta"
if _rc != 0 {
    file write `ptnsum' `"<p class=missing-note>diag_03_u2_edu_dissolution_FI.dta not found in $dir_reg_data - run 03_reg_partnership_${cc}.do first to populate this table.</p>"' _n
}
else {
    preserve
    quietly use "$dir_reg_data/diag_03_u2_edu_dissolution_FI.dta", clear
    file write `ptnsum' `"<table style="max-width:1000px"><colgroup><col class=wide><col class=wide><col class=narrow><col class=narrow><col class=narrow><col class=narrow><col class=narrow></colgroup>"' _n
    file write `ptnsum' `"<thead><tr><th>Group</th><th>U2 terms</th><th class=r>N at risk</th><th class=r>Dissolved (at risk)</th><th class=r>N estimation sample</th><th class=r>Dissolved (estimation sample)</th><th>Estimated in U2</th></tr></thead><tbody>"' _n
    forvalues i = 1/`=_N' {
        local v_g = grp[`i']
        local v_t = terms[`i']
        local v_c1 = string(n_risk[`i'], "%12.0fc")
        local v_c2 = string(n_risk_diss[`i'], "%12.0fc")
        local v_c3 = string(n_est[`i'], "%12.0fc")
        local v_c4 = string(n_est_diss[`i'], "%12.0fc")
        local v_e = estimated[`i']
        local v_rowcls ""
        if "`v_e'" == "no" local v_rowcls " class=sig-neg"
        file write `ptnsum' `"<tr`v_rowcls'><td>`v_g'</td><td class=mono>`v_t'</td><td class=r>`v_c1'</td><td class=r>`v_c2'</td><td class=r>`v_c3'</td><td class=r>`v_c4'</td><td>`v_e'</td></tr>"' _n
    }
    file write `ptnsum' "</tbody></table>" _n
    restore
}

* --- Model summary table ---
file write `ptnsum' "<h2>Model summary</h2>" _n
file write `ptnsum' `"<p class=meta>One row per model, exactly as recorded during the last run of 03_reg_partnership_FI.do - model type, N, fit statistic, the sample if-condition, the full estimation command, and the VCV eigenvalue stability-check result (max eigenvalue / min-max ratio) that script already computes and displays for each model. <b>Status</b> reflects that same check: PASS if both the largest eigenvalue of the model's own trimmed coefficient covariance matrix is at least 1e-12 (not near-singular) and the smallest/largest eigenvalue ratio is at least 1e-12 (not ill-conditioned); FAIL if either threshold is breached (halts the run in production mode) - or WARN instead of FAIL if partnership_debug_mode was 1 at estimation time (the check still ran and still failed, but the run was allowed to continue). For what to actually look at in these numbers from SimPaths's own perspective, see the "Models overview" tab on the index page.</p>"' _n

local modeltype_U1 "probit"
local modeltype_U2 "probit"

* FI adaptation (2026-08-19, tiinasav): collapsed "Variables" glossary for
* the Sample if-condition column, at the user's request - same pattern as
* 10B_parametric_matching_process_summary_FI.do's own prototype. Covers the
* variables in u1_if_condition/u2_if_condition (00A_master_conditions_FI.do);
* the age thresholds those globals also reference (age_form_partnership,
* age_cannot_separate) resolve to plain numbers in the if-condition text
* below, not variable names. Definitions traced from
* data_construction/FI/02_create_variables_FI.do's own gen/rename/label
* var/label define statements.
file write `ptnsum' "<details><summary>Variables (Sample if-condition)</summary><ul>" _n
file write `ptnsum' `"<li><b>dag</b> - age (stm minus birth year).</li>"' _n
file write `ptnsum' `"<li><b>dgn</b> - gender: 0 Female, 1 Male.</li>"' _n
file write `ptnsum' `"<li><b>ssscp</b> (and its lag, l.ssscp) - indicator: partnership is same-sex (dcpst==1 and both partners share the same dgn).</li>"' _n
file write `ptnsum' `"<li><b>flag_deceased</b> - indicator: person has died (excluded from the estimation sample).</li>"' _n
file write `ptnsum' "</ul></details>" _n

file write `ptnsum' `"<p class=wbhint>Source: diag_03_regression_summary_FI.dta ($dir_reg_data)</p>"' _n

local diagfile "$dir_reg_data/diag_03_regression_summary_FI.dta"
capture use "`diagfile'", clear
if _rc != 0 {
    file write `ptnsum' `"<p class=missing-note>diag_03_regression_summary_FI.dta not found in $dir_reg_data - run 03_reg_partnership_${cc}.do first to populate this table.</p>"' _n
}
else if _N == 0 {
    file write `ptnsum' `"<p class=missing-note>diag_03_regression_summary_FI.dta exists but has no rows - the script ran but its own model block(s) may have errored before reaching the frame-append step.</p>"' _n
}
else {
    * FI adaptation (2026-08-03, tiinasav): a diag_03_regression_summary_FI.dta
    * saved by a run of 03_reg_partnership_FI.do from BEFORE today's edit
    * (which added the stability_max_eig/stability_min_ratio columns) won't
    * have them yet - reading such a stale file would otherwise crash the
    * loop below with "stability_max_eig not found". Backfill both as
    * missing if not already present, so this report still renders (showing
    * "—" in those two columns) instead of erroring; re-run
    * 03_reg_partnership_FI.do to get real stability-check values.
    capture confirm variable stability_max_eig
    if _rc != 0 gen double stability_max_eig = .
    capture confirm variable stability_min_ratio
    if _rc != 0 gen double stability_min_ratio = .
    * FI adaptation (2026-08-06, tiinasav): check_status backfill, at the
    * user's request - same reasoning as the two backfills just above.
    capture confirm variable check_status
    if _rc != 0 gen str64 check_status = ""

    file write `ptnsum' `"<table><colgroup><col class=narrow><col class=modeltype><col class=narrow><col class=narrow><col class=narrow><col class=narrow><col class=narrow><col class=narrow><col class=narrow><col class=narrow><col class=wide><col class=wide></colgroup>"' _n
    file write `ptnsum' `"<thead><tr><th>Process</th><th>Model type</th><th>Status</th><th class=r>N</th><th>Fit stat</th><th class=r>Value</th><th class=r>Chi2</th><th class=r>Log-lik</th><th class=r>Max eigenvalue</th><th class=r>Min/Max ratio</th><th>Sample if-condition</th><th>Full spec (e(cmdline))</th></tr></thead><tbody>"' _n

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

        file write `ptnsum' `"<tr><td>`v_process'</td><td><span class="badge badge-model">`v_modeltype'</span></td><td>`v_status'</td><td class=r>`v_n'</td><td>`v_fitname'</td><td class=r>`v_fitval'</td><td class=r>`v_chi2'</td><td class=r>`v_ll'</td><td class=r>`v_maxeig'</td><td class=r>`v_minratio'</td><td class=mono>`v_ifcond'</td><td class=mono>`v_spec'</td></tr>"' _n
    }
    file write `ptnsum' "</tbody></table>" _n

    * FI adaptation (2026-08-06, tiinasav): explicit, prominent warning, at
    * the user's request - see 05B_reg_health_summary_FI.do's own identical
    * addition for the full rationale. U1/U2's own checks are gated by
    * partnership_debug_mode.
    quietly count if regexm(check_status, "^WARN")
    if r(N) > 0 {
        file write `ptnsum' `"<p class=missing-note><b>Warning:</b> at least one model above ran with <code>partnership_debug_mode = 1</code> and had a numerical-stability check that would otherwise have HALTED the run (ill-conditioned or near-singular trimmed variance-covariance matrix) - downgraded to a warning instead of a hard stop. <b>This is not a production-quality result.</b> Hover the WARN badge above for the exact reason. Set <code>partnership_debug_mode = 0</code> in <code>00A_master_conditions_FI.do</code> and re-run before treating these coefficients as final.</p>"' _n
    }

    * FI adaptation (2026-08-07, tiinasav): "Tests for model" section, at the
    * user's request - see 01B_reg_education_summary_FI.do's own identical
    * addition for the full rationale. Skips a process entirely if its own
    * check_status is blank, "not yet checked", or N/A.
    file write `ptnsum' "<h2>Tests for model</h2>" _n
    forvalues i = 1/`nrows' {
        local t_process = process[`i']
        local t_rawstatus = check_status[`i']
        if regexm("`t_rawstatus'", "^PASS|^FAIL|^WARN") {
            file write `ptnsum' `"<h3>`t_process'</h3>"' _n
            file write `ptnsum' "<h4>Near-singularity / ill-conditioning</h4>" _n
            local t_maxeig = "—"
            if !missing(stability_max_eig[`i']) local t_maxeig = string(stability_max_eig[`i'], "%9.2e")
            local t_minratio = "—"
            if !missing(stability_min_ratio[`i']) local t_minratio = string(stability_min_ratio[`i'], "%9.2e")
            if regexm("`t_rawstatus'", "^PASS") local t_status `"<span class="badge badge-pass">PASS</span>"'
            else if regexm("`t_rawstatus'", "^FAIL") local t_status `"<span class="badge badge-fail" title="`t_rawstatus'">FAIL</span>"'
            else local t_status `"<span class="badge badge-warn" title="`t_rawstatus'">WARN</span>"'
            file write `ptnsum' `"<p class=meta>Max eigenvalue: <b>`t_maxeig'</b> (must be at least 1e-12) | Min/Max ratio: <b>`t_minratio'</b> (must be at least 1e-12) | Result: `t_status'</p>"' _n
        }
    }
}

* --- Explanatory variables and outcome (effect sizes) ---
* FI adaptation (2026-08-04, tiinasav): at the user's request - see
* 01B_reg_education_summary_FI.do's own note for the full rationale.
file write `ptnsum' "<h2>Explanatory variables and outcome (effect sizes)</h2>" _n
file write `ptnsum' `"<p class=meta>Full per-regressor coefficient table for each model, read directly from raw_results/partnership/partnership.xlsx (the same effect-size table 03_reg_partnership_FI.do has always computed via r(table), for internal validation - this is not the same file as reg_partnership.xlsx's own point-estimate-only sheets used by SimPaths itself). Rows with P-value &lt; 0.05 are highlighted.</p>"' _n
file write `ptnsum' `"<p class=wbhint>Reading the variable names in the ESTIMATION COMMAND (as written in 03_reg_partnership_FI.do): a capitalized name (Dgn, Dag, ...) is this script's own copy of the lowercase EU-SILC source variable. Prefixes l./li./lc. mean "lagged one period" (li./lc. combine the lag with Stata's own factor/continuous operators, i./c.); a "Ded_" prefix marks an interaction with the in-education dummy (ded); an "sp"/"Dehsp"/"Dhesp" component refers to the PARTNER's own characteristic, not the respondent's own. Suffix _sq means squared; _L1 on a variable built by this script (rather than via Stata's live operator) means the same "lagged one period".</p>"' _n
file write `ptnsum' `"<p class=wbhint>Reading the variable names in the TABLE BELOW: this is Stata's own r(table) column-name notation, not the source code above. A bare factor level with no lag looks like "1.Dgn" (level 1 of Dgn) or "0b.Dgn" (level 0, marked "b" for base - Stata's own placeholder for the omitted/reference category, its coefficient fixed at exactly 0 by construction, Std. Err./P-value/CI blank, not a real estimate). A plain lag (l., with no factor operator) shows no level digit at all, whether the underlying variable is an indicator or continuous - e.g. "L.Dnc" (Dnc, lagged one period). Only when the source code combines the lag with Stata's OWN factor operator (li./il.) does a level digit appear on a lagged term too, e.g. "1L.Deh_c4_Low" means Deh_c4_Low, lagged one period (the leading "1" is Stata's mechanical level marker on an already-binary variable, not a separate category to interpret).</p>"' _n
file write `ptnsum' `"<p class=wbhint>Variable types: an indicator is Stata's own term (help fvvarlist) for a 0/1 variable representing one level of a factor - a name ending in a category label (e.g. _Low, _Student, _Q2) is one of these. A factor is the underlying multi-level categorical variable a set of indicators are drawn from. Rather than a separate shared list, each model's own "Variables" glossary below gives the full level set for every factor it uses, right alongside the plain description of every other regressor (continuous or otherwise) - all of a model's variables in one place.</p>"' _n

local effect_sheet1 "Process U1"
local effect_label1 "U1 - outcome: dcpen (probability of entering a partnership)"
local effect_graph1 "u1_effects"
local effect_graphtitle1 "U1 - outcome: dcpen"
local effect_sheet2 "Process U2"
local effect_label2 "U2 - outcome: dcpex (probability of exiting/dissolving a partnership)"
local effect_graph2 "u2_effects"
local effect_graphtitle2 "U2 - outcome: dcpex"

* FI adaptation (2026-09-08, tiinasav): reg_partnership.xlsx's own sheet
* names (point-estimate+VCV layout, distinct from the "Process U1"/"Process
* U2" raw_results sheet names above) - used by the new FI-vs-PL comparison
* chart below.
local effect_sheet_reg1 "U1"
local effect_sheet_reg2 "U2"

* FI adaptation (2026-12-10, tiinasav): the histograms of the predicted values
* are drawn here from the saved sample files (before: in 03_reg_partnership_FI.do, so a
* standalone run of this report showed old figures).
do "$dir_scripts/pred_hist_FI.do" "U1_sample" "p" "in_sample == 1" "U1: predicted probability of entering a partnership" "Predicted probability" "0.02" "u1_predicted_prob_`cc'.png"
do "$dir_scripts/pred_hist_FI.do" "U2_sample" "p" "in_sample == 1" "U2: predicted probability of exiting/dissolving a partnership" "Predicted probability" "0.02" "u2_predicted_prob_`cc'.png"
* FI adaptation (2026-08-04, tiinasav): moved next to each model's own
* predictor-effect chart below, at the user's request - see
* 01B_reg_education_summary_FI.do's own note on this same move.
local imgfile1 "graphs/u1_predicted_prob_`cc'.png"
local imgcap1  "U1: predicted probability of entering a partnership"
local imgfile2 "graphs/u2_predicted_prob_`cc'.png"
local imgcap2  "U2: predicted probability of exiting/dissolving a partnership"

forvalues k = 1/2 {
    file write `ptnsum' `"<h3>`effect_label`k''</h3>"' _n

    * FI adaptation (2026-08-04, tiinasav): moved before the effect-size
    * table below, at the user's request, so the reader learns what each
    * regressor means before meeting it in the table.
    if `k' == 1 {
        file write `ptnsum' "<details><summary>Variables (U1)</summary><ul>" _n
        file write `ptnsum' `"<li><b>dcpen</b> (outcome, indicator) - enters a new partnership this year.</li>"' _n
        // FI adaptation (2026-09-25, tiinasav): Ded now replaces Deh_c4_Na as U1's in-education main effect.
        file write `ptnsum' `"<li><b>Ded</b> (indicator) - currently in the initial education spell; the main effect of being in education. Replaces Deh_c4_Na, which is the same group in U1's sample (see the table "In education (Ded) vs. education level Na" above) but which Java computes only up to age 18. Students in lagged income quintiles Q3-Q5 are excluded from U1.</li>"' _n
        file write `ptnsum' `"<li><b>Dag / Dag_sq</b> (continuous) - age / age squared.</li>"' _n
        file write `ptnsum' `"<li><b>Dgn</b> (indicator) - gender: 0 Female, 1 Male (entered as a plain covariate here, not via Stata's factor operator).</li>"' _n
        file write `ptnsum' `"<li><b>Dnc / Dnc02</b> (continuous, lagged) - number of children in the household / number aged 0-2.</li>"' _n
        file write `ptnsum' `"<li><b>Ydses_c5_Q2-Q5</b> (factor: ydses_c5, lagged) - household income-quintile dummies for Q2-Q5, relative to the omitted Q1 (lowest) reference.</li>"' _n
        // FI adaptation (2026-09-25, tiinasav): added the note on combinations with no starters, at the user's request.
        file write `ptnsum' `"<li><b>Ded_*</b> (interactions) - interactions of the in-education dummy with age/gender/lagged children/lagged income quintile. Only Ded_Ydses_c5_Q2_L1 is estimated for income: students in lagged quintiles Q3-Q5 are excluded from U1 (see the table "In education, lagged income quintile and partnership formation" above), so those combinations have no row below or in reg_partnership.xlsx.</li>"' _n
        file write `ptnsum' `"<li><b>Deh_c4_High / Deh_c4_Low</b> (factor: deh_c4) - own education-level dummies for High and Low, relative to the omitted Medium reference (persons not in education; students are covered by Ded).</li>"' _n
        file write `ptnsum' `"<li><b>Les_c4_Student / Les_c4_NotEmployed / Les_c4_Retired</b> (factor: les_c4, lagged) - own employment-status dummies for Student, NotEmployed and Retired, relative to the omitted Employed reference.</li>"' _n
        file write `ptnsum' `"<li><b>Dgn_Les_c4_*_L1</b> (interactions) - interactions of gender with each lagged employment-status dummy above.</li>"' _n
        file write `ptnsum' `"<li><b>Dhe_Fair / Dhe_Good / Dhe_VeryGood / Dhe_Excellent</b> (factor: dhe) - own self-rated health dummies, relative to the omitted Poor reference.</li>"' _n
        // FI adaptation (2026-09-04, tiinasav): drgn1 restored to 4 NUTS2012 groups, numbered to match EUROMOD's own donor-file region variable - was 3.
        file write `ptnsum' `"<li><b>drgn1 region dummies</b> (factor: drgn1, 4 levels) - 1 Länsi-Suomi (FI19), 2 Helsinki-Uusimaa (FI1B), 3 Etelä-Suomi (FI18/FI1C), 4 Pohjois- ja Itä-Suomi (FI13/FI1A/FI1D); Stata picks its own omitted base.</li>"' _n
        file write `ptnsum' `"<li><b>Year_transformed</b> (continuous) - survey year, centered on 2000.</li>"' _n
        // FI adaptation (2026-10-01, tiinasav): Y2020/Y2021 added to the model (SimPathsEU's original COVID-year convention).
        file write `ptnsum' `"<li><b>Y2020 / Y2021</b> (indicators) - year dummies for 2020 and 2021 (COVID years; 2021 is also the EU-SILC register-based activity-status break). Added 2026-10-01.</li>"' _n
        file write `ptnsum' "</ul></details>" _n
    }
    else if `k' == 2 {
        file write `ptnsum' "<details><summary>Variables (U2)</summary><ul>" _n
        file write `ptnsum' `"<li><b>dcpex</b> (outcome, indicator) - the respondent's existing partnership dissolves this year. Estimated for women only.</li>"' _n
        file write `ptnsum' `"<li><b>Ded</b> (indicator) - currently in initial/continuous education.</li>"' _n
        file write `ptnsum' `"<li><b>Dag / Dag_sq</b> (continuous) - age / age squared.</li>"' _n
        file write `ptnsum' `"<li><b>Ded_Dag / Ded_Dag_sq</b> (interactions) - interaction of the in-education dummy with age/age squared.</li>"' _n
        file write `ptnsum' `"<li><b>Dehsp_c4_Na / Dehsp_c4_Medium / Dehsp_c4_Low</b> (factor: dehsp_c4, lagged) - PARTNER's education-level dummies for Na, Medium and Low, relative to the omitted High reference.</li>"' _n
        file write `ptnsum' `"<li><b>Dhesp_Fair / Dhesp_Good / Dhesp_VeryGood / Dhesp_Excellent</b> (factor: dhesp, lagged) - PARTNER's self-rated health dummies, relative to the omitted Poor reference.</li>"' _n
        file write `ptnsum' `"<li><b>Dhe_Fair / Dhe_Good / Dhe_VeryGood / Dhe_Excellent</b> (factor: dhe, lagged) - own self-rated health dummies, relative to the omitted Poor reference.</li>"' _n
        file write `ptnsum' `"<li><b>Ded_Dehsp_*_L1 / Ded_Dhesp_*_L1</b> (interactions) - interactions of the in-education dummy with the lagged partner-education/partner-health dummies above.</li>"' _n
        file write `ptnsum' `"<li><b>Deh_c4_Na</b> (factor: deh_c4, lagged) - own education-level dummy for the Na category, relative to the omitted Medium reference. Na means education level is not yet applicable, not that data is missing - deh_c4 is set to Na if age is under 16 (compulsory-schooling-exit age) or the person is still in an ongoing initial education spell (see 02_create_variables_FI.do's own construction of deh_c4).</li>"' _n
        file write `ptnsum' `"<li><b>Deh_c4_Low / Deh_c4_High</b> (factor: deh_c4, lagged) - own education-level dummies for Low and High, relative to the omitted Medium reference.</li>"' _n
        file write `ptnsum' `"<li><b>Dcpyy</b> (continuous, lagged) - consecutive years observed as partnered.</li>"' _n
        file write `ptnsum' `"<li><b>New_rel</b> (indicator, lagged) - partnership was newly formed in its first observed year.</li>"' _n
        file write `ptnsum' `"<li><b>Dcpagdf</b> (continuous, lagged) - age difference with partner (own age minus partner's age).</li>"' _n
        file write `ptnsum' `"<li><b>Dnc / Dnc02</b> (continuous, lagged) - number of children in the household / aged 0-2.</li>"' _n
        file write `ptnsum' `"<li><b>Lesdf_c4_EmpSpouseNotEmp / Lesdf_c4_NotEmpSpouseEmp / Lesdf_c4_BothNotEmployed</b> (factor: lesdf_c4, lagged) - differential employment status between respondent and partner, relative to the omitted "both employed" reference.</li>"' _n
        file write `ptnsum' `"<li><b>Ypnbihs_dv</b> (continuous, lagged) - own gross personal non-benefit income.</li>"' _n
        file write `ptnsum' `"<li><b>Ynbcpdf_dv</b> (continuous, lagged) - difference between own and partner's non-benefit income.</li>"' _n
        file write `ptnsum' `"<li><b>drgn1 region dummies</b> (factor: drgn1, 4 levels) - 1 Länsi-Suomi (FI19), 2 Helsinki-Uusimaa (FI1B), 3 Etelä-Suomi (FI18/FI1C), 4 Pohjois- ja Itä-Suomi (FI13/FI1A/FI1D); Stata picks its own omitted base.</li>"' _n
        file write `ptnsum' `"<li><b>Year_transformed</b> (continuous) - survey year, centered on 2000.</li>"' _n
        // FI adaptation (2026-10-01, tiinasav): Y2020/Y2021 added to the model (SimPathsEU's original COVID-year convention).
        file write `ptnsum' `"<li><b>Y2020 / Y2021</b> (indicators) - year dummies for 2020 and 2021 (COVID years; 2021 is also the EU-SILC register-based activity-status break). Added 2026-10-01.</li>"' _n
        file write `ptnsum' "</ul></details>" _n
    }

    file write `ptnsum' `"<p class=wbhint>Source: reg_partnership.xlsx, sheet "`effect_sheet_reg`k''"</p>"' _n
    capture import excel "$dir_reg_out/reg_partnership.xlsx", sheet("`effect_sheet_reg`k''") clear
    if _rc != 0 {
        file write `ptnsum' `"<p class=missing-note>Sheet "`effect_sheet_reg`k''" not found in reg_partnership.xlsx - run 03_reg_partnership_${cc}.do first to populate it.</p>"' _n
    }
    else {
        * FI adaptation (2026-09-10, tiinasav): table switched from the raw
        * r(table) dump (raw_results/partnership/partnership.xlsx) to this
        * pipeline's own final Java-facing export (reg_partnership.xlsx),
        * at the user's request - see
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

        file write `ptnsum' `"<table><colgroup><col class=wide><col class=num><col class=num><col class=num></colgroup>"' _n
        file write `ptnsum' `"<thead><tr><th>Explanatory variable</th><th class=r>Coef. (b)</th><th class=r>SE</th><th class=r>z</th></tr></thead><tbody>"' _n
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

            file write `ptnsum' `"<tr`v_rowcls'><td class=mono>`v_reg'</td><td class=r>`v_b'</td><td class=r>`v_se'</td><td class=r>`v_z'</td></tr>"' _n
        }
        file write `ptnsum' "</tbody></table>" _n

        * FI adaptation (2026-09-10, tiinasav): predictor bar chart
        * re-derived from the same reg_partnership.xlsx sheet (coefficient
        * + VCV diagonal), coloured by |z|>1.96 instead of P<0.05 - same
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
            file write `ptnsum' `"<figure><img src="graphs/`effect_graph`k''_`cc'.png" alt="Predictor effect sizes for `effect_label`k''"><figcaption>Predictor effect sizes (blue = significant positive (|z|&gt;1.96), red = significant negative, grey = not significant; source: graphs/`effect_graph`k''_`cc'.png)</figcaption></figure>"' _n
        }

        * FI adaptation (2026-09-08, tiinasav): FI-vs-PL comparison chart
        * (z-value scatter, symmetric-log axes, 1:1 reference line), at the
        * user's request - always sourced from reg_partnership.xlsx's
        * point-estimate+VCV sheet (never
        * raw_results/partnership/partnership.xlsx, even though this
        * file's own table above uses that richer dump), rendered as
        * inline SVG so each point's own regressor name shows on hover via
        * a native <title> tooltip.
        * FI adaptation (2026-09-08, tiinasav): matching is now fully
        * AUTOMATIC (exact string equality on each side's own cleaned
        * regressor name, via Stata's own merge), at the user's request -
        * replaces the earlier hand-typed per-equation cz_fi/cz_pl/cz_disp
        * mapping lists. See CLAUDE.md's own updated "Regression Summary
        * Report Design System" section for the full rationale. Point
        * tooltips show each side's own raw regressor name, not a
        * hand-written phrase. (Automatic matching also fixes a latent bug
        * in the old hand list: U2's own cz_fi entry read
        * "Lesdf_c4_EmpSpouseNotEmp_L1", the RAW pre-cleanup Stata name -
        * but this file's own label-cleanup code (the
        * "EmpSpouseNotEmp_L1$" regexr rule) already expands that to
        * "Lesdf_c4_EmployedSpouseNotEmployed_L1" before it is ever written
        * to reg_partnership.xlsx, so the old list's own FI-side entry
        * never actually matched anything in a real run.)
        capture import excel "$dir_reg_out/reg_partnership.xlsx", sheet("`effect_sheet_reg`k''") clear
        local cz_import_rc = _rc
        if `cz_import_rc' != 0 {
            file write `ptnsum' `"<p class=missing-note>Sheet "`effect_sheet_reg`k''" not found in reg_partnership.xlsx - run 03_reg_partnership_${cc}.do first to populate it.</p>"' _n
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
            capture import excel "$dir_scripts/../../../input/PL/reg_partnership.xlsx", ///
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
            * off _merge, no manual loop needed.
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
                file write `ptnsum' `"<p class=wbhint>Source: reg_partnership.xlsx (FI) vs. input/PL/reg_partnership.xlsx (PL), sheet "`effect_sheet_reg`k''"</p>"' _n
                file write `ptnsum' `"<figure><svg viewBox="0 0 `cz_w' `cz_h'" style="max-width:420px" font-family="system-ui,-apple-system,Segoe UI,sans-serif">"' _n
                file write `ptnsum' `"<style>.cz-ax{stroke:#c3c2b7;stroke-width:1}.cz-sig{stroke:#c3c2b7;stroke-width:1;stroke-dasharray:2 3}.cz-ref{stroke:#989691;stroke-width:1.5;stroke-dasharray:5 4}.cz-tick{fill:#898781;font-size:9px}.cz-lab{fill:#52514e;font-size:10.5px}.cz-pt-pos{fill:#2a78d6;stroke:#ffffff;stroke-width:1.5;cursor:pointer}.cz-pt-neg{fill:#dc2626;stroke:#ffffff;stroke-width:1.5;cursor:pointer}.cz-pt-ns{fill:#9ca3af;stroke:#ffffff;stroke-width:1.5;cursor:pointer}.cz-title{fill:#1d4ed8;font-size:12px;font-weight:600}</style>"' _n
                file write `ptnsum' `"<text class="cz-title" x="`cz_ml'" y="12" text-anchor="start">`effect_sheet_reg`k'': FI vs. PL z-values</text>"' _n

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
                    file write `ptnsum' `"<line class="`cz_cls'" x1="`cz_px'" y1="`cz_y1'" x2="`cz_px'" y2="`cz_y2'"/>"' _n
                    file write `ptnsum' `"<line class="`cz_cls'" x1="`cz_x1'" y1="`cz_py'" x2="`cz_x2'" y2="`cz_py'"/>"' _n
                }

                local cz_d_x1 = string(`cz_ml', "%9.1f")
                local cz_d_y1 = string(`cz_mt' + `cz_ph', "%9.1f")
                local cz_d_x2 = string(`cz_ml' + `cz_pw', "%9.1f")
                local cz_d_y2 = string(`cz_mt', "%9.1f")
                file write `ptnsum' `"<line class="cz-ref" x1="`cz_d_x1'" y1="`cz_d_y1'" x2="`cz_d_x2'" y2="`cz_d_y2'"/>"' _n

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
                        file write `ptnsum' `"<line class="cz-ax" x1="`cz_pxs'" y1="`cz_ty1'" x2="`cz_pxs'" y2="`cz_ty2'"/>"' _n
                        file write `ptnsum' `"<text class="cz-tick" x="`cz_pxs'" y="`cz_tyl'" text-anchor="middle">`cz_lblnum'</text>"' _n

                        local cz_pys = string(`cz_py', "%9.1f")
                        local cz_tx1 = string(`cz_ml' - 3, "%9.1f")
                        local cz_tx2 = string(`cz_ml', "%9.1f")
                        local cz_txl = string(`cz_ml' - 6, "%9.1f")
                        local cz_pysl = string(`cz_py' + 3, "%9.1f")
                        file write `ptnsum' `"<line class="cz-ax" x1="`cz_tx1'" y1="`cz_pys'" x2="`cz_tx2'" y2="`cz_pys'"/>"' _n
                        file write `ptnsum' `"<text class="cz-tick" x="`cz_txl'" y="`cz_pysl'" text-anchor="end">`cz_lblnum'</text>"' _n
                    }
                }

                local cz_xt_x = string(`cz_ml' + `cz_pw'/2, "%9.1f")
                local cz_xt_y = string(`cz_h' - 4, "%9.1f")
                file write `ptnsum' `"<text class="cz-lab" x="`cz_xt_x'" y="`cz_xt_y'" text-anchor="middle">PL z-value</text>"' _n
                local cz_yt_y = string(`cz_mt' + `cz_ph'/2, "%9.1f")
                file write `ptnsum' `"<text class="cz-lab" x="10" y="`cz_yt_y'" text-anchor="middle" transform="rotate(-90 10 `cz_yt_y')">FI z-value</text>"' _n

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

                    file write `ptnsum' `"<circle class="`cz_ptcls'" cx="`cz_px'" cy="`cz_py'" r="5"><title>`cz_lbl_v': FI z=`cz_zfi_s', PL z=`cz_zpl_s'</title></circle>"' _n
                }

                file write `ptnsum' "</svg>" _n

                local cz_fi_disp = subinstr(trim("`cz_unmatched_fi'"), "&", "&amp;", .)
                local cz_fi_disp = subinstr("`cz_fi_disp'", "<", "&lt;", .)
                local cz_fi_disp = subinstr("`cz_fi_disp'", ">", "&gt;", .)
                if `"`cz_fi_disp'"' == "" local cz_fi_disp "(none)"
                local cz_pl_disp = subinstr(trim("`cz_unmatched_pl'"), "&", "&amp;", .)
                local cz_pl_disp = subinstr("`cz_pl_disp'", "<", "&lt;", .)
                local cz_pl_disp = subinstr("`cz_pl_disp'", ">", "&gt;", .)
                if `"`cz_pl_disp'"' == "" local cz_pl_disp "(none)"
                local cz_cap "Hover a point for its own variable name and exact z-values. Point color reflects FI's own coefficient: blue = significant (|z|&gt;1.96) positive, red = significant negative, grey = not significant. Dashed line = 1:1 (y=x); dotted lines = 0 and the +/-1.96 significance boundary on each axis. Regressors are matched automatically by exact name - not included in the comparison (differing name, threshold structure, or country-only regressor) - FI: `cz_fi_disp'; PL: `cz_pl_disp'."
                file write `ptnsum' `"<figcaption>`cz_cap'</figcaption></figure>"' _n
            }
        }
        * FI adaptation (2026-08-04, tiinasav): predicted-probability
        * diagnostic image moved here, right after this model's own
        * effect-size chart, at the user's request.
        if fileexists("$dir_reg_out/`imgfile`k''") == 0 {
            file write `ptnsum' `"<p class=missing-note>`imgfile`k'' not found - run 03_reg_partnership_${cc}.do to generate it.</p>"' _n
        }
        else {
            file write `ptnsum' `"<figure><img src="`imgfile`k''" alt="`imgcap`k''"><figcaption>`imgcap`k'' (source: `imgfile`k'')</figcaption></figure>"' _n
        }
    }

}

// FI adaptation (2026-12-10, tiinasav): word clouds of the explanatory
// variables, one per equation (word size = |z|), written by
// wordcloud_section_FI.do from this run's point-estimate + VCV sheets.
do "$dir_scripts/wordcloud_section_FI.do" `ptnsum' "$dir_reg_out/reg_partnership.xlsx" "U1" "" "U1 - enters a partnership" "intro"
do "$dir_scripts/wordcloud_section_FI.do" `ptnsum' "$dir_reg_out/reg_partnership.xlsx" "U2" "" "U2 - partnership ends" ""

// FI adaptation (2026-12-10, tiinasav): the year-by-year fit diagnostic
// is computed here, right before its section, from the saved estimation
// samples (before: in 03_reg_partnership_FI.do, so a standalone run of this report showed
// an old result).
do "$dir_scripts/diag_year_fit_${country}.do" "U1 U2"

// FI adaptation (2026-10-01, tiinasav): year-by-year fit (time-trend check)
// section, written by diag_year_fit_section_FI.do from diag_year_fit_FI.do's
// results - shows whether the trend captures each year or a year dummy is needed.
do "$dir_scripts/diag_year_fit_section_${country}.do" `ptnsum' "U1 U2"

file write `ptnsum' "</body></html>" _n
file close `ptnsum'

display "Partnership summary saved to:"
display "`outfile'"

* FI adaptation (2026-08-03, tiinasav): refresh the tabbed index so it
* always reflects whichever regression_estimates/FI summary pages exist
* on disk - same pattern as 01B_reg_education_summary_FI.do calling its
* own index_FI.do at its own end (see that file's own header note).
* Wrapped in capture so a failure here can never make this script's
* own already-saved report above look like a failed run.
capture noisily do "$dir_scripts/index_FI.do"
if _rc != 0 {
    display as error "WARNING: index_FI.do refresh failed (rc=" _rc ") - the summary report above was saved successfully; the shared index.html tab page was not refreshed this run."
}
