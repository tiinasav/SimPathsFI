/*******************************************************************************
* PROJECT:          SimPathsFI
* DO-FILE NAME:     06B_summary_FI.do
* DESCRIPTION:      Produces an HTML summary of 06_check_yearly_data_FI.do's
*                   own regression-check statistics (N, mean, sd, min, max
*                   per variable, by year) for both the final simulation-ready
*                   population (05's output) and the pre-drop "fs" snapshot
*                   (04's output), plus a set of automated correctness checks
*                   (missing simulation years, entirely-missing variables, and
*                   a row-count cross-check against 05's/04's own recorded
*                   population sizes) that flag whether the check itself
*                   looks right, rather than just dumping numbers.
*
* OUTPUT:           yearly_data_check_summary_FI.html (open in any browser)
*
* AUTHORS:          Tiina Sävilammi
* LAST UPDATE:      September 2026 TS
********************************************************************************
* HOW TO RUN
* ----------
* Option A — automatically at the end of 06_check_yearly_data_FI.do:
*   That script calls "do $dir_do/06B_summary_FI.do" as its own last step,
*   once its own diag_06_*.dta files exist, so this HTML is always
*   regenerated immediately after a 06 run - no separate manual step
*   required.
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
* 05B_finalpop_summary_FI.do's structure and conventions (same CSS/table
* styling, Contents anchor pattern, plain-English Overview section,
* OK/CHECK-style status coloring).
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

local outfile "`work_path'/yearly_data_check_summary_`cc'.html"


/* ============================================================
   SETUP
   ============================================================ */

cap log close
set more off

display " "
display "========================================================"
display "Yearly data check summary — `cc'"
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
local outfile_local "/tmp/simpathsfi_yearly_data_check_summary_`cc'.html"
if fileexists("`outfile_local'") shell rm "`outfile_local'"

tempname fh
file open `fh' using "`outfile_local'", write replace

/* HEAD */
file write `fh' "<!DOCTYPE html>" _n
file write `fh' `"<html lang="en">"' _n
file write `fh' "<head><meta charset=UTF-8>" _n
file write `fh' "<title>Yearly Data Check Summary</title>" _n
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
file write `fh' "<h1>Yearly Data Check Summary</h1>" _n
file write `fh' `"<p class=meta>Generated: `ts'&nbsp;&nbsp;Country: `cc'&nbsp;&nbsp;Data: `data_path'</p>"' _n
* FI adaptation (2026-09-25, tiinasav): run time of 06_check_yearly_data_FI.do, from the global
* rt_secs_dc06 it sets right before calling this report.
if "${rt_secs_dc06}" != "" {
    local rt_s = ${rt_secs_dc06}
    local rt_txt "`rt_s' s"
    if `rt_s' >= 60 local rt_txt = trim(string(`rt_s' / 60, "%9.1f")) + " min (`rt_s' s)"
    file write `fh' `"<p class=meta>Run time of 06_check_yearly_data_FI.do: <b>`rt_txt'</b>.</p>"' _n
}

/* OVERVIEW */
file write `fh' `"<h2 id=overview>Overview</h2>"' _n
file write `fh' `"<p class=meta style=max-width:1000px>06_check_yearly_data_FI.do is a regression-check tool, not a data-production step - it computes descriptive statistics (N, mean, sd, min, max) for every variable, by year, on both 05's final simulation-ready population and 04's pre-drop "fs" snapshot, so an unexpected change after re-running the pipeline (a variable that goes entirely missing, a year that fails to appear, a population total that no longer matches) is easy to spot. It is read-only towards both source files - it never writes back into them.</p>"' _n
file write `fh' `"<p class=meta style=max-width:1000px><b>1. Correctness checks:</b> Tables 1 and 3 below are not the raw statistics themselves - they are automated checks run on top of those statistics: are all expected simulation years present, is any variable entirely missing (N=0) for some year, and does this script's own row count for each year match the population size 05/04 themselves recorded for that year. A clean run shows OK on every row.</p>"' _n
file write `fh' `"<p class=meta style=max-width:1000px><b>2. Full statistics tables:</b> Tables 2 and 4 are the underlying per-variable, per-year N/mean/sd/min/max this script computed - useful for spotting a subtler drift (e.g. a mean shifting between two runs) that the correctness checks above are not designed to catch.</p>"' _n

/* CONTENTS */
file write `fh' `"<h2 id=toc>Contents</h2>"' _n
file write `fh' "<ul class=toc>" _n
file write `fh' `"<li><a href=#overview>Overview</a></li>"' _n
file write `fh' `"<li><a href=#t1>Table 1: Correctness checks - final population</a></li>"' _n
file write `fh' `"<li><a href=#t2>Table 2: Summary statistics - final population, by year</a></li>"' _n
file write `fh' `"<li><a href=#t3>Table 3: Correctness checks - pre-drop population</a></li>"' _n
file write `fh' `"<li><a href=#t4>Table 4: Summary statistics - pre-drop population, by year</a></li>"' _n
file write `fh' "</ul>" _n


/* -------- SECTION 1/2: FINAL POPULATION (05's output) -------- */
file write `fh' `"<h2 id=t1>Table 1: Correctness checks - final population<span class=fi-only-badge>FI only</span></h2>"' _n
file write `fh' `"<p class=meta>Source: <code>diag_06_final_summary_stats.dta</code> saved by 06_check_yearly_data_FI.do, cross-checked against <code>diag_05_final_population_by_year.dta</code> saved by 05_drop_hholds_slice_and_refactoring_FI.do.</p>"' _n

if fileexists("`data_path'/diag_06_final_summary_stats.dta") == 0 {
    file write `fh' `"<p class=meta style=color:#c0392b>File not found in <code>`data_path'</code> — run 06_check_yearly_data_FI.do first.</p>"' _n
    file write `fh' `"<h2 id=t2>Table 2: Summary statistics - final population, by year<span class=fi-only-badge>FI only</span></h2>"' _n
    file write `fh' `"<p class=meta style=color:#c0392b>File not found in <code>`data_path'</code> — run 06_check_yearly_data_FI.do first.</p>"' _n
}
else {
    use "`data_path'/diag_06_final_summary_stats.dta", clear

    * Check A: are all expected simulation years present?
    local missing_years ""
    forvalues yr = $first_sim_year/$last_sim_year {
        quietly count if year == `yr'
        if r(N) == 0 local missing_years "`missing_years' `yr'"
    }
    local yearcheck_status = cond(`"`missing_years'"' == "", "OK", "CHECK")
    local yearcheck_color  = cond(`"`missing_years'"' == "", "#1a7f37", "#c0392b")
    local yearcheck_detail = cond(`"`missing_years'"' == "", "all years present", "missing:`missing_years'")

    * Check B: any variable entirely missing (N=0) for some year?
    quietly count if n == 0
    local n_zero_rows = r(N)
    local zerocheck_status = cond(`n_zero_rows' == 0, "OK", "CHECK")
    local zerocheck_color  = cond(`n_zero_rows' == 0, "#1a7f37", "#c0392b")
    local zerocheck_detail = "`n_zero_rows' variable-year row(s) with N=0"

    * Check C: row-count cross-check - idPers should be non-missing for
    * every real person, so its N for a year should exactly equal that
    * year's population size as 05 itself recorded it.
    local rowcheck_status "N/A"
    local rowcheck_color "#888"
    local rowcheck_detail "diag_05_final_population_by_year.dta not found"
    capture confirm file "`data_path'/diag_05_final_population_by_year.dta"
    if _rc == 0 {
        preserve
            keep if variable == "idPers"
            keep year n
            rename n n_from_06
            tempfile own_n_final
            save `own_n_final'
        restore
        preserve
            use "`data_path'/diag_05_final_population_by_year.dta", clear
            rename n_persons n_from_05
            keep year n_from_05
            quietly merge 1:1 year using `own_n_final'
            quietly count if n_from_06 != n_from_05
            local n_mismatch = r(N)
            if `n_mismatch' == 0 {
                local rowcheck_status "OK"
                local rowcheck_color "#1a7f37"
                local rowcheck_detail "idPers count matches 05's own recorded population for every year"
            }
            else {
                local rowcheck_status "CHECK"
                local rowcheck_color "#c0392b"
                local rowcheck_detail "`n_mismatch' year(s) disagree with 05's own recorded population"
            }
        restore
    }

    file write `fh' `"<div class=scroll><table><thead><tr><th>Check</th><th>Detail</th><th class=r>Status</th></tr></thead><tbody>"' _n
    file write `fh' `"<tr><td>All simulation years present</td><td>`yearcheck_detail'</td><td class=r style=color:`yearcheck_color';font-weight:600>`yearcheck_status'</td></tr>"' _n
    file write `fh' `"<tr><td>No variable entirely missing (N=0) in any year</td><td>`zerocheck_detail'</td><td class=r style=color:`zerocheck_color';font-weight:600>`zerocheck_status'</td></tr>"' _n
    file write `fh' `"<tr><td>idPers row count matches 05's own recorded population, by year</td><td>`rowcheck_detail'</td><td class=r style=color:`rowcheck_color';font-weight:600>`rowcheck_status'</td></tr>"' _n
    file write `fh' "</tbody></table></div>" _n

    if `"`missing_years'"' != "" | `n_zero_rows' > 0 {
        file write `fh' `"<p class=meta style="background:#fdecea;border-left:3px solid #c0392b;padding:.5rem .8rem;max-width:1000px">One or more checks above need a closer look - see Table 2 below for the full per-variable, per-year statistics.</p>"' _n
    }

    /* Table 2: full statistics */
    file write `fh' `"<h2 id=t2>Table 2: Summary statistics - final population, by year<span class=fi-only-badge>FI only</span></h2>"' _n
    file write `fh' `"<p class=meta>Every variable 06_check_yearly_data_FI.do tracked for 05's final output, by year - N, mean, sd, min, max. A row with N=0 (highlighted) means that variable had no non-missing values that year.</p>"' _n

    use "`data_path'/diag_06_final_summary_stats.dta", clear
    sort year variable
    local nrows = _N

    file write `fh' `"<div class=scroll><table><thead><tr><th>Year</th><th>Variable</th><th class=r>N</th><th class=r>Mean</th><th class=r>SD</th><th class=r>Min</th><th class=r>Max</th></tr></thead><tbody>"' _n
    forvalues i = 1/`nrows' {
        local yr_i   = string(year[`i'])
        local var_i  = variable[`i']
        local n_i    = string(n[`i'],    "%12.0fc")
        local mean_i = string(mean[`i'], "%9.3f")
        local sd_i   = string(sd[`i'],   "%9.3f")
        local min_i  = string(min[`i'],  "%9.2f")
        local max_i  = string(max[`i'],  "%9.2f")
        local rowstyle = cond(n[`i'] == 0, " style=background:#fdecea", "")
        file write `fh' `"<tr`rowstyle'><td>`yr_i'</td><td>`var_i'</td><td class=r>`n_i'</td><td class=r>`mean_i'</td><td class=r>`sd_i'</td><td class=r>`min_i'</td><td class=r>`max_i'</td></tr>"' _n
    }
    file write `fh' "</tbody></table></div>" _n
}


/* -------- SECTION 3/4: PRE-DROP "FS" POPULATION (04's output) -------- */
file write `fh' `"<h2 id=t3>Table 3: Correctness checks - pre-drop population<span class=fi-only-badge>FI only</span></h2>"' _n
file write `fh' `"<p class=meta>Source: <code>diag_06_fs_summary_stats.dta</code> saved by 06_check_yearly_data_FI.do, cross-checked against <code>diag_rw_population_by_year.dta</code> saved by 04_reweight_FI.do.</p>"' _n

if fileexists("`data_path'/diag_06_fs_summary_stats.dta") == 0 {
    file write `fh' `"<p class=meta style=color:#c0392b>File not found in <code>`data_path'</code> — run 06_check_yearly_data_FI.do first.</p>"' _n
    file write `fh' `"<h2 id=t4>Table 4: Summary statistics - pre-drop population, by year<span class=fi-only-badge>FI only</span></h2>"' _n
    file write `fh' `"<p class=meta style=color:#c0392b>File not found in <code>`data_path'</code> — run 06_check_yearly_data_FI.do first.</p>"' _n
}
else {
    use "`data_path'/diag_06_fs_summary_stats.dta", clear

    local missing_years_fs ""
    forvalues yr = $first_sim_year/$last_sim_year {
        quietly count if year == `yr'
        if r(N) == 0 local missing_years_fs "`missing_years_fs' `yr'"
    }
    local yearcheck_fs_status = cond(`"`missing_years_fs'"' == "", "OK", "CHECK")
    local yearcheck_fs_color  = cond(`"`missing_years_fs'"' == "", "#1a7f37", "#c0392b")
    local yearcheck_fs_detail = cond(`"`missing_years_fs'"' == "", "all years present", "missing:`missing_years_fs'")

    quietly count if n == 0
    local n_zero_rows_fs = r(N)
    local zerocheck_fs_status = cond(`n_zero_rows_fs' == 0, "OK", "CHECK")
    local zerocheck_fs_color  = cond(`n_zero_rows_fs' == 0, "#1a7f37", "#c0392b")
    local zerocheck_fs_detail = "`n_zero_rows_fs' variable-year row(s) with N=0"

    * Row-count cross-check - idperson (the pre-rename name, still present
    * in the "fs" file) against 04's own diag_rw_population_by_year.dta,
    * which uses "swv" (renamed from stm) as its year column.
    local rowcheck_fs_status "N/A"
    local rowcheck_fs_color "#888"
    local rowcheck_fs_detail "diag_rw_population_by_year.dta not found"
    capture confirm file "`data_path'/diag_rw_population_by_year.dta"
    if _rc == 0 {
        preserve
            keep if variable == "idperson"
            keep year n
            rename n n_from_06
            tempfile own_n_fs
            save `own_n_fs'
        restore
        preserve
            use "`data_path'/diag_rw_population_by_year.dta", clear
            rename swv year
            rename n_persons n_from_04
            keep year n_from_04
            quietly merge 1:1 year using `own_n_fs'
            quietly count if n_from_06 != n_from_04
            local n_mismatch_fs = r(N)
            if `n_mismatch_fs' == 0 {
                local rowcheck_fs_status "OK"
                local rowcheck_fs_color "#1a7f37"
                local rowcheck_fs_detail "idperson count matches 04's own recorded population for every year"
            }
            else {
                local rowcheck_fs_status "CHECK"
                local rowcheck_fs_color "#c0392b"
                local rowcheck_fs_detail "`n_mismatch_fs' year(s) disagree with 04's own recorded population"
            }
        restore
    }

    file write `fh' `"<div class=scroll><table><thead><tr><th>Check</th><th>Detail</th><th class=r>Status</th></tr></thead><tbody>"' _n
    file write `fh' `"<tr><td>All simulation years present</td><td>`yearcheck_fs_detail'</td><td class=r style=color:`yearcheck_fs_color';font-weight:600>`yearcheck_fs_status'</td></tr>"' _n
    file write `fh' `"<tr><td>No variable entirely missing (N=0) in any year</td><td>`zerocheck_fs_detail'</td><td class=r style=color:`zerocheck_fs_color';font-weight:600>`zerocheck_fs_status'</td></tr>"' _n
    file write `fh' `"<tr><td>idperson row count matches 04's own recorded population, by year</td><td>`rowcheck_fs_detail'</td><td class=r style=color:`rowcheck_fs_color';font-weight:600>`rowcheck_fs_status'</td></tr>"' _n
    file write `fh' "</tbody></table></div>" _n

    if `"`missing_years_fs'"' != "" | `n_zero_rows_fs' > 0 {
        file write `fh' `"<p class=meta style="background:#fdecea;border-left:3px solid #c0392b;padding:.5rem .8rem;max-width:1000px">One or more checks above need a closer look - see Table 4 below for the full per-variable, per-year statistics.</p>"' _n
    }

    /* Table 4: full statistics */
    file write `fh' `"<h2 id=t4>Table 4: Summary statistics - pre-drop population, by year<span class=fi-only-badge>FI only</span></h2>"' _n
    file write `fh' `"<p class=meta>Every variable 06_check_yearly_data_FI.do tracked for 04's pre-drop "fs" output, by year - N, mean, sd, min, max. A row with N=0 (highlighted) means that variable had no non-missing values that year.</p>"' _n

    use "`data_path'/diag_06_fs_summary_stats.dta", clear
    sort year variable
    local nrows_fs = _N

    file write `fh' `"<div class=scroll><table><thead><tr><th>Year</th><th>Variable</th><th class=r>N</th><th class=r>Mean</th><th class=r>SD</th><th class=r>Min</th><th class=r>Max</th></tr></thead><tbody>"' _n
    forvalues i = 1/`nrows_fs' {
        local yr_i   = string(year[`i'])
        local var_i  = variable[`i']
        local n_i    = string(n[`i'],    "%12.0fc")
        local mean_i = string(mean[`i'], "%9.3f")
        local sd_i   = string(sd[`i'],   "%9.3f")
        local min_i  = string(min[`i'],  "%9.2f")
        local max_i  = string(max[`i'],  "%9.2f")
        local rowstyle = cond(n[`i'] == 0, " style=background:#fdecea", "")
        file write `fh' `"<tr`rowstyle'><td>`yr_i'</td><td>`var_i'</td><td class=r>`n_i'</td><td class=r>`mean_i'</td><td class=r>`sd_i'</td><td class=r>`min_i'</td><td class=r>`max_i'</td></tr>"' _n
    }
    file write `fh' "</tbody></table></div>" _n
}

file write `fh' "</body></html>" _n
file close `fh'

// FI adaptation (2026-09-04, tiinasav): single copy to the real network
// destination - see 02B_panel_summary_FI.do's matching note.
capture shell rm "`outfile'"
shell cp "`outfile_local'" "`outfile'"

display "Yearly data check summary saved to:"
display "  `outfile'"
