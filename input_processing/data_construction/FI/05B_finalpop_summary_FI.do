/*******************************************************************************
* PROJECT:          SimPathsFI
* DO-FILE NAME:     05B_finalpop_summary_FI.do
* DESCRIPTION:      Produces an HTML summary of
*                   05_drop_hholds_slice_and_refactoring_FI.do's work: how
*                   many rows the real household drop removes, whether the
*                   PL-inherited single-child reassignment fix ever fires
*                   for FI, the population-rescaling multiplier by year, and
*                   the final simulation-ready population size by year.
*
* OUTPUT:           finalpop_summary_FI.html (open in any browser)
*
* AUTHORS:          Tiina Sävilammi
* LAST UPDATE:      December 2026 TS
********************************************************************************
* HOW TO RUN
* ----------
* Option A — automatically at the end of 05_drop_hholds_slice_and_refactoring_FI.do:
*   That script now calls "do $dir_do/05B_finalpop_summary_FI.do" as its own
*   last step, once its own diag_05_*.dta files exist, so
*   finalpop_summary_FI.html is always regenerated immediately after a 05
*   run - no separate manual step required.
*
* Option B — standalone, any time during development:
*   Run 00A_master_conditions_FI.do first in this Stata session (it now
*   sets $dir_work/$dir_data itself, as well as $country - see that
*   file's own "DEFINE DIRECTORIES" section, moved there 2026-08-25 from
*   00_master_data_set_construction_FI.do) - then run this file
*   directly. The CONFIGURATION section below checks these globals are
*   present and stops with a clear error if not, rather than silently
*   guessing.
*
* STATUS (2026-07-30, tiinasav): first version, mirroring
* 04B_reweight_summary_FI.do's structure and conventions (same CSS/table
* styling, Contents anchor pattern, plain-English Overview section,
* OK/FAIL-style status coloring for the two structural checks).
*******************************************************************************/


/* ============================================================
   CONFIGURATION
   ============================================================ */
local missing_globals ""
if "${dir_work}" == "" local missing_globals "`missing_globals' dir_work"
if "${dir_data}" == "" local missing_globals "`missing_globals' dir_data"
if "${country}"  == "" local missing_globals "`missing_globals' country"
if "${first_sim_year}"    == "" local missing_globals "`missing_globals' first_sim_year"
if "${last_sim_year}"     == "" local missing_globals "`missing_globals' last_sim_year"

if `"`missing_globals'"' != "" {
    display as error "ERROR: required global(s) not set:`missing_globals'"
    display as error "Run 00A_master_conditions_FI.do first (it sets dir_work/dir_data and country) - both this pipeline's master scripts now require it to have already been run, rather than calling it themselves - then re-run this file."
    exit 198
}

local work_path "${dir_work}"
local cc        "${country}"
local data_path "${dir_data}"

local outfile "`work_path'/finalpop_summary_`cc'.html"


/* ============================================================
   SETUP
   ============================================================ */

cap log close
set more off

display " "
display "========================================================"
display "Final population summary — `cc'"
display "Data:   `data_path'"
display "Output: `outfile'"
display "========================================================"


/* ============================================================
   WRITE HTML
   ============================================================ */

local ts = c(current_date) + " " + c(current_time)

// FI adaptation (2026-09-04, tiinasav): same fix as
// 02B_panel_summary_FI.do (see its own note by this same line) - `fh' stays
// open for many "file write" calls, which hit "I/O error r(691)" on the
// network (GVFS/SMB) mount in sibling scripts. Route the write through
// local disk, copy to the real destination once at the end.
local outfile_local "/tmp/simpathsfi_finalpop_summary_`cc'.html"
if fileexists("`outfile_local'") shell rm "`outfile_local'"

tempname fh
file open `fh' using "`outfile_local'", write replace

/* HEAD */
file write `fh' "<!DOCTYPE html>" _n
file write `fh' `"<html lang="en">"' _n
file write `fh' "<head><meta charset=UTF-8>" _n
file write `fh' "<title>Final Population Summary</title>" _n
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
file write `fh' ".fi-only-badge{display:inline-block;margin-left:.6rem;padding:1px 8px;font-size:10px;font-weight:600;color:#7c2d12;background:#fef3c7;border-radius:10px;vertical-align:middle}" _n
file write `fh' ".toc{columns:2;column-gap:2.5rem;font-size:13px;line-height:1.5;margin:0 0 1.5rem;max-width:1000px}" _n
file write `fh' ".toc li{margin-bottom:3px;break-inside:avoid}" _n
file write `fh' ".toc a{color:#1d4ed8;text-decoration:none}" _n
file write `fh' ".toc a:hover{text-decoration:underline}" _n
file write `fh' "</style>" _n
file write `fh' "</head><body>" _n

/* HEADER */
file write `fh' "<h1>Final Population Summary</h1>" _n
file write `fh' `"<p class=meta>Generated: `ts'&nbsp;&nbsp;Country: `cc'&nbsp;&nbsp;Data: `data_path'</p>"' _n
* FI adaptation (2026-09-25, tiinasav): run time of 05_drop_hholds_slice_and_refactoring_FI.do, from the global
* rt_secs_dc05 it sets right before calling this report.
if "${rt_secs_dc05}" != "" {
    local rt_s = ${rt_secs_dc05}
    local rt_txt "`rt_s' s"
    if `rt_s' >= 60 local rt_txt = trim(string(`rt_s' / 60, "%9.1f")) + " min (`rt_s' s)"
    file write `fh' `"<p class=meta>Run time of 05_drop_hholds_slice_and_refactoring_FI.do: <b>`rt_txt'</b>.</p>"' _n
}

/* OVERVIEW */
file write `fh' `"<h2 id=overview>Overview</h2>"' _n
file write `fh' `"<p class=meta style=max-width:1000px>04_reweight_FI.do only ever <i>flags</i> and reweights incomplete households - it never removes them. This script does the actual removal, rescales the surviving households' weights so the population total matches Finland's real population, and slices the result into one file per simulation year under the final variable-naming codebook the Java model expects. This is the last data-construction step before a starting population is ready to feed into SimPathsFI.</p>"' _n
file write `fh' `"<p class=meta style=max-width:1000px><b>1. Dropping incomplete households:</b> rows flagged <code>dropHH == 1</code> (by 03) and rows with a zero final weight (from 04's reweighting) are removed here - see Table 1 for exactly how many rows that is. A second zero-weight drop runs later, after weights are rescaled to Finland's population (see point 3 and Table 2b) - rounding during that rescale can turn a small positive weight into exactly zero, which the first drop cannot catch since it runs before rescaling happens.</p>"' _n
file write `fh' `"<p class=meta style=max-width:1000px><b>2. A narrow, PL-specific safety check:</b> the original script includes a fix for one specific household composition issue found in Poland's data (a child recorded in their mother's benefit unit but not her household, for one year) - kept here as a harmless no-op unless the exact same condition (a household with zero adults) occurs in Finland's data too. Table 2 shows whether it ever actually fires for FI.</p>"' _n
file write `fh' `"<p class=meta style=max-width:1000px><b>3. Rescaling weights to Finland's population:</b> survey weights only add up to the surveyed sample, not the real population - a multiplier (Finland's total population that year, divided by the sum of survey weights) is applied to every household's weight so simulated outcomes represent the whole country, not just the sample. Table 3 shows this multiplier by year.</p>"' _n
file write `fh' `"<p class=meta style=max-width:1000px><b>4. Year slicing and renaming:</b> the final panel is split into one file per year ($first_sim_year-$last_sim_year) and every variable is renamed to the simulation codebook (e.g. <code>idhh</code> to <code>idHh</code>, <code>dgn</code> to <code>demMaleFlag</code>). Table 4 shows the final population size, by year - the number the simulation actually starts from, downstream of every drop/reweight/rescale step in 03-05 (compare against 04_reweight_FI.do's own summary, whose final table is a pre-05-drop "before" snapshot of the same population).</p>"' _n

/* CONTENTS */
file write `fh' `"<h2 id=toc>Contents</h2>"' _n
file write `fh' "<ul class=toc>" _n
file write `fh' `"<li><a href=#overview>Overview</a></li>"' _n
file write `fh' `"<li><a href=#t1>Table 1: Row drop summary</a></li>"' _n
file write `fh' `"<li><a href=#t2>Table 2: Single-child reassignment check</a></li>"' _n
file write `fh' `"<li><a href=#t2b>Table 2b: Zero-weight rows reintroduced by rescaling</a></li>"' _n
file write `fh' `"<li><a href=#t3>Table 3: Population-weight multiplier, by year</a></li>"' _n
file write `fh' `"<li><a href=#t4>Table 4: Final population size, by year</a></li>"' _n
file write `fh' "</ul>" _n


/* -------- SECTION 1: ROW DROP SUMMARY -------- */
file write `fh' `"<h2 id=t1>Table 1: Row drop summary<span class=fi-only-badge>FI only</span></h2>"' _n
file write `fh' `"<p class=meta>Source: <code>diag_05_drop_summary.dta</code> saved by 05_drop_hholds_slice_and_refactoring_FI.do. <b>N start</b> = rows from 04's output, before any drop in this script. <b>N dropped (dropHH)</b> = rows removed because 03 flagged their household as incomplete. <b>N dropped (zero weight)</b> = rows removed because their final weight was exactly zero. <b>N after drops</b> = rows remaining, going into the population-rescaling step.</p>"' _n

if fileexists("`data_path'/diag_05_drop_summary.dta") == 0 {
    file write `fh' `"<p class=meta style=color:#c0392b>File not found in <code>`data_path'</code> — run 05_drop_hholds_slice_and_refactoring_FI.do first.</p>"' _n
    display "Section 1: file NOT found"
}
else {
    display "Section 1: file found — loading"
    use "`data_path'/diag_05_drop_summary.dta", clear

    file write `fh' `"<div class=scroll><table><thead><tr><th class=r>N start</th><th class=r>N dropped (dropHH)</th><th class=r>N dropped (zero weight)</th><th class=r>N after drops</th></tr></thead><tbody>"' _n

    local n0   = string(n_start[1],            "%12.0fc")
    local ndh  = string(n_dropped_hh_rows[1],  "%12.0fc")
    local nzw  = string(n_zero_weight_rows[1], "%12.0fc")
    local naft = string(n_after_drops[1],      "%12.0fc")
    file write `fh' `"<tr><td class=r>`n0'</td><td class=r>`ndh'</td><td class=r>`nzw'</td><td class=r>`naft'</td></tr>"' _n
    file write `fh' "</tbody></table></div>" _n
}


/* -------- SECTION 2: SINGLE-CHILD REASSIGNMENT CHECK -------- */
file write `fh' `"<h2 id=t2>Table 2: Single-child reassignment check<span class=fi-only-badge>FI only</span></h2>"' _n
file write `fh' `"<p class=meta>Source: <code>diag_05_reassignment.dta</code> saved by 05_drop_hholds_slice_and_refactoring_FI.do. Counts rows where a household had zero adults and so had its <code>idhh</code> reassigned by the PL-inherited fix described in the Overview above.</p>"' _n

if fileexists("`data_path'/diag_05_reassignment.dta") == 0 {
    file write `fh' `"<p class=meta style=color:#c0392b>File not found in <code>`data_path'</code> — run 05_drop_hholds_slice_and_refactoring_FI.do first.</p>"' _n
    display "Section 2: file NOT found"
}
else {
    display "Section 2: file found — loading"
    use "`data_path'/diag_05_reassignment.dta", clear

    local n_reassigned = n_reassigned_rows[1]
    local reassign_status = cond(`n_reassigned' == 0, "OK (never fires)", "CHECK")
    local reassign_color  = cond(`n_reassigned' == 0, "#1a7f37", "#c0392b")

    file write `fh' `"<div class=scroll><table><thead><tr><th class=r>N rows reassigned</th><th class=r>Status</th></tr></thead><tbody>"' _n
    file write `fh' `"<tr><td class=r>`=string(`n_reassigned', "%9.0fc")'</td><td class=r style=color:`reassign_color';font-weight:600>`reassign_status'</td></tr>"' _n
    file write `fh' "</tbody></table></div>" _n

    if `n_reassigned' > 0 {
        file write `fh' `"<p class=meta style="background:#fdecea;border-left:3px solid #c0392b;padding:.5rem .8rem;max-width:1000px">This fix fired for FI's own data - verify by hand that the affected household(s) are a genuine case of the same issue found in Poland's data (a household member's <code>idhh</code> pointing to the wrong household for one year), rather than assuming the fix generalises correctly.</p>"' _n
    }
}


/* -------- SECTION 2b: ZERO-WEIGHT ROWS REINTRODUCED BY RESCALING -------- */
file write `fh' `"<h2 id=t2b>Table 2b: Zero-weight rows reintroduced by rescaling<span class=fi-only-badge>FI only</span></h2>"' _n
file write `fh' `"<p class=meta>Source: <code>diag_05_zerowt_after_rescale.dta</code> saved by 05_drop_hholds_slice_and_refactoring_FI.do. Table 1's zero-weight drop only ever runs on the weight BEFORE rescaling to Finland's population (FREQUENCY WEIGHTS section) - rounding a small positive weight against that year's multiplier can legitimately produce exactly 0, silently reintroducing a zero-weight row afterwards. This count is a second, later drop that catches exactly that case - a latent gap inherited unmodified from PL's own 05_drop_hholds_slice_and_refactoring_PL.do, first surfaced by FI's own data (2026-07-30).</p>"' _n

if fileexists("`data_path'/diag_05_zerowt_after_rescale.dta") == 0 {
    file write `fh' `"<p class=meta style=color:#c0392b>File not found in <code>`data_path'</code> — run 05_drop_hholds_slice_and_refactoring_FI.do first.</p>"' _n
    display "Section 2b: file NOT found"
}
else {
    display "Section 2b: file found — loading"
    use "`data_path'/diag_05_zerowt_after_rescale.dta", clear

    local n_zerowt_after = n_zerowt_after_rescale[1]
    local zerowt_status = cond(`n_zerowt_after' == 0, "OK (none found)", "ROWS DROPPED - see note")
    local zerowt_color  = cond(`n_zerowt_after' == 0, "#1a7f37", "#c0392b")

    file write `fh' `"<div class=scroll><table><thead><tr><th class=r>N rows dropped (dwt<=0 after rescaling)</th><th class=r>Status</th></tr></thead><tbody>"' _n
    file write `fh' `"<tr><td class=r>`=string(`n_zerowt_after', "%9.0fc")'</td><td class=r style=color:`zerowt_color';font-weight:600>`zerowt_status'</td></tr>"' _n
    file write `fh' "</tbody></table></div>" _n
}


/* -------- SECTION 3: POPULATION-WEIGHT MULTIPLIER BY YEAR -------- */
file write `fh' `"<h2 id=t3>Table 3: Population-weight multiplier, by year<span class=fi-only-badge>FI only</span></h2>"' _n
file write `fh' `"<p class=meta>Source: <code>diag_05_pop_weights_by_year.dta</code> saved by 05_drop_hholds_slice_and_refactoring_FI.do. <b>FI population</b> = Finland's total population that year (Eurostat demo_pjan, 1 January - see the <code>fi_pop_YYYY</code> globals in 00A_master_conditions_FI.do). <b>Survey population (weighted)</b> = sum of survey weights before rescaling. <b>Multiplier</b> = FI population / survey population - what every household's weight is scaled by.</p>"' _n

if fileexists("`data_path'/diag_05_pop_weights_by_year.dta") == 0 {
    file write `fh' `"<p class=meta style=color:#c0392b>File not found in <code>`data_path'</code> — run 05_drop_hholds_slice_and_refactoring_FI.do first.</p>"' _n
    display "Section 3: file NOT found"
}
else {
    display "Section 3: file found — loading"
    use "`data_path'/diag_05_pop_weights_by_year.dta", clear
    sort swv

    file write `fh' `"<div class=scroll><table><thead><tr><th>Year</th><th class=r>FI population</th><th class=r>Survey population (weighted)</th><th class=r>Multiplier</th></tr></thead><tbody>"' _n

    local nrows = _N
    forvalues i = 1/`nrows' {
        local yr_i  = string(swv[`i'])
        local fp_i  = string(fi_pop[`i'],     "%12.0fc")
        local sp_i  = string(surv_pop[`i'],   "%12.0fc")
        local mu_i  = string(multiplier[`i'], "%6.3f")
        file write `fh' `"<tr><td>`yr_i'</td><td class=r>`fp_i'</td><td class=r>`sp_i'</td><td class=r>`mu_i'</td></tr>"' _n
    }
    file write `fh' "</tbody></table></div>" _n
}


/* -------- SECTION 4: FINAL POPULATION SIZE BY YEAR -------- */
file write `fh' `"<h2 id=t4>Table 4: Final population size, by year<span class=fi-only-badge>FI only</span></h2>"' _n
file write `fh' `"<p class=meta>Source: <code>diag_05_final_population_by_year.dta</code> saved by 05_drop_hholds_slice_and_refactoring_FI.do, computed inside the year-slicing loop after every duplicate/consistency check but before the final variable renaming - this is the population size actually written to <code>population_initial_`cc'_YYYY.dta</code>, the file the Java simulation reads.</p>"' _n
* FI adaptation (2026-12-10, tiinasav): what the two columns count. 05
* counts every row of the year's slice ("quietly count"), so N persons
* includes children. Children are never dropped on their own, but 05 drops
* a whole household, children included, when any member has a missing
* value (dropHH) or the weight is zero. Taken from branch
* compassionate-sagan-ngg3sb (2026-09-21) with that drop added; the mean
* and 95 % CI across years from the same branch were left out, because
* each year's figure is a complete count, not an estimate.
file write `fh' `"<p class=meta><b>N persons</b> counts every person in that year's file, children included, not adults only. <b>N households</b> counts distinct <code>idhh</code> values in the same file. Both are counted after 05's drops: a household is dropped whole, children included, if any member has a missing value or its weight is zero.</p>"' _n
* FI adaptation (2026-12-10, tiinasav): EU-SILC is a rotating panel, so
* the year rows are overlapping cross-sections of the same people (the
* yearly slice is "keep if stm == year" on the pooled panel).
file write `fh' `"<p class=meta>Each row is a cross-section of the <b>same rotating panel</b>: a person stays in the panel for several consecutive waves with the same person identifier, so the same individual is counted again in each year they were interviewed. The rows therefore count person-years, not distinct people, and must not be summed. This does not affect a simulation run, which reads one year's file as its starting population.</p>"' _n

if fileexists("`data_path'/diag_05_final_population_by_year.dta") == 0 {
    file write `fh' `"<p class=meta style=color:#c0392b>File not found in <code>`data_path'</code> — run 05_drop_hholds_slice_and_refactoring_FI.do first.</p>"' _n
    display "Section 4: file NOT found"
}
else {
    display "Section 4: file found — loading"
    use "`data_path'/diag_05_final_population_by_year.dta", clear
    sort year

    file write `fh' `"<div class=scroll><table><thead><tr><th>Year</th><th class=r>N persons</th><th class=r>N households</th></tr></thead><tbody>"' _n

    local nrows = _N
    forvalues i = 1/`nrows' {
        local yr_i = string(year[`i'])
        local np_i = string(n_persons[`i'],    "%9.0fc")
        local nh_i = string(n_households[`i'], "%9.0fc")
        file write `fh' `"<tr><td>`yr_i'</td><td class=r>`np_i'</td><td class=r>`nh_i'</td></tr>"' _n
    }
    file write `fh' "</tbody></table></div>" _n
}


/* FOOTER */
file write `fh' "</body></html>" _n
file close `fh'

// FI adaptation (2026-09-04, tiinasav): single copy to the real network
// destination - see 02B_panel_summary_FI.do's matching note.
capture shell rm "`outfile'"
shell cp "`outfile_local'" "`outfile'"

display " "
display "HTML saved to:"
display "  `outfile'"
display "Open in any browser."
display " "
