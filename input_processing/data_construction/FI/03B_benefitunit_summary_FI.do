/*******************************************************************************
* PROJECT:          SimPathsFI
* DO-FILE NAME:     03B_benefitunit_summary_FI.do
* DESCRIPTION:      Produces an HTML summary of 03_create_benefit_units_FI.do's
*                   benefit-unit construction: how many benefit units are
*                   created per year, their average size, and the
*                   assumption/consistency flags it raises along the way.
*
* OUTPUT:           benefitunit_summary_FI.html (open in any browser)
*
* AUTHORS:          Tiina Sävilammi
* LAST UPDATE:      September 2026 TS
********************************************************************************
* HOW TO RUN
* ----------
* Option A — automatically at the end of 03_create_benefit_units_FI.do:
*   That script now calls "do $dir_do/03B_benefitunit_summary_FI.do" as its
*   own last step, once diag_bu_flags.dta/diag_bu_summary_by_year.dta exist,
*   so benefitunit_summary_FI.html is always regenerated immediately after a
*   03 run - no separate manual step required.
*
* Option B — standalone, any time during development:
*   Run 00A_master_conditions_FI.do first in this Stata session (it now
*   sets $dir_work/$dir_data itself, as well as $country - see that
*   file's own "DEFINE DIRECTORIES" section, moved there 2026-08-25 from
*   00_master_data_set_construction_FI.do) - then run this file
*   directly (e.g. to re-render after only editing this file's own
*   tables/text, without re-running the whole of 03). The CONFIGURATION
*   section below checks these globals are present and stops with a clear
*   error if not, rather than silently guessing.
*
* STATUS (2026-07-29, tiinasav): mirrors 02B_panel_summary_FI.do's structure
* and conventions (same CSS/table styling, Contents anchor pattern,
* yellow-highlight-for-flagged-rows convention). Grew from 2 to 8 tables as
* 03_create_benefit_units_FI.do's own console-only diagnostics (previously
* only visible as "// N obs" comments in that do-file, never persisted or
* shown in an HTML report) were surfaced one at a time - to be built out
* further as 03 grows more diagnostics, the same way 02B grew from 2 tables
* to 21 over this project. Added a plain-English "Overview" section
* (2026-07-29) describing 03's benefit-unit assignment rules and cleanup
* steps, at the user's request, so the html is readable on its own without
* opening the do-file - the authoritative, always-current table list is
* still the Contents section right below it.
*******************************************************************************/


/* ============================================================
   CONFIGURATION
   ============================================================ */

* FI adaptation (2026-07-29, tiinasav): standalone runs (Option B above) now
* rely entirely on the master chain's globals already being set in this
* Stata session, instead of manually uncommenting hardcoded local paths.
* Checked explicitly here - a missing global stops the script with a clear
* message, rather than silently defaulting to something that produces a
* malformed filename discovered only later (as happened with
* panel_summary_.html - see CHANGES_TO_CODE.md).
* FI adaptation (2026-07-29, tiinasav): added age_becomes_responsible - the
* new Overview section (below) quotes it directly in its prose, same
* undefined-global risk this file's own required-globals check was
* designed to catch (see 03_create_benefit_units_FI.do's own equivalent
* check for the exact bug this pattern prevents).
* FI adaptation (2026-07-30, tiinasav): added first_sim_year/last_data_year -
* Table 1's new year-completeness check (below) needs the expected window
* to compare against.
local missing_globals ""
if "${dir_work}" == "" local missing_globals "`missing_globals' dir_work"
if "${dir_data}" == "" local missing_globals "`missing_globals' dir_data"
if "${country}"  == "" local missing_globals "`missing_globals' country"
if "${age_becomes_responsible}" == "" local missing_globals "`missing_globals' age_becomes_responsible"
if "${first_sim_year}" == "" local missing_globals "`missing_globals' first_sim_year"
if "${last_data_year}"  == "" local missing_globals "`missing_globals' last_data_year"

if `"`missing_globals'"' != "" {
    display as error "ERROR: required global(s) not set:`missing_globals'"
    display as error "Run 00A_master_conditions_FI.do first (it sets dir_work/dir_data and country) - both this pipeline's master scripts now require it to have already been run, rather than calling it themselves - then re-run this file."
    exit 198
}

local work_path "${dir_work}"
local cc        "${country}"
local data_path "${dir_data}"

local outfile "`work_path'/benefitunit_summary_`cc'.html"


/* ============================================================
   SETUP
   ============================================================ */

cap log close
set more off

display " "
display "========================================================"
display "Benefit unit summary — `cc'"
display "Data:   `data_path'"
display "Output: `outfile'"
display "========================================================"


/* ============================================================
   WRITE HTML
   ============================================================ */

local ts = c(current_date) + " " + c(current_time)

// FI adaptation (2026-09-04, tiinasav): same fix as
// 02B_panel_summary_FI.do (see its own note by this same line) - `fh' stays
// open for hundreds of individual "file write" calls, which hit
// "I/O error r(691)" on the network (GVFS/SMB) mount in the sibling script.
// Route the write through local disk, copy to the real destination once at
// the end.
local outfile_local "/tmp/simpathsfi_benefitunit_summary_`cc'.html"
if fileexists("`outfile_local'") shell rm "`outfile_local'"

tempname fh
file open `fh' using "`outfile_local'", write replace

/* HEAD */
file write `fh' "<!DOCTYPE html>" _n
file write `fh' `"<html lang="en">"' _n
file write `fh' "<head><meta charset=UTF-8>" _n
file write `fh' "<title>Benefit Unit Summary</title>" _n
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
file write `fh' ".fi-only-badge{display:inline-block;margin-left:.6rem;padding:1px 8px;font-size:10px;font-weight:600;color:#7c2d12;background:#fef3c7;border-radius:10px;vertical-align:middle}" _n
file write `fh' ".toc{columns:2;column-gap:2.5rem;font-size:13px;line-height:1.5;margin:0 0 1.5rem;max-width:1000px}" _n
file write `fh' ".toc li{margin-bottom:3px;break-inside:avoid}" _n
file write `fh' ".toc a{color:#1d4ed8;text-decoration:none}" _n
file write `fh' ".toc a:hover{text-decoration:underline}" _n
file write `fh' "</style>" _n
file write `fh' "</head><body>" _n

/* HEADER */
file write `fh' "<h1>Benefit Unit Summary</h1>" _n
file write `fh' `"<p class=meta>Generated: `ts'&nbsp;&nbsp;Country: `cc'&nbsp;&nbsp;Data: `data_path'</p>"' _n
* FI adaptation (2026-09-25, tiinasav): run time of 03_create_benefit_units_FI.do, from the global
* rt_secs_dc03 it sets right before calling this report.
if "${rt_secs_dc03}" != "" {
    local rt_s = ${rt_secs_dc03}
    local rt_txt "`rt_s' s"
    if `rt_s' >= 60 local rt_txt = trim(string(`rt_s' / 60, "%9.1f")) + " min (`rt_s' s)"
    file write `fh' `"<p class=meta>Run time of 03_create_benefit_units_FI.do: <b>`rt_txt'</b>.</p>"' _n
}

/* OVERVIEW */
* FI adaptation (2026-07-29, tiinasav): narrative description of what
* 03_create_benefit_units_FI.do actually does, added at the user's request
* so the html itself is readable without opening the do-file - mirrors that
* script's own "RULES AND ASSUMPTIONS" comment block (near its top) in
* plain English, plus the consistency/cleanup steps that follow it.
file write `fh' `"<h2 id=overview>Overview</h2>"' _n
file write `fh' `"<p class=meta style=max-width:1000px>This script takes 02_create_variables_FI.do's person-level panel and groups people into <b>benefit units</b> - the tax/benefit assessment unit within a household that the rest of the simulation operates on (not necessarily the whole physical household). It also drops observations that break the simulation's own consistency assumptions or are missing key variables.</p>"' _n
file write `fh' `"<p class=meta style=max-width:1000px><b>1. Assigning benefit units</b> (household by household, year by year): the oldest partnered adult becomes the head of the first benefit unit, their partner joins it; any other couple in the household forms its own, separate benefit unit; single adults each get their own benefit unit; dependent children follow their mother's benefit unit if she is in the data, otherwise their father's. Adults are defined as age ${age_becomes_responsible}+, or younger if married or already a parent (a teenager with their own child is reclassified as an adult - see Table 4).</p>"' _n
file write `fh' `"<p class=meta style=max-width:1000px><b>2. Children with no traceable parent</b> ("orphans" in this pipeline's own terminology - a missing <code>idmother</code>/<code>idfather</code> id, not necessarily deceased parents) are assigned a substitute parent from the same household, chosen by age proximity to a plausible parent-child age gap (see Table 5); if none can be found even after that, the child is dropped from the sample.</p>"' _n
file write `fh' `"<p class=meta style=max-width:1000px><b>3. Consistency fixes</b> applied before assignment: reported same-sex partnerships are recoded as single (not modelled as couples); a household/year with no adults present - almost always a single 16-17-year-old recorded under their own <code>idhh</code>, a known Finnish pattern of teens living away from home before turning 18 - is merged into a parent's actual household rather than dropped (see Table 3). After assignment: a reported partnership not recognised by the other partner is made single; an adult partnered with someone below the age of responsibility has that partner aged up to the threshold instead.</p>"' _n
file write `fh' `"<p class=meta style=max-width:1000px><b>4. Dropped for missing values:</b> a benefit unit is dropped if key variables needed downstream (region, age, health, education, partnership/activity status, household composition, income) are missing for a member who needs them - see Table 6 for the full breakdown by reason, and Table 2 for the flags this section produces in aggregate.</p>"' _n
file write `fh' `"<p class=meta style=max-width:1000px><b>5. Other outputs:</b> dependent-children counts (<code>dnc</code>/<code>dnc02</code>) are recomputed from who is actually present in the household, replacing the original pooled-panel values (Table 7); a home-ownership flag is derived at benefit-unit level from its head's own record (Table 8).</p>"' _n

/* CONTENTS */
file write `fh' `"<h2 id=toc>Contents</h2>"' _n
file write `fh' "<ul class=toc>" _n
file write `fh' `"<li><a href=#overview>Overview</a></li>"' _n
file write `fh' `"<li><a href=#t1>Table 1: Benefit units by year</a></li>"' _n
file write `fh' `"<li><a href=#t2>Table 2: Benefit-unit assumption/consistency flags</a></li>"' _n
file write `fh' `"<li><a href=#t3>Table 3: Households with no adults (idhh mismatch check)</a></li>"' _n
file write `fh' `"<li><a href=#t4>Table 4: Teenage-parent reclassification</a></li>"' _n
file write `fh' `"<li><a href=#t5>Table 5: Children with no reported mother/father id (orphans)</a></li>"' _n
file write `fh' `"<li><a href=#t6>Table 6: Observations dropped for missing values, by reason</a></li>"' _n
file write `fh' `"<li><a href=#t7>Table 7: Dependent children (dnc/dnc02) by year</a></li>"' _n
file write `fh' `"<li><a href=#t8>Table 8: Home ownership by year</a></li>"' _n
file write `fh' "</ul>" _n


/* -------- SECTION 1: BENEFIT UNITS BY YEAR -------- */
// FI adaptation (2026-07-28, tiinasav): first table for this new report -
// how many benefit units 03_create_benefit_units_FI.do produces per year,
// and how large they are on average, from diag_bu_summary_by_year.dta
// (saved right before that script's own final SAVE section, so
// idbenefitunit is fully finalised by the time this is computed).
file write `fh' `"<h2 id=t1>Table 1: Benefit units by year<span class=fi-only-badge>FI only</span></h2>"' _n
file write `fh' `"<p class=meta>Source: <code>diag_bu_summary_by_year.dta</code> saved by 03_create_benefit_units_FI.do (run that script first). <b>N benefit units</b> = distinct <code>idbenefitunit</code> values that year. <b>Mean size</b> = average number of person-year rows per benefit unit that year (heads + partners + dependent children, all assigned in 03_create_benefit_units_FI.do). <b>N persons (total)</b> = all person-year rows that year, for reference - should roughly match Table 1's "Persons (MasterR)" total in the 02B panel summary, modulo any rows 03 itself drops (see Table 2 below).</p>"' _n

if fileexists("`data_path'/diag_bu_summary_by_year.dta") == 0 {
    file write `fh' `"<p class=meta style=color:#c0392b>File not found in <code>`data_path'</code> — run 03_create_benefit_units_FI.do first.</p>"' _n
    display "Section 1: file NOT found"
}
else {
    display "Section 1: file found — loading"
    use "`data_path'/diag_bu_summary_by_year.dta", clear
    sort swv

    * FI adaptation (2026-07-30, tiinasav): completeness check, added while
    * investigating whether 02_create_variables_FI.do's "keep relevant
    * waves" cut (swv >= first_sim_year - 1, matching PL's own
    * 02_create_variables_PL.do - PL has no separate data-window/
    * simulation-window distinction here either) was dropping years it
    * shouldn't. It wasn't - this section has always been scoped to
    * simulation-relevant years by design, same as PL - but 03B had no way
    * to notice if that cut, or anything upstream of it, ever silently
    * changed. Compares the years actually present against the expected
    * window ($first_sim_year-1 through $last_data_year, matching 02's own
    * KEEP RELEVANT WAVES section) and prints a visible warning naming any
    * missing years, instead of a silent gap.
    local expected_from = $first_sim_year - 1
    local expected_to   = $last_data_year
    local missing_years ""
    forvalues yr = `expected_from'/`expected_to' {
        quietly count if swv == `yr'
        if r(N) == 0 local missing_years "`missing_years' `yr'"
    }

    if `"`missing_years'"' != "" {
        file write `fh' `"<p class=meta style="background:#fdecea;border-left:3px solid #c0392b;padding:.5rem .8rem;max-width:1000px"><b>Missing years:</b> expected data for `expected_from'-`expected_to' but found none for:`missing_years'. This table's source (<code>diag_bu_summary_by_year.dta</code>) reflects whatever 02_create_variables_FI.do's KEEP RELEVANT WAVES section actually kept - check that section if a year listed here should genuinely have data.</p>"' _n
    }

    file write `fh' `"<div class=scroll><table><thead><tr><th>Year</th><th class=r>N benefit units</th><th class=r>Mean size</th><th class=r>N persons (total)</th></tr></thead><tbody>"' _n

    local nrows = _N
    forvalues i = 1/`nrows' {
        local yr_i  = string(swv[`i'])
        local nbu   = string(n_benefit_units[`i'], "%9.0fc")
        local mbu   = string(mean_bu_size[`i'],    "%4.2f")
        local npt   = string(n_persons_total[`i'], "%9.0fc")
        file write `fh' `"<tr><td>`yr_i'</td><td class=r>`nbu'</td><td class=r>`mbu'</td><td class=r>`npt'</td></tr>"' _n
    }
    file write `fh' "</tbody></table></div>" _n
}


/* -------- SECTION 2: BENEFIT-UNIT FLAGS -------- */
// FI adaptation (2026-07-28, tiinasav): consolidates 03_create_benefit_units_FI.do's
// benefit-unit flags (originally 5, previously written only to
// flag_descriptives.xlsx; a 6th, flag_noadult_hh_merged, added 2026-07-29)
// into one table, same pattern as 02B's Table 19 for
// 02_create_variables_FI.do's flags.
file write `fh' `"<h2 id=t2>Table 2: Benefit-unit assumption/consistency flags<span class=fi-only-badge>FI only</span></h2>"' _n
file write `fh' `"<p class=meta>Source: <code>diag_bu_flags.dta</code> saved by 03_create_benefit_units_FI.do. These flags mark where the pipeline dropped or overrode a record to enforce a benefit-unit consistency assumption (e.g. only adults can head a benefit unit, partnerships require both partners to agree). Previously written only to <code>flag_descriptives.xlsx</code>, not shown anywhere in an HTML report - consolidated here. % is of that flag's own sample (see "Sample" column), pooled across all years in this run.</p>"' _n

if fileexists("`data_path'/diag_bu_flags.dta") == 0 {
    file write `fh' `"<p class=meta style=color:#c0392b>File not found in <code>`data_path'</code> — run 03_create_benefit_units_FI.do first.</p>"' _n
    display "Section 2: file NOT found"
}
else {
    display "Section 2: file found — loading"
    use "`data_path'/diag_bu_flags.dta", clear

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


/* -------- SECTION 3: HOUSEHOLDS WITH NO ADULTS (idhh MISMATCH CHECK) -------- */
// FI adaptation (2026-07-29, tiinasav): this is exactly the diagnostic
// ("fre idhh if num_adults == 0") that used to feed PL's hardcoded
// idhh-correction block. FI's own ~33 cases (2005-2024) turned out to all
// be a single 16-17-year-old alone under their own idhh (household size
// always 1) - a known Finnish pattern of teens living away from the family
// home before turning 18, not a data error as such. Decision (2026-07-29,
// discussed with tiinasav): 03_create_benefit_units_FI.do now merges each
// of these rows into a parent's (idmother's, or failing that idfather's)
// actual household automatically - looked up by idperson+swv, no hardcoded
// idperson/idhh list required - rather than dropping them from the sample.
// See the "flag_noadult_hh_merged" note in that script for the exact rule.
file write `fh' `"<h2 id=t3>Table 3: Households with no adults (idhh mismatch check)<span class=fi-only-badge>FI only</span></h2>"' _n
file write `fh' `"<p class=meta>Source: <code>diag_bu_noadult_households.dta</code> saved by 03_create_benefit_units_FI.do, right where its own "fre idhh if num_adults == 0" diagnostic runs - i.e. <b>before</b> that script's own idhh-merge step runs, so this table always shows the raw, pre-merge picture.</p>"' _n
file write `fh' `"<p class=meta style="background:#eaf4ea;border-left:3px solid #2e7d32;padding:.5rem .8rem;color:#1b4d1b">These household/year rows are automatically merged into a parent's actual household by 03_create_benefit_units_FI.do (idmother's own idhh that year, or failing that idfather's) - not dropped from the sample. No manual/hardcoded id list is involved. See flag_noadult_hh_merged in Table 2 above for how many were actually merged (a small number may have no traceable parent that year and fall through to the orphan-assignment logic instead).</p>"' _n

if fileexists("`data_path'/diag_bu_noadult_households.dta") == 0 {
    file write `fh' `"<p class=meta style=color:#c0392b>File not found in <code>`data_path'</code> — run 03_create_benefit_units_FI.do first.</p>"' _n
    display "Section 3: file NOT found"
}
else {
    display "Section 3: file found — loading"
    use "`data_path'/diag_bu_noadult_households.dta", clear
    sort swv idhh

    local nrows = _N
    if `nrows' == 0 {
        file write `fh' `"<p class=meta>No households with zero adults in this run.</p>"' _n
    }
    else {
        file write `fh' `"<div class=scroll><table><thead><tr><th>Year</th><th>idhh</th><th class=r>Household size</th><th>Sex(es)</th><th class=r>Min age</th><th class=r>Max age</th></tr></thead><tbody>"' _n

        forvalues i = 1/`nrows' {
            local yr_i  = string(swv[`i'])
            local hh_i  = string(idhh[`i'], "%19.0f")
            local nm_i  = string(n_members[`i'], "%3.0f")
            local sex_i = sexes[`i']
            local mina  = string(min_age[`i'],   "%3.0f")
            local maxa  = string(max_age[`i'],   "%3.0f")
            file write `fh' `"<tr><td>`yr_i'</td><td>`hh_i'</td><td class=r>`nm_i'</td><td>`sex_i'</td><td class=r>`mina'</td><td class=r>`maxa'</td></tr>"' _n
        }
        file write `fh' "</tbody></table></div>" _n
    }
}


/* -------- SECTION 4: TEENAGE-PARENT RECLASSIFICATION -------- */
// FI adaptation (2026-07-29, tiinasav): the two counts 03_create_benefit_units_FI.do
// computes when handling teenage parents - previously only ever visible as
// "// N obs" comments in that do-file - consolidated here from
// diag_bu_teen_parents.dta.
file write `fh' `"<h2 id=t4>Table 4: Teenage-parent reclassification<span class=fi-only-badge>FI only</span></h2>"' _n
file write `fh' `"<p class=meta>Source: <code>diag_bu_teen_parents.dta</code> saved by 03_create_benefit_units_FI.do. Under-18s who report their own dependent child(ren) are reclassified as adults (so they can head their own benefit unit); if that then makes them the head of a benefit unit while still under 18, their child is reassigned to their own parents (grandparents), effectively making the teenage parent and child siblings in the constructed data.</p>"' _n

if fileexists("`data_path'/diag_bu_teen_parents.dta") == 0 {
    file write `fh' `"<p class=meta style=color:#c0392b>File not found in <code>`data_path'</code> — run 03_create_benefit_units_FI.do first.</p>"' _n
    display "Section 4: file NOT found"
}
else {
    display "Section 4: file found — loading"
    use "`data_path'/diag_bu_teen_parents.dta", clear

    file write `fh' `"<div class=scroll><table><thead><tr><th>Metric</th><th class=r>N</th></tr></thead><tbody>"' _n

    local nrows = _N
    forvalues i = 1/`nrows' {
        local desc = metric_desc[`i']
        local nn   = string(n[`i'], "%9.0fc")
        file write `fh' `"<tr><td>`desc'</td><td class=r>`nn'</td></tr>"' _n
    }
    file write `fh' "</tbody></table></div>" _n
}


/* -------- SECTION 5: ORPHANS (NO REPORTED MOTHER/FATHER ID) -------- */
// FI adaptation (2026-07-29, tiinasav): persists the "fre n_orphan"
// distribution (person-year rows by number of orphans present in their
// household) and the final unresolved-orphan count, from
// diag_bu_norphan_dist.dta / diag_bu_orphan_unresolved.dta - both
// previously only ever visible as static console output/comments in
// 03_create_benefit_units_FI.do.
file write `fh' `"<h2 id=t5>Table 5: Children with no reported mother/father id (orphans)<span class=fi-only-badge>FI only</span></h2>"' _n
file write `fh' `"<p class=meta>Source: <code>diag_bu_norphan_dist.dta</code> saved by 03_create_benefit_units_FI.do. "Orphan" here is this pipeline's own term for a child whose mother/father id is simply missing from the data (not necessarily deceased parents) - each is assigned a substitute parent from the same household by age proximity (target age = child's age + the assumed gap, set as <code>age_gap_orphan_parent</code> in 00A_master_conditions_FI.do). Rows are person-year observations grouped by how many such children were present in their household (<code>n_orphan</code>).</p>"' _n

if fileexists("`data_path'/diag_bu_norphan_dist.dta") == 0 {
    file write `fh' `"<p class=meta style=color:#c0392b>File not found in <code>`data_path'</code> — run 03_create_benefit_units_FI.do first.</p>"' _n
    display "Section 5: file NOT found (distribution)"
}
else {
    display "Section 5: distribution file found — loading"
    use "`data_path'/diag_bu_norphan_dist.dta", clear
    sort n_orphan

    file write `fh' `"<div class=scroll><table><thead><tr><th class=r>N orphans in household</th><th class=r>N person-year rows</th><th class=r>%</th></tr></thead><tbody>"' _n

    local nrows = _N
    forvalues i = 1/`nrows' {
        local no_i = string(n_orphan[`i'], "%3.0f")
        local nr_i = string(n_rows[`i'],   "%9.0fc")
        local pc_i = string(pct_rows[`i'], "%5.2f")
        file write `fh' `"<tr><td class=r>`no_i'</td><td class=r>`nr_i'</td><td class=r>`pc_i'%</td></tr>"' _n
    }
    file write `fh' "</tbody></table></div>" _n
}

if fileexists("`data_path'/diag_bu_orphan_unresolved.dta") == 0 {
    display "Section 5: file NOT found (unresolved count)"
}
else {
    display "Section 5: unresolved-count file found — loading"
    use "`data_path'/diag_bu_orphan_unresolved.dta", clear
    local n_unres = n_orphan_unresolved[1]
    local n_unres_fmt = string(`n_unres', "%9.0fc")
    file write `fh' `"<p class=meta>Of these, <b>`n_unres_fmt'</b> could not be matched to any parent by household + age proximity, even after the reassignment logic above, and were dropped from the sample.</p>"' _n
}


/* -------- SECTION 6: OBSERVATIONS DROPPED FOR MISSING VALUES, BY REASON -------- */
// FI adaptation (2026-07-29, tiinasav): breaks Table 2's aggregate
// flag_drop_obs down by the specific missing-value reason that triggered
// it, from diag_bu_drop_reasons.dta - previously each reason's count was
// only ever a "// N obs" comment next to its own "count if VAR == -9 ..."
// line in 03_create_benefit_units_FI.do, with no way to see the full
// breakdown after a run. % is of that reason's own sample (see "Sample"
// column) - reasons overlap (one observation can trigger several), so
// these do not sum to flag_drop_obs's own total in Table 2.
file write `fh' `"<h2 id=t6>Table 6: Observations dropped for missing values, by reason<span class=fi-only-badge>FI only</span></h2>"' _n
file write `fh' `"<p class=meta>Source: <code>diag_bu_drop_reasons.dta</code> saved by 03_create_benefit_units_FI.do. Each reason maps to one of the "Identify benefit units to drop due to missing values" checks in that script. Reasons overlap (one observation can be missing more than one variable), so rows do not sum to Table 2's flag_drop_obs total - this table exists to show which specific variable(s) drive that total.</p>"' _n

if fileexists("`data_path'/diag_bu_drop_reasons.dta") == 0 {
    file write `fh' `"<p class=meta style=color:#c0392b>File not found in <code>`data_path'</code> — run 03_create_benefit_units_FI.do first.</p>"' _n
    display "Section 6: file NOT found"
}
else {
    display "Section 6: file found — loading"
    use "`data_path'/diag_bu_drop_reasons.dta", clear

    file write `fh' `"<div class=scroll><table><thead><tr><th>Reason</th><th>Sample</th><th class=r>N flagged</th><th class=r>N total</th><th class=r>%</th></tr></thead><tbody>"' _n

    local nrows = _N
    forvalues i = 1/`nrows' {
        local desc  = reason_desc[`i']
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


/* -------- SECTION 7: DEPENDENT CHILDREN (dnc/dnc02) BY YEAR -------- */
// FI adaptation (2026-07-29, tiinasav): dnc/dnc02 are named OUTPUT
// variables in 03_create_benefit_units_FI.do's own header docstring
// (recomputed count of dependent children actually present in the
// household, replacing the original pooled-panel values) but were never
// shown anywhere in a report - from diag_bu_dep_children.dta.
file write `fh' `"<h2 id=t7>Table 7: Dependent children (dnc/dnc02) by year<span class=fi-only-badge>FI only</span></h2>"' _n
file write `fh' `"<p class=meta>Source: <code>diag_bu_dep_children.dta</code> saved by 03_create_benefit_units_FI.do. <b>dnc</b> = number of this person's own dependent children (age 0-<code>age_max_dep_child</code>) actually present in the household; <b>dnc02</b> = the same, restricted to ages 0-2. Replaces the original pooled-panel dnc/dnc02 values.</p>"' _n

if fileexists("`data_path'/diag_bu_dep_children.dta") == 0 {
    file write `fh' `"<p class=meta style=color:#c0392b>File not found in <code>`data_path'</code> — run 03_create_benefit_units_FI.do first.</p>"' _n
    display "Section 7: file NOT found"
}
else {
    display "Section 7: file found — loading"
    use "`data_path'/diag_bu_dep_children.dta", clear
    sort swv

    file write `fh' `"<div class=scroll><table><thead><tr><th>Year</th><th class=r>Mean dnc</th><th class=r>Mean dnc02</th><th class=r>N with dnc &gt; 0</th><th class=r>N persons</th></tr></thead><tbody>"' _n

    local nrows = _N
    forvalues i = 1/`nrows' {
        local yr_i   = string(swv[`i'])
        local mdnc   = string(mean_dnc[`i'],       "%4.2f")
        local mdnc02 = string(mean_dnc02[`i'],     "%4.2f")
        local nwith  = string(n_with_dep_child[`i'], "%9.0fc")
        local npers  = string(n_persons[`i'],      "%9.0fc")
        file write `fh' `"<tr><td>`yr_i'</td><td class=r>`mdnc'</td><td class=r>`mdnc02'</td><td class=r>`nwith'</td><td class=r>`npers'</td></tr>"' _n
    }
    file write `fh' "</tbody></table></div>" _n
}


/* -------- SECTION 8: HOME OWNERSHIP BY YEAR -------- */
// FI adaptation (2026-07-29, tiinasav): dhh_owned is a named OUTPUT
// variable in 03_create_benefit_units_FI.do's own header docstring but was
// never shown anywhere in a report - from diag_bu_homeownership.dta (one
// row per benefit unit per year, since dhh_owned is constant across all
// members of a benefit unit).
file write `fh' `"<h2 id=t8>Table 8: Home ownership by year<span class=fi-only-badge>FI only</span></h2>"' _n
file write `fh' `"<p class=meta>Source: <code>diag_bu_homeownership.dta</code> saved by 03_create_benefit_units_FI.do. Share of benefit units (not persons) where <code>dhh_owned</code> = 1 that year, derived from the benefit-unit head's own record.</p>"' _n

if fileexists("`data_path'/diag_bu_homeownership.dta") == 0 {
    file write `fh' `"<p class=meta style=color:#c0392b>File not found in <code>`data_path'</code> — run 03_create_benefit_units_FI.do first.</p>"' _n
    display "Section 8: file NOT found"
}
else {
    display "Section 8: file found — loading"
    use "`data_path'/diag_bu_homeownership.dta", clear
    sort swv

    file write `fh' `"<div class=scroll><table><thead><tr><th>Year</th><th class=r>% benefit units owning home</th><th class=r>N benefit units</th></tr></thead><tbody>"' _n

    local nrows = _N
    forvalues i = 1/`nrows' {
        local yr_i  = string(swv[`i'])
        local pct_i = string(pct_owned[`i'],        "%5.2f")
        local nbu_i = string(n_benefit_units[`i'],  "%9.0fc")
        file write `fh' `"<tr><td>`yr_i'</td><td class=r>`pct_i'%</td><td class=r>`nbu_i'</td></tr>"' _n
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
