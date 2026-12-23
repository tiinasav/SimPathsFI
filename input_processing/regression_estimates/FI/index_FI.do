/*******************************************************************************
* PROJECT:          SimPathsFI
* DO-FILE NAME:     index_FI.do
* DESCRIPTION:      Builds index.html - a tabbed landing page for
*                    regression_estimates/FI, sitting alongside the
*                    per-script summary reports (01B-14B) in $dir_reg_out. Each
*                    tab embeds one script's own *_summary_FI.html via
*                    <iframe> rather than duplicating its content.
*
* OUTPUT:           index.html (open in any browser)
*
* AUTHORS:          Tiina Sävilammi
* LAST UPDATE:      December 2026 TS
********************************************************************************
* HOW TO RUN
* ----------
* Option A - automatically, at the end of EVERY 01B-14B summary script
*   (each one calls this file last, after writing its own report) - so
*   index.html always reflects whichever *_summary_FI.html files exist on
*   disk at that moment, no matter which script last ran. Same fix as
*   data_construction/FI's own index_FI.do (see that file's own STATUS
*   note on why this must be its own lightweight do-file rather than living
*   inside just one summary script).
*
* Option B - standalone, any time during development:
*   Run 00_master_regression_estimates_FI.do's directory-setup section and
*   00A_master_conditions_FI.do first in this Stata session (sets
*   dir_reg_out/country), then run this file directly. The CONFIGURATION section
*   below checks these globals are present and stops with a clear error if
*   not.
*******************************************************************************/


/* ============================================================
   CONFIGURATION
   ============================================================ */
local missing_globals ""
if "${dir_reg_out}"  == "" local missing_globals "`missing_globals' dir_reg_out"
if "${country}" == "" local missing_globals "`missing_globals' country"

if `"`missing_globals'"' != "" {
    display as error "ERROR: required global(s) not set:`missing_globals'"
    display as error "Run 00_master_regression_estimates_FI.do first (it sets dir_reg_out and calls 00A_master_conditions_FI.do, which sets country) - or at least set these globals yourself - then re-run this file."
    exit 198
}

local work_path "${dir_reg_out}"
local cc        "${country}"

local ts = c(current_date) + " " + c(current_time)
* FI adaptation (2026-11-24, tiinasav): a version stamp for the iframe links
* below (user report 2026-11-24: a tab showed an older report). The link
* is the plain file name, so the tab always loads the current file on disk,
* but a browser may keep the previous copy in its cache; "?v=<stamp>" makes
* each rebuilt index.html ask for the file afresh (a query string is
* ignored when the browser looks up a local file).
local vts = string(clock("`c(current_date)' `c(current_time)'", "DMYhms"), "%15.0f")


/* ============================================================
   WRITE INDEX.HTML
   ============================================================ */
local idxfile "`work_path'/index.html"

* Tab number, HTML filename, and button label for each of the ten
* per-script summary reports.
local html01fname "education_summary_`cc'.html"
local html02fname "leave_parental_home_summary_`cc'.html"
local html03fname "partnership_summary_`cc'.html"
local html04fname "fertility_summary_`cc'.html"
local html05fname "health_summary_`cc'.html"
local html06fname "home_ownership_summary_`cc'.html"
local html07fname "retirement_summary_`cc'.html"
local html08fname "wages_summary_`cc'.html"
local html09fname "income_summary_`cc'.html"
local html10fname "parametric_matching_summary_`cc'.html"
local html11fname "labour_supply_summary_`cc'.html"
* FI adaptation (2026-10-20, tiinasav): wellbeing models 12-14 (UK ports).
local html12fname "financial_distress_summary_`cc'.html"
local html13fname "health_wellbeing_summary_`cc'.html"
local html14fname "h1_exposures_summary_`cc'.html"

local label00 "Overview: Models"
local label01 "01: Education"
local label02 "02: Leave parental home"
local label03 "03: Partnership"
local label04 "04: Fertility"
local label05 "05: Health"
local label06 "06: Home ownership"
local label07 "07: Retirement"
local label08 "08: Wages"
local label09 "09: Income"
local label10 "10: Partner matching"
local label11 "11: Labour supply"
local label12 "12: Financial distress"
local label13 "13: Life satisfaction"
local label14 "14: Extended health"

local parent01 "01_reg_education_${cc}.do (or 01B_reg_education_summary_FI.do)"
local parent02 "02_reg_leave_parental_home_${cc}.do (or 02B_reg_leave_parental_home_summary_FI.do)"
local parent03 "03_reg_partnership_${cc}.do (or 03B_reg_partnership_summary_FI.do)"
local parent04 "04_reg_fertility_${cc}.do (or 04B_reg_fertility_summary_FI.do)"
local parent05 "05_reg_health_${cc}.do (or 05B_reg_health_summary_FI.do)"
local parent06 "06_reg_home_ownership_${cc}.do (or 06B_reg_home_ownership_summary_FI.do)"
local parent07 "07_reg_retirement_${cc}.do (or 07B_reg_retirement_summary_FI.do)"
local parent08 "08_reg_wages_${cc}.do (or 08B_reg_wages_summary_FI.do)"
local parent09 "09_reg_income_${cc}.do (or 09B_reg_income_summary_FI.do)"
local parent10 "10_parametric_matching_process_${cc}.do (or 10B_parametric_matching_process_summary_FI.do)"
* FI adaptation (2026-08-24, tiinasav): "11" added, at the user's request,
* once 11_reg_labour_supply_FI.do gained real diag_11_*.dta output for its
* own *B summary to read (PARTS A-B).
* FI adaptation (2026-09-17, tiinasav): PART C (the 7 asclogit models) is
* now implemented and 11B's own summary report covers it (effect-size
* tables/charts per sheet, FI-vs-PL comparison) - but it is still UNTESTED
* against real data (no EUROMOD/Stata access in the environment that wrote
* it). Deliberately still NOT added to tab "00"'s static Models-overview
* roster table below, which documents estimated (and at least run-checked)
* models, not an as-yet-unvalidated first draft - revisit once a real run
* has confirmed PART C actually produces reg_labourSupplyUtility.xlsx as
* intended.
* FI adaptation (2026-09-30, tiinasav): the old 11_reg_labour_supply_FI.do
* was removed; the labour supply pipeline (labour_supply/do-files_FI/,
* master FI master-elast.do) estimates the model and runs 11B at its end.
local parent11 "labour_supply/do-files_FI/FI master-elast.do (or 11B_reg_labour_supply_summary_FI.do)"
local parent12 "12_reg_financial_distress_${cc}.do (or 12B_reg_financial_distress_summary_FI.do)"
local parent13 "13_reg_health_wellbeing_${cc}.do (or 13B_reg_health_wellbeing_summary_FI.do)"
local parent14 "14_reg_health_h1_exposures_${cc}.do (or 14B_reg_health_h1_exposures_summary_FI.do)"

* FI adaptation (2026-08-04, tiinasav): "00" is the new first tab (Models
* overview, at the user's request) - its content is written inline below,
* not embedded via <iframe src=...> like 01-10, so it has no html00fname/
* parent00 local (nothing to check fileexists() against).
local script_num "00 01 02 03 04 05 06 07 08 09 10 11 12 13 14"

capture file close idx
if fileexists("`idxfile'") shell rm "`idxfile'"

tempname idx
file open `idx' using "`idxfile'", write replace

file write `idx' `"<!DOCTYPE html><html lang=en><head><meta charset=utf-8>"' _n
file write `idx' `"<title>SimPathsFI Regression Estimates Summary</title>"' _n
* Favicon and banner styling mirror data_construction/FI/index_FI.do's own
* (see that file's inline notes for the colour/logo rationale) - same
* visual identity across both index pages.
file write `idx' `"<link rel=icon type=image/svg+xml href="data:image/svg+xml,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 32 32'><circle cx='16' cy='10' r='6.5' fill='%230055a4'/><path d='M5 30 C5 19 10 15 16 15 C22 15 27 19 27 30 Z' fill='%230055a4'/></svg>">"' _n
file write `idx' "<style>" _n
file write `idx' "body{font-family:system-ui,-apple-system,Segoe UI,Roboto,sans-serif;margin:0;padding:1.2rem 1.5rem;color:#212529;background:#fff}" _n
file write `idx' "h1{font-size:1.3rem;margin:0 0 1rem}" _n
file write `idx' ".meta{font-size:12px;color:#555;max-width:900px}" _n
file write `idx' ".tabs{display:flex;flex-wrap:wrap;gap:.3rem;border-bottom:2px solid #dee2e6;margin-bottom:1rem}" _n
file write `idx' ".tab-btn{padding:.5rem 1rem;cursor:pointer;border:none;background:none;font-size:13px;font-weight:600;color:#555;border-bottom:3px solid transparent}" _n
file write `idx' ".tab-btn.active{color:#1d4ed8;border-bottom:3px solid #1d4ed8}" _n
file write `idx' ".tab-btn:hover{color:#1d4ed8}" _n
file write `idx' ".tab-content{display:none}" _n
file write `idx' ".tab-content.active{display:block}" _n
file write `idx' "iframe{width:100%;height:82vh;border:1px solid #dee2e6;border-radius:4px}" _n
file write `idx' ".missing-note{color:#c0392b;font-size:13px}" _n
* FI adaptation (2026-08-04, tiinasav): table/badge CSS for the new "Models
* overview" tab (t00) - this is the first index_FI.do tab whose own content
* is written directly into index.html rather than embedded via <iframe
* src=...>, since it aggregates facts across all ten scripts rather than
* showing one script's own already-rendered report. Table/th/td rules
* mirror every *B_..._summary_FI.do's own CSS (e.g.
* 01B_reg_education_summary_FI.do) for visual consistency across tabs.
file write `idx' "h2{font-size:1.05rem;margin:1.2rem 0 .5rem}" _n
file write `idx' "table{border-collapse:collapse;font-size:12px;width:100%;table-layout:fixed;margin-bottom:1.4rem}" _n
file write `idx' "th,td{padding:5px 8px;border:1px solid #dee2e6;text-align:left;vertical-align:top;word-wrap:break-word}" _n
file write `idx' "th{background:#2c3e50;color:#fff;font-weight:500}" _n
file write `idx' "col.narrow{width:90px} col.wide{width:auto}" _n
file write `idx' ".badge{display:inline-block;padding:.15rem .5rem;border-radius:4px;font-size:11px;font-weight:600;white-space:nowrap}" _n
file write `idx' ".badge-model{background:#e0e7ff;color:#3730a3}" _n
file write `idx' ".banner{position:relative;overflow:hidden;border-radius:10px;margin:-1.2rem -1.5rem 1.5rem;padding:1.3rem 1.7rem;background:linear-gradient(115deg,#fff7ed 0%,#f9e6eb 20%,#f6e4f0 40%,#efe7f4 60%,#e9eaf8 80%,#dfe9f8 100%);color:#1e293b;display:flex;align-items:center;justify-content:space-between;gap:1rem;box-shadow:0 1px 3px rgba(0,0,0,.08);border:1px solid #f0e4d3}" _n
file write `idx' ".banner-left{display:flex;align-items:center;gap:1.1rem}" _n
file write `idx' ".banner-people{flex-shrink:0;height:64px;width:auto;display:block}" _n
file write `idx' ".banner-title{font-size:1.6rem;font-weight:700;letter-spacing:.01em;margin:0;line-height:1.15;color:#1e293b}" _n
file write `idx' ".banner-title .fi{color:#0055a4;font-weight:600}" _n
file write `idx' ".banner-sub{display:block;font-size:.68rem;font-weight:600;color:#64748b;letter-spacing:.09em;text-transform:uppercase;margin-top:.2rem}" _n
file write `idx' ".banner-flag{flex-shrink:0;border-radius:3px;overflow:hidden;box-shadow:0 1px 4px rgba(0,0,0,.18);border:1px solid rgba(0,0,0,.08)}" _n
file write `idx' "</style>" _n
file write `idx' "<script>" _n
file write `idx' "function showTab(id){" _n
file write `idx' "  document.querySelectorAll('.tab-content').forEach(function(el){el.classList.remove('active')});" _n
file write `idx' "  document.querySelectorAll('.tab-btn').forEach(function(el){el.classList.remove('active')});" _n
file write `idx' "  document.getElementById(id).classList.add('active');" _n
file write `idx' "  document.getElementById('btn-'+id).classList.add('active');" _n
file write `idx' "}" _n
file write `idx' "</script>" _n
file write `idx' "</head><body>" _n

file write `idx' "<div class=banner>" _n
file write `idx' "<div class=banner-left>" _n
* Reuses the same logo file as data_construction/FI/index_FI.do
* (input_processing/simpaths_logo.png). Unlike that index.html - which
* sits directly in $dir_work alongside the logo - this one is written two
* levels deeper ($dir_reg_out = $dir_work/regression_estimates/FI), so the
* relative path must climb back up two directories, not just reference the
* bare filename (see CLAUDE.md's own note on why these paths must stay
* relative rather than absolute).
file write `idx' `"<img class=banner-people src="../../simpaths_logo.png" alt="SimPaths">"' _n
file write `idx' `"<h1 class=banner-title>SimPaths<span class=fi>FI</span><span class=banner-sub>Regression Estimates Summary</span></h1>"' _n
file write `idx' "</div>" _n
file write `idx' `"<svg class=banner-flag width=60 height=36.7 viewBox="0 0 18 11" role="img" aria-label="Suomen lippu">"' _n
file write `idx' `"<rect width="18" height="11" fill="#fff"/><rect x="5" width="3" height="11" fill="#0055a4"/><rect y="4" width="18" height="3" fill="#0055a4"/>"' _n
file write `idx' "</svg>" _n
file write `idx' "</div>" _n
file write `idx' `"<p class=meta>Generated: `ts'. The first tab is a cross-script roster of every model produced, plus SimPaths-focused guidance on what to check per model family. Each remaining tab is that script's own standalone summary report - overview of what it estimates, model spec/fit/stability table, and diagnostic graphs.</p>"' _n

file write `idx' `"<div class=tabs>"' _n
local first_tab 1
foreach num of local script_num {
    local activecls ""
    if `first_tab' == 1 local activecls " active"
    file write `idx' `"<button class="tab-btn`activecls'" id=btn-t`num' onclick="showTab('t`num'')">`label`num''</button>"' _n
    local first_tab 0
}
file write `idx' "</div>" _n

local first_tab 1
foreach num of local script_num {
    local activecls ""
    if `first_tab' == 1 local activecls " active"
    file write `idx' `"<div class="tab-content`activecls'" id=t`num'>"' _n

    if "`num'" == "00" {
        * FI adaptation (2026-08-04, tiinasav): "Models overview" tab, at the
        * user's request - a single roster of every model the ten
        * regression_estimates/FI scripts produce (script, process, model
        * type, outcome variable, SimPaths role), plus a second table
        * answering "what's actually worth checking in these results" per
        * model family, focused on what matters for a model that feeds a
        * microsimulation rather than one reported for its own sake (not
        * textbook significance testing - does what this model produces
        * look plausible once it drives simulated behaviour for 20+ years?).
        * Written directly here (not per-script) since the guidance is the
        * same within a model family regardless of which script uses it, and
        * keeping it in one place avoids nine near-duplicate copies. Static
        * content - does not depend on any diag_*.dta file, so it always
        * renders even before any script has been run.
        file write `idx' "<h2>What SimPaths regressions produce</h2>" _n
        file write `idx' `"<p class=meta>One row per model estimated across the regression_estimates/FI scripts (01-14) - what it predicts, the reg_*.xlsx workbook (and sheet) that model's own coefficients are written to, and what SimPaths uses it for during the simulation. See each script's own tab for full spec/fit/stability detail.</p>"' _n
        * FI adaptation (2026-08-06, tiinasav): "Output file (sheet)" column
        * added at the user's request - each entry is exactly which
        * reg_*.xlsx (and sheet within it) Parameters.java's own
        * resolveCountryFile() calls read at runtime (cross-checked against
        * src/main/java/simpaths/data/Parameters.java directly, not just this
        * pipeline's own putexcel targets), so this is what SimPaths actually
        * uses as input - not merely what this pipeline happens to produce.
        * reg_RMSE.xlsx and reg_employmentSelection.xlsx are also genuine
        * SimPaths inputs (both are read via resolveCountryFile(), same as
        * every reg_*.xlsx here), not just internal diagnostics, despite
        * "RMSE" sounding like one. ParametricMatching is the one exception
        * to the "no renaming needed" copy step described in
        * "Getting these results into SimPaths" below - flagged there.
        * FI adaptation (2026-08-06, tiinasav): switched this colgroup from
        * the shared col.narrow(90px)/col.wide(auto) classes to explicit
        * per-column percentage widths, at the user's request - the generic
        * 90px "narrow" was too tight for this table's own content
        * (xlsx filenames wrapping mid-word in "Output file (sheet)", "02:
        * Leave parental home" wrapping across three lines in "Script"),
        * while "Model type" (just a short badge) had spare unused width.
        * Scoped to only this table's own colgroup - the shared classes
        * themselves, and the "What to check" table below that still uses
        * them, are untouched.
        file write `idx' `"<table><colgroup><col style="width:10%"><col style="width:9%"><col style="width:10%"><col style="width:17%"><col style="width:22%"><col style="width:32%"></colgroup>"' _n
        file write `idx' `"<thead><tr><th>Script</th><th>Process</th><th>Model type</th><th>Outcome variable</th><th>Output file (sheet)</th><th>Used in SimPaths for</th></tr></thead><tbody>"' _n
        file write `idx' `"<tr><td>01: Education</td><td>E1a</td><td><span class="badge badge-model">probit</span></td><td>dst (remains in education)</td><td class=mono>reg_education.xlsx (E1a)</td><td>Whether a simulated person aged 16-29 stays in education this year</td></tr>"' _n
        file write `idx' `"<tr><td>01: Education</td><td>E1b</td><td><span class="badge badge-model">probit</span></td><td>der (returns to education)</td><td class=mono>reg_education.xlsx (E1b)</td><td>Whether a simulated person returns to education after having left it</td></tr>"' _n
        file write `idx' `"<tr><td>01: Education</td><td>E2a</td><td><span class="badge badge-model">gologit2</span></td><td>deh_c3_recoded (education level)</td><td class=mono>reg_education.xlsx (E2a)</td><td>Final education level (Low/Medium/High) assigned when a simulated person exits education</td></tr>"' _n
        file write `idx' `"<tr><td>02: Leave parental home</td><td>P1</td><td><span class="badge badge-model">probit</span></td><td>dlftphm</td><td class=mono>reg_leave_parental_home.xlsx (P1)</td><td>Whether a simulated adult child leaves the parental home this year</td></tr>"' _n
        file write `idx' `"<tr><td>03: Partnership</td><td>U1</td><td><span class="badge badge-model">probit</span></td><td>dcpen</td><td class=mono>reg_partnership.xlsx (U1)</td><td>Whether a simulated single person enters a partnership this year</td></tr>"' _n
        file write `idx' `"<tr><td>03: Partnership</td><td>U2</td><td><span class="badge badge-model">probit</span></td><td>dcpex</td><td class=mono>reg_partnership.xlsx (U2)</td><td>Whether a simulated partnership dissolves this year</td></tr>"' _n
        file write `idx' `"<tr><td>04: Fertility</td><td>F1</td><td><span class="badge badge-model">probit</span></td><td>dchpd</td><td class=mono>reg_fertility.xlsx (F1)</td><td>Whether a simulated woman has a child this year</td></tr>"' _n
        file write `idx' `"<tr><td>05: Health</td><td>H1</td><td><span class="badge badge-model">gologit2</span></td><td>dhe (self-rated health)</td><td class=mono>reg_health.xlsx (H1)</td><td>Simulated person's self-rated health category this year</td></tr>"' _n
        file write `idx' `"<tr><td>05: Health</td><td>H2</td><td><span class="badge badge-model">probit</span></td><td>dlltsd</td><td class=mono>reg_health.xlsx (H2)</td><td>Whether a simulated person has a limiting long-standing illness/disability</td></tr>"' _n
        file write `idx' `"<tr><td>06: Home ownership</td><td>HO1</td><td><span class="badge badge-model">probit</span></td><td>dhh_owned_ind</td><td class=mono>reg_home_ownership.xlsx (HO1)</td><td>Whether a simulated benefit unit owns its home</td></tr>"' _n
        file write `idx' `"<tr><td>07: Retirement</td><td>R1a</td><td><span class="badge badge-model">probit</span></td><td>drtren (single)</td><td class=mono>reg_retirement.xlsx (R1a)</td><td>Whether a simulated single person aged 50+ retires this year</td></tr>"' _n
        file write `idx' `"<tr><td>07: Retirement</td><td>R1b</td><td><span class="badge badge-model">probit</span></td><td>drtren (partnered)</td><td class=mono>reg_retirement.xlsx (R1b)</td><td>Whether a simulated partnered person aged 50+ retires this year</td></tr>"' _n
        file write `idx' `"<tr><td>08: Wages</td><td>W1fa</td><td><span class="badge badge-model">heckman twostep</span></td><td>lwage_hour + selection</td><td class=mono>reg_wages.xlsx (W1fa); reg_employmentSelection.xlsx (W1fa-sel); reg_RMSE.xlsx</td><td>Potential hourly wage, women not employed last period (with employment-selection correction)</td></tr>"' _n
        file write `idx' `"<tr><td>08: Wages</td><td>W1ma</td><td><span class="badge badge-model">heckman twostep</span></td><td>lwage_hour + selection</td><td class=mono>reg_wages.xlsx (W1ma); reg_employmentSelection.xlsx (W1ma-sel); reg_RMSE.xlsx</td><td>Potential hourly wage, men not employed last period (with employment-selection correction)</td></tr>"' _n
        file write `idx' `"<tr><td>08: Wages</td><td>W1fb</td><td><span class="badge badge-model">heckman twostep</span></td><td>lwage_hour + selection</td><td class=mono>reg_wages.xlsx (W1fb); reg_employmentSelection.xlsx (W1fb-sel); reg_RMSE.xlsx</td><td>Potential hourly wage, women employed last period (with employment-selection correction)</td></tr>"' _n
        file write `idx' `"<tr><td>08: Wages</td><td>W1mb</td><td><span class="badge badge-model">heckman twostep</span></td><td>lwage_hour + selection</td><td class=mono>reg_wages.xlsx (W1mb); reg_employmentSelection.xlsx (W1mb-sel); reg_RMSE.xlsx</td><td>Potential hourly wage, men employed last period (with employment-selection correction)</td></tr>"' _n
        file write `idx' `"<tr><td>09: Income</td><td>I1a</td><td><span class="badge badge-model">logit</span></td><td>receives_ypncp</td><td class=mono>reg_income.xlsx (I1a)</td><td>Whether a simulated person receives capital income this year</td></tr>"' _n
        file write `idx' `"<tr><td>09: Income</td><td>I1b</td><td><span class="badge badge-model">reg</span></td><td>ln_ypncp</td><td class=mono>reg_income.xlsx (I1b); reg_RMSE.xlsx</td><td>Amount of capital income received, conditional on receiving it</td></tr>"' _n
        file write `idx' `"<tr><td>10: Partner matching</td><td>ParametricMatching</td><td><span class="badge badge-model">moment calculation</span></td><td>age/wage differentials</td><td class=mono>scenario_parametricMatching.xlsx (Parameters)</td><td>Bivariate age/predicted-wage-gap parameters used to draw a new partner during the simulation</td></tr>"' _n
        * FI adaptation (2026-10-06, tiinasav): the labour supply utility
        * models L1-L7 (one per household type, the seven sheets of
        * reg_labourSupplyUtility.xlsx) added to this table at the user's
        * request - the central output of the labour supply pipeline. L1-L7
        * is the numbering of the labour supply report; Java type in brackets
        * (OccupancyExtended).
        file write `idx' `"<tr><td>11: Labour supply (4a)</td><td>L1</td><td><span class="badge badge-model">asclogit</span></td><td>temp_choicehh (weekly hours alternative 0/17/37/50 h)</td><td class=mono title="Written by the labour supply pipeline (labour_supply/do-files_FI, FI master-elast.do) as labour_supply/reg_labourSupplyUtility.xlsx - Parameters.java reads the bare reg_labourSupplyUtility.xlsx, so deploying it needs a rename, as for the partner matching file.">reg_labourSupplyUtility.xlsx (Single_female)</td><td>Weekly hours chosen by a simulated single woman (Single_Female): utility of each hours alternative, turned into logit choice probabilities</td></tr>"' _n
        file write `idx' `"<tr><td>11: Labour supply (4a)</td><td>L2</td><td><span class="badge badge-model">asclogit</span></td><td>temp_choicehh (weekly hours alternative 0/17/37/50 h)</td><td class=mono title="Written by the labour supply pipeline (labour_supply/do-files_FI, FI master-elast.do) as labour_supply/reg_labourSupplyUtility.xlsx - Parameters.java reads the bare reg_labourSupplyUtility.xlsx, so deploying it needs a rename, as for the partner matching file.">reg_labourSupplyUtility.xlsx (Single_male)</td><td>Weekly hours chosen by a simulated single man (Single_Male): utility of each hours alternative, turned into logit choice probabilities</td></tr>"' _n
        file write `idx' `"<tr><td>11: Labour supply (4c)</td><td>L3</td><td><span class="badge badge-model">asclogit</span></td><td>temp_choicehh (weekly hours alternative 0/17/37/50 h)</td><td class=mono title="Written by the labour supply pipeline (labour_supply/do-files_FI, FI master-elast.do) as labour_supply/reg_labourSupplyUtility.xlsx - Parameters.java reads the bare reg_labourSupplyUtility.xlsx, so deploying it needs a rename, as for the partner matching file.">reg_labourSupplyUtility.xlsx (Couples)</td><td>Weekly hours chosen by a simulated couple, both partners choose their hours (Couple): utility of each hours alternative, turned into logit choice probabilities</td></tr>"' _n
        file write `idx' `"<tr><td>11: Labour supply (4b)</td><td>L4</td><td><span class="badge badge-model">asclogit</span></td><td>temp_choicehh (weekly hours alternative 0/17/37/50 h)</td><td class=mono title="Written by the labour supply pipeline (labour_supply/do-files_FI, FI master-elast.do) as labour_supply/reg_labourSupplyUtility.xlsx - Parameters.java reads the bare reg_labourSupplyUtility.xlsx, so deploying it needs a rename, as for the partner matching file.">reg_labourSupplyUtility.xlsx (SingleDep_Females)</td><td>Weekly hours chosen by a simulated couple where only the woman chooses her hours (Female_With_Dependent): utility of each hours alternative, turned into logit choice probabilities</td></tr>"' _n
        file write `idx' `"<tr><td>11: Labour supply (4b)</td><td>L5</td><td><span class="badge badge-model">asclogit</span></td><td>temp_choicehh (weekly hours alternative 0/17/37/50 h)</td><td class=mono title="Written by the labour supply pipeline (labour_supply/do-files_FI, FI master-elast.do) as labour_supply/reg_labourSupplyUtility.xlsx - Parameters.java reads the bare reg_labourSupplyUtility.xlsx, so deploying it needs a rename, as for the partner matching file.">reg_labourSupplyUtility.xlsx (SingleDep_Males)</td><td>Weekly hours chosen by a simulated couple where only the man chooses his hours (Male_With_Dependent): utility of each hours alternative, turned into logit choice probabilities</td></tr>"' _n
        file write `idx' `"<tr><td>11: Labour supply (4d)</td><td>L6</td><td><span class="badge badge-model">asclogit</span></td><td>temp_choicehh (weekly hours alternative 0/17/37/50 h)</td><td class=mono title="Written by the labour supply pipeline (labour_supply/do-files_FI, FI master-elast.do) as labour_supply/reg_labourSupplyUtility.xlsx - Parameters.java reads the bare reg_labourSupplyUtility.xlsx, so deploying it needs a rename, as for the partner matching file.">reg_labourSupplyUtility.xlsx (SingleAC_Females)</td><td>Weekly hours chosen by a simulated adult daughter living with her parents (Female_AC): utility of each hours alternative, turned into logit choice probabilities</td></tr>"' _n
        file write `idx' `"<tr><td>11: Labour supply (4d)</td><td>L7</td><td><span class="badge badge-model">asclogit</span></td><td>temp_choicehh (weekly hours alternative 0/17/37/50 h)</td><td class=mono title="Written by the labour supply pipeline (labour_supply/do-files_FI, FI master-elast.do) as labour_supply/reg_labourSupplyUtility.xlsx - Parameters.java reads the bare reg_labourSupplyUtility.xlsx, so deploying it needs a rename, as for the partner matching file.">reg_labourSupplyUtility.xlsx (SingleAC_Males)</td><td>Weekly hours chosen by a simulated adult son living with his parents (Male_AC): utility of each hours alternative, turned into logit choice probabilities</td></tr>"' _n
        * FI adaptation (2026-10-21, tiinasav): wellbeing models of scripts
        * 12-14 (UK SimPaths ports) added to this table at the user's request.
        * FI Java does not read these files yet; the 14 experiment is not a
        * SimPaths input at all (the deployed H1 stays in reg_health.xlsx).
        file write `idx' `"<tr><td>12: Financial distress</td><td>FD</td><td><span class="badge badge-model">logit</span></td><td>financial_distress (HS120 1-2, household)</td><td class=mono title="Not read by FI Java yet: financial distress and life satisfaction are not in SimPathsFI Java. UK SimPaths reads the same file and sheet layout; the FI sheet names are what an FI port would read.">reg_financial_distress.xlsx (FI)</td><td>Whether a simulated person's household is in financial distress this year; exposure in DLS2 (not read by FI Java yet)</td></tr>"' _n
        file write `idx' `"<tr><td>13: Life satisfaction</td><td>DLS1</td><td><span class="badge badge-model">reg</span></td><td>dls (PW010, 0-10)</td><td class=mono title="Not read by FI Java yet: financial distress and life satisfaction are not in SimPathsFI Java. UK SimPaths reads the same file and sheet layout; the FI sheet names are what an FI port would read.">reg_health_wellbeing.xlsx (DLS1); reg_RMSE.xlsx</td><td>Baseline life satisfaction of a simulated person aged 16+ this year, plus an RMSE-scaled random draw (not read by FI Java yet)</td></tr>"' _n
        * FI adaptation (2026-10-24, tiinasav): DLS2 uses the narrow
        * unemployment definition.
        file write `idx' `"<tr><td>13: Life satisfaction</td><td>DLS2_Females</td><td><span class="badge badge-model">reghdfe (person FE)</span></td><td>dls (PW010, 0-10)</td><td class=mono title="Not read by FI Java yet: financial distress and life satisfaction are not in SimPathsFI Java. UK SimPaths reads the same file and sheet layout; the FI sheet names are what an FI port would read.">reg_health_wellbeing.xlsx (DLS2_Females)</td><td>Change in a simulated woman's (25-64) life satisfaction from this year's employment (narrow unemployment: self-reported unemployed only), poverty, income and financial distress exposures, added to DLS1 without a constant (not read by FI Java yet)</td></tr>"' _n
        file write `idx' `"<tr><td>13: Life satisfaction</td><td>DLS2_Males</td><td><span class="badge badge-model">reghdfe (person FE)</span></td><td>dls (PW010, 0-10)</td><td class=mono title="Not read by FI Java yet: financial distress and life satisfaction are not in SimPathsFI Java. UK SimPaths reads the same file and sheet layout; the FI sheet names are what an FI port would read.">reg_health_wellbeing.xlsx (DLS2_Males)</td><td>As DLS2_Females, for simulated men aged 25-64 (not read by FI Java yet)</td></tr>"' _n
        * FI adaptation (2026-11-04, tiinasav): 14 rewritten - H1b, the
        * deployed H1 with this year's wellbeing exposures, a SimPaths input
        * (reg_health_extended.xlsx); FI Java does not read it yet. H2b
        * dropped and H1b's three exposures split by sex (decisions
        * 2026-11-04).
        file write `idx' `"<tr><td>14: Extended health</td><td>H1b</td><td><span class="badge badge-model">gologit2</span></td><td>dhe (1 = Poor ... 5 = Excellent)</td><td class=mono title="Not read by FI Java yet: no FinancialDistress or sex-split exposures in Person.DoublesVariables, and H1 runs before the labour market.">reg_health_extended.xlsx (H1b)</td><td>Extended health module: H1 with financial distress and the employment transitions unemployed &rarr; employed and employed &rarr; unemployed, each with its own coefficient for women and men (not read by FI Java yet)</td></tr>"' _n
        file write `idx' "</tbody></table>" _n

        * FI adaptation (2026-08-05, tiinasav): at the user's request - the
        * .xlsx files the ten scripts above write into this pipeline's own
        * output folder are NOT what SimPaths itself reads. See
        * 00_master_regression_estimates_FI.do's own matching note (at its
        * very end) for the full detail; kept in sync with that note
        * manually since this is static page content, not data read from a
        * file.
        * FI adaptation (2026-08-06, tiinasav): example path updated -
        * dir_reg_out (this pipeline's own output root) moved from
        * regression_estimates/FI/ to regression_estimates/FI/${country}/,
        * at the user's request (see that same master file's note on why -
        * the FI/ vs PL/ folder selects the CODE version, not which
        * country's panel it is run against, so output needs its own
        * per-country subfolder to avoid different countries' runs
        * overwriting each other's reg_*.xlsx in the same shared folder).
        file write `idx' "<h2>Getting these results into SimPaths</h2>" _n
        file write `idx' `"<p class=missing-note>The reg_*.xlsx files above are written into this pipeline's own output folder (regression_estimates/FI/${country}/ - an extra per-country subfolder, since regression_estimates/FI/ itself only selects which CODE version runs, not which country's panel it is run against), not where SimPaths itself reads from. At runtime the Java model resolves each one via Parameters.java's resolveCountryFile(country, fileName), which looks for input/FI/ - a different directory entirely. The filenames already match exactly (e.g. reg_health.xlsx), so the one remaining step is a plain copy, no renaming: regression_estimates/FI/${country}/reg_health.xlsx must be copied to input/FI/reg_health.xlsx (input/FI/ does not exist yet) before a SimPaths run will pick up freshly re-estimated parameters. Nothing in this pipeline automates that copy for any country - see 00_master_regression_estimates_FI.do's own closing note for the full file list.</p>"' _n
        * FI adaptation (2026-08-06, tiinasav): an exception note was added
        * here because 10_parametric_matching_process_FI.do wrote
        * scenario_parametricMatching_${country}.xlsx, with a suffix that
        * resolveCountryFile() does not read.
        * FI adaptation (2026-12-11, tiinasav): note removed. 10 has written
        * the bare scenario_parametricMatching.xlsx since 2026-08-17 (see the
        * putexcel note there), so it is copied like the reg_*.xlsx files.

        file write `idx' "<h2>What to check in the results - by model family</h2>" _n
        file write `idx' `"<p class=meta>These models feed the simulation directly rather than being reported for their own sake - so the question that matters is not "is this coefficient significant?" but "does what this model produces look plausible once it drives simulated behaviour year after year?" A few practical, SimPaths-focused checks per model family (goodness of fit, effect size, and the distribution of the model's own response/prediction):</p>"' _n
        file write `idx' `"<table><colgroup><col class=narrow><col class=wide><col class=wide><col class=wide></colgroup>"' _n
        file write `idx' `"<thead><tr><th>Model family</th><th>Goodness of fit</th><th>Effect size</th><th>Response distribution</th></tr></thead><tbody>"' _n
        file write `idx' `"<tr><td><span class="badge badge-model">probit / logit</span><br>binary transition models: E1a, E1b, P1, U1, U2, F1, H2, HO1, R1a, R1b, I1a, FD</td><td>Pseudo-R2 and %-correctly-predicted are weak signals on their own. What matters here: does the mean predicted probability across the estimation sample roughly reproduce the observed transition rate? A model that fits well statistically but is systematically off on its average predicted probability biases every simulated year's transition rate in the same direction, and that bias compounds over a multi-decade run.</td><td>Read coefficients as driving simulated behaviour directly, not as a paper's effect-size table - an implausibly large coefficient on one category can make simulated agents transition almost deterministically. Prefer average marginal effects (margins, dydx(*)) over raw probit/logit coefficients when judging plausibility, since the probit/logit scale itself is not directly interpretable as a probability change.</td><td>Compare the predicted-probability histograms (already exported per model - see each script's own Diagnostic graphs section) against the known empirical transition rate for Finland - the most direct plausibility check available for a binary transition model.</td></tr>"' _n
        file write `idx' `"<tr><td><span class="badge badge-model">gologit2</span><br>ordinal models: E2a, H1</td><td>The predicted category-share distribution (e.g. Low/Medium/High education, or health category) versus the empirical distribution in the same sample matters far more than pseudo-R2 - SimPaths allocates a discrete category to each simulated agent from these fitted probabilities every year, so a systematic over/under-prediction of one category compounds every simulated year.</td><td>pl()-constrained coefficients apply across multiple category thresholds at once (the proportional-odds assumption), so a coefficient here has a different meaning than in binary probit. Where a regressor was merged for estimation stability (e.g. H1's Dhe_GoodPlus_L1 - see 05_reg_health_FI.do's own header note), its effect size now represents the merged categories jointly, not either original category alone.</td><td>Cross-tabulate predicted versus actual category at the estimation sample's baseline year - the sharpest available check for an ordinal model feeding discrete simulated categories.</td></tr>"' _n
        file write `idx' `"<tr><td><span class="badge badge-model">heckman twostep</span><br>wage models: W1fa, W1ma, W1fb, W1mb</td><td>No R2 in the OLS sense. Check RMSE (already tracked per model) and the twostep output's own rho/sigma - if rho (the correlation between the selection and wage equation error terms) is not meaningfully different from zero, the mills-lambda correction is doing little, and the predicted wage is effectively the same as ignoring selection entirely - worth knowing, since it tells you whether the selection-correction machinery is earning its own complexity for that subgroup.</td><td>Coefficients are on the log-wage scale - roughly, a coefficient of 0.10 is a 10% wage effect. Since SimPaths computes the simulated wage as exp(lwage_hat + epsilon), an implausible coefficient shows up directly as an implausible wage level - cross-check against the predicted-wage histograms rather than trusting a small p-value alone.</td><td>Compare the predicted hourly-wage distribution's mean and spread (already exported per model) against Finland's actual observed wage distribution for that subgroup - the sharpest "does this feed something realistic into the simulation" check available for this model family.</td></tr>"' _n
        file write `idx' `"<tr><td><span class="badge badge-model">reg (OLS)</span><br>I1b, DLS1</td><td>R2/RMSE are meaningful in the usual sense here. For DLS1 most of the R2 comes from lagged life satisfaction (Dls_L1), so the other regressors explain little on their own.</td><td>I1b: coefficients are on the outcome's own transformed scale (ln_ypncp, an asinh/log-like transform) - back-transforming a log-scale prediction to a level (e.g. via exp()) is biased without a correction, so treat a raw back-transformed mean with some caution. DLS1: coefficients are points on the 0-10 scale.</td><td>I1b: compare simulated versus actual capital-income amounts among recipients - the transformed scale can look well-fitted while still producing an implausible level once back-transformed. DLS1: the simulation adds RMSE x N(0,1) to the prediction, so compare the predicted-plus-noise distribution with observed PW010 (13's own chart).</td></tr>"' _n
        file write `idx' `"<tr><td><span class="badge badge-model">reghdfe (person FE)</span><br>DLS2_Females, DLS2_Males; H1b_Females, H1b_Males and H1b_all by sex (14)</td><td>Only within-person R2 is meaningful. The effective sample is the persons whose exposure changes between waves, not N: check persons, singletons and the exposure counts in 13's own report before reading any coefficient.</td><td>Coefficients are points on the 0-10 scale, added to DLS1's prediction without a constant in the year the exposure occurs. With few changers a coefficient can be large and still not significant; compare with the UK estimates (reference_GB) in 13's own chart.</td><td>DLS2 has no prediction of its own. Check that adding the exposure effects to DLS1 does not push many simulated values past the 0-10 bounds.</td></tr>"' _n
        file write `idx' `"<tr><td><span class="badge badge-model">moment calculation</span><br>ParametricMatching, script 10</td><td>Not applicable in the regression sense - there is no e(b)/e(V) here, only sample moments (mean/variance/covariance).</td><td>N/A - no coefficients to read.</td><td>Check whether the computed moments describe a sensible-looking bivariate distribution (already covered by script 10's own diagnostic histograms of the age and predicted-wage differentials) - especially whether the variance estimates look driven by a genuinely large match sample rather than a handful of extreme pairs.</td></tr>"' _n
        file write `idx' "</tbody></table>" _n
    }
    else if fileexists("`work_path'/`html`num'fname'") == 0 {
        file write `idx' `"<p class=missing-note>`html`num'fname' not found in `work_path' - run `parent`num'' to generate it.</p>"' _n
    }
    else {
        file write `idx' `"<iframe src="`html`num'fname'?v=`vts'"></iframe>"' _n
    }
    file write `idx' "</div>" _n
    local first_tab 0
}

file write `idx' "</body></html>" _n
file close `idx'

display "Index page saved to:"
display "  `idxfile'"
