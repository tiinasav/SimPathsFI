/*******************************************************************************
* PROJECT:              SimPathsFI
* DO-FILE NAME:         11B_reg_labour_supply_summary_FI.do
* DESCRIPTION:          Builds labour_supply_summary_FI.html - the summary
* 						report of the labour supply pipeline (regression
* 						11, input_processing/labour_supply/do-files_FI/,
* 						master FI master-elast.do): the roadmap, the link
* 						of EUROMOD's input data to the SimPaths panel,
* 						hours, the observed hourly wage's cut points and
* 						low tail, benefits, and the utility models 4a-4d (model
* 						checks, income by hours alternative,
* 						diagnostics, the wage of the hours alternatives
* 						from 08_reg_wages_FI.do, and for each of the 7
* 						reg_labourSupplyUtility.xlsx sheets a
* 						coefficient/SE/z table, a bar chart and an FI-vs-PL
* 						z-value comparison chart).
********************************************************************************
* COUNTRY:              Finland
* AUTHORS: 				Tiina Sävilammi
* LAST UPDATE:          December 2026 TS
********************************************************************************
* NOTES:
* 		FI adaptation (2026-09-17, tiinasav): rewritten and substantially
* 		expanded now that 11_reg_labour_supply_FI.do's own PART C (the 7
* 		asclogit estimations) is implemented. The version this replaces
* 		(2026-08-24) only covered PARTS A-B's own diagnostics, since PART C
* 		was still a documented scaffold with no live output at the time -
* 		that PART A/B diagnostics section (hours-of-work discretisation,
* 		liwwh_varlist() self-check) is carried over unchanged (same
* 		diag_11_hours_cat_FI.dta/diag_11_liwwh_check_FI.dta, same columns),
* 		with a new Methods section, an estimation-groups/BenefitUnit-mapping
* 		table, a PART C model-summary table, and a per-sheet effect-size
* 		table/bar-chart/FI-vs-PL-comparison section added on top - matching
* 		the per-script summary-report pattern already used throughout
* 		regression_estimates/FI/ and the "Regression Summary Report Design
* 		System" convention documented in CLAUDE.md.
* 		08B_reg_wages_summary_FI.do is this file's own reference
* 		implementation (same HTML/CSS shell, same |z|>1.96 row-highlight and
* 		bar-chart convention, same interactive-SVG FI-vs-PL comparison
* 		chart with automatic name matching), adapted for a single-equation-
* 		per-sheet model with 7 sheets instead of 4 models x 2 equations.
*
* 		11_reg_labour_supply_FI.do's own PART C (the 7 asclogit estimations)
* 		is UNTESTED against real data as of this writing (no EUROMOD/Stata
* 		access in the environment that wrote it) - this report reads
* 		whatever reg_labourSupplyUtility.xlsx and diag_11_*.dta files
* 		happen to exist and degrades gracefully (a clear "not found" note,
* 		not an error) wherever a real run has not yet produced them.
*
* 		FI adaptation (2026-09-28, tiinasav): new section "New pipeline:
* 		self-rated health from the SimPaths panel" (before "Known open
* 		gaps"), at the user's request - an outline of how the new labour
* 		supply pipeline (input_processing/labour_supply/do-files_FI/) gets
* 		self-rated health, the variable that links the SimPaths panel to
* 		EUROMOD's input data, the id-link test table showing which panel wave
* 		the EUROMOD dataset matches (diag_11_id_match_euromod_panel_FI.dta,
* 		from input_processing/labour_supply/test_id_match_euromod_panel_FI.do,
* 		which re-runs this file at its end), and how many persons had no
* 		health value after the merge and what was done to them
* 		(diag_11_ls_dhe_source_FI.dta, from the new pipeline's script 1).
* 		Both tables degrade to a "not found" note until their script has run.
*
* 		FI adaptation (2026-09-29, tiinasav): at the user's request, (1) the
* 		hours-category table (PART A) shows the all/female/male groups side
* 		by side as columns N (total), N (Female), N (Male); (2) new section
* 		"New pipeline: Heckman wage and selection samples (script 1)" -
* 		samples, selected / not selected by health and education category,
* 		and flagged coefficients of every heckman in the new pipeline's
* 		script 1 (diag_11_ls_heckman_samples/cells/coefs_FI.dta, written by
* 		labour_supply/do-files_FI/ADO/fi_heckman_diag.ado); (3) the debug
* 		note reads the new debug share (ls_debug_share).
*
* 		FI adaptation (2026-09-29, tiinasav): new first section "Roadmap:
* 		new labour supply pipeline" at the user's request - the twelve
* 		stages of the new pipeline with the status of their FI code (kept by
* 		hand, same as the roadmap in input_processing/labour_supply/
* 		README.md) and, checked when the report is generated, whether each
* 		stage's key output file exists.
*
* 		FI adaptation (2026-09-30, tiinasav): new section "New pipeline:
* 		labour supply utility models (4a-4d)" before the old pipeline, at
* 		the user's request: (1) whether the new
* 		reg_labourSupplyUtility.xlsx has the layout Java reads, sheet by
* 		sheet against PL's deployed file; (2) the checks 4a-4d write to
* 		summary_table.xlsx (hours elasticities, shares with a negative
* 		marginal utility of income and leisure, log likelihood, observed
* 		and predicted mean hours); (3) household disposable income by
* 		hours alternative in the estimation samples; (4) the coefficient
* 		tables, bar charts and FI-vs-PL charts of the seven sheets, with
* 		write_ls_sheet_section now taking the workbook as an argument and
* 		defined before this section. The roadmap's stage 10 checks the
* 		workbook's model sheets.
*
* 		FI adaptation (2026-09-30, tiinasav): new section "New pipeline:
* 		benefit and pension variables (script 1)" at the user's request -
* 		the input data's b* and p* variables with their recipients in the
* 		labour supply sample, whether EUROMOD computes them or takes the
* 		observed value from the input data, and their class in 00A's
* 		fi_ls_ben_b1/b2/b3 (diag_11_ls_benefits_FI.dta,
* 		diag_11_ls_benefit_sim_FI.dta). The wage-group text names the new
* 		ls_lowwage_pctile.
*
* 		FI adaptation (2026-09-30, tiinasav): the old pipeline
* 		(regression_estimates/FI/11_reg_labour_supply_FI.do) was removed
* 		at the user's request, and with it this report's collapsed "Old
* 		pipeline" part (Methods, estimation groups, PART A/B diagnostics,
* 		model summary, effect sizes and open gaps of that script's files).
* 		The notes above from before 2026-09-28 describe that old version
* 		of this report.
*
* 		FI adaptation (2026-10-05, tiinasav): (2) reads summary_table.xlsx
* 		with cellrange(A1) allstring (observation = Excel row, no offset
* 		guess) and, when the layout check fails, names each row that
* 		differs; new (3b), the 4a income-coefficient diagnostic; a note
* 		when FI master-elast.do calls this report before 4a-4d
* 		(ls_report_partial = 1).
*
* 		FI adaptation (2026-10-06, tiinasav): the roadmap has one row per
* 		script in the master's order (rows 0-15), the same rows as the
* 		README's roadmap, which replaces the earlier twelve stages.
*
* 		FI adaptation (2026-10-12, tiinasav): at the user's request the
* 		report shows the FI labour supply pipeline only. The roadmap lost
* 		its Status, Last run and Next step columns (and the file checks
* 		behind Last run) and follows the FI pipeline slides: new row 2b
* 		add_wage08_FI.do, 11B after script 1 is now 2c. Removed as PL's
* 		labour supply steps, which FI does not use (user decision
* 		2026-10-12, TODO.md): the tables of PL's health fill-in model
* 		(health values after the merge, health category by source), the
* 		Heckman wage and selection samples, the Heckman wage imputation
* 		graphs, health, education and region by sex and wage group, and
* 		the comparisons with the Heckman wage ((3b)'s wage08 rows, (3g)'s
* 		Heckman median and "Test before the switch"). The panel-link
* 		section keeps the id-link test and now counts the EUROMOD persons
* 		in the panel wave; (3g) shows the 08 wage's coverage and
* 		percentiles. The notes above that describe the removed sections
* 		are kept as history.
*
* 		FI adaptation (2026-10-12, tiinasav): section (1) "Can Java read
* 		the file?" removed at the user's request, with its program
* 		fi_ls_javacheck, the local ls_pl_wb and the badge styles only it
* 		used. The other parts keep their numbers (2)-(4), which the
* 		pipeline's scripts and the slides refer to.
*
* 		FI adaptation (2026-10-12, tiinasav): new table after (3)'s singles
* 		table at the user's request - L1 and L2 by number of children
* 		(temp_n_ch: 0, 1, 2, 3+; program fi_ls_incalt_ch), with StatFin
* 		2021 figures (11py, 15at, 12c2) on why single women's household
* 		income can exceed single men's.
*
* 		FI adaptation (2026-10-12, tiinasav): section (3b) "Income
* 		coefficients: 4a's model in four variants" removed at the user's
* 		request - no longer informative. The other sections keep their
* 		numbers. FI master-elast.do no longer runs its diagnostic
* 		(4a_diag_income_coefficients_FI.do); roadmap row 14 lists it as run
* 		by hand. The children table shows the median below the mean.
*
* 		FI adaptation (2026-10-12, tiinasav): after the children table, a
* 		stacked bar graph of the same groups by income type at the chosen
* 		alternative (fi_ls_inc_stack, graphs/ls_income_stack_L1L2_FI.png),
* 		at the user's request; removed 2026-11-23 (it repeated the income
* 		type distributions).
*
* 		FI adaptation (2026-10-12, tiinasav): (3f) also shows the marginal
* 		utility of leisure (graphs ls_mu_leisure_<model>_FI.png from
* 		diagnostics/ls_mu_by_income_FI.do; couples L3m and L3f).
*
* 		HOW TO RUN
* 		----------
* 		Option A - automatically, in the labour supply pipeline's
* 		FI master-elast.do (after script 1 and again after 4d) (and of
* 		labour_supply/test_id_match_euromod_panel_FI.do), each inside
* 		"capture noisily", so a failure in this report never stops the
* 		pipeline.
*
* 		Option B - standalone, any time during development: run
* 		00_master_regression_estimates_FI.do's directory-setup section and
* 		00A_master_conditions_FI.do first in this Stata session (sets
* 		dir_reg_out/dir_reg_data/dir_scripts/country), then run this file
* 		directly. The CONFIGURATION section below checks these globals are
* 		present and stops with a clear error if not.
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
   WRITE labour_supply_summary_FI.html
   ============================================================ */
local outfile "$dir_reg_out/labour_supply_summary_${country}.html"
cap file close lssum
if fileexists("`outfile'") shell rm "`outfile'"

tempname lssum
file open `lssum' using "`outfile'", write replace

file write `lssum' `"<!DOCTYPE html><html lang=en><head><meta charset=utf-8>"' _n
file write `lssum' `"<title>SimPathsFI 11: Labour Supply Utility Summary</title>"' _n
file write `lssum' "<style>" _n
file write `lssum' "body{font-family:system-ui,-apple-system,Segoe UI,Roboto,sans-serif;margin:0;padding:1.2rem 1.5rem;color:#212529;background:#fff}" _n
file write `lssum' "h1{font-size:1.3rem;margin:0 0 1rem}" _n
file write `lssum' "h2{font-size:1.05rem;margin:1.2rem 0 .5rem}" _n
file write `lssum' "h3{font-size:.95rem;margin:1.1rem 0 .4rem}" _n
file write `lssum' ".meta{font-size:12px;color:#555;max-width:900px}" _n
file write `lssum' "table{border-collapse:collapse;font-size:12px;width:100%;table-layout:fixed}" _n
file write `lssum' "th,td{padding:5px 8px;border:1px solid #dee2e6;text-align:left;vertical-align:top;word-wrap:break-word}" _n
file write `lssum' "th{background:#2c3e50;color:#fff;font-weight:500}" _n
file write `lssum' "td.r,th.r{text-align:right;font-variant-numeric:tabular-nums;width:70px}" _n
file write `lssum' "td.mono{font-family:ui-monospace,Consolas,monospace;font-size:11px}" _n
file write `lssum' "col.narrow{width:60px} col.modeltype{width:120px} col.wide{width:auto} col.nw{width:140px}" _n
file write `lssum' ".pct{color:#6b7280;font-size:11px}" _n
file write `lssum' "tr.warn td{background:#fef3c7}" _n
file write `lssum' "td.cellflag{background:#fee2e2;color:#991b1b;font-weight:600}" _n
file write `lssum' "tr.catstart td{border-top:3px solid #2c3e50} tr.h40 td{background:#fef3c7;font-weight:600} tr.foot td{background:#f3f4f6;font-weight:600}" _n
file write `lssum' "td.small{background:#fef3c7 !important;color:#92400e;font-weight:600} td.zero{background:#fee2e2 !important;color:#991b1b;font-weight:600}" _n
file write `lssum' "table.idtest th, table.idtest td{word-wrap:normal;overflow-wrap:normal;word-break:normal;hyphens:manual} table.idtest td.r, table.idtest th.r{width:auto}" _n
file write `lssum' ".missing-note{color:#c0392b;font-size:13px}" _n
file write `lssum' "tr.sig-pos td{background:#dbeafe}" _n
file write `lssum' "tr.sig-neg td{background:#fee2e2}" _n
* FI adaptation (2026-12-03, tiinasav): the same colours for a single cell
* (the group fit table of L1-L7, two statistics per row).
file write `lssum' "td.sig-pos{background:#dbeafe} td.sig-neg{background:#fee2e2}" _n
file write `lssum' "tr.best td{background:#dcfce7}" _n
file write `lssum' "td.rz{text-align:right;font-variant-numeric:tabular-nums;background:#fee2e2;color:#991b1b;font-weight:600}" _n
file write `lssum' ".sw{display:inline-block;width:.8em;height:.8em;margin-right:.45em;vertical-align:-1px;border-radius:2px}" _n
file write `lssum' "details{margin:.4rem 0 1rem}" _n
file write `lssum' "summary{cursor:pointer;font-weight:600;color:#1d4ed8;font-size:12px}" _n
file write `lssum' "details ul{margin:.4rem 0 0;padding-left:1.1rem;font-size:12px;color:#333}" _n
file write `lssum' "details li{margin-bottom:.15rem}" _n
file write `lssum' ".wbhint{font-size:11px;color:#555;margin:.3rem 0 .8rem}" _n
file write `lssum' ".banner{border-radius:10px;margin:-1.2rem -1.5rem 1.5rem;padding:1.1rem 1.5rem;background:linear-gradient(115deg,#fff7ed 0%,#f9e6eb 20%,#f6e4f0 40%,#efe7f4 60%,#e9eaf8 80%,#dfe9f8 100%);color:#1e293b;box-shadow:0 1px 3px rgba(0,0,0,.08);border:1px solid #f0e4d3}" _n
file write `lssum' ".banner h1{margin:0}" _n
file write `lssum' "figure{display:inline-block;margin:.5rem 1rem 1rem 0;max-width:420px}" _n
file write `lssum' "figure img{max-width:100%;border:1px solid #dee2e6;border-radius:4px}" _n
file write `lssum' "figcaption{font-size:11px;color:#555;margin-top:.2rem}" _n
* FI adaptation (2026-11-24, tiinasav): external validation styling,
* CLAUDE.md "External validation colour" (the same in every 0XB report).
file write `lssum' ".extval{background:#f5f3ff;border:1px solid #ddd6fe;border-left:5px solid #7c3aed;border-radius:8px;padding:.4rem 1rem .8rem;margin:1.4rem 0}" _n
file write `lssum' ".extval-badge{display:inline-block;background:#7c3aed;color:#fff;font-size:11px;font-weight:600;border-radius:999px;padding:1px 9px;margin-right:8px;vertical-align:2px}" _n
file write `lssum' "th.ext{background:#6d28d9;text-align:right} td.extr{background:#ede9fe;text-align:right;font-variant-numeric:tabular-nums} td.extflag{background:#c4b5fd;color:#3b0764;font-weight:700;text-align:right;font-variant-numeric:tabular-nums}" _n
file write `lssum' "nav.toc{font-size:12px;background:#f8fafc;border:1px solid #e2e8f0;border-radius:8px;padding:.6rem 1rem;margin:0 0 1.2rem;max-width:1100px} nav.toc b{color:#1e293b} nav.toc ol{margin:.3rem 0 0;padding-left:1.3rem;columns:2;column-gap:2rem} nav.toc li{margin:.1rem 0;break-inside:avoid} nav.toc ul{margin:.1rem 0 .2rem;padding-left:1rem} nav.toc a{color:#1d4ed8;text-decoration:none} nav.toc a:hover{text-decoration:underline}" _n
file write `lssum' "</style>" _n
file write `lssum' "</head><body>" _n

file write `lssum' `"<div class=banner><h1>11: Labour Supply Utility (7 discrete-choice hours-of-work models)</h1></div>"' _n
file write `lssum' `"<p class=meta>Generated: `ts'</p>"' _n
* FI adaptation (2026-10-06, tiinasav): run time of the labour supply
* pipeline (FI master-elast.do sets rt_secs_ls right before calling this
* report), as in the other regression reports. When called after script 1
* (ls_report_partial = 1) it is the time so far.
if "${rt_secs_ls}" != "" {
    local rt_s = ${rt_secs_ls}
    local rt_txt "`rt_s' s"
    if `rt_s' >= 60 local rt_txt = trim(string(`rt_s' / 60, "%9.1f")) + " min (`rt_s' s)"
    local rt_what "FI master-elast.do (the labour supply pipeline)"
    if "${ls_report_partial}" == "1" local rt_what "FI master-elast.do up to script 1"
    file write `lssum' `"<p class=meta>Run time of `rt_what': <b>`rt_txt'</b>. Wage imputation method: impmethod = ${impmethod}; share of households: ls_debug_share = ${ls_debug_share}.</p>"' _n
}

* FI adaptation (2026-11-24, tiinasav): quick links to the sections (user
* request 2026-11-24); the headings below carry the matching ids.
file write `lssum' `"<nav class=toc><b>Sections</b><ol>"' _n
file write `lssum' `"<li><a href="#roadmap">Roadmap: labour supply pipeline</a></li>"' _n
file write `lssum' `"<li><a href="#link">Steps 1, 2a, 2 &middot; EUROMOD data linked to the panel</a><ul><li><a href="#idtest">Step 1 &middot; which panel wave matches</a></li><li><a href="#empwave">Step 2 &middot; EUROMOD persons in the panel wave</a></li><li><a href="#lhwsr">Step 2 &middot; hours of persons not employed at the interview</a></li></ul></li>"' _n
file write `lssum' `"<li><a href="#hours">Step 2 &middot; Weekly hours by sex and education</a></li>"' _n
file write `lssum' `"<li><a href="#obswage">Step 2 &middot; Observed hourly wage (diagnostics only)</a><ul><li><a href="#lowwhy">Why are the lowest observed wages so low?</a></li></ul></li>"' _n
file write `lssum' `"<li><a href="#benefits">Step 2 &middot; Benefit and pension variables (B1-B3)</a></li>"' _n
file write `lssum' `"<li><a href="#models">Steps 10-14 &middot; Utility models 4a-4d</a><ul><li><a href="#checks">(2) Model checks: elasticities, marginal utilities, hours fit</a></li><li><a href="#drops">(2b) Sample drops in 4a-4d</a></li><li><a href="#famleave">Family leave: parental and home care allowance</a></li><li><a href="#famkids">Parents of children under 3: family leave and work</a></li><li><a href="#childfit">Employment by the youngest child's age: observed and predicted</a></li><li><a href="#groupfit">Observed and predicted work by group (fit check of L1-L7)</a></li><li><a href="#income">(3) Household disposable income by hours alternative</a></li><li><a href="#kids">Single households by number of children</a></li><li><a href="#incdist">Income types before and after the drops</a></li><li><a href="#flat">(3c) Income that does not rise with hours</a></li><li><a href="#obshyp">Observed and hypothetical earnings</a></li><li><a href="#incbox">(3d) Income by hours alternative: box plots</a></li><li><a href="#wagebox">(3e) Wage by chosen hours</a></li><li><a href="#mui">(3f) Marginal utility of income</a></li><li><a href="#mul">(3f) Marginal utility of leisure</a></li><li><a href="#wage08">(3g) The 08 wage of the hours alternatives</a></li></ul></li>"' _n
file write `lssum' `"<li><a href="#coef">(4) Coefficients by sheet</a><ul><li><a href="#sh_Single_female">L1 single women</a></li><li><a href="#sh_Single_male">L2 single men</a></li><li><a href="#sh_Couples">L3 couples</a></li><li><a href="#sh_SingleDep_Females">L4 women, partner not flexible</a></li><li><a href="#sh_SingleDep_Males">L5 men, partner not flexible</a></li><li><a href="#sh_SingleAC_Females">L6 adult children, women</a></li><li><a href="#sh_SingleAC_Males">L7 adult children, men</a></li></ul></li>"' _n
file write `lssum' "</ol></nav>" _n



/* ============================================================
   Roadmap of the labour supply pipeline
   (input_processing/labour_supply/do-files_FI/)
   ============================================================ */
* FI adaptation (2026-09-29, tiinasav): new section at the user's request -
* the stages of the new pipeline.
* FI adaptation (2026-10-06, tiinasav): one row per script, in the order
* FI master-elast.do runs them.
* FI adaptation (2026-10-12, tiinasav): the Status, Last run and Next step
* columns removed at the user's request, with the file checks behind Last
* run (programs fi_rm_ev and fi_rm_sheets). The rows follow the current FI
* pipeline and the FI pipeline slides: new row 2b add_wage08_FI.do, 11B
* after script 1 is now 2c, and PL's health fill-in model and Heckman wage
* equations are no longer described as used (user decision 2026-10-12).
* FI adaptation (2026-12-08, tiinasav): new row 13b, script 4e (00A's
* ls_child_copy), after 4d; the diagnostics and 11B rows keep their
* labels 14 and 15.
local rm_lbl "0 1 2 2a 2b 2c 3 4 5 6 7 8 9 10 11 12 13 13b 14 15"
local rm_n : word count `rm_lbl'
local rm_ft "${ls_java_min_hours_ft}"
if "`rm_ft'" == "" local rm_ft "ls_java_min_hours_ft"

* row locals: scr = script, what = what it does, out = what it produces
local scr1 "FI master-elast.do"
local what1 "Checks 00A's globals, derives the paths and hours categories and runs every script below in this order."
local out1 "reg_labourSupplyUtility.xlsx with its Info sheet only"
local scr2 "test_id_match_euromod_panel_FI.do"
local what2 "Tests whether the persons of EUROMOD's input data are found in the SimPaths panel by id."
local out2 "diag_11_id_match_euromod_panel_FI.dta; this report"
local scr3 "1-input and output data-std model.do"
local what3 "Base data for singles and couples: EUROMOD's input data linked by person id to the SimPaths panel wave of the EUROMOD dataset's collection year (ls_health_panel_year), and the EUROMOD households with no member in that wave dropped (ls_drop_unmatched_hh); the observed hourly wage cut at percentiles ls_wage_pctile_low / ls_wage_pctile_high (ls_wage_trim); the wage of the hours alternatives from 08_reg_wages_FI.do (row 2b); the hours alternatives and their earnings (the self-employed's in EUROMOD FI's parts of yse, ls_yse_parts); one EUROMOD run per alternative. PL's health fill-in model and Heckman wage equations still run here, but neither the wage nor the utility models use them (to be removed, TODO.md)."
local out3 "individuals_wage1/2, individuals_output_wage1/2, full_info, afterheckman; diag_11_ls_*.dta for this report"
local scr4 "&#8627; add_original_SILC_vars.do (called by script 1)"
local what4 "Extracts the persons of the SimPaths panel wave with their EU-SILC person id (rb030); script 1 merges the file onto the EUROMOD data to find the households that are in the panel wave. The file also carries self-rated health (dhe), which only PL's Heckman equations use."
local out4 "temp_dhe.dta"
local scr5 "&#8627; add_wage08_FI.do (called by script 1)"
local what5 "Hourly wage of the hours alternatives from 08_reg_wages_FI.do's equations (reg_wages.xlsx), as Java computes it: W1fb/W1mb for persons with a wage in the previous panel wave, else W1fa/W1ma; Pt = 0, no random term; alternatives under `rm_ft' hours get the part-time factor exp(b_Pt). Stops if anyone in the labour supply sample has no 08 wage."
local out5 "yivwg (08 wage), ls_ptf; diag_11_ls_wage_source_FI.dta"
local scr6 "&#8627; 11B (called by the master after script 1)"
local what6 "Refreshes this report part-way; the 4a-4d parts then still show the previous run's files."
local out6 "labour_supply_summary_FI.html"
local scr7 "2a-singles sample-std model.do"
local what7 "Singles' estimation samples and the utility function's variables (income, leisure, their interaction, hrs_40plus, work history)."
local out7 "singles_indep_wage1/2, singles_dep_wage1/2, singles_wage1/2"
local scr8 "2b-couples sample-std model.do"
local what8 "The same for couples where both partners choose their hours (4 x 4 hours combinations)."
local out8 "couples_wage1/2"
local scr9 "3a-EM single wage elasticity-std model.do"
local what9 "EUROMOD run for singles with a 10 % higher gross wage, for the elasticities."
local out9 "sim_singles_indep/dep_110_individuals_output_wage1/2"
local scr10 "3b-EM couple wage elasticity-std model.do"
local what10 "The same for couples, each partner's wage separately."
local out10 "sim_couples_110male/female_output_wage1/2"
local scr11 "adult children: 1-input and output data-dropped sample.do"
local what11 "Splits adult children living with their parents into their own households, with script 1's 08 wage (from afterheckman), and runs EUROMOD for them per hours alternative."
local out11 "individuals_output_wage1/2-dropped_sample"
local scr12 "adult children: 2-singles sample-dropped sample.do"
local what12 "Adult children's estimation sample and utility variables."
local out12 "singles_indep_wage1/2-dropped_sample"
local scr13 "adult children: 3-EM single wage elasticity-adult_ch.do"
local what13 "EUROMOD run for adult children with a 10 % higher wage."
local out13 "sim_singles_indep_110_individuals_output_wage1/2-dropped_sample"
local scr14 "4a-singles_indep_elast-std model - final.do"
local what14 "Utility model (asclogit) for singles, women and men separately; elasticities and marginal utilities."
local out14 "sheets Single_female, Single_male; rows of summary_table.xlsx; graphs in LS_final/singles-ind"
local scr15 "4b-singles_dep_elast-std model - final.do"
local what15 "Utility model for singles whose partner cannot choose their hours; women and men in one model."
local out15 "sheets SingleDep_Females, SingleDep_Males; summary_table.xlsx; LS_final/singles-dep"
local scr16 "4c-couples elast-std model - final.do"
local what16 "Joint utility model of couples; own and cross elasticities."
local out16 "sheet Couples; couple_sum.xlsx, couple_sum2.xlsx; LS_final/couples; ls_l3_child_terms.dta (the woman's child terms, for 4e)"
local scr17 "4d-singles_indep_elast-adult_ch - final.do"
local what17 "Utility model for adult children; women and men in one model, each with their own 35+ hours term."
local out17 "sheets SingleAC_Females, SingleAC_Males; summary_table.xlsx; LS_final/singles-adch"
local scr18 "4e-child terms to L1 and L4_FI.do"
local what18 "With 00A's ls_child_copy 1: copies the woman's three child terms of L3 (4c) as they are onto the sheets of L1 and L4 (L3's coefficients and variances, covariance 0 with the other rows), and redoes the fit of the L1 and L4 women by the youngest child's age and by group with them. With 0: only checks that those sheets have no copied rows."
local out18 "rows FemaleLeisure_YoungestChild0-2 on the sheets Single_female and SingleDep_Females; the L1 and L4 women's rows of diag_11_ls_childfit_FI.dta and diag_11_ls_groupfit_FI.dta"
local scr19 "diagnostics/: ls_flat_income_diag_FI.do, ls_income_by_alt_box_FI.do, ls_wage_by_hours_box_FI.do, ls_mu_by_income_FI.do, ls_income_obs_hyp_FI.do (run by the master); ls_sim_benefits_by_model_FI.do, 4a_diag_income_coefficients_FI.do, ls_outlier_income_FI.do, ls_yse_methods_FI.do, ls_unemp_ben_by_alt_FI.do, ls_4a_wage08_test_FI.do, ls_wage08_compare_FI.do (run by hand)"
local what19 "Diagnostics only. Flat income: the persons whose household income does not rise with hours in any working alternative, and where the gain is lost (see (3c)). Box plots: income by hours alternative, worker type and income type (see (3d)); the wage of the hours alternatives and the observed wage by chosen hours (see (3e)). Marginal utility of income by income level and hours (see (3f)). Run by hand, not shown in this report: 4a's model in four variants with PL's coefficients for comparison (removed from the master and this report on 2026-10-12); the largest other market incomes in the singles' samples and L1 / L2 re-estimated without them (ls_outlier_income_FI.do, 2026-10-12); the self-employed's income by hours alternative passed to EUROMOD the previous and the new way (ls_yse_methods_FI.do, 2026-10-13; its graphs were replaced on 2026-11-23 by the employees and self-employed figure of ls_income_obs_hyp_FI.do, shown before (3d)); every input and simulated income component by utility model and hours alternative (ls_sim_benefits_by_model_FI.do, 2026-11-20, CSV files); the simulated unemployment benefits by hours alternative for observed workers and observed unemployed - is the benefit paid at 0 hours, and is it adjusted to the earnings at 17-50 hours (ls_unemp_ben_by_alt_FI.do, 2026-10-13); and the two tests of 08's wage against script 1's Heckman wage before the switch of 2026-10-07."
local out19 "diag_11_ls_flat_income_FI.dta; graphs ls_income_box, ls_wage_hours_box and ls_mu_income (L1-L7); graph ls_income_obs_hyp_FI and diag_11_ls_income_obs_hyp_FI.dta; by hand: ls_sim_benefits_*_FI.csv, diag_11_ls_4a_variants_FI.dta, diag_11_ls_outlier_top_FI.dta, diag_11_ls_outlier_L1L2_FI.dta, diag_11_ls_yse_methods_FI.dta, diag_11_ls_unemp_ben_FI.dta, diag_11_ls_4a_wage08_FI.dta, diag_11_ls_wage08_FI.dta, graph ls_wage08_compare_FI"
local scr20 "11B (called by the master at the end)"
local what20 "Brings the whole chain together in this report."
local out20 "labour_supply_summary_FI.html"

file write `lssum' "<h2 id=roadmap>Roadmap: labour supply pipeline</h2>" _n
file write `lssum' `"<p class=meta>The labour supply pipeline (input_processing/labour_supply/do-files_FI/, master FI master-elast.do) adapts SimPathsEU's Polish labour supply scripts for Finland file by file. One row per script, in the order the master runs them; the same rows as the FI pipeline slides. Files without a folder are in the master's local_data ($dir_reg_data/labour_supply); diag_11_* files in $dir_reg_data; xlsx files and LS_final in $dir_reg_out/labour_supply. Only reg_labourSupplyUtility.xlsx goes to Java. <b>Steps:</b> every section heading below starts with the step(s) it reports on - the # of this table, the same numbers as in the pipeline slides.</p>"' _n
file write `lssum' `"<table><colgroup><col style="width:36px"><col style="width:24%"><col><col style="width:26%"></colgroup>"' _n
file write `lssum' `"<thead><tr><th class=r>#</th><th>Script</th><th>What it does</th><th>Produces</th></tr></thead><tbody>"' _n
forvalues k = 1/`rm_n' {
    local lb : word `k' of `rm_lbl'
    file write `lssum' `"<tr><td class=r>`lb'</td><td class=mono>`scr`k''</td><td>`what`k''</td><td class=mono>`out`k''</td></tr>"' _n
}
file write `lssum' "</tbody></table>" _n

/* ============================================================
   Labour supply pipeline (labour_supply/do-files_FI): EUROMOD's
   input data linked to the SimPaths panel by id
   ============================================================ */
* FI adaptation (2026-10-08, tiinasav): section headings start with the
* roadmap steps (the # column above, the numbers of the pipeline slides),
* so the report, the summary and the slides can be read side by side
* (user request 2026-10-08).
* FI adaptation (2026-10-12, tiinasav): was "self-rated health from the
* SimPaths panel". FI's labour supply pipeline uses the panel link to keep
* only the households that are in the panel wave and to compute the 08 wage
* (add_wage08_FI.do); the health it carries fed only PL's Heckman equations
* and PL's health fill-in model, which FI does not use (user decision
* 2026-10-12). The outline step on the fill-in was removed.
file write `lssum' "<h2 id=link>Steps 1, 2a, 2 &middot; EUROMOD's input data linked to the SimPaths panel</h2>" _n
file write `lssum' `"<p class=meta>The labour supply pipeline (input_processing/labour_supply/do-files_FI/, adapted file by file from SimPathsEU's Polish scripts) starts from EUROMOD's FI input data. Each EUROMOD person is linked by id to the SimPaths panel (FI_pooled_ipop.dta) in the wave of the EUROMOD dataset's collection year (ls_health_panel_year in 00A). The link is used twice: EUROMOD households with no member in that wave are dropped, so only households found in both data sets enter the pipeline; and the wage of the hours alternatives (step 2b) is computed from the same persons' records in 08_reg_wages_FI.do's panel data. This section documents the link.</p>"' _n

file write `lssum' "<h3>Outline</h3>" _n
file write `lssum' "<ol class=meta>" _n
file write `lssum' `"<li><b>Step 1 &middot; Test the link</b> (input_processing/labour_supply/test_id_match_euromod_panel_FI.do): merges the EUROMOD dataset's person and household ids onto the panel waves of its collection year and the two neighbouring years, and checks that the matches are the same people and households (same sex and consistent age; same region and household size). Result: first table below.</li>"' _n
file write `lssum' `"<li><b>Step 2a &middot; Persons of the panel wave</b> (add_original_SILC_vars.do): reads panel wave ls_health_panel_year, recovers the EU-SILC person id rb030 from the panel's idperson and saves the persons as temp_dhe.dta (with their self-rated health, which only PL's Heckman equations use). Stops if the wave is not the EUROMOD dataset's collection year (file_input) - any other wave would still match the persons who were in the panel that year, silently.</li>"' _n
file write `lssum' `"<li><b>Step 2 &middot; Merge</b> (script 1, 1-input and output data-std model.do): temp_dhe.dta is merged onto the EUROMOD persons on idperson; only EUROMOD persons are kept. EUROMOD households none of whose members is in the panel wave are then dropped (ls_drop_unmatched_hh = 1 in 00A, user decision 2026-09-29). Result: second table below.</li>"' _n
file write `lssum' "</ol>" _n

* FI adaptation (2026-10-08, tiinasav): the "Linking variable" subsection
* shortened to one paragraph without its own heading (user request); the
* full description of the id stays in add_original_SILC_vars.do's header.
file write `lssum' `"<p class=meta><b>Linking variable:</b> EUROMOD idperson = EU-SILC rb030 (EUROMOD's data requirement document; idhh = db030). The ids are EU-SILC's own and stay the same from year to year.</p>"' _n

* ---- id-link test table ----
file write `lssum' "<h3 id=idtest>Step 1 &middot; Test: which panel wave matches the EUROMOD dataset</h3>" _n
capture use "$dir_reg_data/diag_11_id_match_euromod_panel_FI.dta", clear
if _rc != 0 {
    file write `lssum' `"<p class=missing-note>diag_11_id_match_euromod_panel_FI.dta not found in $dir_reg_data - run input_processing/labour_supply/test_id_match_euromod_panel_FI.do to populate this table.</p>"' _n
}
else if _N == 0 {
    file write `lssum' `"<p class=missing-note>diag_11_id_match_euromod_panel_FI.dta exists but has no rows.</p>"' _n
}
else {
    local t_ds = em_dataset[1]
    local t_sy = em_survey_year[1]
    local t_date = run_date[1]
    quietly summarize matched if inlist(panel_key, "idperson", "idhh")
    local t_full = r(sum)
    keep if !inlist(panel_key, "idperson", "idhh")
    egen double t_maxpct = max(pct_matched), by(level)
    gen byte t_best = (pct_matched == t_maxpct)
    foreach lv in person household {
        quietly summarize wave if t_best & level == "`lv'"
        local t_bw_`lv' = r(min)
        quietly summarize t_maxpct if level == "`lv'"
        local t_bp_`lv' = string(r(max), "%9.1f")
    }
    gsort -level panel_key wave
    file write `lssum' `"<p class=meta>EUROMOD dataset `t_ds' (collection year `t_sy'); test run `t_date'. Green row = the panel wave with the highest match share for that level. Plausible = same sex and an age difference consistent with the wave (persons), or same region and household size within one person (households). Source: diag_11_id_match_euromod_panel_FI.dta.</p>"' _n
    * FI adaptation (2026-09-29, tiinasav): wider numeric columns (the 60px
    * ones broke "EUROMOD", "Matched" and "Household" mid-word, user's
    * request); the key column no longer takes the spare width.
    * FI adaptation (2026-09-29, tiinasav): EUROMOD-only and panel-only
    * columns (units minus matched), at the user's question how many are in
    * one file but not the other.
    file write `lssum' `"<table class=idtest><colgroup><col style="width:90px"><col style="width:95px"><col style="width:19%"><col style="width:90px"><col style="width:80px"><col style="width:80px"><col style="width:90px"><col style="width:80px"><col style="width:100px"><col style="width:100px"><col></colgroup>"' _n
    file write `lssum' `"<thead><tr><th>Panel wave</th><th>Level</th><th>Key (EUROMOD = panel)</th><th class=r>EUROMOD units</th><th class=r>Panel units</th><th class=r>Matched</th><th class=r>In EUROMOD only</th><th class=r>In panel only</th><th class=r>% of EUROMOD matched</th><th class=r>% of matches plausible</th><th>Most common age differences, panel minus EUROMOD (share of matches)</th></tr></thead><tbody>"' _n
    local nrows = _N
    forvalues i = 1/`nrows' {
        local v_w = string(wave[`i'], "%9.0f")
        local v_lv = level[`i']
        local v_key = panel_key[`i']
        local v_keylab "`v_key'"
        if "`v_key'" == "pid"   local v_keylab "idperson = rb030 (panel idperson from digit 6)"
        if "`v_key'" == "pb030" local v_keylab "idperson = pb030 (panel P-file id)"
        if "`v_key'" == "hid"   local v_keylab "idhh = db030 (panel idhh from digit 6)"
        local v_nem = string(n_EUROMOD[`i'], "%12.0fc")
        local v_npn = string(n_panel[`i'], "%12.0fc")
        local v_nm = string(matched[`i'], "%12.0fc")
        local v_eo = string(n_EUROMOD[`i'] - matched[`i'], "%12.0fc")
        local v_po = string(n_panel[`i'] - matched[`i'], "%12.0fc")
        local v_pm = string(pct_matched[`i'], "%9.1f")
        local v_pp = cond(missing(pct_plausible[`i']), "&ndash;", string(pct_plausible[`i'], "%9.1f"))
        local v_ad "&ndash;"
        if "`v_lv'" == "person" & !missing(agediff1[`i']) {
            local v_ad = string(agediff1[`i'], "%9.0f") + " (" + string(agediff1_pct[`i'], "%9.0f") + " %)"
            if !missing(agediff2[`i']) local v_ad = "`v_ad', " + string(agediff2[`i'], "%9.0f") + " (" + string(agediff2_pct[`i'], "%9.0f") + " %)"
        }
        local v_cls ""
        local v_wlab "`v_w'"
        if t_best[`i'] == 1 {
            local v_cls " class=best"
            local v_wlab "`v_w' (best)"
        }
        local v_lvlab = cond("`v_lv'" == "person", "Person", "Household")
        file write `lssum' `"<tr`v_cls'><td>`v_wlab'</td><td>`v_lvlab'</td><td class=mono>`v_keylab'</td><td class=r>`v_nem'</td><td class=r>`v_npn'</td><td class=r>`v_nm'</td><td class=r>`v_eo'</td><td class=r>`v_po'</td><td class=r>`v_pm'</td><td class=r>`v_pp'</td><td>`v_ad'</td></tr>"' _n
    }
    file write `lssum' "</tbody></table>" _n
    if "`t_bw_person'" == "`t_sy'" & "`t_bw_household'" == "`t_sy'" {
        file write `lssum' `"<p class=meta><b>Conclusion:</b> the best alignment is panel wave `t_sy', the EUROMOD dataset's own collection year (`t_bp_person' % of EUROMOD persons and `t_bp_household' % of EUROMOD households matched). The neighbouring waves match only the households of rotation groups interviewed in both years, and their age differences shift by the year gap: EUROMOD's dag (rx020) is age at the end of the income year (collection year - 1) and the panel's is age at the interview, so in the matching wave the difference is 0 or 1. The panel's year (swv) is the EU-SILC collection year, and ls_health_panel_year must be the EUROMOD dataset's collection year. The full GESIS ids (panel idperson/idhh as whole numbers) matched `t_full' times in all waves together - expected 0, as they carry the extra rotation-group and dropout-year digits.</p>"' _n
    }
    else {
        file write `lssum' `"<p class=missing-note>The best-matching panel wave (persons `t_bw_person', households `t_bw_household') is not the EUROMOD dataset's collection year (`t_sy') - check the dataset and ls_health_panel_year before relying on the health merge.</p>"' _n
    }
}

* ---- EUROMOD persons in the panel wave ----
* FI adaptation (2026-10-12, tiinasav): replaces the tables "Health values
* after the merge" and "Health category by source" (PL's health fill-in
* model, which FI does not use - user decision 2026-10-12). The same file,
* diag_11_ls_dhe_source_FI.dta (script 1), is read for the link only: the
* households dropped and, of the persons kept, how many are in the panel
* wave. The sections that followed - the Heckman wage and selection
* samples, the Heckman wage imputation graphs, and health, education and
* region by sex and wage group - were removed with them: they described
* PL's wage imputation, and FI's wage comes from 08_reg_wages_FI.do since
* 2026-10-07 (see (3g)).
file write `lssum' "<h3 id=empwave>Step 2 &middot; EUROMOD persons in the panel wave (script 1)</h3>" _n
capture use "$dir_reg_data/diag_11_ls_dhe_source_FI.dta", clear
if _rc != 0 {
    file write `lssum' `"<p class=missing-note>diag_11_ls_dhe_source_FI.dta not found in $dir_reg_data - run the labour supply pipeline (input_processing/labour_supply/do-files_FI/FI master-elast.do, script 1) to populate this table.</p>"' _n
}
else if _N == 0 {
    file write `lssum' `"<p class=missing-note>diag_11_ls_dhe_source_FI.dta exists but has no rows.</p>"' _n
}
else {
    local h_ds = em_dataset[1]
    local h_wave = panel_wave[1]
    local h_date = run_date[1]
    local h_tot = n_total[1]
    local h_a "${age_becomes_semi_responsible}"
    quietly summarize n if inlist(src, 1, 2, 3)
    local h_in = r(sum)
    quietly summarize n if src == 4
    local h_out = r(sum)
    quietly summarize n if src == 5
    local h_child = r(sum)
    quietly summarize n if src == 6
    local h_noage = r(sum)
    * households with no member in the panel wave (a file from before
    * 2026-09-29 does not have them)
    local h_drop -1
    capture confirm variable drop_unmatched unmatched_hh unmatched_p
    if _rc == 0 {
        local h_drop = drop_unmatched[1]
        local h_uhh = string(unmatched_hh[1], "%12.0fc")
        local h_up = string(unmatched_p[1], "%12.0fc")
        local h_upp = string(100 * unmatched_p[1] / `h_tot', "%4.1f")
    }
    local h_dbgnote ""
    capture confirm variable debug_share
    if _rc == 0 {
        local h_dbg = debug_share[1]
        if `h_dbg' < 1 local h_dbgnote " <b>Debug run:</b> `=string(100 * `h_dbg', "%9.0f")' % of the households, evenly across idhh order (ls_debug_share = `=string(`h_dbg', "%4.2f")' in 00A_master_conditions_FI.do) - the counts cover that subset."
    }
    file write `lssum' `"<p class=meta>EUROMOD dataset `h_ds', panel wave `h_wave'; script 1 run `h_date'. Persons of the EUROMOD data after dropping the households outside the region list.`h_dbgnote' Source: diag_11_ls_dhe_source_FI.dta.</p>"' _n
    file write `lssum' `"<table class=idtest style="max-width:900px"><thead><tr><th>Group</th><th class=r>Persons</th><th class=r>% of persons kept</th></tr></thead><tbody>"' _n
    if `h_drop' == 1 file write `lssum' `"<tr><td>Dropped: EUROMOD households with no member in panel wave `h_wave' (`h_uhh' households; ls_drop_unmatched_hh = 1 in 00A)</td><td class=r>`h_up'</td><td class=r>&ndash;</td></tr>"' _n
    if `h_drop' == 0 file write `lssum' `"<tr class=warn><td>Kept although no member is in panel wave `h_wave' (`h_uhh' households; ls_drop_unmatched_hh = 0 in 00A) - also counted in the rows below</td><td class=r>`h_up'</td><td class=r>`h_upp'</td></tr>"' _n
    local h_l_in "`h_a'+, in panel wave `h_wave'"
    local h_l_out "`h_a'+, not in panel wave `h_wave'"
    if `h_drop' == 1 local h_l_out "`h_a'+, not in panel wave `h_wave' although their household is"
    local h_l_child "Under `h_a'"
    local h_l_noage "Age missing"
    foreach r in in out child noage {
        if "`r'" == "noage" & `h_noage' == 0 continue
        file write `lssum' `"<tr><td>`h_l_`r''</td><td class=r>`=string(`h_`r'', "%12.0fc")'</td><td class=r>`=string(100 * `h_`r'' / `h_tot', "%4.1f")'</td></tr>"' _n
    }
    file write `lssum' `"<tr class=foot><td>Persons kept</td><td class=r>`=string(`h_tot', "%12.0fc")'</td><td class=r>100.0</td></tr>"' _n
    file write `lssum' "</tbody></table>" _n
    file write `lssum' `"<p class=meta><b>Read:</b> a person aged `h_a' or over who is not in the panel wave has no record in 08_reg_wages_FI.do's data of that wave either, so the wage of the hours alternatives cannot be computed for them; add_wage08_FI.do stops if any of them is in the labour supply sample (ages ${age_seek_employment}-${age_force_retire}; step 2b, see (3g)). Persons under `h_a' are not in the labour supply sample; they stay in the data only for EUROMOD's household incomes.</p>"' _n
}
clear


* ---- observed hours of persons not employed at the interview ----
* FI adaptation (2026-11-30, tiinasav): new table (user decision
* 2026-11-30, 00A's ls_lhw_selfrep): how many of the observed hours above
* 0 EUROMOD imputed from the income year's earnings, and how many of those
* persons reported not being employed at the same interview (script 1,
* diag_11_ls_lhw_selfrep_FI.dta).
file write `lssum' "<h3 id=lhwsr>Step 2 &middot; Observed hours of persons not employed at the interview (script 1)</h3>" _n
capture use "$dir_reg_data/diag_11_ls_lhw_selfrep_FI.dta", clear
if _rc != 0 | _N == 0 {
    file write `lssum' `"<p class=missing-note>diag_11_ls_lhw_selfrep_FI.dta not found in $dir_reg_data (or empty) - run the labour supply pipeline's script 1 of 2026-11-30 or later.</p>"' _n
}
else {
    local sr_on = lhw_selfrep[1]
    local sr_ds = em_dataset[1]
    local sr_wv = panel_wave[1]
    local sr_date = run_date[1]
    local sr_act "are set to 0 (ls_lhw_selfrep = 1 in 00A, user decision 2026-11-30)"
    if `sr_on' != 1 local sr_act "are kept as they are (ls_lhw_selfrep = 0 in 00A)"
    file write `lssum' `"<p class=meta><b>Why.</b> EU-SILC asks the weekly hours (pl060) only of persons who report being employed at the interview (pl032 = 1). EUROMOD imputes the hours of the others from the income year's earnings (lhw_f = 4), so a mother at home at the interview who worked before her leave gets about full-time hours, and the utility models would see her choosing work. The starting population sets the hours of the self-reported not employed to 0 (02_create_variables_FI.do). <b>Rule:</b> the imputed hours of a person who reported not being employed in panel wave `sr_wv' (les_c4 2-4, the same interview) `sr_act'; a person not found in the panel keeps the hours. Persons aged ${age_seek_employment}-${age_force_retire} with hours above 0 in EUROMOD `sr_ds', before the rule; grey = share of them. Script 1 run `sr_date'. Source: diag_11_ls_lhw_selfrep_FI.dta.</p>"' _n
    file write `lssum' `"<table class=idtest style="max-width:1100px"><thead><tr><th>Sex</th><th class=r>Hours above 0</th><th class=r>Imputed</th><th class=r>Imputed, self-reported employed</th><th class=r>Imputed, self-reported not employed</th><th class=r>Imputed, status not known</th></tr></thead><tbody>"' _n
    foreach v in n_pos n_imp n_imp_emp n_imp_not n_imp_unk {
        quietly summarize `v'
        local sr_t_`v' = r(sum)
    }
    forvalues i = 1/`=_N + 1' {
        if `i' <= _N {
            local sr_sx = cond(dgn[`i'] == 0, "Women", "Men")
            foreach v in n_pos n_imp n_imp_emp n_imp_not n_imp_unk {
                local sr_`v' = `v'[`i']
            }
        }
        else {
            local sr_sx "<b>All</b>"
            foreach v in n_pos n_imp n_imp_emp n_imp_not n_imp_unk {
                local sr_`v' = `sr_t_`v''
            }
        }
        local sr_row = "<tr><td>`sr_sx'</td><td class=r>" + string(`sr_n_pos', "%9.0fc") + "</td>"
        foreach v in n_imp n_imp_emp n_imp_not n_imp_unk {
            local sr_cls "r"
            if "`v'" == "n_imp_not" & `sr_on' == 1 & `sr_`v'' > 0 local sr_cls "rz"
            local sr_row = "`sr_row'<td class=`sr_cls'>" + string(`sr_`v'', "%9.0fc") + " <span class=pct>(" + string(100 * `sr_`v'' / max(`sr_n_pos', 1), "%4.1f") + " %)</span></td>"
        }
        file write `lssum' `"`sr_row'</tr>"' _n
    }
    file write `lssum' "</tbody></table>" _n
    if `sr_on' == 1 file write `lssum' `"<p class=meta><b>Red:</b> the persons whose hours the rule set to 0; their observed choice in the utility models is 0 hours. Their earnings and EUROMOD's activity status are not changed: the hours alternatives get their earnings from the wage of the alternatives.</p>"' _n
}
clear


/* ============================================================
   New pipeline: weekly hours by sex and education, histogram
   (script 1, diag_11_ls_hours_by_edu_FI.dta)
   ============================================================ */
* FI adaptation (2026-09-29, tiinasav): new section at the user's request -
* the workers' weekly hours hour by hour, women and men by education, in
* the new pipeline's labour supply sample.
* FI adaptation (2026-10-08, tiinasav): the hour-by-hour table replaced
* by a histogram (user request): observed weekly hours on the x axis, one
* panel per sex and education level, each panel in percent of its own
* workers; dashed lines at the hrs_cat boundaries (fi_hrs_cat_cutoffs).
* Same data file as before (one row per hours x sex x education with its
* count n), drawn with n as frequency weight.
file write `lssum' "<h2 id=hours>Step 2 &middot; New pipeline: weekly hours by sex and education (script 1)</h2>" _n
capture use "$dir_reg_data/diag_11_ls_hours_by_edu_FI.dta", clear
if _rc != 0 {
    file write `lssum' `"<p class=missing-note>diag_11_ls_hours_by_edu_FI.dta not found in $dir_reg_data - run the new pipeline (input_processing/labour_supply/do-files_FI/FI master-elast.do, script 1) to populate this figure.</p>"' _n
}
else if _N == 0 {
    file write `lssum' `"<p class=missing-note>diag_11_ls_hours_by_edu_FI.dta exists but has no rows.</p>"' _n
}
else {
    local u_date = run_date[1]
    local u_dbg = debug_share[1]
    local u_nonint = nonint[1]
    quietly summarize n if edu == 9
    local u_edmiss = r(sum)
    keep hours dgn edu n
    quietly drop if edu == 9 | n <= 0 | missing(n)
    label define fi_u_sex 0 "Women" 1 "Men", replace
    label values dgn fi_u_sex
    label define fi_u_edu 1 "Low education" 2 "Medium education" 3 "High education", replace
    label values edu fi_u_edu
    * workers and most common hours per panel, for the caption
    local u_cnt ""
    foreach g in 0 1 {
        local u_sx = cond(`g' == 0, "women", "men")
        local u_cnt "`u_cnt' `u_sx':"
        foreach e in 1 2 3 {
            local u_el = cond(`e' == 1, "low", cond(`e' == 2, "medium", "high"))
            quietly summarize n if dgn == `g' & edu == `e'
            local u_tot = r(sum)
            local u_mx = r(max)
            local u_md ""
            if `u_tot' > 0 {
                quietly levelsof hours if dgn == `g' & edu == `e' & n == `u_mx', local(u_md) clean
                local u_md = subinstr("`u_md'", " ", "/", .)
                local u_md = " (most common `u_md' h, " + string(100 * `u_mx' / `u_tot', "%4.1f") + " %)"
            }
            local u_cnt = "`u_cnt' `u_el' " + string(`u_tot', "%12.0fc") + "`u_md',"
        }
        local u_cnt = substr("`u_cnt'", 1, length("`u_cnt'") - 1) + ";"
    }
    local u_xl ""
    foreach cut of global fi_hrs_cat_cutoffs {
        local u_xl "`u_xl' `=`cut' + 0.5'"
    }
    local u_gf "graphs/ls_hours_by_edu_FI.png"
    local u_gok 0
    local u_xlo ""
    if `"`u_xl'"' != "" local u_xlo "xline(`u_xl', lcolor(gs6) lpattern(dash))"
    capture noisily histogram hours [fweight = n], discrete percent fcolor("219 234 254") lcolor("42 120 214") lwidth(vthin) `u_xlo' by(dgn edu, cols(3) title("Weekly hours of the workers by sex and education", size(medium)) note("") graphregion(color(white))) xtitle("Observed weekly hours (lhw)") ytitle("% of the panel's workers") xlabel(0(10)80) xsize(14) ysize(7) name(fi_u_hours, replace)
    if _rc == 0 {
        capture graph export "$dir_reg_out/`u_gf'", width(2200) replace
        if _rc != 0 {
            shell rm "$dir_reg_out/`u_gf'"
            capture graph export "$dir_reg_out/`u_gf'", width(2200) replace
        }
        if _rc == 0 local u_gok 1
    }
    local u_dbgnote ""
    if `u_dbg' < 1 local u_dbgnote " <b>Debug run:</b> `=string(100 * `u_dbg', "%9.0f")' % of the households."
    local u_notes ""
    if `u_nonint' > 0 local u_notes " `u_nonint' non-integer hours values were rounded down to whole hours."
    if `u_edmiss' > 0 local u_notes "`u_notes' `u_edmiss' workers with education missing are not shown."
    file write `lssum' `"<p class=meta>Observed weekly hours (lhw &gt; 0) of the workers of the new pipeline's labour supply sample (temp_not_flexible = 0: singles and couples of working age who are not students, sick or disabled, or pensioners), from EUROMOD's FI input data in script 1; run `u_date'.`u_dbgnote' One panel per sex and education level (script 1's dummies: low = deh 0-2, ISCED 0-2, basic education; medium = deh 3-4, ISCED 3-4, upper secondary and post-secondary; high = deh 5, tertiary); bars = share of the panel's workers at each whole hour. Dashed lines = hrs_cat boundaries (${fi_hrs_cat_cutoffs}: categories 1-34 / 35-40 / 41+); the spike at 40 hours lies inside the 35-40 category. Workers -`u_cnt'`u_notes' Source: diag_11_ls_hours_by_edu_FI.dta.</p>"' _n
    if `u_gok' file write `lssum' `"<figure style="display:block;max-width:1400px"><img src="`u_gf'" alt="Weekly hours of the workers by sex and education"><figcaption>Observed weekly hours by sex and education (`u_gf')</figcaption></figure>"' _n
    else file write `lssum' `"<p class=missing-note>The histogram could not be drawn or exported to $dir_reg_out/`u_gf' - see the Stata log.</p>"' _n
}


/* ============================================================
   New pipeline: observed hourly wage, cut points and low tail
   (script 1, diag_11_ls_wage_caps_FI.dta, diag_11_ls_wage_lowtail_FI.dta)
   ============================================================ */
* FI adaptation (2026-10-13, tiinasav): the cut point and low tail tables
* (first added 2026-09-29 and 2026-10-02) restored as a section of their
* own. They went out on 2026-10-12 with the Heckman wage imputation
* section they sat in, but script 1 still caps the observed hourly wage at
* these cut points (user noticed the table was missing). The text now says
* what the cut reaches with ls_wage_source = 08 and that only the hourly
* wage is cut.
file write `lssum' "<h2 id=obswage>Step 2 &middot; New pipeline: observed hourly wage, cut points and low tail (script 1)</h2>" _n
file write `lssum' `"<p class=meta>Script 1 computes each worker's observed hourly wage and cuts its tails at two percentiles (table below). With ls_wage_source = 08 (00A) the wage of the hours alternatives yivwg is 08_reg_wages_FI.do's wage (row 2b of the roadmap, (3g)), so the cut reaches the hours alternatives only through the persons who keep script 1's Heckman wage because 08's wage cannot be computed for them (columns <i>No 08 wage</i> in (3g)); it also shows in the observed wage of (3e). Only the hourly wage is cut: other incomes of the EUROMOD input data (capital income, pensions, benefits) pass to EUROMOD unchanged, and step 2a drops only the persons whose household income is zero or negative in some alternative (min_hhcon &le; 0). The largest other incomes of the estimation samples: arkisto/do-files_FI/diagnostics/ls_outlier_income_FI.do.</p>"' _n
* FI adaptation (2026-11-24, tiinasav): where the observed hourly wage is
* used (user request 2026-11-24). With ls_wage_source 08, impmethod 1 and
* ls_wage_trim 0 it does not enter reg_labourSupplyUtility.xlsx (script 1:
* individuals_wage1 keeps the 08 wage of add_wage08_FI.do for everyone;
* only individuals_wage2, impmethod 2, puts the observed wage on the
* workers). Any other setting is named in the note.
local ow_set "ls_wage_source = ${ls_wage_source}, impmethod = ${impmethod}, ls_wage_trim = ${ls_wage_trim} in 00A"
local ow_in ""
if "${impmethod}" == "2" local ow_in "`ow_in'; impmethod = 2 gives the workers' hours alternatives their observed wage (Java uses the 08 wage for everyone)"
if "${ls_wage_trim}" == "1" local ow_in "`ow_in'; ls_wage_trim = 1 drops the households of workers whose observed wage is outside the cut points"
if "${ls_wage_source}" != "08" local ow_in "`ow_in'; ls_wage_source = ${ls_wage_source}: the hours alternatives use script 1's Heckman wage, estimated on the observed wage"
if "`ow_in'" == "" {
    // FI adaptation (2026-12-04, tiinasav): 4.3 -> 4.348, 00A's weeks_per_month that script 1 now uses.
    file write `lssum' `"<p class=meta><b>The observed hourly wage is used only in diagnostics.</b> In this run (`ow_set') it does not enter reg_labourSupplyUtility.xlsx: the earnings of every hours alternative, the observed one included, are the 08 wage &times; the part-time factor &times; the alternative's hours &times; 4.348 (Java's WEEKS_PER_MONTH), as Java computes them (roadmap row 2b, (3g)). The observed wage appears only in this section, in (3e), in the observed and hypothetical earnings section, and in PL's Heckman wage equations of script 1, whose wage is kept only for comparison (yivwg_heck). It would enter the estimation with impmethod = 2 (the workers' alternatives at their observed wage, which Java does not do), ls_wage_trim = 1 (the households of workers outside the cut points dropped) or ls_wage_source = heckman. The observed <i>earnings</i> do shape the samples: a person with hours above 0 but no earnings in the income year is set to 0 hours (script 1), and the self-employed (self-employment income above wage income) are dropped in 4a-4d, see (2b).</p>"' _n
}
else {
    local ow_in = substr("`ow_in'", 3, .)
    file write `lssum' `"<p class=missing-note><b>The observed hourly wage enters the estimation in this run</b> (`ow_set'): `ow_in'. With ls_wage_source = 08, impmethod = 1 and ls_wage_trim = 0 it would be used only in diagnostics.</p>"' _n
}
capture use "$dir_reg_data/diag_11_ls_wage_caps_FI.dta", clear
if _rc != 0 {
    file write `lssum' `"<p class=missing-note>diag_11_ls_wage_caps_FI.dta not found in $dir_reg_data - run the new pipeline (script 1) to show the wage cut points.</p>"' _n
}
else if _N > 0 {
    local k_meth = method[1]
    local k_plo = string(pctile_low[1], "%9.0g")
    local k_phi = string(pctile_high[1], "%9.0g")
    local k_clo = string(cut_lo[1], "%9.2f")
    local k_chi = string(cut_hi[1], "%9.2f")
    if "`k_meth'" == "trim" {
        local k_what "Trimmed (ls_wage_trim = 1): a worker outside the cut points is dropped with the whole household - `=string(hh_dropped[1], "%12.0fc")' households, `=string(p_dropped[1], "%12.0fc")' persons."
        local k_lo_h "Below the low cut (dropped)"
        local k_hi_h "Above the high cut (dropped)"
    }
    else {
        local k_what "Winsorised (ls_wage_trim = 0): nobody is dropped; a wage at or below the low cut point is set to it, a wage at or above the high cut point is set to it - the observed wages are capped (and floored), so those workers share one wage at each end."
        local k_lo_h "At or below the low cut (set to it)"
        local k_hi_h "At or above the high cut (set to it)"
    }
    file write `lssum' `"<h3>Observed hourly wage: cut points</h3>"' _n
    file write `lssum' `"<p class=meta>Cut points = percentiles `k_plo' and `k_phi' of the observed hourly wage of all workers (lhw &gt; 0, women and men together, so the same cut applies to both): `k_clo' and `k_chi' EUR. `k_what' Settings: ls_wage_pctile_low / ls_wage_pctile_high / ls_wage_trim in 00A. Source: diag_11_ls_wage_caps_FI.dta.</p>"' _n
    file write `lssum' `"<table><colgroup><col style="width:90px"><col><col><col></colgroup>"' _n
    file write `lssum' `"<thead><tr><th>Sex</th><th class=r>Workers</th><th class=r>`k_lo_h' (`k_clo' EUR)</th><th class=r>`k_hi_h' (`k_chi' EUR)</th></tr></thead><tbody>"' _n
    foreach g in 0 1 {
        local k_sex = cond(`g' == 0, "Women", "Men")
        local k_nw = n_work_`g'[1]
        local k_nl = n_lo_`g'[1]
        local k_nh = n_hi_`g'[1]
        local k_pl = cond(`k_nw' > 0, string(100 * `k_nl' / `k_nw', "%4.1f"), "")
        local k_ph = cond(`k_nw' > 0, string(100 * `k_nh' / `k_nw', "%4.1f"), "")
        file write `lssum' `"<tr><td>`k_sex'</td><td class=r>`=string(`k_nw', "%12.0fc")'</td><td class=r>`=string(`k_nl', "%12.0fc")' <span class=pct>`k_pl'</span></td><td class=r>`=string(`k_nh', "%12.0fc")' <span class=pct>`k_ph'</span></td></tr>"' _n
    }
    file write `lssum' "</tbody></table>" _n
}
* low tail of the observed hourly wage before the cut points (user's
* question on which lowest wages the data imply and whether a floor is
* needed), compared with Statistics Finland's hourly earnings below
file write `lssum' `"<h3>Observed hourly wage: low tail</h3>"' _n
capture use "$dir_reg_data/diag_11_ls_wage_lowtail_FI.dta", clear
if _rc != 0 | _N == 0 {
    file write `lssum' `"<p class=missing-note>diag_11_ls_wage_lowtail_FI.dta not found in $dir_reg_data (or empty) - run script 1 of the new pipeline to show the low tail of the observed hourly wage.</p>"' _n
}
else {
    local lt_lims = lims[1]
    // FI adaptation (2026-12-04, tiinasav): 4.3 -> 4.348, 00A's weeks_per_month that script 1 now uses.
    file write `lssum' `"<p class=meta>Observed hourly wage = monthly earnings (EUROMOD yem + yse, annual / 12, scaled to a full year by the months worked) / (usual weekly hours lhw &times; 4.348) - an annual wage over annual hours. Before the cut points above, so the lowest wages are as in the data. Percentiles and shares weighted with dwt; N unweighted. Employees = employment income only (yem &gt; 0, yse = 0). EU-SILC incomes refer to the previous calendar year and the hours to the interview, so a part of the lowest wages may come from that mismatch rather than from low pay. Limits: ls_wage_lowtail_eur in 00A. Source: diag_11_ls_wage_lowtail_FI.dta.</p>"' _n
    local lt_head ""
    foreach l of local lt_lims {
        local lt_head "`lt_head'<th class=r>&lt; `l' EUR</th>"
    }
    file write `lssum' `"<table><thead><tr><th>Sex</th><th>Workers</th><th class=r>N</th><th class=r>p1</th><th class=r>p2</th><th class=r>p5</th><th class=r>p10</th>`lt_head'</tr></thead><tbody>"' _n
    sort dgn grp
    forvalues i = 1/`=_N' {
        local v_sex = cond(dgn[`i'] == 0, "Women", "Men")
        local v_grp = cond(grp[`i'] == "employee", "Employees", "All workers")
        local v_row "<tr><td>`v_sex'</td><td>`v_grp'</td><td class=r>`=string(n[`i'], "%12.0fc")'</td>"
        foreach st in p1 p2 p5 p10 {
            local v_row "`v_row'<td class=r>`=string(`st'[`i'], "%9.2f")'</td>"
        }
        foreach l of local lt_lims {
            capture confirm variable sh_lt`l'
            if _rc == 0 local v_row "`v_row'<td class=r>`=string(sh_lt`l'[`i'], "%5.1f")' %</td>"
            else local v_row "`v_row'<td class=r>&ndash;</td>"
        }
        file write `lssum' `"`v_row'</tr>"' _n
    }
    file write `lssum' "</tbody></table>" _n
}
clear
* Statistics Finland's hourly earnings for comparison (00A: ls_wage_ref_*,
* StatFin 15b4), scaled to the EUROMOD data's income year with the earnings
* level index ati_YYYY (StatFin 14uu) when both years are in 00A.
local rf_y "${ls_wage_ref_year}"
local rf_iy = substr("${policy_year}", 4, .)
if "`rf_y'" == "" | "${ls_wage_ref_p10_all}" == "" {
    file write `lssum' `"<p class=missing-note>Statistics Finland comparison not shown: ls_wage_ref_year / ls_wage_ref_p10_* not set in 00A.</p>"' _n
}
else {
    local rf_k ""
    if "${ati_`rf_y'}" != "" & "${ati_`rf_iy'}" != "" local rf_k = ${ati_`rf_iy'} / ${ati_`rf_y'}
    local rf_kh ""
    local rf_ktxt "Not scaled to the EUROMOD data's income year `rf_iy' (= the year of policy_year): ati_`rf_y' or ati_`rf_iy' is not set in 00A."
    if "`rf_k'" != "" {
        local rf_kh "<th class=r>p10, `rf_iy'</th><th class=r>Median, `rf_iy'</th>"
        local rf_ktxt `"Columns `rf_iy' (= the year of policy_year, the EUROMOD data's income year) scale them by the earnings level index (StatFin 14uu, `rf_iy' / `rf_y' = `=string(`rf_k', "%5.3f")'), assuming the 1st decile grew as fast as the average."'
    }
    * FI adaptation (2026-11-24, tiinasav): an external validation box
    * (CLAUDE.md "External validation colour")
    file write `lssum' `"<div class=extval><p class=meta><span class=extval-badge>External validation</span></p>"' _n
    file write `lssum' `"<p class=meta>For comparison: Statistics Finland's hourly earnings of employees, total earnings per paid hour, whole country, all sectors (StatFin 15b4, Palkkarakenne, `rf_y' - the only year the table has). `rf_ktxt' Palkkarakenne is employer data on paid hours, so its lowest wages are not affected by the income-year and hours mismatch of EU-SILC; compare its p10 with the employees' p10 above. Values: ls_wage_ref_* and ati_YYYY in 00A.</p>"' _n
    file write `lssum' `"<table><thead><tr><th>Sex</th><th class=r>p10, `rf_y'</th><th class=r>Median, `rf_y'</th>`rf_kh'</tr></thead><tbody>"' _n
    foreach s in women men all {
        local s_lab = cond("`s'" == "women", "Women", cond("`s'" == "men", "Men", "All"))
        local v_p10 = ${ls_wage_ref_p10_`s'}
        local v_med = ${ls_wage_ref_med_`s'}
        local v_row "<tr><td>`s_lab'</td><td class=r>`=string(`v_p10', "%9.2f")'</td><td class=r>`=string(`v_med', "%9.2f")'</td>"
        if "`rf_k'" != "" local v_row "`v_row'<td class=r>`=string(`v_p10' * `rf_k', "%9.2f")'</td><td class=r>`=string(`v_med' * `rf_k', "%9.2f")'</td>"
        file write `lssum' `"`v_row'</tr>"' _n
    }
    file write `lssum' "</tbody></table></div>" _n
}
* FI adaptation (2026-11-23, tiinasav): who has a very low observed hourly
* wage (user's question 2026-11-23: nobody in Finland is really paid 3 EUR
* an hour), from diag_11_ls_wage_lowtail_why_FI.dta
* (labour_supply/do-files_FI/diagnostics/ls_income_obs_hyp_FI.do, run by
* FI master-elast.do after 4d).
file write `lssum' `"<h4 id=lowwhy>Why are the lowest observed hourly wages so low?</h4>"' _n
capture use "$dir_reg_data/diag_11_ls_wage_lowtail_why_FI.dta", clear
if _rc != 0 | _N == 0 {
    file write `lssum' `"<p class=missing-note>diag_11_ls_wage_lowtail_why_FI.dta not found in $dir_reg_data - diagnostics/ls_income_obs_hyp_FI.do writes it (FI master-elast.do runs it after 4d).</p>"' _n
}
else {
    local wy_date = run_date[1]
    file write `lssum' `"<p class=meta>Employees of the labour supply sample with observed hours above 0, weighted by dwt. The observed hourly wage divides the <b>income year's</b> (2021) earnings by the <b>interview's</b> (2022) usual hours, so a low value need not be low pay. It is low when the earnings cover less of the year than the months in work suggest - <b>sickness allowance, parental allowance or child home care allowance, unemployment benefits (layoffs included) or a study grant</b> paid instead of wages for part of the year (Kela and the unemployment funds pay these, not the employer) - or when the interview's hours are longer than the income year's. Columns: shares with fewer than 12 months in work (liwmy), with each income-year benefit, with any of these, and with 35+ interview hours; then the low percentiles of the observed hourly wage. <b>Clean</b> = 12 months in work and none of these benefits: if its percentiles are near Statistics Finland's, the low tail comes from the timing, not from pay. Run `wy_date'. Source: diag_11_ls_wage_lowtail_why_FI.dta.</p>"' _n
    file write `lssum' `"<table class=idtest style="max-width:1300px"><thead><tr><th>Employees</th><th class=r>Persons</th><th class=r>&lt; 12 months in work</th><th class=r>Sickness allowance</th><th class=r>Parental / home care</th><th class=r>Unemployment benefit</th><th class=r>Study grant</th><th class=r>Any of these</th><th class=r>35+ h at interview</th><th class=r>p1</th><th class=r>p5</th><th class=r>p10</th></tr></thead><tbody>"' _n
    forvalues i = 1/`=_N' {
        local wy_s = subset[`i']
        local wy_l = cond("`wy_s'" == "all", "All", cond("`wy_s'" == "lt3", "below 3 EUR/h", cond("`wy_s'" == "lt5", "below 5 EUR/h", cond("`wy_s'" == "lt8", "below 8 EUR/h", "<b>Clean</b>: 12 months, none of these"))))
        local wy_row = "<tr><td>`wy_l'</td><td class=r>" + string(n[`i'], "%9.0fc") + "</td>"
        foreach v in sh_part sh_sick sh_fam sh_unemp sh_stud sh_any sh_ft {
            if missing(`v'[`i']) local wy_row "`wy_row'<td class=r>&ndash;</td>"
            else local wy_row = "`wy_row'<td class=r>" + string(100 * `v'[`i'], "%4.1f") + " %</td>"
        }
        foreach v in p1 p5 p10 {
            if missing(`v'[`i']) local wy_row "`wy_row'<td class=r>&ndash;</td>"
            else local wy_row = "`wy_row'<td class=r>" + string(`v'[`i'], "%9.2f") + "</td>"
        }
        file write `lssum' `"`wy_row'</tr>"' _n
    }
    file write `lssum' "</tbody></table>" _n
}
clear


/* ============================================================
   New pipeline: benefit and pension variables (script 1)
   ============================================================ */
* FI adaptation (2026-09-30, tiinasav): new section at the user's request -
* the EUROMOD input data's benefit and pension variables with their
* recipients in the labour supply sample, whether EUROMOD computes them or
* passes the input data's observed amount through, and their class in
* 00A's fi_ls_ben_b1/b2/b3, so the ones taken from the input data can be
* classified (diag_11_ls_benefits_FI.dta and
* diag_11_ls_benefit_sim_FI.dta, from script 1).
* FI adaptation (2026-09-30, tiinasav): wording "computed by EUROMOD" /
* "taken from the input data" instead of "simulated" / "not simulated"
* (user: both kinds are in EUROMOD's output, so "from EUROMOD" or
* "simulated" alone is ambiguous).
file write `lssum' "<h2 id=benefits>Step 2 &middot; New pipeline: benefit and pension variables (script 1)</h2>" _n
capture use "$dir_reg_data/diag_11_ls_benefits_FI.dta", clear
if _rc != 0 {
    file write `lssum' `"<p class=missing-note>diag_11_ls_benefits_FI.dta not found in $dir_reg_data - run the new pipeline's script 1 (FI master-elast.do) to populate this table.</p>"' _n
}
else if _N == 0 {
    file write `lssum' `"<p class=missing-note>diag_11_ls_benefits_FI.dta exists but has no rows - the input data has no b* or p* variables.</p>"' _n
}
else {
    local bn_date = run_date[1]
    local bn_dbg = debug_share[1]
    local bn_nls = n_ls[1]
    local bn_nw = n_ls_work[1]
    local bn_nn = `bn_nls' - `bn_nw'
    gen byte sim = .
    local bn_sys ""
    local bn_simnote "Source not known - diag_11_ls_benefit_sim_FI.dta (from EUROMOD's output) not found; script 1 writes it after its first EUROMOD run."
    tempfile bn_main
    quietly save `bn_main'
    local bn_outonly ""
    capture use "$dir_reg_data/diag_11_ls_benefit_sim_FI.dta", clear
    if _rc == 0 {
        if _N > 0 local bn_sys = em_system[1]
        gen str32 var = substr(simvar, 1, length(simvar) - 2)
        keep var
        gen byte sim_hit = 1
        tempfile bn_sim
        quietly save `bn_sim'
        use `bn_main', clear
        quietly merge 1:1 var using `bn_sim'
        * FI adaptation (2026-09-30, tiinasav): _s outputs with no input
        * variable of the same name are EUROMOD's own computed items
        quietly levelsof var if _merge == 2, local(bn_outonly) clean
        quietly drop if _merge == 2
        drop _merge
        quietly replace sim = (sim_hit == 1)
        drop sim_hit
        local bn_simnote "<b>Source</b>: <i>computed by EUROMOD</i> = EUROMOD's output of system `bn_sys' has the variable's _s counterpart (e.g. bsa00 and bsa00_s): EUROMOD computes the amount from its rules in every hours alternative; <i>taken from the input data</i> = no _s counterpart: EUROMOD passes the input data's observed amount through unchanged."
    }
    else {
        use `bn_main', clear
    }
    * FI adaptation (2026-09-30, tiinasav): months-of-receipt variables
    * (names ending in "my": inputs EUROMOD computes benefits from) and
    * aggregates (a variable whose name starts another, non-months
    * variable's name, e.g. bun for bunct bunmt bunnc bunot) are not
    * benefits to classify - marked here so they are not flagged amber
    gen byte is_my = (substr(var, -2, 2) == "my")
    gen byte is_agg = 0
    quietly levelsof var if is_my == 0, local(bn_allv) clean
    forvalues i = 1/`=_N' {
        if is_my[`i'] == 1 continue
        local b_v = var[`i']
        local b_l = length("`b_v'")
        foreach b_w of local bn_allv {
            if "`b_w'" != "`b_v'" & substr("`b_w'", 1, `b_l') == "`b_v'" {
                quietly replace is_agg = 1 in `i'
                continue, break
            }
        }
    }
    quietly levelsof var if n_all == 0, local(bn_zero) clean
    quietly drop if n_all == 0
    gsort sim -n_all
    local bn_dbgnote ""
    if `bn_dbg' < 1 local bn_dbgnote " <b>Debug run:</b> `=string(100 * `bn_dbg', "%9.0f")' % of the households."
    file write `lssum' `"<p class=meta>The EUROMOD input data's benefit (b*) and pension (p*) variables, with the persons in the labour supply sample (temp_not_flexible = 0: `=string(`bn_nls', "%12.0fc")' persons, `=string(`bn_nw', "%12.0fc")' working and `=string(`bn_nn', "%12.0fc")' not working) who receive a positive amount, and their mean monthly amount (EUR). `bn_simnote' A benefit taken from the input data keeps its observed amount in every hours alternative unless it is classified in 00A (PL's rules, script 1's benefit counterfactuals): <b>b1</b> = compatible with work and dependent on earnings or hours - set to 0 in every alternative; <b>b2</b> = not compatible with work and independent of earnings and hours - kept at the observed amount (checked); <b>b3</b> = not compatible with work and received in the observed state - the person is dropped from the estimation sample. The <b>In the run</b> column says what happens to the variable in the hours alternatives; months-of-receipt variables (ending in "my") and aggregates (e.g. bun = bunct + bunmt + bunnc + bunot) are not classified. <b>Amber</b> = taken from the input data, received by someone in the sample and not classified: its observed amount follows the person into every alternative - decide its class. The <b>Description</b> column gives the Finnish benefit or pension the variable holds in EUROMOD FI (names from 00A's classification notes; a dash = not described here, see EUROMOD's data requirement document for the dataset, DRD). Run `bn_date'.`bn_dbgnote' Source: diag_11_ls_benefits_FI.dta, diag_11_ls_benefit_sim_FI.dta.</p>"' _n
    file write `lssum' `"<table class=idtest style="max-width:1150px"><thead><tr><th>Variable</th><th>Description</th><th>Source</th><th>Class (00A)</th><th>In the run</th><th class=r>Recipients</th><th class=r>of them working</th><th class=r>of them not working</th><th class=r>Mean, all recipients</th><th class=r>Mean, working</th><th class=r>Mean, not working</th></tr></thead><tbody>"' _n
    * FI adaptation (2026-11-23, tiinasav): a description of each variable
    * (user request 2026-11-23), from the Finnish benefits 00A's
    * classification notes name; a variable not listed gets a dash.
    local bd_bfa "Family benefits (sum of the components)"
    local bd_bfaot "Other family benefits"
    local bd_bch "Child benefit (lapsilisä)"
    local bd_bma "Parental allowance (vanhempainpäiväraha)"
    local bd_bmamy "Months of the parental allowance"
    local bd_bcc "Child home care allowance (kotihoidon tuki)"
    local bd_bccmy "Months of the child home care allowance"
    local bd_bun "Unemployment benefits (sum of the components)"
    local bd_bunmy "Months of unemployment benefits"
    local bd_bunct "Earnings-related unemployment allowance (ansiopäiväraha)"
    local bd_bunctmy "Months of the earnings-related unemployment allowance"
    local bd_bunnc "Basic unemployment allowance (peruspäiväraha)"
    local bd_bunncmy "Months of the basic unemployment allowance"
    local bd_bunmt "Labour market subsidy (työmarkkinatuki)"
    local bd_bunmtmy "Months of the labour market subsidy"
    local bd_bunot "Other unemployment benefits"
    local bd_bho "Housing benefits (sum of the components)"
    local bd_bho00 "General housing allowance (yleinen asumistuki)"
    local bd_bho00my "Months of the general housing allowance"
    local bd_bhope "Housing allowance for pensioners (eläkkeensaajan asumistuki)"
    local bd_bhoot "Other housing benefits"
    local bd_bhl "Sickness benefits (sum of the components)"
    local bd_bhl00 "Sickness allowance (sairauspäiväraha)"
    local bd_bhlot "Other sickness benefits"
    local bd_bed "Education benefits (sum of the components)"
    local bd_bed00 "Study grant (opintoraha)"
    local bd_bedmy "Months of education benefits"
    local bd_bedot "Other education benefits, e.g. the adult education allowance (aikuiskoulutustuki)"
    local bd_bsa "Social assistance (sum of the components)"
    local bd_bsa00 "Basic social assistance (perustoimeentulotuki)"
    local bd_bsaot "Other social assistance: supplementary and preventive (täydentävä ja ehkäisevä toimeentulotuki)"
    local bd_pdi "Disability pensions (sum of the components)"
    local bd_pdi00 "Earnings-related disability pension and rehabilitation subsidy (työkyvyttömyyseläke, kuntoutustuki)"
    local bd_pdimy "Months of a disability pension"
    local bd_pdida "Disability allowance (vammaistuki)"
    local bd_pdica "Care allowance (hoitotuki)"
    local bd_pdiot "Other disability benefits"
    local bd_poa "Old-age pensions (sum of the components)"
    local bd_poa00 "Earnings-related old-age pension (työeläke)"
    local bd_poamy "Months of an old-age pension"
    local bd_poaca "Pensioner's care allowance (eläkettä saavan hoitotuki)"
    local bd_psu "Survivors' pension (perhe-eläke)"
    local bd_psumy "Months of a survivors' pension"
    forvalues i = 1/`=_N' {
        local b_v = var[`i']
        local b_d "&ndash;"
        if `"`bd_`b_v''"' != "" local b_d `"`bd_`b_v''"'
        local b_s "?"
        if sim[`i'] == 1 local b_s "computed by EUROMOD"
        if sim[`i'] == 0 local b_s "taken from the input data"
        local b_c = cls[`i']
        local b_cls "&ndash;"
        if "`b_c'" != "" local b_cls "`b_c'"
        local b_tr "<tr>"
        local b_run "?"
        * FI adaptation (2026-11-23, tiinasav): b3 first - a b3 variable
        * EUROMOD computes (bed00) has its recipients dropped all the same
        if "`b_c'" == "b3" local b_run "recipients dropped from the estimation sample (in a flexible couple, the couple)"
        else if sim[`i'] == 1 local b_run "computed by EUROMOD in every alternative"
        else if is_my[`i'] == 1 local b_run "months of receipt: input EUROMOD computes benefits from, kept at the observed value"
        else if is_agg[`i'] == 1 local b_run "aggregate of the components - not classified"
        else if "`b_c'" == "b1" local b_run "set to 0 in every alternative"
        else if "`b_c'" == "b2" local b_run "kept at the observed amount"
        else if "`b_c'" == "b3" local b_run "recipients dropped from the estimation sample"
        else if sim[`i'] == 0 {
            local b_run "<b>observed input amount kept in every alternative - not classified</b>"
            local b_tr "<tr class=warn>"
        }
        local b_na = n_all[`i']
        local b_nw = n_work[`i']
        local b_nn = n_nowork[`i']
        local b_pa = cond(`bn_nls' > 0, string(100 * `b_na' / `bn_nls', "%4.1f"), "")
        local b_pw = cond(`bn_nw' > 0, string(100 * `b_nw' / `bn_nw', "%4.1f"), "")
        local b_pn = cond(`bn_nn' > 0, string(100 * `b_nn' / `bn_nn', "%4.1f"), "")
        local b_ma "&ndash;"
        if !missing(mean_all[`i']) local b_ma = string(mean_all[`i'], "%12.0fc")
        local b_mw "&ndash;"
        if !missing(mean_work[`i']) local b_mw = string(mean_work[`i'], "%12.0fc")
        local b_mn "&ndash;"
        if !missing(mean_nowork[`i']) local b_mn = string(mean_nowork[`i'], "%12.0fc")
        file write `lssum' `"`b_tr'<td class=mono>`b_v'</td><td>`b_d'</td><td>`b_s'</td><td>`b_cls'</td><td>`b_run'</td><td class=r>`=string(`b_na', "%12.0fc")' <span class=pct>`b_pa'</span></td><td class=r>`=string(`b_nw', "%12.0fc")' <span class=pct>`b_pw'</span></td><td class=r>`=string(`b_nn', "%12.0fc")' <span class=pct>`b_pn'</span></td><td class=r>`b_ma'</td><td class=r>`b_mw'</td><td class=r>`b_mn'</td></tr>"' _n
    }
    file write `lssum' "</tbody></table>" _n
    local bn_outonly = trim("`bn_outonly'")
    if "`bn_outonly'" != "" file write `lssum' `"<p class=meta>EUROMOD also computes these, which have no input variable of the same name (recomputed in every alternative, as _s outputs): <span class=mono>`bn_outonly'</span>.</p>"' _n
    local bn_zero = trim("`bn_zero'")
    if "`bn_zero'" != "" file write `lssum' `"<p class=meta>No recipient in the labour supply sample (not shown): <span class=mono>`bn_zero'</span>.</p>"' _n
    local bn_cls "b1: ${fi_ls_ben_b1}; b2: ${fi_ls_ben_b2}; b3: ${fi_ls_ben_b3}"
    if "${fi_ls_ben_b1}${fi_ls_ben_b2}${fi_ls_ben_b3}" == "" local bn_cls "all three lists are empty, so no benefit is classified yet"
    file write `lssum' `"<p class=meta>Current 00A lists: `bn_cls'. Grey = share of the column's group (%).</p>"' _n
}
clear


* FI adaptation (2026-09-17, tiinasav): generic per-sheet section - all 7
* reg_labourSupplyUtility sheets share the identical
* REGRESSOR|COEFFICIENT|<VCV columns> layout (the standard reg_*.xlsx
* export, same as reg_wages.xlsx), so one program handles every sheet.
* FI adaptation (2026-09-30, tiinasav): wb = the workbook to read
* (labour_supply/reg_labourSupplyUtility.xlsx). Written for the old
* 11_reg_labour_supply_FI.do's file, which used its own name for the 40+
* hours term and was matched to PL's by an alias; the labour supply
* pipeline uses PL's names, so the alias went with the old script
* (removed 2026-09-30). The bar chart's file name ends in ${country}: the
* caller's local cc is not visible inside a program.
capture program drop write_ls_sheet_section
program define write_ls_sheet_section
    args fh sheetname title wb

    local wbshort = substr(`"`wb'"', strrpos(`"`wb'"', "/") + 1, .)
    local runhint "the labour supply pipeline's 4a-4d (FI master-elast.do)"

    file write `fh' `"<h3 id=sh_`sheetname'>`title' (sheet "`sheetname'")</h3>"' _n

    capture import excel `"`wb'"', sheet("`sheetname'") clear
    local ls_import_rc = _rc
    if `ls_import_rc' != 0 {
        file write `fh' `"<p class=missing-note>Sheet "`sheetname'" not found in `wbshort' - run `runhint' first to populate it.</p>"' _n
        exit
    }

    quietly ds
    local allvars `r(varlist)'
    local numvars ""
    foreach v of local allvars {
        if "`v'" != "A" local numvars "`numvars' `v'"
    }
    quietly destring `numvars', replace force

    file write `fh' `"<table><colgroup><col class=wide><col class=narrow><col class=narrow><col class=narrow></colgroup>"' _n
    file write `fh' `"<thead><tr><th>Explanatory variable</th><th class=r>Coef. (b)</th><th class=r>SE</th><th class=r>z</th></tr></thead><tbody>"' _n
    forvalues i = 2/`=_N' {
        local v_reg = A[`i']
        local v_reg = subinstr("`v_reg'", "&", "&amp;", .)
        local v_reg = subinstr("`v_reg'", "<", "&lt;", .)
        local v_reg = subinstr("`v_reg'", ">", "&gt;", .)

        local b_val = B[`i']
        local v_b = "—"
        if !missing(`b_val') local v_b = string(`b_val', "%9.4f")

        * own-variance column = i+1 (row i's covariance block starts at
        * column C for regressor 1, so regressor (i-1)'s own variance sits
        * (i-1) columns right of C, i.e. column (i-1)+2 = i+1 - same layout
        * as reg_wages.xlsx, see 08B_reg_wages_summary_FI.do's own note).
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

        file write `fh' `"<tr`v_rowcls'><td class=mono>`v_reg'</td><td class=r>`v_b'</td><td class=r>`v_se'</td><td class=r>`v_z'</td></tr>"' _n
    }
    file write `fh' "</tbody></table>" _n

    * --- coefficient bar chart ---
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
        local hb_lblsize = cond(`hb_n' > 20, "tiny", "vsmall")
        local hb_gh = min(30, max(3.8, `hb_n' * 0.45 + 0.3))
        graph hbar bar_possig bar_negsig bar_ns, over(hbar_lbl, sort(order) label(labsize(`hb_lblsize'))) scale(1.5) ///
            bar(1, color("219 234 254") lcolor("42 120 214")) ///
            bar(2, color("254 226 226") lcolor("220 38 38")) ///
            bar(3, color("229 231 235") lcolor("156 163 175")) ///
            legend(order(1 "Significant, positive" 2 "Significant, negative" 3 "Not significant (|z|<=1.96)") position(6) size(vsmall)) ///
            ytitle("Coefficient (b)") ///
            title("`sheetname' : coefficient estimates", color("29 78 216") size(medium)) ///
            graphregion(color(white)) plotregion(margin(zero)) ///
            ysize(`hb_gh') xsize(10)
        local hb_file "graphs/ls_`sheetname'_effects_${country}.png"
        capture graph export "$dir_reg_out/`hb_file'", width(2200) replace
        if _rc == 0 {
            file write `fh' `"<figure><img src="`hb_file'" alt="`sheetname' coefficient estimates"><figcaption>Coefficient estimates, `sheetname' (source: `hb_file')</figcaption></figure>"' _n
        }
    }
    restore

    * --- FI-vs-PL z-value comparison chart ---
    * FI adaptation (2026-09-17, tiinasav): automatic name matching, same
    * mechanism as every other 0XB report's own comparison chart (see
    * CLAUDE.md's "Regression Summary Report Design System") - exact string
    * equality via merge, no hand-typed pair list. No alias is needed:
    * the labour supply pipeline writes PL's own regressor names (the old
    * 11_reg_labour_supply_FI.do's {Male,Female}HoursAbove40 needed one).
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

    * FI adaptation (2026-09-21, tiinasav): a duplicate REGRESSOR name
    * would stop the merge below with r(459) ("variable name does not
    * uniquely identify observations"); the old 11_reg_labour_supply_FI.do
    * once wrote such duplicates. Kept as a backstop: a duplicate name
    * skips this sheet's comparison chart with a clearly named culprit.
    quietly duplicates tag name, gen(czw_dup_fi)
    quietly summarize czw_dup_fi
    local czw_hasdup_fi = (r(max) > 0)
    if `czw_hasdup_fi' {
        quietly levelsof name if czw_dup_fi > 0, local(czw_dupnames_fi) clean
        display as error "write_ls_sheet_section(`sheetname'): duplicate regressor name(s) on this sheet's own reg_labourSupplyUtility.xlsx data after cleanup - `czw_dupnames_fi'. Skipping the FI-vs-PL comparison chart for this sheet - see this line's own note in 11B_reg_labour_supply_summary_FI.do for the likely cause (an omitted/collinear casevar-interaction term)."
        file write `fh' `"<p class=missing-note>FI-vs-PL comparison chart skipped for this sheet: reg_labourSupplyUtility.xlsx's own "`sheetname'" sheet has duplicate regressor name(s) after cleanup (`czw_dupnames_fi') - see the Stata log for detail.</p>"' _n
    }
    drop czw_dup_fi
    tempfile czw_fi_data
    quietly save `czw_fi_data'

    if `czw_hasdup_fi' {
        use `czw_fi_data', clear
        gen double z_pl = .
        gen byte _merge = 1
    }
    else {
        capture import excel "$dir_scripts/../../../input/PL/reg_labourSupplyUtility.xlsx", ///
            sheet("`sheetname'") clear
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
    }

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

        file write `fh' `"<figure><svg viewBox="0 0 `czw_w' `czw_h'" style="max-width:420px" font-family="system-ui,-apple-system,Segoe UI,sans-serif">"' _n
        file write `fh' `"<style>.czw-ax{stroke:#c3c2b7;stroke-width:1}.czw-sig{stroke:#c3c2b7;stroke-width:1;stroke-dasharray:2 3}.czw-ref{stroke:#989691;stroke-width:1.5;stroke-dasharray:5 4}.czw-tick{fill:#898781;font-size:9px}.czw-lab{fill:#52514e;font-size:10.5px}.czw-pt-pos{fill:#2a78d6;stroke:#ffffff;stroke-width:1.5;cursor:pointer}.czw-pt-neg{fill:#dc2626;stroke:#ffffff;stroke-width:1.5;cursor:pointer}.czw-pt-ns{fill:#9ca3af;stroke:#ffffff;stroke-width:1.5;cursor:pointer}.czw-title{fill:#1d4ed8;font-size:12px;font-weight:600}</style>"' _n
        file write `fh' `"<text class="czw-title" x="`czw_ml'" y="12" text-anchor="start">`sheetname': FI vs. PL z-values</text>"' _n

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
            file write `fh' `"<line class="`czw_cls'" x1="`czw_px'" y1="`czw_y1'" x2="`czw_px'" y2="`czw_y2'"/>"' _n
            file write `fh' `"<line class="`czw_cls'" x1="`czw_x1'" y1="`czw_py'" x2="`czw_x2'" y2="`czw_py'"/>"' _n
        }

        local czw_d_x1 = string(`czw_ml', "%9.1f")
        local czw_d_y1 = string(`czw_mt' + `czw_ph', "%9.1f")
        local czw_d_x2 = string(`czw_ml' + `czw_pw', "%9.1f")
        local czw_d_y2 = string(`czw_mt', "%9.1f")
        file write `fh' `"<line class="czw-ref" x1="`czw_d_x1'" y1="`czw_d_y1'" x2="`czw_d_x2'" y2="`czw_d_y2'"/>"' _n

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
                file write `fh' `"<line class="czw-ax" x1="`czw_pxs'" y1="`czw_ty1'" x2="`czw_pxs'" y2="`czw_ty2'"/>"' _n
                file write `fh' `"<text class="czw-tick" x="`czw_pxs'" y="`czw_tyl'" text-anchor="middle">`czw_lblnum'</text>"' _n

                local czw_pys = string(`czw_py', "%9.1f")
                local czw_tx1 = string(`czw_ml' - 3, "%9.1f")
                local czw_tx2 = string(`czw_ml', "%9.1f")
                local czw_txl = string(`czw_ml' - 6, "%9.1f")
                local czw_pysl = string(`czw_py' + 3, "%9.1f")
                file write `fh' `"<line class="czw-ax" x1="`czw_tx1'" y1="`czw_pys'" x2="`czw_tx2'" y2="`czw_pys'"/>"' _n
                file write `fh' `"<text class="czw-tick" x="`czw_txl'" y="`czw_pysl'" text-anchor="end">`czw_lblnum'</text>"' _n
            }
        }

        local czw_xt_x = string(`czw_ml' + `czw_pw'/2, "%9.1f")
        local czw_xt_y = string(`czw_h' - 4, "%9.1f")
        file write `fh' `"<text class="czw-lab" x="`czw_xt_x'" y="`czw_xt_y'" text-anchor="middle">PL z-value</text>"' _n
        local czw_yt_y = string(`czw_mt' + `czw_ph'/2, "%9.1f")
        file write `fh' `"<text class="czw-lab" x="10" y="`czw_yt_y'" text-anchor="middle" transform="rotate(-90 10 `czw_yt_y')">FI z-value</text>"' _n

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

            file write `fh' `"<circle class="`czw_ptcls'" cx="`czw_px'" cy="`czw_py'" r="5"><title>`czw_lbl_v': FI z=`czw_zfi_s', PL z=`czw_zpl_s'</title></circle>"' _n
        }

        file write `fh' "</svg>" _n

        local czw_fi_disp = subinstr(trim("`czw_unmatched_fi'"), "&", "&amp;", .)
        local czw_fi_disp = subinstr("`czw_fi_disp'", "<", "&lt;", .)
        local czw_fi_disp = subinstr("`czw_fi_disp'", ">", "&gt;", .)
        if `"`czw_fi_disp'"' == "" local czw_fi_disp "(none)"
        local czw_pl_disp = subinstr(trim("`czw_unmatched_pl'"), "&", "&amp;", .)
        local czw_pl_disp = subinstr("`czw_pl_disp'", "<", "&lt;", .)
        local czw_pl_disp = subinstr("`czw_pl_disp'", ">", "&gt;", .)
        if `"`czw_pl_disp'"' == "" local czw_pl_disp "(none)"
        local czw_cap "Hover a point for its own variable name and exact z-values. Point color reflects FI's own coefficient: blue = significant (|z|&gt;1.96) positive, red = significant negative, grey = not significant. Dashed line = 1:1 (y=x); dotted lines = 0 and the +/-1.96 significance boundary on each axis. Source: `wbshort' vs. input/PL/reg_labourSupplyUtility.xlsx, regressors matched by exact name (both use the names Java reads). Not included in the comparison - FI only: `czw_fi_disp'; PL only: `czw_pl_disp'."
        file write `fh' `"<figcaption>`czw_cap'</figcaption></figure>"' _n
    }
end

/* ============================================================
   New pipeline (labour_supply/do-files_FI): the labour supply
   utility models 4a-4d - model checks, income by
   hours alternative, coefficients
   ============================================================ */
* FI adaptation (2026-09-30, tiinasav): new section at the user's request:
* the new pipeline's result file and its checks belong in this report, not
* only in the Stata log. Four parts, each degrading to a "not found" note
* until its input exists:
* (1) whether reg_labourSupplyUtility.xlsx has the layout Java reads -
*     removed 2026-10-12 at the user's request, with its program
*     fi_ls_javacheck; the other parts keep their numbers, which the
*     pipeline's scripts and the slides refer to;
* (2) the checks 4a-4d write to summary_table.xlsx, sheet LS_final: hours
*     elasticities, shares with a negative marginal utility of income and
*     of leisure, log likelihood, observed and predicted mean hours;
* (3) household disposable income by hours alternative in the estimation
*     samples (the files 2a, 2b and adult children 2 save in local_data) -
*     the variation the income coefficients are estimated from
*     (fi_ls_incalt, fi_ls_incalt_cpl below), and the single households
*     by number of children (fi_ls_incalt_ch, 2026-10-12);
* (3b) 4a's model in four variants and PL's deployed coefficients -
*     removed 2026-10-12 at the user's request (no longer informative);
*     arkisto/do-files_FI/diagnostics/4a_diag_income_coefficients_FI.do, which writes
*     diag_11_ls_4a_variants_FI.dta, is no longer run by the master either
*     (run by hand if needed);
* (3c) persons whose household income does not rise with hours, and where
*     the gain is lost (diag_11_ls_flat_income_FI.dta,
*     diagnostics/ls_flat_income_diag_FI.do);
* (3d) box plots of income by hours alternative, worker type and income
*     type (graphs from diagnostics/ls_income_by_alt_box_FI.do);
* (3e) box plots of the wage of the hours alternatives and the observed
*     wage by chosen hours (graphs from diagnostics/ls_wage_by_hours_box_FI.do);
* (3f) the marginal utility of income, and since 2026-10-12 of leisure, at
*     income percentiles 5-96 by hours level (graphs from
*     diagnostics/ls_mu_by_income_FI.do);
* (3g) the wage of the hours alternatives from 08_reg_wages_FI.do: coverage
*     and percentiles (diag_11_ls_wage_source_FI.dta, add_wage08_FI.do);
* (4) the seven sheets' coefficient tables, bar charts and FI-vs-PL
*     comparison charts (write_ls_sheet_section above).
local ls_new_wb "$dir_reg_out/labour_supply/reg_labourSupplyUtility.xlsx"
local ls_new_st "$dir_reg_out/labour_supply/summary_table.xlsx"
local ls_ld "$dir_reg_data/labour_supply"
local ls_imp "${impmethod}"
if "`ls_imp'" == "" local ls_imp "1"

capture program drop fi_ls_estkeep
program define fi_ls_estkeep
    * FI adaptation (2026-11-23, tiinasav): keeps the cases of a 4a-4d
    * estimation sample (user request 2026-11-23: the income tables and
    * graphs of (3) show the estimation sample, after 4a-4d's drops). est =
    * the ids 4a-4d save (ls_estsample_<script>.dta in local_data); without
    * the file or the id the data is left as it is.
    args est
    if `"`est'"' == "" exit
    capture confirm file `"`est'"'
    if _rc != 0 exit
    capture confirm variable temp_idorigperson2
    if _rc != 0 exit
    tempvar m
    quietly merge m:1 temp_idorigperson2 using `"`est'"', keep(master match) generate(`m')
    quietly keep if `m' == 3
    drop `m'
end

capture program drop fi_ls_incalt
program define fi_ls_incalt
    * Table rows (women, men) for one singles-type estimation sample: mean
    * household disposable income hhcon (EUR per month, from EUROMOD) of
    * each hours alternative, the alternatives ordered by hours within each
    * case; below it in grey the share of cases whose income there is not
    * above their income at zero hours. lab0 / lab1 = the row labels of the
    * women's and men's utility model (L1-L7).
    args fh file lab0 lab1 est
    capture use `"`file'"', clear
    if _rc != 0 {
        file write `fh' `"<tr><td>`lab0', `lab1'</td><td colspan=5><span class=missing-note>`file' not found</span></td></tr>"' _n
        exit
    }
    capture confirm variable sim_flag
    if _rc == 0 quietly keep if sim_flag == 0
    fi_ls_estkeep `"`est'"'
    capture confirm variable temp_idorigperson2 dgn lhw hhcon
    if _rc != 0 {
        file write `fh' `"<tr><td>`lab0', `lab1'</td><td colspan=5><span class=missing-note>temp_idorigperson2, dgn, lhw or hhcon missing</span></td></tr>"' _n
        exit
    }
    keep temp_idorigperson2 dgn lhw hhcon
    sort temp_idorigperson2 lhw
    by temp_idorigperson2: gen int fi_alt = _n
    by temp_idorigperson2: gen double fi_inc0 = hhcon[1]
    gen byte fi_nogain = (hhcon <= fi_inc0) if fi_alt > 1
    foreach g in 0 1 {
        quietly count if dgn == `g' & fi_alt == 1
        local ncase = r(N)
        if `ncase' == 0 continue
        local row `"<tr><td>`lab`g''</td><td class=r>`=string(`ncase', "%12.0fc")'</td>"'
        forvalues a = 1/4 {
            quietly summarize hhcon if dgn == `g' & fi_alt == `a', meanonly
            if r(N) == 0 {
                local row `"`row'<td class=r>&ndash;</td>"'
                continue
            }
            local cell = string(r(mean), "%12.0fc") + " &euro;"
            if `a' > 1 {
                quietly summarize fi_nogain if dgn == `g' & fi_alt == `a', meanonly
                local cell = "`cell'" + "<br><span class=pct>no gain: " + string(100 * r(mean), "%4.1f") + " %</span>"
            }
            local row `"`row'<td class=r>`cell'</td>"'
        }
        file write `fh' `"`row'</tr>"' _n
    }
end

capture program drop fi_ls_incalt_ch
program define fi_ls_incalt_ch
    * FI adaptation (2026-10-12, tiinasav): no PL counterpart. The same
    * cells as fi_ls_incalt (mean household disposable income hhcon by hours
    * alternative, and in grey the share with no gain over zero hours) for
    * one singles-type sample, rows = sex x number of the household's
    * children aged 0-17 (temp_n_ch: 0, 1, 2, 3 or more). User request: to
    * check whether children, and the benefits paid for them, explain why
    * single women's household income is above single men's.
    args fh file lab0 lab1 est
    capture use `"`file'"', clear
    if _rc != 0 {
        file write `fh' `"<p class=missing-note>`file' not found - table by number of children skipped.</p>"' _n
        exit
    }
    capture confirm variable sim_flag
    if _rc == 0 quietly keep if sim_flag == 0
    fi_ls_estkeep `"`est'"'
    capture confirm variable temp_idorigperson2 dgn lhw hhcon temp_n_ch
    if _rc != 0 {
        file write `fh' `"<p class=missing-note>temp_idorigperson2, dgn, lhw, hhcon or temp_n_ch missing in `file' - table by number of children skipped.</p>"' _n
        exit
    }
    keep temp_idorigperson2 dgn lhw hhcon temp_n_ch
    sort temp_idorigperson2 lhw
    by temp_idorigperson2: gen int fi_alt = _n
    by temp_idorigperson2: gen double fi_inc0 = hhcon[1]
    * min() ignores a missing argument, hence the explicit check
    by temp_idorigperson2: gen byte fi_nch = cond(missing(temp_n_ch[1]), ., min(temp_n_ch[1], 3))
    gen byte fi_nogain = (hhcon <= fi_inc0) if fi_alt > 1
    local h1 "Alternative 2"
    local h2 "Alternative 3"
    local h3 "Alternative 4"
    forvalues k = 1/3 {
        if "${lhw_rep_`k'_0}" != "" local h`k' "${lhw_rep_`k'_0} hours"
    }
    file write `fh' `"<table class=idtest style="max-width:1100px"><thead><tr><th>Utility model</th><th>Children aged 0-17</th><th class=r>Persons</th><th class=r>0 hours</th><th class=r>`h1'</th><th class=r>`h2'</th><th class=r>`h3'</th></tr></thead><tbody>"' _n
    foreach g in 0 1 {
        quietly count if dgn == `g' & fi_alt == 1
        local ntot = r(N)
        if `ntot' == 0 continue
        forvalues c = 0/3 {
            quietly count if dgn == `g' & fi_alt == 1 & fi_nch == `c'
            local ncase = r(N)
            local clab "`c'"
            if `c' == 3 local clab "3 or more"
            local tr "<tr>"
            if `c' == 0 local tr "<tr class=catstart>"
            local row `"`tr'<td>`lab`g''</td><td>`clab'</td><td class=r>`=string(`ncase', "%12.0fc")' <span class=pct>`=string(100 * `ncase' / `ntot', "%4.1f")' %</span></td>"'
            forvalues a = 1/4 {
                * FI adaptation (2026-10-12, tiinasav): the median below the
                * mean (user request) - a few very large incomes can lift
                * the mean of a small group
                quietly summarize hhcon if dgn == `g' & fi_nch == `c' & fi_alt == `a', detail
                if r(N) == 0 {
                    local row `"`row'<td class=r>&ndash;</td>"'
                    continue
                }
                local cell = string(r(mean), "%12.0fc") + " &euro;<br><span class=pct>median: " + string(r(p50), "%12.0fc") + " &euro;</span>"
                if `a' > 1 {
                    quietly summarize fi_nogain if dgn == `g' & fi_nch == `c' & fi_alt == `a', meanonly
                    local cell = "`cell'" + "<br><span class=pct>no gain: " + string(100 * r(mean), "%4.1f") + " %</span>"
                }
                local row `"`row'<td class=r>`cell'</td>"'
            }
            file write `fh' `"`row'</tr>"' _n
        }
    }
    file write `fh' "</tbody></table>" _n
    quietly count if fi_alt == 1 & missing(fi_nch)
    if r(N) > 0 file write `fh' `"<p class=missing-note>`=string(r(N), "%12.0fc")' persons with temp_n_ch missing are left out of this table.</p>"' _n
end

* FI adaptation (2026-11-23, tiinasav): fi_ls_inc_stack (stacked bars of
* the L1 / L2 income types by number of children, 2026-10-12) removed at
* the user's request: it repeated the data of fi_ls_inc_dist below.

capture program drop fi_ls_inc_dist
program define fi_ls_inc_dist
    * FI adaptation (2026-10-13, tiinasav): no PL counterpart. Distribution
    * of each income type of fi_ls_inc_stack (same definitions and colours)
    * in one singles-type estimation sample at the chosen alternative,
    * women and men: a table of percentiles among the persons with an
    * amount above zero, and the same as a chart on a log scale. User
    * request: the typical values of each income type, before a limit for
    * very large other market incomes is chosen. Unweighted, like the
    * estimation.
    args fh file lab0 lab1 gfile est
    capture use `"`file'"', clear
    if _rc != 0 {
        file write `fh' `"<p class=missing-note>`file' not found - income type distributions skipped.</p>"' _n
        exit
    }
    capture confirm variable sim_flag
    if _rc == 0 quietly keep if sim_flag == 0
    * FI adaptation (2026-11-23, tiinasav): before and after 4a-4d's drops
    * side by side (user request 2026-11-23): fi_in marks the cases of the
    * estimation sample (est, the ids 4a-4d save); without the file only
    * the sample file is shown
    gen byte fi_in = .
    local has_est 0
    if `"`est'"' != "" {
        capture confirm file `"`est'"'
        if _rc == 0 {
            capture confirm variable temp_idorigperson2
            if _rc == 0 {
                tempvar m
                quietly merge m:1 temp_idorigperson2 using `"`est'"', keep(master match) generate(`m')
                quietly replace fi_in = (`m' == 3)
                drop `m'
                local has_est 1
            }
        }
    }
    capture confirm variable dgn hhcon temp_choicehh ils_earns ils_ben ils_dispy
    if _rc != 0 {
        file write `fh' `"<p class=missing-note>dgn, hhcon, temp_choicehh, ils_earns, ils_ben or ils_dispy missing in `file' - income type distributions skipped.</p>"' _n
        exit
    }
    quietly keep if temp_choicehh == 1
    * v1-v5 in fi_ls_inc_stack's order: earnings, other market income,
    * benefits, other household members, taxes and contributions
    gen double v1 = ils_earns
    gen double v3 = ils_ben
    gen double v4 = hhcon - ils_dispy
    local fi_how "ils_origy"
    capture confirm variable ils_origy
    if _rc == 0 {
        gen double v2 = ils_origy - ils_earns
        gen double v5 = ils_origy + ils_ben - ils_dispy
    }
    else {
        capture confirm variable ils_tax ils_sicee
        if _rc != 0 {
            file write `fh' `"<p class=missing-note>Neither ils_origy nor ils_tax and ils_sicee in `file' - income type distributions skipped.</p>"' _n
            exit
        }
        local fi_how "ils_tax + ils_sicee"
        gen double v5 = ils_tax + ils_sicee
        gen double v2 = ils_dispy + v5 - ils_earns - ils_ben
    }
    keep dgn fi_in v1 v2 v3 v4 v5
    gen long fi_pid = _n
    * smp 0 = the sample file (before 4a-4d's drops), 1 = the estimation sample
    if `has_est' {
        quietly expand 2
        bysort fi_pid: gen byte smp = _n - 1
        quietly drop if smp == 1 & fi_in != 1
    }
    else gen byte smp = 0
    drop fi_in
    quietly reshape long v, i(fi_pid smp) j(type)
    gen double vpos = v if v > 0 & !missing(v)
    gen byte vneg = (v < 0)
    gen byte one = 1
    collapse (sum) ntot = one (count) npos = vpos (sum) nneg = vneg (p5) p5 = vpos (p10) p10 = vpos (p25) p25 = vpos (p50) p50 = vpos (p75) p75 = vpos (p90) p90 = vpos (p95) p95 = vpos (p99) p99 = vpos (max) mx = vpos, by(dgn smp type)
    local t1 "Earnings"
    local t2 "Other market income"
    local t3 "Benefits"
    local t4 "Other household members"
    local t5 "Taxes and contributions"
    local h1 "#2a78d6"
    local h2 "#d9822b"
    local h3 "#1a8a73"
    local h4 "#9ca3af"
    local h5 "#dc2626"
    local r1 "42 120 214"
    local r2 "217 130 43"
    local r3 "26 138 115"
    local r4 "156 163 175"
    local r5 "220 38 38"
    * table
    file write `fh' `"<table class=idtest style="max-width:1300px"><thead><tr><th>Group</th><th>Income type</th><th>Sample</th><th class=r>Above zero</th><th class=r>p10</th><th class=r>p25</th><th class=r>Median</th><th class=r>p75</th><th class=r>p90</th><th class=r>p95</th><th class=r>p99</th><th class=r>Max</th><th class=r>Below zero</th></tr></thead><tbody>"' _n
    sort dgn type smp
    forvalues i = 1/`=_N' {
        local t = type[`i']
        local gl = cond(dgn[`i'] == 0, "`lab0'", "`lab1'")
        if `t' != 1 | smp[`i'] != 0 local gl ""
        local tl "<span class=sw style=background:`h`t''></span>`t`t''"
        if smp[`i'] != 0 local tl ""
        local sl = cond(smp[`i'] == 0, "before", "<b>after</b>")
        local row = "<tr><td>`gl'</td><td>`tl'</td><td>`sl'</td><td class=r>" + string(npos[`i'], "%9.0fc") + " <span class=pct>(" + string(100 * npos[`i'] / max(ntot[`i'], 1), "%4.1f") + " %)</span></td>"
        foreach st in p10 p25 p50 p75 p90 p95 p99 mx {
            if missing(`st'[`i']) local row "`row'<td class=r>&ndash;</td>"
            else local row = "`row'<td class=r>" + string(`st'[`i'], "%12.0fc") + "</td>"
        }
        local row = "`row'<td class=r>" + cond(nneg[`i'] > 0, string(nneg[`i'], "%9.0fc"), "&ndash;") + "</td></tr>"
        file write `fh' `"`row'"' _n
    }
    file write `fh' "</tbody></table>" _n
    * chart: box p25-p75, line p5-p95, white tick = median, circle = p99,
    * cross = max with its value; values under 1 EUR drawn at 1 (log axis)
    gen str20 mxl = cond(missing(mx), "", string(mx, "%12.0fc"))
    foreach st in p5 p25 p50 p75 p95 p99 mx {
        quietly replace `st' = max(`st', 1) if !missing(`st')
    }
    gen double y = 6 - type
    label define fi_d_sex 0 "`lab0'" 1 "`lab1'", replace
    label values dgn fi_d_sex
    label define fi_d_smp 0 "before 4a-4d's drops (sample file)" 1 "after: estimation sample", replace
    label values smp fi_d_smp
    local byv "dgn"
    local byc 1
    local bxs 12
    if `has_est' {
        local byv "dgn smp"
        local byc 2
        local bxs 18
    }
    local pl ""
    forvalues t = 1/5 {
        local pl `"`pl' (rspike p5 p95 y if type == `t', horizontal lcolor("`r`t''") lwidth(medthick))"'
        local pl `"`pl' (rbar p25 p75 y if type == `t', horizontal barwidth(0.55) fcolor("`r`t''") lcolor("`r`t''"))"'
        local pl `"`pl' (scatter y p99 if type == `t', msymbol(Oh) mcolor("`r`t''") msize(medium))"'
        local pl `"`pl' (scatter y mx if type == `t', msymbol(X) mcolor("`r`t''") msize(medlarge) mlabel(mxl) mlabposition(3) mlabcolor(gs5) mlabsize(vsmall))"'
    }
    local pl `"`pl' (scatter y p50, msymbol(pipe) mcolor(white) msize(large))"'
    capture noisily twoway `pl', ///
        xscale(log range(1 1000000)) ///
        xlabel(1 "1" 10 "10" 100 "100" 1000 "1,000" 10000 "10,000" 100000 "100,000" 1000000 "1,000,000", labsize(small) grid glcolor(gs14)) ///
        ylabel(5 "`t1'" 4 "`t2'" 3 "`t3'" 2 "`t4'" 1 "`t5'", angle(0) noticks nogrid labsize(small)) yscale(range(0.4 5.6)) ///
        xtitle("EUR per month, log scale (persons with an amount above zero)") ytitle("") ///
        by(`byv', cols(`byc') note("") legend(off) title("Income types at the chosen alternative: distribution", size(medium)) graphregion(color(white))) ///
        subtitle(, size(medsmall) fcolor(gs14) lcolor(gs14)) xsize(`bxs') ysize(9) name(fi_inc_dist, replace)
    local ok = (_rc == 0)
    if `ok' {
        capture graph export "$dir_reg_out/`gfile'", width(2200) replace
        if _rc != 0 {
            shell rm "$dir_reg_out/`gfile'"
            capture graph export "$dir_reg_out/`gfile'", width(2200) replace
        }
        local ok = (_rc == 0)
    }
    local bnote " Left: the sample file, before 4a-4d's drops; right: the estimation sample, after them."
    if !`has_est' local bnote " The sample file only: the estimation sample's ids (ls_estsample file of 4a-4d) were not found."
    if `ok' file write `fh' `"<figure style="display:block;max-width:1600px"><img src="`gfile'" alt="Income types: distribution, `lab0' and `lab1'"><figcaption>`lab0' and `lab1': distribution of each income type at the chosen alternative.`bnote' (`gfile'; taxes and contributions from `fi_how')</figcaption></figure>"' _n
    else file write `fh' `"<p class=missing-note>The income type distribution chart could not be drawn or exported to $dir_reg_out/`gfile' - see the Stata log.</p>"' _n
end

capture program drop fi_ls_incalt_cpl
program define fi_ls_incalt_cpl
    * Couples' estimation sample: mean household disposable income hhcon
    * (EUR per month) of each of the 4 x 4 joint alternatives, rows = the
    * man's hours (lhw), columns = the woman's (sp_lhw); in grey the share
    * of couples whose income there is not above their income when both
    * work zero hours.
    args fh file est
    capture use `"`file'"', clear
    if _rc != 0 {
        file write `fh' `"<p class=missing-note>`file' not found.</p>"' _n
        exit
    }
    capture confirm variable sim_flag
    if _rc == 0 quietly keep if sim_flag == 0
    fi_ls_estkeep `"`est'"'
    capture confirm variable temp_idorigperson2 lhw sp_lhw hhcon
    if _rc != 0 {
        file write `fh' `"<p class=missing-note>temp_idorigperson2, lhw, sp_lhw or hhcon missing in the couples' sample.</p>"' _n
        exit
    }
    keep temp_idorigperson2 lhw sp_lhw hhcon
    egen int fi_am = group(lhw)
    egen int fi_af = group(sp_lhw)
    quietly summarize fi_am, meanonly
    local nm = r(max)
    quietly summarize fi_af, meanonly
    local nf = r(max)
    if `nm' > 6 | `nf' > 6 {
        file write `fh' `"<p class=missing-note>The couples' sample has `nm' distinct hours values for men and `nf' for women (4 expected) - table skipped.</p>"' _n
        exit
    }
    sort temp_idorigperson2 lhw sp_lhw
    by temp_idorigperson2: gen double fi_inc0 = hhcon[1]
    gen byte fi_nogain = (hhcon <= fi_inc0)
    quietly count if fi_am == 1 & fi_af == 1
    local ncase = r(N)
    file write `fh' `"<p class=meta>L3 couples, both partners flexible (2b): `=string(`ncase', "%12.0fc")' couples. Rows = the man's weekly hours, columns = the woman's; each cell = the couple's mean household income, and below it the share of couples whose income there is not higher than when both work 0 hours.</p>"' _n
    file write `fh' `"<table style="max-width:760px"><thead><tr><th>Man's hours \ woman's hours</th>"'
    forvalues f = 1/`nf' {
        quietly summarize sp_lhw if fi_af == `f', meanonly
        file write `fh' `"<th class=r>`=string(r(mean), "%4.0f")' h</th>"'
    }
    file write `fh' "</tr></thead><tbody>" _n
    forvalues m = 1/`nm' {
        quietly summarize lhw if fi_am == `m', meanonly
        local row `"<tr><td>`=string(r(mean), "%4.0f")' h</td>"'
        forvalues f = 1/`nf' {
            quietly summarize hhcon if fi_am == `m' & fi_af == `f', meanonly
            if r(N) == 0 {
                local row `"`row'<td class=r>&ndash;</td>"'
                continue
            }
            local cell = string(r(mean), "%12.0fc") + " &euro;"
            if `m' > 1 | `f' > 1 {
                quietly summarize fi_nogain if fi_am == `m' & fi_af == `f', meanonly
                local cell = "`cell'" + "<br><span class=pct>no gain: " + string(100 * r(mean), "%4.1f") + " %</span>"
            }
            local row `"`row'<td class=r>`cell'</td>"'
        }
        file write `fh' `"`row'</tr>"' _n
    }
    file write `fh' "</tbody></table>" _n
end

file write `lssum' "<h2 id=models>Steps 10&ndash;14 &middot; New pipeline: labour supply utility models (4a-4d)</h2>" _n
* Called by FI master-elast.do twice: after script 1 (ls_report_partial = 1,
* before this run's 4a-4d) and after 4d (= 0). Empty = run by hand.
if "${ls_report_partial}" == "1" {
    file write `lssum' `"<p class=missing-note>This report was written after script 1, before 4a-4d of the current run. The files read below (reg_labourSupplyUtility.xlsx, summary_table.xlsx, the 2a/2b/adult children 2 samples) are therefore from the previous run, if any. FI master-elast.do refreshes the report again after 4d.</p>"' _n
}
file write `lssum' `"<p class=meta>The result of the whole pipeline: the seven asclogit models of 4a-4d, written to labour_supply/reg_labourSupplyUtility.xlsx in the regression output folder. Deployment (the next step after roadmap row 15) means copying this file to input/FI/reg_labourSupplyUtility.xlsx, the name Parameters.java reads. Below: (2) the checks 4a-4d compute, (3) household disposable income by hours alternative in the estimation samples, (3c) the persons whose income does not rise with hours, (3d) income by hours alternative, worker type and income type, (3e) the wage of the hours alternatives and the observed wage by chosen hours, (3f) the marginal utility of income and of leisure by income level and hours, (3g) the wage of the hours alternatives from 08_reg_wages_FI.do (coverage and distribution), (4) the coefficients sheet by sheet.</p>"' _n

* ---- (2) model checks from summary_table.xlsx ----
file write `lssum' "<h3 id=checks>Steps 10&ndash;13 &middot; (2) Model checks (summary_table.xlsx, sheet LS_final)</h3>" _n
* allstring: every cell is read as text whatever its type. import excel
* starts at the sheet's first used row (row 2: row 1 is empty), so the
* Excel row of observation i is found from the first label, which 4a
* writes to A2 (st_off = observation - Excel row). FI adaptation
* (2026-10-06, tiinasav): cellrange(A1), tried on 2026-10-05, made the
* import fail on the real file, and the note then wrongly said the file
* was not found; the note now gives the return code.
capture import excel "`ls_new_st'", sheet("LS_final") allstring clear
local st_rc = _rc
if `st_rc' != 0 {
    capture confirm file "`ls_new_st'"
    if _rc != 0 file write `lssum' `"<p class=missing-note>summary_table.xlsx not found in $dir_reg_out/labour_supply - 4a-4d write it.</p>"' _n
    else file write `lssum' `"<p class=missing-note>summary_table.xlsx exists but its sheet LS_final could not be read (import excel rc = `st_rc').</p>"' _n
}
else {
    * the block labels 4a-4d write to column A, to catch a changed layout;
    * st_why lists every check that fails, so the note says what was found
    local st_why ""
    local st_off 0
    capture confirm variable A
    if _rc != 0 local st_why "; column A is empty"
    capture confirm variable B
    if _rc != 0 local st_why "`st_why'; column B (the values) is empty"
    if "`st_why'" == "" {
        quietly replace A = strtrim(A)
        gen long fi_r = _n
        quietly summarize fi_r if A == "Wage elasticities of hours of work", meanonly
        if r(N) == 0 local st_why "; the label Wage elasticities of hours of work (Excel row 2) was not found"
        else local st_off = r(min) - 2
        drop fi_r
    }
    if "`st_why'" == "" {
        foreach pair in "9|% obs with negative marginal utility wrt income" "15|% obs with negative marginal utility wrt leisure" "22|Log likelihood" "28|Mean hours" {
            gettoken p_r p_l : pair, parse("|")
            local p_l = substr("`p_l'", 2, .)
            local p_i = `p_r' + `st_off'
            if `p_i' < 1 | `p_i' > _N local st_why "`st_why'; Excel row `p_r' missing"
            else if A[`p_i'] != "`p_l'" {
                local p_got = A[`p_i']
                local st_why "`st_why'; Excel row `p_r' has [`p_got'] instead of [`p_l']"
            }
        }
        quietly destring B, replace force
    }
    local st_ok = ("`st_why'" == "")
    if !`st_ok' {
        local st_why = substr("`st_why'", 3, .)
        file write `lssum' `"<p class=missing-note>summary_table.xlsx has a layout this report does not recognise - table skipped. Found: `st_why'.</p>"' _n
    }
    else {
        file write `lssum' `"<p class=meta>Computed by 4a-4d on each model's own estimation sample, at the alternative actually chosen. <b>Hours elasticity</b> (fi_ls_elast.ado, since 2026-11-20) = (mean expected weekly hours with the gross wage &times; ls_elast_wage_factor / mean expected weekly hours with the observed wage &minus; 1) / (ls_elast_wage_factor &minus; 1). A person's expected hours = the sum over the hours alternatives of the choice probability &times; the hours; the means are weighted by dwt; the incomes with the higher wage come from the EUROMOD re-runs 3a, 3b and adult children 3; couples: each partner's own wage. No random draws (PL: the mean over the sample of 100 draws, unweighted). <b>Negative marginal utility</b> = share of the sample (weighted by dwt) with dU/dc &lt; 0, where dU/dc = b(income) + 2 b(income squared) &times; income + b(leisure &times; income) &times; leisure, and similarly for leisure (dU/dl = b(leisure) + 2 b(leisure squared) &times; leisure + b(leisure &times; income) &times; income, couples adding the partner-leisure term). In a well-behaved model both are positive for nearly everyone: with a negative marginal utility of income, more income lowers utility, and the model responds to taxes and benefits in the wrong direction. <b>Mean hours</b> (weighted by dwt): observed = chosen alternative; predicted = simulated choice (4a, 4b, 4d: the last of the 100 draws; 4c: one draw). Red = a negative elasticity or over half of the sample with a negative marginal utility; amber = predicted mean hours more than 10 % from the observed. The two SingleDep sheets come from one model for women and men, as do the two SingleAC sheets and Couples, so these have one row (Couples: the income row is per couple, the leisure row per partner).</p>"' _n
        file write `lssum' `"<table class=idtest style="max-width:1100px"><thead><tr><th>Utility model</th><th>Sheet(s)</th><th class=r>Hours elasticity</th><th class=r>Negative MU of income</th><th class=r>Negative MU of leisure</th><th class=r>Log likelihood</th><th class=r>Mean hours, observed</th><th class=r>Mean hours, predicted</th></tr></thead><tbody>"' _n
        * group | sheets | Excel rows: elasticity, MU income, MU leisure, log likelihood, observed, predicted
        foreach grp in "L1 single women|Single_female (4a)|3 10 16 23 30 31" ///
                       "L2 single men|Single_male (4a)|4 11 17 24 33 34" ///
                       "L4 / L5 women / men, partner not flexible|SingleDep_Females, SingleDep_Males (4b)|8 14 21 27 45 46" ///
                       "L3 couples, women|Couples (4c)|6 13 20 26 42 43" ///
                       "L3 couples, men|Couples (4c)|7 13 19 26 39 40" ///
                       "L6 / L7 adult children, women / men|SingleAC_Females, SingleAC_Males (4d)|5 12 18 25 36 37" {
            gettoken g_lbl rest : grp, parse("|")
            gettoken bar rest : rest, parse("|")
            gettoken g_sh rest : rest, parse("|")
            local g_rows = substr("`rest'", 2, .)
            local k 0
            foreach r of local g_rows {
                local ++k
                local g_i = `r' + `st_off'
                local v`k' .
                if `g_i' >= 1 & `g_i' <= _N local v`k' = B[`g_i']
            }
            local c1 "&ndash;"
            local k1 ""
            if !missing(`v1') {
                local c1 = string(`v1', "%9.2f")
                if `v1' < 0 local k1 " cellflag"
            }
            local c2 "&ndash;"
            local k2 ""
            if !missing(`v2') {
                local c2 = string(100 * `v2', "%5.1f") + " %"
                if `v2' > 0.5 local k2 " cellflag"
            }
            local c3 "&ndash;"
            local k3 ""
            if !missing(`v3') {
                local c3 = string(100 * `v3', "%5.1f") + " %"
                if `v3' > 0.5 local k3 " cellflag"
            }
            local c4 "&ndash;"
            if !missing(`v4') local c4 = string(`v4', "%12.1fc")
            local c5 "&ndash;"
            if !missing(`v5') local c5 = string(`v5', "%5.1f")
            local c6 "&ndash;"
            local k6 ""
            if !missing(`v6') {
                local c6 = string(`v6', "%5.1f")
                if !missing(`v5') & `v5' > 0 {
                    if abs(`v6' - `v5') / `v5' > 0.1 local k6 " small"
                }
            }
            file write `lssum' `"<tr><td>`g_lbl'</td><td class=mono>`g_sh'</td><td class="r`k1'">`c1'</td><td class="r`k2'">`c2'</td><td class="r`k3'">`c3'</td><td class=r>`c4'</td><td class=r>`c5'</td><td class="r`k6'">`c6'</td></tr>"' _n
        }
        file write `lssum' "</tbody></table>" _n
        file write `lssum' `"<p class=meta>The graphs 4a-4d draw (hours fit, elasticity and marginal-utility histograms) are in labour_supply/LS_final in the regression output folder: singles-ind, singles-dep, couples and singles-adch.</p>"' _n
        * FI adaptation (2026-12-08, tiinasav): with ls_child_copy 1 (00A)
        * the L1 and L4 figures are of the models without the child terms
        * that 4e copies from L3: 4e does not redo them.
        if inlist("${ls_child_terms}", "1", "2") & "${ls_child_copy}" == "1" file write `lssum' `"<p class=meta>L1 and L4 (Single_female, SingleDep_Females): the figures of this table are of the models as 4a and 4b estimated them, without the woman's child terms that script 4e copies onto their sheets from L3 (ls_child_copy = 1). The fit by the youngest child's age and by group below includes the copied terms for the L1 and L4 women.</p>"' _n
    }
}

* ---- (2b) sample drops of 4a-4d ----
* FI adaptation (2026-11-23, tiinasav): new table (user request
* 2026-11-23): each model's drops in 4a-4d - the self-employed, the adult
* children's les 7, the other market income cut points in euros - from
* diag_11_ls_drops_FI.dta (fi_ls_drop_log.ado, written by 4a-4d).
file write `lssum' "<h3 id=drops>Steps 10&ndash;13 &middot; (2b) Sample drops in 4a&ndash;4d</h3>" _n
capture use "$dir_reg_data/diag_11_ls_drops_FI.dta", clear
if _rc != 0 | _N == 0 {
    file write `lssum' `"<p class=missing-note>diag_11_ls_drops_FI.dta not found in $dir_reg_data (or empty) - 4a-4d of 2026-11-23 or later write it.</p>"' _n
}
else {
    gen str3 model = ""
    quietly replace model = cond(group == "women", "L1", "L2") if script == "4a"
    quietly replace model = cond(group == "women", "L4", "L5") if script == "4b"
    quietly replace model = "L3" if script == "4c"
    quietly replace model = cond(group == "women", "L6", "L7") if script == "4d"
    quietly levelsof run_date, local(dr_dates) clean
    file write `lssum' `"<p class=meta>Cases (persons; L3: couples) at the observed alternative. <b>In the file</b> = the sample file of 2a, 2b or adult children 2, after the drops of the data preparation (B3, pensions with part-time work, a full year of family leave, a household income of zero or below in some alternative). Then 4a-4d drop the <b>self-employed</b> (self-employment income above wage income in the income year; L3: the couple if either is), in L6/L7 the <b>inactive</b> (les 7), and the cases whose <b>other market income</b> (ils_origy minus ils_earns at the observed alternative; L1-L5: the household of the model's income, L6/L7: the adult child's own) is below or above the cut points of 00A (percentiles ls_othinc_pctile_low and ls_othinc_pctile_high, weighted by dwt, within sex; L3: couples together), shown in EUR a month. <b>Left</b> = the cases 4a-4d estimate on. Run `dr_dates'. Source: diag_11_ls_drops_FI.dta.</p>"' _n
    file write `lssum' `"<table class=idtest style="max-width:1100px"><thead><tr><th>Utility model</th><th>Script</th><th class=r>In the file</th><th class=r>Self-employed</th><th class=r>Inactive (les 7)</th><th class=r>Other market income below p${ls_othinc_pctile_low}</th><th class=r>Other market income above p${ls_othinc_pctile_high}</th><th class=r>Left</th></tr></thead><tbody>"' _n
    foreach m in L1 L2 L3 L4 L5 L6 L7 {
        quietly count if model == "`m'"
        if r(N) == 0 continue
        quietly levelsof script if model == "`m'", local(dr_sc) clean
        local dr_row "<tr><td>`m'</td><td>`dr_sc'</td>"
        foreach o in 1 2 3 4 5 9 {
            quietly summarize n if model == "`m'" & order == `o', meanonly
            local dr_c "&ndash;"
            if r(N) > 0 {
                local dr_c = string(r(sum), "%12.0fc")
                if inlist(`o', 4, 5) {
                    quietly summarize cut if model == "`m'" & order == `o', meanonly
                    if !missing(r(mean)) local dr_c = "`dr_c' <span class=pct>(" + string(r(mean), "%12.0fc") + " &euro;)</span>"
                }
            }
            local dr_row "`dr_row'<td class=r>`dr_c'</td>"
        }
        file write `lssum' `"`dr_row'</tr>"' _n
    }
    file write `lssum' "</tbody></table>" _n
}
clear

* ---- family leave: parental allowance and child home care allowance ----
* FI adaptation (2026-11-24, tiinasav): how scripts 1 model the family
* benefits (user request 2026-11-24: in the report, not only in the log).
* FI adaptation (2026-12-08, tiinasav): one rule only, the family leave the
* whole year or none (user decision 2026-12-08, CHANGES 943). The texts of
* 00A's ls_fam_alt 0, 1 (draw) and 2 and the table of ls_fam_alt 2's drop
* of the recipients (diag_11_ls_fam_FI.dta, which only that rule wrote)
* removed with the settings.
file write `lssum' "<h4 id=famleave>Steps 2, 7 &middot; Family leave: parental allowance and child home care allowance</h4>" _n
local fa_java `"<b>Java</b> has no parental benefit of its own in any country: the taxes and benefits of a simulated benefit unit come from the EUROMOD donor it is matched to (KeyFunctionHU2: children under 5, 5-9 and 10-17, hours, original income), so a parent's leave enters the simulation only through the benefits of the matched donors."'
local fa_txt `"<b>How the family benefits are modelled</b> (fi_ls_family_alt.ado in scripts 1 and adult children 1; user decision 2026-12-08): the family leave takes the whole year or none of it, as the hours choice in SimPaths. None at hours above 0, where the earnings are those of a whole year; at 0 hours the observed recipients get the parental allowance for their own observed months, and one parent with a child aged 1-2 (ls_fam_bcc_base = ${ls_fam_bcc_base}) the home care allowance for the rest of the year. Nobody is dropped for the leave. The EUROMOD donors follow the same rules (donors_fullyear_FI.do). `fa_java'"'
file write `lssum' `"<p class=meta>`fa_txt'</p>"' _n

* ---- parents of children under 3: family leave and work ----
* FI adaptation (2026-11-30, tiinasav): the leave and work of the flexible
* parents whose youngest child is aged 0-2, from diag_11_ls_famleave_FI.dta,
* written by the standalone labour_supply/do-files_FI/diagnostics/
* ls_family_leave_shares_FI.do (user request 2026-11-30: the figures in a
* summary too). With the FI utility models the simulated employment of the
* mothers of children under 3 rose from 34 % to 83 % in the first
* simulated year; these figures help to choose how the simulation treats
* the leave.
* FI adaptation (2026-12-08, tiinasav): the text after the user decision of
* 2026-12-08 (the family leave the whole year or none, CHANGES 943): nobody
* is dropped for the leave any more, so ls_fam_drop_leave (drop_leave of
* the file) is no longer read and "the whole year" is L = 12.
file write `lssum' "<h4 id=famkids>Parents of children under 3: family leave and work</h4>" _n
capture use "$dir_reg_data/diag_11_ls_famleave_FI.dta", clear
if _rc != 0 | _N == 0 {
    file write `lssum' `"<p class=missing-note>diag_11_ls_famleave_FI.dta not found in $dir_reg_data (or empty) - run labour_supply/do-files_FI/diagnostics/ls_family_leave_shares_FI.do after 00A_master_conditions_FI.do.</p>"' _n
}
else {
    quietly levelsof run_date, local(fk_dates) clean
    quietly levelsof input_file, local(fk_file) clean
    * FI adaptation (2026-12-01, tiinasav): the child terms by 00A's
    * ls_child_terms, so the text matches the run (with 1 the utility
    * models have them; see the table below).
    local fk_ct "the utility models have no child terms"
    * FI adaptation (2026-12-01, tiinasav): working as the file defines it -
    * with ls_lhw_selfrep's rule (lhw_selfrep 1, the diagnostic of 2026-12-01
    * or later) or with EUROMOD's imputed hours (older file or the rule off).
    local fk_wk "observed hours above 0 at the interview, EUROMOD's hours as they are: the hours EUROMOD imputed from the income year's earnings count as working, also for persons not employed at the interview (this file was made before ls_lhw_selfrep or with it 0, so mothers on leave at the interview may count as working; rerun diagnostics/ls_family_leave_shares_FI.do after script 1)"
    capture confirm variable lhw_selfrep
    if _rc == 0 {
        quietly summarize lhw_selfrep, meanonly
        if r(min) == 1 local fk_wk "observed hours above 0 at the interview, with the hours EUROMOD imputed for persons who reported not being employed set to 0, as in the estimation (ls_lhw_selfrep = 1, see the table Observed hours of persons not employed at the interview)"
    }
    if "${ls_child_terms}" == "1" local fk_ct "the couples' utility model (L3) values both partners' leisure by the youngest child's age 0 / 1 / 2 (ls_child_terms = 1, see the table below), which is how this run tries to bring the predicted employment of these parents down"
    * FI adaptation (2026-12-03, tiinasav): ls_child_terms 2 = the woman's
    * child terms only (00A).
    if "${ls_child_terms}" == "2" local fk_ct "the couples' utility model (L3) values the woman's leisure by the youngest child's age 0 / 1 / 2 (ls_child_terms = 2, see the table below), which is how this run tries to bring the predicted employment of these mothers down"
    * FI adaptation (2026-12-08, tiinasav): with ls_child_copy 1 (00A)
    * script 4e copies the woman's terms onto L1 and L4.
    if inlist("${ls_child_terms}", "1", "2") & "${ls_child_copy}" == "1" local fk_ct "`fk_ct'; the woman's three terms are also copied as they are onto the models of L1 and L4, the women without a partner and the women whose partner cannot choose hours (ls_child_copy = 1, script 4e)"
    file write `lssum' `"<p class=meta><b>Why this table.</b> With the FI utility models the simulated employment of the women whose benefit unit has a child under 3 rose from 34 % (starting population 2011) to 83 % in the first simulated year, while the fathers' stayed about the same; these figures helped to choose how the estimation and the donors treat the leave. Since 2026-12-08 the family leave is the whole year or none in both (see Family leave above): nobody is dropped for the leave, and `fk_ct'. <b>Persons:</b> flexible as in script 1 (working age, not a pensioner, student or disabled: les not 4, 6 or 8) whose youngest child, own or the partner's, is aged 0-2; EUROMOD input data `fk_file'. <b>L</b> = own parental allowance months (bmamy) + own child home care allowance months (bccmy), at most 12, as in fi_ls_family_alt.ado; bmamy is imputed in the data (mothers 1-9 months by the youngest child's month of birth, fathers 1 month), bccmy is from the register. <b>Leave the whole year</b> = L of 12 months in the input data. <b>Share of the year on leave</b> = mean of L / 12, partial leaves included. <b>Working</b> = `fk_wk'; the observed choice of the utility models; <i>not on leave the whole year</i> = the persons with L under 12. Shares in %, weighted by dwt; persons unweighted. Run `fk_dates'. Source: diag_11_ls_famleave_FI.dta.</p>"' _n
    file write `lssum' `"<table class=idtest style="max-width:1100px"><thead><tr><th>Sex</th><th>Youngest child's age</th><th class=r>Persons</th><th class=r>With leave months (L &gt; 0)</th><th class=r>Leave the whole year</th><th class=r>Share of the year on leave</th><th class=r>Working at the interview</th><th class=r>Working, not on leave the whole year</th></tr></thead><tbody>"' _n
    sort dgn ych
    forvalues i = 1/`=_N' {
        local fk_tr "<tr>"
        if ych[`i'] == 3 local fk_tr "<tr style=font-weight:600>"
        local fk_row = "`fk_tr'<td>" + cond(dgn[`i'] == 0, "Women", "Men") + "</td><td>" + ych_lbl[`i'] + "</td><td class=r>" + string(n[`i'], "%9.0fc") + "</td>"
        foreach v in sh_rec sh_full mean_l12 emp_all {
            if missing(`v'[`i']) local fk_row "`fk_row'<td class=r>&ndash;</td>"
            else local fk_row = "`fk_row'<td class=r>" + string(100 * `v'[`i'], "%4.1f") + "</td>"
        }
        if missing(emp_nofull[`i']) local fk_row "`fk_row'<td class=r>&ndash;</td>"
        else local fk_row = "`fk_row'<td class=r>" + string(100 * emp_nofull[`i'], "%4.1f") + " <span class=pct>(n " + string(n_nofull[`i'], "%9.0fc") + ")</span></td>"
        file write `lssum' `"`fk_row'</tr>"' _n
    }
    file write `lssum' "</tbody></table>" _n
}
clear

* ---- employment by the youngest child's age: observed and predicted ----
* FI adaptation (2026-12-01, tiinasav): from diag_11_ls_childfit_FI.dta,
* written by fi_ls_childfit.ado in 4a-4c (user decision 2026-12-01: the
* child terms of 00A's ls_child_terms are judged here before Java gets
* them).
file write `lssum' "<h4 id=childfit>Steps 10&ndash;13 &middot; Employment by the youngest child's age: observed and predicted</h4>" _n
capture use "$dir_reg_data/diag_11_ls_childfit_FI.dta", clear
if _rc != 0 | _N == 0 {
    file write `lssum' `"<p class=missing-note>diag_11_ls_childfit_FI.dta not found in $dir_reg_data (or empty) - 4a-4c of 2026-12-01 or later write it (fi_ls_childfit.ado).</p>"' _n
}
else {
    quietly levelsof run_date, local(cf_dates) clean
    quietly summarize child_terms
    local cf_ct "`=r(min)'"
    if r(min) != r(max) local cf_ct "mixed (`=r(min)'-`=r(max)': the models were not all run with the same setting)"
    quietly summarize lhw_selfrep
    local cf_sr "`=r(min)'"
    if r(min) != r(max) local cf_sr "mixed"
    local cf_ctxt "without the child terms"
    * FI adaptation (2026-12-03, tiinasav): child terms only in L3 (user
    * decision 2026-12-03); ls_child_terms 2 = the woman's only.
    if "`cf_ct'" == "1" local cf_ctxt "with the child terms in L3 only: leisure &times; 1[youngest child aged 0 / 1 / 2] for both partners (six terms, see the Couples coefficient table); L1, L2 and L4-L7 have none"
    if "`cf_ct'" == "2" local cf_ctxt "with the woman's child terms in L3 only: her leisure &times; 1[youngest child aged 0 / 1 / 2] (three terms, see the Couples coefficient table); the man in L3 and L1, L2 and L4-L7 have none"
    * FI adaptation (2026-12-08, tiinasav): with ls_child_copy 1 (00A) the
    * woman's terms are also on L1 and L4 (script 4e), which redoes the
    * rows of the L1 and L4 women in this table with them.
    if inlist("`cf_ct'", "1", "2") & "${ls_child_copy}" == "1" {
        if "`cf_ct'" == "1" local cf_ctxt "with the child terms estimated in L3: leisure &times; 1[youngest child aged 0 / 1 / 2] for both partners (six terms, see the Couples coefficient table); the woman's three are also copied as they are onto L1 and L4 (ls_child_copy = 1, script 4e), and the rows of the L1 and L4 women below include them; L2 and L5-L7 have none"
        if "`cf_ct'" == "2" local cf_ctxt "with the woman's child terms estimated in L3: her leisure &times; 1[youngest child aged 0 / 1 / 2] (three terms, see the Couples coefficient table), also copied as they are onto L1 and L4 (ls_child_copy = 1, script 4e), and the rows of the L1 and L4 women below include them; the man in L3 and L2 and L5-L7 have none"
    }
    file write `lssum' `"<p class=meta><b>Why this table.</b> The utility models are judged here by how well they reproduce the work of the parents of young children (user decision 2026-12-01: the child terms are estimated and judged in Stata before Java gets them). This run's models: `cf_ctxt' (ls_child_terms = `cf_ct', ls_lhw_selfrep = `cf_sr' in 00A). <b>Observed</b> = the share whose chosen alternative has hours above 0, the choice the model was estimated on. <b>Predicted</b> = the expected share working: each person's choice probabilities of the alternatives with hours above 0, summed, no random draws. <b>Youngest child</b>: own or the partner's, by its age at the interview (the panel wave, as in the starting population and Java). Each model's estimation sample; L3: the women and the men of the couples. Shares weighted by dwt; persons unweighted. Red = the predicted share more than 10 percentage points from the observed. <b>Read:</b> without the child terms the predicted share of the parents of children aged 0-2 is above the observed; with them it should be close, and the rows 3-6 and 7-17 should not get worse. Run `cf_dates'. Source: diag_11_ls_childfit_FI.dta.</p>"' _n
    file write `lssum' `"<table class=idtest style="max-width:1000px"><thead><tr><th>Utility model</th><th>Sex</th><th>Youngest child's age</th><th class=r>Persons</th><th class=r>Working, observed</th><th class=r>Working, predicted</th><th class=r>Difference, percentage points</th></tr></thead><tbody>"' _n
    sort model sx grp
    forvalues i = 1/`=_N' {
        local cf_g = grp[`i']
        local cf_gl = cond(`cf_g' <= 2, string(`cf_g'), cond(`cf_g' == 3, "3-6", cond(`cf_g' == 4, "7-17", cond(`cf_g' == 5, "none under 18", "<b>all</b>"))))
        local cf_sx = cond(sx[`i'] == 0, "women", "men")
        local cf_d = 100 * (pred[`i'] - obs[`i'])
        local cf_k ""
        if abs(`cf_d') > 10 & !missing(`cf_d') local cf_k " cellflag"
        local cf_tr "<tr>"
        if `cf_g' == 9 local cf_tr "<tr style=font-weight:600>"
        local cf_row = "`cf_tr'<td>" + model[`i'] + "</td><td>`cf_sx'</td><td>`cf_gl'</td><td class=r>" + string(n[`i'], "%9.0fc") + "</td><td class=r>" + string(100 * obs[`i'], "%5.1f") + "</td><td class=r>" + string(100 * pred[`i'], "%5.1f") + "</td>"
        file write `lssum' `"`cf_row'<td class="r`cf_k'">`=string(`cf_d', "%5.1f")'</td></tr>"' _n
    }
    file write `lssum' "</tbody></table>" _n
}
clear

* ---- observed and predicted work by group: the fit check of L1-L7 ----
* FI adaptation (2026-12-03, tiinasav): from diag_11_ls_groupfit_FI.dta,
* written by fi_ls_groupfit.ado in 4a-4d (user request 2026-12-03: the
* utility models get an observed-predicted comparison like the other
* models' year-by-year fit, diag_year_fit_FI.do). The utility models are
* estimated on one EUROMOD year, so the groups are age, education and the
* number of children instead of years; one chart and one table per model
* and sex, and the hours categories of the whole sample.
file write `lssum' "<h4 id=groupfit>Steps 10&ndash;14 &middot; Observed and predicted work by group (fit check of L1-L7)</h4>" _n
capture use "$dir_reg_data/diag_11_ls_groupfit_FI.dta", clear
if _rc != 0 | _N == 0 {
    file write `lssum' `"<p class=missing-note>diag_11_ls_groupfit_FI.dta not found in $dir_reg_data (or empty) - 4a-4d of 2026-12-03 or later write it (fi_ls_groupfit.ado).</p>"' _n
}
else {
    quietly levelsof run_date, local(gf_dates) clean
    * FI adaptation (2026-12-08, tiinasav): with ls_child_copy 1 (00A) the
    * L1 and L4 women's predictions include the child terms copied by 4e.
    local gf_ct ""
    if inlist("${ls_child_terms}", "1", "2") & "${ls_child_copy}" == "1" local gf_ct " The predictions of the L1 and L4 women include the woman's child terms copied from L3 (ls_child_copy = 1, script 4e)."
    file write `lssum' `"<p class=meta><b>Why this section.</b> The other models' reports compare the observed outcome with the model's prediction year by year (diag_year_fit_FI.do). The utility models are estimated on one EUROMOD year (${file_input}), so here the comparison is by group: the person's age and education, and the number of children in the household (L1-L5; not for the adult children, L6/L7). The youngest child's age is in the table above. In L3 the woman's and the man's own age and education are used. <b>Observed</b> = the share whose chosen alternative has hours above 0, and the weekly hours of the chosen alternative (the hours bracket's representative hours). <b>Predicted</b> = the same expected over the model's choice probabilities, no random draws. Each model's estimation sample, weighted by dwt.`gf_ct' <b>Difference</b> = observed minus predicted, with a 95% confidence interval clustered by household, as in the estimation; <b>p Holm</b> = the p-value adjusted for multiple testing within the model, sex and statistic, as in the year-by-year fit. Run `gf_dates'. Source: diag_11_ls_groupfit_FI.dta.</p>"' _n
    file write `lssum' `"<p class=meta><b>Read:</b> <span style="background:#dbeafe;padding:0 .3rem">blue</span> = significant, observed above predicted (the model predicts too little work for the group); <span style="background:#fee2e2;padding:0 .3rem">red</span> = significant, observed below predicted (too much work); no colour = not significant. <b>The whole sample fits by construction in L1, L2 and L3</b> (each partner): the model's leisure, leisure squared and 35+ hours terms make the weighted shares of the hours categories, the share working and the mean hours of the estimation sample equal to the observed ones, as a year dummy fits its year. The bold rows "all" therefore say something only in L4-L7, which pool women and men in one model. The groups are not in the model (they enter only through income, wage and work history), so they test it. <b>Compare with the simulation:</b> a group the model fits here but the simulation misses points to the simulation (starting population, wages, alignment), not to the utility model.</p>"' _n
    tempfile gf_all
    quietly save `gf_all'
    capture mkdir "$dir_reg_out/graphs"
    capture mkdir "$dir_reg_out/graphs/ls_fit"
    * Hours categories of the whole sample: the bracket bounds of FI
    * master-elast.do (min_hours_<k>_0, women's; set while the pipeline runs).
    local gf_c1 "bracket 1"
    local gf_c2 "bracket 2"
    local gf_c3 "bracket 3"
    if "${min_hours_2_0}" != "" & "${min_hours_3_0}" != "" {
        local gf_c1 "1-`=${min_hours_2_0} - 1' h"
        local gf_c2 "${min_hours_2_0}-`=${min_hours_3_0} - 1' h"
        local gf_c3 "${min_hours_3_0}+ h"
    }
    file write `lssum' `"<p class=meta><b>Hours categories, whole estimation sample:</b> observed / predicted share, %. Equal by construction in L1, L2 and L3 (see above).</p>"' _n
    file write `lssum' `"<table class=idtest style="max-width:1000px"><thead><tr><th>Utility model</th><th>Sex</th><th class=r>Cases</th><th class=r>0 h</th><th class=r>`gf_c1'</th><th class=r>`gf_c2'</th><th class=r>`gf_c3'</th></tr></thead><tbody>"' _n
    foreach gf_ms in "L1 0" "L2 1" "L3 0" "L3 1" "L4 0" "L5 1" "L6 0" "L7 1" {
        local gm : word 1 of `gf_ms'
        local gs : word 2 of `gf_ms'
        use `gf_all', clear
        quietly keep if model == "`gm'" & sx == `gs' & dim == "all" & substr(stat, 1, 3) == "cat"
        if _N == 0 continue
        local gf_row = "<tr><td>`gm'</td><td>" + cond(`gs' == 0, "women", "men") + "</td><td class=r>" + string(n[1], "%9.0fc") + "</td>"
        forvalues k = 0/3 {
            local gf_cell "<td class=r>-</td>"
            forvalues i = 1/`=_N' {
                if stat[`i'] == "cat`k'" {
                    local gf_kc ""
                    if flag[`i'] == 1 local gf_kc = cond(diff[`i'] > 0, "sig-pos", "sig-neg")
                    local gf_cell = "<td class=" + char(34) + "r `gf_kc'" + char(34) + ">" + string(100 * obs[`i'], "%5.1f") + " / " + string(100 * pred[`i'], "%5.1f") + "</td>"
                }
            }
            local gf_row `"`gf_row'`gf_cell'"'
        }
        file write `lssum' `"`gf_row'</tr>"' _n
    }
    file write `lssum' "</tbody></table>" _n
    * One chart and one table per model and sex.
    foreach gf_ms in "L1 0" "L2 1" "L3 0" "L3 1" "L4 0" "L5 1" "L6 0" "L7 1" {
        local gm : word 1 of `gf_ms'
        local gs : word 2 of `gf_ms'
        local gsl = cond(`gs' == 0, "women", "men")
        use `gf_all', clear
        quietly keep if model == "`gm'" & sx == `gs' & inlist(stat, "emp", "hrs")
        file write `lssum' `"<p class=meta style="margin-top:1.2rem"><b>`gm', `gsl'</b></p>"' _n
        if _N == 0 {
            file write `lssum' `"<p class=missing-note>`gm' `gsl': no rows in diag_11_ls_groupfit_FI.dta.</p>"' _n
            continue
        }
        keep dim dimk grp glab stat n obs pred diff se se_pred p_holm flag
        quietly reshape wide n obs pred diff se se_pred p_holm flag, i(dimk grp) j(stat) string
        foreach v in obsemp predemp diffemp seemp se_predemp {
            quietly replace `v' = 100 * `v'
        }
        sort dimk grp
        quietly gen int xpos = _n + dimk
        quietly gen double lo = diffemp - 1.96 * seemp
        quietly gen double hi = diffemp + 1.96 * seemp
        quietly gen double plo = predemp - 1.96 * se_predemp
        quietly gen double phi = predemp + 1.96 * se_predemp
        local gf_xl ""
        local gf_xs ""
        forvalues i = 1/`=_N' {
            local gf_xl `"`gf_xl' `=xpos[`i']' "`=glab[`i']'""'
            if `i' > 1 {
                if dimk[`i'] != dimk[`i' - 1] local gf_xs "`gf_xs' `=xpos[`i'] - 1'"
            }
        }
        local gf_xo ""
        if "`gf_xs'" != "" local gf_xo "xline(`gf_xs', lpattern(dot) lcolor(gs10))"
        local gf_xr = xpos[_N] + 0.5
        local gf_file "graphs/ls_fit/ls_groupfit_`gm'_`gsl'_FI.png"
        capture noisily {
            twoway (rcap plo phi xpos, lcolor(gs10) lwidth(thick)) (scatter obsemp xpos, msymbol(O) mcolor(black)), ///
                `gf_xo' xlabel(`gf_xl', angle(45) labsize(vsmall)) xscale(range(0.5 `gf_xr')) ///
                legend(order(2 "Observed" 1 "Predicted, 95% CI") position(6) rows(1) size(vsmall)) ///
                title("`gm' `gsl': share working, %", size(medsmall)) xtitle("") ytitle("%", size(small)) ///
                ylabel(, angle(horizontal) labsize(vsmall)) graphregion(color(white)) name(gf_a, replace)
            twoway (rcap lo hi xpos, lcolor(gs9)) (scatter diffemp xpos if flagemp == 0, msymbol(O) mcolor(gs9)) ///
                (scatter diffemp xpos if flagemp == 1 & diffemp > 0, msymbol(O) mcolor("42 120 214")) ///
                (scatter diffemp xpos if flagemp == 1 & diffemp < 0, msymbol(O) mcolor("220 38 38")), ///
                yline(0, lcolor(black)) `gf_xo' xlabel(`gf_xl', angle(45) labsize(vsmall)) xscale(range(0.5 `gf_xr')) ///
                legend(order(2 "Not significant" 3 "Significant, observed above predicted" 4 "Significant, observed below predicted") position(6) cols(2) size(vsmall)) ///
                title("Observed - predicted, percentage points, 95% CI", size(medsmall)) ///
                note("Significance: Holm-adjusted p < 0.05 within the model and sex.", size(vsmall)) ///
                xtitle("") ytitle("Difference", size(small)) ylabel(, angle(horizontal) labsize(vsmall)) ///
                graphregion(color(white)) name(gf_b, replace)
            graph combine gf_a gf_b, rows(2) cols(1) iscale(1) graphregion(color(white)) xsize(9) ysize(10) name(gf_c, replace)
        }
        local gf_ok = (_rc == 0)
        if `gf_ok' {
            capture graph export "$dir_reg_out/`gf_file'", width(1400) replace
            if _rc != 0 {
                shell rm "$dir_reg_out/`gf_file'"
                capture graph export "$dir_reg_out/`gf_file'", width(1400) replace
            }
            local gf_ok = (_rc == 0)
        }
        if `gf_ok' file write `lssum' `"<figure style="display:block;max-width:900px"><img src="`gf_file'" alt="`gm' `gsl': observed and predicted share working by group"><figcaption>`gm', `gsl': share working by group, observed and predicted (upper panel), and their difference with 95% CI (lower panel). Dotted lines separate age, education and number of children. (`gf_file')</figcaption></figure>"' _n
        else file write `lssum' `"<p class=missing-note>The chart for `gm' `gsl' could not be drawn or exported to $dir_reg_out/`gf_file' - see the Stata log.</p>"' _n
        file write `lssum' `"<table class=idtest style="max-width:1200px"><thead><tr><th>Group</th><th class=r>Cases</th><th class=r>Working, observed %</th><th class=r>Working, predicted %</th><th class=r>Difference, pp (95% CI)</th><th class=r>p Holm</th><th class=r>Hours, observed</th><th class=r>Hours, predicted</th><th class=r>Difference, h (95% CI)</th><th class=r>p Holm</th></tr></thead><tbody>"' _n
        forvalues i = 1/`=_N' {
            local gf_tr "<tr>"
            if dimk[`i'] == 0 local gf_tr "<tr style=font-weight:600>"
            local gf_ke ""
            if flagemp[`i'] == 1 local gf_ke = cond(diffemp[`i'] > 0, "sig-pos", "sig-neg")
            local gf_kh ""
            if flaghrs[`i'] == 1 local gf_kh = cond(diffhrs[`i'] > 0, "sig-pos", "sig-neg")
            local gf_pe = cond(missing(p_holmemp[`i']), "-", string(p_holmemp[`i'], "%5.3f"))
            local gf_ph = cond(missing(p_holmhrs[`i']), "-", string(p_holmhrs[`i'], "%5.3f"))
            local gf_de = string(diffemp[`i'], "%5.1f") + " (" + string(lo[`i'], "%5.1f") + " ... " + string(hi[`i'], "%5.1f") + ")"
            local gf_dh = string(diffhrs[`i'], "%5.2f") + " (" + string(diffhrs[`i'] - 1.96 * sehrs[`i'], "%5.2f") + " ... " + string(diffhrs[`i'] + 1.96 * sehrs[`i'], "%5.2f") + ")"
            local gf_row = "`gf_tr'<td>" + glab[`i'] + "</td><td class=r>" + string(nemp[`i'], "%9.0fc") + "</td><td class=r>" + string(obsemp[`i'], "%5.1f") + "</td><td class=r>" + string(predemp[`i'], "%5.1f") + "</td>"
            file write `lssum' `"`gf_row'<td class="r `gf_ke'">`gf_de'</td><td class=r>`gf_pe'</td><td class=r>`=string(obshrs[`i'], "%5.1f")'</td><td class=r>`=string(predhrs[`i'], "%5.1f")'</td><td class="r `gf_kh'">`gf_dh'</td><td class=r>`gf_ph'</td></tr>"' _n
        }
        file write `lssum' "</tbody></table>" _n
    }
}
clear

* ---- (3) income by hours alternative ----
file write `lssum' "<h3 id=income>Steps 3, 4, 8 &middot; (3) Household disposable income by hours alternative</h3>" _n
file write `lssum' `"<p class=meta><b>What this table shows.</b> Each cell gives the mean monthly household disposable income (hhcon: after taxes and benefits, from EUROMOD) at that number of weekly hours. <b>The grey "no gain" percentage</b> means: <i>this many percent of the persons would not get a single euro more if they worked this many hours instead of zero.</i> <b>Why the mean can rise while some gain nothing:</b> take 100 single men. For 84 of them income rises with hours (e.g. 1,200 / 2,200 / 3,300 / 4,000 EUR at 0 / 17 / 37 / 50 h); for 16 it stays the same at every number of hours (e.g. 2,500 EUR). The mean of all 100 still rises, because the 84 pull it up, but the 16 gain nothing. A share that stays the same at 17, 37 and 50 h means it is the same persons in every column - these are the self-employed, see (3c) and (3d). A small share at short hours alone would be normal (benefits withdrawn as earnings rise). <b>Why it matters:</b> the utility models L1-L7 learn how much people value income by comparing each person's own alternatives, not means. A person whose income does not change with hours but who still works long hours tells the model that income does not matter, which pulls the income coefficients towards zero or below. Samples: the files 2a, 2b and adult children 2 save in `ls_ld' (wage imputation method `ls_imp').</p>"' _n
* FI adaptation (2026-11-23, tiinasav): the tables and graphs of (3) show
* the estimation samples, after 4a-4d's drops (fi_ls_estkeep).
local es_have ""
local es_miss ""
foreach es in 4a 4b 4c 4d {
    capture confirm file "`ls_ld'/ls_estsample_`es'.dta"
    if _rc == 0 local es_have "`es_have' `es'"
    else local es_miss "`es_miss' `es'"
}
local es_note "The tables and graphs of (3) show the <b>estimation samples</b>: the cases left after 4a-4d's drops, (2b) above."
if "`es_miss'" != "" local es_note "`es_note' <b>Not available for</b>`es_miss' (ls_estsample file not in `ls_ld', written by 4a-4d of 2026-11-23 or later): those show the whole sample file."
file write `lssum' `"<p class=meta>`es_note'</p>"' _n
local ih1 "Alternative 2"
local ih2 "Alternative 3"
local ih3 "Alternative 4"
forvalues k = 1/3 {
    if "${lhw_rep_`k'_0}" != "" local ih`k' "${lhw_rep_`k'_0} hours"
}
file write `lssum' `"<table class=idtest style="max-width:1100px"><thead><tr><th>Utility model</th><th class=r>Persons</th><th class=r>0 hours</th><th class=r>`ih1'</th><th class=r>`ih2'</th><th class=r>`ih3'</th></tr></thead><tbody>"' _n
fi_ls_incalt `lssum' "`ls_ld'/singles_indep_wage`ls_imp'.dta" "L1 single women" "L2 single men" "`ls_ld'/ls_estsample_4a.dta"
fi_ls_incalt `lssum' "`ls_ld'/singles_dep_wage`ls_imp'.dta" "L4 women, partner not flexible" "L5 men, partner not flexible" "`ls_ld'/ls_estsample_4b.dta"
fi_ls_incalt `lssum' "`ls_ld'/singles_indep_wage`ls_imp'-dropped_sample.dta" "L6 adult children, women" "L7 adult children, men" "`ls_ld'/ls_estsample_4d.dta"
file write `lssum' "</tbody></table>" _n
* FI adaptation (2026-10-12, tiinasav): the single households (L1, L2) by
* number of children, right after the table above (user request): single
* women's household income above single men's, while men's personal
* incomes are higher (StatFin 11py), suggests children and the benefits
* paid for them. The StatFin figures quoted below were fetched on
* 2026-10-12 for the income year 2021 and are not archived in
* source_data_external (a check only, nothing feeds the model).
file write `lssum' "<h4 id=kids>Single households (L1, L2) by number of children</h4>" _n
file write `lssum' `"<p class=meta><b>Why this table.</b> When single women (L1) have a higher household income than single men (L2) in the table above, the likely reason is children, not sex. Statistics Finland, income year 2021 (the EUROMOD data's income year): personal disposable income of persons aged 18-64 averaged 36,878 EUR a year for men and 30,234 for women (StatFin 11py); single-adult households with children had 39,797 EUR a year, those without 27,553 (StatFin 15at, all ages; in the former child-family benefits about 5,500 and housing allowances about 2,850 EUR a year); and 85 % of one-parent families with children under 18 were mother-child families (StatFin 12c2). <b>Read:</b> if women's income is higher mainly in the rows with children, and childless women's income is about the same as or below childless men's, children explain the difference. Children = temp_n_ch, the household's children aged 0-17; grey after the number of persons = share of that sex's persons. Each cell: the mean household income and, in grey, the median (a few very large incomes can lift the mean of a small group) and the share with no gain over 0 hours, as in the table above.</p>"' _n
fi_ls_incalt_ch `lssum' "`ls_ld'/singles_indep_wage`ls_imp'.dta" "L1 single women" "L2 single men" "`ls_ld'/ls_estsample_4a.dta"
fi_ls_incalt_cpl `lssum' "`ls_ld'/couples_wage`ls_imp'.dta" "`ls_ld'/ls_estsample_4c.dta"
* FI adaptation (2026-10-13, tiinasav): distribution of each income type
* in the singles-type samples (user request: the typical values before a
* limit for very large other market incomes is chosen), in the colours of
* the stacked bars above (fi_ls_inc_dist). FI adaptation (2026-11-23,
* tiinasav): before and after 4a-4d's drops side by side; the stacked bars
* are gone.
file write `lssum' "<h4 id=incdist>Income types: distribution before and after 4a&ndash;4d's drops</h4>" _n
file write `lssum' `"<p class=meta><b>What is typical and what is extreme.</b> Each person of the sample at the chosen alternative (the observed hours), unweighted, as in the estimation. <b>Before</b> = the whole sample file of 2a or adult children 2, <b>after</b> = the estimation sample left by 4a-4d's drops (the self-employed, the adult children's les 7, other market income outside the cut points; see (2b)). Income types: <span style="color:#2a78d6"><b>earnings</b></span>, <span style="color:#d9822b"><b>other market income</b></span> (capital and property income, private pensions and transfers - the income type of the very large values found by arkisto/do-files_FI/diagnostics/ls_outlier_income_FI.do), <span style="color:#1a8a73"><b>benefits</b></span>, <span style="color:#6b7280"><b>other household members</b></span> and <span style="color:#dc2626"><b>taxes and contributions</b></span>, EUR per month. Many persons have none of an income type, or only a few euros (e.g. bank interest), so the table gives the number and share with an amount above zero, the percentiles are among those persons, and <i>Below zero</i> counts negative amounts (capital losses, tax refunds). Chart, log scale: box = p25-p75, line = p5-p95, white tick = median, circle = p99, cross = the largest value with its amount; values under 1 EUR are drawn at 1. A cross far to the right of its circle is a single value far above the rest of its income type. The couples (L3) are not shown: their file has the income types of the man only (the woman's disposable income, not its types), so a couple's income cannot be split by type.</p>"' _n
fi_ls_inc_dist `lssum' "`ls_ld'/singles_indep_wage`ls_imp'.dta" "L1 single women" "L2 single men" "graphs/ls_income_dist_L1L2_FI.png" "`ls_ld'/ls_estsample_4a.dta"
fi_ls_inc_dist `lssum' "`ls_ld'/singles_dep_wage`ls_imp'.dta" "L4 women, partner not flexible" "L5 men, partner not flexible" "graphs/ls_income_dist_L4L5_FI.png" "`ls_ld'/ls_estsample_4b.dta"
fi_ls_inc_dist `lssum' "`ls_ld'/singles_indep_wage`ls_imp'-dropped_sample.dta" "L6 adult children, women" "L7 adult children, men" "graphs/ls_income_dist_L6L7_FI.png" "`ls_ld'/ls_estsample_4d.dta"
clear

* ---- (3c) persons whose income does not rise with hours ----
* FI adaptation (2026-10-06, tiinasav): diag_11_ls_flat_income_FI.dta,
* written by labour_supply/do-files_FI/diagnostics/ls_flat_income_diag_FI.do
* (FI master-elast.do runs it after 4d). Each column is shown only when
* the diagnostic found the variable in the estimation samples.
file write `lssum' "<h3 id=flat>Step 14 &middot; (3c) Persons whose household income does not rise with hours</h3>" _n
capture use "$dir_reg_data/diag_11_ls_flat_income_FI.dta", clear
if _rc != 0 | _N == 0 {
    file write `lssum' `"<p class=missing-note>diag_11_ls_flat_income_FI.dta not found in $dir_reg_data (or empty) - FI master-elast.do writes it after 4d (diagnostics/ls_flat_income_diag_FI.do).</p>"' _n
}
else {
    local fl_date = run_date[1]
    local fl_imp = impmethod[1]
    file write `lssum' `"<p class=meta>Diagnostic only. Each person's top-hours alternative (50 h) compared with their zero-hours alternative (couples: partner at zero hours). <b>Flat</b> = household disposable income (hhcon) not above the zero-hours income in any working alternative; <b>partly flat</b> = in some of them; <b>gains</b> = in none. Columns: share of the sample, sex and role in the group; mean change from zero to top hours (EUR per month) in hhcon and in the person's own gross earnings in EUROMOD's input (yem + yse), earnings as EUROMOD counts them (ils_earns), disposable income (ils_dispy), benefits (ils_ben) and taxes (ils_tax); and the shares with no gain in own yem + yse (the earnings construction gave no wage), in ils_earns (EUROMOD does not read the earnings) and in ils_dispy (taxes and withdrawn benefits take the gain), with yivwg missing or zero, working in the chosen alternative and self-employed (les 2). A dash = the variable is not in the sample files. Amber = flat group. Run `fl_date', impmethod `fl_imp'. Person-level file: diag_flat_income_persons.dta in local_data. Source: diag_11_ls_flat_income_FI.dta.</p>"' _n
    local fl_cols "d_hhcon d_yem_yse d_ils_earns d_ils_dispy d_ils_ben d_ils_tax z_d_yem_yse z_d_ils_earns z_d_ils_dispy nowage works selfemp"
    local fl_head ""
    foreach c of local fl_cols {
        local fl_h "`c'"
        if "`c'" == "d_hhcon" local fl_h "&Delta; hhcon"
        if "`c'" == "d_yem_yse" local fl_h "&Delta; yem+yse"
        if "`c'" == "d_ils_earns" local fl_h "&Delta; ils_earns"
        if "`c'" == "d_ils_dispy" local fl_h "&Delta; ils_dispy"
        if "`c'" == "d_ils_ben" local fl_h "&Delta; ils_ben"
        if "`c'" == "d_ils_tax" local fl_h "&Delta; ils_tax"
        if "`c'" == "z_d_yem_yse" local fl_h "No gain yem+yse"
        if "`c'" == "z_d_ils_earns" local fl_h "No gain ils_earns"
        if "`c'" == "z_d_ils_dispy" local fl_h "No gain ils_dispy"
        if "`c'" == "nowage" local fl_h "yivwg 0 or missing"
        if "`c'" == "works" local fl_h "Works"
        if "`c'" == "selfemp" local fl_h "Self-employed"
        local fl_head "`fl_head'<th class=r>`fl_h'</th>"
    }
    file write `lssum' `"<table class=idtest style="max-width:1400px"><thead><tr><th>Sample</th><th>Role</th><th>Sex</th><th>Group</th><th class=r>Persons</th>`fl_head'</tr></thead><tbody>"' _n
    sort sample role sex group
    forvalues i = 1/`=_N' {
        local f_s = sample[`i']
        local f_r = role[`i']
        local f_x = cond(sex[`i'] == 0, "Women", "Men")
        local f_g = cond(group[`i'] == 1, "flat", cond(group[`i'] == 2, "partly flat", "gains"))
        local f_tr = cond(group[`i'] == 1, "<tr class=warn>", "<tr>")
        local f_n = string(n[`i'], "%12.0fc") + " <span class=pct>" + string(100 * n[`i'] / n_all[`i'], "%4.1f") + " %</span>"
        local f_row `"`f_tr'<td>`f_s'</td><td>`f_r'</td><td>`f_x'</td><td>`f_g'</td><td class=r>`f_n'</td>"'
        foreach c of local fl_cols {
            local f_c "&ndash;"
            capture confirm variable `c'
            if _rc == 0 {
                if !missing(`c'[`i']) {
                    if substr("`c'", 1, 2) == "d_" local f_c = string(`c'[`i'], "%12.0fc")
                    else local f_c = string(100 * `c'[`i'], "%5.1f") + " %"
                }
            }
            local f_row `"`f_row'<td class=r>`f_c'</td>"'
        }
        file write `lssum' `"`f_row'</tr>"' _n
    }
    file write `lssum' "</tbody></table>" _n
}
clear

* FI adaptation (2026-11-23, tiinasav): the section of the self-employed's
* observed and hypothetical income (graphs of
* arkisto/do-files_FI/diagnostics/ls_yse_methods_FI.do, 2026-10-13) removed
* at the user's request; the section below shows the same for the employees
* and the self-employed side by side.

* ---- employees and self-employed: observed and hypothetical earnings ----
* FI adaptation (2026-11-23, tiinasav): graph and slopes written by
* labour_supply/do-files_FI/diagnostics/ls_income_obs_hyp_FI.do (FI
* master-elast.do runs it after 4d; user request 2026-11-23): replaces the
* self-employed-only figure of 2026-10-13; employees and self-employed side
* by side, observed earnings annualised.
file write `lssum' "<h3 id=obshyp>Step 14 &middot; Employees and self-employed: observed and hypothetical earnings at the observed hours</h3>" _n
// FI adaptation (2026-12-04, tiinasav): 4.3 -> 4.348, 00A's weeks_per_month that script 1 now uses.
file write `lssum' `"<p class=meta><b>Does the earnings of the hours alternatives rise with hours as the observed earnings do?</b> Each person of the labour supply sample with observed hours above 0, at those hours, unweighted, EUR per month. <span style="color:#2a78d6"><b>a) OBSERVED</b></span>: employment income yem (employees) or the parts of yse (self-employed) in EUROMOD's input data, annualised with the months in work (&times; 12 / liwmy when liwmy is 1-11), as script 1 does for the observed hourly wage. <span style="color:#d9822b"><b>b) HYPOTHETICAL</b></span>: the earnings script 1 gives an hours alternative, here at the person's own hours: the 08 wage yivwg &times; part-time factor &times; hours &times; 4.348. The income differences between the hours alternatives, which the income coefficients are estimated from, come from b. If line b rises clearly more steeply than line a, the model assumes a larger earnings gain from hours than the data shows. The self-employed are out of the estimation (4a-4d); their panel is for comparison. The hours are the interview's (2022), the incomes the income year's (2021).</p>"' _n
if fileexists("$dir_reg_out/graphs/ls_income_obs_hyp_FI.png") {
    file write `lssum' `"<figure style="display:block;max-width:1400px"><img src="graphs/ls_income_obs_hyp_FI.png" alt="Observed and hypothetical earnings at the observed hours, employees and self-employed"><figcaption>Employees and self-employed: a) OBSERVED and b) HYPOTHETICAL monthly earnings against the observed weekly hours (graphs/ls_income_obs_hyp_FI.png)</figcaption></figure>"' _n
}
else file write `lssum' `"<p class=missing-note>graphs/ls_income_obs_hyp_FI.png not found - run diagnostics/ls_income_obs_hyp_FI.do (FI master-elast.do runs it after 4d).</p>"' _n
capture use "$dir_reg_data/diag_11_ls_income_obs_hyp_FI.dta", clear
if _rc == 0 & _N > 0 {
    local oh_date = run_date[1]
    file write `lssum' `"<p class=meta>Least-squares slopes, EUR a month per weekly hour, by worker type and sex; ratio = a / b (1 = the hypothetical earnings rise as fast as the observed). <i>All, 12 months in work</i> = only those in work the whole income year (liwmy 12), whose interview hours fit their income year best. Run `oh_date'. Source: diag_11_ls_income_obs_hyp_FI.dta.</p>"' _n
    file write `lssum' `"<table class=idtest style="max-width:1100px"><thead><tr><th>Worker type</th><th>Sex</th><th class=r>Persons</th><th class=r>Slope a (SE)</th><th class=r>Slope b</th><th class=r>Ratio a / b</th><th class=r>Mean a</th><th class=r>Mean b</th><th class=r>Median a</th><th class=r>Median b</th></tr></thead><tbody>"' _n
    gen byte oh_o = cond(sex == 9, 3, cond(sex == 8, 4, sex + 1))
    sort grp oh_o
    forvalues i = 1/`=_N' {
        local oh_g = cond(grp[`i'] == 1, "Employees", "Self-employed")
        local oh_s = cond(sex[`i'] == 0, "women", cond(sex[`i'] == 1, "men", cond(sex[`i'] == 8, "all, 12 months in work", "<b>all</b>")))
        local oh_row = "<tr><td>`oh_g'</td><td>`oh_s'</td><td class=r>" + string(n[`i'], "%9.0fc") + "</td>"
        if missing(slope_a[`i']) local oh_row "`oh_row'<td class=r>&ndash;</td><td class=r>&ndash;</td><td class=r>&ndash;</td>"
        else local oh_row = "`oh_row'<td class=r>" + string(slope_a[`i'], "%9.1f") + " <span class=pct>(" + string(se_a[`i'], "%9.1f") + ")</span></td><td class=r>" + string(slope_b[`i'], "%9.1f") + "</td><td class=r>" + string(ratio[`i'], "%5.2f") + "</td>"
        foreach v in mean_a mean_b p50_a p50_b {
            if missing(`v'[`i']) local oh_row "`oh_row'<td class=r>&ndash;</td>"
            else local oh_row = "`oh_row'<td class=r>" + string(`v'[`i'], "%12.0fc") + "</td>"
        }
        file write `lssum' `"`oh_row'</tr>"' _n
    }
    file write `lssum' "</tbody></table>" _n
}
clear
* FI adaptation (2026-11-23, tiinasav): medians by hours class (user
* request 2026-11-23), with Statistics Finland's hourly earnings of
* part-time (1-34 h) and full-time (35+ h) employees (00A: ls_wage_ref_pt_*
* / ls_wage_ref_ft_*, StatFin 15ax), scaled to the income year with ati_YYYY.
capture use "$dir_reg_data/diag_11_ls_income_by_hcat_FI.dta", clear
if _rc == 0 & _N > 0 {
    local hc_ry "${ls_wage_ref_year}"
    local hc_iy = substr("${policy_year}", 4, .)
    local hc_k ""
    if "`hc_ry'" != "" & "${ati_`hc_ry'}" != "" & "${ati_`hc_iy'}" != "" local hc_k = ${ati_`hc_iy'} / ${ati_`hc_ry'}
    local hc_ref = ("`hc_k'" != "" & "${ls_wage_ref_ft_med_all}" != "")
    local hc_rnote "Statistics Finland's figures are not shown: ls_wage_ref_ft_* / ls_wage_ref_pt_* or ati_YYYY not set in 00A."
    if `hc_ref' local hc_rnote "<span class=extval-badge>External validation</span><b>StatFin</b> (violet columns): hourly earnings of employees (total earnings per paid hour), part-time for 1-34 h and full-time for 35+ h (StatFin 15ax, Palkkarakenne `hc_ry'), scaled to `hc_iy' by the earnings level index (StatFin 14uu, factor `=string(`hc_k', "%5.3f")'); employer data on paid hours."
    // FI adaptation (2026-12-04, tiinasav): 4.3 -> 4.348, 00A's weeks_per_month that script 1 now uses.
    file write `lssum' `"<p class=meta><b>Medians by hours class</b>, weighted by dwt, at the observed hours. Monthly: a) observed (annualised) and b) hypothetical earnings, EUR a month, and b / a. Hourly: the observed hourly wage a / (hours &times; 4.348) and the wage of the hours alternatives (08 wage &times; part-time factor), EUR an hour, median and 1st decile. The hours alternatives 17 / 37 / 50 h stand for the classes 1-34 / 35-40 / 41+ h: if b / a is far above 1 in a class, the model gives that alternative more earnings than people in it have. `hc_rnote'</p>"' _n
    local hc_rh ""
    if `hc_ref' local hc_rh "<th class=ext>StatFin median</th>"
    local hc_rh10 ""
    if `hc_ref' local hc_rh10 "<th class=ext>StatFin p10</th>"
    file write `lssum' `"<table class=idtest style="max-width:1400px"><thead><tr><th>Worker type</th><th>Sex</th><th>Hours</th><th class=r>Persons</th><th class=r>Median a, &euro;/month</th><th class=r>Median b, &euro;/month</th><th class=r>b / a</th><th class=r>Observed &euro;/h, median</th><th class=r>08 wage &euro;/h, median</th>`hc_rh'<th class=r>Observed &euro;/h, p10</th><th class=r>08 wage &euro;/h, p10</th>`hc_rh10'</tr></thead><tbody>"' _n
    gen byte hc_o = cond(sex == 9, 3, sex + 1)
    sort grp hc_o hcat
    forvalues i = 1/`=_N' {
        local hc_g = cond(grp[`i'] == 1, "Employees", "Self-employed")
        local hc_sx = sex[`i']
        local hc_s = cond(`hc_sx' == 0, "women", cond(`hc_sx' == 1, "men", "<b>all</b>"))
        local hc_sk = cond(`hc_sx' == 0, "women", cond(`hc_sx' == 1, "men", "all"))
        local hc_tr = cond(hcat[`i'] == 1, "<tr class=catstart>", "<tr>")
        local hc_row = "`hc_tr'<td>`hc_g'</td><td>`hc_s'</td><td>" + hlab[`i'] + "</td><td class=r>" + string(n[`i'], "%9.0fc") + "</td>"
        foreach v in med_a med_b {
            if missing(`v'[`i']) local hc_row "`hc_row'<td class=r>&ndash;</td>"
            else local hc_row = "`hc_row'<td class=r>" + string(`v'[`i'], "%12.0fc") + "</td>"
        }
        if missing(med_a[`i'], med_b[`i']) | med_a[`i'] <= 0 local hc_row "`hc_row'<td class=r>&ndash;</td>"
        else local hc_row = "`hc_row'<td class=r>" + string(med_b[`i'] / med_a[`i'], "%5.2f") + "</td>"
        local hc_pf = cond(hcat[`i'] == 1, "pt", "ft")
        foreach q in med p10 {
            foreach v in `q'_ow `q'_bw {
                if missing(`v'[`i']) local hc_row "`hc_row'<td class=r>&ndash;</td>"
                else local hc_row = "`hc_row'<td class=r>" + string(`v'[`i'], "%9.2f") + "</td>"
            }
            if `hc_ref' {
                if grp[`i'] == 1 local hc_row = "`hc_row'<td class=extr>" + string(${ls_wage_ref_`hc_pf'_`q'_`hc_sk'} * `hc_k', "%9.2f") + "</td>"
                else local hc_row "`hc_row'<td class=extr>&ndash;</td>"
            }
        }
        file write `lssum' `"`hc_row'</tr>"' _n
    }
    file write `lssum' "</tbody></table>" _n
}
clear

* ---- (3d) income by hours alternative: box plots ----
* FI adaptation (2026-10-06, tiinasav): graphs written by
* labour_supply/do-files_FI/diagnostics/ls_income_by_alt_box_FI.do (FI
* master-elast.do runs it after 4d); linked with relative paths like the
* other graphs of this report.
file write `lssum' "<h3 id=incbox>Step 14 &middot; (3d) Income by hours alternative, worker type and income type</h3>" _n
file write `lssum' `"<p class=meta><b>Does a person's income rise when they work more hours?</b> <b>HYPOTHETICAL incomes</b>, unlike the section above: every person in every hours alternative, as EUROMOD computes it for that alternative; the earnings are the wage of the hours alternatives &times; the alternative's hours, also in the alternative the person chose (its hours are the representative hours of the observed category, not the observed hours). Rows: employees, self-employed, not working; panels: income types (Gross = yem + yse, Earnings = ils_earns, taxes and contributions, benefits, own and household disposable income); x axis: hours. Rising boxes = income rises with hours; flat boxes = it does not (the self-employed in runs before 2026-10-13, when their income of the hours alternatives did not reach EUROMOD FI - see the section above). L3: men of the couples.</p>"' _n
local bx_n 0
local bx_miss ""
foreach bx in "L1|L1 single women (4a)" "L2|L2 single men (4a)" "L3|L3 couples, men (4c)" "L4|L4 women, partner not flexible (4b)" "L5|L5 men, partner not flexible (4b)" "L6|L6 adult children, women (4d)" "L7|L7 adult children, men (4d)" {
    gettoken bx_t bx_l : bx, parse("|")
    local bx_l = substr("`bx_l'", 2, .)
    local bx_f "graphs/ls_income_box_`bx_t'_FI.png"
    if fileexists("$dir_reg_out/`bx_f'") {
        file write `lssum' `"<figure style="display:block;max-width:1400px"><img src="`bx_f'" alt="`bx_l': income by hours alternative"><figcaption>`bx_l': monthly income by hours alternative, worker type and income type (`bx_f')</figcaption></figure>"' _n
        local ++bx_n
    }
    else local bx_miss "`bx_miss' `bx_f'"
}
if `bx_n' == 0 file write `lssum' `"<p class=missing-note>No box plots found in $dir_reg_out/graphs - run diagnostics/ls_income_by_alt_box_FI.do (FI master-elast.do runs it after 4d).</p>"' _n
else if "`bx_miss'" != "" file write `lssum' `"<p class=wbhint>Not produced yet:`bx_miss'.</p>"' _n

* ---- (3e) imputed and observed wage by chosen hours ----
* FI adaptation (2026-10-06, tiinasav): graphs written by
* labour_supply/do-files_FI/diagnostics/ls_wage_by_hours_box_FI.do (FI
* master-elast.do runs it after 4d).
* FI adaptation (2026-10-12, tiinasav): yivwg is 08_reg_wages_FI.do's wage
* since 2026-10-07; heading and text say so (the graphs' legend still reads
* "Imputed wage yivwg").
file write `lssum' "<h3 id=wagebox>Step 14 &middot; (3e) Wage of the hours alternatives and observed wage by chosen hours</h3>" _n
file write `lssum' `"<p class=meta><b>Does the wage of the hours alternatives separate those who work from those who do not?</b> At each chosen hours level (0, 17, 37, 50) the wage of the hours alternatives yivwg (blue; 08_reg_wages_FI.do's full-time wage, see (3g) - the graphs' legend calls it <i>Imputed wage yivwg</i>) and the observed wage of those working (grey) side by side. Two checks: (1) at 17-50 h the blue boxes should look like the grey ones - the imputation should keep the observed wage differences; (2) those not working (0 h) should not get a higher imputed wage than those working get. If they do, the utility models L1-L7 see that the persons who would gain most from working are the ones who do not work, which pushes the income coefficients to zero or below. Wage and hours need not rise together among the working: a higher hourly wage can also mean fewer hours (the same income with less work). With wage imputation method 2 the working get their observed wage, so the two boxes coincide at 17-50 h: check (1) needs method 1. Subtitle: correlation of chosen hours with each wage among the working. L3: the men of the couples. Medians in the log diag_wage_hours_box.</p>"' _n
local wh_n 0
local wh_miss ""
foreach wh in L1 L2 L3 L4 L5 L6 L7 {
    local wh_f "graphs/ls_wage_hours_box_`wh'_FI.png"
    if fileexists("$dir_reg_out/`wh_f'") {
        file write `lssum' `"<figure style="display:block;max-width:1000px"><img src="`wh_f'" alt="`wh': wage by chosen hours"><figcaption>`wh': imputed and observed wage by chosen hours (`wh_f')</figcaption></figure>"' _n
        local ++wh_n
    }
    else local wh_miss "`wh_miss' `wh_f'"
}
if `wh_n' == 0 file write `lssum' `"<p class=missing-note>No graphs found in $dir_reg_out/graphs - run diagnostics/ls_wage_by_hours_box_FI.do (FI master-elast.do runs it after 4d).</p>"' _n
else if "`wh_miss'" != "" file write `lssum' `"<p class=wbhint>Not produced yet:`wh_miss'.</p>"' _n

* ---- (3f) marginal utility of income by income level and hours ----
* FI adaptation (2026-10-07, tiinasav): graphs written by
* labour_supply/do-files_FI/diagnostics/ls_mu_by_income_FI.do (FI
* master-elast.do runs it after 4d).
file write `lssum' "<h3 id=mui>Step 14 &middot; (3f) Marginal utility of income by income level and hours</h3>" _n
* FI adaptation (2026-10-15, tiinasav): how the marginal utilities are
* derived from the asclogit models, before the graphs (user's text).
file write `lssum' "<ul class=meta>" _n
file write `lssum' `"<li>In theory both marginal utilities should be positive: more income and more leisure are both worth something. The smaller the share of negative values, the better the model meets this condition.</li>"' _n
file write `lssum' `"<li>The estimated utility is a score computed from the income and the leisure of each hours alternative: <i>utility = b<sub>1</sub> &times; income + b<sub>2</sub> &times; income&sup2; + b<sub>3</sub> &times; leisure + b<sub>4</sub> &times; leisure&sup2; + b<sub>5</sub> &times; leisure &times; income + &hellip;</i></li>"' _n
file write `lssum' `"<li>asclogit finds the coefficients b<sub>1</sub> &hellip; b<sub>n</sub> that make the observed choices most likely. A positive b means a positive direction in the graph (e.g. an alternative with a higher income is chosen more often).</li>"' _n
file write `lssum' `"<li>Marginal utility: how much the utility rises for each +100 EUR.</li>"' _n
file write `lssum' `"<li>The marginal utility at a given income (in hundreds of EUR) is the derivative of the utility function at that income and at the leisure of each hours level, because of the leisure &times; income interaction.</li>"' _n
file write `lssum' `"<li>The terms that do not contain income drop out, leaving <i>marginal utility = b<sub>1</sub> + 2b<sub>2</sub> &times; income in hundreds of EUR + b<sub>5</sub> &times; leisure</i>.</li>"' _n
file write `lssum' "</ul>" _n
file write `lssum' `"<p class=meta><b>Is more income worth something to people in the estimated models?</b> y axis: marginal utility of 100 EUR more household disposable income per month; x axis: that income in EUR (since 2026-10-16), the dotted lines marking its 5th, 25th, 50th, 75th and 96th percentile in the model's sample (MU is linear in income, so each line is straight); lines: part-time, full-time and extra hours. Only the income terms of the utility function enter: MU = b(income) + 2 b(income&sup2;) &times; income/100 + b(leisure &times; income) &times; (168 &minus; hours); couples add both partners' leisure &times; income terms, both partners at the same hours level. <b>Interpretation:</b> at normal (full-time) hours MU should be roughly positive over the usual income range - more income is worth something. It may turn negative only at the very top incomes. A line below zero means the model says people would rather have less income, which makes the labour supply responses (elasticities) wrong in sign. MU values in the log diag_mu_income.</p>"' _n
local mu_n 0
local mu_miss ""
foreach mu in L1 L2 L3 L4 L5 L6 L7 {
    local mu_f "graphs/ls_mu_income_`mu'_FI.png"
    if fileexists("$dir_reg_out/`mu_f'") {
        file write `lssum' `"<figure style="display:block;max-width:1000px"><img src="`mu_f'" alt="`mu': marginal utility of income"><figcaption>`mu': marginal utility of income by income percentile and hours (`mu_f')</figcaption></figure>"' _n
        local ++mu_n
    }
    else local mu_miss "`mu_miss' `mu_f'"
}
if `mu_n' == 0 file write `lssum' `"<p class=missing-note>No graphs found in $dir_reg_out/graphs - run diagnostics/ls_mu_by_income_FI.do (FI master-elast.do runs it after 4d).</p>"' _n
else if "`mu_miss'" != "" file write `lssum' `"<p class=wbhint>Not produced yet:`mu_miss'.</p>"' _n
* FI adaptation (2026-10-12, tiinasav): the marginal utility of leisure,
* the same grid (user request); couples have two figures, the man's and
* the woman's leisure (L3m, L3f).
file write `lssum' "<h4 id=mul>Step 14 &middot; (3f) Marginal utility of leisure by income level and hours</h4>" _n
file write `lssum' `"<p class=meta><b>Is more leisure worth something to people in the estimated models?</b> y axis: marginal utility of one more hour of leisure a week; x axis and lines as above. MU = b(leisure) + 2 b(leisure&sup2;) &times; leisure + b(leisure &times; income) &times; income/100, leisure = 168 &minus; hours, as 4a-4d compute it; couples add b(man's &times; woman's leisure) &times; the partner's leisure. <b>Interpretation:</b> it should be positive - more free time is worth something. The income MU above and this one share the leisure &times; income coefficient: in the income figure it is the vertical gap between the hours lines, here the slope along income. With a negative coefficient both fall at high incomes. MU values in the log diag_mu_income.</p>"' _n
local mul_n 0
local mul_miss ""
foreach mu in L1 L2 L3m L3f L4 L5 L6 L7 {
    local mu_f "graphs/ls_mu_leisure_`mu'_FI.png"
    if fileexists("$dir_reg_out/`mu_f'") {
        file write `lssum' `"<figure style="display:block;max-width:1000px"><img src="`mu_f'" alt="`mu': marginal utility of leisure"><figcaption>`mu': marginal utility of leisure by income percentile and hours (`mu_f')</figcaption></figure>"' _n
        local ++mul_n
    }
    else local mul_miss "`mul_miss' `mu_f'"
}
if `mul_n' == 0 file write `lssum' `"<p class=missing-note>No leisure graphs found in $dir_reg_out/graphs - run diagnostics/ls_mu_by_income_FI.do of 2026-10-12 or later (FI master-elast.do runs it after 4d).</p>"' _n
else if "`mul_miss'" != "" file write `lssum' `"<p class=wbhint>Not produced yet:`mul_miss'.</p>"' _n

* ---- (3g) the wage of the hours alternatives: 08_reg_wages_FI.do's wage ----
* FI adaptation (2026-10-07, tiinasav): the wage source of this run
* (ls_wage_source, add_wage08_FI.do in script 1).
* FI adaptation (2026-10-12, tiinasav): FI's wage only (user request: the
* report shows the FI labour supply pipeline). Removed: the comparison
* with script 1's Heckman wage (its median, and the "Test before the
* switch" tables and graph of arkisto/do-files_FI/diagnostics/ls_wage08_compare_FI.do,
* diag_11_ls_wage08_FI.dta). New: the 08 wage's percentiles, when the
* coverage file has them (add_wage08_FI.do of 2026-10-12 or later).
file write `lssum' "<h3 id=wage08>Step 2b &middot; (3g) Wage of the hours alternatives: 08_reg_wages_FI.do's wage equations</h3>" _n
capture use "$dir_reg_data/diag_11_ls_wage_source_FI.dta", clear
local ws_rc = _rc
if "${ls_wage_source}" != "08" {
    file write `lssum' `"<p class=missing-note><b>Wage used in this run:</b> ls_wage_source = ${ls_wage_source} (00A): the hours alternatives use script 1's Heckman wage (PL's imputation), which FI does not use (user decision 2026-10-12). Set ls_wage_source = &quot;08&quot; in 00A_master_conditions_FI.do.</p>"' _n
}
else if `ws_rc' != 0 | _N == 0 {
    file write `lssum' `"<p class=missing-note>diag_11_ls_wage_source_FI.dta not found in $dir_reg_data (or empty) - run the labour supply pipeline's script 1 (add_wage08_FI.do writes it).</p>"' _n
}
else {
    local ws_date = run_date[1]
    file write `lssum' `"<p class=meta><b>Wage used in this run:</b> ls_wage_source = 08 (00A, since 2026-10-07): the hours alternatives use the full-time wage of 08_reg_wages_FI.do's equations as Java computes it (W1fb/W1mb for persons with a wage in the previous panel wave, else W1fa/W1ma; Pt = 0, no random term; ${ls_wage08_wb}), in ${policy_year} prices, and alternatives under ${ls_java_min_hours_ft} hours get 08's part-time factor exp(b_Pt). add_wage08_FI.do stops if anyone in the labour supply sample has no 08 wage (since 2026-10-12). Script 1 run `ws_date'.</p>"' _n
    * FI adaptation (2026-10-07, tiinasav): coverage table - who has no 08
    * wage and why, and how much of the 08 wage rests on an imputed
    * previous wage or imputed health (add_wage08_FI.do's counts; user
    * request 2026-10-07).
    capture confirm variable n_nopan n_edu n_oth n_eqb n_l1obs n_l1pan n_l1hd n_dheimp
    if _rc != 0 {
        file write `lssum' `"<p class=missing-note>Coverage by reason not in diag_11_ls_wage_source_FI.dta - re-run labour supply script 1 (add_wage08_FI.do of 2026-10-07 or later).</p>"' _n
    }
    else {
        file write `lssum' `"<p class=meta><b>Coverage of the 08 wage: how much rests on imputation.</b> Labour supply sample (flexible persons). <i>No 08 wage</i>, by reason: the person is not in 08's data of panel wave ${ls_health_panel_year} (households with no member in the wave were dropped already, so these are persons whose own record is missing); in education (deh_c4 not 1-3, which 08's wage equations exclude); another regressor missing. add_wage08_FI.do stops the run if any of the three is above zero, so after a complete run they are 0. Shares of the sample. <i>Of the 08 wage</i>: with a previous wave's wage = equation W1fb/W1mb, the rest W1fa/W1ma; the previous wage's source from 02_create_variables_FI.do's flags (observed = next wave's earnings over the wave's hours; panel-filled = 02's rules from neighbouring waves, including the last resort with the income year's earnings over the interview year's hours; hot deck = a donor's wage); health imputed = the panel's imputation of PH010, i.e. not the household's selected respondent. Shares of the 08-wage persons, the previous wage's sources of those with one.</p>"' _n
        file write `lssum' `"<table class=idtest style="max-width:1400px"><thead><tr><th>Sex</th><th class=r>Sample</th><th class=r>08 wage</th><th class=r>No 08 wage: not in wave</th><th class=r>No 08 wage: in education</th><th class=r>No 08 wage: regressor missing</th><th class=r>With previous wage (W1fb/W1mb)</th><th class=r>Previous wage observed</th><th class=r>Previous wage panel-filled</th><th class=r>Previous wage hot deck</th><th class=r>Health imputed</th></tr></thead><tbody>"' _n
        foreach v in n n08 n_nopan n_edu n_oth n_eqb n_l1obs n_l1pan n_l1hd n_dheimp {
            quietly summarize `v'
            local cv_t_`v' = r(sum)
        }
        forvalues i = 1/`=_N + 1' {
            if `i' <= _N {
                local cv_sx = cond(dgn[`i'] == 0, "Women", "Men")
                foreach v in n n08 n_nopan n_edu n_oth n_eqb n_l1obs n_l1pan n_l1hd n_dheimp {
                    local cv_`v' = `v'[`i']
                }
            }
            else {
                local cv_sx "<b>All</b>"
                foreach v in n n08 n_nopan n_edu n_oth n_eqb n_l1obs n_l1pan n_l1hd n_dheimp {
                    local cv_`v' = `cv_t_`v''
                }
            }
            local cv_row = "<tr><td>`cv_sx'</td><td class=r>" + string(`cv_n', "%9.0fc") + "</td>"
            foreach v in n08 n_nopan n_edu n_oth {
                local cv_cls "r"
                if "`v'" != "n08" & `cv_`v'' > 0 local cv_cls "rz"
                local cv_row = "`cv_row'<td class=`cv_cls'>" + string(`cv_`v'', "%9.0fc") + " <span class=pct>(" + string(100 * `cv_`v'' / max(`cv_n', 1), "%4.1f") + " %)</span></td>"
            }
            foreach v in n_eqb n_dheimp {
                local cv_s_`v' = string(`cv_`v'', "%9.0fc") + " <span class=pct>(" + string(100 * `cv_`v'' / max(`cv_n08', 1), "%4.1f") + " %)</span>"
            }
            local cv_row "`cv_row'<td class=r>`cv_s_n_eqb'</td>"
            foreach v in n_l1obs n_l1pan n_l1hd {
                local cv_row = "`cv_row'<td class=r>" + string(`cv_`v'', "%9.0fc") + " <span class=pct>(" + string(100 * `cv_`v'' / max(`cv_n_eqb', 1), "%4.1f") + " %)</span></td>"
            }
            file write `lssum' `"`cv_row'<td class=r>`cv_s_n_dheimp'</td></tr>"' _n
        }
        file write `lssum' "</tbody></table>" _n
    }
    * FI adaptation (2026-10-12, tiinasav): distribution of the 08 wage in
    * the labour supply sample (p10_08 ... p90_08, add_wage08_FI.do of
    * 2026-10-12 or later; p50_08 alone in an older file).
    capture confirm variable p10_08 p25_08 p50_08 p75_08 p90_08
    if _rc != 0 {
        file write `lssum' `"<p class=missing-note>Percentiles of the 08 wage not in diag_11_ls_wage_source_FI.dta - re-run labour supply script 1 (add_wage08_FI.do of 2026-10-12 or later).</p>"' _n
    }
    else {
        * FI adaptation (2026-10-13, tiinasav): the observed hourly wage of
        * the workers on the row below each sex (diag_11_ls_wage_pred_FI.dta,
        * script 1: grp all, wvar temp_obs_wage) - the level comparison the
        * report showed until 2026-10-12 in the Heckman section's observed
        * and predicted wage table, which went out with that section.
        local ob_ok 0
        preserve
        capture use "$dir_reg_data/diag_11_ls_wage_pred_FI.dta", clear
        if _rc == 0 {
            capture confirm variable dgn grp wvar n p10 p25 p50 p75 p90
            if _rc == 0 {
                quietly keep if grp == "all" & wvar == "temp_obs_wage"
                forvalues i = 1/`=_N' {
                    local ob_g = dgn[`i']
                    local ob_n`ob_g' = n[`i']
                    foreach p in 10 25 50 75 90 {
                        local ob_p`p'_`ob_g' = p`p'[`i']
                    }
                    local ob_ok 1
                }
            }
        }
        restore
        local ob_txt " The observed wage is not available: diag_11_ls_wage_pred_FI.dta (script 1) not found or without the observed wage."
        // FI adaptation (2026-12-04, tiinasav): 4.3 -> 4.348, 00A's weeks_per_month that script 1 now uses.
        if `ob_ok' local ob_txt " Grey rows: the observed hourly wage of the workers of the same sample for comparison of the level - monthly earnings (yem + yse, scaled to a full year by the months worked) over monthly hours (lhw &times; 4.348), the input data's income year, after the cut points of the observed wage (section Step 2 above). The 08 wage covers the non-workers too, so a lower 08 median is expected if those not working would earn less. Source: diag_11_ls_wage_pred_FI.dta."
        file write `lssum' `"<p class=meta><b>The 08 wage in the labour supply sample</b> (persons with the 08 wage): full-time hourly wage, EUR per hour in ${policy_year} prices, before the part-time factor; unweighted.`ob_txt'</p>"' _n
        file write `lssum' `"<table class=idtest style="max-width:900px"><thead><tr><th>Sex</th><th>Wage</th><th class=r>Persons</th><th class=r>p10</th><th class=r>p25</th><th class=r>Median</th><th class=r>p75</th><th class=r>p90</th></tr></thead><tbody>"' _n
        forvalues i = 1/`=_N' {
            local wd_g = dgn[`i']
            local wd_sx = cond(`wd_g' == 0, "Women", "Men")
            local wd_row = "<tr><td>`wd_sx'</td><td>08 wage</td><td class=r>" + string(n08[`i'], "%9.0fc") + "</td>"
            foreach p in 10 25 50 75 90 {
                local wd_row = "`wd_row'<td class=r>" + string(p`p'_08[`i'], "%5.1f") + "</td>"
            }
            file write `lssum' `"`wd_row'</tr>"' _n
            if "`ob_n`wd_g''" != "" {
                local wd_row = "<tr class=pct><td></td><td>observed, workers</td><td class=r>" + string(`ob_n`wd_g'', "%9.0fc") + "</td>"
                foreach p in 10 25 50 75 90 {
                    local wd_row = "`wd_row'<td class=r>" + string(`ob_p`p'_`wd_g'', "%5.1f") + "</td>"
                }
                file write `lssum' `"`wd_row'</tr>"' _n
            }
        }
        file write `lssum' "</tbody></table>" _n
    }
}
clear

* ---- (4) coefficients ----
file write `lssum' "<h3 id=coef>Steps 10&ndash;13 &middot; (4) Coefficients by sheet</h3>" _n
file write `lssum' `"<p class=meta>Coefficient, standard error and z for each regressor, read from reg_labourSupplyUtility.xlsx: SE = square root of the regressor's own variance in the sheet's covariance block, z = b / SE. Rows with |z| &gt; 1.96 are highlighted - blue for a significant positive coefficient, red for a significant negative one. Each table is followed by a bar chart of its coefficients and an FI-vs-PL z-value comparison chart (PL's deployed input/PL/reg_labourSupplyUtility.xlsx; both files use the names Java reads, so every regressor is matched).</p>"' _n
file write `lssum' "<details><summary>Regressors</summary><ul>" _n
file write `lssum' `"<li><b>IncomeDiv100 / IncomeSqDiv10000</b> - household monthly disposable income of the alternative (EUROMOD) / 100, and its square / 10000.</li>"' _n
file write `lssum' `"<li><b>MaleLeisure, FemaleLeisure / ...Sq</b> - 168 minus the alternative's weekly hours, and its square; <b>..._IncomeDiv100</b> = leisure &times; income / 100; <b>MaleLeisure_FemaleLeisure</b> (Couples) = the partners' leisure multiplied.</li>"' _n
file write `lssum' `"<li><b>Hrs_40plus_Male, Hrs_40plus_Female</b> - the alternative is in hours category 2 or 3 (35+ hours). In the SingleDep and SingleAC models each sex has its own term (4b and 4d, option c); each sheet carries its own sex's.</li>"' _n
* FI adaptation (2026-12-01, tiinasav): the child terms (00A's ls_child_terms)
* FI adaptation (2026-12-03, tiinasav): only in L3 (user decision 2026-12-03)
* FI adaptation (2026-12-08, tiinasav): the woman's copied onto L1 and L4 by
* script 4e (00A's ls_child_copy; user decision 2026-12-08)
file write `lssum' `"<li><b>FemaleLeisure_YoungestChild0-2, MaleLeisure_YoungestChild0-2</b> - estimated in Couples (L3) only: leisure &times; 1[the youngest own or partner's child is aged 0 / 1 / 2 at the interview]; with ls_child_terms = 1 both partners' (six rows), with 2 the woman's only (three rows), with 0 none. With ls_child_copy = 1 (00A) script 4e copies the woman's three rows as they are onto Single_female (L1) and SingleDep_Females (L4): L3's coefficients and variances, and covariance 0 with the other rows, which 4a and 4b estimated without them. A missing row is 0 in Java (BenefitUnit.java).</li>"' _n
file write `lssum' `"<li><b>Liwwh_..., LiwwhSq_...</b> - work history in years, and its square, interacted with the alternative (asclogit casevars with nocons, in place of alternative-specific constants). The suffix codes the alternative as BenefitUnit.java reads it: for singles 1-3 = the woman's hours category and 10 / 20 / 30 = the man's; with Male_ / Female_ the first digit is the man's category and the second the woman's (0 = zero hours).</li>"' _n
file write `lssum' "</ul></details>" _n
write_ls_sheet_section `lssum' Single_female       "L1 single women"                               "`ls_new_wb'"
write_ls_sheet_section `lssum' Single_male         "L2 single men"                                 "`ls_new_wb'"
write_ls_sheet_section `lssum' SingleDep_Females   "L4 women, partner not flexible"                "`ls_new_wb'"
write_ls_sheet_section `lssum' SingleDep_Males     "L5 men, partner not flexible"                  "`ls_new_wb'"
write_ls_sheet_section `lssum' Couples             "L3 couples, both partners flexible"            "`ls_new_wb'"
write_ls_sheet_section `lssum' SingleAC_Females    "L6 adult children, women"                      "`ls_new_wb'"
write_ls_sheet_section `lssum' SingleAC_Males      "L7 adult children, men"                        "`ls_new_wb'"
clear

file write `lssum' "</body></html>" _n
file close `lssum'

display as text "11B_reg_labour_supply_summary_FI.do: wrote `outfile'"

* FI adaptation (2026-11-24, tiinasav): refresh the tabbed index.html, as
* the other 0XB reports do (user report 2026-11-24: the index showed an
* older version of this report). Wrapped in capture so a failure here
* cannot make the report above look like a failed run.
capture noisily do "$dir_scripts/index_FI.do"
if _rc != 0 {
    display as error "WARNING: index_FI.do refresh failed (rc=" _rc ") - labour_supply_summary_FI.html was saved; index.html was not refreshed this run."
}
