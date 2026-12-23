/*******************************************************************************
* PROJECT:          SimPathsFI
* DO-FILE NAME:     02B_panel_summary_FI.do
* DESCRIPTION:      Produces an HTML summary of the EU-SILC panel master files
*                   (MasterR, MasterP, MasterD, MasterH) by country, year and NUTS1 region.
*
* OUTPUT:           panel_summary_FI.html  (open in any browser; print to PDF)
*                   index.html - tabbed landing page, written at the very end
*                     of this same script run (see the "INDEX.HTML" section
*                     near the bottom). 3 tabs: (1) Dataset sizes - D/H/R/P
*                     totals by country, rendered directly, not linked; (2)
*                     02B: Panel summary - this file's own panel_summary_FI.html,
*                     embedded via <iframe>; (3) 03B: Benefit unit summary -
*                     benefitunit_summary_FI.html (from
*                     03B_benefitunit_summary_FI.do), embedded via <iframe> if
*                     it exists, otherwise a "not yet generated" note. This is
*                     the one file to open first/bookmark - it links to
*                     everything else.
*
* AUTHORS:          Tiina Sävilammi
* LAST UPDATE:      December 2026 TS
********************************************************************************
* HOW TO RUN
* ----------
* Option A — automatically at the end of 02_create_variables_FI.do:
*   That script now calls "do $dir_do/02B_panel_summary_FI.do" as its own
*   last step, once every diag_*.dta/PNG it produces exists, so
*   panel_summary_FI.html and index.html are always regenerated
*   immediately after a 02 run - no separate manual step required.
*   FI adaptation (2026-08-25, tiinasav): 00A_master_conditions_FI.do must
*   now be run MANUALLY, first, in this same Stata session (it sets all
*   $dir_* globals itself, plus $age_max_topcode/$country) - at the
*   user's explicit request, 00_master_data_set_construction_FI.do no
*   longer calls 00A internally; it requires it to have already been run
*   and stops with a clear error otherwise (see that file's own note).
*
* Option B — standalone, any time during development:
*   Uncomment and edit the three locals in the CONFIGURATION section below,
*   then run this file directly (e.g. to re-render after only editing this
*   file's own tables/text, without re-running the whole of 02).
*
* OUTPUT TABLES
* -------------
* FI adaptation (2026-07-28, tiinasav): this list originally covered only
* Tables 1-2 and was already stale by the time the report grew to 21 tables
* - rather than duplicate-and-inevitably-drift-out-of-sync again, the
* authoritative, always-current list is the "Contents" section generated at
* the top of the HTML output itself (one <li> per table/figure, id=tN/figN
* anchors on each <h2> below). See that for the full, current outline
* covering: observations by country/year (1), raw NUTS1/NUTS2 region
* coverage (2-3), final generated region grouping (4), rotation groups (5),
* activity-status raw-level crosswalks (6-9), weights (10), health
* (11, 16, 19), fertility (12), family relations (13), age construction/
* imputation (14-15), education (17-18), assumption/consistency flags (20),
* wages (21), income (22), hours worked by band/year/gender (23).
* FI adaptation (2026-08-21, tiinasav): added a new Table 4 (drgn1, the
* final generated region grouping) positioned directly after the raw NUTS1/
* NUTS2 tables (2-3) it's compared against, renumbering every table that
* used to follow it (old Tables 4-21 -> new Tables 5-22) - at the user's
* request, so the generated grouping sits next to the raw coverage it's
* meant to be read alongside, instead of at the very end of the report.
*
* FI adaptation (2026-07-29, tiinasav): added a plain-English "Overview"
* section (right after the country filter, before Contents) describing
* what this script's own source file, 02_create_variables_FI.do, actually
* does - matching 03B_benefitunit_summary_FI.do/04B_reweight_summary_FI.do's
* own Overview sections, at the user's request. The Contents list above
* remains the authoritative, always-current table outline; the Overview is
* a narrative summary, not a substitute for it.
*
* FI adaptation (2026-12-18, tiinasav): Tables 34-37 (long-term sick or
* disabled, dlltsd, and work) are computed by
* input_processing/diag_disabled_work_FI.do, which this script runs just
* before writing them, so a run of 02 or of this file on its own refreshes
* them. Every other table reads the diag files of 02_create_variables_FI.do.
*******************************************************************************/


/* ============================================================
   CONFIGURATION — edit only if running standalone (Option B)
   ============================================================ */

// local dir_long_eusilc "/path/to/eusilc_panel"
// local dir_work        "/path/to/SimPathsFI/input_processing"
// local country         "FI"
// local dir_data        "/path/to/SimPathsFI/input_processing/data"
// FI adaptation (2026-07-06, tiinasav): dir_data added for standalone use (Section 8 diagnostic file)
// local age_max_topcode "80"
// FI adaptation (2026-07-27, tiinasav): EU-SILC age top-coding threshold, set
// per country in 00A_master_conditions_FI.do ($age_max_topcode). Used here for
// Table 14's age-band boundary/labels and column headers/thresholds (all
// three stages), instead of hardcoding 78 (PL's value; FI's is 80).

/* resolve: use globals if set, otherwise fall back to locals above */
local masters_path    = cond("${dir_long_eusilc}" != "", "${dir_long_eusilc}", "`dir_long_eusilc'")
local work_path       = cond("${dir_work}"    != "", "${dir_work}",    "`dir_work'")
local cc              = cond("${country}"     != "", "${country}",     "`country'")
local age_max_topcode = cond("${age_max_topcode}" != "", "${age_max_topcode}", "`age_max_topcode'")

// FI adaptation (2026-07-29, tiinasav): defend against an empty `cc' -
// neither ${country} nor the standalone `country' local set (e.g. this
// script run in a fresh Stata session without 00A_master_conditions_FI.do
// having been run first) silently produced malformed filenames like
// "panel_summary_.html" (missing the country segment entirely) instead of
// "panel_summary_FI.html" - both this file's own outfile and index.html's
// reference to it used the same empty `cc', so they still matched each
// other, but neither matched what a normal run produces, and the actual
// cause (missing ${country}) was easy to miss. This pipeline only ever
// targets FI, so default to that instead of silently writing a
// broken/inconsistent filename.
if "`cc'" == "" {
    display as error "WARNING: neither the country global nor the standalone country local is set - defaulting to FI. If this run was meant to process a different country, or you expected the country global to already be set (e.g. from 00A_master_conditions_FI.do), check that before trusting this output."
    local cc "FI"
}

// FI adaptation (2026-08-26, tiinasav): unlike `cc' above, masters_path has
// no sensible default - a real bug hit by the user showed why: with
// dir_long_eusilc unset (00A_master_conditions_FI.do not run first),
// masters_path silently resolved to an empty string and the "use
// `masters_path'/MasterR.dta" call below failed with Stata's generic
// "file /MasterR.dta not found" (r(601)) - technically correct, but gives
// no hint that the real cause was a missing global three steps upstream.
// Hard-stop here instead, naming the actual missing global.
if "`masters_path'" == "" {
    display as error "02B_panel_summary_FI.do: dir_long_eusilc is not set (masters_path resolved to empty)."
    display as error "Run 00A_master_conditions_FI.do first (in this same Stata session) - it sets dir_long_eusilc, along with the other required directory globals - then re-run this file."
    exit 198
}

local outfile "`work_path'/panel_summary_`cc'.html"


/* ============================================================
   SETUP
   ============================================================ */

cap log close
set more off

display " "
display "========================================================"
display "EU-SILC panel summary — `cc'"
display "Master files: `masters_path'"
display "Output:       `outfile'"
display "========================================================"


/* ============================================================
   COLLECT DATA
   ============================================================ */

/* 1. MasterR — all persons */
display "--- Loading MasterR ---"
use "`masters_path'/MasterR.dta", clear
bysort upid: gen n_years_in_panel = _N
gen byte obs = 1
collapse ///
    (sum)  n_persons       = obs              ///
    (sum)  wpop_persons    = rb060s           ///
    (mean) avg_panel_depth = n_years_in_panel ///
    , by(country year)
tempfile sum_r
save `sum_r'

/* 2. MasterP — adults 16+ */
display "--- Loading MasterP ---"
use "`masters_path'/MasterP.dta", clear
gen byte obs = 1
collapse ///
    (sum) n_adults    = obs    ///
    (sum) wpop_adults = pb080s ///
    , by(country year)
tempfile sum_p
save `sum_p'

/* 3. MasterD — households, NUTS1, NUTS2, and rotation groups */
display "--- Loading MasterD ---"
use "`masters_path'/MasterD.dta", clear

gen nuts1 = substr(db040, 1, 3)
gen nuts2 = db040
replace nuts1 = "(miss)" if nuts1 == "" | nuts1 == "." | length(db040) == 0
replace nuts2 = "(miss)" if nuts2 == "" | nuts2 == "."
gen byte obs = 1

preserve
    collapse (sum) n_hh_nuts = obs, by(country year nuts1)
    tempfile sum_nuts1
    save `sum_nuts1'
restore

preserve
    collapse (sum) n_hh_nuts = obs, by(country year nuts2)
    tempfile sum_nuts2
    save `sum_nuts2'
restore

preserve
    gen rgrp = string(db075)
    replace rgrp = "(miss)" if db075 == . | db075 == 0
    collapse (sum) n_hh_rgrp = obs, by(country year rgrp)
    tempfile sum_rgrp
    save `sum_rgrp'
restore

collapse (sum) n_households = obs, by(country year)
tempfile sum_d
save `sum_d'

/* 4. MasterH — household data */
display "--- Loading MasterH ---"
use "`masters_path'/MasterH.dta", clear
gen byte obs = 1
collapse (sum) n_hh_H = obs, by(country year)
tempfile sum_h
save `sum_h'

/* 5. Main combined table */
display "--- Merging ---"
use `sum_r', clear
merge 1:1 country year using `sum_p', nogen
merge 1:1 country year using `sum_d', nogen
merge 1:1 country year using `sum_h', nogen
sort country year

gen mean_hh_persons = n_persons   / n_households
gen mean_hh_adults  = n_adults    / n_households
gen share_adults    = wpop_adults / wpop_persons * 100

tempfile summary_main
save `summary_main'


/* ============================================================
   WRITE HTML
   ============================================================ */

local ts = c(current_date) + " " + c(current_time)

// FI adaptation (2026-09-04, tiinasav): `fh' stays open for the entire rest
// of this script (hundreds of individual "file write" calls - CSS, JS, TOC,
// then every table). A real run hit "I/O error r(691)" partway through
// Table 2 (data_construction/FI/02_create_variables_FI.do:600's own
// reshape, right after this file's own equivalent NUTS1 loop), on a network
// (GVFS/SMB) mount - same failure family as this project's other
// FUSE/network-mount write-reliability issues (see CLAUDE.md's
// Read-Only-Save Workaround), just triggered by many small writes to one
// long-open handle rather than a single save. Route the whole write through
// local disk instead, per the same "outreg2 writes to /tmp, then one final
// copy" pattern already established there - only that single, final copy
// touches the network-mounted destination. `outfile' itself is left
// pointing at the real destination everywhere else in this script (the
// final display message, and index.html's own reference to this file).
local outfile_local "/tmp/simpathsfi_panel_summary_`cc'.html"
if fileexists("`outfile_local'") shell rm "`outfile_local'"

tempname fh
file open `fh' using "`outfile_local'", write replace

/* HEAD */
file write `fh' "<!DOCTYPE html>" _n
file write `fh' `"<html lang="en">"' _n
file write `fh' "<head><meta charset=UTF-8>" _n
file write `fh' "<title>EU-SILC Panel Summary</title>" _n
* FI adaptation (2026-07-30, tiinasav): favicon, added at the user's
* request - same inline SVG data URI (self-contained, no separate file)
* used across all four FI HTML reports; see index_FI.do for the full
* rationale.
file write `fh' `"<link rel=icon type=image/svg+xml href="data:image/svg+xml,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 32 32'><circle cx='16' cy='10' r='6.5' fill='%230055a4'/><path d='M5 30 C5 19 10 15 16 15 C22 15 27 19 27 30 Z' fill='%230055a4'/></svg>">"' _n
file write `fh' "<style>" _n
file write `fh' "body{font-family:-apple-system,BlinkMacSystemFont,'Segoe UI',sans-serif;font-size:13px;max-width:1200px;margin:2rem auto;padding:0 1.5rem;color:#1a1a1a}" _n
file write `fh' "h1{font-size:1.35rem;border-bottom:2px solid #1a1a1a;padding-bottom:.4rem;margin-bottom:.3rem}" _n
file write `fh' "h2{font-size:1rem;margin-top:2.5rem;margin-bottom:.4rem;padding-left:.5rem;border-left:3px solid #2c3e50;color:#2c3e50}" _n
file write `fh' "h3{font-size:.9rem;margin-top:1.2rem;margin-bottom:.3rem;color:#555}" _n
file write `fh' ".meta{color:#888;font-size:11px;margin-bottom:1.5rem}" _n
file write `fh' ".scroll{overflow-x:auto;margin-bottom:1.5rem}" _n
file write `fh' "table{border-collapse:collapse;font-size:12px;white-space:nowrap}" _n
file write `fh' "th{background:#2c3e50;color:#fff;padding:5px 10px;text-align:left;font-weight:500}" _n
file write `fh' "th.r,td.r{text-align:right;font-variant-numeric:tabular-nums}" _n
file write `fh' "td{padding:4px 10px;border-bottom:1px solid #e8e8e8}" _n
file write `fh' "tr:nth-child(even){background:#f9f9f9}" _n
file write `fh' "tr:hover{background:#eef3f8}" _n
file write `fh' ".miss{color:#ccc}" _n
file write `fh' ".filter-bar{margin-bottom:1.5rem;padding:.6rem 1rem;background:#f5f5f5;border-radius:4px;display:flex;align-items:center;gap:.8rem}" _n
file write `fh' ".filter-bar label{font-weight:600;font-size:12px;white-space:nowrap}" _n
file write `fh' ".filter-bar select{font-size:12px;padding:3px 8px;border:1px solid #ccc;border-radius:3px;background:#fff;cursor:pointer}" _n
file write `fh' "tr.hidden,div.country-block.hidden{display:none}" _n
file write `fh' "tfoot tr{background:#e8edf2;font-weight:600}" _n
file write `fh' "tfoot td{border-top:2px solid #2c3e50}" _n
file write `fh' ".ok{color:#27ae60;font-size:10px}" _n
file write `fh' ".warn{color:#e67e22;font-size:10px}" _n
file write `fh' "dl{font-size:12px;margin:.5rem 0 1rem;color:#444}" _n
file write `fh' "dt{font-weight:600;margin-top:.4rem;display:inline}" _n
file write `fh' "dd{display:inline;margin:0 0 0 .3rem}" _n
file write `fh' "dd::after{display:block;content:''}" _n
file write `fh' "td.grp-emp{background:#ecfdf5}" _n
file write `fh' "td.grp-stu{background:#eff6ff}" _n
file write `fh' "td.grp-noe{background:#fff7ed}" _n
file write `fh' "td.grp-ret{background:#f5f3ff}" _n
file write `fh' "th.grp-emp{background:#15803d}" _n
file write `fh' "th.grp-stu{background:#1d4ed8}" _n
file write `fh' "th.grp-noe{background:#c2410c}" _n
file write `fh' "th.grp-ret{background:#6d28d9}" _n
file write `fh' ".grp-start{border-left:3px solid #1a1a1a}" _n
// FI adaptation (2026-07-28, tiinasav): neutral grey for a "structurally not
// applicable" column group (Table 19's Not applicable) - distinct from the
// green/orange/purple observed-to-imputed continuum, since N/A isn't a
// stage on that continuum at all.
file write `fh' "td.grp-na{background:#f3f4f6}" _n
file write `fh' "th.grp-na{background:#6b7280}" _n
// FI adaptation (2026-07-28, tiinasav): compact colour-badge legend, added
// at the top of Table 19/20 (before the long prose paragraph) - a quick
// visual key tying each pipeline stage's colour directly to its short
// label and underlying code, for consistency between colours, labels, and
// prose across sections.
file write `fh' ".stage-badge{display:inline-block;padding:2px 10px;border-radius:12px;font-weight:600;font-size:12px}" _n
// FI adaptation (2026-07-27, tiinasav): reuses Table 7's green/orange/purple
// palette for Table 16's Interviewed/Not interviewed/Imputed column groups,
// so the "achieved data / structurally absent / model-derived" distinction
// reads consistently with the rest of the report.
file write `fh' "td.grp-int{background:#ecfdf5}" _n
file write `fh' "td.grp-notint{background:#fff7ed}" _n
file write `fh' "td.grp-imp{background:#f5f3ff}" _n
file write `fh' "th.grp-int{background:#15803d}" _n
file write `fh' "th.grp-notint{background:#c2410c}" _n
file write `fh' "th.grp-imp{background:#6d28d9}" _n
file write `fh' ".chart-legend{display:flex;gap:1.2rem;margin:.3rem 0 1.5rem;font-size:12px;align-items:center;flex-wrap:wrap}" _n
file write `fh' ".chart-legend .dot{display:inline-block;width:10px;height:10px;border-radius:50%;margin-right:.35rem;vertical-align:middle}" _n
file write `fh' ".t7-mode-pct .v-n{display:none}" _n
file write `fh' ".t7-mode-n .v-pct{display:none}" _n
file write `fh' ".t8-mode-pct .v-n{display:none}" _n
file write `fh' ".t8-mode-n .v-pct{display:none}" _n
file write `fh' ".t9-mode-pct .v-n{display:none}" _n
file write `fh' ".t9-mode-n .v-pct{display:none}" _n
file write `fh' ".t16-mode-pct .v-n{display:none}" _n
file write `fh' ".t16-mode-n .v-pct{display:none}" _n
file write `fh' ".t18edu-mode-pct .v-n{display:none}" _n
file write `fh' ".t18edu-mode-n .v-pct{display:none}" _n
file write `fh' ".fi-only-badge{display:inline-block;margin-left:.6rem;padding:1px 8px;font-size:10px;font-weight:600;color:#7c2d12;background:#fef3c7;border-radius:10px;vertical-align:middle}" _n
// FI adaptation (2026-08-21, tiinasav): source-type badge, added at the
// user's request so every table's Source line states at a glance whether
// its data comes from the raw EU-SILC master panel, a diag_*.dta file
// generated by a specific section of 02_create_variables_FI.do, or (for
// Table 6) is a static hand-written reference table with no data
// dependency at all - distinct from the existing fi-only-badge above,
// which flags country-filter scope, not data provenance.
file write `fh' ".src-badge{display:inline-block;padding:1px 7px;margin-right:.4rem;font-size:10px;font-weight:600;border-radius:3px;vertical-align:middle;white-space:nowrap}" _n
file write `fh' ".src-badge.src-raw{color:#1e40af;background:#dbeafe}" _n
file write `fh' ".src-badge.src-gen{color:#166534;background:#dcfce7}" _n
file write `fh' ".src-badge.src-static{color:#374151;background:#f3f4f6}" _n
// FI adaptation (2026-10-19, tiinasav): colour for external benchmark
// figures (Statistics Finland and other outside sources), used for their
// table columns and source badge across the FI reports.
file write `fh' ".src-badge.src-ext{color:#5b21b6;background:#ede9fe}" _n
file write `fh' "th.ext{background:#6d28d9}td.ext{background:#f5f3ff;color:#5b21b6}" _n
// FI adaptation (2026-07-28, tiinasav): table-of-contents styling - added
// so the HTML report gives an at-a-glance outline of everything
// 02_create_variables_FI.do does, not just a linear scroll through 21
// tables with no index.
file write `fh' ".toc{columns:2;column-gap:2.5rem;font-size:13px;line-height:1.5;margin:0 0 1.5rem;max-width:1000px}" _n
file write `fh' ".toc li{margin-bottom:3px;break-inside:avoid}" _n
file write `fh' ".toc a{color:#1d4ed8;text-decoration:none}" _n
file write `fh' ".toc a:hover{text-decoration:underline}" _n
file write `fh' ".agebar-legend{display:flex;gap:1rem;margin-bottom:.8rem;font-size:11px;flex-wrap:wrap;color:#444}" _n
file write `fh' ".agebar-legend .swatch{display:inline-block;width:10px;height:10px;border-radius:2px;margin-right:4px;vertical-align:middle}" _n
file write `fh' ".agebar-row{display:flex;align-items:center;gap:.6rem;margin-bottom:3px}" _n
file write `fh' ".agebar-yr{width:40px;font-size:12px;font-variant-numeric:tabular-nums}" _n
file write `fh' ".agebar-track{flex:1;display:flex;height:18px;border-radius:2px;overflow:hidden;background:#eee;min-width:300px}" _n
// FI adaptation (2026-07-27, tiinasav): switched from float:left to a flex
// child - with float, the browser rounds each span's width to a whole pixel
// independently, and the cumulative rounding shortfall across 6 stacked spans
// (usually a sub-pixel, invisible sliver) becomes visible as a grey gap when
// the last (80+) band is unusually narrow (seen in years where that band's
// share was only 1-4%, e.g. 2011/2019/2020/2023) - flex layout distributes
// the same widths without leaving a trailing gap.
file write `fh' ".agebar-track span{display:block;height:100%;flex-shrink:0}" _n
file write `fh' ".agebar-n{width:70px;text-align:right;font-size:11px;color:#888;font-variant-numeric:tabular-nums}" _n
file write `fh' "figure{margin:0 0 1.8rem 0}" _n
file write `fh' "figure img{max-width:100%;border:1px solid #ddd;border-radius:4px}" _n
file write `fh' "figcaption{margin-top:.4rem;font-size:12px;color:#555;max-width:700px}" _n
file write `fh' "</style>" _n
file write `fh' "<script>" _n
file write `fh' "function filterCountry(v){" _n
file write `fh' "  document.querySelectorAll('tbody tr[data-country]').forEach(r=>{" _n
file write `fh' "    r.classList.toggle('hidden',v!=='all'&&r.dataset.country!==v)});" _n
file write `fh' "  document.querySelectorAll('.country-block').forEach(b=>{" _n
file write `fh' "    b.classList.toggle('hidden',v!=='all'&&b.dataset.country!==v)})" _n
file write `fh' "}" _n
file write `fh' "function setT7Mode(m){" _n
file write `fh' "  var el = document.getElementById('t7wrap');" _n
file write `fh' "  if(el){ el.className = 'scroll t6-mode-' + m }" _n
file write `fh' "}" _n
file write `fh' "function setT8Mode(m){" _n
file write `fh' "  var el = document.getElementById('t8wrap');" _n
file write `fh' "  if(el){ el.className = 'scroll t7-mode-' + m }" _n
file write `fh' "}" _n
file write `fh' "function setT9Mode(m){" _n
file write `fh' "  var el = document.getElementById('t9wrap');" _n
file write `fh' "  if(el){ el.className = 'scroll t8-mode-' + m }" _n
file write `fh' "}" _n
file write `fh' "function setT16Mode(m){" _n
file write `fh' "  var el = document.getElementById('t16wrap');" _n
file write `fh' "  if(el){ el.className = 'scroll t15-mode-' + m }" _n
file write `fh' "}" _n
file write `fh' "function setT18eduMode(m){" _n
file write `fh' "  var el = document.getElementById('t18eduwrap');" _n
file write `fh' "  if(el){ el.className = 'scroll t17edu-mode-' + m }" _n
file write `fh' "}" _n
file write `fh' "</script>" _n
file write `fh' "</head><body>" _n

/* HEADER + COUNTRY FILTER */
file write `fh' "<h1>EU-SILC Panel Summary</h1>" _n
file write `fh' `"<p class=meta>Generated: `ts'&nbsp;&nbsp;Master files: `masters_path'</p>"' _n
* FI adaptation (2026-09-25, tiinasav): run time of 02_create_variables_FI.do, from the global
* rt_secs_dc02 it sets right before calling this report.
if "${rt_secs_dc02}" != "" {
    local rt_s = ${rt_secs_dc02}
    local rt_txt "`rt_s' s"
    if `rt_s' >= 60 local rt_txt = trim(string(`rt_s' / 60, "%9.1f")) + " min (`rt_s' s)"
    file write `fh' `"<p class=meta>Run time of 02_create_variables_FI.do: <b>`rt_txt'</b>.</p>"' _n
}

/* build dropdown from countries in data */
use `summary_main', clear
levelsof country, local(all_countries)

* FI adaptation (2026-07-10, tiinasav): default the country filter to FI
* (still selectable back to "All countries" or any other country present)
* rather than showing every country's rows on load - "all" stays available,
* just not the default. Falls back to "all" if FI isn't in this run's data.
local default_country = cond(strpos(" `all_countries' ", " FI ") > 0, "FI", "all")
local all_sel = cond("`default_country'" == "all", " selected", "")
file write `fh' `"<div class=filter-bar><label>Show country:</label><select onchange="filterCountry(this.value)">"' _n
file write `fh' `"<option value=all`all_sel'>All countries</option>"' _n
// FI adaptation (2026-07-29, tiinasav): iterator renamed from `cc' to
// `ctry_i' - it was silently clobbering the pipeline-wide `local cc'
// (used everywhere downstream for outfile/html2fname/idxfile etc, set
// once in the CONFIG section above) for the rest of the script's
// execution, since `foreach var of local list' does not restore a
// pre-existing local of the same name afterwards. This was the root
// cause of index.html ending up looking for "panel_summary_.html".
foreach ctry_i of local all_countries {
    local ctry_i_sel = cond("`ctry_i'" == "`default_country'", " selected", "")
    file write `fh' `"<option value="`ctry_i'"`ctry_i_sel'>`ctry_i'</option>"' _n
}
file write `fh' "</select></div>" _n

/* OVERVIEW */
// FI adaptation (2026-07-29, tiinasav): narrative description of what
// 02_create_variables_FI.do actually does, added at the user's request to
// match 03B_benefitunit_summary_FI.do/04B_reweight_summary_FI.do's own
// Overview sections - so the html is readable on its own, without opening
// the do-file, for the same reason the Contents/TOC below was added
// earlier (2026-07-28): 23 tables is a lot to skim blind.
file write `fh' `"<h2 id=overview>Overview</h2>"' _n
file write `fh' `"<p class=meta style=max-width:1000px>This script builds the core person-level simulation variables from the raw pooled EU-SILC panel (output of 01_prepare_pooled_data_FI.do), imposing the consistency assumptions set out in 00A_master_conditions_FI.do, and produces the panel this report itself summarises.</p>"' _n
file write `fh' `"<p class=meta style=max-width:1000px><b>1. Age and demographics:</b> age (<code>dag</code>) is built from interview age where available, otherwise age at end of interview year; ages at or above a country-specific ceiling are top-coded and re-imputed from a log-normal draw informed by national population-by-age statistics (Table 14). Region (<code>db040</code>) is collapsed into a small number of stable NUTS groups, <code>drgn1</code> (raw coverage: Tables 2-3; the generated grouping actually used downstream: Table 4); household/family links (parent, partner, rotation group) are tracked across waves (Tables 5, 13); PL030/PL031/PL032 activity-status codes are cross-walked to a consistent scale across years (Tables 6-7).</p>"' _n
file write `fh' `"<p class=meta style=max-width:1000px><b>2. Health:</b> self-assessed health (<code>dhe</code>, 1-5 scale) is imputed with a generalised ordered logit model where missing, and cross-checked against whether the interview was self- or proxy-answered (Tables 11, 16, 19).</p>"' _n
file write `fh' `"<p class=meta style=max-width:1000px><b>3. Education:</b> a 3/4-category ISCED-based education variable (<code>deh_c3</code>/<code>deh_c4</code>) is constructed, then imputed (deductively where possible, otherwise via another generalised ordered logit model) where missing - including a collinearity check against age, since both matter for later labour-market modelling (Tables 17-18).</p>"' _n
file write `fh' `"<p class=meta style=max-width:1000px><b>4. Labour market and wages:</b> activity status (<code>les_c3</code>/<code>les_c4</code>: employed/student/not-employed, plus retired) is made internally consistent with reported hours of work (<code>lhw</code>) - e.g. zero hours implies not working and vice versa; real hourly and annual wages are resolved via donor-based imputation where missing and deflated to a base year using the HICP index (Tables 8-10, 21-22); the observed hours-of-work distribution by year and gender (Table 23) informs the weekly-hours category cutoffs used by the labour-supply utility model.</p>"' _n
file write `fh' `"<p class=meta style=max-width:1000px><b>5. Retirement, disability, fertility:</b> retirement is enforced as an absorbing state within country-specific minimum/maximum ages; disability (<code>dlltsd</code>) is treated as a subsample of the not-employed population (Tables 34-37 show where <code>dlltsd</code> comes from each year and how many persons with <code>dlltsd</code> = 1 work); a dummy flags women of fertile age with a newly reported child (Table 12).</p>"' _n
file write `fh' `"<p class=meta style=max-width:1000px><b>6. Consistency flags:</b> every assumption-driven adjustment this script makes (health/education/wage/age imputations, hours/activity-status fixes, retirement/disability overrides) is counted and consolidated into one flag table (Table 20), previously only ever written to <code>flag_descriptives.xlsx</code>.</p>"' _n
// FI adaptation (2026-10-15, tiinasav): overview item 7 for Tables 26-31.
file write `fh' `"<p class=meta style=max-width:1000px><b>7. Wellbeing and financial distress:</b> inputs for the life satisfaction (DLS1/DLS2), financial distress and H1 transition models ported from the UK SimPaths wellbeing module - life satisfaction from PW010 (2021 onward, selected respondent only), financial distress from HS120, real equivalised disposable income and the at-risk-of-poverty flag from HY020/HX050, benefit receipt from HY060G/HY070G, weekly hours bands from PL060, and the year-on-year employment and poverty transitions (Tables 26-31, Figures 22-25). Table 29 flags the 2021 activity-status break; Table 30 shows the 2026-10-15 change to <code>dhh_owned</code> in waves without HH021.</p>"' _n

// FI adaptation (2026-07-28, tiinasav): table of contents, so the report
// can be skimmed for an outline of what 02_create_variables_FI.do does
// (age/health/education/family construction and imputation, weights,
// wages, income, retirement/hours/disability/unemployment assumption
// flags, collinearity checks) without scrolling through all 23 tables
// linearly. id=tN/figN anchors added to each corresponding <h2> below.
file write `fh' `"<h2 id=toc>Contents</h2>"' _n
file write `fh' "<ul class=toc>" _n
file write `fh' `"<li><a href=#overview>Overview</a></li>"' _n
file write `fh' `"<li><a href=#t1>Table 1: Observations by country and year</a></li>"' _n
file write `fh' `"<li><a href=#t2>Table 2: Households by NUTS1 region</a></li>"' _n
file write `fh' `"<li><a href=#t3>Table 3: Households by NUTS2 region</a></li>"' _n
file write `fh' `"<li><a href=#t4>Table 4: Final generated region (drgn1) by year</a></li>"' _n
file write `fh' `"<li><a href=#t5>Table 5: Households by rotation group</a></li>"' _n
file write `fh' `"<li><a href=#t5b>pb030/has_status data preparation (Table 5B/Figure 5B removed)</a></li>"' _n
file write `fh' `"<li><a href=#t5c>Table 5C: pb030 duplicate check on pooled panel (post-fix)</a></li>"' _n
file write `fh' `"<li><a href=#t6>Table 6: PL030/PL031/PL032 level crosswalk</a></li>"' _n
file write `fh' `"<li><a href=#t7>Table 7: PL030/PL031/PL032 raw levels by year</a></li>"' _n
file write `fh' `"<li><a href=#fig1>Figure 1: les_c4 categories over time</a></li>"' _n
file write `fh' `"<li><a href=#t8>Table 8: Activity status variable coverage</a></li>"' _n
file write `fh' `"<li><a href=#t9>Table 9: Activity level by positive labour income</a></li>"' _n
file write `fh' `"<li><a href=#fig2>Figure 2: les_c4 with positive labour income over time</a></li>"' _n
file write `fh' `"<li><a href=#t10>Table 10: Individual weights by year</a></li>"' _n
file write `fh' `"<li><a href=#t11>Table 11: Self-assessed health (ph010) by year</a></li>"' _n
file write `fh' `"<li><a href=#t12>Table 12: Age of women with a new-born child</a></li>"' _n
file write `fh' `"<li><a href=#t13>Table 13: Family relations by year</a></li>"' _n
file write `fh' `"<li><a href=#t14>Table 14: Age (dag) through the pipeline</a></li>"' _n
file write `fh' `"<li><a href=#t15>Table 15: Diagnostic graphs (Figures 3-25)</a></li>"' _n
file write `fh' `"<li><a href=#t16>Table 16: Self-assessed health by respondent-selection status</a></li>"' _n
file write `fh' `"<li><a href=#t17>Table 17: Education model cross-tab + collinearity check</a></li>"' _n
file write `fh' `"<li><a href=#t18>Table 18: Education construction and imputation pipeline</a></li>"' _n
file write `fh' `"<li><a href=#t19>Table 19: Health status imputation resolution</a></li>"' _n
file write `fh' `"<li><a href=#t19b>Table 19b: Imputed vs observed health by sex and age group</a></li>"' _n
file write `fh' `"<li><a href=#t20>Table 20: Model assumption/consistency flags</a></li>"' _n
file write `fh' `"<li><a href=#t21>Table 21: Real hourly wage resolution</a></li>"' _n
file write `fh' `"<li><a href=#t22>Table 22: Income components overview</a></li>"' _n
file write `fh' `"<li><a href=#t23>Table 23: Weekly hours worked, by band/year/gender</a></li>"' _n
file write `fh' `"<li><a href=#fig19>Figure 19: Weekly hours worked (lhw) by gender, single-year view</a></li>"' _n
file write `fh' `"<li><a href=#t24>Table 24: Employment status by single-year age, 2011-2023 pooled (retirement-age check)</a></li>"' _n
file write `fh' `"<li><a href=#t25>Table 25: Employment % by single-year age and panel year</a></li>"' _n
// FI adaptation (2026-10-15, tiinasav): Tables 26-31, wellbeing and
// financial distress inputs (see the SECTIONS 26-31 block near the end).
file write `fh' `"<li><a href=#t26>Table 26: Life satisfaction (PW010) by year</a></li>"' _n
file write `fh' `"<li><a href=#t27>Table 27: Ability to make ends meet (HS120) by year</a></li>"' _n
file write `fh' `"<li><a href=#t28>Table 28: Equivalised disposable income and poverty by year</a></li>"' _n
file write `fh' `"<li><a href=#t29>Table 29: Employment and poverty transitions by year</a></li>"' _n
file write `fh' `"<li><a href=#t29b>Table 29b: Source of the activity status and transitions by source</a></li>"' _n
file write `fh' `"<li><a href=#t30>Table 30: Tenure status (HH021) and dhh_owned by year</a></li>"' _n
file write `fh' `"<li><a href=#t31>Table 31: Benefit receipt and weekly hours bands by year</a></li>"' _n
file write `fh' `"<li><a href=#t33>Table 33: Equivalised income and poverty vs Statistics Finland</a></li>"' _n
// FI adaptation (2026-12-18, tiinasav): Tables 34-37, long-term sick or
// disabled (dlltsd) and work, from diag_disabled_work_FI.do.
file write `fh' `"<li><a href=#t34>Table 34: Source of the disability status (dlltsd) by year</a></li>"' _n
file write `fh' `"<li><a href=#t35>Table 35: Work among the long-term sick or disabled, by definition</a></li>"' _n
file write `fh' `"<li><a href=#t36>Table 36: dlltsd = 1 by year: share and work</a></li>"' _n
file write `fh' `"<li><a href=#t37>Table 37: dlltsd = 1 by age band and sex: work</a></li>"' _n
// FI adaptation (2026-12-18, tiinasav): Table 38, dlltsd = 1 at or above
// the pension age, from 02_create_variables_FI.do.
file write `fh' `"<li><a href=#t38>Table 38: dlltsd = 1 at or above the pension age by year</a></li>"' _n
file write `fh' "</ul>" _n

/* -------- SECTION 1: MAIN TABLE -------- */
file write `fh' `"<h2 id=t1>Table 1: Observations by country and year</h2>"' _n
// FI adaptation (2026-07-08, tiinasav): explains a real, confirmed data
// characteristic — the household register (D-file) is not yet complete for
// the newest survey year, so counts for that year look artificially low
// versus raw EU-SILC release CSVs. Root-caused in 01_prepare_pooled_data_FI.do
// (see the RESOLVED note in its docstring); by matching R/P person IDs to
// D-file household IDs directly on the raw release for FI, 7,166 of 21,612
// R-file persons (5,793 of 17,173 P-file persons) had no D-file household
// for 2024, versus 0 missing for 2021-2023.
file write `fh' `"<p class=meta><span class="src-badge src-raw">RAW EU-SILC PANEL</span>Source: MasterR.dta, MasterP.dta, MasterD.dta, MasterH.dta - the raw pooled EU-SILC panel master files (output of the GESIS set-up procedure, see this script's own header note), read directly with no processing by 02_create_variables_FI.do or any other script.</p>"' _n
file write `fh' `"<p class=meta style=color:#c0392b><b>Note:</b> counts for the most recent survey year in this panel are typically lower than the raw EU-SILC release CSVs. The household register (D-file) is published/finalised with a lag relative to person-level (R/P-file) data, so some households present in R/P for the newest year do not yet have a matching D-file record and are dropped when the panel files are built (see 01_prepare_pooled_data_FI.do). This self-resolves once the panel is rebuilt with a later year added — do not treat it as a data-quality bug in earlier years.</p>"' _n
file write `fh' "<dl>" _n
file write `fh' "<dt><b>HH (MasterD)</b></dt><dd>Unique households (uhid) in MasterD (D-file household register). Includes all sampled households, also non-respondents who did not complete the H interview.</dd>" _n
file write `fh' "<dt><b>HH (MasterH)</b></dt><dd>Unique households in MasterH (H-file household data). Subset of MasterD: only households that completed the household interview. Difference from MasterD = households in the register with no H data (survey non-response).</dd>" _n
file write `fh' "<dt><b>HH D not in H</b></dt><dd>Households in MasterD (register) with no matching record in MasterH — survey non-response. Computed as HH (MasterD) minus HH (MasterH).</dd>" _n
file write `fh' "<dt><b>HH H not in D</b></dt><dd>Households in MasterH with no matching record in MasterD. Always 0 by construction: MasterH is built by keeping only D-matched records (keep if _merge==3 against the D-file).</dd>" _n
file write `fh' "<dt><b>Persons (MasterR)</b></dt><dd>Person-year observations in MasterR (R-file, all ages 0+). One row per person per year, regardless of whether they completed the personal interview.</dd>" _n
file write `fh' "<dt><b>Adults (MasterP)</b></dt><dd>Person-year observations in MasterP (P-file, selected respondents typically 16+, with income and labour-market data).</dd>" _n
file write `fh' "<dt><b>Persons (wtd)</b></dt><dd>Sum of rb060s from MasterR, all ages. rb060 is the cross-sectional base weight: one sample person with weight w represents approximately w people in the actual population (inverse of selection probability, adjusted for non-response and calibrated to known population totals). rb060s = rb060 &times; rscale, where rscale = national population / sum(rb060) per country-year. Sum of rb060s approximates the country&apos;s total population for that year.</dd>" _n
file write `fh' "<dt><b>Adults (wtd)</b></dt><dd>Sum of pb080s from MasterP (16+). pb080 is the equivalent cross-sectional weight for the personal (P-file) component. pb080s = pb080 &times; pscale. Zero if pb080 is missing for this country — check MasterP directly.</dd>" _n
file write `fh' "<dt><b>Panel obs/HH</b></dt><dd>Person-year rows in MasterR divided by households in MasterD. Reflects panel coverage, not actual household size.</dd>" _n
file write `fh' "<dt><b>Adults/HH (panel)</b></dt><dd>Adult person-year rows in MasterP divided by households in MasterD.</dd>" _n
file write `fh' "<dt><b>Share adults %</b></dt><dd>Weighted adults as % of weighted persons (pb080s / rb060s).</dd>" _n
file write `fh' "<dt><b>Avg panel yrs</b></dt><dd>Average number of years a person (upid) appears in MasterR across releases.</dd>" _n
file write `fh' "</dl>" _n
file write `fh' `"<div class=scroll><table>"' _n
file write `fh' "<thead><tr>" _n
file write `fh' "<th>Country</th><th>Year</th>" _n
file write `fh' `"<th class=r>HH (MasterD)</th>"' _n
file write `fh' `"<th class=r>HH (MasterH)</th>"' _n
file write `fh' `"<th class=r>HH D not in H</th>"' _n
file write `fh' `"<th class=r>HH H not in D</th>"' _n
file write `fh' `"<th class=r>Persons (MasterR)</th>"' _n
file write `fh' `"<th class=r>Adults (MasterP)</th>"' _n
file write `fh' `"<th class=r>Persons (wtd)</th>"' _n
file write `fh' `"<th class=r>Adults (wtd)</th>"' _n
file write `fh' `"<th class=r>Panel obs/HH</th>"' _n
file write `fh' `"<th class=r>Adults/HH (panel)</th>"' _n
file write `fh' `"<th class=r>Share adults %</th>"' _n
file write `fh' `"<th class=r>Avg panel yrs</th>"' _n
file write `fh' "</tr></thead><tbody>" _n

use `summary_main', clear
local nobs = _N
forvalues i = 1/`nobs' {
    local c_i   = country[`i']
    local yr_i  = string(year[`i'])
    local nhh   = string(n_households[`i'],   "%9.0fc")
    local nhhH  = string(n_hh_H[`i'],         "%9.0fc")
    local npers = string(n_persons[`i'],       "%9.0fc")
    local nadlt = string(n_adults[`i'],        "%9.0fc")
    local wpers = string(wpop_persons[`i'],    "%12.0fc")
    local wadlt = string(wpop_adults[`i'],     "%12.0fc")
    local mhh   = string(mean_hh_persons[`i'],"%5.2f")
    local mahh  = string(mean_hh_adults[`i'], "%5.2f")
    local shad  = string(share_adults[`i'],   "%5.1f")
    local apd   = string(avg_panel_depth[`i'],"%4.2f")
    file write `fh' `"<tr data-country="`c_i'"><td>`c_i'</td><td>`yr_i'</td>"' _n
    file write `fh' `"<td class=r>`nhh'</td><td class=r>`nhhH'</td>"' _n
    local ndnoth = string(n_households[`i'] - n_hh_H[`i'], "%9.0fc")
    file write `fh' `"<td class=r>`ndnoth'</td><td class=r>0</td>"' _n
    file write `fh' `"<td class=r>`npers'</td><td class=r>`nadlt'</td>"' _n
    file write `fh' `"<td class=r>`wpers'</td><td class=r>`wadlt'</td>"' _n
    file write `fh' `"<td class=r>`mhh'</td><td class=r>`mahh'</td>"' _n
    file write `fh' `"<td class=r>`shad'</td><td class=r>`apd'</td></tr>"' _n
}
file write `fh' "</tbody></table></div>" _n

// FI adaptation (2026-07-28, tiinasav): added at the user's request - D/H/R/P
// entry counts summed across all years, one row per country, so overall
// dataset size can be compared across countries at a glance without
// mentally summing Table 1's per-year rows above. Reuses `summary_main'
// (already built above for the main table).
file write `fh' `"<h3>Totals by country (all years combined)</h3>"' _n
file write `fh' `"<p class=meta>Sums of the D/H/R/P columns above (HH from MasterD, HH from MasterH, Persons from MasterR, Adults from MasterP) across all years in this run - not independent counts, so differences in panel depth (more years covered = more person-year rows) affect these totals too, not just population size.</p>"' _n
file write `fh' `"<div class=scroll><table><thead><tr><th>Country</th><th class=r>HH (MasterD)</th><th class=r>HH (MasterH)</th><th class=r>Persons (MasterR)</th><th class=r>Adults (MasterP)</th></tr></thead><tbody>"' _n

use `summary_main', clear
collapse (sum) n_households n_hh_H n_persons n_adults, by(country)
sort country
* saved for reuse by the index.html "Dataset sizes" tab, generated at the
* very end of this script
tempfile country_totals
save `country_totals'

* FI adaptation (2026-07-29, tiinasav): also saved as a permanent diag file
* (not just a tempfile) so index_FI.do - a separate, lightweight do-file
* extracted from this script's old inline INDEX.HTML section - can rebuild
* the "Dataset sizes" tab without re-running this entire (expensive) script.
* See index_FI.do's own header for why this split was needed.
capture quietly save "$dir_data/diag_country_totals.dta", replace
if _rc != 0 {
	shell rm "$dir_data/diag_country_totals.dta"
	quietly save "$dir_data/diag_country_totals.dta", replace
}

local nrows = _N
forvalues i = 1/`nrows' {
    local c_i   = country[`i']
    local nhh   = string(n_households[`i'], "%12.0fc")
    local nhhH  = string(n_hh_H[`i'],        "%12.0fc")
    local npers = string(n_persons[`i'],     "%12.0fc")
    local nadlt = string(n_adults[`i'],      "%12.0fc")
    file write `fh' `"<tr data-country="`c_i'"><td>`c_i'</td><td class=r>`nhh'</td><td class=r>`nhhH'</td><td class=r>`npers'</td><td class=r>`nadlt'</td></tr>"' _n
}
file write `fh' "</tbody></table></div>" _n

/* helper macro: write a nuts-pivot table from tempfile `tfile' using variable `nutsvar' */
/* called twice below (NUTS1, NUTS2) */

/* -------- SECTION 2: NUTS1 TABLES -------- */
file write `fh' `"<h2 id=t2>Table 2: Households by NUTS1 region, country and year (<code>DB040</code>)</h2>"' _n
file write `fh' `"<p class=meta><span class="src-badge src-raw">RAW EU-SILC PANEL</span>Source: MasterD.dta, variable <code>DB040</code>. NUTS1 = the broadest EU regional classification level (Finland has two: FI1 Mainland Finland, FI2 &Aring;land). Taken as the first 3 characters of <code>DB040</code> (EU-SILC's household region variable). Counts are unweighted households. Dash = region not present in that year's release.</p>"' _n

use `sum_nuts1', clear
levelsof country, local(countries)

foreach c of local countries {
    file write `fh' `"<div class=country-block data-country="`c'"><h3>`c'</h3>"' _n
    file write `fh' `"<div class=scroll><table><thead><tr><th>NUTS1</th>"' _n
    preserve
        keep if country == "`c'"
        levelsof year, local(years_c)
        foreach yr of local years_c {
            file write `fh' `"<th class=r>`yr'</th>"' _n
        }
        file write `fh' "</tr></thead><tbody>" _n
        reshape wide n_hh_nuts, i(nuts1) j(year)
        local nrows = _N
        forvalues i = 1/`nrows' {
            local nuts_i = nuts1[`i']
            file write `fh' "<tr><td>`nuts_i'</td>" _n
            foreach yr of local years_c {
                local val = n_hh_nuts`yr'[`i']
                if `val' == . {
                    file write `fh' `"<td class="r miss">—</td>"' _n
                }
                else {
                    local vs = string(`val', "%9.0fc")
                    file write `fh' `"<td class=r>`vs'</td>"' _n
                }
            }
            file write `fh' "</tr>" _n
        }
    restore
    file write `fh' "</tbody></table></div></div>" _n
}

/* -------- SECTION 3: NUTS2 TABLES -------- */
file write `fh' `"<h2 id=t3>Table 3: Households by NUTS2 region, country and year (<code>DB040</code>)</h2>"' _n
file write `fh' `"<p class=meta><span class="src-badge src-raw">RAW EU-SILC PANEL</span>Source: MasterD.dta, variable <code>DB040</code>. NUTS2 = a finer EU regional classification level than NUTS1 (Finland has five: Helsinki-Uusimaa, Etel&auml;-Suomi, L&auml;nsi-Suomi, Pohjois- ja It&auml;-Suomi, &Aring;land). Taken as the full <code>DB040</code> value as reported in the EU-SILC D-file. Counts are unweighted households. Dash = region not present in that year's release.</p>"' _n

use `sum_nuts2', clear
levelsof country, local(countries)

foreach c of local countries {
    file write `fh' `"<div class=country-block data-country="`c'"><h3>`c'</h3>"' _n
    file write `fh' `"<div class=scroll><table><thead><tr><th>NUTS2</th>"' _n
    preserve
        keep if country == "`c'"
        levelsof year, local(years_c)
        foreach yr of local years_c {
            file write `fh' `"<th class=r>`yr'</th>"' _n
        }
        file write `fh' "</tr></thead><tbody>" _n
        reshape wide n_hh_nuts, i(nuts2) j(year)
        local nrows = _N
        forvalues i = 1/`nrows' {
            local nuts_i = nuts2[`i']
            file write `fh' "<tr><td>`nuts_i'</td>" _n
            foreach yr of local years_c {
                local val = n_hh_nuts`yr'[`i']
                if `val' == . {
                    file write `fh' `"<td class="r miss">—</td>"' _n
                }
                else {
                    local vs = string(`val', "%9.0fc")
                    file write `fh' `"<td class=r>`vs'</td>"' _n
                }
            }
            file write `fh' "</tr>" _n
        }
    restore
    file write `fh' "</tbody></table></div></div>" _n
}

/* -------- SECTION 4: FINAL GENERATED REGION (drgn1) BY YEAR -------- */
// FI adaptation (2026-08-21, tiinasav): drgn1 is the model's final,
// time-consistent region grouping produced by 02_create_variables_FI.do from
// the raw db040 NUTS1/NUTS2 codes shown in Tables 2-3 (see the "REGION"
// section of that script for the exact FI18/FI1B/FI1C etc. mapping). This
// table lets that raw coverage be compared directly against the generated
// grouping actually carried through to the model's starting population.
local data_path = cond("${dir_data}" != "", "${dir_data}", ///
                  cond("`dir_data'" != "", "`dir_data'", "`work_path'/data"))
file write `fh' `"<h2 id=t4>Table 4: Final generated region (<code>drgn1</code>) by year<span class=fi-only-badge>FI only — country filter does not apply</span></h2>"' _n
// FI adaptation (2026-09-04, tiinasav): drgn1 restored to 4 NUTS2012 groups
// numbered to match EUROMOD's own donor-file region variable (superseding the
// 3-group merge this text used to describe) - see 02_create_variables_FI.do's
// "REGION" section for the confirmed NUTS2005->NUTS2012 crosswalk.
file write `fh' `"<p class=meta><span class="src-badge src-gen">GENERATED — REGION section</span>Source: <code>diag_drgn1_by_year.dta</code> saved by 02_create_variables_FI.do (run that script first) — generated, not raw. <code>drgn1</code> recodes <code>db040</code> into four NUTS2012 groups, numbered to match EUROMOD's own donor-file region variable (Tables 2-3 show the raw, unmerged db040 codes for the same years): 1 = FI19 (L&auml;nsi-Suomi), 2 = FI1B (Helsinki-Uusimaa), 3 = FI18/FI1C (Etel&auml;-Suomi), 4 = FI13/FI1A/FI1D (Pohjois- ja It&auml;-Suomi). Pre-2012 db040 cannot distinguish Helsinki-Uusimaa from the rest of old Etel&auml;-Suomi, so group 2 has no observations before the 2012 NUTS revision reached the panel — this is a genuine source-data limitation, not an error. &minus;9 = missing db040. Counts are unweighted person-year observations (MasterR level), not households, so totals are not directly comparable to the household counts in Tables 2, 3, and 5.</p>"' _n

display "Section 4: looking for diag_drgn1_by_year in: `data_path'"
if fileexists("`data_path'/diag_drgn1_by_year.dta") == 0 {
    file write `fh' `"<p class=meta style=color:#c0392b>File not found in <code>`data_path'</code> — run 02_create_variables_FI.do first.</p>"' _n
    display "Section 4: file NOT found"
}
else {
    display "Section 4: file found — loading"
    use "`data_path'/diag_drgn1_by_year.dta", clear

    // FI adaptation (2026-09-04, tiinasav): 4 NUTS2012 labels, EUROMOD numbering
    gen rgn_lbl = ""
    replace rgn_lbl = "1 - Länsi-Suomi (FI19)"                    if drgn1 == 1
    replace rgn_lbl = "2 - Helsinki-Uusimaa (FI1B)"                if drgn1 == 2
    replace rgn_lbl = "3 - Etelä-Suomi (FI18/FI1C)"                if drgn1 == 3
    replace rgn_lbl = "4 - Pohjois- ja Itä-Suomi (FI13/FI1A/FI1D)" if drgn1 == 4
    replace rgn_lbl = "(miss) -9"                                 if drgn1 == -9
    gen sortord = drgn1
    replace sortord = 9 if drgn1 == -9

    bysort swv: egen n_year_tot = total(n_drgn1)
    gen pct = n_drgn1 / n_year_tot * 100

    levelsof swv, local(years4)

    drop drgn1 n_year_tot
    reshape wide n_drgn1 pct, i(rgn_lbl sortord) j(swv)
    sort sortord

    file write `fh' `"<div class=scroll><table><thead><tr><th>Region (drgn1)</th>"' _n
    foreach yr of local years4 {
        file write `fh' `"<th class=r>`yr'</th>"' _n
    }
    file write `fh' "</tr></thead><tbody>" _n

    local nrows = _N
    forvalues i = 1/`nrows' {
        local rg_i = rgn_lbl[`i']
        file write `fh' "<tr><td>`rg_i'</td>" _n
        foreach yr of local years4 {
            cap local val = n_drgn1`yr'[`i']
            cap local pv  = pct`yr'[`i']
            if _rc != 0 | "`val'" == "." {
                file write `fh' `"<td class="r miss">—</td>"' _n
            }
            else {
                local vs = string(`val', "%9.0fc")
                local ps = string(`pv',  "%4.1f")
                file write `fh' `"<td class=r>`vs'<br><span style=color:#888;font-size:10px>`ps'%</span></td>"' _n
            }
        }
        file write `fh' "</tr>" _n
    }
    file write `fh' "</tbody></table></div>" _n
}

/* -------- SECTION 5: ROTATION GROUP TABLES -------- */
file write `fh' `"<h2 id=t5>Table 5: Households by rotation group (<code>DB075</code>), country and year</h2>"' _n
file write `fh' `"<p class=meta><span class="src-badge src-raw">RAW EU-SILC PANEL</span>Source: MasterD.dta, variable <code>DB075</code>.</p>"' _n
file write `fh' `"<p class=meta><b>What a rotation group is:</b> EU-SILC's panel design replaces a quarter of the sample each year on a 4-year rotation - each household is assigned to one of 4 rotation groups (<code>DB075</code>), and a group's households are interviewed for 4 consecutive years then dropped as a new group enters. In any given year, up to 4 groups (of different "vintages", 1-4 years into their run) are in the field simultaneously; this pooled panel file stacks all of them together by survey year. A year with fewer than 4 groups present means the panel was still ramping up or winding down that rotation cycle.</p>"' _n
file write `fh' `"<p class=meta><b>Reliability of the weight calculation (&#10003;/&#9888;):</b> RB060 scaling is reliable in years where all four rotation groups are present. Missing groups call for a closer check.<br><b>Choosing the simulated start year:</b> EU-SILC income data refer to the previous calendar year (survey year t reports income for year t&minus;1). Because of this, the starting population's lagged variables (e.g. last year's wage) also need the previous wave's data. The simulated start year t should therefore be chosen so that both year t and year t&minus;1 are &#10003; years. Example: if t&minus;1 = 2005 (&#9888; 3/4 groups), the starting population's lagged variables would be based on incomplete data.<br>Dash = group not present in that year's release.</p>"' _n

use `sum_rgrp', clear

/* year totals, % shares, and count of numeric groups per year */
bysort country year: egen n_hh_year = total(n_hh_rgrp)
gen pct = n_hh_rgrp / n_hh_year * 100
gen is_num = (rgrp != "(miss)")
bysort country year: egen n_groups = total(is_num)

levelsof country, local(countries)

foreach c of local countries {
    file write `fh' `"<div class=country-block data-country="`c'"><h3>`c'</h3>"' _n
    file write `fh' `"<div class=scroll><table><thead><tr><th>Rotation group</th>"' _n
    preserve
        keep if country == "`c'"
        levelsof year, local(years_c)
        foreach yr of local years_c {
            file write `fh' `"<th class=r>`yr'</th>"' _n
        }
        file write `fh' "</tr></thead><tbody>" _n

        reshape wide n_hh_rgrp pct n_hh_year n_groups, i(rgrp) j(year)

        local nrows = _N
        forvalues i = 1/`nrows' {
            local rg_i = rgrp[`i']
            file write `fh' "<tr><td>`rg_i'</td>" _n
            foreach yr of local years_c {
                local val = n_hh_rgrp`yr'[`i']
                local pv  = pct`yr'[`i']
                if `val' == . {
                    file write `fh' `"<td class="r miss">—</td>"' _n
                }
                else {
                    local vs = string(`val', "%9.0fc")
                    local ps = string(`pv',  "%4.1f")
                    file write `fh' `"<td class=r>`vs'<br><span style=color:#888;font-size:10px>`ps'%</span></td>"' _n
                }
            }
            file write `fh' "</tr>" _n
        }

        /* summary row: totals + reliability indicator
           Use quietly summarize + r(max) rather than [1] because in years
           where group 1 is absent (e.g. 2004-2005) row 1 after reshape
           corresponds to whichever group is first alphabetically and may
           have missing n_hh_year / n_groups for years it didn't exist. */
        file write `fh' "</tbody><tfoot><tr><td><b>Total</b></td>" _n
        foreach yr of local years_c {
            quietly summarize n_hh_year`yr'
            local tot = r(max)
            quietly summarize n_groups`yr'
            local ng  = r(max)
            if `tot' == . {
                file write `fh' `"<td class="r miss">—</td>"' _n
            }
            else {
                local ts = string(`tot', "%9.0fc")
                if `ng' == 4 {
                    file write `fh' `"<td class=r>`ts'<br><span class=ok>&#10003; all groups</span></td>"' _n
                }
                else {
                    file write `fh' `"<td class=r>`ts'<br><span class=warn>&#9888; `ng'/4 groups</span></td>"' _n
                }
            }
        }
        file write `fh' "</tr></tfoot>" _n

    restore
    file write `fh' "</table></div></div>" _n
}

/* -------- SECTION 5B: pb030/has_status DATA PREP (Table 5B/Figure 5B removed) -------- */
// FI adaptation (2026-08-27, tiinasav): Table 5B and Figure 5B - a raw
// MasterP.dta-based retirement-transition table/chart that used to render
// here - were REMOVED at the user's request: a real run showed they were
// misleading. They showed a stark false zero at FI 2021 (and a low FI
// 2019/2020) that turned out NOT to reflect the actual regression input -
// drtren, R1a/R1b's real dependent variable, shows a completely different,
// normal-looking pattern once the full data-construction pipeline (majority-
// vote pb030 dedup - entry 266, 01B_fix_pl031_gap_FI.do's pl031 backfill)
// has run. Building this check from raw MasterP.dta (rather than the actual
// pipeline output) was the whole reason it diverged from reality this
// visibly. The equivalent, ACTUALLY-representative chart now lives in
// regression_estimates/FI/07B_reg_retirement_summary_FI.do ("Retirement
// transition rate by year (drtren)"), built from diag_drtren_by_year.dta -
// the real dependent variable's own coverage, not a raw-data proxy.
//
// The full investigation that led to this conclusion is documented in
// CHANGES_TO_CODE.md, entries 256-275 - it is NOT wasted effort: it is what
// established that FI's raw pl031/pl032/rb210/rb211 coverage gaps (real,
// and structurally explained - see entry 273) do not propagate through to
// drtren, and it is why this section's own data prep (has_status,
// is_retired_raw, the pb030_ambiguous drop) is kept below - the TEMPORARY
// diagnostic tables further down (has_status component coverage, rb210/
// rb211 raw coverage, the pb030 continuity checks, the level-distribution
// table) all still reuse `panel_5b_clean'/`status_components_5b', built
// here, and remain valid, non-misleading checks in their own right.
file write `fh' `"<h2 id=t5b>pb030/has_status data preparation (Table 5B/Figure 5B removed)</h2>"' _n
file write `fh' `"<p class=meta><span class="src-badge src-raw">RAW EU-SILC PANEL</span>The retirement-transition table/chart that used to render here (built from MasterP.dta pl030/pl031/pl032) was removed - it proved misleading, showing a false 2021 gap that does not reflect drtren, R1a/R1b's actual dependent variable. See <b>Retirement transition rate by year (drtren)</b> in regression_estimates/FI/07B_reg_retirement_summary_FI.do's own report for the equivalent, actually-representative chart, and CHANGES_TO_CODE.md entries 256-275 for the full investigation. This section's own data preparation (has_status, is_retired_raw, the pb030_ambiguous drop) is kept, since the TEMPORARY diagnostic tables further down still depend on it and remain valid checks.</p>"' _n

use "`masters_path'/MasterP.dta", clear

* FI adaptation (2026-08-26, tiinasav): switched the person-linkage key
* from upid to pb030+country - see the "Person-linkage key" note above
* and 01B_fix_pl031_gap_FI.do's own documented rationale for why upid is
* release-dependent and unsuitable for linking a person ACROSS the
* 2020->2021 pl031/pl032 rename boundary specifically. Hard-stop if
* pb030 turns out not to be a MasterP.dta column, rather than silently
* falling back to upid and reproducing the artefact this change is
* meant to test.
capture confirm variable pb030
if _rc != 0 {
    display as error "Table 5B/Figure 5B: pb030 not found in MasterP.dta - cannot use it as the cross-release person-linkage key (see 01B_fix_pl031_gap_FI.do's own 'WHY MATCH ON pb030 (not upid/uhid)' note). Confirm MasterP.dta's actual raw person-ID column name and update this section - no silent fallback to upid is implemented, since that is the linkage this change is meant to move away from."
    exit 198
}
keep country year upid uhid pb030 pl030 pl031 pl032
tempfile masterp_5b
save `masterp_5b'

* FI adaptation (2026-08-26, tiinasav): brings in the register-based
* activity status (rb210 pre-2021, rb211 2021+) as a fallback wherever
* pl030/pl031/pl032 is missing - see the "Retirement-detection
* variables" note above for why. rb210/rb211 are MasterR.dta (R-file)
* variables, not MasterP.dta (P-file) ones, so they need a separate
* load and merge. Merged on (year, upid, uhid) - the same key
* 01_prepare_pooled_data_FI.do itself uses for its own R+P merge. This
* is safe WITHIN a single year/release (both files' upid for that year
* come from the same GESIS release pass) - it is only the ACROSS-year
* linkage, handled separately below via pb030, where upid is unreliable.
use "`masters_path'/MasterR.dta", clear
capture confirm variable rb210
local have_rb210 = (_rc == 0)
capture confirm variable rb211
local have_rb211 = (_rc == 0)
if `have_rb210' == 0 | `have_rb211' == 0 {
    display as error "Table 5B/Figure 5B: rb210 and/or rb211 not found in MasterR.dta - cannot add the register-variable retirement fallback 02_create_variables_FI.do itself uses. Confirm MasterR.dta's actual column names and update this section."
    exit 198
}
keep year upid uhid rb210 rb211
tempfile masterr_5b
save `masterr_5b'

* FI adaptation (2026-08-26, tiinasav): brings in the RAW, independently
* recorded household ID from the H-file (hb030) - a genuinely separate
* source from the hid_raw parsed out of uhid further below (which
* traces to the D-file's db030 via eusilcpanel_loop.do's own uhid
* construction, "gen hid = db030" in its D-file section). The H-file
* records household ID independently ("gen hid = hb030" in its own
* section), so hb030 lets a colliding pb030 pair's "same household?"
* question be checked against a second, unrelated raw source, without
* relying on parsing uhid's fixed-width string (which
* eusilcpanel_loop.do's own header note already flags as a possible
* misalignment risk if a rotation group is ever 2+ digits). MasterH.dta
* is household-level (m:1 against these person-level rows) and stores
* hb030 as its own "hid" column - merged here on (year, uhid), the same
* key eusilcpanel_loop.do's own H-file section uses to merge across
* years ("merge 1:1 year uhid using masterH").
use "`masters_path'/MasterH.dta", clear
capture confirm variable hid
if _rc != 0 {
    display as error "Table 5B/Figure 5B: hid (= raw hb030) not found in MasterH.dta - cannot add the independent H-file household-ID cross-check. Confirm MasterH.dta's actual column name and update this section."
    exit 198
}
rename hid hb030_raw
keep year uhid hb030_raw
tempfile masterh_5b
save `masterh_5b'

use `masterp_5b', clear
merge 1:1 year upid uhid using `masterr_5b', keep(master match) nogen
merge m:1 year uhid using `masterh_5b', keep(master match) nogen

gen byte has_pl030 = (pl030 != . & pl030 > 0)
gen byte has_pl031 = (pl031 != . & pl031 > 0)
gen byte has_pl032 = (pl032 != . & pl032 > 0)
gen byte has_rb210_fallback = (pl031 == . & pl030 == . & rb210 != .)
gen byte has_rb211_fallback = (pl032 == . & rb211 != .)
gen byte has_status = has_pl030 | has_pl031 | has_pl032 | has_rb210_fallback | has_rb211_fallback

* FI adaptation (2026-08-27, tiinasav): saved here, before "keep if
* has_status" drops the non-eligible rows and the later "keep country
* year pb030 ..." drops these component flags themselves - lets a
* TEMPORARY by-year has_status COMPONENT breakdown (which of pl030/
* pl031/pl032/rb210/rb211 is actually available each year) be built
* further down without re-deriving it. Added after the RAW-vs-Table-5B-
* population continuity check showed FI 2020->2021 has normal (66.3%)
* RAW pb030 overlap but 0% in Table 5B's own filtered population - the
* people ARE there, so the gap is specifically in has_status coverage,
* not a missing sample.
preserve
    keep country year pb030 has_pl030 has_pl031 has_pl032 has_rb210_fallback has_rb211_fallback has_status
    tempfile status_components_5b
    save `status_components_5b'
restore

keep if has_status

gen byte is_retired_raw = (pl030 == 5 | pl031 == 7 | pl032 == 3)
replace is_retired_raw = 1 if has_rb210_fallback & rb210 == 3
replace is_retired_raw = 1 if has_rb211_fallback & rb211 == 3
* FI adaptation (2026-08-26, tiinasav): kept upid/uhid/hb030_raw here
* (previously dropped at this point) - the TEMPORARY pb030-ambiguous-row
* export below needs them to show whether colliding rows are the same
* real person (matching upid/uhid/hb030_raw) or different people
* (differing). All three are dropped anyway once collapsed to
* country/year further down, so keeping them this much longer is
* harmless.
keep country year pb030 upid uhid hb030_raw is_retired_raw

* FI adaptation (2026-08-26, tiinasav): a real run showed pb030 is NOT
* unique within (country, year) alone (143,673 of 3,185,033 rows, 4.51%,
* shared a key with at least one other row - far above negligible).
* Confirmed this reflects a genuine pb030 property, not leftover
* MasterP.dta duplicate ROWS 01_prepare_pooled_data_FI.do's own
* "duplicates drop year upid" step would already have caught: the merge
* above (merge 1:1 year upid uhid) already requires (year, upid, uhid)
* to be unique in MasterP.dta, or Stata would have hard-errored there -
* so distinct (upid, uhid) person-records are colliding on the SAME raw
* pb030 value within some (country, year) cells (most likely: pb030 is
* unique only within a household, not across households, for some
* country/year). Rather than risk splicing two different real people's
* histories together through a shared pb030 - which the
* `bysort country pb030 (year):` linkage below cannot tell apart - DROP
* every row whose (country, year, pb030) key is ambiguous BEFORE
* computing the cross-year link. This slightly undercounts (a few real
* transitions among the dropped rows become invisible) but never
* cross-contaminates the counts with a false person-link. uhid could in
* principle disambiguate pb030 WITHIN a single year, but not add it to
* the cross-year link itself - uhid is exactly as release-dependent/
* unstable across years as upid (see eusilcpanel_loop.do's own header
* note), which is the whole reason pb030 replaced upid here.
bysort country year pb030: gen byte pb030_ambiguous = (_N > 1)
quietly count if pb030_ambiguous
local n_dup_rows  = r(N)
local n_dup_total = _N
local n_dup_pct   = string(`n_dup_rows'/`n_dup_total'*100, "%4.2f")
display "Table 5B/Figure 5B: `n_dup_rows' of `n_dup_total' rows (`n_dup_pct'%) share a (country, year, pb030) key with at least one other row - dropped before cross-year linkage."

* TEMPORARY DIAGNOSTIC (2026-08-26, tiinasav) - NOT part of the report,
* remove once the pb030 collision mechanism is understood. Exports every
* ambiguous row (not just the count) so the actual colliding records can
* be inspected directly - sorted so each colliding (country, year,
* pb030) cluster sits together, with upid/uhid alongside so it's
* possible to tell apart "same real person, duplicated row" (upid/uhid
* would also match) from "different real people sharing a raw pb030"
* (upid/uhid would differ) at a glance.
* FI adaptation (2026-08-26, tiinasav): added rotation_group_raw/
* drpout_year_raw/hid_raw, split directly out of uhid (see
* eusilcpanel_loop.do's own "gen uhid = country + rotation_groupstr +
* drpout_year + hid" line - country is 2 chars, rotation group 1,
* drpout_year 4, hid is everything after that). A real example (ES 2008,
* pb030=153750001) showed hid_raw identical across a colliding pair
* while rotation_group_raw/drpout_year_raw differed (1/2008 vs 4/2011) -
* i.e. the SAME underlying household, picked up by two different
* backward-selected releases with two different guessed dropout years,
* not two different real households. Splitting these out as their own
* columns makes that pattern checkable at a glance instead of having to
* parse the uhid string by hand every time.
* FI adaptation (2026-08-26, tiinasav): user asked specifically for the
* ORIGINAL hb030 (not hid_raw, which is parsed out of uhid and so
* ultimately traces to the D-file's db030, not the H-file at all) -
* hb030_raw (merged in above from MasterH.dta) is a genuinely
* independent raw source, letting the "same household?" question be
* checked two ways at once: hid_raw (D-file, string-parsed from uhid)
* vs hb030_raw (H-file, merged in directly, no string parsing).
preserve
    keep if pb030_ambiguous
    gen rotation_group_raw = substr(uhid, 3, 1)
    gen drpout_year_raw    = substr(uhid, 4, 4)
    gen hid_raw            = substr(uhid, 8, .)
    order country year pb030 upid uhid rotation_group_raw drpout_year_raw hid_raw hb030_raw is_retired_raw
    sort country year pb030 hb030_raw hid_raw upid uhid
    capture quietly export delimited using "`work_path'/diag_pb030_duplicates_5B.csv", replace
    if _rc != 0 {
        shell rm "`work_path'/diag_pb030_duplicates_5B.csv"
        quietly export delimited using "`work_path'/diag_pb030_duplicates_5B.csv", replace
    }
    display "TEMP DIAGNOSTIC: wrote " _N " ambiguous rows to `work_path'/diag_pb030_duplicates_5B.csv for manual inspection."
restore

drop if pb030_ambiguous
drop pb030_ambiguous

* FI adaptation (2026-08-27, tiinasav): saved here, right after the
* has_status filter and pb030_ambiguous drop but BEFORE the `consecutive'
* cross-year link below, so the TEMPORARY pb030 year-to-year continuity
* diagnostic (further down, after Figure 5B) can reuse the exact same
* population Table 5B's own `consecutive' flag is computed from - it
* explains Table 5B's own zero cells rather than a differently-filtered
* population.
tempfile panel_5b_clean
save `panel_5b_clean'

/* -------- TEMPORARY DIAGNOSTIC: PB030 YEAR-TO-YEAR CONTINUITY (MasterP.dta) -------- */
// FI adaptation (2026-08-27, tiinasav): NOT part of the permanent report -
// remove once the pb030 continuity gaps behind Table 5B/Figure 5B's zero
// cells (e.g. FI 2021, IT 2019) are understood. Generalizes the ad hoc
// "does this country's pb030 set overlap between year y and y+1" check
// (first run manually, one country/year-pair at a time, against
// MasterP.dta directly) to EVERY consecutive year pair, every country, in
// one pass - reusing `panel_5b_clean' (saved right after Table 5B's own
// has_status filter and pb030_ambiguous drop, above), so this explains
// Table 5B's own zero cells rather than a differently-filtered population.
// Written into this HTML report (not just a console display or a CSV a
// user would have to open separately) because the do-file's own locals
// (masters_path, work_path, `fh') only exist inside this script's own run
// - a standalone snippet pasted into a later, fresh Stata session has none
// of them, so anything worth keeping has to be produced by this run.
//
// For each country and each pair of adjacent calendar years (y, y+1) found
// in this population: n both = pb030 values present in BOTH y and y+1 -
// this is exactly the population Table 5B's own `consecutive' flag marks
// true for y+1, so a near-zero n_both directly explains an all-zero Table
// 5B column for that y+1. n y-only = present in y but NOT y+1 (dropped out
// of the panel, or a genuine pb030 discontinuity at this boundary).
// n y+1-only = present in y+1 but NOT y (newly appeared).
* FI adaptation (2026-08-27, tiinasav): user asked whether "n both = 0"
* really means no one was interviewed in both years, or only that no one
* SURVIVING Table 5B's own has_status filter + pb030_ambiguous drop links
* across the boundary - a meaningfully different diagnosis (genuine sample
* turnover vs. a retirement-status-coverage collapse specific to Table
* 5B's own filters). Added a second, RAW pb030 continuity computation
* straight off MasterP.dta with NO has_status/pb030_ambiguous filtering at
* all, alongside the original (Table 5B population) one, so both are
* visible side by side on the same row - if raw also collapses to ~0 at a
* boundary, that confirms genuine sample turnover; if raw shows real
* overlap but the filtered column doesn't, the cause is specific to
* Table 5B's own status-availability filtering instead.

* -------- RAW: straight off MasterP.dta, no filtering at all --------
use "`masters_path'/MasterP.dta", clear
keep country year pb030
duplicates drop

tempfile t5cont_rbase
save `t5cont_rbase'

rename year year_next
gen year = year_next - 1
drop year_next
tempfile t5cont_rshifted
save `t5cont_rshifted'

use `t5cont_rbase', clear
merge 1:1 country pb030 year using `t5cont_rshifted'
gen byte t5cont_ry_only  = (_merge == 1)
gen byte t5cont_ry1_only = (_merge == 2)
gen byte t5cont_rboth    = (_merge == 3)

collapse (sum) n_both_r = t5cont_rboth n_y_only_r = t5cont_ry_only n_y1_only_r = t5cont_ry1_only, by(country year)
tempfile t5cont_raw
save `t5cont_raw'

* -------- FILTERED: Table 5B's own has_status + pb030_ambiguous population --------
use `panel_5b_clean', clear
keep country year pb030
duplicates drop

tempfile t5cont_base
save `t5cont_base'

rename year year_next
gen year = year_next - 1
drop year_next
tempfile t5cont_shifted
save `t5cont_shifted'

use `t5cont_base', clear
merge 1:1 country pb030 year using `t5cont_shifted'
gen byte t5cont_y_only  = (_merge == 1)
gen byte t5cont_y1_only = (_merge == 2)
gen byte t5cont_both    = (_merge == 3)

collapse (sum) n_both_f = t5cont_both n_y_only_f = t5cont_y_only n_y1_only_f = t5cont_y1_only, by(country year)

* -------- combine both sources on (country, year) --------
merge 1:1 country year using `t5cont_raw'
foreach v of varlist n_both_f n_y_only_f n_y1_only_f n_both_r n_y_only_r n_y1_only_r {
    replace `v' = 0 if missing(`v')
}
drop _merge
gen year_next = year + 1
gen pct_continuity_r = cond(n_both_r + n_y_only_r > 0, n_both_r / (n_both_r + n_y_only_r) * 100, .)
gen pct_continuity_f = cond(n_both_f + n_y_only_f > 0, n_both_f / (n_both_f + n_y_only_f) * 100, .)
sort country year

file write `fh' `"<h2 style=color:#c0392b>TEMPORARY: pb030 year-to-year continuity check (MasterP.dta, RAW vs. Table 5B population)</h2>"' _n
file write `fh' `"<p class=meta style=color:#c0392b><b>Not part of the permanent report</b> - remove (or promote to a permanent table) once the pb030 continuity gaps behind Table 5B/Figure 5B's zero cells (e.g. FI 2021, IT 2019) are understood. Two columns of the same measure, from two populations: <b>RAW</b> = every pb030 in MasterP.dta for that country/year, no filtering at all - the true 'was this raw person ID present that year' answer. <b>Table 5B pop.</b> = only rows that also pass Table 5B's own has_status filter (a valid pl030/pl031/pl032/rb210/rb211 value) and are unambiguous on pb030 within (country, year) - narrower by construction. If RAW n both is ALSO ~0 at a boundary, that is genuine sample turnover (no shared pb030 at all, e.g. the documented EU-SILC 2021 IESS/COVID redesign - see CHANGES_TO_CODE.md). If RAW n both is well above zero but Table 5B pop. n both collapses to 0, the cause is specific to Table 5B's own status/ambiguity filtering, not an absence of returning people in the raw data. <b>n both</b> = pb030 present in both the year shown and the next year. <b>n y-only</b> = present this year but not the next (dropped out). <b>n y+1-only</b> = present the next year but not this one (new). <b>% continuity</b> = n both / (n both + n y-only).</p>"' _n
file write `fh' `"<div class=scroll><table><thead><tr><th>Country</th><th>Year &rarr; Year+1</th><th class=r>RAW<br>n both</th><th class=r>RAW<br>n y-only</th><th class=r>RAW<br>n y+1-only</th><th class=r>RAW<br>% cont.</th><th class=r>Table 5B pop.<br>n both</th><th class=r>Table 5B pop.<br>n y-only</th><th class=r>Table 5B pop.<br>n y+1-only</th><th class=r>Table 5B pop.<br>% cont.</th></tr></thead><tbody>"' _n

local nrows = _N
forvalues i = 1/`nrows' {
    local c_i    = country[`i']
    local yr_i   = year[`i']
    local yrn_i  = year_next[`i']
    local nbr    = n_both_r[`i']
    local nyor   = n_y_only_r[`i']
    local ny1or  = n_y1_only_r[`i']
    local pcr    = pct_continuity_r[`i']
    local nbf    = n_both_f[`i']
    local nyof   = n_y_only_f[`i']
    local ny1of  = n_y1_only_f[`i']
    local pcf    = pct_continuity_f[`i']
    local nbrs   = string(`nbr',   "%9.0fc")
    local nyors  = string(`nyor',  "%9.0fc")
    local ny1ors = string(`ny1or', "%9.0fc")
    local nbfs   = string(`nbf',   "%9.0fc")
    local nyofs  = string(`nyof',  "%9.0fc")
    local ny1ofs = string(`ny1of', "%9.0fc")
    if `pcr' != . {
        local pcrs = string(`pcr', "%4.1f")
    }
    else {
        local pcrs = "—"
    }
    if `pcf' != . {
        local pcfs = string(`pcf', "%4.1f")
    }
    else {
        local pcfs = "—"
    }
    local rowstyle = ""
    if `nbr' == 0 & `nyor' > 0 {
        local rowstyle = " style=background:#fdecea"
    }
    file write `fh' `"<tr`rowstyle'><td>`c_i'</td><td>`yr_i' &rarr; `yrn_i'</td><td class=r>`nbrs'</td><td class=r>`nyors'</td><td class=r>`ny1ors'</td><td class=r>`pcrs'%</td><td class=r>`nbfs'</td><td class=r>`nyofs'</td><td class=r>`ny1ofs'</td><td class=r>`pcfs'%</td></tr>"' _n
}
file write `fh' "</tbody></table></div>" _n

* -------- TEMPORARY: has_status component coverage by year --------
* FI adaptation (2026-08-27, tiinasav): direct follow-up to the RAW-vs-
* filtered continuity table above - a real run found FI 2020->2021 has
* normal (66.3%) RAW pb030 overlap but 0% once Table 5B's own has_status
* filter is applied, proving the people ARE present and the gap is in
* has_status coverage specifically. has_status is an OR of five
* components (see the "gen byte has_status = ..." line, Table 5B section
* above): has_pl030, has_pl031, has_pl032 (P-file activity-status
* variables, valid in different year ranges per the PL030/PL031/PL032
* crosswalk further down in this report), has_rb210_fallback (R-file
* register variable, pre-2021), has_rb211_fallback (R-file register
* variable, 2021+). This table reports each component's own coverage
* (% of that country/year's rows with a non-missing value), separately,
* so the exact component collapsing at a boundary is visible directly
* instead of only seeing the combined has_status OR.
use `status_components_5b', clear
gen byte obs = 1
collapse (sum) n_obs = obs (mean) pct_pl030 = has_pl030 pct_pl031 = has_pl031 ///
    pct_pl032 = has_pl032 pct_rb210fb = has_rb210_fallback ///
    pct_rb211fb = has_rb211_fallback pct_status = has_status, by(country year)
foreach v of varlist pct_pl030 pct_pl031 pct_pl032 pct_rb210fb pct_rb211fb pct_status {
    replace `v' = `v' * 100
}
sort country year

file write `fh' `"<h2 style=color:#c0392b>TEMPORARY: has_status component coverage by year (MasterP.dta)</h2>"' _n
file write `fh' `"<p class=meta style=color:#c0392b><b>Not part of the permanent report.</b> Follow-up to the RAW-vs-Table-5B-population continuity table above: FI 2020&rarr;2021 shows normal (66.3%) RAW pb030 overlap but 0% once Table 5B's own has_status filter is applied - the people are there, so the gap must be in has_status coverage (has_pl030 | has_pl031 | has_pl032 | has_rb210_fallback | has_rb211_fallback), not a missing sample. This table shows each component's own coverage (% of that country/year's MasterP.dta rows with a non-missing value), separately, to find exactly which one collapses at a boundary. Rows below 5% overall has_status coverage are highlighted.</p>"' _n
file write `fh' `"<div class=scroll><table><thead><tr><th>Country</th><th>Year</th><th class=r>n obs</th><th class=r>% pl030</th><th class=r>% pl031</th><th class=r>% pl032</th><th class=r>% rb210 fallback</th><th class=r>% rb211 fallback</th><th class=r>% has_status (any)</th></tr></thead><tbody>"' _n

local nrows = _N
forvalues i = 1/`nrows' {
    local c_i   = country[`i']
    local yr_i  = year[`i']
    local nobs  = n_obs[`i']
    local nobss = string(`nobs', "%9.0fc")
    local p1    = string(pct_pl030[`i'],   "%4.1f")
    local p2    = string(pct_pl031[`i'],   "%4.1f")
    local p3    = string(pct_pl032[`i'],   "%4.1f")
    local p4    = string(pct_rb210fb[`i'], "%4.1f")
    local p5    = string(pct_rb211fb[`i'], "%4.1f")
    local pst   = pct_status[`i']
    local p6    = string(`pst', "%4.1f")
    local rowstyle = ""
    if `pst' < 5 {
        local rowstyle = " style=background:#fdecea"
    }
    file write `fh' `"<tr`rowstyle'><td>`c_i'</td><td>`yr_i'</td><td class=r>`nobss'</td><td class=r>`p1'%</td><td class=r>`p2'%</td><td class=r>`p3'%</td><td class=r>`p4'%</td><td class=r>`p5'%</td><td class=r>`p6'%</td></tr>"' _n
}
file write `fh' "</tbody></table></div>" _n

* -------- TEMPORARY: of has_status(y), how many carry into y+1 via pb030+country --------
* FI adaptation (2026-08-27, tiinasav): user asked directly - of the 21%
* of FI's 2020 rows with a valid status (has_status=1), which ones are
* found in 2021's raw data and which aren't, using pb030+country? This
* answers exactly that, generalized to every country/year pair: among
* rows with has_status=1 in year y, how many have the SAME (country,
* pb030) present at all in y+1 (regardless of y+1's own has_status), and
* how many of those also have has_status=1 in y+1 - i.e. are actually
* usable to compute a drtren transition. Reuses `status_components_5b'
* (saved before Table 5B's own pb030_ambiguous drop, so a pb030 with
* colliding rows within a year is collapsed here via max(has_status)
* rather than silently keeping only one arbitrary row).
use `status_components_5b', clear
keep country year pb030 has_status
bysort country year pb030: egen t5x_hs_any = max(has_status)
bysort country year pb030: gen byte t5x_first = (_n == 1)
keep if t5x_first
drop has_status t5x_first
rename t5x_hs_any has_status
tempfile t5x_status
save `t5x_status'

use `t5x_status', clear
rename year year_next
rename has_status has_status_next
gen year = year_next - 1
drop year_next
tempfile t5x_status_next
save `t5x_status_next'

use `t5x_status', clear
merge 1:1 country year pb030 using `t5x_status_next'
gen byte present_next = (_merge == 3)
replace has_status_next = 0 if present_next == 0
gen byte linked_valid = present_next & has_status_next == 1

keep if has_status == 1
collapse (sum) n_status_y = has_status (sum) n_present_next = present_next ///
    (sum) n_linked_valid = linked_valid, by(country year)
gen year_next = year + 1
gen pct_present_next = n_present_next / n_status_y * 100
gen pct_linked_valid  = n_linked_valid / n_status_y * 100
sort country year

file write `fh' `"<h2 style=color:#c0392b>TEMPORARY: of has_status(y)=1 rows, how many link into y+1 via pb030+country</h2>"' _n
file write `fh' `"<p class=meta style=color:#c0392b><b>Not part of the permanent report.</b> Direct cross-tab: among rows with a valid retirement-status value in year y (has_status=1 - e.g. the 21.0% of FI's 2020 rows, driven entirely by pl031), how many share the same (country, pb030) with a row in y+1 at all (n present next, regardless of y+1's own has_status), and how many of those ALSO have has_status=1 in y+1 (n linked valid - i.e. actually usable to compute a drtren transition for that pair). A low "% present next" means this year's status-holders mostly do not reappear in the raw data at all; a "% present next" well above zero but "% linked valid" near zero means they DO reappear, but without a valid status value themselves in y+1.</p>"' _n
file write `fh' `"<div class=scroll><table><thead><tr><th>Country</th><th>Year &rarr; Year+1</th><th class=r>n with status(y)</th><th class=r>n present in y+1<br><span style=font-weight:400;font-size:10px>any status</span></th><th class=r>% present in y+1</th><th class=r>n present in y+1<br><span style=font-weight:400;font-size:10px>AND has_status=1</span></th><th class=r>% linked valid</th></tr></thead><tbody>"' _n

local nrows = _N
forvalues i = 1/`nrows' {
    local c_i   = country[`i']
    local yr_i  = year[`i']
    local yrn_i = year_next[`i']
    local nsy   = n_status_y[`i']
    local npn   = n_present_next[`i']
    local nlv   = n_linked_valid[`i']
    local ppn   = pct_present_next[`i']
    local plv   = pct_linked_valid[`i']
    local nsys  = string(`nsy', "%9.0fc")
    local npns  = string(`npn', "%9.0fc")
    local nlvs  = string(`nlv', "%9.0fc")
    local ppns  = string(`ppn', "%4.1f")
    local plvs  = string(`plv', "%4.1f")
    local rowstyle = ""
    if `plv' < 5 {
        local rowstyle = " style=background:#fdecea"
    }
    file write `fh' `"<tr`rowstyle'><td>`c_i'</td><td>`yr_i' &rarr; `yrn_i'</td><td class=r>`nsys'</td><td class=r>`npns'</td><td class=r>`ppns'%</td><td class=r>`nlvs'</td><td class=r>`plvs'%</td></tr>"' _n
}
file write `fh' "</tbody></table></div>" _n

* -------- TEMPORARY: rb210/rb211 raw coverage by year (MasterR.dta, no merge) --------
* FI adaptation (2026-08-27, tiinasav): the has_status component table
* above found the rb210 fallback at 0.0% for FI 2020, despite being added
* specifically to catch missing pl030/pl031 (entry 260) - suspicious,
* since roughly 79% of FI's 2020 rows have neither pl030 nor pl031. This
* checks rb210/rb211 coverage DIRECTLY in MasterR.dta, with NO merge onto
* the P-file at all, to tell apart two explanations: (a) the register
* variable itself is genuinely missing for FI in this window, or (b) it
* exists in MasterR.dta but the merge that brings it onto the P-file rows
* (merge 1:1 year upid uhid using masterr_5b, in Table 5B's own section
* above) fails to match - the same upid/uhid-instability mechanism
* chased throughout this investigation, but WITHIN a year (P-file row vs.
* R-file row for the same person/year) rather than across years.
use "`masters_path'/MasterR.dta", clear
capture confirm variable rb210
local have_rb210_chk = (_rc == 0)
capture confirm variable rb211
local have_rb211_chk = (_rc == 0)
if `have_rb210_chk' == 0 | `have_rb211_chk' == 0 {
    display as error "TEMP rb210/rb211 check: rb210 and/or rb211 not found in MasterR.dta."
}
else {
    gen byte obs = 1
    gen byte has_rb210_raw = (rb210 != .)
    gen byte has_rb211_raw = (rb211 != .)
    collapse (sum) n_obs = obs (mean) pct_rb210 = has_rb210_raw pct_rb211 = has_rb211_raw, by(country year)
    replace pct_rb210 = pct_rb210 * 100
    replace pct_rb211 = pct_rb211 * 100
    sort country year

    file write `fh' `"<h2 style=color:#c0392b>TEMPORARY: rb210/rb211 raw coverage by year (MasterR.dta, no P-file merge)</h2>"' _n
    file write `fh' `"<p class=meta style=color:#c0392b><b>Not part of the permanent report.</b> Checks whether rb210 (pre-2021 register activity status) and rb211 (2021+) actually exist in MasterR.dta for a given country/year, with no P-file merge involved at all - isolates whether the has_status component table's 0.0% rb210-fallback rate for FI 2020 is a genuine data-availability gap, or a merge-matching failure between the P-file and R-file rows for the same person/year.</p>"' _n
    file write `fh' `"<div class=scroll><table><thead><tr><th>Country</th><th>Year</th><th class=r>n obs</th><th class=r>% rb210 non-missing</th><th class=r>% rb211 non-missing</th></tr></thead><tbody>"' _n
    local nrows = _N
    forvalues i = 1/`nrows' {
        local c_i   = country[`i']
        local yr_i  = year[`i']
        local nobs  = n_obs[`i']
        local nobss = string(`nobs', "%9.0fc")
        local p1    = string(pct_rb210[`i'], "%4.1f")
        local p2    = string(pct_rb211[`i'], "%4.1f")
        file write `fh' `"<tr><td>`c_i'</td><td>`yr_i'</td><td class=r>`nobss'</td><td class=r>`p1'%</td><td class=r>`p2'%</td></tr>"' _n
    }
    file write `fh' "</tbody></table></div>" _n
}

* -------- TEMPORARY: pl030/pl031/pl032/rb210/rb211 level distributions, FI 2020 vs 2021 --------
* FI adaptation (2026-08-27, tiinasav): user asked, to check the rb210
* mystery directly, for the full VALUE-LEVEL distribution (not just non-
* missing %) of pl030/pl031/pl032/rb210/rb211 for FI, 2020 vs 2021 side
* by side, plus the same restricted to people old enough to retire
* ($age_can_retire+). Age comes from rx010 (age at interview), an R-file
* register variable that survives into MasterR.dta unmodified (it is only
* ever dropped from MasterP.dta's own final cleanup in
* eusilcpanel_loop.do, not from MasterR.dta's) - hard-stopped if not
* found, rather than silently guessing a different age source.
use "`masters_path'/MasterR.dta", clear
capture confirm variable rx010
if _rc != 0 {
    display as error "TEMP pl03x/rb21x level table: rx010 (age at interview) not found in MasterR.dta - cannot restrict to the age-eligible-to-retire population. Confirm MasterR.dta's actual age variable and update this section."
}
else {
    local age_can_retire_chk = cond("${age_can_retire}" != "", "${age_can_retire}", "`age_can_retire'")
    if "`age_can_retire_chk'" == "" {
        display as error "TEMP pl03x/rb21x level table: age_can_retire is not set (run 00A_master_conditions_FI.do first) - cannot restrict to the age-eligible-to-retire population."
    }
    else {
        keep if country == "FI" & inlist(year, 2020, 2021)
        keep year upid uhid rb210 rb211 rx010
        tempfile t5y_r
        save `t5y_r'

        use "`masters_path'/MasterP.dta", clear
        keep if country == "FI" & inlist(year, 2020, 2021)
        keep year upid uhid pl030 pl031 pl032
        merge 1:1 year upid uhid using `t5y_r', keep(master match) nogen

        gen byte age_eligible = (rx010 != . & rx010 >= `age_can_retire_chk')

        tempfile t5y_combined
        local t5y_first = 1
        foreach v of varlist pl030 pl031 pl032 rb210 rb211 {
            preserve
                gen double level_val  = `v'
                gen byte   level_miss = missing(`v')
                gen byte   y2020      = (year == 2020)
                gen byte   y2021      = (year == 2021)
                gen byte   y2020_elig = y2020 & age_eligible
                gen byte   y2021_elig = y2021 & age_eligible
                collapse (sum) n2020 = y2020 n2021 = y2021 ///
                    n2020_elig = y2020_elig n2021_elig = y2021_elig, ///
                    by(level_val level_miss)
                gen str8 varname = "`v'"
                if `t5y_first' {
                    save `t5y_combined', replace
                    local t5y_first = 0
                }
                else {
                    append using `t5y_combined'
                    save `t5y_combined', replace
                }
            restore
        }

        use `t5y_combined', clear
        gen byte varorder = .
        replace varorder = 1 if varname == "pl030"
        replace varorder = 2 if varname == "pl031"
        replace varorder = 3 if varname == "pl032"
        replace varorder = 4 if varname == "rb210"
        replace varorder = 5 if varname == "rb211"
        sort varorder level_miss level_val

        file write `fh' `"<h2 style=color:#c0392b>TEMPORARY: pl030/pl031/pl032/rb210/rb211 level distributions, FI 2020 vs 2021</h2>"' _n
        file write `fh' `"<p class=meta style=color:#c0392b><b>Not part of the permanent report.</b> Full value-level distribution (not just non-missing %) for each of pl030/pl031/pl032/rb210/rb211, FI only, 2020 vs 2021 side by side - added to check the rb210 mystery directly: does rb210's 19.9% raw MasterR.dta coverage for 2020 sit on the same rows as pl031's 21.0%, or a different subset? <b>(all)</b> columns cover every row that year; <b>(age `age_can_retire_chk'+)</b> columns restrict to rx010 (age at interview) &ge; `age_can_retire_chk' - the population R1a/R1b actually estimate on.</p>"' _n
        file write `fh' `"<div class=scroll><table><thead><tr><th>Variable</th><th>Level</th><th class=r>n 2020<br><span style=font-weight:400;font-size:10px>(all)</span></th><th class=r>n 2021<br><span style=font-weight:400;font-size:10px>(all)</span></th><th class=r>n 2020<br><span style=font-weight:400;font-size:10px>(age `age_can_retire_chk'+)</span></th><th class=r>n 2021<br><span style=font-weight:400;font-size:10px>(age `age_can_retire_chk'+)</span></th></tr></thead><tbody>"' _n

        local nrows = _N
        forvalues i = 1/`nrows' {
            local vn_i  = varname[`i']
            local lm_i  = level_miss[`i']
            local lv_i  = level_val[`i']
            local n20   = n2020[`i']
            local n21   = n2021[`i']
            local n20e  = n2020_elig[`i']
            local n21e  = n2021_elig[`i']
            if `lm_i' {
                local lbl_i "(missing)"
            }
            else {
                local lbl_i = string(`lv_i', "%9.0g")
            }
            local n20s  = string(`n20',  "%9.0fc")
            local n21s  = string(`n21',  "%9.0fc")
            local n20es = string(`n20e', "%9.0fc")
            local n21es = string(`n21e', "%9.0fc")
            file write `fh' `"<tr><td>`vn_i'</td><td>`lbl_i'</td><td class=r>`n20s'</td><td class=r>`n21s'</td><td class=r>`n20es'</td><td class=r>`n21es'</td></tr>"' _n
        }
        file write `fh' "</tbody></table></div>" _n
    }
}

* -------- TEMPORARY: drtren coverage by year, from the actual pipeline output --------
* FI adaptation (2026-08-27, tiinasav): everything above diagnoses
* MasterP.dta/MasterR.dta directly - one step removed from what R1a/R1b
* (07_reg_retirement_FI.do) actually estimate on. drtren (built in
* 02_create_variables_FI.do from "replace drtren = 0 if l.dlrtrd == 0" -
* i.e. it requires the PRIOR wave's row for the same idperson, and
* idperson is a straight clonevar of upid) is R1a/R1b's own dependent
* variable. This loads a small diag file 02_create_variables_FI.do saves
* right after building drtren, showing its own year-by-year coverage
* DOWNSTREAM of 01_prepare_pooled_data_FI.do's majority-vote pb030 dedup
* (entry 266) and 01B_fix_pl031_gap_FI.do's pl031 backfill - the closest
* diagnostic yet to "are the regressions actually getting real data" for
* the affected years.
local data_path = cond("${dir_data}" != "", "${dir_data}", ///
                  cond("`dir_data'" != "", "`dir_data'", "`work_path'/data"))
display "TEMP drtren check: looking for `data_path'/diag_drtren_by_year.dta"
if fileexists("`data_path'/diag_drtren_by_year.dta") == 0 {
    file write `fh' `"<h2 style=color:#c0392b>TEMPORARY: drtren coverage by year (pipeline output)</h2>"' _n
    file write `fh' `"<p class=meta style=color:#c0392b>diag_drtren_by_year.dta not found in <code>`data_path'</code> - run 02_create_variables_FI.do first.</p>"' _n
}
else {
    use "`data_path'/diag_drtren_by_year.dta", clear
    sort year

    file write `fh' `"<h2 style=color:#c0392b>TEMPORARY: drtren coverage by year (02_create_variables_FI.do output - what R1a/R1b actually receive)</h2>"' _n
    file write `fh' `"<p class=meta style=color:#c0392b><b>Not part of the permanent report.</b> drtren is R1a/R1b's actual dependent variable - it needs the prior wave's row for the same idperson (=upid) to be anything other than missing (-9). This checks its own coverage by year directly in the data-construction pipeline's output, downstream of every fix applied so far, showing whether the MasterP.dta-level gaps found above (2020/2021 especially) survive all the way through to the regression input, or get resolved along the way. <b>% valid (all)</b> mixes two very different populations: people below $age_can_retire (forced to -9 by "Impose simulation eligability" regardless of data availability - normal, unrelated to the pb030/upid issue) and people at/above that age whose -9 reflects a genuinely missing l.dlrtrd. Since ~85% of every year is age-ineligible, that much larger group can mask a real coverage problem in the age-eligible (R1a/R1b-relevant) population - so <b>% valid (age-eligible)</b>, restricted to dag &ge; $age_can_retire, is the number that actually matters for interpreting R1a/R1b's real estimation sample.</p>"' _n
    file write `fh' `"<div class=scroll><table><thead><tr><th>Year</th><th class=r>n obs</th><th class=r>n missing (-9)</th><th class=r>n not-retired (0)</th><th class=r>n entered retirement (1)</th><th class=r>% valid<br><span style=font-weight:400;font-size:10px>(all)</span></th><th class=r>n age-eligible<br><span style=font-weight:400;font-size:10px>dag &ge; age_can_retire</span></th><th class=r>n eligible &amp; valid</th><th class=r>% valid<br><span style=font-weight:400;font-size:10px>(age-eligible)</span></th></tr></thead><tbody>"' _n
    local nrows = _N
    forvalues i = 1/`nrows' {
        local yr_i   = year[`i']
        local nobs   = n_obs[`i']
        local nm9    = n_drtren_missing[`i']
        local n0     = n_drtren_notret[`i']
        local n1     = n_drtren_ret[`i']
        local pv     = pct_drtren_valid[`i']
        local nae    = n_age_eligible[`i']
        local nev    = n_elig_valid[`i']
        local pve    = pct_elig_valid[`i']
        local nobss  = string(`nobs', "%9.0fc")
        local nm9s   = string(`nm9',  "%9.0fc")
        local n0s    = string(`n0',   "%9.0fc")
        local n1s    = string(`n1',   "%9.0fc")
        local pvs    = string(`pv',   "%4.1f")
        local naes   = string(`nae',  "%9.0fc")
        local nevs   = string(`nev',  "%9.0fc")
        local pves   = string(`pve',  "%4.1f")
        local rowstyle = ""
        if `pve' < 5 {
            local rowstyle = " style=background:#fdecea"
        }
        file write `fh' `"<tr`rowstyle'><td>`yr_i'</td><td class=r>`nobss'</td><td class=r>`nm9s'</td><td class=r>`n0s'</td><td class=r>`n1s'</td><td class=r>`pvs'%</td><td class=r>`naes'</td><td class=r>`nevs'</td><td class=r><b>`pves'%</b></td></tr>"' _n
    }
    file write `fh' "</tbody></table></div>" _n

}

/* -------- SECTION 5C: PB030 DUPLICATE CHECK ON THE POOLED PANEL (POST-FIX) -------- */
// FI adaptation (2026-08-27, tiinasav): verifies whether the majority-vote
// pb030 deduplication added to 01_prepare_pooled_data_FI.do (CHANGES_TO_CODE.md
// entry 266) actually eliminated the (country, year, pb030) collisions Table
// 5B/Figure 5B found in the raw MasterP.dta above. This checks a DIFFERENT
// file than Table 5B: the POOLED, POST-FIX panel that 02_create_variables_FI.do
// actually consumes (`cc'-SILC_pooled_all_obs_01.dta), not MasterP.dta
// directly - Table 5B's own row-dropping only ever affected its own
// diagnostic table, never the production pipeline's input.
// FI adaptation (2026-12-21, tiinasav; changed the same day): a raw person
// id (pb030) identifies a person only within one panel (rotation group and
// drop-out year). In 2012-2013 rotation groups 1 and 3 use the same raw ids
// for different persons, and a rotation group reuses them in a later panel
// (CHANGES_TO_CODE.md entries 1028-1029). A rotation group has one panel in
// a year, so two rows with the same pb030 in a year are two persons unless
// they are in the same rotation group (the 3rd character of upid). A duplicate here is a row that shares year, rotation
// group and pb030 with another row: one person counted twice. 01's id check
// 8 stops the run if one exists, so this table shows zeros after a
// completed 01.
//
// Uses missing(pb030) rather than a hardcoded "== ." or "== """ comparison:
// pb030's storage type (string vs numeric) can differ depending on which
// upstream step last touched it, and a real Stata run against this exact
// file hit r(109) "type mismatch" from assuming it was numeric. missing()
// evaluates correctly regardless of storage type, so this check does not
// need to know pb030's type in advance.
file write `fh' `"<h2 id=t5c>Table 5C: pb030 duplicate check on the pooled panel (post-fix)<span class=fi-only-badge>FI only — country filter does not apply</span></h2>"' _n
file write `fh' `"<p class=meta><span class="src-badge src-gen">GENERATED</span>Source: <code>`cc'-SILC_pooled_all_obs_01.dta</code>, the output of 01_prepare_pooled_data_FI.do (run that script first) - the actual pooled panel 02_create_variables_FI.do's lag-based variables consume, not MasterP.dta directly.</p>"' _n
file write `fh' `"<p class=meta><b>What this checks:</b> each (year, rotation group, pb030) combination should appear at most once among rows with a real pb030 value. A raw person id identifies a person only within one panel (rotation group and drop-out year): in 2012-2013 rotation groups 1 and 3 use the same raw ids for different persons, and a rotation group reuses them in a later panel (CHANGES_TO_CODE.md entries 1028-1029). A rotation group (the 3rd character of upid) has one panel in a year, so rows with the same pb030 in different rotation groups are not duplicates. 01's id check 8 stops the run if a duplicate exists, so a completed 01 gives zeros here. <b>n missing pb030</b> are rows with no P-file match at all (e.g. children, or adults not interviewed for the P-file) - expected, not a defect, and excluded from the duplicate count. <b>n dup (non-missing)</b> are rows that still share year, rotation group and pb030 with at least one other row despite having a real pb030 value - if this is not zero, either the fix did not run, or a later merge in 01_prepare_pooled_data_FI.do (e.g. the 1:m household-level D-file merge, which happens after the fix) reintroduced duplication that the P-file-level fix cannot reach.</p>"' _n

local data_path = cond("${dir_data}" != "", "${dir_data}", ///
                  cond("`dir_data'" != "", "`dir_data'", "`work_path'/data"))
display "Section 5C: looking for `data_path'/`cc'-SILC_pooled_all_obs_01.dta"
if fileexists("`data_path'/`cc'-SILC_pooled_all_obs_01.dta") == 0 {
    file write `fh' `"<p class=meta style=color:#c0392b>File not found in <code>`data_path'</code> — run 01_prepare_pooled_data_FI.do first.</p>"' _n
    display "Section 5C: file NOT found"
}
else {
    display "Section 5C: file found — loading"
    use "`data_path'/`cc'-SILC_pooled_all_obs_01.dta", clear
    capture confirm variable pb030 upid
    if _rc != 0 {
        file write `fh' `"<p class=meta style=color:#c0392b>pb030 or upid not found in this file — cannot run the duplicate check.</p>"' _n
        display as error "Section 5C: pb030 or upid not found in `data_path'/`cc'-SILC_pooled_all_obs_01.dta"
    }
    else {
        * FI adaptation (2026-12-21, tiinasav): rotation group added, see the
        * note above this section
        keep year upid pb030
        gen t5c_rg = substr(upid, 3, 1)
        gen byte t5c_missing_pb030 = missing(pb030)
        gen byte t5c_obs = 1

        preserve
            collapse (sum) t5c_n_obs = t5c_obs (sum) t5c_n_missing = t5c_missing_pb030, by(year)
            tempfile t5c_totals
            save `t5c_totals'
        restore

        keep if !t5c_missing_pb030
        bysort year t5c_rg pb030: gen byte t5c_dup = (_N > 1)
        gen byte t5c_nonmiss = 1
        collapse (sum) t5c_n_nonmissing = t5c_nonmiss (sum) t5c_n_dup = t5c_dup, by(year)
        tempfile t5c_dupcheck
        save `t5c_dupcheck'

        use `t5c_totals', clear
        merge 1:1 year using `t5c_dupcheck', nogen
        replace t5c_n_nonmissing = 0 if missing(t5c_n_nonmissing)
        replace t5c_n_dup        = 0 if missing(t5c_n_dup)
        gen t5c_pct_dup = cond(t5c_n_nonmissing > 0, t5c_n_dup / t5c_n_nonmissing * 100, .)
        sort year

        file write `fh' `"<div class=scroll><table><thead><tr><th>Year</th><th class=r>n obs</th><th class=r>n missing pb030<br><span style=font-weight:400;font-size:10px>n / %</span></th><th class=r>n non-missing pb030</th><th class=r>n dup (non-missing)<br><span style=font-weight:400;font-size:10px>n / %</span></th><th>Status</th></tr></thead><tbody>"' _n

        local nrows = _N
        forvalues i = 1/`nrows' {
            local yr_i   = string(year[`i'])
            local ntot   = t5c_n_obs[`i']
            local nmiss  = t5c_n_missing[`i']
            local nnm    = t5c_n_nonmissing[`i']
            local ndup   = t5c_n_dup[`i']
            local pdup   = t5c_pct_dup[`i']
            local ntots  = string(`ntot',  "%9.0fc")
            local nmisss = string(`nmiss', "%9.0fc")
            local nnms   = string(`nnm',   "%9.0fc")
            local ndups  = string(`ndup',  "%9.0fc")
            if `ntot' > 0 {
                local pmiss = string(`nmiss' / `ntot' * 100, "%4.1f")
            }
            else {
                local pmiss = "—"
            }
            if `pdup' != . {
                local pdups = string(`pdup', "%4.1f")
            }
            else {
                local pdups = "—"
            }
            if `ndup' == 0 {
                local status = `"<span class=ok>&#10003; none</span>"'
            }
            else {
                local status = `"<span class=warn>&#9888; `ndup' rows</span>"'
            }
            file write `fh' "<tr><td>`yr_i'</td><td class=r>`ntots'</td>" _n
            file write `fh' `"<td class=r>`nmisss' / `pmiss'%</td>"' _n
            file write `fh' `"<td class=r>`nnms'</td>"' _n
            file write `fh' `"<td class=r>`ndups' / `pdups'%</td>"' _n
            file write `fh' `"<td>`status'</td></tr>"' _n
        }
        file write `fh' "</tbody>" _n

        quietly summarize t5c_n_obs
        local tot_obs = r(sum)
        quietly summarize t5c_n_missing
        local tot_miss = r(sum)
        quietly summarize t5c_n_nonmissing
        local tot_nnm = r(sum)
        quietly summarize t5c_n_dup
        local tot_dup = r(sum)
        if `tot_nnm' > 0 {
            local tot_pdup = string(`tot_dup' / `tot_nnm' * 100, "%4.2f")
        }
        else {
            local tot_pdup = "—"
        }
        if `tot_dup' == 0 {
            local tot_status = `"<span class=ok>&#10003; zero duplicate rows remain</span>"'
        }
        else {
            local tot_status = `"<span class=warn>&#9888; `tot_dup' duplicate rows remain</span>"'
        }
        local tot_obs_s  = string(`tot_obs',  "%12.0fc")
        local tot_miss_s = string(`tot_miss', "%12.0fc")
        local tot_nnm_s  = string(`tot_nnm',  "%12.0fc")
        local tot_dup_s  = string(`tot_dup',  "%12.0fc")
        file write `fh' `"<tfoot><tr><td><b>Total</b></td><td class=r>`tot_obs_s'</td><td class=r>`tot_miss_s'</td><td class=r>`tot_nnm_s'</td><td class=r>`tot_dup_s' / `tot_pdup'%</td><td>`tot_status'</td></tr></tfoot>"' _n
        file write `fh' "</table></div>" _n
    }
}

/* -------- SECTION 6: PL030 / PL031 / PL032 LEVEL CROSSWALK -------- */
// FI adaptation (2026-07-09, tiinasav): static reference table (no data
// dependency — hardcoded from the recode rules in 02_create_variables_FI.do
// and cross-checked against 02_create_variables_PL.do, which uses the
// identical mapping). PL030 (2004-2008) and PL031 (2009-2020) split
// "Employed" by full/part-time and employee/self-employed; PL032
// (2021-2024) collapsed all of that into a single code, so the
// correspondence from PL032 back to PL030/PL031 is one-to-many for
// "Employed" and one-to-one elsewhere.
// CORRECTED 2026-07-10 (tiinasav): this table previously claimed PL032=7
// (military/civilian service) had no distinct PL031 equivalent. That was
// wrong — Eurostat's EU-SILC codebook (GESIS Codebook_EU-SILC-panel.pdf;
// DIW/DOCSILC065 variable list) defines PL031=9 as exactly this category,
// identical in meaning to PL030=7 and PL032=7. 02_create_variables_FI.do's
// recode had omitted pl031==9 from the "Not employed" bucket on this same
// wrong assumption (same bug class as the pl030==7 gap fixed 2026-07-08) —
// fixed alongside this table update. 02_create_variables_PL.do has the
// identical gap, left unfixed there (out of scope).
file write `fh' `"<h2 id=t6>Table 6: PL030 / PL031 / PL032 level crosswalk<span class=fi-only-badge>FI only — country filter does not apply</span></h2>"' _n
file write `fh' `"<p class=meta><span class="src-badge src-static">STATIC REFERENCE</span>Not derived from data — hand-written, showing which raw EU-SILC level of each vintage of the self-defined economic status variable corresponds to which, and which <code>les_c4</code> category each maps to in 02_create_variables_FI.do. Cross-checked against 02_create_variables_PL.do, which recodes these three variables identically. Read alongside Table 7 to see, per year, how many observations fall in each raw level.</p>"' _n
file write `fh' `"<div class=scroll><table><thead><tr><th>PL032 level</th><th>Label</th><th>&rarr; les_c4</th><th>Corresponding PL031 level(s)</th><th>Corresponding PL030 level(s)</th></tr></thead><tbody>"' _n
file write `fh' "<tr><td>1</td><td>Employed</td><td>Employed</td><td>1, 2, 3, 4 (Employee/self-employed, FT/PT)</td><td>1, 2 (Working FT/PT)</td></tr>" _n
file write `fh' "<tr><td>2</td><td>Unemployed</td><td>Not employed</td><td>5</td><td>3</td></tr>" _n
file write `fh' "<tr><td>3</td><td>Retired</td><td>Retired</td><td>7</td><td>5</td></tr>" _n
file write `fh' "<tr><td>4</td><td>Unable to work</td><td>Not employed</td><td>8 (Sickness/disability)</td><td>6 (Sickness/disability)</td></tr>" _n
file write `fh' "<tr><td>5</td><td>Student</td><td>Student</td><td>6</td><td>4</td></tr>" _n
file write `fh' "<tr><td>6</td><td>Domestic tasks</td><td>Not employed</td><td>10</td><td>8</td></tr>" _n
file write `fh' "<tr><td>7</td><td>Military/civilian service</td><td>Not employed</td><td>9</td><td>7</td></tr>" _n
file write `fh' "<tr><td>8</td><td>Other</td><td>Not employed</td><td>11 (Other inactive)</td><td>9 (Other inactive)</td></tr>" _n
file write `fh' "</tbody></table></div>" _n

/* -------- SECTION 7: PL030 / PL031 / PL032 RAW LEVEL BREAKDOWN BY YEAR -------- */
// FI adaptation (2026-07-09, tiinasav): lets the user inspect exactly which
// raw pl03x levels feed into each year's les_c4 category — added after
// noticing les_c4's "Not employed" share does not track Statistics Finland's
// official unemployment rate (StatFin 13aj): "Not employed" is a broad
// bucket (unemployed, disabled, domestic, military, other-inactive
// combined — see Table 6's description for the exact recode rules), of
// which unemployment is only one raw level per variable.
file write `fh' `"<h2 id=t7>Table 7: PL030 / PL031 / PL032 raw level breakdown by year<span class=fi-only-badge>FI only — country filter does not apply</span></h2>"' _n
file write `fh' `"<p class=meta><span class="src-badge src-gen">GENERATED — ECONOMIC ACTIVITY STATUS section</span>Source: <code>diag_pl03x_levels_by_year.dta</code> + <code>diag_activity_vars_by_year.dta</code>, both saved by 02_create_variables_FI.do (run that script first). One column per raw EU-SILC level of pl030 (2004-2008), pl031 (2009-2020), and pl032 (2021-2024). Column header shows the variable=level, and in small text the <code>les_c4</code> category it maps to (see Table 6 for the exact recode rules — note retirement is layered on afterwards, so pl030==5 / pl031==7 / pl032==3 show as Retired here even though the direct pl0xx-to-les_c3 step alone would put them in Not employed). Columns are colour-coded and separated by a border by their final <code>les_c4</code> category (green=Employed, blue=Student, orange=Not employed, purple=Retired). % is of that variable's own non-missing total that year (n_pl030/n_pl031/n_pl032 from Table 6), so one variable's levels sum to ~100% — not of n obs, and not comparable across variables in different years. Use this to see which raw levels actually make up "Not employed" in a given year before comparing it to an external, unemployment-only benchmark.</p>"' _n
// FI adaptation (2026-07-10, tiinasav): toggle between % and raw n so the
// counts here can be compared directly against Table 9's n-based figures,
// without needing a separate 6a/6b table pair.
file write `fh' `"<div class=filter-bar><label>Show:</label>"' _n
file write `fh' `"<label><input type=radio name=t7mode value=pct checked onchange="setT7Mode(this.value)"> %</label>"' _n
file write `fh' `"<label><input type=radio name=t7mode value=n onchange="setT7Mode(this.value)"> n</label>"' _n
file write `fh' "</div>" _n

local data_path = cond("${dir_data}" != "", "${dir_data}", ///
                  cond("`dir_data'" != "", "`dir_data'", "`work_path'/data"))
display "Section 7: looking for diag_pl03x_levels_by_year in: `data_path'"
if fileexists("`data_path'/diag_pl03x_levels_by_year.dta") == 0 {
    file write `fh' `"<p class=meta style=color:#c0392b>File not found in <code>`data_path'</code> — run 02_create_variables_FI.do first.</p>"' _n
    display "Section 7: diag_pl03x_levels_by_year.dta NOT found"
}
else if fileexists("`data_path'/diag_activity_vars_by_year.dta") == 0 {
    file write `fh' `"<p class=meta style=color:#c0392b>diag_activity_vars_by_year.dta not found in <code>`data_path'</code> (needed for the % denominators) — run 02_create_variables_FI.do first.</p>"' _n
    display "Section 7: diag_activity_vars_by_year.dta NOT found"
}
else {
    display "Section 7: files found — loading"
    use "`data_path'/diag_pl03x_levels_by_year.dta", clear
    merge 1:1 swv using "`data_path'/diag_activity_vars_by_year.dta", nogen keepusing(n_pl030 n_pl031 n_pl032)
    sort swv

    * FI adaptation (2026-07-10, tiinasav): diag_pl03x_levels_by_year.dta may
    * be a STALE file saved by an older run of 02_create_variables_FI.do, from
    * before the pl031_9 column was added there (2026-07-10 fix for the
    * pl031==9 gap). Without this guard, the loop below would crash with
    * "pl031_9 not found" instead of explaining why.
    cap confirm variable pl031_9
    if _rc != 0 {
        file write `fh' `"<p class=meta style=color:#c0392b>diag_pl03x_levels_by_year.dta is missing the <code>pl031_9</code> column — it was saved by an OLDER run of 02_create_variables_FI.do (before pl031==9 was added to the "Not employed" recode, 2026-07-10). Re-run 02_create_variables_FI.do to regenerate it, then re-run this script.</p>"' _n
        display "Section 7: diag_pl03x_levels_by_year.dta is STALE (missing pl031_9) — re-run 02_create_variables_FI.do"
    }
    else {

    * FI adaptation (2026-07-09, tiinasav): columns grouped by final les_c4
    * category (Employed/Student/Not employed/Retired), and within each
    * group ordered pl030, pl031, pl032 — easier to scan a single category
    * across all three variable vintages than the previous pl030-then-
    * pl031-then-pl032 layout.
    * FI adaptation (2026-07-10, tiinasav): each les_c4 category tinted a
    * distinct colour (green=Employed, blue=Student, orange=Not employed,
    * purple=Retired) with a solid left border on the first column of each
    * group, so the category boundaries are visually unmistakable.
    file write `fh' `"<div id=t7wrap class="scroll t7-mode-pct"><table><thead><tr><th rowspan=2>Year</th>"' _n
    file write `fh' `"<th colspan=7 class="grp-emp grp-start">Employed</th><th colspan=3 class="grp-stu grp-start">Student</th><th colspan=15 class="grp-noe grp-start">Not employed</th><th colspan=3 class="grp-ret grp-start">Retired</th></tr>"' _n
    file write `fh' "<tr>" _n
    * Employed (7): pl030 1,2; pl031 1,2,3,4; pl032 1
    file write `fh' `"<th class="r grp-emp grp-start">PL030=1<br><span style=font-weight:400;font-size:10px>Working FT</span></th>"' _n
    file write `fh' `"<th class="r grp-emp">PL030=2<br><span style=font-weight:400;font-size:10px>Working PT</span></th>"' _n
    file write `fh' `"<th class="r grp-emp">PL031=1<br><span style=font-weight:400;font-size:10px>Employee FT</span></th>"' _n
    file write `fh' `"<th class="r grp-emp">PL031=2<br><span style=font-weight:400;font-size:10px>Employee PT</span></th>"' _n
    file write `fh' `"<th class="r grp-emp">PL031=3<br><span style=font-weight:400;font-size:10px>Self-employed FT</span></th>"' _n
    file write `fh' `"<th class="r grp-emp">PL031=4<br><span style=font-weight:400;font-size:10px>Self-employed PT</span></th>"' _n
    file write `fh' `"<th class="r grp-emp">PL032=1<br><span style=font-weight:400;font-size:10px>Employed</span></th>"' _n
    * Student (3): pl030 4; pl031 6; pl032 5
    file write `fh' `"<th class="r grp-stu grp-start">PL030=4<br><span style=font-weight:400;font-size:10px>Student</span></th>"' _n
    file write `fh' `"<th class="r grp-stu">PL031=6<br><span style=font-weight:400;font-size:10px>Student</span></th>"' _n
    file write `fh' `"<th class="r grp-stu">PL032=5<br><span style=font-weight:400;font-size:10px>Student</span></th>"' _n
    * Not employed (15): pl030 3,6,7,8,9; pl031 5,8,9,10,11; pl032 2,4,6,7,8
    file write `fh' `"<th class="r grp-noe grp-start">PL030=3<br><span style=font-weight:400;font-size:10px>Unemployed</span></th>"' _n
    file write `fh' `"<th class="r grp-noe">PL030=6<br><span style=font-weight:400;font-size:10px>Sickness/disability</span></th>"' _n
    file write `fh' `"<th class="r grp-noe">PL030=7<br><span style=font-weight:400;font-size:10px>Military/community service</span></th>"' _n
    file write `fh' `"<th class="r grp-noe">PL030=8<br><span style=font-weight:400;font-size:10px>Domestic tasks</span></th>"' _n
    file write `fh' `"<th class="r grp-noe">PL030=9<br><span style=font-weight:400;font-size:10px>Other inactive</span></th>"' _n
    file write `fh' `"<th class="r grp-noe">PL031=5<br><span style=font-weight:400;font-size:10px>Unemployed</span></th>"' _n
    file write `fh' `"<th class="r grp-noe">PL031=8<br><span style=font-weight:400;font-size:10px>Sickness/disability</span></th>"' _n
    file write `fh' `"<th class="r grp-noe">PL031=9<br><span style=font-weight:400;font-size:10px>Military/community service</span></th>"' _n
    file write `fh' `"<th class="r grp-noe">PL031=10<br><span style=font-weight:400;font-size:10px>Domestic tasks</span></th>"' _n
    file write `fh' `"<th class="r grp-noe">PL031=11<br><span style=font-weight:400;font-size:10px>Other inactive</span></th>"' _n
    file write `fh' `"<th class="r grp-noe">PL032=2<br><span style=font-weight:400;font-size:10px>Unemployed</span></th>"' _n
    file write `fh' `"<th class="r grp-noe">PL032=4<br><span style=font-weight:400;font-size:10px>Unable to work</span></th>"' _n
    file write `fh' `"<th class="r grp-noe">PL032=6<br><span style=font-weight:400;font-size:10px>Domestic tasks</span></th>"' _n
    file write `fh' `"<th class="r grp-noe">PL032=7<br><span style=font-weight:400;font-size:10px>Military/civilian service</span></th>"' _n
    file write `fh' `"<th class="r grp-noe">PL032=8<br><span style=font-weight:400;font-size:10px>Other</span></th>"' _n
    * Retired (3): pl030 5; pl031 7; pl032 3
    file write `fh' `"<th class="r grp-ret grp-start">PL030=5<br><span style=font-weight:400;font-size:10px>Retired</span></th>"' _n
    file write `fh' `"<th class="r grp-ret">PL031=7<br><span style=font-weight:400;font-size:10px>Retired</span></th>"' _n
    file write `fh' `"<th class="r grp-ret">PL032=3<br><span style=font-weight:400;font-size:10px>Retired</span></th>"' _n
    file write `fh' "</tr></thead><tbody>" _n

    * built as separate single-line locals (not /// continuation inside the
    * quoted string) — /// continuation inside an open quote is not reliably
    * valid Stata syntax and raised "invalid syntax r(198)" here previously
    local alltoks "pl030_1 pl030_2 pl031_1 pl031_2 pl031_3 pl031_4 pl032_1"
    local alltoks "`alltoks' pl030_4 pl031_6 pl032_5"
    local alltoks "`alltoks' pl030_3 pl030_6 pl030_7 pl030_8 pl030_9 pl031_5 pl031_8 pl031_9 pl031_10 pl031_11 pl032_2 pl032_4 pl032_6 pl032_7 pl032_8"
    local alltoks "`alltoks' pl030_5 pl031_7 pl032_3"

    local nrows = _N
    forvalues i = 1/`nrows' {
        local yr_i    = string(swv[`i'])
        local ntot030 = n_pl030[`i']
        local ntot031 = n_pl031[`i']
        local ntot032 = n_pl032[`i']

        file write `fh' "<tr><td>`yr_i'</td>" _n

        * FI adaptation (2026-07-10, tiinasav): pos tracks this column's
        * position (1-28) in alltoks to pick its les_c4 group colour and
        * whether it is the first column of that group (grp-start border) —
        * matches the position ranges used in the header block above
        * (Employed 1-7, Student 8-10, Not employed 11-25, Retired 26-28).
        local pos = 0
        foreach tok of local alltoks {
            local pos = `pos' + 1
            local nv = `tok'[`i']
            if strpos("`tok'", "pl030") == 1 {
                local ntotv = `ntot030'
            }
            else if strpos("`tok'", "pl031") == 1 {
                local ntotv = `ntot031'
            }
            else {
                local ntotv = `ntot032'
            }
            if `ntotv' > 0 {
                local pct = string(`nv' / `ntotv' * 100, "%4.1f")
            }
            else {
                local pct = "—"
            }
            local nvs = string(`nv', "%9.0fc")
            if `pos' <= 7 {
                local grp "grp-emp"
            }
            else if `pos' <= 10 {
                local grp "grp-stu"
            }
            else if `pos' <= 25 {
                local grp "grp-noe"
            }
            else {
                local grp "grp-ret"
            }
            local startcls = cond(inlist(`pos', 1, 8, 11, 26), " grp-start", "")
            file write `fh' `"<td class="r `grp''startcls'"><span class=v-pct>`pct'%</span><span class=v-n>`nvs'</span></td>"' _n
        }
        file write `fh' "</tr>" _n
    }
    file write `fh' "</tbody></table></div>" _n
    }
}

/* -------- les_c4 categories scatter chart (accompanies Table 7) -------- */
// FI adaptation (2026-07-10, tiinasav): reproduces a chart the user built in
// Excel from diag_lesc4_by_year.dta (year on x, % of the classified
// population on y, one dot series per les_c4 category). Rendered as inline
// SVG (no external JS/chart library) so the page stays self-contained and
// still prints cleanly to PDF. Colours reuse the les_c4 category colours
// already assigned in Table 7 (green/blue/orange/purple), for a consistent
// identity mapping across the whole page rather than a fresh ad hoc palette.
if fileexists("`data_path'/diag_lesc4_by_year.dta") == 0 {
    file write `fh' `"<p class=meta style=color:#c0392b>diag_lesc4_by_year.dta not found in <code>`data_path'</code> — run 02_create_variables_FI.do first (needed for the les_c4 chart).</p>"' _n
    display "les_c4 chart: diag_lesc4_by_year.dta NOT found"
}
else {
    preserve
        use "`data_path'/diag_lesc4_by_year.dta", clear
        gen nclass    = n_employed + n_student + n_notemployed + n_retired
        gen pct_emp   = n_employed    / nclass * 100
        gen pct_stud  = n_student     / nclass * 100
        gen pct_noemp = n_notemployed / nclass * 100
        gen pct_ret   = n_retired     / nclass * 100
        sort swv

        qui sum swv
        local xmin = floor(r(min)/5)*5
        local xmax = ceil(r(max)/5)*5
        local xrange = `xmax' - `xmin'

        local ymax = 10
        foreach v in pct_emp pct_stud pct_noemp pct_ret {
            qui sum `v'
            if r(max) > `ymax' {
                local ymax = r(max)
            }
        }
        local ymax = ceil(`ymax'/10)*10

        * SVG plot geometry (pixels)
        local svgw = 700
        local svgh = 400
        local mL = 55
        local mR = 20
        local mT = 15
        local mB = 35
        local plotw = `svgw' - `mL' - `mR'
        local ploth = `svgh' - `mT' - `mB'
        local plotR = `mL' + `plotw'
        local plotB = `mT' + `ploth'

        file write `fh' `"<h2 id=fig1>Figure 1: les_c4 categories over time<span class=fi-only-badge>FI only — country filter does not apply</span></h2>"' _n
        file write `fh' `"<p class=meta><span class="src-badge src-gen">GENERATED — ECONOMIC ACTIVITY STATUS WITH RETIREMENT section</span>Source: <code>diag_lesc4_by_year.dta</code> (saved by 02_create_variables_FI.do). % is of the classified population that year (n_employed+n_student+n_notemployed+n_retired — same "nclass" basis as Table 8's percentages). Colours match the les_c4 category colours used in Table 7.</p>"' _n
        file write `fh' `"<svg width=`svgw' height=`svgh' viewBox="0 0 `svgw' `svgh'" style="max-width:100%;height:auto">"' _n

        * y-axis gridlines + tick labels (every 10 percentage points)
        local nygrid = `ymax' / 10
        forvalues g = 0/`nygrid' {
            local gv  = `g' * 10
            local gy  = `plotB' - (`gv'/`ymax')*`ploth'
            local tly = `gy' + 4
            local tlx = `mL' - 8
            local tlv = string(`gv'/100, "%3.2f")
            file write `fh' `"<line x1=`mL' y1=`gy' x2=`plotR' y2=`gy' stroke="#e5e7eb" stroke-width="1"></line>"' _n
            file write `fh' `"<text x=`tlx' y=`tly' font-size="10" fill="#888" text-anchor="end">`tlv'</text>"' _n
        }

        * x-axis ticks + labels (every 5 years)
        local nxgrid = `xrange' / 5
        forvalues g = 0/`nxgrid' {
            local xv = `xmin' + `g' * 5
            local gx = `mL' + (`xv'-`xmin')/`xrange' * `plotw'
            local tly = `plotB' + 16
            file write `fh' `"<text x=`gx' y=`tly' font-size="10" fill="#888" text-anchor="middle">`xv'</text>"' _n
        }
        file write `fh' `"<line x1=`mL' y1=`plotB' x2=`plotR' y2=`plotB' stroke="#9ca3af" stroke-width="1"></line>"' _n

        * one dot per year per category — reusing Table 7's category colours
        local nrows = _N
        foreach spec in "pct_emp #15803d" "pct_stud #1d4ed8" "pct_noemp #c2410c" "pct_ret #6d28d9" {
            tokenize "`spec'"
            local varname `1'
            local col     `2'
            forvalues i = 1/`nrows' {
                local yv = `varname'[`i']
                if `yv' != . {
                    local xv = swv[`i']
                    local cx = `mL' + (`xv'-`xmin')/`xrange' * `plotw'
                    local cy = `plotB' - (`yv'/`ymax') * `ploth'
                    file write `fh' `"<circle cx=`cx' cy=`cy' r="4" fill="`col'"></circle>"' _n
                }
            }
        }
        file write `fh' "</svg>" _n
        file write `fh' `"<div class=chart-legend>"' _n
        file write `fh' `"<span><span class=dot style=background:#15803d></span>Employed</span>"' _n
        file write `fh' `"<span><span class=dot style=background:#1d4ed8></span>Student</span>"' _n
        file write `fh' `"<span><span class=dot style=background:#c2410c></span>Not employed</span>"' _n
        file write `fh' `"<span><span class=dot style=background:#6d28d9></span>Retired</span>"' _n
        file write `fh' "</div>" _n
    restore
}

/* -------- SECTION 8: pl030 / pl031 / pl032 COVERAGE BY YEAR -------- */
// FI adaptation (2026-07-08, tiinasav): shows which EU-SILC activity status
// variable is available each year. Confirmed (no longer an open question):
// pl031 coverage collapses in 2018-2020 (71% / 44% / 21% of n obs) with
// pl032 also at 0% those years — the same gap documented in the original
// PL/HU codebase (see the "AB" comment in 02_create_variables_PL.do).
// GESIS's backward-selected cumulative panel takes each rotation group's
// data from its most recent available release; releases from 2021 onward
// dropped pl031 in favour of pl032 without backcoding pre-2021 years, so
// 2018-2020 rows increasingly sourced from a newer release have neither
// variable populated. PL/HU patched this with a merge against an older,
// non-backward-selected panel that still had pl031 intact; that merge was
// removed for FI on 2026-07-03 pending this confirmation. FIXED
// 2026-07-08: 01B_fix_pl031_gap_FI.do (run after 01, before 02) re-imports
// each gap year's own raw pre-2021 P-file release and backfills pl031
// from there, matched on (year, pid=pb030) — the same key
// eusilcpanel_loop.do itself uses to build MasterP.dta.
file write `fh' `"<h2 id=t8>Table 8: Activity status variable coverage by year (pl030 / pl031 / pl032)<span class=fi-only-badge>FI only — country filter does not apply</span></h2>"' _n
file write `fh' `"<p class=meta><span class="src-badge src-gen">GENERATED — ECONOMIC ACTIVITY STATUS section</span>Source: <code>diag_activity_vars_by_year.dta</code> + <code>diag_lesc4_by_year.dta</code>, both saved by 02_create_variables_FI.do (run that script first). Left half shows coverage of each raw EU-SILC self-defined economic status variable per survey year: pl030 was in use 2004-2008, pl031 2009-2020, and pl032 from 2021 onward — right half shows all three harmonized into a single 4-level <code>les_c4</code> (Employed / Student / Not employed / Retired) used consistently across the whole panel. Cell shading in the left half: green = variable covers 100% of that year's n obs; yellow = partial coverage (0 &lt; n &lt; n obs); plain <span class=miss>0</span> = variable entirely unavailable that year.</p>"' _n
// FI adaptation (2026-07-08, tiinasav): n_obs switched from a full-pooled-file
// (all ages) count to a P-file-matched (adult, 16+) count, since pl030/pl031/
// pl032 and les_c4 are all P-file-derived variables never asked of children —
// this is now the correct, consistent denominator for every % column in this
// table, and matches "Adults (MasterP)" in Section 1. Added the les_c4
// harmonized breakdown (Employed/Student/Not employed/Retired), which is the
// single variable actually used by the model across all years; description
// below explains exactly how 02_create_variables_FI.do recodes pl030 (2005-
// 2008), pl031 (2009-2020) and pl032 (2021-2024) into these four categories.
file write `fh' "<dl>" _n
file write `fh' "<dt><b>Year</b></dt><dd>Survey wave (swv).</dd>" _n
file write `fh' "<dt><b>n obs</b></dt><dd>P-file-matched (adult, 16+) person-year rows that year — matches Adults (MasterP) in Section 1. pl030/pl031/pl032 are all P-file variables never asked of children, so this (not the full R+P pooled row count) is the correct denominator for the pl030/pl031/pl032 % columns. It is NOT the denominator for the Employed/Student/Not employed/Retired % columns — see below. For the newest survey year specifically, n obs will also look low versus raw EU-SILC release counts because the D-file household register lags behind R/P-file publication — see the note under Section 1.</dd>" _n
file write `fh' "<dt><b>pl030 / pl031 / pl032 &mdash; n</b></dt><dd>Number of person-year rows that year with a non-missing, positive value for that specific raw EU-SILC activity-status variable.</dd>" _n
file write `fh' "<dt><b>pl030 / pl031 / pl032 &mdash; %</b></dt><dd>n for that variable divided by n obs, &times;100.</dd>" _n
file write `fh' `"<dt><b>Employed / Student / Not employed / Retired</b></dt><dd>Breakdown of <code>les_c4</code>, the single harmonized activity-status variable 02_create_variables_FI.do builds and uses consistently across all years 2004-2024, recoded as follows: pl030 (2004-2008: codes 1-2&rarr;Employed, 4&rarr;Student, 3/5/6/8/9&rarr;Not employed), pl031 (2009-2020, via <code>recode pl031 (1 2 3 4=1 Employed)(6=2 Student)(5 7 8 10 11=3 Not employed), into(les_c3)</code>), and pl032 (2021-2024: 1&rarr;Employed, 5&rarr;Student, 2/3/4/6/7/8&rarr;Not employed); rb210/rb211 (register variables) fill remaining gaps. Retirement (4th category) is layered on top from pl031==7 | pl030==5 | pl032==3 (or rb210==3/rb211==3 when the pl0xx variable is missing). This collapses PL032's original 8 levels (Employed/Unemployed/Retired/Unable to work/Student/Domestic/Military/Other) into the 4 groups the model actually uses. Captured before the model's age-based retirement-consistency rules (cannot retire before a minimum age, retirement is absorbing, forced retirement above a maximum age) are applied, so this reflects the direct pl0xx-to-les_c4 recoding only. <b>% is of the four categories&apos; own sum that year (everyone with a determined les_c4), not of n obs</b> &mdash; the two only differ when les_c4 is missing for some P-matched people, e.g. the residual 2018-2020 pl031/pl032 gap (see 01B_fix_pl031_gap_FI.do): for 2020, where n obs is 18,376 but only 12,609 people have any pl031/pl032 code at all, Employed/Student/Not employed/Retired percentages are of that 12,609, not of 18,376, so they still sum to (approximately) 100%.</dd>"' _n
file write `fh' "</dl>" _n
// FI adaptation (2026-07-28, tiinasav): %/n toggle, same pattern as Table 7/8.
file write `fh' `"<div class=filter-bar><label>Show:</label>"' _n
file write `fh' `"<label><input type=radio name=t8mode value=pct checked onchange="setT8Mode(this.value)"> %</label>"' _n
file write `fh' `"<label><input type=radio name=t8mode value=n onchange="setT8Mode(this.value)"> n</label>"' _n
file write `fh' "</div>" _n

* Prefer $dir_data global (set by master); then dir_data local (standalone config); then work_path/data
local data_path = cond("${dir_data}" != "", "${dir_data}", ///
                  cond("`dir_data'" != "", "`dir_data'", "`work_path'/data"))
display "Section 8: looking for diag_activity_vars_by_year in: `data_path'"
if fileexists("`data_path'/diag_activity_vars_by_year.dta") == 0 {
    file write `fh' `"<p class=meta style=color:#c0392b>File not found in <code>`data_path'</code> — run 02_create_variables_FI.do first.</p>"' _n
    display "Section 8: file NOT found"
}
else {
    display "Section 8: file found — loading"
    use "`data_path'/diag_activity_vars_by_year.dta", clear

    local have_lesc4 = fileexists("`data_path'/diag_lesc4_by_year.dta")
    if `have_lesc4' {
        rename n_obs n_obs_raw
        merge 1:1 swv using "`data_path'/diag_lesc4_by_year.dta", nogen
        * n_obs should match n_obs_raw exactly (same P-file population, no
        * further row-dropping filters between the two save points); use the
        * les_c4-stage value as authoritative, fall back to the raw-stage one
        * if the les_c4 file happens to be from an older/partial run
        replace n_obs = n_obs_raw if n_obs == .
    }
    else {
        display "Section 8: diag_lesc4_by_year.dta not found — showing raw pl0xx coverage only (re-run 02_create_variables_FI.do to add the recoded columns)"
        gen n_employed = .
        gen n_student = .
        gen n_notemployed = .
        gen n_retired = .
    }

    file write `fh' `"<div id=t8wrap class="scroll t8-mode-pct"><table><thead><tr><th>Year</th><th class=r>n obs</th><th class=r>pl030<br><span style=font-weight:400;font-size:10px>n / %</span></th><th class=r>pl031<br><span style=font-weight:400;font-size:10px>n / %</span></th><th class=r>pl032<br><span style=font-weight:400;font-size:10px>n / %</span></th><th class=r>Employed<br><span style=font-weight:400;font-size:10px>n / %</span></th><th class=r>Student<br><span style=font-weight:400;font-size:10px>n / %</span></th><th class=r>Not employed<br><span style=font-weight:400;font-size:10px>n / %</span></th><th class=r>Retired<br><span style=font-weight:400;font-size:10px>n / %</span></th></tr></thead><tbody>"' _n

    sort swv
    local nrows = _N
    forvalues i = 1/`nrows' {
        local yr_i   = string(swv[`i'])
        local ntot   = n_obs[`i']
        local ntots  = string(`ntot', "%9.0fc")

        foreach vv in pl030 pl031 pl032 {
            local n_`vv' = n_`vv'[`i']
        }
        local n_employed_i     = n_employed[`i']
        local n_student_i      = n_student[`i']
        local n_notemployed_i  = n_notemployed[`i']
        local n_retired_i      = n_retired[`i']

        * FI adaptation (2026-07-09, tiinasav): Employed/Student/Not employed/
        * Retired percentages are of nclass (all four categories summed —
        * i.e. everyone with a determined les_c4 that year), not of n obs.
        * n obs includes P-matched people whose les_c4 is still missing
        * (e.g. the unrecoverable 2020 pl031/pl032 gap — see this section's
        * description); dividing by n obs would understate every category's
        * share whenever that gap is nonzero, even though the four
        * categories are otherwise exhaustive and mutually exclusive.
        local nclass = .
        if `n_employed_i' != . & `n_student_i' != . & `n_notemployed_i' != . & `n_retired_i' != . {
            local nclass = `n_employed_i' + `n_student_i' + `n_notemployed_i' + `n_retired_i'
        }

        file write `fh' "<tr><td>`yr_i'</td><td class=r>`ntots'</td>" _n
        foreach vv in pl030 pl031 pl032 {
            local nv  = `n_`vv''
            local nvs = string(`nv', "%9.0fc")
            if `ntot' > 0 {
                local pct = string(`nv' / `ntot' * 100, "%4.1f")
            }
            else {
                local pct = "—"
            }
            if `nv' == 0 {
                file write `fh' `"<td class="r miss">0</td>"' _n
            }
            else if `nv' == `ntot' {
                file write `fh' `"<td class=r style=background:#e8f5e9><span class=v-pct>`pct'%</span><span class=v-n>`nvs'</span></td>"' _n
            }
            else {
                file write `fh' `"<td class=r style=background:#fff8e1><span class=v-pct>`pct'%</span><span class=v-n>`nvs'</span></td>"' _n
            }
        }
        foreach vv in employed student notemployed retired {
            local nv = `n_`vv'_i'
            if `nv' == . {
                file write `fh' `"<td class="r miss">—</td>"' _n
            }
            else {
                local nvs = string(`nv', "%9.0fc")
                if `nclass' != . & `nclass' > 0 {
                    local pct = string(`nv' / `nclass' * 100, "%4.1f")
                }
                else {
                    local pct = "—"
                }
                file write `fh' `"<td class=r><span class=v-pct>`pct'%</span><span class=v-n>`nvs'</span></td>"' _n
            }
        }
        file write `fh' "</tr>" _n
    }
    file write `fh' "</tbody></table></div>" _n
}

/* -------- SECTION 9: ACTIVITY LEVEL BY HAVING POSITIVE LABOUR INCOME -------- */
// FI adaptation (2026-07-01, tiinasav): table produced from diagnostic file
// saved by 02_create_variables_FI.do before zeroing out earnings for non-employed.
// Shows how many non-employed persons had positive yplgrs_annual per year
// and les_c4 category, before the consistency fix was applied.
// FI adaptation (2026-07-10, tiinasav): added an Employed (1) column as a
// reference baseline (per user request, for comparison against Table 7/7's
// figures).
// FI adaptation (2026-07-10, tiinasav): retitled from "Non-employed with
// positive labour income" - table now frames as activity level x income
// generally (Total now sums all four categories, not just the anomaly), and
// the description spells out the source EU-SILC variables + why FI's rate
// (~59% not-employed, per user's own check) is so much higher than a simple
// "income year mismatch" would suggest: checked 02_create_variables_PL.do -
// it never actually computes this diagnostic for the raw yplgrs_annual
// variable at all (only asserts consistency for the LATER, hours-based
// reconstructed yplgrs, a different variable) - so there is no matching
// published Polish figure for this exact metric to compare against. The
// more likely driver: Eurostat classifies Finland as an EU-SILC "register"
// country (income comes from independent administrative/tax registers) vs
// Poland as a "survey" country (income is self-reported in the SAME
// interview as activity status) - see sources in the chat reply for this
// finding.
file write `fh' `"<h2 id=t9>Table 9: Activity level by having positive labour income (<code>yplgrs_annual</code>)<span class=fi-only-badge>FI only — country filter does not apply</span></h2>"' _n
file write `fh' `"<p class=meta><span class="src-badge src-gen">GENERATED — REAL HOURLY WAGES section</span>Source: <code>diag_nonemplwage_by_year.dta</code> saved by 02_create_variables_FI.do (run that script first). For each year and <code>les_c4</code> activity category, % with positive raw <code>yplgrs_annual</code> = <code>PY010G</code> (Employee cash or near-cash income) + <code>PY050G</code> (Cash benefits or losses from self-employment), both real-terms, EU-SILC's income reference year (t&minus;1) — before any model-consistency zeroing (that happens later, on a separately reconstructed hours&times;wage variable, not this raw one). Employed (1) is a reference column (not highlighted). Finland is classified by Eurostat as an EU-SILC "register" country for income (from independent administrative/tax registers, unreconciled with the self-reported activity-status question), unlike "survey" countries like Poland where both come from the same interview and so are naturally self-consistent - 02_create_variables_PL.do does not compute this diagnostic for its own raw income variable, so no directly comparable published Polish figure exists for this exact metric. PL's own script hard-<code>assert</code>s that non-employed (<code>les_c4 != 1</code>) must have zero labour income; FI does not enforce that assert on this raw variable — doing so would abort the whole run on this exact mismatch. Instead FI diagnoses it here and zeroes only the separately reconstructed hours&times;wage variable used downstream (see CHANGES_TO_CODE.md, retirement/activity-status chat discussion).</p>"' _n
// FI adaptation (2026-07-10, tiinasav): %/n toggle, same pattern as Table 7.
file write `fh' `"<div class=filter-bar><label>Show:</label>"' _n
file write `fh' `"<label><input type=radio name=t9mode value=pct checked onchange="setT9Mode(this.value)"> %</label>"' _n
file write `fh' `"<label><input type=radio name=t9mode value=n onchange="setT9Mode(this.value)"> n</label>"' _n
file write `fh' "</div>" _n

* Prefer $dir_data global (set by master); then dir_data local (standalone config); then work_path/data
// FI adaptation (2026-07-06, tiinasav): three-level fallback so standalone runs work without master globals
local data_path = cond("${dir_data}" != "", "${dir_data}", ///
                  cond("`dir_data'" != "", "`dir_data'", "`work_path'/data"))
display "Section 9: looking for diag_nonemplwage_by_year in: `data_path'"
if fileexists("`data_path'/diag_nonemplwage_by_year.dta") == 0 {
    file write `fh' `"<p class=meta style=color:#c0392b>File not found in <code>`data_path'</code> — run 02_create_variables_FI.do first.</p>"' _n
    display "Section 9: file NOT found"
}
else {
    display "Section 9: file found — loading"
    use "`data_path'/diag_nonemplwage_by_year.dta", clear

    * FI adaptation (2026-07-10, tiinasav): FIXED a real header/data column
    * misalignment bug. Headers used to come from levelsof on a STRING label
    * (sorted alphabetically), while the data loop below wrote columns in a
    * hardcoded NUMERIC order (2 3 4) - two independent orderings that only
    * coincidentally match if the label text happens to sort the same as the
    * les_c4 codes, which it never did (e.g. "Not employed (3)" < "Retired
    * (4)" < "Student (2)" alphabetically, but the data was written
    * Student/Not employed/Retired) - so every header was showing another
    * category's numbers. Fixed by driving BOTH header and data from the
    * same fixed `lc4order' list, with labels from a lookup instead of
    * sorted text. Also added Employed (1), previously excluded entirely
    * (see the "keep if les_c4 > 0" comment above where this file is saved).
    local lc4order "1 2 3 4"
    local lbl1 "Employed (1)"
    local lbl2 "Student (2)"
    local lbl3 "Not employed (3)"
    local lbl4 "Retired (4)"

    * Reshape wide: rows = year, columns = les_c4 category
    reshape wide n_has_wage n_nonemp, i(swv) j(les_c4)

    file write `fh' `"<div id=t9wrap class="scroll t9-mode-pct"><table><thead><tr><th>Year</th>"' _n
    foreach lc4 of local lc4order {
        file write `fh' `"<th class=r>`lbl`lc4''<br><span style=font-weight:400;font-size:10px>n / total</span></th>"' _n
    }
    file write `fh' `"<th class=r>Total<br><span style=font-weight:400;font-size:10px>(all observations)</span></th>"' _n
    file write `fh' "</tr></thead><tbody>" _n

    local nrows = _N
    forvalues i = 1/`nrows' {
        local yr_i = string(swv[`i'])
        file write `fh' "<tr><td>`yr_i'</td>" _n
        local row_total = 0
        foreach lc4 of local lc4order {
            cap local nw = n_has_wage`lc4'[`i']
            cap local nn = n_nonemp`lc4'[`i']
            if _rc != 0 | "`nw'" == "." | "`nn'" == "." {
                file write `fh' `"<td class="r miss">—</td>"' _n
            }
            else {
                local pct = string(`nw'/`nn'*100, "%4.1f")
                local nws = string(`nw', "%6.0fc")
                local nns = string(`nn', "%6.0fc")
                * FI adaptation (2026-07-10, tiinasav): Employed (1) is shown
                * for reference/comparison only - having wage income while
                * Employed is expected, not an anomaly, so it is never
                * highlighted - but IS counted into row_total, which now
                * means "total with positive income across all observations"
                * (matching the table's retitled, no-longer-non-employed-only
                * framing) rather than only the non-employed anomaly. %/n
                * toggle uses the same v-pct/v-n span pattern as Table 7.
                local row_total = `row_total' + `nw'
                if `lc4' == 1 {
                    file write `fh' `"<td class=r><span class=v-pct>`pct'%</span><span class=v-n>`nws' / `nns'</span></td>"' _n
                }
                else {
                    if `nw' == 0 {
                        file write `fh' `"<td class=r><span class=v-pct>`pct'%</span><span class=v-n>0 / `nns'</span></td>"' _n
                    }
                    else {
                        file write `fh' `"<td class=r style=background:#fff8e1><span class=v-pct>`pct'%</span><span class=v-n>`nws' / `nns'</span></td>"' _n
                    }
                }
            }
        }
        local rts = string(`row_total', "%6.0fc")
        if `row_total' == 0 {
            file write `fh' "<td class=r>0</td></tr>" _n
        }
        else {
            file write `fh' `"<td class=r style=font-weight:600>`rts'</td></tr>"' _n
        }
    }
    file write `fh' "</tbody></table></div>" _n
}

/* -------- les_c4 categories with positive labour income (accompanies Table 9) -------- */
// FI adaptation (2026-07-10, tiinasav): same chart pattern as Figure 1 (inline
// SVG, no external JS/chart library), applied to Table 9's data instead -
// visualizes the share with positive yplgrs_annual per les_c4 category and
// year, so the non-employed-with-wage anomaly's trend over time is visible
// at a glance rather than only readable cell-by-cell in Table 9. Employed's
// line sits near 100% throughout (expected - shown for reference, same as
// Table 9's own Employed column); the other three lines are the anomaly.
if fileexists("`data_path'/diag_nonemplwage_by_year.dta") == 0 {
    file write `fh' `"<p class=meta style=color:#c0392b>diag_nonemplwage_by_year.dta not found in <code>`data_path'</code> — run 02_create_variables_FI.do first (needed for this chart).</p>"' _n
    display "Figure 2 chart: diag_nonemplwage_by_year.dta NOT found"
}
else {
    preserve
        use "`data_path'/diag_nonemplwage_by_year.dta", clear
        reshape wide n_has_wage n_nonemp, i(swv) j(les_c4)
        cap gen pct_emp   = n_has_wage1 / n_nonemp1 * 100
        cap gen pct_stud  = n_has_wage2 / n_nonemp2 * 100
        cap gen pct_noemp = n_has_wage3 / n_nonemp3 * 100
        cap gen pct_ret   = n_has_wage4 / n_nonemp4 * 100
        cap confirm variable pct_emp
        if _rc != 0 {
            file write `fh' `"<p class=meta style=color:#c0392b>diag_nonemplwage_by_year.dta is missing the Employed (les_c4==1) rows needed for this chart - it was saved by an OLDER run of 02_create_variables_FI.do (before Employed was added, 2026-07-10). Re-run 02_create_variables_FI.do to regenerate it.</p>"' _n
            display "Figure 2 chart: diag_nonemplwage_by_year.dta is STALE (missing Employed rows)"
        }
        else {
            sort swv

            qui sum swv
            local xmin = floor(r(min)/5)*5
            local xmax = ceil(r(max)/5)*5
            local xrange = `xmax' - `xmin'

            local ymax = 10
            foreach v in pct_emp pct_stud pct_noemp pct_ret {
                qui sum `v'
                if r(max) > `ymax' {
                    local ymax = r(max)
                }
            }
            local ymax = ceil(`ymax'/10)*10

            * SVG plot geometry (pixels) - identical layout to Figure 1
            local svgw = 700
            local svgh = 400
            local mL = 55
            local mR = 20
            local mT = 15
            local mB = 35
            local plotw = `svgw' - `mL' - `mR'
            local ploth = `svgh' - `mT' - `mB'
            local plotR = `mL' + `plotw'
            local plotB = `mT' + `ploth'

            file write `fh' `"<h2 id=fig2>Figure 2: les_c4 categories with positive labour income over time<span class=fi-only-badge>FI only — country filter does not apply</span></h2>"' _n
            file write `fh' `"<p class=meta><span class="src-badge src-gen">GENERATED — REAL HOURLY WAGES section</span>Source: <code>diag_nonemplwage_by_year.dta</code> (saved by 02_create_variables_FI.do). % is of that year's les_c4 category total who have positive <code>yplgrs_annual</code> (py010g&nbsp;+&nbsp;py050g, real) - the same figures as Table 9, plotted over time. Employed sits near 100% throughout (expected, shown for reference); Student/Not employed/Retired are the EU-SILC income-year-mismatch anomaly Table 9 documents. Colours match the les_c4 category colours used in Tables 7 and 8, and Figure 1.</p>"' _n
            file write `fh' `"<svg width=`svgw' height=`svgh' viewBox="0 0 `svgw' `svgh'" style="max-width:100%;height:auto">"' _n

            * y-axis gridlines + tick labels (every 10 percentage points)
            local nygrid = `ymax' / 10
            forvalues g = 0/`nygrid' {
                local gv  = `g' * 10
                local gy  = `plotB' - (`gv'/`ymax')*`ploth'
                local tly = `gy' + 4
                local tlx = `mL' - 8
                local tlv = string(`gv'/100, "%3.2f")
                file write `fh' `"<line x1=`mL' y1=`gy' x2=`plotR' y2=`gy' stroke="#e5e7eb" stroke-width="1"></line>"' _n
                file write `fh' `"<text x=`tlx' y=`tly' font-size="10" fill="#888" text-anchor="end">`tlv'</text>"' _n
            }

            * x-axis ticks + labels (every 5 years)
            local nxgrid = `xrange' / 5
            forvalues g = 0/`nxgrid' {
                local xv = `xmin' + `g' * 5
                local gx = `mL' + (`xv'-`xmin')/`xrange' * `plotw'
                local tly = `plotB' + 16
                file write `fh' `"<text x=`gx' y=`tly' font-size="10" fill="#888" text-anchor="middle">`xv'</text>"' _n
            }
            file write `fh' `"<line x1=`mL' y1=`plotB' x2=`plotR' y2=`plotB' stroke="#9ca3af" stroke-width="1"></line>"' _n

            * one dot per year per category - reusing Table 7/8's category colours
            local nrows = _N
            foreach spec in "pct_emp #15803d" "pct_stud #1d4ed8" "pct_noemp #c2410c" "pct_ret #6d28d9" {
                tokenize "`spec'"
                local varname `1'
                local col     `2'
                forvalues i = 1/`nrows' {
                    local yv = `varname'[`i']
                    if `yv' != . {
                        local xv = swv[`i']
                        local cx = `mL' + (`xv'-`xmin')/`xrange' * `plotw'
                        local cy = `plotB' - (`yv'/`ymax') * `ploth'
                        file write `fh' `"<circle cx=`cx' cy=`cy' r="4" fill="`col'"></circle>"' _n
                    }
                }
            }
            file write `fh' "</svg>" _n
            file write `fh' `"<div class=chart-legend>"' _n
            file write `fh' `"<span><span class=dot style=background:#15803d></span>Employed</span>"' _n
            file write `fh' `"<span><span class=dot style=background:#1d4ed8></span>Student</span>"' _n
            file write `fh' `"<span><span class=dot style=background:#c2410c></span>Not employed</span>"' _n
            file write `fh' `"<span><span class=dot style=background:#6d28d9></span>Retired</span>"' _n
            file write `fh' "</div>" _n
        }
    restore
}

/* -------- SECTION 10: WEIGHTS BY YEAR -------- */
// FI adaptation (2026-07-08, tiinasav): consolidates three weight-rescaling
// diagnostics that used to be pasted-console-output comments in
// 02_create_variables_FI.do (rb060 before rescale, dimxwt after rescale,
// dimlwt after rescale). dhhwt is not shown separately: summed by year it is
// mathematically identical to dimxwt (household-level average replicated to
// each member, so summing back over persons returns the same household
// total) — see the comment at its former location in 02_create_variables_FI.do.
file write `fh' `"<h2 id=t10>Table 10: Individual weights by year (RB060 rescaling)<span class=fi-only-badge>FI only — country filter does not apply</span></h2>"' _n
file write `fh' `"<p class=meta><span class="src-badge src-gen">GENERATED — WEIGHTS section</span>Source: <code>diag_weights_by_year.dta</code> + <code>diag_weights_longitudinal_by_year.dta</code>, both saved by 02_create_variables_FI.do (run that script first). Three DIFFERENT weight variables are compared below, not three views of the same one:</p>"' _n
file write `fh' `"<ul class=meta>"' _n
file write `fh' `"<li><b>RB060</b> - the raw EU-SILC "individual base weight", as delivered by Eurostat/Statistics Finland for each single rotation group (survey replication). It corrects for the sample design and non-response WITHIN that rotation group, but the different rotation groups pooled into this cumulative panel are not yet on a common scale.</li>"' _n
file write `fh' `"<li><b>dimxwt</b> - RB060 RESCALED (multiplied by a factor that makes each rotation group contribute its correct share once several groups are pooled into one cumulative sample - see the code comment above <code>gen dimxwt</code> in 02_create_variables_FI.do for the exact steps). <b style="background:#ecfdf5;padding:0 3px">This is the weight actually used</b>: <code>dwt = dimxwt</code> is set directly (no further changes), and <code>dwt</code> is the weight variable used throughout the rest of the model.</li>"' _n
file write `fh' `"<li><b>dimlwt</b> - a DIFFERENT raw EU-SILC weight, RB062 (the "2-year longitudinal weight", designed for tracking the same people across waves), rescaled the same way as RB060 above. This was computed and compared as a candidate ALTERNATIVE to dimxwt for the model's weighting - the code's own conclusion was "did not work", so <b>dimlwt is not used anywhere</b>; it is shown here only for the comparison that led to that decision.</li>"' _n
file write `fh' "</ul>" _n

local data_path = cond("${dir_data}" != "", "${dir_data}", ///
                  cond("`dir_data'" != "", "`dir_data'", "`work_path'/data"))
display "Section 10: looking for diag_weights_by_year in: `data_path'"
if fileexists("`data_path'/diag_weights_by_year.dta") == 0 {
    file write `fh' `"<p class=meta style=color:#c0392b>File not found in <code>`data_path'</code> — run 02_create_variables_FI.do first.</p>"' _n
    display "Section 10: file NOT found"
}
else {
    display "Section 10: file found — loading"
    use "`data_path'/diag_weights_by_year.dta", clear

    local have_lwt = fileexists("`data_path'/diag_weights_longitudinal_by_year.dta")
    if `have_lwt' {
        merge 1:1 stm using "`data_path'/diag_weights_longitudinal_by_year.dta", nogen
    }
    else {
        display "Section 10: diag_weights_longitudinal_by_year.dta not found — showing rb060/dimxwt only"
        gen dimlwt_total = .
    }

    sort stm
    file write `fh' `"<div class=scroll><table><thead><tr><th>Year</th><th class=r>RB060 total<br><span style=font-weight:400;font-size:10px>raw base weight, before rescale</span></th><th class="r" style="background:#ecfdf5;color:#15803d">dimxwt total = dwt<br><span style=font-weight:400;font-size:10px>RB060 rescaled - USED BY THE MODEL</span></th><th class=r>dimlwt total<br><span style=font-weight:400;font-size:10px>RB062 rescaled - evaluated, NOT used</span></th></tr></thead><tbody>"' _n
    local nrows = _N
    forvalues i = 1/`nrows' {
        local yr_i = string(stm[`i'])
        local rb   = string(rb060_total_before_rescale[`i'], "%12.0fc")
        local dx   = string(dimxwt_total_after_rescale[`i'], "%12.0fc")
        local dl   = dimlwt_total[`i']
        file write `fh' "<tr><td>`yr_i'</td><td class=r>`rb'</td><td class=r style=background:#ecfdf5>`dx'</td>" _n
        if `dl' == . {
            file write `fh' `"<td class="r miss">—</td></tr>"' _n
        }
        else {
            local dls = string(`dl', "%12.0fc")
            file write `fh' `"<td class=r>`dls'</td></tr>"' _n
        }
    }
    file write `fh' "</tbody></table></div>" _n
    file write `fh' `"<p class=meta>Reminder: <b>dimxwt (= dwt)</b>, highlighted above, is the only one of these three actually used downstream. Using the rescaled longitudinal weight (dimlwt) did not work in practice, per the code's own note - the model uses the rescaled base weight (dwt = dimxwt) instead. See 02_create_variables_FI.do, "WEIGHTS" section.</p>"' _n
}

/* -------- SECTION 11: SELF-ASSESSED HEALTH (PH010) BY YEAR -------- */
// FI adaptation (2026-07-08, tiinasav): replaces a pasted-console-output
// comment (fre ph010) in 02_create_variables_FI.do with a proper by-year
// diagnostic, showing whether missingness/category shares shift across
// years — useful context for the ordered-probit imputation of dhe.
file write `fh' `"<h2 id=t11>Table 11: Self-assessed health (ph010) coverage and distribution by year<span class=fi-only-badge>FI only — country filter does not apply</span></h2>"' _n
file write `fh' `"<p class=meta><span class="src-badge src-gen">GENERATED — HEALTH STATUS section</span>Source: <code>diag_ph010_by_year.dta</code>, saved by 02_create_variables_FI.do (run that script first). ph010 is EU-SILC's raw general-health question (1=Very good ... 5=Very bad); 02_create_variables_FI.do reverse-codes it into <code>dhe</code> (5=Excellent) and stochastically imputes missing values with an ordered probit model. n obs = P-file-matched (adult, 16+) rows that year.</p>"' _n

local data_path = cond("${dir_data}" != "", "${dir_data}", ///
                  cond("`dir_data'" != "", "`dir_data'", "`work_path'/data"))
display "Section 11: looking for diag_ph010_by_year in: `data_path'"
if fileexists("`data_path'/diag_ph010_by_year.dta") == 0 {
    file write `fh' `"<p class=meta style=color:#c0392b>File not found in <code>`data_path'</code> — run 02_create_variables_FI.do first.</p>"' _n
    display "Section 11: file NOT found"
}
else {
    display "Section 11: file found — loading"
    use "`data_path'/diag_ph010_by_year.dta", clear
    sort swv
    file write `fh' `"<div class=scroll><table><thead><tr><th>Year</th><th class=r>n obs</th><th class=r>Very good<br><span style=font-weight:400;font-size:10px>n / %</span></th><th class=r>Good<br><span style=font-weight:400;font-size:10px>n / %</span></th><th class=r>Fair<br><span style=font-weight:400;font-size:10px>n / %</span></th><th class=r>Bad<br><span style=font-weight:400;font-size:10px>n / %</span></th><th class=r>Very bad<br><span style=font-weight:400;font-size:10px>n / %</span></th><th class=r>Missing<br><span style=font-weight:400;font-size:10px>n / %</span></th></tr></thead><tbody>"' _n
    local nrows = _N
    forvalues i = 1/`nrows' {
        local yr_i  = string(swv[`i'])
        local ntot  = n_obs[`i']
        local ntots = string(`ntot', "%9.0fc")
        file write `fh' "<tr><td>`yr_i'</td><td class=r>`ntots'</td>" _n
        foreach vv in vgood good fair bad vbad miss {
            local nv  = n_`vv'[`i']
            local nvs = string(`nv', "%9.0fc")
            if `ntot' > 0 {
                local pct = string(`nv' / `ntot' * 100, "%4.1f")
            }
            else {
                local pct = "—"
            }
            file write `fh' `"<td class=r>`nvs' / `pct'%</td>"' _n
        }
        file write `fh' "</tr>" _n
    }
    file write `fh' "</tbody></table></div>" _n
}

/* -------- SECTION 12: AGE OF WOMEN WITH A NEW-BORN CHILD -------- */
// FI adaptation (2026-07-08, tiinasav): replaces a pasted-console-output
// comment (tab dag if dchpd==1 & dgn==0) in 02_create_variables_FI.do that
// motivated the flag_old_mother check just below it in that script.
file write `fh' `"<h2 id=t12>Table 12: Age distribution of women with a new-born child<span class=fi-only-badge>FI only — country filter does not apply</span></h2>"' _n
file write `fh' `"<p class=meta><span class="src-badge src-gen">GENERATED — NUMBER OF NEW BORN CHILDREN section</span>Source: <code>diag_fertility_age.dta</code>, saved by 02_create_variables_FI.do (run that script first). Counts women (dgn==0) with dchpd==1 (new-born child that year) by age (dag), pooled across all years. Motivates the <code>age_have_child_max</code> global (currently ${age_have_child_max}): ages above that cutoff (&#9888;) are flagged as <code>flag_old_mother</code> and dchpd is set to missing (-9) for them.</p>"' _n

local data_path = cond("${dir_data}" != "", "${dir_data}", ///
                  cond("`dir_data'" != "", "`dir_data'", "`work_path'/data"))
display "Section 12: looking for diag_fertility_age in: `data_path'"
if fileexists("`data_path'/diag_fertility_age.dta") == 0 {
    file write `fh' `"<p class=meta style=color:#c0392b>File not found in <code>`data_path'</code> — run 02_create_variables_FI.do first.</p>"' _n
    display "Section 12: file NOT found"
}
else {
    display "Section 12: file found — loading"
    use "`data_path'/diag_fertility_age.dta", clear
    sort dag
    egen n_total = total(n_births)
    file write `fh' `"<div class=scroll><table><thead><tr><th>Age</th><th class=r>n births</th><th class=r>%</th></tr></thead><tbody>"' _n
    local nrows = _N
    forvalues i = 1/`nrows' {
        local age_n = dag[`i']
        local age_i = string(`age_n')
        local n_i   = n_births[`i']
        local ns_i  = string(`n_i', "%6.0fc")
        local tot   = n_total[`i']
        local pct   = string(`n_i' / `tot' * 100, "%4.1f")
        if `age_n' > ${age_have_child_max} {
            file write `fh' `"<tr style=background:#fff3e0><td>`age_i' &#9888;</td><td class=r>`ns_i'</td><td class=r>`pct'%</td></tr>"' _n
        }
        else {
            file write `fh' "<tr><td>`age_i'</td><td class=r>`ns_i'</td><td class=r>`pct'%</td></tr>" _n
        }
    }
    file write `fh' "</tbody></table></div>" _n
}

/* -------- SECTION 13: FAMILY RELATIONS BY YEAR -------- */
// FI adaptation (2026-07-20, tiinasav): table produced from diagnostic file
// saved by 02_create_variables_FI.do, built from the already-computed
// dcpst (partnership status) and widow variables - no separate re-derivation.
file write `fh' `"<h2 id=t13>Table 13: Family relations by year (partnership and widow status)<span class=fi-only-badge>FI only — country filter does not apply</span></h2>"' _n
file write `fh' `"<p class=meta><span class="src-badge src-gen">GENERATED — PARTNERSHIP STATUS / WIDOW STATUS sections</span>Source: <code>diag_family_by_year.dta</code> saved by 02_create_variables_FI.do (run that script first). Partnered / single from <code>dcpst</code> (derived from <code>idpartner</code>); widowed from <code>widow</code> (pb190 == 4), set to 0 for those currently partnered. Percentages are of all persons (n persons) in that year. Interview timing columns show <code>intdatm_dv</code> (quarter-end month proxy from pb100: Mar/Jun/Sep/Dec) - dcpst/widow are point-in-time statuses assessed at that interview date, not for the whole year.</p>"' _n

local data_path = cond("${dir_data}" != "", "${dir_data}", ///
                  cond("`dir_data'" != "", "`dir_data'", "`work_path'/data"))
display "Section 13: looking for diag_family_by_year in: `data_path'"
if fileexists("`data_path'/diag_family_by_year.dta") == 0 {
    file write `fh' `"<p class=meta style=color:#c0392b>File not found in <code>`data_path'</code> — run 02_create_variables_FI.do first.</p>"' _n
    display "Section 13: file NOT found"
}
else {
    display "Section 13: file found — loading"
    use "`data_path'/diag_family_by_year.dta", clear
    sort swv

    file write `fh' `"<div class=scroll><table><thead><tr><th>Year</th><th class=r>n persons</th><th class=r>Partnered<br><span style=font-weight:400;font-size:10px>n / %</span></th><th class=r>Single<br><span style=font-weight:400;font-size:10px>n / %</span></th><th class=r>Widowed<br><span style=font-weight:400;font-size:10px>n / %</span></th><th class=r>Avg interview<br><span style=font-weight:400;font-size:10px>month</span></th><th class=r>Mar<br><span style=font-weight:400;font-size:10px>n / %</span></th><th class=r>Jun<br><span style=font-weight:400;font-size:10px>n / %</span></th><th class=r>Sep<br><span style=font-weight:400;font-size:10px>n / %</span></th><th class=r>Dec<br><span style=font-weight:400;font-size:10px>n / %</span></th></tr></thead><tbody>"' _n

    local nrows = _N
    forvalues i = 1/`nrows' {
        local yr_i  = string(swv[`i'])
        local ntot  = n_persons[`i']
        local ntots = string(`ntot', "%9.0fc")

        file write `fh' "<tr><td>`yr_i'</td><td class=r>`ntots'</td>" _n
        foreach vv in partnered single widow {
            local nv  = n_`vv'[`i']
            local pv  = share_`vv'[`i']
            local nvs = string(`nv', "%9.0fc")
            local pcts = string(`pv', "%4.1f")
            if `nv' == 0 {
                file write `fh' `"<td class="r miss">0</td>"' _n
            }
            else {
                file write `fh' `"<td class=r>`nvs' / `pcts'%</td>"' _n
            }
        }

        local avgm  = avg_int_month[`i']
        local avgms = string(`avgm', "%4.1f")
        file write `fh' "<td class=r>`avgms'</td>" _n
        foreach vv in intm3 intm6 intm9 intm12 {
            local nv  = n_`vv'[`i']
            local pv  = share_`vv'[`i']
            local nvs = string(`nv', "%9.0fc")
            local pcts = string(`pv', "%4.1f")
            if `nv' == 0 {
                file write `fh' `"<td class="r miss">0</td>"' _n
            }
            else {
                file write `fh' `"<td class=r>`nvs' / `pcts'%</td>"' _n
            }
        }
        file write `fh' "</tr>" _n
    }
    file write `fh' "</tbody></table></div>" _n
}

/* -------- TABLE 13: AGE (DAG) THROUGH THE PIPELINE: RAW, AFTER CAP, AFTER RE-IMPUTATION -------- */
// FI adaptation (2026-07-27, tiinasav): one combined table (instead of three
// stacked <h3> subsections) with the three pipeline stages as column
// groups, one row per year - easier to scan across a single year than
// scrolling between three separate tables. Sex (F/M) split from the
// original raw-stage table was dropped in this merge (pooled instead), to
// keep one row per year rather than one row per year x sex; the age-band
// bar chart (previously duplicated for stages 2 and 3) is kept only for the
// final, post-imputation state, per request - stage 2's distribution is
// still checkable via its Mean/Min/Max columns in the combined table.
local age_cap_m1 = `age_max_topcode' - 1

file write `fh' `"<h2 id=t14>Table 14: Age (dag) through the pipeline: raw, after cap, after re-imputation<span class=fi-only-badge>FI only — country filter does not apply</span></h2>"' _n
// FI adaptation (2026-07-28, tiinasav): compact colour-badge legend before
// the prose - one badge per pipeline stage, coloured to match this table's
// own column groups below, short plain-language label with its underlying
// source file in parentheses.
file write `fh' `"<p><span class=stage-badge style="background:#ecfdf5;color:#15803d">Raw</span> (<code>diag_age_topcoding_raw_by_year.dta</code>)&nbsp;&nbsp;<span class=stage-badge style="background:#fff7ed;color:#c2410c">Capped</span> (<code>diag_age_groups_by_year.dta</code>)&nbsp;&nbsp;<span class=stage-badge style="background:#f5f3ff;color:#6d28d9">Imputed</span> (<code>diag_age_groups_final_by_year.dta</code>)</p>"' _n
file write `fh' `"<p class=meta><span class="src-badge src-gen">GENERATED — AGE section (Raw/Capped), PARTNER'S AGE section (Imputed)</span></p>"' _n
file write `fh' `"<p class=meta>Age (<code>dag</code>) tracked at three stages of 02_create_variables_FI.do, one row per year, columns grouped by stage. <b>Age variable:</b> <code>dag</code> is preferentially set from the original EU-SILC variable <code>rx010</code> (age at date of personal interview) where non-missing; otherwise it falls back to the derived value <code>stm &minus; rb080</code> (<code>stm</code> = interview year, itself the original EU-SILC variable <code>pb110</code> with <code>pb110_max</code>/<code>hb060</code> as fallbacks; <code>rb080</code> = original EU-SILC year-of-birth variable). Cap (<code>`age_max_topcode'</code>) is configurable per country via the <code>age_max_topcode</code> global in 00A_master_conditions_FI.do - PL's original hardcodes 78, FI is 80. <b>Raw</b> = before this pipeline's own cap (<code>diag_age_topcoding_raw_by_year.dta</code>) - "raw" means before <i>our</i> processing, not necessarily the true uncensored age: Max sits at 80-81 in every single year of the panel, never higher, which is itself evidence that EU-SILC/Eurostat already top-codes age at source, before we ever see the data. If N age&gt;`age_max_topcode' is non-zero in any year (it is, at 81), the pipeline's own cap still does real work: it collapses both 80s and 81s onto one exact value, which the later exact-match checks (<code>dag == `age_max_topcode'</code>) depend on to catch everyone consistently. <b>Capped</b> = after the panel-consistency fix and the `age_max_topcode' cap, before re-imputation (<code>diag_age_groups_by_year.dta</code>) - its Max should sit exactly at `age_max_topcode'. <b>Imputed</b> = after re-imputation of top-coded ages, the partner age-gap adjustments, and the final 100-age cap (<code>diag_age_groups_final_by_year.dta</code>) - the <code>dag</code> value actually used downstream; its Max should spread up towards 100. This stage mixes two different resolution paths - see the table below. Pooled across sex (not split by dgn).</p>"' _n
file write `fh' `"<p class=meta style=color:#b45309><b>Open question (flagged 2026-07-27, not yet resolved):</b> the Raw-stage N age&ge;`age_max_topcode' share is fairly stable at ~1.3-2.9% from 2004-2020, then jumps to 5.1% (2021), 5.0% (2022), 6.0% (2023), 7.5% (2024); N age&gt;`age_max_topcode' shows the same pattern, from single digits per year (2018-2020) to 231/170/179/556 (2021-2024). This coincides with EU-SILC's EU-wide methodological redesign from the 2021 collection year onward, under the Integrated European Social Statistics (IESS) Framework Regulation (EU 2019/1700) - and Finland's EU-SILC demographic variables (including age) are, per Eurostat, sourced largely from population-register data. A plausible but <b>unconfirmed</b> explanation: FI's age/date-of-birth construction may have become more register-based (exact register age) rather than interview-based around 2021, dissolving what was previously an apparent interview-response ceiling near 80 and producing more genuine 81+ records. Finland's true 80+ population share rose only gradually over 2021-2024 (Eurostat: on the order of +0.1 percentage point/year), far too little to explain a jump of this size by genuine demographic change alone - a data/methodology artifact is much more likely than a real shift in the underlying population. Confirming this would require Statistics Finland's EU-SILC quality report for reference year 2021 (looking for a documented change in age/date-of-birth sourcing) and Eurostat's Finland-specific EU-SILC 2021 SIMS quality report - neither was accessible to automated search when this was flagged, so treat this note as a lead for manual follow-up, not a settled finding.</p>"' _n

local data_path = cond("${dir_data}" != "", "${dir_data}", ///
                  cond("`dir_data'" != "", "`dir_data'", "`work_path'/data"))
display "Section 14: looking for the three age diag files in: `data_path'"

local raw_ok = fileexists("`data_path'/diag_age_topcoding_raw_by_year.dta")
local cap_ok = fileexists("`data_path'/diag_age_groups_by_year.dta")
local imp_ok = fileexists("`data_path'/diag_age_groups_final_by_year.dta")

if `raw_ok' == 0 | `cap_ok' == 0 | `imp_ok' == 0 {
    local missing_list ""
    if `raw_ok' == 0 local missing_list "`missing_list' diag_age_topcoding_raw_by_year.dta"
    if `cap_ok' == 0 local missing_list "`missing_list' diag_age_groups_by_year.dta"
    if `imp_ok' == 0 local missing_list "`missing_list' diag_age_groups_final_by_year.dta"
    file write `fh' `"<p class=meta style=color:#c0392b>Missing in <code>`data_path'</code>:<code>`missing_list'</code> — run 02_create_variables_FI.do first.</p>"' _n
    display "Section 14: file(s) NOT found -`missing_list'"
}
else {
    display "Section 14: all three files found — loading and merging"

    use "`data_path'/diag_age_topcoding_raw_by_year.dta", clear
    // FI adaptation (2026-07-28, tiinasav): mean_age_raw/sd_age_raw/
    // min_age_raw are already at swv-level (broadcast across the dgn split
    // rows by 02_create_variables_FI.do - see the FI adaptation note there),
    // so re-collapsing them with (mean) here just recovers that same single
    // value per year, same as (max) would - not a re-pooling across sexes.
    cap confirm variable mean_age_raw
    if _rc == 0 {
        collapse (sum) n_obs n_missing n_eq77 n_ge78 n_gt78 (max) max_age ///
            (mean) mean_age_raw sd_age_raw min_age_raw, by(swv)
    }
    else {
        display "Section 14: diag_age_topcoding_raw_by_year.dta is missing mean_age_raw/sd_age_raw/min_age_raw - saved by an OLDER run of 02_create_variables_FI.do. Re-run it to add Raw's Mean/SD/Min columns."
        collapse (sum) n_obs n_missing n_eq77 n_ge78 n_gt78 (max) max_age, by(swv)
        gen mean_age_raw = .
        gen sd_age_raw   = .
        gen min_age_raw  = .
    }
    tempfile t_raw
    save `t_raw'

    use "`data_path'/diag_age_groups_by_year.dta", clear
    keep swv n_persons n_missing mean_age sd_age min_age max_age
    rename (n_persons n_missing mean_age sd_age min_age max_age) (n_cap n_missing_cap mean_cap sd_cap min_cap max_cap)
    tempfile t_cap
    save `t_cap'

    use "`data_path'/diag_age_groups_final_by_year.dta", clear
    keep swv n_persons n_missing mean_age sd_age min_age max_age
    rename (n_persons n_missing mean_age sd_age min_age max_age) (n_imp n_missing_imp mean_imp sd_imp min_imp max_imp)
    tempfile t_imp
    save `t_imp'

    use `t_raw', clear
    merge 1:1 swv using `t_cap', nogen
    merge 1:1 swv using `t_imp', nogen
    sort swv

    // FI adaptation (2026-07-27, tiinasav): added N missing (%) to the
    // Capped and Imputed column groups too (previously only Raw tracked
    // missing dag), so missingness is directly comparable across all
    // three stages, not just the age-band shares.
    // FI adaptation (2026-07-28, tiinasav): headers unified across the three
    // stages - every group now leads with N missing (%), Mean, SD, Min, Max
    // in that same order (Raw previously had no Mean/SD/Min at all); Raw's
    // own topcoding-specific columns (N age=79/N age>=80/N age>80) are kept,
    // moved after Max instead of being interleaved before it. Column groups
    // colour-coded (green=Raw/observed, orange=Capped/intermediate,
    // purple=Imputed/model-derived) reusing Table 16/18's grp-int/grp-notint/
    // grp-imp classes, same visual convention as Table 7's category groups.
    file write `fh' `"<div class=scroll><table><thead><tr><th rowspan=2>Year</th>"' _n
    file write `fh' `"<th colspan=9 class="grp-int grp-start">Raw (before cap)</th><th colspan=5 class="grp-notint grp-start">Capped</th><th colspan=5 class="grp-imp grp-start">Imputed</th></tr>"' _n
    file write `fh' `"<tr><th class="r grp-int grp-start">N obs</th><th class="r grp-int">N missing (%)</th><th class="r grp-int">Mean</th><th class="r grp-int">SD</th><th class="r grp-int">Min</th><th class="r grp-int">Max</th><th class="r grp-int">N age=`age_cap_m1' (raw)</th><th class="r grp-int">N age&ge;`age_max_topcode' (raw, %)</th><th class="r grp-int">N age&gt;`age_max_topcode' (raw, %)</th>"' _n
    file write `fh' `"<th class="r grp-notint grp-start">N missing (%)</th><th class="r grp-notint">Mean</th><th class="r grp-notint">SD</th><th class="r grp-notint">Min</th><th class="r grp-notint">Max</th>"' _n
    file write `fh' `"<th class="r grp-imp grp-start">N missing (%)</th><th class="r grp-imp">Mean</th><th class="r grp-imp">SD</th><th class="r grp-imp">Min</th><th class="r grp-imp">Max</th></tr></thead><tbody>"' _n

    local nrows = _N
    forvalues i = 1/`nrows' {
        local yr_i  = string(swv[`i'])
        local nobs  = n_obs[`i']
        local nmiss = n_missing[`i']
        local ne77  = n_eq77[`i']
        local nge   = n_ge78[`i']
        local ngt   = n_gt78[`i']
        local valid = `nobs' - `nmiss'

        local nobss  = string(`nobs', "%9.0fc")
        local nmisss = string(`nmiss', "%9.0fc") + " (" + string(`nmiss' / `nobs' * 100, "%4.1f") + "%)"
        local meanraws = string(mean_age_raw[`i'], "%6.2f")
        local sdraws   = string(sd_age_raw[`i'],   "%6.2f")
        local minraws  = string(min_age_raw[`i'],  "%6.2f")
        local maxraws = string(max_age[`i'], "%3.0f")
        local ne77s  = string(`ne77', "%9.0fc")
        local nges   = string(`nge', "%9.0fc") + " (" + string(`nge' / `valid' * 100, "%4.1f") + "%)"
        local ngts   = string(`ngt', "%9.0fc") + " (" + string(`ngt' / `valid' * 100, "%4.1f") + "%)"

        local ncap_tot   = n_cap[`i'] + n_missing_cap[`i']
        local nmisscaps  = string(n_missing_cap[`i'], "%9.0fc") + " (" + string(n_missing_cap[`i'] / `ncap_tot' * 100, "%4.1f") + "%)"
        local meancaps = string(mean_cap[`i'], "%6.2f")
        local sdcaps   = string(sd_cap[`i'],   "%6.2f")
        local mincaps  = string(min_cap[`i'],  "%6.2f")
        local maxcaps  = string(max_cap[`i'],  "%6.2f")

        local nimp_tot   = n_imp[`i'] + n_missing_imp[`i']
        local nmissimps  = string(n_missing_imp[`i'], "%9.0fc") + " (" + string(n_missing_imp[`i'] / `nimp_tot' * 100, "%4.1f") + "%)"
        local meanimps = string(mean_imp[`i'], "%6.2f")
        local sdimps   = string(sd_imp[`i'],   "%6.2f")
        local minimps  = string(min_imp[`i'],  "%6.2f")
        local maximps  = string(max_imp[`i'],  "%6.2f")

        file write `fh' "<tr><td>`yr_i'</td>" _n
        file write `fh' `"<td class="r grp-int grp-start">`nobss'</td><td class="r grp-int">`nmisss'</td><td class="r grp-int">`meanraws'</td><td class="r grp-int">`sdraws'</td><td class="r grp-int">`minraws'</td><td class="r grp-int">`maxraws'</td><td class="r grp-int">`ne77s'</td>"' _n
        if `ngt' > 0 {
            file write `fh' `"<td class="r grp-int">`nges'</td><td class="r grp-int" style=background:#fff8e1>`ngts'</td>"' _n
        }
        else {
            file write `fh' `"<td class="r grp-int">`nges'</td><td class="r grp-int">`ngts'</td>"' _n
        }
        file write `fh' `"<td class="r grp-notint grp-start">`nmisscaps'</td><td class="r grp-notint">`meancaps'</td><td class="r grp-notint">`sdcaps'</td><td class="r grp-notint">`mincaps'</td><td class="r grp-notint">`maxcaps'</td>"' _n
        if n_missing_imp[`i'] > 0 {
            file write `fh' `"<td class="r grp-imp grp-start" style=background:#fff8e1>`nmissimps'</td><td class="r grp-imp">`meanimps'</td><td class="r grp-imp">`sdimps'</td><td class="r grp-imp">`minimps'</td><td class="r grp-imp">`maximps'</td></tr>"' _n
        }
        else {
            file write `fh' `"<td class="r grp-imp grp-start">`nmissimps'</td><td class="r grp-imp">`meanimps'</td><td class="r grp-imp">`sdimps'</td><td class="r grp-imp">`minimps'</td><td class="r grp-imp">`maximps'</td></tr>"' _n
        }
    }
    file write `fh' "</tbody></table></div>" _n
}

// FI adaptation (2026-07-27, tiinasav): the "Imputed" column group above
// folds together two different resolution paths for topcoded ages - break
// them out here so the reader can see how much of the re-imputation is
// deterministic (reconstructed from the person's own panel history, no
// randomness) versus a random draw. Also flags panel_gap: turn_78 cases
// where the previous row is NOT the immediately preceding survey year
// (attrition/rotation gap), where the "+1 per wave" stepping may
// undercount elapsed years since it does not know how many years were
// actually skipped.
file write `fh' "<h3>Resolution of imputed ages: deterministic vs random</h3>" _n
file write `fh' `"<p class=meta>Source: <code>diag_topcode_resolution_by_year.dta</code>. Of the ages resolved at the "Imputed" stage above, <b>N via turn_78</b> is resolved deterministically - the person was observed reaching <code>`age_max_topcode'</code> from <code>`age_max_topcode' - 1</code> in an earlier wave of their own panel history, so every subsequent wave's age is reconstructed as <code>+1 per wave</code> from that point, with no randomness involved. <b>N via random draw</b> (<code>topcoded78</code>) is everyone else still at or above the cap after that reconstruction - these get a fresh age drawn from the log-normal distribution parametrised by <code>age_impute_meanlog_*</code>/<code>age_impute_sdlog_*</code> (StatFin-sourced, see 00A_master_conditions_FI.do). <b>N panel gap</b> flags turn_78 cases where the previous row is not the immediately preceding survey year (<code>swv != swv[_n-1] + 1</code>) - i.e. the person was missing from one or more intervening waves, so the "+1 per wave" step may not equal the true number of years elapsed. Non-zero counts here do not necessarily mean an error - single-wave gaps within a 4-year rotation group are expected in EU-SILC - but a persistently high count would warrant tightening the reconstruction to use actual elapsed years rather than a flat +1.</p>"' _n

local data_path = cond("${dir_data}" != "", "${dir_data}", ///
                  cond("`dir_data'" != "", "`dir_data'", "`work_path'/data"))
display "Section 13b: looking for diag_topcode_resolution_by_year.dta in: `data_path'"

if fileexists("`data_path'/diag_topcode_resolution_by_year.dta") == 0 {
    file write `fh' `"<p class=meta style=color:#c0392b>Missing in <code>`data_path'</code>:<code>diag_topcode_resolution_by_year.dta</code> — run 02_create_variables_FI.do first.</p>"' _n
    display "Section 13b: file NOT found"
}
else {
    display "Section 13b: file found — loading"

    use "`data_path'/diag_topcode_resolution_by_year.dta", clear
    sort swv

    file write `fh' `"<div class=scroll><table><thead><tr><th>Year</th><th class=r>N via turn_78 (deterministic)</th><th class=r>N via random draw</th><th class=r>N panel gap</th></tr></thead><tbody>"' _n

    local nrows = _N
    forvalues i = 1/`nrows' {
        local yr_i   = string(swv[`i'])
        local nt78   = string(n_turn78[`i'],    "%9.0fc")
        local nrand  = string(n_random[`i'],    "%9.0fc")
        local ngap   = n_panel_gap[`i']
        local ngaps  = string(`ngap', "%9.0fc")

        file write `fh' "<tr><td>`yr_i'</td>" _n
        file write `fh' `"<td class=r>`nt78'</td><td class=r>`nrand'</td>"' _n
        if `ngap' > 0 {
            file write `fh' `"<td class=r style=background:#fff8e1>`ngaps'</td></tr>"' _n
        }
        else {
            file write `fh' `"<td class=r>`ngaps'</td></tr>"' _n
        }
    }
    file write `fh' "</tbody></table></div>" _n
}

// FI adaptation (2026-07-27, tiinasav): figure kept only for the final,
// post-imputation age distribution (the dag value actually used
// downstream) - stages 1/2 are covered numerically in the combined table
// above instead of each getting their own bar chart.
file write `fh' "<h3>Age band distribution, final (post-imputation) values</h3>" _n
file write `fh' `"<p class=meta>Source: <code>diag_age_groups_final_by_year.dta</code> (same file as the "Imputed" columns above). Age grouped into 6 bands; each bar segment is that band's share of all persons with known age that year.</p>"' _n

local data_path = cond("${dir_data}" != "", "${dir_data}", ///
                  cond("`dir_data'" != "", "`dir_data'", "`work_path'/data"))
display "Section 14 (figure): looking for diag_age_groups_final_by_year in: `data_path'"
if fileexists("`data_path'/diag_age_groups_final_by_year.dta") == 0 {
    file write `fh' `"<p class=meta style=color:#c0392b>File not found in <code>`data_path'</code> — run 02_create_variables_FI.do first.</p>"' _n
    display "Section 14 (figure): file NOT found"
}
else {
    display "Section 14 (figure): file found — loading"
    use "`data_path'/diag_age_groups_final_by_year.dta", clear
    sort swv

    local ageband_lbls `""0–15" "16–24" "25–49" "50–64" "65–`age_cap_m1'" "`age_max_topcode'+""'
    local ageband_cols `""#a8dadc" "#457b9d" "#1d3557" "#e9c46a" "#f4a261" "#e76f51""'

    file write `fh' "<div class=agebar-legend>" _n
    forvalues g = 1/6 {
        local lb : word `g' of `ageband_lbls'
        local co : word `g' of `ageband_cols'
        file write `fh' `"<span><span class=swatch style=background:`co'></span>`lb'</span>"' _n
    }
    file write `fh' "</div>" _n

    local nrows = _N
    forvalues i = 1/`nrows' {
        local yr_i  = string(swv[`i'])
        local ntot  = n_persons[`i']
        local ntots = string(`ntot', "%9.0fc")

        file write `fh' `"<div class=agebar-row><div class=agebar-yr>`yr_i'</div><div class=agebar-track>"' _n
        forvalues g = 1/6 {
            local sh  = share_g`g'[`i']
            local shs = string(`sh', "%4.1f")
            local nv  = n_g`g'[`i']
            local nvs = string(`nv', "%9.0fc")
            local lb  : word `g' of `ageband_lbls'
            local co  : word `g' of `ageband_cols'
            file write `fh' `"<span style="width:`shs'%;background:`co'" title="`lb': `nvs' (`shs'%)"></span>"' _n
        }
        file write `fh' `"</div><div class=agebar-n>`ntots'</div></div>"' _n
    }
}

// FI adaptation (2026-07-27, tiinasav): quick diagnostic regression of the
// empirical spousal age gap (mean_gap/sd_gap, computed above from this
// dataset's own non-topcoded couples - see the FI-adaptation note in
// 02_create_variables_FI.do, ~line 796) on own age and survey year. Checks
// whether using a single overall mean/SD (constant across age and year) is
// a reasonable simplification, rather than changing the model itself.
file write `fh' "<h3>Spousal age gap: regression used for imputation</h3>" _n
file write `fh' `"<p class=meta>Source: <code>diag_spousal_gap_check.dta</code> saved by 02_create_variables_FI.do. Mean model, used to impute the age-gap distribution for couples where one or both partners have a top-coded age: <code>age gap = a + b*dag</code>, where <b>a</b> is the fitted constant (intercept) and <b>b</b> is the fitted slope on own age - the estimated change in the mean gap per additional year of own age - and <code>gap = own age &minus; partner's age</code> for male respondents (dgn==1) in partnerships where neither partner is top-coded. Fit on exactly one observation per man (his first eligible survey year), not every eligible person-year: for an unchanged couple the gap barely moves from one year to the next, so later person-years would be near-duplicate information (pseudo-replication) rather than independent evidence about the population age-gap distribution. The Case A/B/C partner age-gap imputation draws from <code>rnormal(a + b*anchor_age, sd_pred(anchor_age))</code>, using whichever partner's age is the known anchor in each case (male's age in Cases A/C, female's age in Case B). Survey year (swv) was dropped as a mean predictor - Figure 15 showed a visually convincing age trend, Figure 16 did not show a convincing year trend, so only <b>dag</b> is used for the mean.</p>"' _n
file write `fh' `"<p class=meta><b>Variance model (added 2026-07-27):</b> a single overall SD (homoskedastic - same spread at every age) was checked against Figure 15's confidence-interval bars and did not look justified - the gap looks both more volatile and less precisely estimated at the youngest and oldest observed ages than in the middle of the range. <code>sd_pred(age) = sqrt(exp(c + d*age + e*age&sup2;))</code> is fit by regressing the mean model's ln(squared residual) on age and age&sup2; - a standard log-linear heteroskedasticity model, always positive once exponentiated, free to rise at either end to match Figure 15's U-ish shape, and preferred over manually chosen age-band cutoffs (which have no statistical basis for where to place the boundaries). <b>Caveat:</b> in Case C the anchor age can reach 100 (the male partner's own already-imputed age), well beyond the non-topcoded range either model was fit on - both <code>a + b*age</code> and especially the quadratic <code>sd_pred(age)</code> would extrapolate wildly that far out, so the anchor age is clipped to the fitted sample's own observed min/max before evaluating either formula.</p>"' _n

local data_path = cond("${dir_data}" != "", "${dir_data}", ///
                  cond("`dir_data'" != "", "`dir_data'", "`work_path'/data"))
display "Section 14 (gap check): looking for diag_spousal_gap_check in: `data_path'"
if fileexists("`data_path'/diag_spousal_gap_check.dta") == 0 {
    file write `fh' `"<p class=meta style=color:#c0392b>File not found in <code>`data_path'</code> — run 02_create_variables_FI.do first.</p>"' _n
    display "Section 14 (gap check): file NOT found"
}
else {
    display "Section 14 (gap check): file found — loading"
    use "`data_path'/diag_spousal_gap_check.dta", clear

    local nn       = string(n[1], "%9.0fc")
    local rr2      = string(r2[1], "%5.3f")
    local residsd  = string(resid_sd[1], "%6.3f")
    local varr2    = string(var_r2[1], "%5.3f")
    local agemin   = string(gap_age_min[1], "%3.0f")
    local agemax   = string(gap_age_max[1], "%3.0f")
    local sdatmin  = string(sd_pred_at_min[1], "%6.3f")
    local sdatmax  = string(sd_pred_at_max[1], "%6.3f")
    local meanuse  = string(mean_gap_used[1], "%6.3f")
    local sduse    = string(sd_gap_used[1], "%6.3f")
    local skewuse  = string(skew_gap[1], "%6.3f")
    local kurtuse  = string(kurt_gap[1], "%6.3f")

    file write `fh' `"<p class=meta><b>Mean model</b> (gap = a + b*dag):</p>"' _n
    file write `fh' `"<div class=scroll><table><thead><tr><th>Predictor</th><th class=r>Coefficient</th><th class=r>SE</th><th class=r>p-value</th></tr></thead><tbody>"' _n

    foreach v in dag cons {
        local cv = coef_`v'[1]
        local sv = se_`v'[1]
        local pv = p_`v'[1]
        local cvs = string(`cv', "%9.4f")
        local svs = string(`sv', "%9.4f")
        local pvs = string(`pv', "%6.3f")
        if "`v'" == "dag" local lbl "Own age (dag)"
        if "`v'" == "cons" local lbl "Constant"
        if `pv' < 0.05 & "`v'" != "cons" {
            file write `fh' `"<tr><td>`lbl'</td><td class=r>`cvs'</td><td class=r>`svs'</td><td class=r style=background:#fff8e1>`pvs'</td></tr>"' _n
        }
        else {
            file write `fh' `"<tr><td>`lbl'</td><td class=r>`cvs'</td><td class=r>`svs'</td><td class=r>`pvs'</td></tr>"' _n
        }
    }
    file write `fh' "</tbody></table></div>" _n
    file write `fh' `"<p class=meta>N=`nn', R&sup2;=`rr2'.</p>"' _n

    local cvardag   = string(coef_var_dag[1],   "%9.5f")
    local cvardagsq = string(coef_var_dagsq[1], "%9.6f")
    local cvarcons  = string(coef_var_cons[1],  "%9.4f")

    file write `fh' `"<p class=meta><b>Variance model</b> (ln(residual&sup2;) = c + d*dag + e*dag&sup2;), R&sup2;=`varr2':</p>"' _n
    file write `fh' `"<div class=scroll><table><thead><tr><th>Predictor</th><th class=r>Coefficient</th></tr></thead><tbody>"' _n
    file write `fh' `"<tr><td>Own age (dag)</td><td class=r>`cvardag'</td></tr>"' _n
    file write `fh' `"<tr><td>Own age&sup2; (dag&sup2;)</td><td class=r>`cvardagsq'</td></tr>"' _n
    file write `fh' `"<tr><td>Constant</td><td class=r>`cvarcons'</td></tr>"' _n
    file write `fh' "</tbody></table></div>" _n
    file write `fh' `"<p class=meta>Predicted SD ranges from `sdatmin' (age `agemin', the youngest observed in the fitted sample) to `sdatmax' (age `agemax', the oldest observed) - both used as the clipping bounds for extrapolated anchor ages (see caveat above). For reference, the old single-number figures - no longer used directly, superseded by the age-varying predictions above - were: homoskedastic residual SD=`residsd'; raw overall (unconditional on age) mean/SD=`meanuse'/`sduse'. Skewness=`skewuse' (0 = symmetric), Kurtosis=`kurtuse' (3 = normal) - answers the original PL/SHARE note's own question about whether a normal distribution is justified; see Figure 17 (Table 15) for the histogram. See Figures 15/16 for the gap plotted against own age and survey year.</p>"' _n
}

// FI adaptation (2026-07-27, tiinasav): answers the original PL note's own
// questions on Case A and Case C (quoted in full below) with actual numbers
// from diag_case_gap_check.dta, instead of leaving them as open comments in
// the code.
file write `fh' "<h3>Case A/B/C partner age-gap imputation: resulting age differences</h3>" _n
file write `fh' `"<p class=meta>Source: <code>diag_case_gap_check.dta</code> saved by 02_create_variables_FI.do. Three structural cases arise when imputing a partnered, top-coded person's age from their partner's known age and the spousal-gap model above: <b>Case A</b> (wife top-coded, husband not &minus; female age = husband's age &minus; gap), <b>Case B</b> (husband top-coded, wife not &minus; male age = wife's age + gap), <b>Case C</b> (both top-coded &minus; female age = husband's own already-imputed age &minus; gap).</p>"' _n
file write `fh' `"<p class=meta><b>Original PL note's question on Case A:</b> "Seems to be almost always forcing the female spouse to be younger than their male partner even though we know that they aren't => use parameters of the conditional distribution or run the loop as mentioned above?" <b>On Case C:</b> "Again seems like we might want to use the condition distribution because keeps making many of the females too young whom will be made `age_max_topcode' in the current approach?" <b>Answer: yes to both.</b> The old code drew an unconditional gap (mean_gap/sd_gap, centered on a typically POSITIVE gap - husband older) and then forced the result up to exactly `age_max_topcode' via a brute-force floor whenever that draw implied an age below the cap, piling Case A/C up at the cap instead of a plausible spread above it. Fixed by drawing directly from the correctly truncated conditional distribution for Cases A and C (Case B was left unchanged - its typical positive gap direction already tends to clear the cap on its own, which is why it was never flagged). The table below shows the resulting age differences actually produced by each case, post-fix.</p>"' _n

local data_path = cond("${dir_data}" != "", "${dir_data}", ///
                  cond("`dir_data'" != "", "`dir_data'", "`work_path'/data"))
display "Section 14 (case gap check): looking for diag_case_gap_check in: `data_path'"
if fileexists("`data_path'/diag_case_gap_check.dta") == 0 {
    file write `fh' `"<p class=meta style=color:#c0392b>File not found in <code>`data_path'</code> — run 02_create_variables_FI.do first.</p>"' _n
    display "Section 14 (case gap check): file NOT found"
}
else {
    display "Section 14 (case gap check): file found — loading"
    use "`data_path'/diag_case_gap_check.dta", clear
    sort gap_case

    // FI adaptation (2026-07-27, tiinasav): restructured to Case/N/Mean age
    // diff/95% CI (per user request) - age diff = husband's age minus
    // wife's age (same sign convention as the spousal-gap regression
    // above), computed from each case's own actual imputed values, with a
    // 95% CI for the mean (invttail-based, each case's own N/SD). The old
    // pileup-at-cap comparison (which answered the original PL note's
    // questions) remains documented in the paragraphs above.
    file write `fh' `"<div class=scroll><table><thead><tr><th>Case</th><th class=r>N</th><th class=r>Mean age diff</th><th class=r>95% CI</th></tr></thead><tbody>"' _n

    local nrows = _N
    forvalues i = 1/`nrows' {
        local cs = gap_case[`i']
        if "`cs'" == "A" local lbl "Case A (wife top-coded, husband not)"
        if "`cs'" == "B" local lbl "Case B (husband top-coded, wife not)"
        if "`cs'" == "C" local lbl "Case C (both top-coded)"

        local nn   = string(n[`i'], "%9.0fc")
        local mad  = string(mean_age_diff[`i'], "%6.2f")
        local cilo = string(age_diff_ci_lo[`i'], "%6.2f")
        local cihi = string(age_diff_ci_hi[`i'], "%6.2f")

        file write `fh' `"<tr><td>`lbl'</td><td class=r>`nn'</td><td class=r>`mad'</td><td class=r>[`cilo', `cihi']</td></tr>"' _n
    }
    file write `fh' "</tbody></table></div>" _n
    file write `fh' `"<p class=meta>Mean age diff = husband's age minus wife's age (positive = husband older), from each case's actual imputed values. 95% CI is the confidence interval for that mean within each case's own sample.</p>"' _n
    file write `fh' `"<p class=meta><b>Why Case A's CI is negative (wife older than husband):</b> this is guaranteed by how Case A is defined, not a symptom of the gap draw having too little spread. Case A requires the WIFE to be top-coded (her true age is at or above <code>`age_max_topcode'</code>) and the HUSBAND to be NOT top-coded (his true age is strictly below <code>`age_max_topcode'</code>) - so within this specific subgroup, the wife's true age is bounded below by the cap while the husband's is bounded above by it, making husband &lt; wife structurally true for every single Case A observation, regardless of the population's typical (usually positive) gap. The dispersion in the underlying gap distribution still matters - it governs HOW negative the difference is case by case (see Figure 18's box spread) - but it cannot flip the sign within Case A, because a husband who ends up older than a top-coded wife would no longer meet Case A's own selection condition (he would instead be Case C, if he were also top-coded, or excluded, if the wife's top-coding assumption were violated). See Figure 18 (Table 15) for the age-difference distribution by case, including outliers.</p>"' _n
}

/* -------- SECTION 15: DIAGNOSTIC GRAPHS (from 02_create_variables_FI.do) -------- */
// FI adaptation (2026-07-20, tiinasav): links (does not embed) the diagnostic
// .png files 02_create_variables_FI.do already exports to $dir_graphs, so
// they are browsable alongside the tables above instead of only living on
// disk. Unlike the diag_*.dta-based sections above, this section does not
// make the HTML file portable on its own - see CLAUDE.md "Data Diagnostics
// Report" for the implication of linking vs. embedding.
file write `fh' `"<h2 id=t15>Table 15: Diagnostic graphs (from 02_create_variables_FI.do)<span class=fi-only-badge>FI only — country filter does not apply</span></h2>"' _n
file write `fh' `"<p class=meta><span class="src-badge src-gen">GENERATED — multiple sections throughout 02_create_variables_FI.do</span>Figures are exported at whichever point in the script produces them (mainly the AGE and PARTNER'S AGE sections below); a few (e.g. the age re-imputation draw) also depend on external StatFin population-by-age statistics set in 00A_master_conditions_FI.do, not on EU-SILC data alone.</p>"' _n
file write `fh' `"<p class=meta>Images are linked from <code>$dir_graphs</code>, not embedded - run 02_create_variables_FI.do first so they exist, and keep this HTML file's location relative to that directory unchanged (or use an unmoved absolute path) or the images will show broken. Figures are numbered in the order 02_create_variables_FI.do produces them.</p>"' _n

local graphs_path = cond("${dir_graphs}" != "", "${dir_graphs}", ///
                    cond("`dir_graphs'" != "", "`dir_graphs'", "`work_path'/graphs"))
display "Section 15: looking for graphs in: `graphs_path'"

local dg_file1  "02_age_orig_vs_constructed.png"
local dg_head1  "Age"
local dg_capt1  "dag (blue) vs dag_new (red): age before vs after the birth-year/panel-consistency fix (see the age_dif diagnostics above 02_create_variables_FI.do's dag_new construction). Distributions should look almost identical; any gap at the top of the range reflects the 1943 birth-year bottom-coding issue."

local dg_file2  "02_age_post_topcode.png"
local dg_head2  ""
local dg_capt2  "Final age (dag) distribution after `age_max_topcode'+ imputation (turn_78 / topcoded78 / log-normal draw parametrized from StatFin population-by-age data) and re-capping at 100, in line with population projections."

local dg_file3  "02_age_partner_pre_adj.png"
local dg_head3  ""
local dg_capt3  "Own age and partner's age (dag, dagsp) before the partner age-gap adjustment (gap mean/SD computed empirically from this dataset's own non-topcoded couples) applied to jointly top-coded couples. 2x2 panels: top-left = own age (dag), all persons; top-right = partner's age (dagsp), all persons; bottom-left = own age, women only (dgn==0); bottom-right = partner's age among men (dgn==1), i.e. their (female) partners' ages via a second route. Compare bottom-left and bottom-right as two independent proxies for the same underlying female age distribution."

local dg_file4  "02_age_partner_final.png"
local dg_head4  ""
local dg_capt4  "Own age and partner's age (dag, dagsp) after the partner age-gap adjustment - compare with the pre-adjustment graph above. Same 2x2 panel layout as Figure 3 (top-left/top-right = own/partner age, all persons; bottom-left/bottom-right = own age among women / partner age among men, i.e. two routes to the same female age distribution)."

local dg_file5  "02_health_imp_with_obs.png"
local dg_head5  "Health"
local dg_capt5  "Self-assessed health (dhe) vs its imputed values (imp_dhe), restricted to observations where dhe is also observed - checks the imputation model against known values."

local dg_file6  "02_health_imp_all.png"
local dg_head6  ""
local dg_capt6  "Self-assessed health (dhe) vs imputed values (imp_dhe), all adults (dag >= 16), including those imp_dhe fills in."

local dg_file7  "02_birth_age_mothers.png"
local dg_head7  "Fertility"
local dg_capt7  "Mother's age (dag) at observations flagged as a birth in that wave (give_birth == 1 & dgn == 0)."

local dg_file8  "02_edu_imp_full.png"
local dg_head8  "Education"
local dg_capt8  "Observed (deh_c3) vs imputed (imp_deh_mono) education category, full sample."

local dg_file9  "02_edu_imp_young.png"
local dg_head9  ""
local dg_capt9  "Same observed-vs-imputed education comparison, restricted to ages 17-29 (where missing education is most common)."

local dg_file10 "02_edu_missing_propensity.png"
local dg_head10 ""
local dg_capt10 "Predicted propensity of missing education (p_miss, from the missing_edu logit) split by whether education was actually missing - checks the model separates the two groups."

// FI adaptation (2026-07-27, tiinasav): expanded captions with the
// color/axis key requested by the user, so a reader doesn't have to infer
// the plotting logic (colors = true deh_c3 category, x-axis = predicted
// probability for THIS figure's category, y-axis = kernel density, not a
// raw count) from the figure alone.
local dg_file11 "02_edu_model_p1.png"
local dg_head11 ""
local dg_capt11 "Kernel density of p1 (gologit2's predicted probability of HIGH education), split by the person's TRUE deh_c3 category: red = truly High, blue = truly Medium, green = truly Low. X-axis = predicted probability p1 (0-1); y-axis = density (share of that color group's observations at each probability level, not a raw count). Good discrimination looks like: the red curve concentrated at high p1 (right side), blue/green concentrated at low p1 (left side)."

local dg_file12 "02_edu_model_p2.png"
local dg_head12 ""
local dg_capt12 "Same layout as Figure 11, for p2 (predicted probability of MEDIUM education). Colors are still the true category (red=High, blue=Medium, green=Low); good discrimination now looks like the BLUE curve concentrated at high p2."

local dg_file13 "02_edu_model_p3.png"
local dg_head13 ""
local dg_capt13 "Same layout as Figure 11, for p3 (predicted probability of LOW education). Colors are still the true category (red=High, blue=Medium, green=Low); good discrimination now looks like the GREEN curve concentrated at high p3."

local dg_file14 "02_edu_final_dist.png"
local dg_head14 ""
local dg_capt14 "Observed vs final (post-imputation) education distribution, full sample - overall check that imputation hasn't skewed the education mix."

// FI adaptation (2026-07-27, tiinasav): added as Figures 15/16 (appended,
// not inserted in strict chronological order with Figures 3/4, to avoid
// renumbering the whole list) - the two graphs behind Table 14's spousal
// age gap diagnostic regression.
local dg_file15 "02_spousal_gap_by_age.png"
local dg_head15 "Family"
local dg_capt15 "Mean spousal age gap (husband - wife) by own age, one observation per man (his first eligible survey year as a partnered, non-top-coded man - avoids treating the same, largely unchanged couple's gap in later years as new information), with a simple bivariate fitted line and 95% confidence interval bars around each age's mean (bars omitted where only 1 man is observed at that age) - this age trend is the basis for Table 14's regression, which is now used directly to predict the gap in the Case A/B/C imputation (see Table 14)."

local dg_file16 "02_spousal_gap_by_year.png"
local dg_head16 ""
local dg_capt16 "Mean spousal age gap by survey year, same one-observation-per-man sample, with a simple bivariate fitted line and 95% confidence interval bars around each year's mean (bars omitted where only 1 man is observed that year). Shown for reference only - survey year did not look like a convincing predictor here, so it was dropped from Table 14's regression and is not used in the Case A/B/C imputation (only own age is)."

local dg_file17 "02_spousal_gap_hist.png"
local dg_head17 ""
local dg_capt17 "Distribution of the raw (unconditional) spousal age gap, same one-observation-per-man sample - answers the original PL/SHARE note's own question about whether a normal distribution is justified for the rnormal(mean_gap, sd_gap) draw used in Case A/B/C; see Table 14 for the skewness/kurtosis values."

// FI adaptation (2026-07-28, tiinasav): boxplot of the Case A/B/C table's
// own age_diff values (added at the user's request, alongside the mean/CI
// table in Table 14) - Stata's graph box draws outside/outlier values as
// individual points by default, which is exactly what was asked for.
local dg_file18 "02_case_gap_boxplot.png"
local dg_head18 ""
local dg_capt18 "Boxplot of the age differences (husband - wife) actually produced by the Case A/B/C imputation - box = IQR (25th-75th percentile), line = median, whiskers = most extreme value within 1.5&times;IQR, individual dots = outliers beyond that. Case A's entire box sits below the 0 reference line: this is not a symptom of too little dispersion in the gap draw - it is guaranteed by how Case A is defined (wife top-coded, i.e. her true age is at/above the cap, while the husband is specifically NOT top-coded, i.e. his true age is strictly below it) - see Table 14's text for the full explanation."

// FI adaptation (2026-09-02, tiinasav): appended as Figure 19 at the
// user's request, following on from the education-level-by-year table
// added below - a line chart makes the trend (or lack of one) easier to
// read at a glance than the table alone. Same red=High/blue=Medium/
// green=Low convention as Figures 11-13 above.
local dg_file19 "02_edu_dist_by_year_align1645.png"
local dg_head19 "Education"
local dg_capt19 "Education-level distribution by survey year (Pass 2, final), restricted to ages 16-45 - the exact population align_educLevel.xlsx's High/Low alignment target applies to (see SimPathsModel.java). Companion to the by-year table below, which also shows the Full (17+) and Young (17-29) samples side by side."

// FI adaptation (2026-09-04, tiinasav): appended as Figures 20/21 at the
// user's request - LOWESS-smoothed (Stata's native lowess, bwidth=0.25)
// education-level shares among newly-graduated persons (vastavalmistuneet),
// one figure per sex, with NO post-2024 projection - the same population
// and bandwidth fraction used to build align_educLevel.xlsx, but shown
// here purely as an observed/smoothed diagnostic, not the projected series.
local dg_file20 "02_edu_newgrad_lowess_male.png"
local dg_head20 ""
local dg_capt20 "Education-level shares among newly-graduated men (vastavalmistuneet, diag_edu_newgrads_by_year), LOWESS-smoothed (bwidth=0.25) over survey years 2005-2024 - no projection beyond the observed range. Same red=High/blue=Medium/green=Low convention as Figures 11-13/19; compare with Figure 21 (women) for the persistent gender gap discussed alongside align_educLevel.xlsx."

local dg_file21 "02_edu_newgrad_lowess_female.png"
local dg_head21 ""
local dg_capt21 "Same as Figure 20, for newly-graduated women."

// FI adaptation (2026-10-15, tiinasav): Figures 22-25 for Tables 26-31
// (wellbeing and financial distress inputs, 02_create_variables_FI.do's
// WELLBEING section).
local dg_file22 "02_wb_dls_dist.png"
local dg_head22 "Wellbeing and financial distress"
local dg_capt22 "Distribution of life satisfaction (PW010, 0-10) by survey year, persons 16+ who answered (selected respondents only). See Table 26."

local dg_file23 "02_wb_poverty_distress.png"
local dg_head23 ""
local dg_capt23 "At-risk-of-poverty rate and financial distress share (HS120 1-2), both dwt-weighted, by survey year. See Tables 27-28."

local dg_file24 "02_wb_emp_transitions.png"
local dg_head24 ""
local dg_capt24 "Year-on-year employment transitions (UK exp_emp definition), % of persons 16+ observed in both years. The dashed line marks the 2021 PL031 to PL032 activity-status change; a jump at 2021 is a break, not a real change. See Table 29."

local dg_file25 "02_wb_dhh_owned.png"
local dg_head25 ""
local dg_capt25 "Share of persons in owner-occupied housing by survey year: old dhh_owned (0 when HH021 is missing) vs new (missing wherever HH021 is missing: all of 2004-2006, part of 2007-2009). See Table 30."

// FI adaptation (2026-08-24, tiinasav): a former Figures 19-20 here (an
// all-years-overlaid image per gender) was removed at the user's request -
// too busy to read with ~19 years overlaid and Stata's colour cycle
// repeating past ~15. The single-year view is now the ONLY way to look at
// this distribution: see the standalone, separately-numbered Figure 19
// (one combined image per year, women red / men blue) right after Table
// 23 below, driven by a single year-selector dropdown.

// FI adaptation (2026-07-27, tiinasav): render as a proper <table> (one row
// per figure, numbered Figure 1..17 in production order, except 15/16/17
// which are appended - see note above) instead of a bare list of <figure>
// elements, so graphs can be cross-referenced by number like the other
// numbered tables in this report. Category (dg_head`k') is forward-filled
// onto every row it applies to, since it used to be written only once per
// group as a standalone <h3>.
// FI adaptation (2026-07-28, tiinasav): Figure 18 (Case A/B/C boxplot)
// appended the same way as 15/16/17 above.
file write `fh' `"<div class=scroll><table><thead><tr><th>Figure</th><th>Category</th><th>Image and description</th></tr></thead><tbody>"' _n

local current_cat ""
// FI adaptation (2026-10-15, tiinasav): 21 -> 25, Figures 22-25 added.
forvalues k = 1/25 {
    if `"`dg_head`k''"' != "" {
        local current_cat `"`dg_head`k''"'
    }
    local gf = "`graphs_path'/`dg_file`k''"

    file write `fh' `"<tr><td>Figure `k'</td><td>`current_cat'</td>"' _n
    file write `fh' `"<td style=white-space:normal>"' _n
    if fileexists("`gf'") == 0 {
        file write `fh' `"<p class=meta style=color:#c0392b>Missing: <code>`dg_file`k''</code> in `graphs_path' — run 02_create_variables_FI.do first.</p>"' _n
    }
    else {
        // FI adaptation (2026-07-20, tiinasav): use a path relative to this
        // HTML file ("graphs/...") rather than the absolute `graphs_path'
        // (which is a Linux path even when opened from Windows via a mapped
        // drive letter, e.g. M:\ - an absolute Linux path never resolves
        // there). graphs_path is always $dir_work/graphs and this file is
        // always written to $dir_work, so "graphs/..." is guaranteed to be
        // correct relative to the HTML file's own location.
        file write `fh' `"<figure><img src="graphs/`dg_file`k''"><figcaption>`dg_capt`k''</figcaption></figure>"' _n
    }
    file write `fh' "</td></tr>" _n
}
file write `fh' "</tbody></table></div>" _n

/* -------- SECTION 16: SELF-ASSESSED HEALTH (PH010) BY YEAR AND PX040 -------- */
// FI adaptation (2026-07-20, tiinasav): shows that ph010's ~50% missingness
// is the EU-SILC "selected respondent" design (PX040), not survey
// non-response - only one household member 16+ is personally interviewed
// each year. PX040==1 ("all hhld members 16+ interviewed") never occurs in
// FI data; PX040==3 ("not selected respondent") structurally never has
// ph010, in every year, which is exactly what this table is meant to show.
// FI adaptation (2026-07-27, tiinasav): reframed and restructured at the
// user's request so the "response rate" concept generalizes to a data
// collection design other than Finland's current one-respondent-per-
// household approach: the table is organized by PX040 CATEGORY (a
// structural role - "personally interviewed" vs "not"), not by a fixed
// ~50/50 split. A design that personally interviews every eligible
// household member would simply show 0 rows under "Not interviewed" and
// (close to) 100% coverage under "Interviewed" - the table's structure
// would still be meaningful, just with different numbers.
file write `fh' `"<h2 id=t16>Table 16: Self-assessed health (ph010) by year and respondent-selection status (PX040)<span class=fi-only-badge>FI only — country filter does not apply</span></h2>"' _n
file write `fh' `"<p class=meta><span class="src-badge src-gen">GENERATED — HEALTH STATUS section</span>Source: <code>diag_ph010_by_px040_year.dta</code> saved by 02_create_variables_FI.do (run that script first). <b>What this table is - and isn't - measuring:</b> the coverage/missing-rate figures below describe P-file rows BY PX040 CATEGORY, not "the population". PX040 records a structural role for that person-year, not a response outcome: <b>1</b> = every eligible (16+) household member was personally interviewed that year; <b>2</b> = this specific person was the household's single personally-interviewed respondent; <b>3</b> = this person was NOT the one chosen (a household member answered on their behalf - a "proxy" - for the items proxies CAN answer, but subjective/personal items like ph010 structurally cannot be proxied). Under a different data collection design (e.g. every eligible member personally interviewed, no proxy/one-respondent step), category 3 would simply not occur and category 1 would cover everyone - the table would still read correctly, just with different row counts. In Finland's current design, category 1 never occurs and roughly half of P-file rows fall in each of 2 and 3 - that ~50% split (Table 11) is a direct, mechanical consequence of this design choice, not survey non-response.</p>"' _n
file write `fh' `"<p class=meta><b>Interviewed</b> (green) and <b>Not interviewed (proxy)</b> (orange) are PX040 1&amp;2 vs 3, as above. <b>Imputed</b> (purple, <code>diag_dhe_imputed_by_year.dta</code>) shows what fills the "Not interviewed" gap downstream: <code>dhe</code> (health status, ph010 reverse-coded) is stochastically predicted for these same not-interviewed adults via a generalized ordered logit (<code>gologit2</code> - sex, age, region, survey year), with a category randomly drawn from the model's predicted probabilities - no other imputation method is used for health status. See Table 19 for the full explanation and the not-applicable-children/observed/imputed resolution breakdown.</p>"' _n
// FI adaptation (2026-07-27, tiinasav): %/n toggle, same mechanism as
// Table 7/8 (setT16Mode, t16wrap, v-pct/v-n spans).
file write `fh' `"<div class=filter-bar><label>Show:</label>"' _n
file write `fh' `"<label><input type=radio name=t16mode value=pct checked onchange="setT16Mode(this.value)"> %</label>"' _n
file write `fh' `"<label><input type=radio name=t16mode value=n onchange="setT16Mode(this.value)"> n</label>"' _n
file write `fh' "</div>" _n

local data_path = cond("${dir_data}" != "", "${dir_data}", ///
                  cond("`dir_data'" != "", "`dir_data'", "`work_path'/data"))
display "Section 16: looking for diag_ph010_by_px040_year in: `data_path'"
if fileexists("`data_path'/diag_ph010_by_px040_year.dta") == 0 {
    file write `fh' `"<p class=meta style=color:#c0392b>File not found in <code>`data_path'</code> — run 02_create_variables_FI.do first.</p>"' _n
    display "Section 16: file NOT found"
}
else {
    display "Section 16: file found — loading"

    // FI adaptation (2026-07-27, tiinasav): combined the previously-stacked
    // per-PX040-level sub-tables into ONE wide table - Interviewed (PX040
    // 1&2 summed - PX040==1 never occurs in FI, but summing handles it if
    // present in another run/country), Not interviewed (PX040==3), and
    // Imputed (diag_dhe_imputed_by_year.dta, Table 19's gologit2-based
    // health imputation) - side by side as colour-coded column groups
    // (green/orange/purple), matching Table 7's grp-* pattern, instead of
    // three separate stacked tables.
    use "`data_path'/diag_ph010_by_px040_year.dta", clear
    gen byte interview_grp = cond(px040 == 3, 2, 1)
    collapse (sum) n_vgood n_good n_fair n_bad n_vbad n_miss n_obs, by(swv interview_grp)
    reshape wide n_vgood n_good n_fair n_bad n_vbad n_miss n_obs, i(swv) j(interview_grp)
    tempfile t_int_notint
    save `t_int_notint'

    local have_imp = fileexists("`data_path'/diag_dhe_imputed_by_year.dta")
    if `have_imp' {
        use "`data_path'/diag_dhe_imputed_by_year.dta", clear
        rename (n_vgood n_good n_fair n_bad n_vbad n_miss n_obs) ///
               (n_vgood3 n_good3 n_fair3 n_bad3 n_vbad3 n_miss3 n_obs3)
        tempfile t_imp3
        save `t_imp3'

        use `t_int_notint', clear
        merge 1:1 swv using `t_imp3', nogen
    }
    else {
        use `t_int_notint', clear
        display "Section 16: diag_dhe_imputed_by_year.dta not found - Imputed column group skipped (run 02_create_variables_FI.do to generate it)"
    }
    sort swv

    file write `fh' `"<div id=t16wrap class="scroll t16-mode-pct"><table><thead><tr><th rowspan=2>Year</th>"' _n
    file write `fh' `"<th colspan=7 class="grp-int grp-start">Interviewed</th><th colspan=7 class="grp-notint grp-start">Not interviewed (proxy)</th>"' _n
    if `have_imp' {
        file write `fh' `"<th colspan=7 class="grp-imp grp-start">Imputed</th></tr>"' _n
    }
    else {
        file write `fh' "</tr>" _n
    }
    file write `fh' "<tr>" _n
    foreach g in int notint {
        file write `fh' `"<th class="r grp-`g' grp-start">n obs</th><th class="r grp-`g'">Very good<br><span style=font-weight:400;font-size:10px>n / %</span></th><th class="r grp-`g'">Good<br><span style=font-weight:400;font-size:10px>n / %</span></th><th class="r grp-`g'">Fair<br><span style=font-weight:400;font-size:10px>n / %</span></th><th class="r grp-`g'">Bad<br><span style=font-weight:400;font-size:10px>n / %</span></th><th class="r grp-`g'">Very bad<br><span style=font-weight:400;font-size:10px>n / %</span></th><th class="r grp-`g'">Missing<br><span style=font-weight:400;font-size:10px>n / %</span></th>"' _n
    }
    if `have_imp' {
        file write `fh' `"<th class="r grp-imp grp-start">n obs</th><th class="r grp-imp">Very good<br><span style=font-weight:400;font-size:10px>n / %</span></th><th class="r grp-imp">Good<br><span style=font-weight:400;font-size:10px>n / %</span></th><th class="r grp-imp">Fair<br><span style=font-weight:400;font-size:10px>n / %</span></th><th class="r grp-imp">Bad<br><span style=font-weight:400;font-size:10px>n / %</span></th><th class="r grp-imp">Very bad<br><span style=font-weight:400;font-size:10px>n / %</span></th><th class="r grp-imp">Missing<br><span style=font-weight:400;font-size:10px>n / %</span></th></tr></thead><tbody>"' _n
    }
    else {
        file write `fh' "</tr></thead><tbody>" _n
    }

    local nrows = _N
    forvalues i = 1/`nrows' {
        local yr_i = string(swv[`i'])
        file write `fh' "<tr><td>`yr_i'</td>" _n

        foreach grp in 1 2 3 {
            if `grp' == 3 & `have_imp' == 0 {
                continue, break
            }
            if "`grp'" == "1" local cls "grp-int"
            if "`grp'" == "2" local cls "grp-notint"
            if "`grp'" == "3" local cls "grp-imp"

            local ntot  = n_obs`grp'[`i']
            local ntots = string(`ntot', "%9.0fc")
            file write `fh' `"<td class="r `cls'">`ntots'</td>"' _n
            foreach vv in vgood good fair bad vbad miss {
                local nv  = n_`vv'`grp'[`i']
                local nvs = string(`nv', "%9.0fc")
                if `ntot' > 0 {
                    local pct = string(`nv' / `ntot' * 100, "%4.1f")
                }
                else {
                    local pct = "—"
                }
                file write `fh' `"<td class="r `cls'"><span class=v-pct>`pct'%</span><span class=v-n>`nvs'</span></td>"' _n
            }
        }
        file write `fh' "</tr>" _n
    }
    file write `fh' "</tbody></table></div>" _n
}

* --- Figure: health status distribution by group ---
// FI adaptation (2026-07-27, tiinasav): replaces the RB250 corroboration
// table (removed at the user's request - the finding is already documented
// in the <p class=meta> text above; the raw table added little beyond
// that) with a grouped bar chart, pooled across all years, so the SHAPE of
// the health-status distribution for each group is visible at a glance.
// Bars are % of each group's own total (comparable despite very different
// group sizes), rendered as inline SVG (no external library), reusing
// Table 16's own colours (green=Interviewed, orange=Not interviewed).
// FI adaptation (2026-07-28, tiinasav): collapsed from 3 series to 2 - the
// original "Not interviewed" (raw ph010, structurally ~100% missing) and
// "Imputed" bars were the SAME population shown before vs. after
// imputation, not two different groups (diag_ph010_by_px040_year.dta's
// population is already P-file-matched/16+, identical to
// diag_dhe_imputed_by_year.dta's). Now shows the FINAL state only: dhe as
// it actually ends up for each group, with any residual missingness inside
// that group's own Missing bar.
file write `fh' `"<h3 style=margin-top:1.5rem>Health status distribution by group</h3>"' _n
file write `fh' `"<p class=meta><span class="src-badge src-gen">GENERATED — HEALTH STATUS section</span>Source: <code>diag_ph010_by_px040_year.dta</code> (Interviewed) / <code>diag_dhe_imputed_by_year.dta</code> (Not interviewed, imputed), pooled across all years. Shows the FINAL dhe distribution actually used downstream, not raw vs. imputed side by side - Interviewed is directly observed (no imputation involved); Not interviewed is the resolved (post-gologit2-imputation) distribution, with any still-unresolved cases in its own Missing bar. Each bar is % of that group's OWN total (not % of the combined total), so the two groups (very different size) are directly comparable in shape. Same colours as the table above.</p>"' _n

if fileexists("`data_path'/diag_ph010_by_px040_year.dta") == 0 {
    file write `fh' `"<p class=meta style=color:#c0392b>File not found in <code>`data_path'</code> — run 02_create_variables_FI.do first.</p>"' _n
    display "Section 16 (health chart): diag_ph010_by_px040_year.dta NOT found"
}
else {
    preserve
        // FI adaptation (2026-07-28, tiinasav): this chart now shows the
        // FINAL (post-imputation) state, not a before/after mix. Previously
        // "Not interviewed" (raw ph010, structurally ~100% missing since
        // px040==3 is never asked) and "Imputed" (the same adults' actual
        // resolved dhe) were shown as two SEPARATE bar groups - but
        // diag_ph010_by_px040_year.dta's population is already P-file-
        // matched (has_p_h = pb010 != ., i.e. 16+ only, no children), so
        // px040==3 here IS exactly the same population as
        // diag_dhe_imputed_by_year.dta's imputed group - just before vs.
        // after imputation, not two different groups. Collapsed to 2 series
        // (Interviewed / Not interviewed), each showing what dhe actually
        // ends up as: Interviewed is already final (directly observed, no
        // imputation involved); Not interviewed now shows the IMPUTED
        // distribution instead of the raw (near-total) missingness, with any
        // still-unresolved cases folding into that series' own Missing bar.
        use "`data_path'/diag_ph010_by_px040_year.dta", clear
        keep if px040 != 3
        gen byte interview_grp = 1
        collapse (sum) n_vgood n_good n_fair n_bad n_vbad n_miss n_obs, by(interview_grp)
        tempfile t_pool_int
        save `t_pool_int'

        local have_imp2 = fileexists("`data_path'/diag_dhe_imputed_by_year.dta")
        if `have_imp2' {
            use "`data_path'/diag_dhe_imputed_by_year.dta", clear
            collapse (sum) n_vgood n_good n_fair n_bad n_vbad n_miss n_obs
            gen byte interview_grp = 2
            tempfile t_pool_notint
            save `t_pool_notint'

            use `t_pool_int', clear
            append using `t_pool_notint'
        }
        else {
            display "Section 16 (health chart): diag_dhe_imputed_by_year.dta not found - Not interviewed needs the FINAL/imputed distribution (not raw ph010, which is structurally ~100% missing), so it is omitted rather than shown pre-imputation. Re-run 02_create_variables_FI.do to generate it."
        }
        sort interview_grp

        foreach vv in vgood good fair bad vbad miss {
            gen pct_`vv' = n_`vv' / n_obs * 100
        }

        local svgw = 700
        local svgh = 400
        local mL = 45
        local mR = 20
        local mT = 15
        local mB = 30
        local plotw = `svgw' - `mL' - `mR'
        local ploth = `svgh' - `mT' - `mB'
        local plotR = `mL' + `plotw'
        local plotB = `mT' + `ploth'

        local ngrp = _N
        local ncat = 6
        local catlist "vgood good fair bad vbad miss"
        local catlbl1 "Very good"
        local catlbl2 "Good"
        local catlbl3 "Fair"
        local catlbl4 "Bad"
        local catlbl5 "Very bad"
        local catlbl6 "Missing"

        local ymax = 10
        foreach vv of local catlist {
            qui sum pct_`vv'
            if r(max) > `ymax' local ymax = r(max)
        }
        local ymax = ceil(`ymax'/10)*10

        file write `fh' `"<svg width=`svgw' height=`svgh' viewBox="0 0 `svgw' `svgh'" style="max-width:100%;height:auto">"' _n

        local nygrid = `ymax' / 10
        forvalues g = 0/`nygrid' {
            local gv  = `g' * 10
            local gy  = `plotB' - (`gv'/`ymax')*`ploth'
            local tly = `gy' + 4
            local tlx = `mL' - 8
            file write `fh' `"<line x1=`mL' y1=`gy' x2=`plotR' y2=`gy' stroke="#e5e7eb" stroke-width="1"></line>"' _n
            file write `fh' `"<text x=`tlx' y=`tly' font-size="10" fill="#888" text-anchor="end">`gv'%</text>"' _n
        }
        file write `fh' `"<line x1=`mL' y1=`plotB' x2=`plotR' y2=`plotB' stroke="#9ca3af" stroke-width="1"></line>"' _n

        * bar geometry: `ncat' category slots along x, each holding `ngrp' bars
        local catw      = `plotw' / `ncat'
        local bargroupw = `catw' * 0.7
        local barw      = `bargroupw' / `ngrp'

        local colors1 "#15803d"
        local colors2 "#c2410c"
        local colors3 "#6d28d9"

        local ci = 0
        foreach vv of local catlist {
            local ci = `ci' + 1
            local catx0 = `mL' + (`ci' - 1) * `catw' + `catw' * 0.15
            forvalues gi = 1/`ngrp' {
                local pctv = pct_`vv'[`gi']
                local barh = (`pctv'/`ymax') * `ploth'
                local bx   = `catx0' + (`gi' - 1) * `barw'
                local by   = `plotB' - `barh'
                local col `colors`gi''
                file write `fh' `"<rect x=`bx' y=`by' width=`barw' height=`barh' fill="`col'"></rect>"' _n
            }
            local labx = `mL' + (`ci' - 0.5) * `catw'
            local laby = `plotB' + 16
            file write `fh' `"<text x=`labx' y=`laby' font-size="10" fill="#888" text-anchor="middle">`catlbl`ci''</text>"' _n
        }
        file write `fh' "</svg>" _n

        file write `fh' `"<div class=chart-legend>"' _n
        file write `fh' `"<span><span class=dot style=background:#15803d></span>Interviewed</span>"' _n
        if `have_imp2' {
            file write `fh' `"<span><span class=dot style=background:#c2410c></span>Not interviewed (final, post-imputation)</span>"' _n
        }
        file write `fh' "</div>" _n
    restore
}

// FI adaptation (2026-07-27, tiinasav): added to directly check a question
// raised debugging the education gologit2 model's non-convergence (see
// Table 15) - whether the levels it couldn't identify separately in the
// "medium" equation (4.les_c43 Retired, 4.ydses_c53 4th income quintile)
// are sparse (few observations) or quasi-separated (many observations, but
// nearly all in one deh_c3 category) - these look identical as a symptom
// but call for different fixes.
file write `fh' `"<h2 id=t17>Table 17: Education model (deh_c3) cross-tab by activity status (<code>les_c43</code>) / household non-benefit income quintile (<code>ydses_c53</code>)<span class=fi-only-badge>FI only — country filter does not apply</span></h2>"' _n
file write `fh' `"<p class=meta><span class="src-badge src-gen">GENERATED — EDUCATION STATUS - IMPUTATION 2 section</span>Source: <code>diag_deh_by_les_c43.dta</code> / <code>diag_deh_by_ydses_c53.dta</code> saved by 02_create_variables_FI.do, on the same sample the gologit2 education model uses (deh_c3 known, age 16+, not currently in education). A near-empty cell (highlighted, &lt;2%) for a level with a large row total (N) would point to quasi-separation - plenty of data overall, but almost none of it in that deh_c3 category for that level. In practice, however, neither of gologit2's two problem levels (4.les_c43 Retired, 4.ydses_c53 Q4) shows this pattern below - both have large N and no near-empty cell. See the collinearity check further down for the explanation this data actually supports.</p>"' _n

local data_path = cond("${dir_data}" != "", "${dir_data}", ///
                  cond("`dir_data'" != "", "`dir_data'", "`work_path'/data"))
display "Section 17: looking for diag_deh_by_les_c43 / diag_deh_by_ydses_c53 in: `data_path'"

if fileexists("`data_path'/diag_deh_by_les_c43.dta") == 0 {
    file write `fh' `"<p class=meta style=color:#c0392b>Missing in <code>`data_path'</code>: <code>diag_deh_by_les_c43.dta</code> — run 02_create_variables_FI.do first.</p>"' _n
    display "Section 17: les_c43 file NOT found"
}
else {
    display "Section 17: les_c43 file found — loading"
    use "`data_path'/diag_deh_by_les_c43.dta", clear
    reshape wide n pct, i(les_c43 n_level) j(deh_c3)
    sort les_c43

    local lc1 "Employed or self-employed"
    local lc2 "Student"
    local lc3 "Not employed"
    local lc4 "Retired"
    local lc5 "Missing (les_c4 == -9)"

    file write `fh' `"<h3>By les_c43 (activity status)</h3>"' _n
    file write `fh' `"<div class=scroll><table><thead><tr><th>les_c43</th><th class=r>N (row)</th><th class=r>High<br><span style=font-weight:400;font-size:10px>n / %</span></th><th class=r>Medium<br><span style=font-weight:400;font-size:10px>n / %</span></th><th class=r>Low<br><span style=font-weight:400;font-size:10px>n / %</span></th></tr></thead><tbody>"' _n

    local nrows = _N
    forvalues i = 1/`nrows' {
        local lv  = les_c43[`i']
        local lbl `"`lc`lv''"'
        if `"`lbl'"' == "" local lbl "les_c43 = `lv'"
        local nrowtot = string(n_level[`i'], "%9.0fc")

        file write `fh' `"<tr><td>`lbl'</td><td class=r>`nrowtot'</td>"' _n
        foreach cat in 1 2 3 {
            local nv = n`cat'[`i']
            local pv = pct`cat'[`i']
            if missing(`nv') local nv = 0
            if missing(`pv') local pv = 0
            local nvs = string(`nv', "%9.0fc")
            local pvs = string(`pv', "%4.1f")
            if `pv' < 2 {
                file write `fh' `"<td class=r style=background:#fff8e1>`nvs' / `pvs'%</td>"' _n
            }
            else {
                file write `fh' `"<td class=r>`nvs' / `pvs'%</td>"' _n
            }
        }
        file write `fh' "</tr>" _n
    }
    file write `fh' "</tbody></table></div>" _n
}

if fileexists("`data_path'/diag_deh_by_ydses_c53.dta") == 0 {
    file write `fh' `"<p class=meta style=color:#c0392b>Missing in <code>`data_path'</code>: <code>diag_deh_by_ydses_c53.dta</code> — run 02_create_variables_FI.do first.</p>"' _n
    display "Section 17: ydses_c53 file NOT found"
}
else {
    display "Section 17: ydses_c53 file found — loading"
    use "`data_path'/diag_deh_by_ydses_c53.dta", clear
    reshape wide n pct, i(ydses_c53 n_level) j(deh_c3)
    sort ydses_c53

    local yc1 "Q1 (lowest income)"
    local yc2 "Q2"
    local yc3 "Q3"
    local yc4 "Q4"
    local yc5 "Q5 (highest income)"
    local yc6 "Missing (ydses_c5 == -9)"

    file write `fh' `"<h3>By ydses_c53 (household non-benefit income quintile)</h3>"' _n
    file write `fh' `"<div class=scroll><table><thead><tr><th>ydses_c53</th><th class=r>N (row)</th><th class=r>High<br><span style=font-weight:400;font-size:10px>n / %</span></th><th class=r>Medium<br><span style=font-weight:400;font-size:10px>n / %</span></th><th class=r>Low<br><span style=font-weight:400;font-size:10px>n / %</span></th></tr></thead><tbody>"' _n

    local nrows = _N
    forvalues i = 1/`nrows' {
        local lv  = ydses_c53[`i']
        local lbl `"`yc`lv''"'
        if `"`lbl'"' == "" local lbl "ydses_c53 = `lv'"
        local nrowtot = string(n_level[`i'], "%9.0fc")

        file write `fh' `"<tr><td>`lbl'</td><td class=r>`nrowtot'</td>"' _n
        foreach cat in 1 2 3 {
            local nv = n`cat'[`i']
            local pv = pct`cat'[`i']
            if missing(`nv') local nv = 0
            if missing(`pv') local pv = 0
            local nvs = string(`nv', "%9.0fc")
            local pvs = string(`pv', "%4.1f")
            if `pv' < 2 {
                file write `fh' `"<td class=r style=background:#fff8e1>`nvs' / `pvs'%</td>"' _n
            }
            else {
                file write `fh' `"<td class=r>`nvs' / `pvs'%</td>"' _n
            }
        }
        file write `fh' "</tr>" _n
    }
    file write `fh' "</tbody></table></div>" _n
    file write `fh' `"<p class=meta>Rows for les_c43 == 4 (Retired) and ydses_c53 == 4 (Q4) are the two levels gologit2 could not identify separately in its "medium" equation. Looking at their Medium column above: both have a large row total (N) and a Medium % well above the &lt;2% highlight threshold - i.e. neither sparsity nor quasi-separation. The explanation lies elsewhere; see the collinearity check directly below.</p>"' _n
}

// FI adaptation (2026-07-27, tiinasav): the cross-tabs above rule out
// sparsity/quasi-separation as the cause of gologit2's identification
// trouble with 4.les_c43/4.ydses_c53 (both have large N, no near-empty
// cell). This sub-section instead tests the multivariate explanation:
// whether these regressors are collinear with the model's OTHER
// covariates (especially age, already captured via dag2/dagsq) - which a
// univariate deh_c3 cross-tab cannot show. Two checks, same sample/filter
// as the gologit2 model itself: (a) Cramer's V, a standardised (0-1)
// association strength for every pair of the model's categorical
// regressors; (b) R-squared from regressing age alone on each categorical
// regressor, testing whether a regressor (especially les_c43) is largely
// just re-expressing age.
file write `fh' `"<h3>Collinearity check among the education model's regressors</h3>"' _n
file write `fh' `"<p class=meta><span class="src-badge src-gen">GENERATED — EDUCATION STATUS - IMPUTATION 2 section</span>Source: <code>diag_edu_model_cramersv.dta</code> / <code>diag_edu_model_age_r2.dta</code>, computed on the gologit2 model's own estimation sample (deh_c3 known, age 16+, not currently in education). Cramer's V ranges 0 (no association) to 1 (perfect association) for a pair of categorical variables; values above roughly 0.3 are highlighted as notably high. The age R-squared is from a simple <code>regress dag i.var</code> for each regressor on its own; a high value means that regressor's categories mostly just re-encode age, which the model already models directly via dag2/dagsq - a likely source of identification trouble for a level like "Retired", whose age profile is narrow.</p>"' _n

local data_path = cond("${dir_data}" != "", "${dir_data}", ///
                  cond("`dir_data'" != "", "`dir_data'", "`work_path'/data"))

display "Section 17 (collinearity): looking for diag_edu_model_cramersv / diag_edu_model_age_r2 in: `data_path'"
if fileexists("`data_path'/diag_edu_model_cramersv.dta") == 0 {
    file write `fh' `"<p class=meta style=color:#c0392b>Missing in <code>`data_path'</code>: <code>diag_edu_model_cramersv.dta</code> — run 02_create_variables_FI.do first.</p>"' _n
    display "Section 17 (collinearity): cramersv file NOT found"
}
else {
    display "Section 17 (collinearity): cramersv file found — loading"
    use "`data_path'/diag_edu_model_cramersv.dta", clear
    gsort -cramers_v

    file write `fh' `"<h4>Pairwise Cramer's V</h4>"' _n
    file write `fh' `"<div class=scroll><table><thead><tr><th>Variable pair</th><th class=r>Cramer's V</th><th class=r>Chi2</th><th class=r>N</th></tr></thead><tbody>"' _n

    local nrows = _N
    forvalues i = 1/`nrows' {
        local pr  = var_pair[`i']
        local vv  = cramers_v[`i']
        local vvs = string(`vv', "%5.3f")
        local c2s = string(chi2_stat[`i'], "%9.1fc")
        local ns  = string(n_obs[`i'], "%9.0fc")

        if `vv' >= 0.3 {
            file write `fh' `"<tr><td>`pr'</td><td class=r style=background:#fff8e1>`vvs'</td><td class=r>`c2s'</td><td class=r>`ns'</td></tr>"' _n
        }
        else {
            file write `fh' `"<tr><td>`pr'</td><td class=r>`vvs'</td><td class=r>`c2s'</td><td class=r>`ns'</td></tr>"' _n
        }
    }
    file write `fh' "</tbody></table></div>" _n
}

if fileexists("`data_path'/diag_edu_model_age_r2.dta") == 0 {
    file write `fh' `"<p class=meta style=color:#c0392b>Missing in <code>`data_path'</code>: <code>diag_edu_model_age_r2.dta</code> — run 02_create_variables_FI.do first.</p>"' _n
    display "Section 17 (collinearity): age_r2 file NOT found"
}
else {
    display "Section 17 (collinearity): age_r2 file found — loading"
    use "`data_path'/diag_edu_model_age_r2.dta", clear
    gsort -r2_with_age

    file write `fh' `"<h4>R-squared from regressing age (dag) on each regressor alone</h4>"' _n
    file write `fh' `"<div class=scroll><table><thead><tr><th>Regressor</th><th class=r>R-squared with age</th></tr></thead><tbody>"' _n

    local nrows = _N
    forvalues i = 1/`nrows' {
        local vn  = var_name[`i']
        local rv  = r2_with_age[`i']
        local rvs = string(`rv', "%5.3f")

        if `rv' >= 0.3 {
            file write `fh' `"<tr><td>`vn'</td><td class=r style=background:#fff8e1>`rvs'</td></tr>"' _n
        }
        else {
            file write `fh' `"<tr><td>`vn'</td><td class=r>`rvs'</td></tr>"' _n
        }
    }
    file write `fh' "</tbody></table></div>" _n
}

// FI adaptation (2026-07-27, tiinasav): added at the user's request for a
// fuller walkthrough of the education (deh_c3) imputation pipeline
// alongside the diagnostics already built for it (Table 17 above).
file write `fh' `"<h2 id=t18>Table 18: Education (deh_c3) construction and imputation pipeline<span class=fi-only-badge>FI only — country filter does not apply</span></h2>"' _n
file write `fh' `"<p class=meta><span class="src-badge src-gen">GENERATED — EDUCATIONAL ATTAINMENT / EDUCATION STATUS - IMPUTATION 2 sections</span>All sub-tables below are diag_*.dta files saved by 02_create_variables_FI.do, not raw EU-SILC data.</p>"' _n
file write `fh' `"<p class=meta><b>How deh_c3 (education: high/medium/low) is built, in order, all in 02_create_variables_FI.do:</b></p>"' _n
file write `fh' `"<ol class=meta><li><b>Raw construction:</b> <code>deh_c3</code> is coded from EU-SILC's own education variable (<code>pe040</code> 2005-2020, <code>pe041</code> 2021-2023) into 3 categories, with a few percent left missing (<code>-9</code>) where neither variable has a usable answer. Anyone below the school-leaving age is set to "low" by assumption (still in initial education).</li>"' _n
file write `fh' `"<li><b>Pass 1 - <code>imp_deh_mono</code> (own panel history):</b> fills gaps using the SAME person's OTHER survey waves, exploiting that education is (near enough) monotonic over a lifetime - once "high", always "high" going forward; carried across waves where the person's student/non-student status doesn't change. This resolves most missing cases without needing any model, and does not draw on other people's data at all.</li>"' _n
file write `fh' `"<li><b>Missingness check (IPW):</b> before the model-based pass, a separate logit predicts who is STILL missing education (<code>missing_edu</code>) after Pass 1, from demographics/activity status/income/year - used to build an inverse-probability weight (<code>ipw</code>) so the education model below isn't just fit on whoever happens to answer, but reweighted to better represent the (systematically different) profile of people who tend to have missing education.</li>"' _n
file write `fh' `"<li><b>Pass 2 - <code>gologit2</code> model (last resort):</b> for people STILL missing education in every one of their waves, there is no personal history left to draw on, so education is predicted from other observed characteristics (sex, age, region, activity status, education-exit timing, partnership, income quintile, survey year) and a category is randomly drawn from the model's predicted probabilities (<code>imp_deh_pred</code>) - not just the most likely one, to preserve realistic variation. This prediction is then combined with any partial panel information via monotonicity-capping logic (<code>imp_deh_all</code>) before filling the remaining gaps.</li>"' _n
file write `fh' `"<li><b>Final:</b> <code>deh_c3</code> = observed, OR Pass 1 (<code>imp_deh_mono</code>), OR Pass 2 (<code>imp_deh_all</code>) - see the resolution breakdown below for exactly how much of the final variable comes from each stage.</li></ol>"' _n

local data_path = cond("${dir_data}" != "", "${dir_data}", ///
                  cond("`dir_data'" != "", "`dir_data'", "`work_path'/data"))

* --- Sub-table: distribution across stages (Raw / Pass 1 / Pass 2 final) ---
// FI adaptation (2026-07-27, tiinasav): restructured from a single Raw-vs-
// Pass-1 table into a combined Raw/Pass 1/Pass 2 (final) table (grouped
// columns, like Table 14's Raw/Capped/Imputed age table), and added the
// "Missing" category so gaps are directly visible at every stage, not just
// implied by comparing category totals.
file write `fh' `"<h3>Education (deh_c3) distribution: Raw, Pass 1, Pass 2 (final)</h3>"' _n
file write `fh' `"<p class=meta><span class="src-badge src-gen">GENERATED — EDUCATIONAL ATTAINMENT / EDUCATION STATUS - IMPUTATION 2 sections</span>Source: <code>diag_edu_dist_raw_pass1.dta</code> / <code>diag_edu_dist_final.dta</code>. Numeric version of Figures 8/9 above, extended with the "Missing" category and the Pass 2 (final) stage. <b>Raw</b> = deh_c3 as constructed from pe040/pe041, before any imputation - this is the same thing as "Observed" in Figures 8/9. <b>Pass 1</b> = after <code>imp_deh_mono</code> (own panel history). <b>Pass 2 (final)</b> = the fully finalized deh_c3 used downstream. Missing should shrink to 0 by Pass 2 in every row (highlighted if not).</p>"' _n
// FI adaptation (2026-07-28, tiinasav): %/n toggle, same pattern as Table 7.
file write `fh' `"<div class=filter-bar><label>Show:</label>"' _n
file write `fh' `"<label><input type=radio name=t18edumode value=pct checked onchange="setT18eduMode(this.value)"> %</label>"' _n
file write `fh' `"<label><input type=radio name=t18edumode value=n onchange="setT18eduMode(this.value)"> n</label>"' _n
file write `fh' "</div>" _n

display "Section 18 (edu dist): looking for diag_edu_dist_raw_pass1 / diag_edu_dist_final in: `data_path'"
if fileexists("`data_path'/diag_edu_dist_raw_pass1.dta") == 0 | fileexists("`data_path'/diag_edu_dist_final.dta") == 0 {
    file write `fh' `"<p class=meta style=color:#c0392b>Missing in <code>`data_path'</code>: <code>diag_edu_dist_raw_pass1.dta</code> and/or <code>diag_edu_dist_final.dta</code> — run 02_create_variables_FI.do first.</p>"' _n
    display "Section 18 (edu dist): file(s) NOT found"
}
else {
    display "Section 18 (edu dist): files found — loading"
    use "`data_path'/diag_edu_dist_raw_pass1.dta", clear
    tempfile t_rawpass1
    save `t_rawpass1'

    use "`data_path'/diag_edu_dist_final.dta", clear
    tempfile t_edufinal
    save `t_edufinal'

    use `t_rawpass1', clear
    merge 1:1 sample deh_cat using `t_edufinal', nogen

    gen byte sort_ord = cond(sample == "full", 1, 2)
    sort sort_ord deh_cat

    file write `fh' `"<div id=t18eduwrap class="scroll t18edu-mode-pct"><table><thead><tr><th>Sample</th><th>Education</th><th class=r>Raw</th><th class=r>Pass 1</th><th class=r>Pass 2 (final)</th></tr></thead><tbody>"' _n

    local nrows = _N
    forvalues i = 1/`nrows' {
        local samp = cond(sample[`i'] == "full", "Full sample", "Ages 17-29")
        local cat  = deh_cat[`i']
        if `cat' == 1 local lbl "High"
        if `cat' == 2 local lbl "Medium"
        if `cat' == 3 local lbl "Low"
        if `cat' == 9 local lbl "Missing"

        local nobss = string(n_obs[`i'],   "%9.0fc")
        local pobss = string(pct_obs[`i'], "%4.1f")
        local nimps = string(n_imp[`i'],   "%9.0fc")
        local pimps = string(pct_imp[`i'], "%4.1f")
        local nfins = string(n_final[`i'], "%9.0fc")
        local pfins = string(pct_final[`i'], "%4.1f")

        file write `fh' "<tr><td>`samp'</td><td>`lbl'</td>" _n
        file write `fh' `"<td class=r><span class=v-pct>`pobss'%</span><span class=v-n>`nobss'</span></td>"' _n
        file write `fh' `"<td class=r><span class=v-pct>`pimps'%</span><span class=v-n>`nimps'</span></td>"' _n
        if `cat' == 9 & n_final[`i'] > 0 {
            file write `fh' `"<td class=r style=background:#fff8e1><span class=v-pct>`pfins'%</span><span class=v-n>`nfins'</span></td></tr>"' _n
        }
        else {
            file write `fh' `"<td class=r><span class=v-pct>`pfins'%</span><span class=v-n>`nfins'</span></td></tr>"' _n
        }
    }
    file write `fh' "</tbody></table></div>" _n
}

* --- Sub-table: missingness by year, Raw / Pass 1 / Pass 2 (final) ---
// FI adaptation (2026-07-27, tiinasav): restructured from a single
// (Pass-1-only) missingness-by-year table into a combined Raw/Pass 1/Pass
// 2 table, so the reader can see at a glance how much each stage reduces
// missingness in a given year, and whether the 2018-2020 pattern below is
// already present in the RAW data or only emerges after Pass 1.
file write `fh' `"<h3>Missing education by survey year: Raw, Pass 1, Pass 2 (final)</h3>"' _n
file write `fh' `"<p class=meta><span class="src-badge src-gen">GENERATED — EDUCATIONAL ATTAINMENT / EDUCATION STATUS - IMPUTATION 2 sections</span>Source: <code>diag_edu_missing_by_year_raw.dta</code> / <code>_pass1.dta</code> / <code>_final.dta</code>. Persons aged 17+, same sample every stage. <b>Open question (flagged 2026-07-27, not yet resolved):</b> the missingness-propensity logit's own survey-year coefficients (estimated on the Pass 1 stage) jump sharply for 2018-2020 in particular (roughly 3.0-3.4, vs close to 0 in 2006-2017, and back down to ~0.9-1.0 in 2021-2024) - Pass 1 rows more than 2&times; the across-year average % are highlighted below. Not yet explained - flagged for manual follow-up (similar in spirit to the 2021-2024 age top-coding jump in Table 14), not assumed to be either a data artifact or a genuine effect. Pass 2 (final) should be ~0% in every year (highlighted if not).</p>"' _n

display "Section 18 (edu missing by year): looking for diag_edu_missing_by_year_raw/_pass1/_final in: `data_path'"
if fileexists("`data_path'/diag_edu_missing_by_year_raw.dta") == 0 | fileexists("`data_path'/diag_edu_missing_by_year_pass1.dta") == 0 | fileexists("`data_path'/diag_edu_missing_by_year_final.dta") == 0 {
    file write `fh' `"<p class=meta style=color:#c0392b>Missing in <code>`data_path'</code>: one or more of <code>diag_edu_missing_by_year_raw.dta</code>, <code>_pass1.dta</code>, <code>_final.dta</code> — run 02_create_variables_FI.do first.</p>"' _n
    display "Section 18 (edu missing by year): file(s) NOT found"
}
else {
    display "Section 18 (edu missing by year): files found — loading"
    use "`data_path'/diag_edu_missing_by_year_raw.dta", clear
    rename n_missing n_missing_raw
    rename n_obs n_obs_raw
    rename pct_missing pct_missing_raw
    tempfile t_missraw
    save `t_missraw'

    use "`data_path'/diag_edu_missing_by_year_pass1.dta", clear
    rename n_missing n_missing_pass1
    rename n_obs n_obs_pass1
    rename pct_missing pct_missing_pass1
    tempfile t_misspass1
    save `t_misspass1'

    use "`data_path'/diag_edu_missing_by_year_final.dta", clear
    rename n_missing n_missing_final
    rename n_obs n_obs_final
    rename pct_missing pct_missing_final
    tempfile t_missfinal
    save `t_missfinal'

    use `t_missraw', clear
    merge 1:1 swv using `t_misspass1', nogen
    merge 1:1 swv using `t_missfinal', nogen
    sort swv

    quietly summarize pct_missing_pass1
    local avg_pctmiss = r(mean)

    file write `fh' `"<div class=scroll><table><thead><tr><th rowspan=2>Year</th><th rowspan=2>N obs</th><th colspan=2>Raw</th><th colspan=2>Pass 1</th><th colspan=2>Pass 2 (final)</th></tr>"' _n
    file write `fh' `"<tr><th class=r>N miss</th><th class=r>%</th><th class=r>N miss</th><th class=r>%</th><th class=r>N miss</th><th class=r>%</th></tr></thead><tbody>"' _n

    local nrows = _N
    forvalues i = 1/`nrows' {
        local yr_i    = string(swv[`i'])
        local nobss   = string(n_obs_raw[`i'], "%9.0fc")
        local nmissr  = string(n_missing_raw[`i'],   "%9.0fc")
        local pmissr  = string(pct_missing_raw[`i'], "%4.1f")
        local nmissp  = string(n_missing_pass1[`i'],   "%9.0fc")
        local pmissp  = string(pct_missing_pass1[`i'], "%4.1f")
        local nmissf  = string(n_missing_final[`i'],   "%9.0fc")
        local pmissf  = string(pct_missing_final[`i'], "%4.1f")

        file write `fh' "<tr><td>`yr_i'</td><td class=r>`nobss'</td>" _n
        file write `fh' `"<td class=r>`nmissr'</td><td class=r>`pmissr'%</td>"' _n
        if pct_missing_pass1[`i'] > 2 * `avg_pctmiss' {
            file write `fh' `"<td class=r style=background:#fff8e1>`nmissp'</td><td class=r style=background:#fff8e1>`pmissp'%</td>"' _n
        }
        else {
            file write `fh' `"<td class=r>`nmissp'</td><td class=r>`pmissp'%</td>"' _n
        }
        if n_missing_final[`i'] > 0 {
            file write `fh' `"<td class=r style=background:#fff8e1>`nmissf'</td><td class=r style=background:#fff8e1>`pmissf'%</td></tr>"' _n
        }
        else {
            file write `fh' `"<td class=r>`nmissf'</td><td class=r>`pmissf'%</td></tr>"' _n
        }
    }
    file write `fh' "</tbody></table></div>" _n
}

* --- Sub-table: resolution breakdown ---
file write `fh' `"<h3>Resolution breakdown: where the final deh_c3 comes from</h3>"' _n
file write `fh' `"<p class=meta><span class="src-badge src-gen">GENERATED — EDUCATION STATUS - IMPUTATION 2 section</span>Source: <code>diag_deh_resolution.dta</code>. <b>Observed</b> = never missing. <b>Imputed (Pass 1, own history)</b> = resolved by <code>imp_deh_mono</code> - no model involved. <b>Imputed (Pass 2, gologit2)</b> = still missing in every wave, resolved by the regression-based model (<code>imp_deh_all</code>/<code>imp_deh_pred</code>). <b>Unresolved</b> should be 0 - a non-zero count here would mean some observations reach the end of 02_create_variables_FI.do with education still missing.</p>"' _n
display "Section 18 (edu resolution): looking for diag_deh_resolution in: `data_path'"
if fileexists("`data_path'/diag_deh_resolution.dta") == 0 {
    file write `fh' `"<p class=meta style=color:#c0392b>File not found in <code>`data_path'</code> — run 02_create_variables_FI.do first.</p>"' _n
    display "Section 18 (edu resolution): file NOT found"
}
else {
    display "Section 18 (edu resolution): file found — loading"
    use "`data_path'/diag_deh_resolution.dta", clear
    sort deh_stage

    file write `fh' `"<div class=scroll><table><thead><tr><th>Stage</th><th class=r>N</th><th class=r>%</th></tr></thead><tbody>"' _n

    local nrows = _N
    forvalues i = 1/`nrows' {
        local st = deh_stage[`i']
        if `st' == 1 local lbl "Observed"
        if `st' == 2 local lbl "Imputed (Pass 1, own history)"
        if `st' == 3 local lbl "Imputed (Pass 2, gologit2)"
        if `st' == 4 local lbl "Unresolved"

        local nn  = string(n[`i'], "%9.0fc")
        local pct = string(pct[`i'], "%4.1f")

        if `st' == 4 & n[`i'] > 0 {
            file write `fh' `"<tr><td>`lbl'</td><td class=r>`nn'</td><td class=r style=background:#fff8e1>`pct'%</td></tr>"' _n
        }
        else {
            file write `fh' `"<tr><td>`lbl'</td><td class=r>`nn'</td><td class=r>`pct'%</td></tr>"' _n
        }
    }
    file write `fh' "</tbody></table></div>" _n
}

* --- Sub-table: education-level distribution by survey year (Pass 2, final) ---
// FI adaptation (2026-09-02, tiinasav): added at the user's request, to see
// whether the deh_c3 mix has trended over the panel - directly informs
// whether align_educLevel.xlsx (currently a flat, unsourced 25%/16%
// High/Low target copied from PL/HU) should instead use a genuinely
// time-varying target for FI. See Figure 19 below for the same data as a
// line chart (align1645 sample only).
// FI adaptation (2026-09-03, tiinasav): added Align 16-45 Male/Female
// column groups alongside the existing pooled Align 16-45 group (source
// data now includes align1645_male/align1645_female - see
// 02_create_variables_FI.do) - a gender gap in educational attainment is
// expected per external sources, and align_educLevel.xlsx needs separate
// Male/Female series to match its own existing schema (see e.g.
// input/PL/align_educLevel.xlsx's "Year / Gender, Male, Female" columns).
file write `fh' `"<h3>Education-level distribution by survey year (Pass 2, final)</h3>"' _n
file write `fh' `"<p class=meta><span class="src-badge src-gen">GENERATED — EDUCATIONAL ATTAINMENT / EDUCATION STATUS - IMPUTATION 2 sections</span>Source: <code>diag_edu_dist_by_year_final.dta</code>. Five samples shown side by side: <b>Full</b> (age &gt; 16), <b>Young</b> (17-29, same filter as Table 17's "young" row), <b>Align 16-45</b> pooled, <b>Align 16-45 Male</b> and <b>Align 16-45 Female</b> (the exact age band <code>SimPathsModel.java</code> uses for its High/Low education-share alignment target, i.e. the population <code>align_educLevel.xlsx</code> is meant to describe, split by sex to feed that file's separate Male/Female columns). Percentages are of non-missing <code>deh_c3</code> only; Pass 2 should leave ~0% missing (see the table above), so each sample's three columns should sum to ~100% in every row.</p>"' _n

display "Section 18 (edu dist by year): looking for diag_edu_dist_by_year_final in: `data_path'"
if fileexists("`data_path'/diag_edu_dist_by_year_final.dta") == 0 {
    file write `fh' `"<p class=meta style=color:#c0392b>File not found in <code>`data_path'</code> — run 02_create_variables_FI.do first.</p>"' _n
    display "Section 18 (edu dist by year): file NOT found"
}
else {
    display "Section 18 (edu dist by year): file found — loading"
    use "`data_path'/diag_edu_dist_by_year_final.dta", clear
    sort swv

    file write `fh' `"<div class=scroll><table><thead><tr><th rowspan=2>Year</th><th colspan=3>Full (17+)</th><th colspan=3>Young (17-29)</th><th colspan=3>Align 16-45</th><th colspan=3>Align 16-45 Male</th><th colspan=3>Align 16-45 Female</th></tr>"' _n
    file write `fh' `"<tr><th class=r>High</th><th class=r>Medium</th><th class=r>Low</th><th class=r>High</th><th class=r>Medium</th><th class=r>Low</th><th class=r>High</th><th class=r>Medium</th><th class=r>Low</th><th class=r>High</th><th class=r>Medium</th><th class=r>Low</th><th class=r>High</th><th class=r>Medium</th><th class=r>Low</th></tr></thead><tbody>"' _n

    local nrows = _N
    forvalues i = 1/`nrows' {
        local yr_i    = string(swv[`i'])
        local full_h  = string(pct_full_high[`i'],      "%4.1f")
        local full_m  = string(pct_full_medium[`i'],    "%4.1f")
        local full_l  = string(pct_full_low[`i'],       "%4.1f")
        local young_h = string(pct_young_high[`i'],     "%4.1f")
        local young_m = string(pct_young_medium[`i'],   "%4.1f")
        local young_l = string(pct_young_low[`i'],      "%4.1f")
        local algn_h  = string(pct_align1645_high[`i'],   "%4.1f")
        local algn_m  = string(pct_align1645_medium[`i'], "%4.1f")
        local algn_l  = string(pct_align1645_low[`i'],    "%4.1f")
        local algnm_h = string(pct_align1645_male_high[`i'],     "%4.1f")
        local algnm_m = string(pct_align1645_male_medium[`i'],   "%4.1f")
        local algnm_l = string(pct_align1645_male_low[`i'],      "%4.1f")
        local algnf_h = string(pct_align1645_female_high[`i'],   "%4.1f")
        local algnf_m = string(pct_align1645_female_medium[`i'], "%4.1f")
        local algnf_l = string(pct_align1645_female_low[`i'],    "%4.1f")

        file write `fh' "<tr><td>`yr_i'</td>" _n
        file write `fh' `"<td class=r>`full_h'%</td><td class=r>`full_m'%</td><td class=r>`full_l'%</td>"' _n
        file write `fh' `"<td class=r>`young_h'%</td><td class=r>`young_m'%</td><td class=r>`young_l'%</td>"' _n
        file write `fh' `"<td class=r>`algn_h'%</td><td class=r>`algn_m'%</td><td class=r>`algn_l'%</td>"' _n
        file write `fh' `"<td class=r>`algnm_h'%</td><td class=r>`algnm_m'%</td><td class=r>`algnm_l'%</td>"' _n
        file write `fh' `"<td class=r>`algnf_h'%</td><td class=r>`algnf_m'%</td><td class=r>`algnf_l'%</td></tr>"' _n
    }
    file write `fh' "</tbody></table></div>" _n
}

* --- Sub-table: counts of newly-graduated ("vastavalmistuneet") by year and sex ---
// FI adaptation (2026-09-04, tiinasav): added at the user's request,
// directly after the table above. SimPathsModel.java's own education-
// level alignment (educationLevelAlignment(), person.isToLeaveSchool())
// targets only the annual FLOW of 16-45-year-olds leaving their initial
// education spell, not the whole 16-45 STOCK the table above measures.
// This shows the raw counts behind that flow, to check whether it is
// large enough per year/sex/level to build align_educLevel.xlsx from
// directly, or whether the stock-based table above remains the more
// practical proxy. Source: diag_edu_newgrads_by_year.dta, saved by
// 02_create_variables_FI.do (newgrad = ded==0 & l.ded==1).
file write `fh' `"<h3>Counts of newly-graduated (vastavalmistuneet) by survey year</h3>"' _n
file write `fh' `"<p class=meta><span class="src-badge src-gen">GENERATED — EDUCATIONAL ATTAINMENT / EDUCATION STATUS - IMPUTATION 2 sections</span>Source: <code>diag_edu_newgrads_by_year.dta</code>. Raw counts (not %) of people aged 16-45 who just left their initial education spell that wave (<code>ded==0 &amp; l.ded==1</code>), by resulting <code>deh_c3</code> level and sex. This is the actual population <code>SimPathsModel.java</code>'s <code>educationLevelAlignment()</code> targets (<code>person.isToLeaveSchool()</code>) - a narrower annual FLOW, not the 16-45 STOCK shown in the table above.</p>"' _n

display "Section 18c (newgrad counts): looking for diag_edu_newgrads_by_year in: `data_path'"
if fileexists("`data_path'/diag_edu_newgrads_by_year.dta") == 0 {
    file write `fh' `"<p class=meta style=color:#c0392b>File not found in <code>`data_path'</code> — run 02_create_variables_FI.do first.</p>"' _n
    display "Section 18c (newgrad counts): file NOT found"
}
else {
    display "Section 18c (newgrad counts): file found — loading"
    use "`data_path'/diag_edu_newgrads_by_year.dta", clear
    sort swv

    file write `fh' `"<div class=scroll><table><thead><tr><th rowspan=2>Year</th><th colspan=4>Male</th><th colspan=4>Female</th></tr>"' _n
    file write `fh' `"<tr><th class=r>High</th><th class=r>Medium</th><th class=r>Low</th><th class=r>Total</th><th class=r>High</th><th class=r>Medium</th><th class=r>Low</th><th class=r>Total</th></tr></thead><tbody>"' _n

    local nrows = _N
    forvalues i = 1/`nrows' {
        local yr_i   = string(swv[`i'])
        local m_h    = string(n_male_high[`i'],     "%9.0fc")
        local m_m    = string(n_male_medium[`i'],   "%9.0fc")
        local m_l    = string(n_male_low[`i'],      "%9.0fc")
        local m_t    = string(n_male_total[`i'],    "%9.0fc")
        local f_h    = string(n_female_high[`i'],   "%9.0fc")
        local f_m    = string(n_female_medium[`i'], "%9.0fc")
        local f_l    = string(n_female_low[`i'],    "%9.0fc")
        local f_t    = string(n_female_total[`i'],  "%9.0fc")

        file write `fh' "<tr><td>`yr_i'</td>" _n
        file write `fh' `"<td class=r>`m_h'</td><td class=r>`m_m'</td><td class=r>`m_l'</td><td class=r><b>`m_t'</b></td>"' _n
        file write `fh' `"<td class=r>`f_h'</td><td class=r>`f_m'</td><td class=r>`f_l'</td><td class=r><b>`f_t'</b></td></tr>"' _n
    }
    file write `fh' "</tbody></table></div>" _n
}

// FI adaptation (2026-07-27, tiinasav): added at the user's request,
// following on from Table 16's PX040 finding - directly answers "what
// happens to health status for people who are not that year's interview
// respondent?"
file write `fh' `"<h2 id=t19>Table 19: Health status (dhe) imputation: not applicable, observed, and imputed<span class=fi-only-badge>FI only — country filter does not apply</span></h2>"' _n
// FI adaptation (2026-07-28, tiinasav): compact colour-badge legend before
// the prose - one badge per pipeline stage, coloured to match this table's
// own column groups below, short plain-language label with its underlying
// code in parentheses.
file write `fh' `"<p><span class=stage-badge style="background:#f3f4f6;color:#374151">Not applicable</span> (<code>dhe = -9</code>)&nbsp;&nbsp;<span class=stage-badge style="background:#ecfdf5;color:#15803d">Observed</span> (<code>ph010</code>)&nbsp;&nbsp;<span class=stage-badge style="background:#f5f3ff;color:#6d28d9">Imputed</span> (<code>gologit2</code>)</p>"' _n
file write `fh' `"<p class=meta><span class="src-badge src-gen">GENERATED — HEALTH STATUS section</span>Source: <code>diag_dhe_resolution_by_year.dta</code> saved by 02_create_variables_FI.do. <b>Not applicable</b> = children under 16 - ph010 (the underlying question) is never asked of them, so <code>dhe</code> is set to -9 (no observation or imputation attempted). <b>Observed</b> = this person WAS that year's selected/interviewed respondent (Table 16's "Interviewed" group) - <code>dhe</code> comes directly from their own <code>ph010</code> answer. <b>Imputed</b> = adult, NOT selected that year (Table 16's "Not interviewed (proxy)" group) - <code>dhe</code> is STOCHASTICALLY predicted from sex/age/region/survey year via a generalized ordered logit (<code>gologit2</code>), with a category randomly drawn from the model's predicted probabilities (not just the most likely one, to preserve realistic variation) - the same technique used for the education (<code>deh_c3</code>) Pass 2 model in Table 18. Mean dhe (1=Poor...5=Excellent) is shown for Observed/Imputed only - not applicable for the Not-applicable row, since -9 there is a sentinel, not a real score.</p>"' _n

local data_path = cond("${dir_data}" != "", "${dir_data}", ///
                  cond("`dir_data'" != "", "`dir_data'", "`work_path'/data"))
display "Section 19: looking for diag_dhe_resolution_by_year in: `data_path'"
if fileexists("`data_path'/diag_dhe_resolution_by_year.dta") == 0 {
    file write `fh' `"<p class=meta style=color:#c0392b>File not found in <code>`data_path'</code> — run 02_create_variables_FI.do first.</p>"' _n
    display "Section 19: file NOT found"
}
else {
    display "Section 19: file found — loading"
    use "`data_path'/diag_dhe_resolution_by_year.dta", clear
    reshape wide n mean_dhe, i(swv) j(dhe_stage)
    sort swv

    file write `fh' `"<div class=scroll><table><thead><tr><th rowspan=2>Year</th><th class="grp-na grp-start">Not applicable</th><th colspan=2 class="grp-int grp-start">Observed</th><th colspan=2 class="grp-imp grp-start">Imputed</th></tr>"' _n
    file write `fh' `"<tr><th class="r grp-na grp-start">N</th><th class="r grp-int grp-start">N</th><th class="r grp-int">Mean dhe</th><th class="r grp-imp grp-start">N</th><th class="r grp-imp">Mean dhe</th></tr></thead><tbody>"' _n

    local nrows = _N
    forvalues i = 1/`nrows' {
        local yr_i = string(swv[`i'])
        local n1s  = string(n1[`i'], "%9.0fc")
        local n2s  = string(n2[`i'], "%9.0fc")
        local n3s  = string(n3[`i'], "%9.0fc")
        local m2s  = string(mean_dhe2[`i'], "%4.2f")
        local m3s  = string(mean_dhe3[`i'], "%4.2f")

        file write `fh' `"<tr><td>`yr_i'</td><td class="r grp-na grp-start">`n1s'</td><td class="r grp-int grp-start">`n2s'</td><td class="r grp-int">`m2s'</td><td class="r grp-imp grp-start">`n3s'</td><td class="r grp-imp">`m3s'</td></tr>"' _n
    }
    file write `fh' "</tbody></table></div>" _n
}

// FI adaptation (2026-10-19, tiinasav): Table 19b (moved here from the end
// of the report on 2026-10-19, next to the other health tables) - observed
// vs imputed dhe by sex and broad age group, for the basic imputation used
// downstream and the socio-economic alternative (diagnostic only); both from
// 02_create_variables_FI.do (diag_dhe_imp_vs_obs_sex_age.dta and its figure).
file write `fh' `"<h2 id=t19b>Table 19b: Imputed vs observed health (<code>dhe</code>) by sex and age group<span class=fi-only-badge>FI only — country filter does not apply</span></h2>"' _n
file write `fh' `"<p class=meta><span class="src-badge src-gen">GENERATED — HEALTH STATUS section</span>Source: <code>diag_dhe_imp_vs_obs_sex_age.dta</code> saved by 02_create_variables_FI.do. Persons 16+, survey years from <code>first_sim_year</code> − 1 onward (the data-construction sample), unweighted. <b>Observed</b> = selected respondent's own PH010. <b>Imputed, basic</b> = the imputation actually used (gologit2 on sex, age, age², region and year, category drawn from the predicted probabilities with a uniform random number; PL original). <b>Imputed, socio-economic</b> = a diagnostic alternative that adds education, activity status, household income quintile and household type (ordered logit, same draw); stored as <code>dhe_imp_ses</code> but not carried to the starting population. Mean dhe on 1 = Poor ... 5 = Excellent with 95% CI; p from a two-sample z test of each imputation minus observed. The tests ignore household clustering and the imputation draw, so CIs are somewhat too narrow. Imputed values are used in the starting population but dropped from H1 estimation (<code>flag_dhe_imp == 0</code>).</p>"' _n
if fileexists("`data_path'/diag_dhe_imp_vs_obs_sex_age.dta") == 0 {
    file write `fh' `"<p class=meta style=color:#c0392b>File not found in <code>`data_path'</code> — run 02_create_variables_FI.do first.</p>"' _n
}
else {
    use "`data_path'/diag_dhe_imp_vs_obs_sex_age.dta", clear
    sort dgn age_grp
    capture confirm variable r2_basic r2_ses n_basic n_ses
    if _rc == 0 {
        local r2b = string(r2_basic[1], "%5.3f")
        local r2s = string(r2_ses[1], "%5.3f")
        local nb  = string(n_basic[1], "%12.0fc")
        local ns  = string(n_ses[1], "%12.0fc")
        file write `fh' `"<p class=meta>Model fit on the observed respondents (pseudo-R², N): basic `r2b' (N = `nb'); socio-economic `r2s' (N = `ns').</p>"' _n
    }
    file write `fh' `"<div class=scroll><table><thead><tr><th rowspan=2>Sex</th><th rowspan=2>Age group</th><th colspan=2>Observed</th><th colspan=4>Imputed, basic (used)</th><th colspan=3>Imputed, socio-economic (diagnostic)</th></tr>"' _n
    file write `fh' `"<tr><th class=r>N</th><th class=r>Mean [95% CI]</th><th class=r>N</th><th class=r>Mean [95% CI]</th><th class=r>Difference</th><th class=r>p</th><th class=r>Mean [95% CI]</th><th class=r>Difference</th><th class=r>p</th></tr></thead><tbody>"' _n
    local N = _N
    forvalues i = 1/`N' {
        local sx = cond(dgn[`i'] == 1, "Men", "Women")
        local ag : label (age_grp) `=age_grp[`i']'
        local n0 = string(n0[`i'], "%9.0fc")
        local n1 = string(n1[`i'], "%9.0fc")
        forvalues k = 0/2 {
            local c`k' = string(m`k'[`i'], "%4.2f") + " [" + string(lo`k'[`i'], "%4.2f") + ", " + string(hi`k'[`i'], "%4.2f") + "]"
        }
        forvalues k = 1/2 {
            local df`k' = string(diff`k'[`i'], "%5.2f")
            local pp`k' = cond(p`k'[`i'] < 0.001, "&lt;0.001", string(p`k'[`i'], "%5.3f"))
        }
        file write `fh' `"<tr><td>`sx'</td><td>`ag'</td><td class=r>`n0'</td><td class=r>`c0'</td><td class=r>`n1'</td><td class=r>`c1'</td><td class=r>`df1'</td><td class=r>`pp1'</td><td class=r>`c2'</td><td class=r>`df2'</td><td class=r>`pp2'</td></tr>"' _n
    }
    file write `fh' "</tbody></table></div>" _n
}
if fileexists("`graphs_path'/02_dhe_imp_vs_obs_sex_age.png") {
    file write `fh' `"<figure><img src="graphs/02_dhe_imp_vs_obs_sex_age.png"><figcaption>Mean dhe by sex and age group, 95% CI: observed (navy), basic imputation used downstream (red, p-values above), socio-economic alternative (green, p-values below). See Table 19b.</figcaption></figure>"' _n
}
else {
    file write `fh' `"<p class=meta style=color:#c0392b>Missing: <code>02_dhe_imp_vs_obs_sex_age.png</code> in `graphs_path' — run 02_create_variables_FI.do first.</p>"' _n
}

// FI adaptation (2026-07-27, tiinasav): added at the user's request to
// close a gap identified in a full-report audit - retirement, hours-of-
// work, disability, unemployment, and wage-imputation flags were computed
// throughout 02_create_variables_FI.do but written ONLY to
// flag_descriptives.xlsx (never surfaced in the HTML report).
file write `fh' `"<h2 id=t20>Table 20: Model assumption/consistency flags<span class=fi-only-badge>FI only — country filter does not apply</span></h2>"' _n
file write `fh' `"<p class=meta><span class="src-badge src-gen">GENERATED — aggregated across the whole script, consolidated in CREATE ASSUMPTION DESCRIPTIVES section</span>Source: <code>diag_assumption_flags.dta</code> saved by 02_create_variables_FI.do. These flags mark where the pipeline overrode a reported value to enforce a modelling assumption (e.g. retirement as an absorbing state, activity status consistent with hours worked) or imputed a missing one. Previously written only to <code>flag_descriptives.xlsx</code>, not shown anywhere in this report - consolidated here. % is of that flag's own sample (see "Sample" column), matching the base <code>tab flag_X if &lt;sample&gt;</code> would itself use (non-missing flag values within that sample), not of the full dataset. Two rows present in the Excel version ("Age imputed using deductive logic"/"regression model") are excluded here - a labelling bug: they tabulate <code>flag_deh_imp_mono</code>/<code>flag_deh_imp_reg</code>, the EDUCATION flags already listed below under their correct label, mislabelled as "Age" (there is no separate age-specific flag by that name).</p>"' _n

local data_path = cond("${dir_data}" != "", "${dir_data}", ///
                  cond("`dir_data'" != "", "`dir_data'", "`work_path'/data"))
display "Section 20: looking for diag_assumption_flags in: `data_path'"
if fileexists("`data_path'/diag_assumption_flags.dta") == 0 {
    file write `fh' `"<p class=meta style=color:#c0392b>File not found in <code>`data_path'</code> — run 02_create_variables_FI.do first.</p>"' _n
    display "Section 20: file NOT found"
}
else {
    display "Section 20: file found — loading"
    use "`data_path'/diag_assumption_flags.dta", clear

    file write `fh' `"<div class=scroll><table><thead><tr><th>Flag</th><th>Sample</th><th class=r>N flagged</th><th class=r>N total</th><th class=r>%</th></tr></thead><tbody>"' _n

    local nrows = _N
    forvalues i = 1/`nrows' {
        local desc  = flag_desc[`i']
        local samp  = sample_desc[`i']
        local nf    = string(n_flag[`i'],  "%9.0fc")
        local nt    = string(n_total[`i'], "%9.0fc")
        local pct   = string(pct_flag[`i'], "%5.2f")

        if pct_flag[`i'] >= 10 {
            file write `fh' `"<tr><td>`desc'</td><td>`samp'</td><td class=r>`nf'</td><td class=r>`nt'</td><td class=r style=background:#fff8e1>`pct'%</td></tr>"' _n
        }
        else {
            file write `fh' `"<tr><td>`desc'</td><td>`samp'</td><td class=r>`nf'</td><td class=r>`nt'</td><td class=r>`pct'%</td></tr>"' _n
        }
    }
    file write `fh' "</tbody></table></div>" _n
}

// FI adaptation (2026-07-27, tiinasav): added to close the "wages" gap
// from the report-coverage audit - obs_earnings_hourly is resolved
// directly, via panel-based uprating, or via hot-deck, with no diagnostic
// anywhere previously despite wages driving labour-supply decisions.
file write `fh' `"<h2 id=t21>Table 21: Real hourly wage (obs_earnings_hourly) resolution<span class=fi-only-badge>FI only — country filter does not apply</span></h2>"' _n
// FI adaptation (2026-07-28, tiinasav): compact colour-badge legend before
// the prose - one badge per pipeline stage, coloured to match this table's
// own column groups below, short plain-language label with its underlying
// code in parentheses.
// FI adaptation (2026-12-04, tiinasav): 4.33 -> 4.348 here and in the next
// paragraph, 00A's weeks_per_month that 02 now uses (365.25 / (7 * 12)).
file write `fh' `"<p><span class=stage-badge style="background:#ecfdf5;color:#15803d">Observed</span> (<code>yplgrs_mnth/(lhw&times;4.348)</code>)&nbsp;&nbsp;<span class=stage-badge style="background:#fff7ed;color:#c2410c">Panel-imputed</span> (<code>flag_wage_imp_panel</code>)&nbsp;&nbsp;<span class=stage-badge style="background:#f5f3ff;color:#6d28d9">Hot-deck</span> (<code>flag_wage_hotdeck</code>)</p>"' _n
file write `fh' `"<p class=meta><span class="src-badge src-gen">GENERATED — REAL HOURLY WAGES section</span>Source: <code>diag_wage_resolution_by_year.dta</code> saved by 02_create_variables_FI.do. Sample: employed persons (<code>les_c3==1</code>) only. <b>Observed</b> = computed directly from reported labour income and hours (neither flag below fires). <b>Panel-imputed</b> = <code>flag_wage_imp_panel</code> - an adjacent panel wave's wage grown/deflated forward or back by that year's average-wage-growth/CPI ratio. <b>Hot-deck</b> = <code>flag_wage_hotdeck</code> - a randomly drawn donor's wage from the same age-band &times; region &times; sex &times; year stratum. The two imputation flags are mutually exclusive by construction (hot-deck only fires on what panel-imputation could not resolve).</p>"' _n
file write `fh' `"<p class=meta style=color:#b45309><b>Why Observed's N is 0 in the last survey year:</b> <code>obs_earnings_hourly</code> is computed as <code>F1.yplgrs_mnth/(lhw&times;4.348)</code> - the FORWARD (next-wave) value of monthly earnings, not the current wave's own value. This is deliberate: EU-SILC's income variables report on the PREVIOUS calendar year (survey wave t asks about income in calendar year t&minus;1), so pulling the NEXT wave's reported income is what actually lines up with THIS wave's own calendar year and hours. For the panel's last available survey year, there is no next wave to pull from, so <code>F1.yplgrs_mnth</code> is missing for every employed person that year, making Observed's N exactly 0 - not a data problem, just the panel's own edge. Those observations all fall through to Panel-imputed instead (visibly the year with the largest Panel-imputed N), and any it still cannot resolve fall further to Hot-deck.</p>"' _n

display "Section 21: looking for diag_wage_resolution_by_year in: `data_path'"
if fileexists("`data_path'/diag_wage_resolution_by_year.dta") == 0 {
    file write `fh' `"<p class=meta style=color:#c0392b>File not found in <code>`data_path'</code> — run 02_create_variables_FI.do first.</p>"' _n
    display "Section 21: file NOT found"
}
else {
    display "Section 21: file found — loading"
    use "`data_path'/diag_wage_resolution_by_year.dta", clear
    reshape wide n mean_wage sd_wage, i(swv) j(wage_stage)
    sort swv

    file write `fh' `"<div class=scroll><table><thead><tr><th rowspan=2>Year</th><th colspan=2 class="grp-int grp-start">Observed</th><th colspan=2 class="grp-notint grp-start">Panel-imputed</th><th colspan=2 class="grp-imp grp-start">Hot-deck</th></tr>"' _n
    file write `fh' `"<tr><th class="r grp-int grp-start">N</th><th class="r grp-int">Mean (SD)</th><th class="r grp-notint grp-start">N</th><th class="r grp-notint">Mean (SD)</th><th class="r grp-imp grp-start">N</th><th class="r grp-imp">Mean (SD)</th></tr></thead><tbody>"' _n

    local nrows = _N
    local grpclasses "grp-int grp-notint grp-imp"
    forvalues i = 1/`nrows' {
        local yr_i = string(swv[`i'])
        file write `fh' "<tr><td>`yr_i'</td>" _n
        foreach st in 1 2 3 {
            local grp : word `st' of `grpclasses'
            local nv = n`st'[`i']
            if missing(`nv') local nv = 0
            local nvs = string(`nv', "%9.0fc")
            local mv  = mean_wage`st'[`i']
            local sv  = sd_wage`st'[`i']
            if `nv' > 0 & !missing(`mv') {
                local mvs = string(`mv', "%5.2f") + " (" + string(`sv', "%5.2f") + ")"
            }
            else {
                local mvs = "—"
            }
            file write `fh' `"<td class="r `grp' grp-start">`nvs'</td><td class="r `grp'">`mvs'</td>"' _n
        }
        file write `fh' "</tr>" _n
    }
    file write `fh' "</tbody></table></div>" _n
}

// FI adaptation (2026-07-27, tiinasav): added to close the "income" gap
// from the report-coverage audit - these aggregates are the direct inputs
// to the EUROMOD donor-matching tax/benefit imputation, but had no
// diagnostic anywhere in the report.
file write `fh' `"<h2 id=t22>Table 22: Income components overview<span class=fi-only-badge>FI only — country filter does not apply</span></h2>"' _n
* FI adaptation (2026-08-24, tiinasav): paragraph rewritten at the user's
* request, after "Miksi keskimääräinen tulo on näin matala? onko tässä
* kaikki henkilöt, työikäiset vai mitkä?" - the table below now makes the
* population explicit instead of leaving it to be inferred from the N obs
* column: a "Full sample" block (everyone - children, students, retirees,
* unemployed, the same population as before) side by side with a
* "Working-age" block (age_seek_employment-age_force_retire, the SAME
* bound 00A_master_conditions_FI.do already uses for the wage/labour-
* supply if-conditions), and Median alongside Mean (SD) in both, since a
* mean diluted by many zero/near-zero incomes in the full sample is easy
* to misread as a typical income.
file write `fh' `"<p class=meta><span class="src-badge src-gen">GENERATED — REAL MONTHLY GROSS INCOMES section</span>Source: <code>diag_income_by_year.dta</code> saved by 02_create_variables_FI.do. Gross real monthly personal income components, before the asinh transforms used for estimation, shown for two populations side by side: <b>Full sample</b> (everyone - children, students, retirees, unemployed, etc.) and <b>Working-age</b> (age ${age_seek_employment}–${age_force_retire}, the same bound used for the wage/labour-supply estimation samples). Variables: <code>yplgrs</code> (employment income), <code>ypncp</code> (capital income), <code>ypnoab</code> (private pension income), <code>ypnb</code> (non-benefit income = the three summed), <code>ydisp</code> (disposable income), <code>yhhnb</code> (equivalised household non-benefit income). N is the non-missing count for that specific variable/population that year (out of the trailing N obs column for that same population) - a low full-sample mean next to a much higher working-age mean for <code>yplgrs</code> is expected, not a bug: most of the full sample is not currently employed. These feed the EUROMOD donor-matching tax/benefit imputation directly. <code>yplgrs</code>'s own N is lower than the other five (which share the sample's full N) because it alone is derived as hourly-wage &times; hours, and is left missing when no hourly wage could be resolved for that person - the other five are either register variables or rowtotal()s that treat a missing component as zero.</p>"' _n

display "Section 22: looking for diag_income_by_year in: `data_path'"
if fileexists("`data_path'/diag_income_by_year.dta") == 0 {
    file write `fh' `"<p class=meta style=color:#c0392b>File not found in <code>`data_path'</code> — run 02_create_variables_FI.do first.</p>"' _n
    display "Section 22: file NOT found"
}
else {
    display "Section 22: file found — loading"
    use "`data_path'/diag_income_by_year.dta", clear
    sort swv

    * FI adaptation (2026-08-24, tiinasav): header extended from 6 var
    * groups x 2 sub-columns (N, Mean(SD)) to 12 groups x 3 sub-columns
    * (N, Mean(SD), Median) - the same 6 variables shown twice, once for
    * the Full sample and once for Working-age - at the user's request.
    * FI adaptation (2026-08-24, tiinasav): fixed a real column-alignment
    * bug the user spotted from a screenshot - Year/N obs/N obs (WA) were
    * rowspan=2, but this header is now THREE rows deep (this row, the
    * per-variable colspan=3 row, and the N/Mean(SD)/Median row below it),
    * not two. rowspan=2 let those three cells' reserved column positions
    * expire after row 2, so row 3's 36 sub-header cells rendered starting
    * one column too far left with nothing reserved for the last two
    * columns - exactly the "columns are smeared" symptom in the
    * screenshot. rowspan=3 makes them span all three header rows, as
    * every OTHER table on this page with a 2-row header already does with
    * rowspan=2 for its own 2-deep header (matching pattern, different row
    * count here).
    file write `fh' `"<div class=scroll><table><thead><tr><th rowspan=3>Year</th>"' _n
    file write `fh' `"<th colspan=18>Full sample</th><th colspan=18>Working-age (${age_seek_employment}–${age_force_retire})</th>"' _n
    file write `fh' `"<th rowspan=3>N obs</th><th rowspan=3>N obs (WA)</th></tr>"' _n
    file write `fh' `"<tr>"' _n
    forvalues p = 1/2 {
        foreach vv in yplgrs ypncp ypnoab ypnb ydisp yhhnb {
            file write `fh' `"<th colspan=3>`vv'</th>"' _n
        }
    }
    file write `fh' "</tr><tr>" _n
    forvalues p = 1/2 {
        foreach vv in yplgrs ypncp ypnoab ypnb ydisp yhhnb {
            file write `fh' `"<th class=r>N</th><th class=r>Mean (SD)</th><th class=r>Median</th>"' _n
        }
    }
    file write `fh' "</tr></thead><tbody>" _n

    local nrows = _N
    forvalues i = 1/`nrows' {
        local yr_i  = string(swv[`i'])
        local nobss = string(n_obs[`i'], "%9.0fc")
        local nobss_wa = "—"
        if !missing(n_obs_wa[`i']) local nobss_wa = string(n_obs_wa[`i'], "%9.0fc")
        file write `fh' "<tr><td>`yr_i'</td>" _n
        foreach pop in "" "_wa" {
            foreach vv in yplgrs ypncp ypnoab ypnb ydisp yhhnb {
                local nv  = n_`vv'`pop'[`i']
                local mv  = mean_`vv'`pop'[`i']
                local sv  = sd_`vv'`pop'[`i']
                local dv  = med_`vv'`pop'[`i']
                if !missing(`nv') & `nv' > 0 {
                    local nvs = string(`nv', "%9.0fc")
                    local mvs = string(`mv', "%7.1f") + " (" + string(`sv', "%7.1f") + ")"
                    local dvs = string(`dv', "%7.1f")
                }
                else {
                    local nvs = "—"
                    local mvs = "—"
                    local dvs = "—"
                }
                file write `fh' `"<td class=r>`nvs'</td><td class=r>`mvs'</td><td class=r>`dvs'</td>"' _n
            }
        }
        file write `fh' "<td class=r>`nobss'</td><td class=r>`nobss_wa'</td></tr>" _n
    }
    file write `fh' "</tbody></table></div>" _n
}

/* -------- TABLE 23: WEEKLY HOURS WORKED, BY BAND/YEAR/GENDER -------- */
// FI adaptation (2026-08-24, tiinasav): added at the user's request, as the
// numeric counterpart to Figure 19 below - shows the observed % of
// (working) person-years falling in each CURRENT candidate hours band, by
// survey year and gender, so the final cutoffs can be decided from real
// numbers, not just a visual histogram. Column count/labels are built from
// fi_hrs_cat_cutoffs itself (same dynamic loop as
// 02_create_variables_FI.do/11_reg_labour_supply_FI.do), not hardcoded to
// 3 categories, so this table keeps working unchanged if that list later
// holds a different number of cutoffs.
file write `fh' `"<h2 id=t23>Table 23: Weekly hours worked, by band/year/gender<span class=fi-only-badge>FI only — country filter does not apply</span></h2>"' _n
file write `fh' `"<p class=meta><span class="src-badge src-gen">GENERATED — HOURS OF WORK section</span>Source: <code>diag_hours_by_year.dta</code> saved by 02_create_variables_FI.do. Working population only (<code>lhw &gt; 0</code>); % is of that year/gender's own working total that year. Bands reflect the CURRENT candidate <code>fi_hrs_cat_cutoffs</code> (00A_master_conditions_FI.do) - not necessarily final; see Figure 19 below for the underlying distribution, one year at a time.</p>"' _n

local data_path = cond("${dir_data}" != "", "${dir_data}", ///
                  cond("`dir_data'" != "", "`dir_data'", "`work_path'/data"))
display "Section 23: looking for diag_hours_by_year in: `data_path'"
if fileexists("`data_path'/diag_hours_by_year.dta") == 0 {
    file write `fh' `"<p class=meta style=color:#c0392b>File not found in <code>`data_path'</code> — run 02_create_variables_FI.do first.</p>"' _n
    display "Section 23: file NOT found"
}
else {
    display "Section 23: file found — loading"
    use "`data_path'/diag_hours_by_year.dta", clear

    * Band labels built from ${fi_hrs_cat_cutoffs} itself (not hardcoded),
    * same dynamic-loop pattern as 02_create_variables_FI.do's own
    * hrs_cat_check construction just above.
    local cutoffs "${fi_hrs_cat_cutoffs}"
    local n_cat = wordcount("`cutoffs'") + 1
    local lo = 1
    forvalues c = 1/`n_cat' {
        if `c' < `n_cat' {
            local hi : word `c' of `cutoffs'
            local bandlbl`c' "`lo'-`hi'h"
        }
        else {
            local bandlbl`c' "`lo'h+"
        }
        local lo = `hi' + 1
    }

    levelsof swv, local(years)

    file write `fh' `"<div class=scroll><table><thead><tr><th rowspan=2>Year</th>"' _n
    foreach g in 0 1 {
        local gname = cond(`g' == 0, "Women", "Men")
        file write `fh' `"<th colspan=`n_cat'>`gname'</th>"' _n
    }
    file write `fh' "</tr><tr>" _n
    foreach g in 0 1 {
        forvalues c = 1/`n_cat' {
            file write `fh' `"<th class=r>`bandlbl`c''</th>"' _n
        }
    }
    file write `fh' "</tr></thead><tbody>" _n

    foreach y of local years {
        file write `fh' "<tr><td>`y'</td>" _n
        foreach g in 0 1 {
            forvalues c = 1/`n_cat' {
                quietly summarize pct if swv == `y' & dgn == `g' & hrs_cat_check == `c', meanonly
                if r(N) > 0 {
                    local pv = string(r(mean), "%4.1f")
                }
                else {
                    local pv = "—"
                }
                file write `fh' `"<td class=r>`pv'%</td>"' _n
            }
        }
        file write `fh' "</tr>" _n
    }
    file write `fh' "</tbody></table></div>" _n

    * FI adaptation (2026-08-24, tiinasav): standalone Figure 19, at the
    * user's request - one COMBINED image per survey year (women red, men
    * blue, same chart), one selector driving both genders at once, since
    * they're now the same image (previously two separate images each with
    * their own dropdown, before the user asked to combine them). Also
    * replaces the former all-years-overlaid Figures 19-20, which the user
    * asked to drop entirely rather than improve. Reuses the `years' local
    * already built above for Table 23 itself (same source file, so the
    * same year list) - no separate data read needed. Swaps a single
    * <img>'s src via plain JS onchange, the same pattern this report's own
    * country-filter <select> already uses (filterCountry()) - no new JS
    * library, matching this report's existing convention.
    local first_year : word 1 of `years'
    file write `fh' `"<h2 id=fig19>Figure 19: Weekly hours worked (lhw) by gender, single-year view<span class=fi-only-badge>FI only — country filter does not apply</span></h2>"' _n
    file write `fh' `"<p class=meta><span class="src-badge src-gen">GENERATED — HOURS OF WORK section</span>Source: <code>diag_hours_dist_by_year.dta</code> saved by 02_create_variables_FI.do. Working population only (<code>lhw &gt; 0</code>); % is of that year/gender's own working total that year. Women's line is red, men's is blue. Grey dashed lines mark the current candidate hours-category cutoffs (<code>fi_hrs_cat_cutoffs</code>) - not necessarily final. See Table 23 above for the corresponding numeric %-by-band breakdown.</p>"' _n
    file write `fh' `"<div class=filter-bar>"' _n
    file write `fh' `"<label>Year: <select id=hoursYearSel onchange="document.getElementById('hoursYearImg').src='graphs/02_hours_combined_'+this.value+'.png'">"' _n
    foreach y of local years {
        file write `fh' `"<option value=`y'>`y'</option>"' _n
    }
    file write `fh' "</select></label>" _n
    file write `fh' "</div>" _n
    file write `fh' `"<figure><img id=hoursYearImg src="graphs/02_hours_combined_`first_year'.png"></figure>"' _n
}

/* -------- TABLE 24: EMPLOYMENT STATUS BY SINGLE-YEAR AGE -------- */
// FI adaptation (2026-08-25, tiinasav): added at the user's request, to
// empirically check "at what age is the FI population actually still
// working" as evidence for age_force_retire/MAX_AGE_FLEXIBLE_LABOUR_SUPPLY
// (currently 75/75 - see the Model parameters table on the data-construction
// index page). Uses diag_lesc4_by_age_year.dta, captured in
// 02_create_variables_FI.do BEFORE the forced-retirement rewrite that sets
// les_c4=4 for everyone dag>=age_force_retire - using the POST-rewrite data
// here would make every age >= age_force_retire trivially show 100%
// retired by construction, which would be circular evidence for the very
// parameter this table is meant to check.
// FI adaptation (2026-08-26, tiinasav): rewritten from a per-year "highest
// age above a % threshold" summary to a Table-12-style full age
// distribution (one row per single-year age, pooled 2011-2023), at the
// user's explicit request, to cover every age > 16 rather than just the
// threshold-crossing age each year. Ages <=16 are excluded because
// dag < age_leave_school is forced to Student/not-employed by construction
// (02_create_variables_FI.do), so including them would just show ~0%
// employed with no diagnostic value. Rows at/above age_force_retire are
// highlighted, mirroring exactly how Table 12 highlights ages above
// age_have_child_max.
file write `fh' `"<h2 id=t24>Table 24: Employment status by single-year age, 2011-2023 pooled (retirement-age check)<span class=fi-only-badge>FI only — country filter does not apply</span></h2>"' _n
file write `fh' `"<p class=meta><span class="src-badge src-gen">GENERATED — RETIREMENT AGE CHECK section</span>Source: <code>diag_lesc4_by_age_year.dta</code> saved by 02_create_variables_FI.do, from <code>les_c4</code> as reported/recoded from raw EU-SILC (pl030/pl031/pl032), captured BEFORE the age-based forced-retirement rewrite - so this reflects the data as observed, not the pipeline's own age_force_retire assumption. Pooled across 2011-2023 (this pipeline's own population year range - see <code>PROB_NEWBORN_IS_MALE</code>'s calculation for the same convention), one row per single-year age from 17 up to the oldest age observed. N is the total number of person-year observations at that age (not just the employed ones) - treat a % backed by a small N as indicative, not precise. Rows at or above the current <code>age_force_retire</code> (${age_force_retire}) are flagged (&#9888;).</p>"' _n

local data_path = cond("${dir_data}" != "", "${dir_data}", ///
                  cond("`dir_data'" != "", "`dir_data'", "`work_path'/data"))
display "Section 24: looking for diag_lesc4_by_age_year in: `data_path'"
if fileexists("`data_path'/diag_lesc4_by_age_year.dta") == 0 {
    file write `fh' `"<p class=meta style=color:#c0392b>File not found in <code>`data_path'</code> — run 02_create_variables_FI.do first.</p>"' _n
    display "Section 24: file NOT found"
}
else {
    display "Section 24: file found — loading"
    use "`data_path'/diag_lesc4_by_age_year.dta", clear

    keep if inrange(swv, 2011, 2023) & dag > 16
    collapse (sum) n_employed n_obs, by(dag)
    sort dag
    gen double pct_emp = 100 * n_employed / n_obs if n_obs > 0

    file write `fh' `"<div class=scroll><table><thead><tr><th>Age</th><th class=r>N</th><th class=r>% employed</th></tr></thead><tbody>"' _n

    local nrows = _N
    forvalues i = 1/`nrows' {
        local age_i = string(dag[`i'], "%3.0f")
        local n_i   = string(n_obs[`i'], "%9.0fc")
        local pct_i = cond(missing(pct_emp[`i']), "—", string(pct_emp[`i'], "%4.1f") + "%")
        if dag[`i'] >= ${age_force_retire} {
            file write `fh' `"<tr style=background:#fff3e0><td>`age_i' &#9888;</td><td class=r>`n_i'</td><td class=r>`pct_i'</td></tr>"' _n
        }
        else {
            file write `fh' "<tr><td>`age_i'</td><td class=r>`n_i'</td><td class=r>`pct_i'</td></tr>" _n
        }
    }
    file write `fh' "</tbody></table></div>" _n
}

/* -------- TABLE 25: EMPLOYMENT % BY AGE AND PANEL YEAR -------- */
// FI adaptation (2026-08-26, tiinasav): added at the user's request, as a
// companion to Table 24 - same source and same "before the forced-
// retirement rewrite" reasoning (see Table 24's own comment above), but
// broken out by EVERY panel year present (not pooled to 2011-2023) so a
// shift in the employment-by-age curve over time (e.g. around the 2017
// pension reform) would be visible. % only, no N - Table 24 already
// covers the pooled reliability picture; a full age x year N grid here
// would mostly show very small counts at the oldest ages and add little
// beyond what Table 24 already flags.
file write `fh' `"<h2 id=t25>Table 25: Employment % by single-year age and panel year<span class=fi-only-badge>FI only — country filter does not apply</span></h2>"' _n
file write `fh' `"<p class=meta><span class="src-badge src-gen">GENERATED — RETIREMENT AGE CHECK section</span>Source: <code>diag_lesc4_by_age_year.dta</code> saved by 02_create_variables_FI.do, same file and same BEFORE-forced-retirement-rewrite point as Table 24 above. One row per single-year age (17+), one column per panel year - % of that (age, year) cell's own person-year observations that were employed (<code>les_c4==1</code>). No N shown here (small counts at older ages can make single-cell %s noisy - see Table 24 for N and the pooled 2011-2023 picture). A dash means no observations at all for that age/year combination.</p>"' _n

local data_path = cond("${dir_data}" != "", "${dir_data}", ///
                  cond("`dir_data'" != "", "`dir_data'", "`work_path'/data"))
display "Section 25: looking for diag_lesc4_by_age_year in: `data_path'"
if fileexists("`data_path'/diag_lesc4_by_age_year.dta") == 0 {
    file write `fh' `"<p class=meta style=color:#c0392b>File not found in <code>`data_path'</code> — run 02_create_variables_FI.do first.</p>"' _n
    display "Section 25: file NOT found"
}
else {
    display "Section 25: file found — loading"
    use "`data_path'/diag_lesc4_by_age_year.dta", clear

    keep if dag > 16
    levelsof swv, local(years25)

    gen double pct_emp = 100 * n_employed / n_obs if n_obs > 0
    keep dag swv pct_emp
    reshape wide pct_emp, i(dag) j(swv)
    sort dag

    file write `fh' `"<div class=scroll><table><thead><tr><th>Age</th>"' _n
    foreach y of local years25 {
        file write `fh' `"<th class=r>`y'</th>"' _n
    }
    file write `fh' "</tr></thead><tbody>" _n

    local nrows = _N
    forvalues i = 1/`nrows' {
        local age_i = string(dag[`i'], "%3.0f")
        file write `fh' "<tr><td>`age_i'</td>" _n
        foreach y of local years25 {
            local v = pct_emp`y'[`i']
            local vs = cond(missing(`v'), "—", string(`v', "%4.1f") + "%")
            file write `fh' `"<td class=r>`vs'</td>"' _n
        }
        file write `fh' "</tr>" _n
    }
    file write `fh' "</tbody></table></div>" _n
}

/* -------- SECTIONS 26-31: WELLBEING AND FINANCIAL DISTRESS -------- */
// FI adaptation (2026-10-15, tiinasav): new Tables 26-31, no PL equivalent.
// Checks the inputs built by 02_create_variables_FI.do's WELLBEING section
// for the life satisfaction (DLS1/DLS2), financial distress and H1
// transition models ported from the UK SimPaths wellbeing module. Every
// diag file is one row per wave; wb_row writes one table row per variable
// with the waves as columns.
capture program drop wb_row
program define wb_row
    args fhn v lab fmt
    file write `fhn' `"<tr><td>`lab'</td>"'
    local N = _N
    forvalues i = 1/`N' {
        local x = `v'[`i']
        if missing(`x') {
            file write `fhn' `"<td class="r miss">—</td>"'
        }
        else {
            local s = string(`x', "`fmt'")
            file write `fhn' `"<td class=r>`s'</td>"'
        }
    }
    file write `fhn' "</tr>" _n
end

capture program drop wb_head
program define wb_head
    args fhn
    file write `fhn' `"<div class=scroll><table><thead><tr><th>Measure</th>"'
    local N = _N
    forvalues i = 1/`N' {
        local y = swv[`i']
        file write `fhn' `"<th class=r>`y'</th>"'
    }
    file write `fhn' "</tr></thead><tbody>" _n
end

local data_path = cond("${dir_data}" != "", "${dir_data}", ///
                  cond("`dir_data'" != "", "`dir_data'", "`work_path'/data"))

* Table 26: life satisfaction
file write `fh' `"<h2 id=t26>Table 26: Life satisfaction (<code>PW010</code> &rarr; <code>dls</code>) by year<span class=fi-only-badge>FI only — country filter does not apply</span></h2>"' _n
file write `fh' `"<p class=meta><span class="src-badge src-gen">GENERATED — WELLBEING section</span>Source: <code>diag_dls_by_year.dta</code> saved by 02_create_variables_FI.do. Persons aged 16+, unweighted. PW010 (0 = not at all satisfied, 10 = completely satisfied) is in the GESIS panel only from 2021 and is asked only of the household's selected respondent (<code>px040</code> = 2), so roughly half of the 16+ population is structurally missing. <code>dls</code> is not imputed. &quot;With previous-year value&quot; counts persons whose <code>dls</code> is observed in both t and t&minus;1 - the sample DLS1 and DLS2 can actually use.</p>"' _n
if fileexists("`data_path'/diag_dls_by_year.dta") == 0 {
    file write `fh' `"<p class=meta style=color:#c0392b>File not found in <code>`data_path'</code> — run 02_create_variables_FI.do first.</p>"' _n
}
else {
    use "`data_path'/diag_dls_by_year.dta", clear
    sort swv
    wb_head `fh'
    wb_row `fh' n16          "Persons 16+"                                  "%9.0fc"
    wb_row `fh' n_sel        "Selected respondents (px040 = 2)"             "%9.0fc"
    wb_row `fh' n_dls        "PW010 answered"                               "%9.0fc"
    wb_row `fh' pct_dls      "PW010 answered, % of 16+"                     "%5.1f"
    wb_row `fh' pct_dls_sel  "PW010 answered, % of selected respondents"    "%5.1f"
    wb_row `fh' n_dls_lag    "PW010 answered in t and t&minus;1"            "%9.0fc"
    wb_row `fh' mean_dls     "Mean life satisfaction (unweighted)"          "%4.2f"
    forvalues c = 0/10 {
        wb_row `fh' d`c'     "Answered `c'"                                 "%9.0fc"
    }
    file write `fh' "</tbody></table></div>" _n
}

* Table 27: financial distress
file write `fh' `"<h2 id=t27>Table 27: Ability to make ends meet (<code>HS120</code> &rarr; <code>financial_distress</code>) by year<span class=fi-only-badge>FI only — country filter does not apply</span></h2>"' _n
file write `fh' `"<p class=meta><span class="src-badge src-gen">GENERATED — WELLBEING section</span>Source: <code>diag_findist_by_year.dta</code> saved by 02_create_variables_FI.do. HS120 is a household item (1 = with great difficulty ... 6 = very easily); <code>financial_distress</code> = 1 for codes 1-2 and is copied to every household member. Category counts are persons aged 16+; the household share counts each household once per wave. Compare the weighted share with Tilastokeskus StatFin table 132a (koettu toimeentulo).</p>"' _n
if fileexists("`data_path'/diag_findist_by_year.dta") == 0 {
    file write `fh' `"<p class=meta style=color:#c0392b>File not found in <code>`data_path'</code> — run 02_create_variables_FI.do first.</p>"' _n
}
else {
    use "`data_path'/diag_findist_by_year.dta", clear
    sort swv
    wb_head `fh'
    wb_row `fh' n16          "Persons 16+"                                  "%9.0fc"
    wb_row `fh' h1           "1 With great difficulty"                      "%9.0fc"
    wb_row `fh' h2           "2 With difficulty"                            "%9.0fc"
    wb_row `fh' h3           "3 With some difficulty"                       "%9.0fc"
    wb_row `fh' h4           "4 Fairly easily"                              "%9.0fc"
    wb_row `fh' h5           "5 Easily"                                     "%9.0fc"
    wb_row `fh' h6           "6 Very easily"                                "%9.0fc"
    wb_row `fh' h_miss       "Missing / not 1-6"                            "%9.0fc"
    wb_row `fh' fd_share     "Financial distress, % of persons 16+"         "%5.1f"
    wb_row `fh' fd_share_w   "Financial distress, % of persons 16+ (dwt)"   "%5.1f"
    wb_row `fh' n_hh         "Households"                                   "%9.0fc"
    wb_row `fh' fd_share_hh  "Financial distress, % of households"          "%5.1f"
    file write `fh' "</tbody></table></div>" _n
}

* Table 28: equivalised income and poverty
file write `fh' `"<h2 id=t28>Table 28: Equivalised disposable income and poverty (<code>econ_realequivinc</code>, <code>econ_poverty</code>) by year<span class=fi-only-badge>FI only — country filter does not apply</span></h2>"' _n
file write `fh' `"<p class=meta><span class="src-badge src-gen">GENERATED — WELLBEING section</span>Source: <code>diag_income_poverty_by_year.dta</code> saved by 02_create_variables_FI.do. <code>econ_realequivinc</code> = HY020 / HX050 deflated with the same-year HICP (2015 EUR, annual), winsorised at the pooled 0.1/99.9 percentiles. The poverty line is <code>pov_line_share</code> (00A) times the dwt-weighted wave median. Note that EU-SILC income refers to the previous calendar year. Changes and decreases need the same person observed in t and t&minus;1. Compare the weighted poverty rate with Tilastokeskus's published at-risk-of-poverty rate.</p>"' _n
if fileexists("`data_path'/diag_income_poverty_by_year.dta") == 0 {
    file write `fh' `"<p class=meta style=color:#c0392b>File not found in <code>`data_path'</code> — run 02_create_variables_FI.do first.</p>"' _n
}
else {
    use "`data_path'/diag_income_poverty_by_year.dta", clear
    sort swv
    wb_head `fh'
    wb_row `fh' n_all           "Persons (all ages)"                         "%9.0fc"
    wb_row `fh' n_inc           "Income observed"                            "%9.0fc"
    wb_row `fh' med_inc_w       "Median real equivalised income, EUR (dwt)"  "%9.0fc"
    wb_row `fh' pov_line        "Poverty line, EUR"                          "%9.0fc"
    wb_row `fh' pov_rate        "At risk of poverty, % (unweighted)"         "%5.1f"
    wb_row `fh' pov_rate_w      "At risk of poverty, % (dwt)"                "%5.1f"
    wb_row `fh' n_dlog          "Log-income change observed"                 "%9.0fc"
    wb_row `fh' mean_dlog       "Mean change in log income"                  "%6.3f"
    wb_row `fh' sd_dlog         "SD of change in log income"                 "%6.3f"
    wb_row `fh' inc_down_share  "Income decreased, %"                        "%5.1f"
    file write `fh' "</tbody></table></div>" _n
}

* Table 29: transitions
file write `fh' `"<h2 id=t29>Table 29: Employment and poverty transitions (UK <code>exp_emp</code> / <code>exp_poverty</code> definitions) by year<span class=fi-only-badge>FI only — country filter does not apply</span></h2>"' _n
file write `fh' `"<p class=meta><span class="src-badge src-gen">GENERATED — WELLBEING section</span>Source: <code>diag_exp_transitions_by_year.dta</code> saved by 02_create_variables_FI.do. Persons 16+ observed in both t&minus;1 and t; the column year is t. <code>exp_emp</code> uses <code>les_c4</code> (1 = employed, 3 = not employed; students and retirees in either year are excluded, as in the UK version). <b>2021 compares a PL032-based status with a PL031-based one</b> (activity-status variable change, Tables 6-7), so a jump in that column is a break, not a real change. Shares are % of persons with the transition defined.</p>"' _n
if fileexists("`data_path'/diag_exp_transitions_by_year.dta") == 0 {
    file write `fh' `"<p class=meta style=color:#c0392b>File not found in <code>`data_path'</code> — run 02_create_variables_FI.do first.</p>"' _n
}
else {
    use "`data_path'/diag_exp_transitions_by_year.dta", clear
    sort swv
    wb_head `fh'
    wb_row `fh' n_emp     "Employment transition defined"               "%9.0fc"
    wb_row `fh' pct_e11   "11 Employed both years, %"                    "%5.1f"
    wb_row `fh' pct_e13   "13 Employed &rarr; not employed, %"           "%5.1f"
    wb_row `fh' pct_e31   "31 Not employed &rarr; employed, %"           "%5.1f"
    wb_row `fh' pct_e33   "33 Not employed both years, %"                "%5.1f"
    // FI adaptation (2026-10-19, tiinasav): employed <-> unemployed only
    // (unemployed = raw unemployed code; the inactive are left out).
    capture confirm variable pct_u12
    if _rc == 0 {
        wb_row `fh' n_eu      "Employed / unemployed transition defined"    "%9.0fc"
        wb_row `fh' pct_u11   "Employed both years, %"                      "%5.1f"
        wb_row `fh' pct_u12   "Employed &rarr; unemployed, %"               "%5.1f"
        wb_row `fh' pct_u21   "Unemployed &rarr; employed, %"               "%5.1f"
        wb_row `fh' pct_u22   "Unemployed both years, %"                    "%5.1f"
    }
    wb_row `fh' n_pov     "Poverty transition defined"                   "%9.0fc"
    wb_row `fh' pct_p0    "0 Not poor both years, %"                     "%5.1f"
    wb_row `fh' pct_p1    "1 Entering poverty, %"                        "%5.1f"
    wb_row `fh' pct_p2    "2 Exiting poverty, %"                         "%5.1f"
    wb_row `fh' pct_p3    "3 Poor both years, %"                         "%5.1f"
    file write `fh' "</tbody></table></div>" _n
}

// FI adaptation (2026-10-19, tiinasav): Table 29b - which raw variable set
// les_c3 each year, the interview quarter, and the 13 / 31 and employed <->
// unemployed transitions by the source variable in t-1 and t, 2017-2023.
file write `fh' `"<h2 id=t29b>Table 29b: Source of the activity status and transitions by source, by year<span class=fi-only-badge>FI only — country filter does not apply</span></h2>"' _n
file write `fh' `"<p class=meta><span class="src-badge src-gen">GENERATED — WELLBEING section</span>Source: <code>diag_les_src_by_year.dta</code> and <code>diag_exp_emp_by_src.dta</code> saved by 02_create_variables_FI.do. Persons 16+. <b>Source</b> = the first raw variable in 02's order of precedence that set <code>les_c3</code>: PL031 (after 01B's 2018-2020 backfill), PL030, PL032, PL040A, then the register fallbacks RB210 / RB211 (RB210 has no student code, so students fall into not employed), and the age rule for those under <code>age_leave_school</code>. <b>Interview quarter</b> = PB100. Purpose: check whether the 2020 &rarr; 2021 transitions compare different source variables or a shifted interview season (COVID lay-offs peaked in April-May 2020 and stayed high in spring 2021). Unemployed = les_c4 not employed with a raw unemployed code (PL030 = 3, PL031 = 5, PL032 = 2, RB210 / RB211 = 2).</p>"' _n
if fileexists("`data_path'/diag_les_src_by_year.dta") == 0 | fileexists("`data_path'/diag_exp_emp_by_src.dta") == 0 {
    file write `fh' `"<p class=meta style=color:#c0392b>File not found in <code>`data_path'</code> — run 02_create_variables_FI.do first.</p>"' _n
}
else {
    use "`data_path'/diag_les_src_by_year.dta", clear
    sort swv
    egen n_src = rowtotal(s1-s7 s_miss)
    egen n_q = rowtotal(q1-q4 q_miss)
    forvalues k = 1/7 {
        gen pct_s`k' = 100 * s`k' / n_src
    }
    gen pct_s_miss = 100 * s_miss / n_src
    forvalues q = 1/4 {
        gen pct_q`q' = 100 * q`q' / n_q
    }
    gen pct_q_miss = 100 * q_miss / n_q
    wb_head `fh'
    wb_row `fh' n_src      "Persons 16+"                         "%9.0fc"
    wb_row `fh' pct_s2     "Source PL031, %"                     "%5.1f"
    wb_row `fh' pct_s1     "Source PL030, %"                     "%5.1f"
    wb_row `fh' pct_s3     "Source PL032, %"                     "%5.1f"
    wb_row `fh' pct_s4     "Source PL040A, %"                    "%5.1f"
    wb_row `fh' pct_s5     "Source RB210, %"                     "%5.1f"
    wb_row `fh' pct_s6     "Source RB211, %"                     "%5.1f"
    wb_row `fh' pct_s7     "Age rule (student), %"               "%5.1f"
    wb_row `fh' pct_s_miss "No source (status missing), %"       "%5.1f"
    wb_row `fh' pct_q1     "Interview quarter 1, %"              "%5.1f"
    wb_row `fh' pct_q2     "Interview quarter 2, %"              "%5.1f"
    wb_row `fh' pct_q3     "Interview quarter 3, %"              "%5.1f"
    wb_row `fh' pct_q4     "Interview quarter 4, %"              "%5.1f"
    wb_row `fh' pct_q_miss "Interview quarter missing, %"        "%5.1f"
    file write `fh' "</tbody></table></div>" _n

    use "`data_path'/diag_exp_emp_by_src.dta", clear
    keep if inrange(swv, 2017, 2023)
    sort swv l1_les_src les_src
    local src_names "PL030 PL031 PL032 PL040A RB210 RB211 Age&nbsp;rule"
    file write `fh' `"<p class=meta>Transitions by the source variable of the status in t&minus;1 and in t. % of the row's own n.</p>"' _n
    file write `fh' `"<div class=scroll><table><thead><tr><th>Year t</th><th>Source t&minus;1</th><th>Source t</th><th class=r>n (13/31 defined)</th><th class=r>13 Employed &rarr; not employed, %</th><th class=r>31 Not employed &rarr; employed, %</th><th class=r>n (E/U defined)</th><th class=r>Employed &rarr; unemployed, %</th><th class=r>Unemployed &rarr; employed, %</th></tr></thead><tbody>"' _n
    local N = _N
    forvalues i = 1/`N' {
        local y = swv[`i']
        local a = l1_les_src[`i']
        local b = les_src[`i']
        local sa = cond(missing(`a'), "—", word("`src_names'", `a'))
        local sb = cond(missing(`b'), "—", word("`src_names'", `b'))
        local ne = n_emp[`i']
        local nu = n_eu[`i']
        local c1 = string(n_emp[`i'], "%9.0fc")
        local c2 = cond(`ne' > 0, string(100 * e13[`i'] / `ne', "%5.1f"), "—")
        local c3 = cond(`ne' > 0, string(100 * e31[`i'] / `ne', "%5.1f"), "—")
        local c4 = string(n_eu[`i'], "%9.0fc")
        local c5 = cond(`nu' > 0, string(100 * u12[`i'] / `nu', "%5.1f"), "—")
        local c6 = cond(`nu' > 0, string(100 * u21[`i'] / `nu', "%5.1f"), "—")
        file write `fh' `"<tr><td>`y'</td><td>`sa'</td><td>`sb'</td><td class=r>`c1'</td><td class=r>`c2'</td><td class=r>`c3'</td><td class=r>`c4'</td><td class=r>`c5'</td><td class=r>`c6'</td></tr>"' _n
    }
    file write `fh' "</tbody></table></div>" _n
}

* Table 30: tenure
file write `fh' `"<h2 id=t30>Table 30: Tenure status (<code>HH021</code>) and <code>dhh_owned</code> by year<span class=fi-only-badge>FI only — country filter does not apply</span></h2>"' _n
file write `fh' `"<p class=meta><span class="src-badge src-gen">GENERATED — HOME OWNERSHIP section</span>Source: <code>diag_dhh_owned_by_year.dta</code> saved by 02_create_variables_FI.do. HH021 exists in the GESIS panel only from 2010 (its predecessor HH020 ran 2005-2016). Before 2026-10-15 <code>dhh_owned</code> defaulted to 0 in 2005-2009 (&quot;old&quot; row); it is now missing in waves without HH021 (&quot;new&quot; row). Those waves are dropped before 03, so the estimation data and initial populations are unaffected. HH021 1 = owner without mortgage, 2 = owner with mortgage, 3 = market rent, 4 = reduced rent, 5 = rent free (wording changed in 2021, codes did not). All persons, unweighted.</p>"' _n
if fileexists("`data_path'/diag_dhh_owned_by_year.dta") == 0 {
    file write `fh' `"<p class=meta style=color:#c0392b>File not found in <code>`data_path'</code> — run 02_create_variables_FI.do first.</p>"' _n
}
else {
    use "`data_path'/diag_dhh_owned_by_year.dta", clear
    sort swv
    wb_head `fh'
    wb_row `fh' n_all       "Persons"                                    "%9.0fc"
    wb_row `fh' t1          "HH021 1 Owner, no mortgage"                  "%9.0fc"
    wb_row `fh' t2          "HH021 2 Owner, mortgage"                     "%9.0fc"
    wb_row `fh' t3          "HH021 3 Tenant, market rent"                 "%9.0fc"
    wb_row `fh' t4          "HH021 4 Tenant, reduced rent"                "%9.0fc"
    wb_row `fh' t5          "HH021 5 Rent free"                           "%9.0fc"
    wb_row `fh' t_miss      "HH021 missing / not 1-5"                     "%9.0fc"
    wb_row `fh' owned_old   "Owner-occupied, % (old dhh_owned)"           "%5.1f"
    wb_row `fh' owned_new   "Owner-occupied, % (new dhh_owned)"           "%5.1f"
    wb_row `fh' owned_miss  "New dhh_owned missing"                       "%9.0fc"
    file write `fh' "</tbody></table></div>" _n
}

* Table 31: benefits and hours bands
file write `fh' `"<h2 id=t31>Table 31: Means-tested benefit receipt (<code>econ_benefits</code>) and weekly hours bands (<code>lhw_c5</code>) by year<span class=fi-only-badge>FI only — country filter does not apply</span></h2>"' _n
file write `fh' `"<p class=meta><span class="src-badge src-gen">GENERATED — WELLBEING section</span>Source: <code>diag_benefits_lhw_by_year.dta</code> saved by 02_create_variables_FI.do. Persons aged 16+, unweighted. <code>econ_benefits</code> = household receives social assistance (HY060G &gt; 0) or housing allowance (HY070G &gt; 0); this is the FI stand-in for the UK &quot;means-tested benefits&quot; flag and is still to be confirmed before it enters the financial distress model. Hours bands use the UK cut-offs (0: 0-5, 10: 6-15, 20: 16-25, 30: 26-35, 40: 36+ hours) and are shown as % of employed persons (<code>les_c4</code> = 1).</p>"' _n
if fileexists("`data_path'/diag_benefits_lhw_by_year.dta") == 0 {
    file write `fh' `"<p class=meta style=color:#c0392b>File not found in <code>`data_path'</code> — run 02_create_variables_FI.do first.</p>"' _n
}
else {
    use "`data_path'/diag_benefits_lhw_by_year.dta", clear
    sort swv
    wb_head `fh'
    wb_row `fh' n16        "Persons 16+"                                 "%9.0fc"
    wb_row `fh' sa_share   "Social assistance (HY060G &gt; 0), %"         "%5.1f"
    wb_row `fh' ha_share   "Housing allowance (HY070G &gt; 0), %"         "%5.1f"
    wb_row `fh' ben_share  "Either (econ_benefits), %"                    "%5.1f"
    wb_row `fh' n_emp      "Employed (les_c4 = 1)"                        "%9.0fc"
    wb_row `fh' pct_l0     "Hours band 0 (0-5 h), % of employed"          "%5.1f"
    wb_row `fh' pct_l10    "Hours band 10 (6-15 h), % of employed"        "%5.1f"
    wb_row `fh' pct_l20    "Hours band 20 (16-25 h), % of employed"       "%5.1f"
    wb_row `fh' pct_l30    "Hours band 30 (26-35 h), % of employed"       "%5.1f"
    wb_row `fh' pct_l40    "Hours band 40 (36+ h), % of employed"         "%5.1f"
    wb_row `fh' l_miss     "Employed, hours missing"                      "%9.0fc"
    file write `fh' "</tbody></table></div>" _n
}

// FI adaptation (2026-10-19, tiinasav): Table 33 - the panel's real
// equivalised income (econ_realequivinc) and poverty rate against Statistics
// Finland's income distribution statistics, aligned by income year (survey
// year t vs income year t-1). Benchmarks are the statfin_* globals in 00A.
file write `fh' `"<h2 id=t33>Table 33: Equivalised income and poverty vs Statistics Finland<span class=fi-only-badge>FI only — country filter does not apply</span></h2>"' _n
file write `fh' `"<p class=meta><span class="src-badge src-gen">GENERATED — WELLBEING section</span><span class="src-badge src-ext">EXTERNAL — Statistics Finland</span>Panel: <code>diag_income_poverty_by_year.dta</code> (dwt-weighted median of <code>econ_realequivinc</code> = HY020 / HX050 deflated with the income year's CPI, rescaled from 2015 to 2024 prices with <code>cpi_2024</code>; dwt-weighted poverty rate at 60 % of the wave median). Statistics Finland (purple columns): StatFin 11x3 median equivalised disposable money income and 13wk at-risk-of-poverty rate, both excl. capital gains, from the <code>statfin_*</code> globals in 00A. EU-SILC survey year t carries income year t−1, so each row compares survey year t with Statistics Finland's year t−1. The Statistics Finland table does not state its price base; 2024 prices are assumed for the levels, which does not affect the changes or correlations.</p>"' _n
file write `fh' `"<p class=meta><b>Planned use.</b> <code>econ_realequivinc</code> is not part of the starting population and is not read by Java. It feeds the Stata estimation of the UK wellbeing models: poverty status and poverty transitions (<code>exp_poverty</code>), the change in log income (<code>exp_incchange</code>) and an income-decrease dummy, as exposures in financial distress, DLS2 and the H1 experiment. In the simulation Java builds the same exposures from its own simulated benefit-unit income (<code>NonPovertyToPoverty</code>, <code>PovertyToNonPoverty</code>, <code>PersistentPoverty</code>, <code>RealIncomeChange</code>, <code>RealIncomeDecrease_D</code>), so the Stata definitions must match Java's.</p>"' _n
if fileexists("`data_path'/diag_income_poverty_by_year.dta") == 0 {
    file write `fh' `"<p class=meta style=color:#c0392b>File not found in <code>`data_path'</code> — run 02_create_variables_FI.do first.</p>"' _n
}
else if "${cpi_2024}" == "" | "${first_sim_year}" == "" {
    file write `fh' `"<p class=meta style=color:#c0392b>cpi_2024 or first_sim_year is not set — run 00A_master_conditions_FI.do first.</p>"' _n
}
else {
    use "`data_path'/diag_income_poverty_by_year.dta", clear
    keep swv med_inc_w pov_rate_w
    sort swv
    gen tk_med = .
    gen tk_pov = .
    gen tk_med_same = .
    gen tk_pov_same = .
    quietly levelsof swv, local(t33_years)
    foreach y of local t33_years {
        local yl = `y' - 1
        if "${statfin_med_dispinc_`yl'}" != "" quietly replace tk_med = ${statfin_med_dispinc_`yl'} if swv == `y'
        if "${statfin_pov60_`yl'}" != ""       quietly replace tk_pov = ${statfin_pov60_`yl'} if swv == `y'
        if "${statfin_med_dispinc_`y'}" != ""  quietly replace tk_med_same = ${statfin_med_dispinc_`y'} if swv == `y'
        if "${statfin_pov60_`y'}" != ""        quietly replace tk_pov_same = ${statfin_pov60_`y'} if swv == `y'
    }
    gen pan_med = med_inc_w * ${cpi_2024} / 100
    tsset swv
    gen pan_chg     = 100 * (pan_med / L.pan_med - 1)
    gen tk_chg      = 100 * (tk_med / L.tk_med - 1)
    gen tk_chg_same = 100 * (tk_med_same / L.tk_med_same - 1)
    gen ratio       = pan_med / tk_med
    keep if swv >= ${first_sim_year} - 1

    file write `fh' `"<div class=scroll><table><thead><tr><th>Survey year</th><th>Income year</th><th class=r>Panel median, 2024 EUR</th><th class="r ext">Statistics Finland median</th><th class=r>Panel / SF</th><th class=r>Panel change, %</th><th class="r ext">SF change, %</th><th class=r>Panel poverty, %</th><th class="r ext">SF poverty, %</th></tr></thead><tbody>"' _n
    local N = _N
    forvalues i = 1/`N' {
        local sy = swv[`i']
        local iy = swv[`i'] - 1
        local c1 = string(pan_med[`i'], "%9.0fc")
        local c2 = cond(missing(tk_med[`i']), "—", string(tk_med[`i'], "%9.0fc"))
        local c3 = cond(missing(ratio[`i']), "—", string(ratio[`i'], "%4.2f"))
        local c4 = cond(missing(pan_chg[`i']), "—", string(pan_chg[`i'], "%5.1f"))
        local c5 = cond(missing(tk_chg[`i']), "—", string(tk_chg[`i'], "%5.1f"))
        local c6 = string(pov_rate_w[`i'], "%5.1f")
        local c7 = cond(missing(tk_pov[`i']), "—", string(tk_pov[`i'], "%5.1f"))
        file write `fh' `"<tr><td>`sy'</td><td>`iy'</td><td class=r>`c1'</td><td class="r ext">`c2'</td><td class=r>`c3'</td><td class=r>`c4'</td><td class="r ext">`c5'</td><td class=r>`c6'</td><td class="r ext">`c7'</td></tr>"' _n
    }
    file write `fh' "</tbody></table></div>" _n

    // Correlations: aligned (survey t vs income t-1) and, for contrast, the
    // naive same-calendar-year pairing.
    local t33_rows ""
    local k = 0
    foreach vars in "pan_chg tk_chg" "pan_chg tk_chg_same" "pov_rate_w tk_pov" "pov_rate_w tk_pov_same" {
        local ++k
        local what = cond(`k' <= 2, "Median, year-on-year change", "Poverty rate")
        local how  = cond(mod(`k', 2) == 1, "aligned (survey t vs income t&minus;1)", "same calendar year")
        capture quietly corr `vars'
        if _rc == 0 {
            local rr = string(r(rho), "%4.2f")
            local nn = r(N)
        }
        else {
            local rr "—"
            local nn 0
        }
        local t33_rows `"`t33_rows'<tr><td>`what'</td><td>`how'</td><td class=r>`rr'</td><td class=r>`nn'</td></tr>"'
    }
    file write `fh' `"<div class=scroll><table><thead><tr><th>Series</th><th>Pairing</th><th class=r>Correlation</th><th class=r>N years</th></tr></thead><tbody>`t33_rows'</tbody></table></div>"' _n
}

/* -------- TABLES 34-37: LONG-TERM SICK OR DISABLED (dlltsd) AND WORK -------- */
// FI adaptation (2026-12-18, tiinasav): new Tables 34-37, no PL equivalent.
// They come from input_processing/diag_disabled_work_FI.do, which this report
// runs here. It reads the 02 file (saved by 02_create_variables_FI.do before
// it calls this report) and the raw 01 file, and saves
// diag_dlltsd_src_by_year.dta and three diag_dis_work_*.dta files in the data
// folder; its CSV files, text summary and log go to output/diag_disabled_work
// at the repository root. It runs under capture: if it stops, the rest of the
// report is still written and Table 34 says so. It sets set type double
// while it runs, so the setting of this script is restored after the call.
local t34_type "`c(type)'"
local t34_out "`work_path'/../output/diag_disabled_work"
capture mkdir "`work_path'/../output"
capture noisily do "`work_path'/diag_disabled_work_FI.do" "`data_path'" "`t34_out'"
local t34_rc = _rc
capture log close diagwork
set type `t34_type'

* Definitions of the work measures A-F, shown with Table 35 and referred to by
* Tables 36-37
local t34_dl `"<dl><dt>A</dt><dd>employed at the interview (<code>les_c4</code> = 1, the model's status);</dd><dt>B</dt><dd>usual weekly hours in the main job above 0 at the interview (PL060);</dd><dt>C</dt><dd>at least one month of work in the income reference year, the calendar year before the interview (PL211A-PL211L codes 1-4: employee or self-employed, full- or part-time);</dd><dt>D</dt><dd>labour income in the income reference year (PY010G + PY050G above 0);</dd><dt>E</dt><dd>any of B, C or D;</dd><dt>F</dt><dd>months of work or labour income in the survey year itself, read from the person's next wave (whose income reference year it is); only persons with a next wave, counted in n (F).</dd></dl>"'

* Table 34: source of dlltsd by year
file write `fh' `"<h2 id=t34>Table 34: Source of the disability status (<code>dlltsd</code>) by year<span class=fi-only-badge>FI only — country filter does not apply</span></h2>"' _n
if `t34_rc' != 0 {
    file write `fh' `"<p class=meta style=color:#c0392b>diag_disabled_work_FI.do stopped with error r(`t34_rc') in this run; see its log in <code>output/diag_disabled_work</code>. Tables 34-37 below come from its previous run, if there is one: check the run date in each Source line.</p>"' _n
}
if fileexists("`data_path'/diag_dlltsd_src_by_year.dta") == 0 {
    file write `fh' `"<p class=meta style=color:#c0392b><code>diag_dlltsd_src_by_year.dta</code> not found in <code>`data_path'</code>. It is made by <code>input_processing/diag_disabled_work_FI.do</code>, which needs the 01 and 02 files.</p>"' _n
}
else {
    use "`data_path'/diag_dlltsd_src_by_year.dta", clear
    sort swv
    local t34_run : char _dta[dwk_run]
    local t34_ages : char _dta[dwk_ages]
    file write `fh' `"<p class=meta><span class="src-badge src-gen">GENERATED — diag_disabled_work_FI.do</span>Source: <code>diag_dlltsd_src_by_year.dta</code>, saved by <code>input_processing/diag_disabled_work_FI.do</code> (run by this report; this file from the run of `t34_run'). Persons aged `t34_ages' in the 02 file, matched to their raw 01 record. <b>Source</b> = the first raw variable in 02's order of precedence that sets the activity status <code>les_c3</code>, as in Table 29b but with the register variables split by code. <code>dlltsd</code> is read only from the self-defined main activity (PL030 = 6, PL031 = 8, PL032 = 4): a person whose status comes from any other source gets <code>dlltsd</code> = 0, and a person with no source gets &minus;9. Two of the other sources can hold disabled persons: RB210 = 4 (other inactive, to 2020) and RB211 = 4 (unable to work due to long-standing health problems, from 2021). <b>PL211 code 8</b> = at least one month unable to work due to health in the income reference year (the year before the survey), % of persons with monthly data. <b>GALI 1-2</b> = limited in usual activities because of health (PH030), % of selected respondents, weight PB080S. The other shares are dwt-weighted % of the persons; rows marked n are unweighted counts.</p>"' _n
    wb_head `fh'
    wb_row `fh' n          "Persons `t34_ages', n"                                  "%9.0fc"
    wb_row `fh' p_src1     "Source: self-defined main activity (PL030 / PL031 / PL032), %" "%5.1f"
    wb_row `fh' p_src2     "Source: PL040A (status in employment), %"               "%5.1f"
    wb_row `fh' p_src3     "Source: RB210 1-3 (at work, unemployed, retired), %"    "%5.1f"
    wb_row `fh' p_src4     "Source: RB210 4 (other inactive), %"                    "%5.1f"
    wb_row `fh' p_src5     "Source: RB211 4 (unable to work due to health), %"      "%5.1f"
    wb_row `fh' p_src6     "Source: RB211 other codes, %"                           "%5.1f"
    wb_row `fh' p_src7     "Source: age rule, %"                                    "%5.1f"
    wb_row `fh' p_src_none "No source (dlltsd = &minus;9), %"                       "%5.1f"
    wb_row `fh' n_rb210_4  "RB210 4 without a self-defined status, n"               "%9.0fc"
    wb_row `fh' n_rb211_4  "RB211 4 without a self-defined status, n"               "%9.0fc"
    wb_row `fh' p_dis_self "Self-defined status disabled, % of persons"             "%5.1f"
    wb_row `fh' sh_dis     "dlltsd = 1, % of persons with dlltsd observed"          "%5.1f"
    wb_row `fh' sh_dis_s1  "dlltsd = 1, % of persons with a self-defined status"    "%5.1f"
    wb_row `fh' p_m8       "PL211 code 8 in at least one month, %"                  "%5.1f"
    wb_row `fh' sh_gali    "GALI 1-2, % of selected respondents"                    "%5.1f"
    file write `fh' "</tbody></table></div>" _n
    file write `fh' `"<p class=meta>How to read: if <code>dlltsd</code> = 1 as a share of the persons with a self-defined status stays level while the self-defined source shrinks, a fall in the overall share comes from the coverage of the self-defined status, not from fewer disabled persons. &quot;Self-defined status disabled&quot; is before 02's rule that sets <code>dlltsd</code> = 0 for the retired. The two n rows count the persons whom 02 sets to <code>dlltsd</code> = 0 only because their status comes from the register variable.</p>"' _n
}

* Table 35: work by definition of disability, pooled years
file write `fh' `"<h2 id=t35>Table 35: Work among the long-term sick or disabled, by definition, pooled years<span class=fi-only-badge>FI only — country filter does not apply</span></h2>"' _n
if fileexists("`data_path'/diag_dis_work_groups.dta") == 0 {
    file write `fh' `"<p class=meta style=color:#c0392b><code>diag_dis_work_groups.dta</code> not found in <code>`data_path'</code>; see Table 34.</p>"' _n
}
else {
    use "`data_path'/diag_dis_work_groups.dta", clear
    sort row
    local t35_run : char _dta[dwk_run]
    local t35_ages : char _dta[dwk_ages]
    local t35_pool : char _dta[dwk_pool]
    local t35_ov1 : char _dta[dwk_ov1]
    local t35_ov1n : char _dta[dwk_ov1n]
    local t35_ov2 : char _dta[dwk_ov2]
    local t35_ov2n : char _dta[dwk_ov2n]
    file write `fh' `"<p class=meta><span class="src-badge src-gen">GENERATED — diag_disabled_work_FI.do</span>Source: <code>diag_dis_work_groups.dta</code> (run of `t35_run'). Persons aged `t35_ages', survey years `t35_pool' pooled (2021 is the first year of PL032). Rows: <code>dlltsd</code> = 1 as the model uses it; the same self-defined status before 02's retirement rule; GALI (PH030), which only the household's selected respondent answers, so the GALI rows use the selected respondents and weight PB080S; <code>dlltsd</code> = 0 and all persons for reference (weight dwt). Persons, 1000 per year = weighted count averaged over the pooled years; the dwt weights come before the reweighting of 04 and 05, so it only approximates the population. Labour income in EUR per year, current prices, among those with D = 1. Work measures, weighted % of the row:</p>"' _n
    file write `fh' `"`t34_dl'"' _n
    local t35_l_dis_mod  "<code>dlltsd</code> = 1 (model)"
    local t35_l_dis_self "Self-defined disabled, before the retirement rule"
    local t35_l_gali_sev "GALI 1: severely limited"
    local t35_l_gali_any "GALI 1-2: limited"
    local t35_l_gali_no  "GALI 3: not limited"
    local t35_l_not_dis  "<code>dlltsd</code> = 0"
    local t35_l_all      "All persons"
    file write `fh' `"<div class=scroll><table><thead><tr><th>Group</th><th>Weight</th><th class=r>n</th><th class=r>Persons, 1000 per year</th><th class=r>A, %</th><th class=r>B, %</th><th class=r>C, %</th><th class=r>D, %</th><th class=r>E, %</th><th class=r>F, %</th><th class=r>n (F)</th><th class=r>Median labour income, EUR/yr (IQR)</th><th class=r>Median months of work (C = 1)</th></tr></thead><tbody>"' _n
    local N = _N
    forvalues i = 1/`N' {
        local g = group[`i']
        local gl "`t35_l_`g''"
        local wl = cond(weight[`i'] == "w_sel", "PB080S", "dwt")
        local c_n = trim(string(n[`i'], "%9.0fc"))
        if n[`i'] < 30 local c_n "`c_n' (n &lt; 30)"
        local c_p = trim(string(pop[`i'], "%9.0fc"))
        foreach m in a b c d e f {
            local c_`m' = cond(missing(w_`m'[`i']), "—", trim(string(w_`m'[`i'], "%5.1f")))
        }
        local c_nf = trim(string(n_f[`i'], "%9.0fc"))
        local c_inc "—"
        if !missing(ylab_p50[`i']) local c_inc = trim(string(ylab_p50[`i'], "%9.0fc")) + " (" + trim(string(ylab_p25[`i'], "%9.0fc")) + "&ndash;" + trim(string(ylab_p75[`i'], "%9.0fc")) + ")"
        local c_mw = cond(missing(mw_p50[`i']), "—", trim(string(mw_p50[`i'], "%3.0f")))
        file write `fh' `"<tr><td>`gl'</td><td>`wl'</td><td class=r>`c_n'</td><td class=r>`c_p'</td><td class=r>`c_a'</td><td class=r>`c_b'</td><td class=r>`c_c'</td><td class=r>`c_d'</td><td class=r>`c_e'</td><td class=r>`c_f'</td><td class=r>`c_nf'</td><td class=r>`c_inc'</td><td class=r>`c_mw'</td></tr>"' _n
    }
    file write `fh' "</tbody></table></div>" _n
    file write `fh' `"<p class=meta>Overlap of the two definitions (selected respondents, pooled years, weight PB080S): of the persons with <code>dlltsd</code> = 1, `t35_ov1' % are GALI-limited (1-2) (n = `t35_ov1n'); of the GALI-limited, `t35_ov2' % have <code>dlltsd</code> = 1 (n = `t35_ov2n').</p>"' _n
    file write `fh' `"<p class=meta>A and B are 0 for <code>dlltsd</code> = 1 by construction: it is a main activity status, so these persons do not report work as their main activity at the interview. C-F show work done alongside it, such as part-time work on a partial disability pension. C and D refer to the year before the interview and so also include work done before a person became disabled; F refers to the same year as the status. In the simulation, <code>Person.atRiskOfWork()</code> leaves persons with <code>dlltsd</code> = 1 out of labour supply, so there they never work.</p>"' _n
}

* Table 36: dlltsd = 1 by year
file write `fh' `"<h2 id=t36>Table 36: <code>dlltsd</code> = 1 by year: share and work<span class=fi-only-badge>FI only — country filter does not apply</span></h2>"' _n
if fileexists("`data_path'/diag_dis_work_by_year.dta") == 0 {
    file write `fh' `"<p class=meta style=color:#c0392b><code>diag_dis_work_by_year.dta</code> not found in <code>`data_path'</code>; see Table 34.</p>"' _n
}
else {
    use "`data_path'/diag_dis_work_by_year.dta", clear
    sort swv
    local t36_run : char _dta[dwk_run]
    local t36_ages : char _dta[dwk_ages]
    file write `fh' `"<p class=meta><span class="src-badge src-gen">GENERATED — diag_disabled_work_FI.do</span>Source: <code>diag_dis_work_by_year.dta</code> (run of `t36_run'). Persons aged `t36_ages' with <code>dlltsd</code> = 1, each survey year. Share = dwt-weighted % of the persons with <code>dlltsd</code> observed (as in Table 34). Work measures A-F as defined under Table 35, weighted % of the persons with <code>dlltsd</code> = 1. F is missing in the last year, which has no next wave. Read the levels before 2021 with Table 34: the share of <code>dlltsd</code> = 1 depends on how many persons have a self-defined status.</p>"' _n
    wb_head `fh'
    wb_row `fh' sh_dis   "dlltsd = 1, % of persons"                          "%5.1f"
    wb_row `fh' n        "Persons with dlltsd = 1, n"                        "%9.0fc"
    wb_row `fh' pop      "Persons with dlltsd = 1, 1000"                     "%9.0fc"
    wb_row `fh' w_a      "A Employed at the interview, %"                    "%5.1f"
    wb_row `fh' w_b      "B Weekly hours above 0, %"                         "%5.1f"
    wb_row `fh' w_c      "C At least one month of work, %"                   "%5.1f"
    wb_row `fh' w_d      "D Labour income, %"                                "%5.1f"
    wb_row `fh' w_e      "E Any of B-D, %"                                   "%5.1f"
    wb_row `fh' w_f      "F Work in the survey year (next wave), %"          "%5.1f"
    wb_row `fh' n_f      "n (F)"                                             "%9.0fc"
    wb_row `fh' ylab_p50 "Median labour income, EUR/yr (D = 1)"             "%9.0fc"
    wb_row `fh' mw_p50   "Median months of work (C = 1)"                     "%3.0f"
    file write `fh' "</tbody></table></div>" _n
}

* Table 37: dlltsd = 1 by age band and sex, pooled years
file write `fh' `"<h2 id=t37>Table 37: <code>dlltsd</code> = 1 by age band and sex: work, pooled years<span class=fi-only-badge>FI only — country filter does not apply</span></h2>"' _n
if fileexists("`data_path'/diag_dis_work_age_sex.dta") == 0 {
    file write `fh' `"<p class=meta style=color:#c0392b><code>diag_dis_work_age_sex.dta</code> not found in <code>`data_path'</code>; see Table 34.</p>"' _n
}
else {
    use "`data_path'/diag_dis_work_age_sex.dta", clear
    sort ageb dgn
    local t37_run : char _dta[dwk_run]
    local t37_ages : char _dta[dwk_ages]
    local t37_pool : char _dta[dwk_pool]
    gettoken t37_amin t37_rest : t37_ages, parse("-")
    local t37_amax = substr("`t37_rest'", 2, .)
    local t37_age1 "`t37_amin'-29"
    local t37_age2 "30-44"
    local t37_age3 "45-54"
    local t37_age4 "55-`t37_amax'"
    local t37_sex0 "Women"
    local t37_sex1 "Men"
    local t37_sex9 "Both"
    file write `fh' `"<p class=meta><span class="src-badge src-gen">GENERATED — diag_disabled_work_FI.do</span>Source: <code>diag_dis_work_age_sex.dta</code> (run of `t37_run'). Persons aged `t37_ages' with <code>dlltsd</code> = 1, survey years `t37_pool' pooled, weight dwt. Work measures A-F as defined under Table 35. Rows with n below 30 are marked.</p>"' _n
    file write `fh' `"<div class=scroll><table><thead><tr><th>Age</th><th>Sex</th><th class=r>n</th><th class=r>Persons, 1000 per year</th><th class=r>A, %</th><th class=r>B, %</th><th class=r>C, %</th><th class=r>D, %</th><th class=r>E, %</th><th class=r>F, %</th><th class=r>n (F)</th><th class=r>Median labour income, EUR/yr (IQR)</th><th class=r>Median months of work (C = 1)</th></tr></thead><tbody>"' _n
    local N = _N
    forvalues i = 1/`N' {
        local a = ageb[`i']
        local s = dgn[`i']
        local al "`t37_age`a''"
        local sl "`t37_sex`s''"
        local trs = cond(`s' == 9, " style=font-weight:600", "")
        local c_n = trim(string(n[`i'], "%9.0fc"))
        if n[`i'] < 30 local c_n "`c_n' (n &lt; 30)"
        local c_p = trim(string(pop[`i'], "%9.0fc"))
        foreach m in a b c d e f {
            local c_`m' = cond(missing(w_`m'[`i']), "—", trim(string(w_`m'[`i'], "%5.1f")))
        }
        local c_nf = trim(string(n_f[`i'], "%9.0fc"))
        local c_inc "—"
        if !missing(ylab_p50[`i']) local c_inc = trim(string(ylab_p50[`i'], "%9.0fc")) + " (" + trim(string(ylab_p25[`i'], "%9.0fc")) + "&ndash;" + trim(string(ylab_p75[`i'], "%9.0fc")) + ")"
        local c_mw = cond(missing(mw_p50[`i']), "—", trim(string(mw_p50[`i'], "%3.0f")))
        file write `fh' `"<tr`trs'><td>`al'</td><td>`sl'</td><td class=r>`c_n'</td><td class=r>`c_p'</td><td class=r>`c_a'</td><td class=r>`c_b'</td><td class=r>`c_c'</td><td class=r>`c_d'</td><td class=r>`c_e'</td><td class=r>`c_f'</td><td class=r>`c_nf'</td><td class=r>`c_inc'</td><td class=r>`c_mw'</td></tr>"' _n
    }
    file write `fh' "</tbody></table></div>" _n
}

* Table 38: dlltsd = 1 at or above the pension age, by year
// FI adaptation (2026-12-18, tiinasav): new Table 38, no PL equivalent. It
// counts the rows that a rule "disabled at or above the pension age ->
// retired, dlltsd = 0" would change. The file is saved by
// 02_create_variables_FI.do at the end of its dlltsd block, after all of
// 02's activity and disability rules.
file write `fh' `"<h2 id=t38>Table 38: <code>dlltsd</code> = 1 at or above the pension age, by year<span class=fi-only-badge>FI only — country filter does not apply</span></h2>"' _n
if fileexists("`data_path'/diag_dis_over_pension_by_year.dta") == 0 {
    file write `fh' `"<p class=meta style=color:#c0392b><code>diag_dis_over_pension_by_year.dta</code> not found in <code>`data_path'</code> — run 02_create_variables_FI.do first.</p>"' _n
}
else {
    use "`data_path'/diag_dis_over_pension_by_year.dta", clear
    sort swv
    file write `fh' `"<p class=meta><span class="src-badge src-gen">GENERATED — DLLTSD section</span>Source: <code>diag_dis_over_pension_by_year.dta</code> saved by 02_create_variables_FI.do, after all of 02's activity and disability rules. Persons with a P-file record, unweighted counts. <b>Pension age</b> = the lowest old-age pension age of the interview year and sex, from <code>input/FI/scenario_retirementAgeFixed.xlsx</code> (sheet Retirement_age, the same file Java reads as <code>FixedRetirementAge</code>; interview years before its first year take that year's age). In Finland a disability pension turns into an old-age pension at this age. The rows <code>dlltsd</code> = 1 at or above it are therefore the persons whom a rule &quot;disabled at or above the pension age &rarr; retired (<code>les_c4</code> = 4), <code>dlltsd</code> = 0&quot; would change. They still give &quot;permanently disabled&quot; as their main activity (PL030 = 6, PL031 = 8, PL032 = 4) after the pension age. Self-reported pensioners with disability benefits below the pension age, whom 02 codes as disabled (<code>flag_dis_reclass</code>), are already retired at this age. <b>Work</b> = labour income in the income year, the year before the survey (PY010G or PY050G above 0), or usual weekly hours above 0 at the interview (PL060). Persons aged 75 or over are all retired by 02's forced-retirement rule.</p>"' _n
    wb_head `fh'
    wb_row `fh' n_ovp      "Persons at or above the pension age, n"                         "%9.0fc"
    wb_row `fh' sh_ret_ovp "of whom retired (les_c4 = 4), %"                                "%5.1f"
    wb_row `fh' n_dis      "Persons with dlltsd = 1, all ages, n"                           "%9.0fc"
    wb_row `fh' n_aff      "dlltsd = 1 at or above the pension age, n (rows the rule would change)" "%9.0fc"
    wb_row `fh' sh_aff_ovp "&nbsp;&nbsp;% of persons at or above the pension age"           "%5.1f"
    wb_row `fh' sh_aff_dis "&nbsp;&nbsp;% of all persons with dlltsd = 1"                   "%5.1f"
    wb_row `fh' sh_aff_p   "&nbsp;&nbsp;% of all persons with a P-file record"              "%5.2f"
    wb_row `fh' n_aff_a1   "&nbsp;&nbsp;of whom aged below 65, n"                           "%9.0fc"
    wb_row `fh' n_aff_a2   "&nbsp;&nbsp;of whom aged 65-69, n"                              "%9.0fc"
    wb_row `fh' n_aff_a3   "&nbsp;&nbsp;of whom aged 70-74, n"                              "%9.0fc"
    wb_row `fh' n_aff_men  "&nbsp;&nbsp;of whom men, n"                                     "%9.0fc"
    wb_row `fh' n_aff_pyd  "&nbsp;&nbsp;of whom disability benefits in the income year (PY130G above 0), n" "%9.0fc"
    wb_row `fh' n_aff_work "&nbsp;&nbsp;of whom work (labour income or weekly hours above 0), n" "%9.0fc"
    file write `fh' "</tbody></table></div>" _n
}

/* FOOTER */
// FI adaptation (2026-07-10, tiinasav): apply the default country filter
// selected above (see the "default the country filter to FI" comment) - the
// <select>'s "selected" attribute only affects the widget's own display, not
// which rows/blocks are actually hidden, so filterCountry() must also run
// once against the now-fully-written DOM.
if "`default_country'" != "all" {
    file write `fh' `"<script>filterCountry('`default_country'')</script>"' _n
}
file write `fh' "</body></html>" _n
file close `fh'

// FI adaptation (2026-09-04, tiinasav): single copy from local /tmp (where
// every "file write" above actually landed - see the matching note by
// `outfile_local''s own definition) to the real network destination. This
// is the only write that touches the network mount.
// FI adaptation (2026-09-04, tiinasav): a real run confirmed this script
// works once the LEFTOVER outfile from an earlier, pre-fix crashed run is
// removed - a still-open/locked handle on this FUSE/GVFS mount can survive
// past the crashed session that created it, and a plain "shell rm" from a
// fresh session doesn't always clear it either (needed a manual delete
// once). Originally this was gated on "capture confirm file ... if _rc==0
// shell rm ..." - removed that gate: `confirm file'/fileexists() are
// already known to report a false "not found" on this exact mount even
// when the file exists (see index_FI.do's own Tab-1 note, same root
// finding) - which would skip the "shell rm" precisely when it's needed
// most. "capture shell rm" unconditionally, every run, is the same
// always-attempt-don't-pre-check approach already used elsewhere in this
// pipeline for the identical reason.
capture shell rm "`outfile'"
shell cp "`outfile_local'" "`outfile'"

display " "
display "HTML saved to:"
display "  `outfile'"
display "Open in any browser. Use browser Print → Save as PDF to export PDF."
display " "


/* ============================================================
   INDEX.HTML — tabbed landing page
   ============================================================ */
// FI adaptation (2026-07-29, tiinasav): the inline index.html-building code
// that used to live here was moved to its own file, index_FI.do, and is now
// called from there. Reason: this section only ever ran as part of a full
// 02B run, so index.html only got refreshed when 02B ran - but 03/03B
// always finish chronologically AFTER 02/02B, so a normal 02-then-03
// pipeline run left index.html's "03B" tab permanently stuck on a stale
// "not found" note even after benefitunit_summary_FI.html existed on disk
// (reported by a real run - the file existed on disk, but index.html
// hadn't been regenerated since before 03B produced it). index_FI.do is
// now called from the end of BOTH this script (below) and
// 03_create_benefit_units_FI.do (after its own 03B call), so index.html
// always reflects current on-disk state for both reports, regardless of
// which one ran most recently. See index_FI.do's own header for detail.
do "$dir_do/index_FI.do"
