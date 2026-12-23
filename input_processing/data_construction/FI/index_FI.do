/*******************************************************************************
* PROJECT:          SimPathsFI
* DO-FILE NAME:     index_FI.do
* DESCRIPTION:      Builds index.html - a small tabbed landing page sitting
*                    alongside panel_summary_FI.html (from
*                    02B_panel_summary_FI.do) and benefitunit_summary_FI.html
*                    (from 03B_benefitunit_summary_FI.do) in $dir_work. Tab 1
*                    shows a country-totals table directly; Tabs 2/3 embed
*                    the two reports via <iframe> rather than duplicating
*                    their content.
*
* OUTPUT:           index.html (open in any browser)
*
* AUTHORS:          Tiina Sävilammi
* LAST UPDATE:      December 2026 TS
********************************************************************************
* HOW TO RUN
* ----------
* Option A - automatically, at the end of BOTH:
*   - 02_create_variables_FI.do (via its own call to
*     02B_panel_summary_FI.do, which calls this file last), and
*   - 03_create_benefit_units_FI.do (via its own call to
*     03B_benefitunit_summary_FI.do, after which 03 calls this file too).
*   Either way, index.html always reflects whichever of panel_summary_FI.html
*   /benefitunit_summary_FI.html exist on disk at that moment - no manual
*   step required.
*
* Option B - standalone, any time during development:
*   Run 00A_master_conditions_FI.do first in this Stata session (it now
*   sets $dir_work/$dir_data itself, as well as $country - see that
*   file's own "DEFINE DIRECTORIES" section), then run this file
*   directly. The CONFIGURATION section below checks these globals are
*   present and stops with a clear error if not.
*
* FI adaptation (2026-08-25, tiinasav): dir_work/dir_data used to only be
* set by 00_master_data_set_construction_FI.do, so a standalone refresh of
* just this page needed that full (expensive) master run first. Now that
* those globals moved into 00A_master_conditions_FI.do itself (at the
* user's request), a plain "do 00A_master_conditions_FI.do" is enough -
* note this is no longer merely a shortcut: 00_master_data_set_construction_FI.do
* itself no longer calls 00A internally either (it was changed, at the
* same request, to a required-globals check instead - see that file's own
* note) - so running 00A manually first is now the ONLY way to get these
* globals set, before this file, before either master script, or before
* any standalone run.
*
* STATUS (2026-07-29, tiinasav): extracted from 02B_panel_summary_FI.do's
* old inline "INDEX.HTML" section. That section only ever ran as part of a
* full 02B run, so index.html only got refreshed when 02B itself ran - but
* 03 (and 03B) always finish chronologically AFTER 02/02B, so a normal
* 02-then-03 pipeline run always left index.html's "03B" tab showing a
* stale "not found" note, even after benefitunit_summary_FI.html existed on
* disk (reported by a real user run - the file existed, `ls -l` confirmed
* it, but the tab still showed "not found" because index.html itself hadn't
* been regenerated since before 03B ran). Splitting this into its own
* lightweight do-file - callable cheaply from the end of BOTH 02B and 03B,
* instead of only living inside 02B - fixes this permanently, without
* needing to re-run the whole (expensive) 02B just to refresh index.html.
* Tab 1's country-totals table is read from diag_country_totals.dta
* (saved by 02B_panel_summary_FI.do next to its own tempfile version of the
* same data) instead of a tempfile, since tempfiles don't survive across
* separate do-file invocations.
*******************************************************************************/


/* ============================================================
   CONFIGURATION
   ============================================================ */
local missing_globals ""
if "${dir_work}" == "" local missing_globals "`missing_globals' dir_work"
if "${dir_data}" == "" local missing_globals "`missing_globals' dir_data"
if "${country}"  == "" local missing_globals "`missing_globals' country"

if `"`missing_globals'"' != "" {
    display as error "ERROR: required global(s) not set:`missing_globals'"
    display as error "Run 00A_master_conditions_FI.do first (it sets dir_work/dir_data and country) - both this pipeline's master scripts now require it to have already been run, rather than calling it themselves - then re-run this file."
    exit 198
}

local work_path "${dir_work}"
local cc        "${country}"
local data_path "${dir_data}"

local ts = c(current_date) + " " + c(current_time)


/* ============================================================
   WRITE INDEX.HTML
   ============================================================ */
local idxfile "`work_path'/index.html"
local html2fname "panel_summary_`cc'.html"
local html3fname "benefitunit_summary_`cc'.html"
local html4fname "reweight_summary_`cc'.html"
local html5fname "finalpop_summary_`cc'.html"
local html6fname "yearly_data_check_summary_`cc'.html"

// FI adaptation (2026-09-04, tiinasav): same fix as
// 02B_panel_summary_FI.do/03B/04B (see 02B's own note by its matching
// line) - `idx' stays open for hundreds of "file write" calls (this file's
// own CSS/JS/banner plus several tables, one of which repeatedly re-reads
// a tempfile in a loop), which hit "I/O error r(691)" on the network
// (GVFS/SMB) mount in a real run, partway through the "Shared" parameters
// table. Route the write through local disk, copy to the real destination
// once at the end.
local idxfile_local "/tmp/simpathsfi_index_`cc'.html"
capture file close idx
if fileexists("`idxfile_local'") shell rm "`idxfile_local'"

tempname idx
file open `idx' using "`idxfile_local'", write replace

file write `idx' `"<!DOCTYPE html><html lang=en><head><meta charset=utf-8>"' _n
file write `idx' `"<title>SimPathsFI Data Construction Summary</title>"' _n
* FI adaptation (2026-07-30, tiinasav): favicon, added at the user's
* request - an inline SVG data URI (no separate file, stays self-
* contained like the rest of this report) rather than a PNG, since SVG
* favicons render fine in all modern browsers and don't need base64
* bloat. A simple single-person silhouette (echoing simpaths_logo.png's
* own motif), so it reads as "SimPaths" at a glance even at 16px. Filled
* with a single flat colour (the comment previously here described a
* "3-stop gradient" that was never actually in the code - fixed to
* describe what this actually renders).
* FI adaptation (2026-08-04, tiinasav): recoloured from #002f6c to
* #0055a4, a brighter blue, at the user's request - matching the
* commonly cited hex for the Finnish flag's own blue (also used
* elsewhere on this page for the flag icon and the "FI" banner text).
file write `idx' `"<link rel=icon type=image/svg+xml href="data:image/svg+xml,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 32 32'><circle cx='16' cy='10' r='6.5' fill='%230055a4'/><path d='M5 30 C5 19 10 15 16 15 C22 15 27 19 27 30 Z' fill='%230055a4'/></svg>">"' _n
file write `idx' "<style>" _n
file write `idx' "body{font-family:system-ui,-apple-system,Segoe UI,Roboto,sans-serif;margin:0;padding:1.2rem 1.5rem;color:#212529;background:#fff}" _n
file write `idx' "h1{font-size:1.3rem;margin:0 0 1rem}" _n
file write `idx' "h2{font-size:1.1rem;margin:1rem 0 .5rem}" _n
file write `idx' ".meta{font-size:12px;color:#555;max-width:900px}" _n
file write `idx' ".tabs{display:flex;gap:.3rem;border-bottom:2px solid #dee2e6;margin-bottom:1rem}" _n
file write `idx' ".tab-btn{padding:.6rem 1.2rem;cursor:pointer;border:none;background:none;font-size:14px;font-weight:600;color:#555;border-bottom:3px solid transparent}" _n
file write `idx' ".tab-btn.active{color:#1d4ed8;border-bottom:3px solid #1d4ed8}" _n
file write `idx' ".tab-btn:hover{color:#1d4ed8}" _n
file write `idx' ".tab-content{display:none}" _n
file write `idx' ".tab-content.active{display:block}" _n
file write `idx' "table{border-collapse:collapse;font-size:13px}" _n
file write `idx' "th,td{padding:5px 10px;border:1px solid #dee2e6;text-align:left}" _n
file write `idx' "th{background:#2c3e50;color:#fff;font-weight:500}" _n
file write `idx' "td.r,th.r{text-align:right;font-variant-numeric:tabular-nums}" _n
file write `idx' "iframe{width:100%;height:82vh;border:1px solid #dee2e6;border-radius:4px}" _n
file write `idx' ".missing-note{color:#c0392b;font-size:13px}" _n
* FI adaptation (2026-07-29, tiinasav): header banner, added at the user's
* request - SimPathsFI wordmark + a small population-silhouette motif
* (echoing the "population" imagery the user shared as reference, redrawn
* as inline SVG rather than reusing the actual reference image, which
* isn't a file this pipeline has access to) + the Finnish flag (accurate
* off-center-cross proportions, drawn as inline SVG so it renders crisply
* everywhere with no external asset/font dependency - no official SimPaths
* logo file exists in this repo, so the wordmark is typographic).
* FI adaptation (2026-07-29, tiinasav): lightened per user feedback - the
* original saturated orange-to-blue gradient sat too close to the logo's
* own red/purple/blue palette for the logo to stand out. Switched to a
* pale, airy version of the same two hues (still SimPaths-orange-to-
* Finland-blue in spirit) with dark text instead of white, and bumped the
* logo up from 46px to 64px tall.
* FI adaptation (2026-07-30, tiinasav): extended from 2 to 6 gradient stops
* to follow all six of the logo's own figure colours in order (orange,
* raspberry, light plum, dark plum, blue-violet, blue), not just the two
* endpoints - at the user's explicit request, after checking that a fully
* saturated version would risk the same "logo doesn't stand out" problem
* the lightening above already fixed. Each middle colour was sampled
* directly from simpaths_logo.png, then tinted with white to the SAME
* average brightness as the two endpoint stops already in use (both
* ~235-246 out of 255) - not an arbitrary lighten - so the new stops read
* as equally "airy" as the ones either side of them and the logo still
* stands out the same way it did before.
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
* FI adaptation (2026-07-29, tiinasav): swapped the hand-drawn SVG
* silhouette placeholder for the real logo the user pushed to this branch
* (input_processing/simpaths_logo.png, alongside index.html in $dir_work -
* referenced by a plain relative path, same portability convention as
* Table 14's linked diagnostic images in 02B, see CLAUDE.md).
file write `idx' `"<img class=banner-people src="simpaths_logo.png" alt="SimPaths">"' _n
file write `idx' `"<h1 class=banner-title>SimPaths<span class=fi>FI</span><span class=banner-sub>Data Construction Summary</span></h1>"' _n
file write `idx' "</div>" _n
file write `idx' `"<svg class=banner-flag width=60 height=36.7 viewBox="0 0 18 11" role="img" aria-label="Suomen lippu">"' _n
file write `idx' `"<rect width="18" height="11" fill="#fff"/><rect x="5" width="3" height="11" fill="#0055a4"/><rect y="4" width="18" height="3" fill="#0055a4"/>"' _n
file write `idx' "</svg>" _n
file write `idx' "</div>" _n
file write `idx' `"<p class=meta>Generated: `ts'</p>"' _n

file write `idx' `"<div class=tabs>"' _n
file write `idx' `"<button class="tab-btn active" id=btn-totals onclick="showTab('totals')">Overall</button>"' _n
file write `idx' `"<button class=tab-btn id=btn-t02b onclick="showTab('t02b')">02B: Panel summary</button>"' _n
file write `idx' `"<button class=tab-btn id=btn-t03b onclick="showTab('t03b')">03B: Benefit unit summary</button>"' _n
file write `idx' `"<button class=tab-btn id=btn-t04b onclick="showTab('t04b')">04B: Reweight summary</button>"' _n
file write `idx' `"<button class=tab-btn id=btn-t05b onclick="showTab('t05b')">05B: Final population summary</button>"' _n
file write `idx' `"<button class=tab-btn id=btn-t06b onclick="showTab('t06b')">06B: Yearly data check</button>"' _n
file write `idx' "</div>" _n

* --- Tab 1: dataset sizes (D/H/R/P totals by country) ---
file write `idx' `"<div class="tab-content active" id=totals>"' _n
file write `idx' "<h2>Totals by country (all years combined)</h2>" _n
file write `idx' `"<p class=meta>Sums of the D/H/R/P columns from panel_summary_`cc'.html's Table 1 across all years in this run - HH from MasterD, HH from MasterH, Persons from MasterR, Adults from MasterP. See the 02B tab for the full per-year breakdown.</p>"' _n

* FI adaptation (2026-07-29, tiinasav): try to actually open the file
* (capture'd) rather than pre-checking fileexists() - reported to give a
* false "not found" on this environment's FUSE-mounted network path even
* when the file existed (same filesystem that already needed the
* shell-rm-before-save workaround elsewhere in this pipeline for related
* reasons). Only shows the missing-note if the open attempt itself fails.
capture use "`data_path'/diag_country_totals.dta", clear
if _rc != 0 {
    file write `idx' `"<p class=missing-note>diag_country_totals.dta not found in `data_path' - run 02_create_variables_FI.do (or 02B_panel_summary_FI.do) first.</p>"' _n
}
else {
    file write `idx' `"<table><thead><tr><th>Country</th><th class=r>HH (MasterD)</th><th class=r>HH (MasterH)</th><th class=r>Persons (MasterR)</th><th class=r>Adults (MasterP)</th></tr></thead><tbody>"' _n

    local nrows = _N
    forvalues i = 1/`nrows' {
        local c_i   = country[`i']
        local nhh   = string(n_households[`i'], "%12.0fc")
        local nhhH  = string(n_hh_H[`i'],        "%12.0fc")
        local npers = string(n_persons[`i'],     "%12.0fc")
        local nadlt = string(n_adults[`i'],      "%12.0fc")
        file write `idx' `"<tr><td>`c_i'</td><td class=r>`nhh'</td><td class=r>`nhhH'</td><td class=r>`npers'</td><td class=r>`nadlt'</td></tr>"' _n
    }
    file write `idx' "</tbody></table>" _n
}

* --- Pipeline summary: dataset size by stage ---
* FI adaptation (2026-07-29, tiinasav): added at the user's request - a
* quick "funnel" view of how many benefit units/households and persons
* survive at each stage's own output (all years summed), reusing each
* stage's diag file rather than re-deriving anything. 04's row still
* includes the not-yet-dropped incomplete households - see the 04B tab's
* Overview for why they aren't gone until 05. 05's row will show "—" until
* Finland's population totals are filled in (see the 05B tab's Known
* blocker notice) - a real 05 run cannot reach its own final-population
* diagnostic until then.
* FI adaptation (2026-09-07, tiinasav): restructured from a single N-count
* per stage into explicit Input/Output pairs, at the user's request - the
* single-column version mixed reference points across rows without making
* that visible (02's row was actually MasterR/MasterH, the RAW unfiltered
* panel, not 02's own processed output - a real, separate number that a
* direct `fre drgn1` check on 02's own saved file doesn't match, which is
* exactly what surfaced this). Now each stage's Input is chained directly
* from the PRECEDING stage's own Output, so growth/shrinkage at each step
* is visible in one table instead of requiring a manual cross-check.
* Needs the new diag_02_final_panel_by_year.dta (02's own true output,
* post "keep if swv >= first_sim_year - 1" cutoff - see that file's own
* REGION-adjacent KEEP RELEVANT WAVES section).
file write `idx' "<h3>Dataset size by pipeline stage (`cc', all years summed)</h3>" _n
file write `idx' `"<p class=meta>Input for each stage is the PRECEDING stage's own Output (chained) - except 02's Input, which is MasterR/MasterH, the raw unfiltered EU-SILC panel (all years, no processing). 02's unit count is households; 03's is benefit units (one household can contain more than one); 04's is households again, post-reweight but still including the incomplete households 05 drops; 05's Output is the final simulation-ready population (the per-year sliced files, `$first_sim_year'-`$last_sim_year' only) - narrower than the intermediate `cc'_pooled_ipop.dta (which still spans `$first_sim_year' - 1 through `$last_data_year', a wider range kept as a lag-construction buffer). A stage shows "—" if that script (or this new diagnostic) hasn't been run yet in this environment.</p>"' _n
file write `idx' `"<table><thead><tr><th>Stage</th><th class=r>Input N units</th><th class=r>Input N persons</th><th class=r>Output N units</th><th class=r>Output N persons</th></tr></thead><tbody>"' _n

local master_nunits "—"
local master_npers  "—"
capture use "`data_path'/diag_country_totals.dta", clear
if _rc == 0 {
    quietly keep if country == "`cc'"
    if _N > 0 {
        local master_nunits = string(n_hh_H[1], "%12.0fc")
        local master_npers  = string(n_persons[1], "%12.0fc")
    }
}

local s02_nunits "—"
local s02_npers  "—"
capture use "`data_path'/diag_02_final_panel_by_year.dta", clear
if _rc == 0 {
    quietly egen double tot_hh0   = total(n_households)
    quietly egen double tot_pers0 = total(n_persons)
    local s02_nunits = string(tot_hh0[1],   "%12.0fc")
    local s02_npers  = string(tot_pers0[1], "%12.0fc")
}

local s03_nunits "—"
local s03_npers  "—"
capture use "`data_path'/diag_bu_summary_by_year.dta", clear
if _rc == 0 {
    quietly egen double tot_bu   = total(n_benefit_units)
    quietly egen double tot_pers = total(n_persons_total)
    local s03_nunits = string(tot_bu[1],   "%12.0fc")
    local s03_npers  = string(tot_pers[1], "%12.0fc")
}

local s04_nunits "—"
local s04_npers  "—"
capture use "`data_path'/diag_rw_population_by_year.dta", clear
if _rc == 0 {
    quietly egen double tot_hh    = total(n_households)
    quietly egen double tot_pers2 = total(n_persons)
    local s04_nunits = string(tot_hh[1],    "%12.0fc")
    local s04_npers  = string(tot_pers2[1], "%12.0fc")
}

local s05_nunits "—"
local s05_npers  "—"
capture use "`data_path'/diag_05_final_population_by_year.dta", clear
if _rc == 0 {
    quietly egen double tot_hh3   = total(n_households)
    quietly egen double tot_pers3 = total(n_persons)
    local s05_nunits = string(tot_hh3[1],   "%12.0fc")
    local s05_npers  = string(tot_pers3[1], "%12.0fc")
}

file write `idx' `"<tr><td>02: raw panel &rarr; processed output</td><td class=r>`master_nunits'</td><td class=r>`master_npers'</td><td class=r>`s02_nunits'</td><td class=r>`s02_npers'</td></tr>"' _n
file write `idx' `"<tr><td>03: benefit units (post-construction)</td><td class=r>`s02_nunits'</td><td class=r>`s02_npers'</td><td class=r>`s03_nunits'</td><td class=r>`s03_npers'</td></tr>"' _n
file write `idx' `"<tr><td>04: post-reweight, pre-05 drop</td><td class=r>`s03_nunits'</td><td class=r>`s03_npers'</td><td class=r>`s04_nunits'</td><td class=r>`s04_npers'</td></tr>"' _n
file write `idx' `"<tr><td>05: final simulation-ready population</td><td class=r>`s04_nunits'</td><td class=r>`s04_npers'</td><td class=r>`s05_nunits'</td><td class=r>`s05_npers'</td></tr>"' _n
file write `idx' "</tbody></table>" _n

* --- Model parameters: shared with parameters.xlsx vs. Stata-only ---
* FI adaptation (2026-08-25, tiinasav): added at the user's request, after
* discussing whether 00A_master_conditions_FI.do's globals and
* input/<CC>/parameters.xlsx (read by Parameters.java at SIMULATION
* runtime - see that file's own comment near line 157) are duplicates.
* They are not: parameters.xlsx drives JAVA'S runtime behaviour;
* 00A's globals drive the STATA input-construction/estimation-sample
* pipeline only - Java never reads these. Nothing keeps the two in sync
* automatically. A handful ARE deliberately set to the same real-world
* value on purpose, so the estimation sample matches the population Java
* will actually apply the fitted model to - base_price_year's own header
* comment in 00A already documents exactly this relationship for the CPI
* base year; this table makes the same relationship visible for every
* age/threshold-type constant, not just that one.
*
* FI adaptation (2026-08-25, tiinasav): input/FI/parameters.xlsx now
* exists - the user copied it verbatim from input/PL/parameters.xlsx.
* Pointed this section at the real input/FI/ file instead of PL's; the
* values themselves are still exactly PL's (untouched copy), so the
* wording below now says "copied from PL, not yet reviewed" rather than
* "does not exist yet" - still not treated as decided FI values.
file write `idx' "<h3>Model parameters: shared with parameters.xlsx vs. Stata-only</h3>" _n
file write `idx' `"<p class=meta>Two separate config sources: <code>parameters.xlsx</code> (read by Parameters.java at SIMULATION runtime) vs the globals below (read by the STATA input-construction/estimation pipeline only). Nothing keeps them in sync automatically - a few are deliberately set to the same value on purpose. <b>input/FI/parameters.xlsx</b> was copied verbatim from <code>input/PL/parameters.xlsx</code> (2026-08-25) and has not yet been reviewed for Finland-specific values - treat every value below as PL's, not a decided FI value, until someone checks each row.</p>"' _n

tempfile paramxlsx_fi
local have_paramxlsx = 0
capture import excel "`work_path'/../input/FI/parameters.xlsx", sheet("Parameters") firstrow clear
if _rc == 0 {
    capture confirm string variable VALUE
    if _rc != 0 tostring VALUE, replace force
    save `paramxlsx_fi'
    local have_paramxlsx = 1
}

if !`have_paramxlsx' {
    file write `idx' `"<p class=missing-note>input/FI/parameters.xlsx not found or could not be read - skipping the parameters comparison below.</p>"' _n
}
else {
    use `paramxlsx_fi', clear
    local nrows_px = _N
    local excel_all_keys ""
    forvalues i = 1/`nrows_px' {
        local kk = KEY[`i']
        local excel_all_keys "`excel_all_keys' `kk'"
    }

    * FI adaptation (2026-08-25, tiinasav): fixed a real bug from a real
    * run - r(198) "invalid name" on "_ev_USE_CONTINUOUS_LABOUR_SUPPLY_HOURS".
    * The previous version of this block built a local macro NAMED
    * "ev_<KEY>" per row (e.g. "local ev_`kk' `vv''"), to hold that row's
    * VALUE - but Stata macro names are capped at 32 characters, and
    * USE_CONTINUOUS_LABOUR_SUPPLY_HOURS alone is already 34 (before even
    * adding the "ev_" prefix). Fixed below (at each of the two places a
    * value is actually looked up) by re-reading paramxlsx_fi and
    * filtering by KEY==the wanted string every time a value is needed,
    * instead of encoding the key into a macro's own name - works for a
    * key of any length. Deliberately NOT wrapped in a "program define" -
    * programs run in their OWN local scope and do not inherit the
    * caller's locals (paramxlsx_fi is a tempfile-holding LOCAL, defined
    * outside any program, so a program body could not see it), and
    * nothing else in this pipeline defines a reusable Stata program
    * (Mata functions are this codebase's own equivalent, used
    * elsewhere) - inlining the same few lines at both call sites matches
    * how this file already does everything else.

    * --- (a) shared / deliberately mirrored - hand-curated pairs, found by
    * comparing 00A's own age_*/base_price_year globals against
    * parameters.xlsx's KEY column one at a time (not auto-detected - "same
    * real-world concept" needs human judgement, per the discussion above).
    * NOTE on pair 4 (age_force_leave_spell1_edu / MAX_AGE_TO_STAY_IN_CONTINUOUS_EDUCATION):
    * the two sides use opposite bound conventions - Stata's global is an
    * EXCLUSIVE upper bound ("dag < ..."), Java's parameter is INCLUSIVE
    * ("demAge <= ..." stays a student) - so raw values 30 (Stata) and 29
    * (Excel) already encode the SAME real cutoff (last age in education is
    * 29) and are not really a mismatch, even though the Match/Mismatch
    * check below (plain string comparison of the raw numbers) will flag
    * them as one. See the matching comment on age_force_leave_spell1_edu
    * in 00A_master_conditions_FI.do.
    local shared_n 9
    local shared_label1 "Real-value base year (base price year) - EUROMOD needs a tax database for exactly this year"
    local shared_stata1  "base_price_year"
    local shared_excel1  "BASE_PRICE_YEAR"
    local shared_label2 "Age a person becomes responsible (no longer a dependent child for household structure)"
    local shared_stata2  "age_becomes_responsible"
    local shared_excel2  "AGE_TO_BECOME_RESPONSIBLE"
    * FI adaptation (2026-12-22, tiinasav): pair 3 is used by 02 and Java only.
    * E1a, E1b and E2 start at the yearly age of
    * input/FI/scenario_minAgeLeaveEducation.xlsx (01_reg_education_FI.do).
    local shared_label3 `"Minimum age to leave education<br><span class=meta>Note: used by 02 (persons under it are coded students) and by Java in every simulated year. The E1a, E1b and E2 regressions start at the yearly school-leaving age of scenario_minAgeLeaveEducation.xlsx instead (16 up to 2020, 17 in 2021, 18 from 2022); Java does not read that file yet (TODO.md).</span>"'
    local shared_stata3  "age_leave_school"
    local shared_excel3  "MIN_AGE_TO_LEAVE_EDUCATION"
    local shared_label4 `"Age cap on the first continuous education spell<br><span class=meta>Note: Stata uses this as an EXCLUSIVE bound (dag &lt; value), Excel/Java as INCLUSIVE (age &lt;= value) - so 30 vs 29 below is not a real mismatch, it is the same cutoff under opposite conventions. See 00A_master_conditions_FI.do.</span>"'
    local shared_stata4  "age_force_leave_spell1_edu"
    local shared_excel4  "MAX_AGE_TO_STAY_IN_CONTINUOUS_EDUCATION"
    local shared_label5 "Minimum age to retire"
    local shared_stata5  "age_can_retire"
    local shared_excel5  "MIN_AGE_TO_RETIRE"
    local shared_label6 "Minimum age for (flexible) labour supply"
    local shared_stata6  "age_seek_employment"
    local shared_excel6  "MIN_AGE_FLEXIBLE_LABOUR_SUPPLY"
    local shared_label7 "Maximum age for (flexible) labour supply / forced retirement"
    local shared_stata7  "age_force_retire"
    local shared_excel7  "MAX_AGE_FLEXIBLE_LABOUR_SUPPLY"
    local shared_label8 "Minimum maternal age to have a child"
    local shared_stata8  "age_have_child_min"
    local shared_excel8  "MIN_AGE_MATERNITY"
    local shared_label9 "Maximum maternal age to have a child"
    local shared_stata9  "age_have_child_max"
    local shared_excel9  "MAX_AGE_MATERNITY"

    file write `idx' "<h4>Shared (deliberately kept the same value on both sides)</h4>" _n
    file write `idx' `"<table><thead><tr><th>Concept</th><th>Stata global (00A)</th><th class=r>Value</th><th>Excel key (parameters.xlsx, FI - copied from PL)</th><th class=r>Value</th><th>Status</th></tr></thead><tbody>"' _n
    local n_mismatch = 0
    forvalues i = 1/`shared_n' {
        local lbl  "`shared_label`i''"
        local sn   "`shared_stata`i''"
        local en   "`shared_excel`i''"
        local sv   "${`sn'}"
        capture use `paramxlsx_fi', clear
        local ev ""
        if _rc == 0 {
            quietly count if KEY == "`en'"
            if r(N) > 0 {
                quietly levelsof VALUE if KEY == "`en'", local(ev_found) clean
                local ev "`ev_found'"
            }
        }
        if "`sv'" == "`ev'" & "`ev'" != "" {
            local status `"<span style=color:#166534>Match</span>"'
            local rowcls ""
        }
        else {
            local status `"<span style=color:#991b1b;font-weight:600>Mismatch</span>"'
            local rowcls " style=background:#fee2e2"
            local n_mismatch = `n_mismatch' + 1
        }
        file write `idx' `"<tr`rowcls'><td>`lbl'</td><td>`sn'</td><td class=r>`sv'</td><td>`en'</td><td class=r>`ev'</td><td>`status'</td></tr>"' _n
    }
    file write `idx' "</tbody></table>" _n
    if `n_mismatch' > 0 {
        file write `idx' `"<p class=missing-note><b>`n_mismatch' value(s) above disagree</b> between the Stata global and input/FI/parameters.xlsx - check deliberately, not auto-fixed here. Since input/FI/parameters.xlsx is still an unreviewed copy of PL's own values, a mismatch may simply mean PL and FI genuinely differ on that threshold and FI's copy hasn't been corrected yet - worth a conscious decision either way.</p>"' _n
    }

    * --- (b) Stata-only: other age_*/pension_age_* thresholds in 00A with
    * no parameters.xlsx counterpart at all (hand-listed, same reasoning as
    * the shared pairs above - not every 00A global belongs here, only the
    * ones that are the SAME KIND of constant as parameters.xlsx's own).
    local stataonly_n 10
    local stataonly1  "age_becomes_semi_responsible"
    local stataonly2  "age_form_partnership"
    local stataonly3  "age_leave_parental_home"
    local stataonly4  "age_own_home"
    local stataonly5  "age_cannot_separate"
    local stataonly6  "age_max_dep_child"
    local stataonly7  "age_adult"
    local stataonly8  "age_gap_orphan_parent"
    // FI adaptation (2026-10-02, tiinasav): pension_age_men / pension_age_women
    // replaced by the year-by-sex pension_age_table ("<year> <men> <women>" rows).
    local stataonly9  "pension_age_table"
    local stataonly10 "age_max_topcode"

    file write `idx' "<h4>Stata-only (00A_master_conditions_FI.do, no parameters.xlsx counterpart)</h4>" _n
    file write `idx' `"<table><thead><tr><th>Global</th><th class=r>Value</th></tr></thead><tbody>"' _n
    forvalues i = 1/`stataonly_n' {
        local sn "`stataonly`i''"
        local sv "${`sn'}"
        file write `idx' `"<tr><td>`sn'</td><td class=r>`sv'</td></tr>"' _n
    }
    file write `idx' "</tbody></table>" _n

    * --- (c) Excel-only: everything else in parameters.xlsx not already
    * shown above, excluding KEY_FUNCTION_HU2_* (Hungary-specific policy-
    * function constants, not a general model parameter, irrelevant to FI).
    file write `idx' "<h4>parameters.xlsx-only (FI, copied from PL - not yet reviewed)</h4>" _n
    file write `idx' `"<table><thead><tr><th>Key</th><th class=r>Value</th></tr></thead><tbody>"' _n
    local used_excel_keys "BASE_PRICE_YEAR AGE_TO_BECOME_RESPONSIBLE MIN_AGE_TO_LEAVE_EDUCATION MAX_AGE_TO_STAY_IN_CONTINUOUS_EDUCATION MIN_AGE_TO_RETIRE MIN_AGE_FLEXIBLE_LABOUR_SUPPLY MAX_AGE_FLEXIBLE_LABOUR_SUPPLY MIN_AGE_MATERNITY MAX_AGE_MATERNITY"
    foreach kk of local excel_all_keys {
        local skip = 0
        foreach uk of local used_excel_keys {
            if "`kk'" == "`uk'" local skip = 1
        }
        if strpos("`kk'", "KEY_FUNCTION_HU2") > 0 local skip = 1
        if !`skip' {
            capture use `paramxlsx_fi', clear
            local kv ""
            if _rc == 0 {
                quietly count if KEY == "`kk'"
                if r(N) > 0 {
                    quietly levelsof VALUE if KEY == "`kk'", local(kv_found) clean
                    local kv "`kv_found'"
                }
            }
            file write `idx' `"<tr><td>`kk'</td><td class=r>`kv'</td></tr>"' _n
        }
    }
    file write `idx' "</tbody></table>" _n
    file write `idx' `"<p class=meta>KEY_FUNCTION_HU2_* (Hungary-specific policy-function constants) excluded above - not relevant to Finland.</p>"' _n
}

* --- Output files by pipeline stage ---
* FI adaptation (2026-09-07, tiinasav): added at the user's request - a
* single reference table of every output file each stage of this pipeline
* actually produces (verified directly against each script's own real
* "save"/"export excel" calls, not just its header comment - 02's own
* header, for example, was missing its actual final save entirely and
* mislabelled drgn1's category count until this same change fixed both).
* Diagnostics-only files (the many diag_*.dta inputs to each *B summary
* tab) are omitted here - this table covers only the files that carry the
* population itself forward from one stage to the next, or out of this
* pipeline entirely.
file write `idx' "<h3>Output files by pipeline stage</h3>" _n
file write `idx' `"<p class=meta>Only the files that carry the population forward - diagnostic-only <code>diag_*.dta</code> files (feeding each stage's own *B summary tab) are not listed. Paths are relative to <code>$dir_data</code> unless noted.</p>"' _n
file write `idx' `"<table><thead><tr><th>Stage</th><th>Output file(s)</th><th>Role</th></tr></thead><tbody>"' _n
file write `idx' `"<tr><td>02: raw panel</td><td><code>02_pre_drop.dta</code><br><code>`cc'-SILC_pooled_all_obs_02.dta</code></td><td><code>02_pre_drop.dta</code> is a pre-cutoff snapshot (before the <code>swv &gt;= first_sim_year - 1</code> filter); <code>`cc'-SILC_pooled_all_obs_02.dta</code> is the final output and 03's own INPUT.</td></tr>"' _n
file write `idx' `"<tr><td>03: benefit units</td><td><code>`cc'-SILC_pooled_all_obs_03.dta</code></td><td>Person-level panel with benefit-unit variables added (<code>idbenefitunit</code>, <code>idbupartner</code>, child/adult role) - incomplete households flagged (<code>dropObs</code>) but not yet removed. 04's own INPUT.</td></tr>"' _n
file write `idx' `"<tr><td>04: reweight</td><td><code>`cc'-SILC_pooled_all_obs_04.dta</code><br><code>population_initial_fs_`cc'_YYYY.dta</code> (one per year)</td><td>Household completeness weights rescaled (<code>dwt</code>); flagged incomplete households still present. 05's own INPUT.</td></tr>"' _n
file write `idx' `"<tr><td>05: drop/slice/refactor</td><td><code>`cc'_pooled_ipop_pre.dta</code><br><code>`cc'_pooled_ipop.dta</code><br><code>refactored/population_initial_`cc'_YYYY.dta</code> + matching <code>.csv</code> (one pair per year)</td><td>Incomplete households actually dropped here, weights rescaled to Finland's real population. <code>`cc'_pooled_ipop.dta</code> is what every <code>regression_estimates/FI</code> script loads (<code>dir_input_data</code>); the per-year CSVs are SimPathsFI's own final simulation input - <b>copy by hand</b> to <code>input/FI/InitialPopulations/</code> before a Java <code>-Setup</code> run (see README.md's data table).</td></tr>"' _n
file write `idx' `"<tr><td>06: yearly data check</td><td><code>population_initial_`cc'_sumstats.xlsx</code></td><td>Regression-checking summary stats (N/mean/sd/min/max by year) comparing a pipeline re-run against a previous one. <span class=missing-note>Not yet wired into 00_master_data_set_construction_FI.do - runs standalone only.</span></td></tr>"' _n
file write `idx' "</tbody></table>" _n

file write `idx' "</div>" _n

* --- Tab 2: 02B panel summary (iframe) ---
file write `idx' `"<div class=tab-content id=t02b>"' _n
if fileexists("`work_path'/`html2fname'") == 0 {
    file write `idx' `"<p class=missing-note>`html2fname' not found in `work_path' - run 02_create_variables_FI.do (or 02B_panel_summary_FI.do) to generate it.</p>"' _n
}
else {
    file write `idx' `"<iframe src="`html2fname'"></iframe>"' _n
}
file write `idx' "</div>" _n

* --- Tab 3: 03B benefit-unit summary (iframe) ---
file write `idx' `"<div class=tab-content id=t03b>"' _n
if fileexists("`work_path'/`html3fname'") == 0 {
    file write `idx' `"<p class=missing-note>`html3fname' not found in `work_path' - run 03_create_benefit_units_FI.do (or 03B_benefitunit_summary_FI.do) to generate it.</p>"' _n
}
else {
    file write `idx' `"<iframe src="`html3fname'"></iframe>"' _n
}
file write `idx' "</div>" _n

* --- Tab 4: 04B reweight summary (iframe) ---
file write `idx' `"<div class=tab-content id=t04b>"' _n
if fileexists("`work_path'/`html4fname'") == 0 {
    file write `idx' `"<p class=missing-note>`html4fname' not found in `work_path' - run 04_reweight_FI.do (or 04B_reweight_summary_FI.do) to generate it.</p>"' _n
}
else {
    file write `idx' `"<iframe src="`html4fname'"></iframe>"' _n
}
file write `idx' "</div>" _n

* --- Tab 5: 05B final population summary (iframe) ---
file write `idx' `"<div class=tab-content id=t05b>"' _n
if fileexists("`work_path'/`html5fname'") == 0 {
    file write `idx' `"<p class=missing-note>`html5fname' not found in `work_path' - run 05_drop_hholds_slice_and_refactoring_FI.do (or 05B_finalpop_summary_FI.do) to generate it.</p>"' _n
}
else {
    file write `idx' `"<iframe src="`html5fname'"></iframe>"' _n
}
file write `idx' "</div>" _n

* --- Tab 6: 06B yearly data check summary (iframe) ---
file write `idx' `"<div class=tab-content id=t06b>"' _n
if fileexists("`work_path'/`html6fname'") == 0 {
    file write `idx' `"<p class=missing-note>`html6fname' not found in `work_path' - run 06_check_yearly_data_FI.do (or 06B_summary_FI.do) to generate it.</p>"' _n
}
else {
    file write `idx' `"<iframe src="`html6fname'"></iframe>"' _n
}
file write `idx' "</div>" _n

file write `idx' "</body></html>" _n
file close `idx'

// FI adaptation (2026-09-04, tiinasav): single copy to the real network
// destination - see 02B_panel_summary_FI.do's matching note.
capture shell rm "`idxfile'"
shell cp "`idxfile_local'" "`idxfile'"

display "Index page saved to:"
display "  `idxfile'"
