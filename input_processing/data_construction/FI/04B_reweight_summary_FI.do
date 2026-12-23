/*******************************************************************************
* PROJECT:          SimPathsFI
* DO-FILE NAME:     04B_reweight_summary_FI.do
* DESCRIPTION:      Produces an HTML summary of 04_reweight_FI.do's weight
*                   adjustment and year-slicing: how the probit-based
*                   reweighting model fits, how weights shift as a result,
*                   how much the benefit-unit consistency step changes, and
*                   how large each year's final starting population is.
*
* OUTPUT:           reweight_summary_FI.html (open in any browser)
*
* AUTHORS:          Tiina Sävilammi
* LAST UPDATE:      September 2026 TS
********************************************************************************
* HOW TO RUN
* ----------
* Option A — automatically at the end of 04_reweight_FI.do:
*   That script now calls "do $dir_do/04B_reweight_summary_FI.do" as its own
*   last step (before refreshing index.html), once its own diag_rw_*.dta
*   files exist, so reweight_summary_FI.html is always regenerated
*   immediately after a 04 run - no separate manual step required.
*
* Option B — standalone, any time during development:
*   Run 00A_master_conditions_FI.do first in this Stata session (it now
*   sets $dir_work/$dir_data itself, as well as $country - see that
*   file's own "DEFINE DIRECTORIES" section, moved there 2026-08-25 from
*   00_master_data_set_construction_FI.do) - then run this file
*   directly (e.g. to re-render after only editing this file's own
*   tables/text, without re-running the whole of 04). The CONFIGURATION
*   section below checks these globals are present and stops with a clear
*   error if not, rather than silently guessing.
*
* STATUS (2026-07-29, tiinasav): first version, mirroring
* 03B_benefitunit_summary_FI.do's structure and conventions (same CSS/table
* styling, Contents anchor pattern, plain-English Overview section). Grew
* from 4 to 5 tables the same day, after discussing how to actually judge
* whether the reweighting probit (Table 1's pseudo R2) is trustworthy for
* FI - added Table 2 (weight multiplier distribution) plus interpretation
* guidance boxes on both Table 1 and Table 2, since pseudo R2 alone doesn't
* reveal whether any household gets an extreme, destabilising weight. Grew
* to 7 tables on 2026-07-30: Table 3 lists the individual households behind
* the large-multiplier tail (with the histogram's large bins highlighted
* in orange), Table 7 adds three data-integrity checks (duplicates, merge
* outcome, probit discrimination) found by auditing 04's full console
* output for diagnostics not yet surfaced here. To be built out further as
* 04 grows more diagnostics, the same way 02B/03B grew over this project.
*******************************************************************************/


/* ============================================================
   CONFIGURATION
   ============================================================ */
* FI adaptation (2026-07-29, tiinasav): added age_max_dep_child (Table 5's
* dnc description) and first_sim_year/last_sim_year (the Overview's Year
* slicing point) - both are referenced directly in this file's own output
* text, same undefined-global risk this check exists to catch.
local missing_globals ""
if "${dir_work}" == "" local missing_globals "`missing_globals' dir_work"
if "${dir_data}" == "" local missing_globals "`missing_globals' dir_data"
if "${country}"  == "" local missing_globals "`missing_globals' country"
if "${age_max_dep_child}" == "" local missing_globals "`missing_globals' age_max_dep_child"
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

local outfile "`work_path'/reweight_summary_`cc'.html"


/* ============================================================
   SETUP
   ============================================================ */

cap log close
set more off

display " "
display "========================================================"
display "Reweight summary — `cc'"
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
local outfile_local "/tmp/simpathsfi_reweight_summary_`cc'.html"
if fileexists("`outfile_local'") shell rm "`outfile_local'"

tempname fh
file open `fh' using "`outfile_local'", write replace

/* HEAD */
file write `fh' "<!DOCTYPE html>" _n
file write `fh' `"<html lang="en">"' _n
file write `fh' "<head><meta charset=UTF-8>" _n
file write `fh' "<title>Reweight Summary</title>" _n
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
file write `fh' ".hist{margin:.8rem 0 1.5rem;max-width:600px}" _n
file write `fh' ".hist-row{display:flex;align-items:center;gap:.6rem;margin-bottom:4px;font-size:12px}" _n
file write `fh' ".hist-label{width:64px;flex-shrink:0;text-align:right;font-variant-numeric:tabular-nums}" _n
file write `fh' ".hist-track{flex:1;background:#f1f5f9;border-radius:3px;overflow:hidden;height:16px}" _n
file write `fh' ".hist-bar{background:#1d4ed8;height:100%}" _n
file write `fh' ".hist-bar-large{background:#f97316;height:100%}" _n
file write `fh' ".hist-count{width:130px;flex-shrink:0;font-variant-numeric:tabular-nums;color:#555}" _n
file write `fh' ".hl-swatch{display:inline-block;width:10px;height:10px;background:#f97316;border-radius:2px;vertical-align:middle}" _n
file write `fh' ".hl-swatch-blue{display:inline-block;width:10px;height:10px;background:#1d4ed8;border-radius:2px;vertical-align:middle}" _n
file write `fh' ".hist-axes{display:flex;align-items:center;gap:.6rem;margin-bottom:6px;font-size:11px;font-weight:600;color:#64748b;text-transform:uppercase;letter-spacing:.03em}" _n
file write `fh' ".hist-yaxis{width:64px;flex-shrink:0;text-align:right}" _n
file write `fh' ".hist-xaxis{flex:1;text-align:left}" _n
file write `fh' ".hist-axes-spacer{width:130px;flex-shrink:0}" _n
file write `fh' "</style>" _n
file write `fh' "</head><body>" _n

/* HEADER */
file write `fh' "<h1>Reweight Summary</h1>" _n
file write `fh' `"<p class=meta>Generated: `ts'&nbsp;&nbsp;Country: `cc'&nbsp;&nbsp;Data: `data_path'</p>"' _n
* FI adaptation (2026-09-25, tiinasav): run time of 04_reweight_FI.do, from the global
* rt_secs_dc04 it sets right before calling this report.
if "${rt_secs_dc04}" != "" {
    local rt_s = ${rt_secs_dc04}
    local rt_txt "`rt_s' s"
    if `rt_s' >= 60 local rt_txt = trim(string(`rt_s' / 60, "%9.1f")) + " min (`rt_s' s)"
    file write `fh' `"<p class=meta>Run time of 04_reweight_FI.do: <b>`rt_txt'</b>.</p>"' _n
}

/* OVERVIEW */
// FI adaptation (2026-07-29, tiinasav): narrative description of what
// 04_reweight_FI.do actually does, matching 03B's Overview section, so the
// html is readable on its own without opening the do-file.
file write `fh' `"<h2 id=overview>Overview</h2>"' _n
file write `fh' `"<p class=meta style=max-width:1000px>03_create_benefit_units_FI.do drops households where a member is missing a key variable. That doesn't happen at random - certain kinds of households (by education, age, region, etc.) are more likely to have missing data and so get dropped more often than others - so the households left afterwards ("complete" households) under-represent those kinds of households relative to the original sample. Rather than trying to restore the dropped households, this script corrects for that imbalance by giving more weight to the surviving households that most resemble the kinds of households that tended to get dropped, so the weighted population still represents everyone. It then slices the reweighted panel into one starting-population file per simulation year.</p>"' _n
file write `fh' `"<p class=meta style=max-width:1000px><b>1. How the correction works:</b> a household is "complete" if none of its members were dropped in 03. A probit model estimates each household's probability of being complete, based on its education x age x gender composition, marital-status mix, household-size category, region, and year (Table 1 shows how well this model fits). A complete household that closely resembles the kinds of households that often get dropped - i.e. has a low predicted probability of being complete - has its original sampling weight (<code>dwt_sampling</code>) multiplied by a correspondingly larger factor (1 divided by that probability), producing an adjusted weight (<code>dwt</code>) that effectively stands in for the similar households that were lost (Table 2 shows the distribution of that multiplier, Table 3 lists the individual households with the largest ones; Table 4 shows the resulting weights by year).</p>"' _n
file write `fh' `"<p class=meta style=max-width:1000px><b>2. What's dropped here (and what isn't):</b> the households 03 flagged as incomplete (<code>dropHH</code>) are <b>not</b> removed by this script - they stay in the data with their original, unadjusted weight. This whole reweighting step exists precisely to prepare the surviving ("complete") households to correctly stand in for the population once the incomplete ones are actually removed - that happens downstream, in 05_drop_hholds_slice_and_refactoring_FI.do (see its own summary, finalpop_summary_FI.html). This script only drops the rare rows where the final weight is exactly zero.</p>"' _n
file write `fh' `"<p class=meta style=max-width:1000px><b>3. Benefit-unit consistency:</b> a few variables (<code>dwt</code>, <code>drgn1</code>, <code>dhhtp_c4</code>, <code>ydses_c5</code>, <code>dnc02</code>, <code>dnc</code>) are forced to agree across all members of the same benefit unit, taking the value from a deterministically chosen member (see Table 5 for how many observations this actually changes).</p>"' _n
file write `fh' `"<p class=meta style=max-width:1000px><b>4. Year slicing:</b> the reweighted panel - still including the not-yet-dropped incomplete households - is split into one file per year (<code>population_initial_fs_`cc'_YYYY.dta</code>, $first_sim_year-$last_sim_year, see Table 6). This is <b>not</b> the final simulation input (that's 05's <code>population_initial_`cc'_YYYY.dta</code>, under the pre-refactoring variable names still) - it exists as a "before" snapshot that 06_check_yearly_data_FI.do compares against 05's output, to show exactly what 05's household-drop and population-total rescaling changed.</p>"' _n

/* CONTENTS */
file write `fh' `"<h2 id=toc>Contents</h2>"' _n
file write `fh' "<ul class=toc>" _n
file write `fh' `"<li><a href=#overview>Overview</a></li>"' _n
file write `fh' `"<li><a href=#t1>Table 1: Reweighting probit - fit statistics</a></li>"' _n
file write `fh' `"<li><a href=#t2>Table 2: Weight multiplier distribution</a></li>"' _n
file write `fh' `"<li><a href=#t3>Table 3: Households with the largest multipliers</a></li>"' _n
file write `fh' `"<li><a href=#t4>Table 4: Sampling weight vs. adjusted weight, by year</a></li>"' _n
file write `fh' `"<li><a href=#t5>Table 5: Benefit-unit consistency enforcement</a></li>"' _n
file write `fh' `"<li><a href=#t6>Table 6: Final starting population size, by year</a></li>"' _n
file write `fh' `"<li><a href=#t7>Table 7: Data integrity checks</a></li>"' _n
file write `fh' "</ul>" _n


/* -------- SECTION 1: PROBIT FIT STATISTICS -------- */
file write `fh' `"<h2 id=t1>Table 1: Reweighting probit - fit statistics<span class=fi-only-badge>FI only</span></h2>"' _n
file write `fh' `"<p class=meta>Source: <code>diag_rw_probit_fit.dta</code> saved by 04_reweight_FI.do, right after the probit model runs (before incomplete households are dropped from the working sample). <b>N complete/incomplete hh</b> = household-year observations classified complete/incomplete in the estimation sample.</p>"' _n
file write `fh' `"<p class=meta style="background:#eef2fb;border-left:3px solid #1d4ed8;padding:.5rem .8rem;max-width:1000px">"' _n
file write `fh' `"<b>How to read Pseudo R2:</b> this is McFadden's pseudo-R2, which is <b>not</b> on the same scale as an OLS R2 - McFadden's own guidance is that 0.2-0.4 represents a good-to-excellent fit for a discrete-choice model like this one, so a value in that range (unlike an OLS R2 of 0.2-0.4, which would look mediocre) is a positive sign here. That said, the pseudo R2 alone does not tell you whether the reweighting itself is well-behaved - a model can fit reasonably well overall while still predicting a near-zero completeness probability for a handful of households, which would blow up their weight multiplier (1/probability) and destabilise the reweighted totals. <b>Table 2 checks that directly</b> - look there before trusting this Table 1 alone.</p>"' _n

if fileexists("`data_path'/diag_rw_probit_fit.dta") == 0 {
    file write `fh' `"<p class=meta style=color:#c0392b>File not found in <code>`data_path'</code> — run 04_reweight_FI.do first.</p>"' _n
    display "Section 1: file NOT found"
}
else {
    display "Section 1: file found — loading"
    use "`data_path'/diag_rw_probit_fit.dta", clear

    file write `fh' `"<div class=scroll><table><thead><tr><th class=r>N obs</th><th class=r>N complete hh</th><th class=r>N incomplete hh</th><th class=r>Pseudo R2</th><th class=r>Log likelihood</th></tr></thead><tbody>"' _n

    local nobs      = string(n_obs[1],           "%9.0fc")
    local ncomp     = string(n_complete_hh[1],   "%9.0fc")
    local nincomp   = string(n_incomplete_hh[1], "%9.0fc")
    local pr2       = string(pseudo_r2[1],       "%5.4f")
    local ll        = string(log_likelihood[1],  "%9.1f")
    file write `fh' `"<tr><td class=r>`nobs'</td><td class=r>`ncomp'</td><td class=r>`nincomp'</td><td class=r>`pr2'</td><td class=r>`ll'</td></tr>"' _n
    file write `fh' "</tbody></table></div>" _n
}


/* -------- SECTION 2: WEIGHT MULTIPLIER DISTRIBUTION -------- */
// FI adaptation (2026-07-29, tiinasav): added at the user's request, after
// discussing how to actually judge whether the reweighting is trustworthy
// for FI - pseudo R2 (Table 1) says how well the model fits overall, but
// says nothing about whether any individual household ends up with an
// extreme weight multiplier, which is the more direct risk for inverse-
// probability weighting specifically.
file write `fh' `"<h2 id=t2>Table 2: Weight multiplier distribution<span class=fi-only-badge>FI only</span></h2>"' _n
file write `fh' `"<p class=meta>Source: <code>diag_rw_weight_multiplier.dta</code> saved by 04_reweight_FI.do, computed on complete households only (the ones that actually receive an adjusted weight). <b>Multiplier</b> = 1 / predicted completeness probability - what each complete household's original sampling weight gets multiplied by.</p>"' _n
file write `fh' `"<p class=meta style="background:#eef2fb;border-left:3px solid #1d4ed8;padding:.5rem .8rem;max-width:1000px">"' _n
file write `fh' `"<b>How to interpret this:</b> a multiplier close to 1 means that household's predicted completeness probability was close to 1 - typical, unsurprising households that needed almost no adjustment. A <b>large</b> multiplier (5x, 10x, 20x+) means the model predicted that household was <i>unlikely</i> to have complete data - so it is standing in for several similar households that were dropped, and carries proportionally more weight in every downstream statistic. A handful of large multipliers is expected and is the whole point of this reweighting step. What matters is less the single largest value on its own and more <b>how many</b> households it affects: if only a tiny share (well under 1%) have a large multiplier, even a max in the tens is consistent with the model correctly flagging a few genuinely rare, hard-to-match households, not a sign of trouble - Table 3 lists exactly who those households are, so you can check whether their combination of year/region/household-size actually looks rare rather than taking the number on faith. It is a <b>large share</b> of households - not just one or two - carrying multipliers in the tens or hundreds that would instead suggest the probit is struggling for some part of the covariate space (e.g. a rare education x age x region combination) and the correction may be unstable there - worth investigating that subgroup specifically (again, Table 3) rather than trusting the adjustment blindly.</p>"' _n

if fileexists("`data_path'/diag_rw_weight_multiplier.dta") == 0 {
    file write `fh' `"<p class=meta style=color:#c0392b>File not found in <code>`data_path'</code> — run 04_reweight_FI.do first.</p>"' _n
    display "Section 2 (multiplier): file NOT found"
}
else {
    display "Section 2 (multiplier): file found — loading"
    use "`data_path'/diag_rw_weight_multiplier.dta", clear

    file write `fh' `"<div class=scroll><table><thead><tr><th class=r>N complete hh</th><th class=r>Min prob.</th><th class=r>Median prob.</th><th class=r>Max prob.</th><th class=r>Min mult.</th><th class=r>Median mult.</th><th class=r>95th pct. mult.</th><th class=r>Max mult.</th><th class=r>N mult. &gt; 5x</th><th class=r>N mult. &gt; 10x</th><th class=r>N mult. &gt; 20x</th></tr></thead><tbody>"' _n

    local nch    = string(n_complete_hh[1], "%9.0fc")
    local pmin   = string(prob_min[1], "%5.3f")
    local pp50   = string(prob_p50[1], "%5.3f")
    local pmax   = string(prob_max[1], "%5.3f")
    local mmin   = string(mult_min[1], "%6.2f")
    local mp50   = string(mult_p50[1], "%6.2f")
    local mp95   = string(mult_p95[1], "%6.2f")
    local mmax   = string(mult_max[1], "%6.2f")
    local ngt5   = string(n_mult_gt5[1],  "%9.0fc")
    local ngt10  = string(n_mult_gt10[1], "%9.0fc")
    local ngt20  = string(n_mult_gt20[1], "%9.0fc")
    file write `fh' `"<tr><td class=r>`nch'</td><td class=r>`pmin'</td><td class=r>`pp50'</td><td class=r>`pmax'</td><td class=r>`mmin'</td><td class=r>`mp50'</td><td class=r>`mp95'</td><td class=r>`mmax'</td><td class=r>`ngt5'</td><td class=r>`ngt10'</td><td class=r>`ngt20'</td></tr>"' _n
    file write `fh' "</tbody></table></div>" _n
}

// FI adaptation (2026-07-29, tiinasav): histogram under Table 2, added at
// the user's request - a CSS bar chart (no external image/graphing
// engine, stays self-contained like the rest of this report) built from
// diag_rw_weight_multiplier_hist.dta's 8 fixed bins.
// FI adaptation (2026-07-30, tiinasav): switched from a log(count+1) scale
// back to a plain linear scale, at the user's explicit request - bar
// length is now each bin's exact share of all complete households, so it
// reads as a true value rather than a visually inflated one. This means a
// small tail bin (e.g. 5-10x at 0.0%) can end up too thin to see as a bar
// - that is the correct, honest behaviour: the exact N and % are always
// printed as text regardless, and if a run ever had a genuinely large
// tail, its bar would show up clearly under this same linear scale.
if fileexists("`data_path'/diag_rw_weight_multiplier_hist.dta") == 0 {
    file write `fh' `"<p class=meta style=color:#c0392b>diag_rw_weight_multiplier_hist.dta not found in `data_path' — run 04_reweight_FI.do first.</p>"' _n
    display "Section 2 (histogram): file NOT found"
}
else {
    display "Section 2 (histogram): file found — loading"
    use "`data_path'/diag_rw_weight_multiplier_hist.dta", clear
    sort mult_bin

    quietly summarize n_hh
    local n_total_hh = r(sum)

    file write `fh' `"<p class=meta>Same complete-household population as Table 2 above, split into multiplier bins - <span class=hl-swatch-blue></span> blue = typical, close-to-1x multipliers. Bar length is linear (proportional to each bin's exact share of all complete households) - a bin can be too thin to see if its true share is close to 0%. N and % are exact. <span class=hl-swatch></span> Orange = bins (5x and above) flagged as "large" in the discussion below Table 2.</p>"' _n
    file write `fh' "<div class=hist-axes>" _n
    file write `fh' `"<span class=hist-yaxis>Weight multiplier bin</span><span class=hist-xaxis>Share of complete households (%), linear scale &#8594;</span><span class=hist-axes-spacer></span>"' _n
    file write `fh' "</div>" _n
    file write `fh' "<div class=hist>" _n

    local nrows = _N
    forvalues i = 1/`nrows' {
        local lbl   = bin_label[`i']
        local n_i   = n_hh[`i']
        local n_fmt = string(`n_i', "%9.0fc")
        local pct_i = cond(`n_total_hh' > 0, `n_i' / `n_total_hh' * 100, 0)
        local pct_fmt = string(`pct_i', "%4.1f")
        local barpct  = string(`pct_i', "%4.1f")
        local this_bin = mult_bin[`i']
        local barclass = cond(`this_bin' >= 5, "hist-bar-large", "hist-bar")
        file write `fh' `"<div class=hist-row><span class=hist-label>`lbl'</span><div class=hist-track><div class=`barclass' style=width:`barpct'%></div></div><span class=hist-count>`n_fmt' (`pct_fmt'%)</span></div>"' _n
    }
    file write `fh' "</div>" _n
}


/* -------- SECTION 3: LARGE-MULTIPLIER HOUSEHOLDS -------- */
// FI adaptation (2026-07-30, tiinasav): added at the user's request, after
// they asked which variable combinations produce the large multipliers -
// lists the individual complete households behind the >5x tail of Table
// 2's histogram, so a large multiplier can be traced back to the actual
// year/region/household-size combination behind it instead of staying an
// abstract summary statistic. Excludes marital status - see the "why not"
// note in 04_reweight_FI.do next to where this file is built.
file write `fh' `"<h2 id=t3>Table 3: Households with the largest multipliers<span class=fi-only-badge>FI only</span></h2>"' _n
file write `fh' `"<p class=meta>Source: <code>diag_rw_large_multiplier_hh.dta</code> saved by 04_reweight_FI.do - every complete household with a weight multiplier above 5x, sorted largest first (capped at the 200 largest). <b>Household-size cat.</b> uses the same 1/2/3/4+ grouping as the reweighting probit itself. Marital status is deliberately left out here: it was collapsed to household level with "max" across members, so a household with members of different marital statuses could show more than one status as "present" at once - misleading if decoded as a single label.</p>"' _n

if fileexists("`data_path'/diag_rw_large_multiplier_hh.dta") == 0 {
    file write `fh' `"<p class=meta style=color:#c0392b>File not found in <code>`data_path'</code> — run 04_reweight_FI.do first.</p>"' _n
    display "Section 3 (large multipliers): file NOT found"
}
else {
    display "Section 3 (large multipliers): file found — loading"
    use "`data_path'/diag_rw_large_multiplier_hh.dta", clear
    gsort -inv_pr_comphh

    local nrows = _N
    if `nrows' == 0 {
        file write `fh' `"<p class=meta>No complete households exceeded a 5x weight multiplier in this run.</p>"' _n
    }
    else {
        file write `fh' `"<p class=meta>`nrows' household(s) listed.</p>"' _n
        file write `fh' `"<div class=scroll><table><thead><tr><th>Year</th><th>Household ID</th><th class=r>Region (drgn1)</th><th class=r>Household-size cat.</th><th class=r>Completeness prob.</th><th class=r>Multiplier</th></tr></thead><tbody>"' _n
        forvalues i = 1/`nrows' {
            local yr_i   = string(stm[`i'])
            local hh_i   = string(idhh[`i'], "%12.0f")
            local rgn_i  = string(drgn1[`i'])
            local hsz_i  = string(hhsize_cat2[`i'])
            local pr_i   = string(pr_comphh[`i'],     "%5.3f")
            local mult_i = string(inv_pr_comphh[`i'], "%6.2f")
            file write `fh' `"<tr><td>`yr_i'</td><td>`hh_i'</td><td class=r>`rgn_i'</td><td class=r>`hsz_i'</td><td class=r>`pr_i'</td><td class=r>`mult_i'x</td></tr>"' _n
        }
        file write `fh' "</tbody></table></div>" _n
    }
}


/* -------- SECTION 4: WEIGHTS BY YEAR -------- */
file write `fh' `"<h2 id=t4>Table 4: Sampling weight vs. adjusted weight, by year<span class=fi-only-badge>FI only</span></h2>"' _n
file write `fh' `"<p class=meta>Source: <code>diag_rw_weights_by_year.dta</code> saved by 04_reweight_FI.do. <b>Mean dwt (sampling)</b> = original weight before any reweighting adjustment. <b>Mean dwt (adjusted)</b> = weight after the inverse-completeness-probability adjustment, for complete households only. <b>Mean dwt (final)</b> = the weight actually carried forward (adjusted where available, otherwise the original sampling weight).</p>"' _n

if fileexists("`data_path'/diag_rw_weights_by_year.dta") == 0 {
    file write `fh' `"<p class=meta style=color:#c0392b>File not found in <code>`data_path'</code> — run 04_reweight_FI.do first.</p>"' _n
    display "Section 4: file NOT found"
}
else {
    display "Section 4: file found — loading"
    use "`data_path'/diag_rw_weights_by_year.dta", clear
    sort swv

    file write `fh' `"<div class=scroll><table><thead><tr><th>Year</th><th class=r>Mean dwt (sampling)</th><th class=r>Mean dwt (adjusted)</th><th class=r>Mean dwt (final)</th><th class=r>N persons</th></tr></thead><tbody>"' _n

    local nrows = _N
    forvalues i = 1/`nrows' {
        local yr_i   = string(swv[`i'])
        local mds    = string(mean_dwt_sampling[`i'], "%9.2f")
        local mda    = string(mean_dwt_adjusted[`i'], "%9.2f")
        local mdf    = string(mean_dwt_final[`i'],    "%9.2f")
        local npers  = string(n_persons[`i'],         "%9.0fc")
        file write `fh' `"<tr><td>`yr_i'</td><td class=r>`mds'</td><td class=r>`mda'</td><td class=r>`mdf'</td><td class=r>`npers'</td></tr>"' _n
    }
    file write `fh' "</tbody></table></div>" _n
}


/* -------- SECTION 5: BENEFIT-UNIT CONSISTENCY ENFORCEMENT -------- */
// FI adaptation (2026-07-29, tiinasav): expanded at the user's request -
// the original text didn't say what each variable is or why dnc/dhhtp_c4
// change so much more often than the others. Traced dhhtp_c4's and dnc's
// own defining formulas back to 02_create_variables_FI.do to explain it
// properly instead of guessing.
file write `fh' `"<h2 id=t5>Table 5: Benefit-unit consistency enforcement<span class=fi-only-badge>FI only</span></h2>"' _n
file write `fh' `"<p class=meta>Source: <code>diag_rw_bu_consistency.dta</code> saved by 04_reweight_FI.do. <b>Mechanism:</b> benefit-unit members are sorted oldest-first (<code>gsort stm idbenefitunit -dag idperson</code>); each listed variable is then overwritten with the <b>oldest member's own value</b> for every other member of that benefit unit, so the whole unit shares one value - needed because tax/benefit rules operate at the benefit-unit level, not the person level. The counts below are how many observations that overwrite actually touched.</p>"' _n
file write `fh' `"<p class=meta style=max-width:1000px><b>Why dnc/dhhtp_c4 change so much more than the others:</b> both are defined in 02_create_variables_FI.do from each individual's <b>own</b> partnership/parenthood status, not the benefit unit's shared composition - <code>dhhtp_c4</code> is set from a person's own <code>dcpst</code> (partnered or not) and own <code>dnc</code>, and <code>dnc</code> itself counts only <i>that person's own</i> children. In any benefit unit with both parents and dependent children, the parent(s) have <code>dnc</code> &gt; 0 and <code>dhhtp_c4</code> = 2/4 ("with dep. children"), while their own children - who by definition have no dependent children of their own - have <code>dnc</code> = 0 and <code>dhhtp_c4</code> = 1/3 ("no dep. children"). That mismatch is expected in essentially every family-with-children benefit unit, which is why dnc (21.88%) and dhhtp_c4 (21.51%) move together at a similar, sizeable rate - this reflects how common benefit units with children are, not a data problem. dnc02 changes far less often (only households with a child specifically aged 0-2, a narrower group). drgn1 never changes (everyone in a benefit unit already shares one physical address), and dwt/ydses_c5 rarely do (both are already close to household-level constants before this step).</p>"' _n

if fileexists("`data_path'/diag_rw_bu_consistency.dta") == 0 {
    file write `fh' `"<p class=meta style=color:#c0392b>File not found in <code>`data_path'</code> — run 04_reweight_FI.do first.</p>"' _n
    display "Section 5: file NOT found"
}
else {
    display "Section 5: file found — loading"
    use "`data_path'/diag_rw_bu_consistency.dta", clear

    // FI adaptation (2026-07-29, tiinasav): moved the "What each variable
    // is" paragraph into the table itself as its own column, at the
    // user's request, instead of a separate block of prose above it.
    file write `fh' `"<div class=scroll><table><thead><tr><th>Variable</th><th>Variable description</th><th class=r>N changed</th><th class=r>N total</th><th class=r>%</th></tr></thead><tbody>"' _n

    local nrows = _N
    forvalues i = 1/`nrows' {
        local vn  = var_name[`i']
        local nch = string(n_changed[`i'], "%9.0fc")
        local ntt = string(n_total[`i'],   "%9.0fc")
        local pct = string(n_changed[`i'] / n_total[`i'] * 100, "%5.2f")

        if "`vn'" == "dwt" {
            local vdesc "The (adjusted) sampling weight"
        }
        else if "`vn'" == "drgn1" {
            local vdesc "NUTS region"
        }
        else if "`vn'" == "dhhtp_c4" {
            local vdesc "Household composition (1=couple no dep. children, 2=couple with dep. children, 3=not partnered no dep. children, 4=not partnered with dep. children)"
        }
        else if "`vn'" == "ydses_c5" {
            local vdesc "Household non-benefit income quintile (1-5)"
        }
        else if "`vn'" == "dnc02" {
            local vdesc "Number of this person's own dependent children aged 0-2 actually present in the household"
        }
        else if "`vn'" == "dnc" {
            local vdesc "Number of this person's own dependent children aged 0-${age_max_dep_child} actually present in the household"
        }
        else {
            local vdesc ""
        }

        file write `fh' `"<tr><td><code>`vn'</code></td><td>`vdesc'</td><td class=r>`nch'</td><td class=r>`ntt'</td><td class=r>`pct'%</td></tr>"' _n
    }
    file write `fh' "</tbody></table></div>" _n
}


/* -------- SECTION 6: FINAL STARTING POPULATION BY YEAR -------- */
file write `fh' `"<h2 id=t6>Table 6: Final starting population size, by year<span class=fi-only-badge>FI only</span></h2>"' _n
file write `fh' `"<p class=meta>Source: <code>diag_rw_population_by_year.dta</code> saved by 04_reweight_FI.do, computed on each year's own <code>population_initial_fs_`cc'_YYYY.dta</code> slice (after dropping zero-weight observations) - the actual starting population each simulation year would use.</p>"' _n

if fileexists("`data_path'/diag_rw_population_by_year.dta") == 0 {
    file write `fh' `"<p class=meta style=color:#c0392b>File not found in <code>`data_path'</code> — run 04_reweight_FI.do first.</p>"' _n
    display "Section 6: file NOT found"
}
else {
    display "Section 6: file found — loading"
    use "`data_path'/diag_rw_population_by_year.dta", clear
    sort swv

    file write `fh' `"<div class=scroll><table><thead><tr><th>Year</th><th class=r>N persons</th><th class=r>N households</th></tr></thead><tbody>"' _n

    local nrows = _N
    forvalues i = 1/`nrows' {
        local yr_i = string(swv[`i'])
        local np_i = string(n_persons[`i'],     "%9.0fc")
        local nh_i = string(n_households[`i'],  "%9.0fc")
        file write `fh' `"<tr><td>`yr_i'</td><td class=r>`np_i'</td><td class=r>`nh_i'</td></tr>"' _n
    }
    file write `fh' "</tbody></table></div>" _n
}


/* -------- SECTION 7: DATA INTEGRITY CHECKS -------- */
// FI adaptation (2026-07-30, tiinasav): added at the user's request, after
// auditing 04_reweight_FI.do's full console output (every sum/tab/fre/
// display line) for anything essential still missing from this summary.
// Found three checks in the script that verify an ASSUMPTION rather than
// just describe a distribution - a duplicates check right after the
// household-level collapse, a merge-outcome check right after the
// weight-adjustment merge (the script's own comment there claims one
// merge category "can't occur"), and a comparison of the probit's
// predicted probability between complete and incomplete households (does
// the model actually discriminate, beyond what pseudo R2 alone shows).
// All three were previously visible only in the Stata console, never in
// this HTML report.
file write `fh' `"<h2 id=t7>Table 7: Data integrity checks<span class=fi-only-badge>FI only</span></h2>"' _n
file write `fh' `"<p class=meta>Source: <code>diag_rw_data_integrity.dta</code> saved by 04_reweight_FI.do. These three checks each verify a specific assumption the script's own logic depends on, rather than describing a distribution - unlike Tables 1-6, a bad result here would mean something is genuinely wrong upstream, not just "worth a closer look".</p>"' _n

if fileexists("`data_path'/diag_rw_data_integrity.dta") == 0 {
    file write `fh' `"<p class=meta style=color:#c0392b>File not found in <code>`data_path'</code> — run 04_reweight_FI.do first.</p>"' _n
    display "Section 7: file NOT found"
}
else {
    display "Section 7: file found — loading"
    use "`data_path'/diag_rw_data_integrity.dta", clear

    local n_hh_year   = n_hh_year_rows[1]
    local n_dup       = n_duplicate_hh_year[1]
    local n_master    = merge_master_only[1]
    local n_using     = merge_using_only[1]
    local n_matched   = merge_matched[1]
    local pr_inc_mean = pr_incomplete_mean[1]
    local pr_inc_p50  = pr_incomplete_p50[1]
    local pr_comp_mean = pr_complete_mean[1]
    local pr_comp_p50  = pr_complete_p50[1]

    local dup_status  = cond(`n_dup' == 0, "OK", "FAIL")
    local dup_color   = cond(`n_dup' == 0, "#1a7f37", "#c0392b")
    local merge_status = cond(`n_using' == 0, "OK", "FAIL")
    local merge_color  = cond(`n_using' == 0, "#1a7f37", "#c0392b")
    local disc_status  = cond(`pr_comp_mean' > `pr_inc_mean', "OK", "CHECK")
    local disc_color   = cond(`pr_comp_mean' > `pr_inc_mean', "#1a7f37", "#c0392b")

    file write `fh' `"<div class=scroll><table><thead><tr><th>Check</th><th>Result</th><th class=r>Status</th></tr></thead><tbody>"' _n

    file write `fh' `"<tr><td>Duplicate (year, household) rows after the household-level collapse</td><td>`=string(`n_dup', "%9.0fc")' duplicate row(s) out of `=string(`n_hh_year', "%9.0fc")' total</td><td class=r style=color:`dup_color';font-weight:600>`dup_status'</td></tr>"' _n
    file write `fh' `"<tr><td>Weight-adjustment merge: master-only / using-only / matched</td><td>`=string(`n_master', "%9.0fc")' / `=string(`n_using', "%9.0fc")' / `=string(`n_matched', "%9.0fc")'</td><td class=r style=color:`merge_color';font-weight:600>`merge_status'</td></tr>"' _n
    file write `fh' `"<tr><td>Probit discrimination: mean/median predicted probability, incomplete vs. complete households</td><td>`=string(`pr_inc_mean', "%5.3f")' / `=string(`pr_inc_p50', "%5.3f")' (incomplete) vs. `=string(`pr_comp_mean', "%5.3f")' / `=string(`pr_comp_p50', "%5.3f")' (complete)</td><td class=r style=color:`disc_color';font-weight:600>`disc_status'</td></tr>"' _n
    file write `fh' "</tbody></table></div>" _n

    file write `fh' `"<p class=meta style="background:#eef2fb;border-left:3px solid #1d4ed8;padding:.5rem .8rem;max-width:1000px">"' _n
    file write `fh' `"<b>How to read this in plain language:</b> <b>Row 1</b> checks that exactly one row survived per (year, household) in the household-level dataset - if not, something upstream went wrong and the probit model can't be trusted. <b>OK</b> means no duplicates were found, as expected. <b>Row 2</b> checks the merge outcome: "master-only" is expected (members of incomplete households, who were never part of the weight adjustment in the first place), but "using-only" should always be zero by this script's own logic - if it isn't, something unexpected happened in the merge. <b>Row 3</b> checks whether the model actually tells complete and incomplete households apart: if it's working correctly, its predicted probability of being "complete" should be systematically <i>higher</i> for complete households than for incomplete ones - this complements Table 1's pseudo R2, which shows overall fit but not this directly. <b>OK</b> on all three rows means this run shows no sign of a structural problem - the reweighting can be trusted on top of what Tables 1-6 already show.</p>"' _n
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
