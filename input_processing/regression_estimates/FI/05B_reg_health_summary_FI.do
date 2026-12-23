/*******************************************************************************
* PROJECT:              SimPathsFI
* DO-FILE NAME:         05B_reg_health_summary_FI.do
* DESCRIPTION:          Builds health_summary_FI.html - a standalone summary
* 						report for 05_reg_health_FI.do: an Overview of what
* 						that script estimates, a table of each model's own
* 						N/fit-stats/sample if-condition/full spec/VCV
* 						stability check/correlation diagnostic (read from
* 						diag_05_regression_summary_FI.dta), and the
* 						predicted-probability diagnostic histograms
* 						05_reg_health_FI.do exports as PNGs.
********************************************************************************
* COUNTRY:              Finland
* AUTHORS: 				Tiina Sävilammi
* LAST UPDATE:          December 2026 TS
********************************************************************************
* NOTES:
* 		FI adaptation (2026-08-03, tiinasav): replaces the old monolithic
* 		11B_regression_summary_FI.do (one tab per script, all in a single
* 		HTML) with one summary script per regression script, at the user's
* 		request - matching the per-script summary pattern already applied to
* 		01_reg_education_FI.do (01B_reg_education_summary_FI.do) and, before
* 		that, to data_construction/FI (e.g. 02B_panel_summary_FI.do for
* 		02_create_variables_FI.do). This page becomes one tab of
* 		regression_estimates/FI/index_FI.do, the same way
* 		education_summary_FI.html becomes a tab of that same index.
*
* 		HOW TO RUN
* 		----------
* 		Option A - automatically, at the end of 05_reg_health_FI.do (which
* 		calls this file right after its own "cap log close"), so this
* 		report always reflects the latest run - no manual step required.
*
* 		Option B - standalone, any time during development: run
* 		00_master_regression_estimates_FI.do's directory-setup section and
* 		00A_master_conditions_FI.do first in this Stata session (sets
* 		dir_reg_out/dir_reg_data/dir_scripts/country), then run this file directly. The
* 		CONFIGURATION section below checks these globals are present and
* 		stops with a clear error if not.
*
* 		Degrades gracefully: if diag_05_regression_summary_FI.dta or any of
* 		the PNGs don't exist yet (05 hasn't been (fully) run), the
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
   WRITE health_summary_FI.html
   ============================================================ */
local outfile "$dir_reg_out/health_summary_${country}.html"
cap file close healthsum
if fileexists("`outfile'") shell rm "`outfile'"

tempname healthsum
file open `healthsum' using "`outfile'", write replace

file write `healthsum' `"<!DOCTYPE html><html lang=en><head><meta charset=utf-8>"' _n
file write `healthsum' `"<title>SimPathsFI 05: Health Summary</title>"' _n
file write `healthsum' "<style>" _n
file write `healthsum' "body{font-family:system-ui,-apple-system,Segoe UI,Roboto,sans-serif;margin:0;padding:1.2rem 1.5rem;color:#212529;background:#fff}" _n
file write `healthsum' "h1{font-size:1.3rem;margin:0 0 1rem}" _n
file write `healthsum' "h2{font-size:1.05rem;margin:1.2rem 0 .5rem}" _n
file write `healthsum' ".meta{font-size:12px;color:#555;max-width:900px}" _n
file write `healthsum' "table{border-collapse:collapse;font-size:12px;width:100%;table-layout:fixed}" _n
file write `healthsum' "th,td{padding:5px 8px;border:1px solid #dee2e6;text-align:left;vertical-align:top;word-wrap:break-word}" _n
file write `healthsum' "th{background:#2c3e50;color:#fff;font-weight:500}" _n
file write `healthsum' "td.r,th.r{text-align:right;font-variant-numeric:tabular-nums;width:70px}" _n
file write `healthsum' "td.mono{font-family:ui-monospace,Consolas,monospace;font-size:11px}" _n
file write `healthsum' "col.narrow{width:60px} col.num{width:88px} col.modeltype{width:120px} col.wide{width:auto}" _n
file write `healthsum' ".missing-note{color:#c0392b;font-size:13px}" _n
* FI adaptation (2026-08-03, tiinasav): status badges, at the user's
* request, so the model table's own check_status column reads as an
* at-a-glance PASS/FAIL/N-A signal instead of a plain text string.
file write `healthsum' ".badge{display:inline-block;padding:.15rem .5rem;border-radius:4px;font-size:11px;font-weight:600;white-space:nowrap}" _n
file write `healthsum' ".badge-pass{background:#dcfce7;color:#166534}" _n
file write `healthsum' ".badge-fail{background:#fee2e2;color:#991b1b}" _n
file write `healthsum' ".badge-na{background:#f1f5f9;color:#475569}" _n
* FI adaptation (2026-08-03, tiinasav): WARN badge, for H1's ill-conditioning
* check downgraded to a non-halting warning under health_debug_mode.
file write `healthsum' ".badge-warn{background:#fef3c7;color:#92400e}" _n
* FI adaptation (2026-08-04, tiinasav): neutral badge for the new "Model
* type" column - see 01B_reg_education_summary_FI.do's own note.
file write `healthsum' ".badge-model{background:#e0e7ff;color:#3730a3}" _n
* FI adaptation (2026-09-08, tiinasav): recolored from a single yellow
* tr.sig class to a blue-positive/red-negative split, at the user's
* request - same convention as 08B_reg_wages_summary_FI.do's own
* tr.sig-pos/tr.sig-neg, now applied project-wide.
file write `healthsum' "tr.sig-pos td{background:#dbeafe}" _n
file write `healthsum' "tr.sig-neg td{background:#fee2e2}" _n
* FI adaptation (2026-08-07, tiinasav): correlation-matrix view CSS, at the
* user's request - rotated column headers (reading bottom-to-top, via
* writing-mode+rotate) paired with normal left-to-right row headers, the
* usual convention for a correlation/collinearity matrix.
file write `healthsum' ".matrixwrap{overflow-x:auto;margin-bottom:1rem}" _n
file write `healthsum' "table.corrmatrix{table-layout:auto;width:auto;font-family:ui-monospace,Consolas,monospace}" _n
file write `healthsum' "table.corrmatrix th,table.corrmatrix td{padding:3px 7px;text-align:center;white-space:nowrap;word-wrap:normal}" _n
file write `healthsum' "table.corrmatrix th.corner{background:#fff;border:none}" _n
file write `healthsum' "table.corrmatrix th.rowhead{text-align:left;background:#2c3e50;color:#fff}" _n
file write `healthsum' "table.corrmatrix th.colhead{writing-mode:vertical-rl;transform:rotate(180deg);vertical-align:bottom;text-align:left;background:#2c3e50;color:#fff}" _n
file write `healthsum' "table.corrmatrix td.diag{background:#eef2f7;color:#94a3b8}" _n
file write `healthsum' "table.corrmatrix td.sig{background:#fef9c3;font-weight:600}" _n
file write `healthsum' "details{margin:.4rem 0 1rem}" _n
file write `healthsum' "summary{cursor:pointer;font-weight:600;color:#1d4ed8;font-size:12px}" _n
file write `healthsum' "details ul{margin:.4rem 0 0;padding-left:1.1rem;font-size:12px;color:#333}" _n
file write `healthsum' "details li{margin-bottom:.15rem}" _n
file write `healthsum' ".wbhint{font-size:11px;color:#555;margin:.3rem 0 .8rem}" _n
file write `healthsum' "h3{font-size:.92rem;margin:1rem 0 .4rem;color:#1e293b}" _n
* FI adaptation (2026-08-03, tiinasav): pl()-list token styling, at the
* user's request, so the current $h1_pl_list (00A_master_conditions_FI.do)
* renders as one badge per term, with any term NOT present in
* $h1_pl_list_autofit (i.e. manually added since the 2026-08-02 FI-autofit
* baseline) highlighted amber - "what's been hand-tuned" at a glance.
* Terms in $h1_pl_list_autofit but no longer in $h1_pl_list (manually
* removed, e.g. Ded_Dag_sq - a whole covariate dropped, not just
* un-pl()-ed) are listed separately, struck through.
file write `healthsum' ".pl-term{display:inline-block;margin:0 .2rem .3rem 0;padding:.1rem .45rem;border-radius:4px;font-family:ui-monospace,Consolas,monospace;font-size:11px;background:#f1f5f9;color:#334155;border:1px solid #e2e8f0}" _n
file write `healthsum' ".pl-term.pl-added{background:#fef3c7;color:#92400e;border-color:#fcd34d;font-weight:600}" _n
file write `healthsum' ".pl-term.pl-removed{background:#fee2e2;color:#991b1b;border-color:#fca5a5;text-decoration:line-through}" _n
file write `healthsum' ".banner{border-radius:10px;margin:-1.2rem -1.5rem 1.5rem;padding:1.1rem 1.5rem;background:linear-gradient(115deg,#fff7ed 0%,#f9e6eb 20%,#f6e4f0 40%,#efe7f4 60%,#e9eaf8 80%,#dfe9f8 100%);color:#1e293b;box-shadow:0 1px 3px rgba(0,0,0,.08);border:1px solid #f0e4d3}" _n
file write `healthsum' ".banner h1{margin:0}" _n
file write `healthsum' "figure{display:inline-block;margin:.5rem 1rem 1rem 0;max-width:420px}" _n
file write `healthsum' "figure img{max-width:100%;border:1px solid #dee2e6;border-radius:4px}" _n
file write `healthsum' "figcaption{font-size:11px;color:#555;margin-top:.2rem}" _n
* FI adaptation (2026-09-25, tiinasav): coefficient heat map CSS (see the
* heat map block in the effect-size section below). Colours follow the
* project's regression-report significance convention (CLAUDE.md), in three
* z-strength steps.
file write `healthsum' "table.heatmap{table-layout:auto;width:auto;min-width:560px}" _n
file write `healthsum' "table.heatmap td.hm-c,table.heatmap th.hm-c{text-align:center;min-width:110px;font-variant-numeric:tabular-nums}" _n
file write `healthsum' ".hm-ns{background:#f3f4f6;color:#6b7280}" _n
file write `healthsum' ".hm-p1{background:#dbeafe;font-weight:600}" _n
file write `healthsum' ".hm-p2{background:#93c5fd;font-weight:600}" _n
file write `healthsum' ".hm-p3{background:#2a78d6;color:#fff;font-weight:600}" _n
file write `healthsum' ".hm-n1{background:#fee2e2;font-weight:600}" _n
file write `healthsum' ".hm-n2{background:#fca5a5;font-weight:600}" _n
file write `healthsum' ".hm-n3{background:#dc2626;color:#fff;font-weight:600}" _n
file write `healthsum' ".hm-na{background:#fff;color:#9ca3af}" _n
file write `healthsum' ".hm-legend{font-size:11px;color:#555;margin:.3rem 0 1rem}" _n
file write `healthsum' ".hm-sw{display:inline-block;padding:.1rem .45rem;margin-right:.25rem;border-radius:3px;font-weight:600}" _n
file write `healthsum' "</style>" _n
file write `healthsum' "</head><body>" _n

file write `healthsum' `"<div class=banner><h1>05: Health (H1 / H2)</h1></div>"' _n
file write `healthsum' `"<p class=meta>Generated: `ts'</p>"' _n
* FI adaptation (2026-09-25, tiinasav): run time of 05_reg_health_FI.do, at
* the user's request - read from the globals health_runtime_total/_h1/_h2
* that 05 sets right before calling this file (Stata timers 51-53). When
* this file is run standalone those globals are either empty (note shown
* instead) or still hold the last 05 run of this same Stata session.
if "${health_runtime_total}" != "" {
    local rt_min = trim(string(${health_runtime_total} / 60, "%9.1f"))
    file write `healthsum' `"<p class=meta>Run time of 05_reg_health_FI.do: <b>${health_runtime_total} s</b> (`rt_min' min) in total - H1 gologit2 ${health_runtime_h1} s, H2 probit ${health_runtime_h2} s.</p>"' _n
}
else {
    file write `healthsum' `"<p class=meta>Run time: not available (this report was run standalone, without 05_reg_health_FI.do in the same Stata session).</p>"' _n
}

* FI adaptation (2026-12-11, tiinasav): list of the sections with links at
* the top of the page (user request 2026-12-11), as in 11B. toc_section_FI.do
* fills it from this page's own headings.
do "$dir_scripts/toc_section_FI.do" `healthsum'

* --- Overview ---
file write `healthsum' "<h2>Overview</h2>" _n
file write `healthsum' `"<p class=meta>05_reg_health_FI.do estimates the health-transition parameters SimPathsFI uses to project each simulated person's self-rated health and long-term-disability status year to year. Two models, estimated in sequence on the pooled EU-SILC starting population (${country}_pooled_ipop.dta):</p>"' _n
file write `healthsum' `"<ul class=meta>"' _n
file write `healthsum' `"<li><b>H1</b> - generalized ordered logit (gologit2, pl()-constrained proportional-odds specification), self-assessed health status (Poor/Fair/Good/Very Good/Excellent) for individuals aged 16+, on gender, age, lagged health/education/employment/income/household type, region and year.</li>"' _n
* FI adaptation (2026-08-03, tiinasav): corrected - H2's actual probit call
* (i.Deh_c4_High/Medium, no "l" prefix) uses CURRENT education, not lagged;
* and includes BOTH current (i.Dhe_*) and lagged (li.Dhe_*) health, not
* lagged health alone. The bullet below previously said "lagged
* education/health" for both, which didn't match the estimation command -
* see the H2 covariate table below for the exact breakdown.
file write `healthsum' `"<li><b>H2</b> - probit, probability of being long-term sick or disabled, for individuals aged 16+ who are non-students and non-retirees, on gender, age, current education, current AND lagged self-rated health, lagged income quintile/household type/disability status, region and year.</li>"' _n
file write `healthsum' `"</ul>"' _n

* FI adaptation (2026-08-03, tiinasav): data-provenance note for dhe/l_dhe,
* at the user's request after they asked where the lagged health dummies
* (Dhe_Fair_L1 etc.) actually come from. dhe traces back to EU-SILC's PH010
* (general health, self-assessed) via data_construction/FI/02_create_variables_FI.do
* (reverse-coded from PH010's raw 1=Very good..5=Very bad, missing imputed
* for adults 16+); l_dhe/Dhe_*_L1 are then built HERE, in this script, not
* upstream - see the "Where the lagged health dummies come from" note.
file write `healthsum' `"<h3>Where the lagged health dummies come from</h3>"' _n
file write `healthsum' `"<p class=meta><code>dhe</code> (self-rated health, 1=Poor...5=Excellent) originates from EU-SILC's <b>PH010</b> ("general health") variable, reverse-coded and imputed for missing 16+ respondents in <code>data_construction/FI/02_create_variables_FI.do</code>, then carried into the pooled starting population (<code>${cc}_pooled_ipop.dta</code>). The LAG itself is built here, in 05_reg_health_FI.do: <code>l_dhe = dhe[_n-1]</code> for the same person, only when the current wave immediately follows the previous one (no gap) - i.e. that person's self-rated health one year earlier. <code>l_dhe</code> is then dummy-coded (<code>tab l_dhe, gen(L_Dhe_c5_)</code>) into <code>Dhe_Fair_L1/Dhe_Good_L1/Dhe_VeryGood_L1/Dhe_Excellent_L1</code>, baseline = Poor. H1 uses all four as separate dummies (an earlier merge of Good and Very good into <code>Dhe_GoodPlus_L1</code> was reverted - see the history note below). These capture health <i>persistence</i> - how much last year's self-rated health predicts this year's, which is also why adjacent categories (e.g. Good vs Very Good) are hard for a model to tell apart.</p>"' _n

* FI adaptation (2026-08-06, tiinasav): removed H1's "covariates, numeric
* vs. factor" table at the user's request - fully superseded by the
* "Variables (H1)" glossary further below (added later, task #21/22),
* which covers the same regressor list with a fuller per-variable
* description; keeping both was redundant.

* FI adaptation (2026-08-03, tiinasav): H1's pl() list, rendered from
* $h1_pl_list (set in 00A_master_conditions_FI.do, at the user's request so
* all country-to-country tuning of H1's pl()/free split lives in that one
* place, not inside this script's estimation command). Diffed token-by-
* token against $h1_pl_list_autofit (the frozen original FI-autofit-derived
* baseline, 2026-08-02) so any future manual tuning is visually obvious -
* amber badge = added since the baseline, red strikethrough = present in
* the baseline but no longer used. Degrades gracefully (shows a note
* instead of crashing) if these globals aren't set - e.g. this script run
* standalone without 00A having run first in the same session.
file write `healthsum' `"<h3>H1: pl() specification (proportional-odds-constrained terms)</h3>"' _n
if "${h1_pl_list}" == "" | "${h1_pl_list_autofit}" == "" {
    file write `healthsum' `"<p class=missing-note>\$h1_pl_list / \$h1_pl_list_autofit not set - run 00A_master_conditions_FI.do in this Stata session first (00_master_regression_estimates_FI.do does this automatically) to populate this section.</p>"' _n
}
else {
    * FI adaptation (2026-08-03, tiinasav): plain element-by-element
    * set-difference in Mata - both lists are short (~15 tokens), no need
    * for anything cleverer than a nested loop.
    * FI adaptation (2026-08-03, tiinasav): FIXED - "mata: {" (brace on the
    * same line as the colon) is not valid multi-line Mata-block syntax in a
    * batch-run do-file; Stata treated "{" as a complete one-line Mata
    * command (which errored, "unexpected end of line"), then fed every
    * following line to STATA itself as ordinary commands, which crashed
    * with r(3000) and silently truncated this entire report (no H2 table,
    * no resolved-issue note, nothing past this point ever got written) - a
    * real run hit exactly this. The correct form is a bare "mata:" on its
    * own line; "mata:" ... "end" already delimits the block, no extra { }
    * wrapper needed (the inner for-loops' own { } are fine, those are
    * ordinary Mata loop syntax).
    mata:
        cur_tok  = tokens(st_global("h1_pl_list"))
        base_tok = tokens(st_global("h1_pl_list_autofit"))
        added_l  = J(1,0,"")
        for (i=1; i<=cols(cur_tok); i++) {
            is_in_base = 0
            for (j=1; j<=cols(base_tok); j++) {
                if (cur_tok[i] == base_tok[j]) is_in_base = 1
            }
            if (!is_in_base) added_l = added_l, cur_tok[i]
        }
        removed_l = J(1,0,"")
        for (i=1; i<=cols(base_tok); i++) {
            is_in_cur = 0
            for (j=1; j<=cols(cur_tok); j++) {
                if (base_tok[i] == cur_tok[j]) is_in_cur = 1
            }
            if (!is_in_cur) removed_l = removed_l, base_tok[i]
        }
        st_local("pl_added_toks", invtokens(added_l))
        st_local("pl_removed_toks", invtokens(removed_l))
    end

    file write `healthsum' `"<p class=meta>Currently active (\$h1_pl_list):</p>"' _n
    file write `healthsum' `"<p>"' _n
    local pl_cur "${h1_pl_list}"
    local n_cur : word count `pl_cur'
    forvalues i = 1/`n_cur' {
        local tok : word `i' of `pl_cur'
        local is_added : list posof "`tok'" in pl_added_toks
        if `is_added' > 0 file write `healthsum' `"<span class="pl-term pl-added" title="added since the 2026-08-02 FI-autofit baseline">`tok'</span>"' _n
        else file write `healthsum' `"<span class=pl-term>`tok'</span>"' _n
    }
    file write `healthsum' `"</p>"' _n

    if `"`pl_removed_toks'"' != "" {
        file write `healthsum' `"<p class=meta>No longer in pl() (present in the original 2026-08-02 FI-autofit baseline, since removed):</p>"' _n
        file write `healthsum' `"<p>"' _n
        local n_rem : word count `pl_removed_toks'
        forvalues i = 1/`n_rem' {
            local tok : word `i' of `pl_removed_toks'
            file write `healthsum' `"<span class="pl-term pl-removed" title="removed - Ded_Dag_sq was dropped as a covariate entirely, not just un-pl()-ed">`tok'</span>"' _n
        }
        file write `healthsum' `"</p>"' _n
    }
    file write `healthsum' `"<p class=meta>Terms NOT listed here (e.g. Dhe_Fair_L1, Dhe_Excellent_L1, Deh_c4_High, Les_c3_NotEmployed_L1) are free - they get their own coefficient at each of the four dhe category cutoffs rather than one shared coefficient.</p>"' _n
}

* FI adaptation (2026-08-06, tiinasav): removed H2's "covariates, numeric
* vs. factor" table at the user's request, for the same reason as H1's
* above - superseded by the "Variables (H2)" glossary further below.

file write `healthsum' `"<p class=meta>H1's pl()-constrained specification originally failed an exact covariance-matrix singularity check because two pl()-constrained age terms (Dag_sq and an interaction Ded_Dag_sq built from it) were near-perfectly collinear once both were forced to a single shared coefficient across categories; dropping the interaction term (Ded_Dag_sq) resolved this - see this script's own header/inline notes for the full account. A data-driven Mata diagnostic (highest |correlation| between any two trimmed coefficients) was added alongside H1's own eigenvalue stability check to make any future recurrence easier to pinpoint; its result is included in the table below.</p>"' _n
* FI adaptation (2026-09-30, tiinasav): rewritten - the Dhe_GoodPlus_L1
* merge described here was reverted (Java has no Dhe_GoodPlus_L1 regressor),
* and H1 uses Dhe_Good_L1 and Dhe_VeryGood_L1 as separate dummies again.
file write `healthsum' `"<p class=meta><b>History (2026-08-03):</b> a second, distinct collinearity was found between <code>Dhe_Good_L1</code> and <code>Dhe_VeryGood_L1</code> (correlation 0.997), and the two were temporarily merged into one dummy, <code>Dhe_GoodPlus_L1</code>. The merge was later <b>reverted</b>, because Java (Person.DoublesVariables) has no <code>Dhe_GoodPlus_L1</code> regressor. H1 now uses <code>Dhe_Good_L1</code> and <code>Dhe_VeryGood_L1</code> as separate dummies, each with its own coefficient at every threshold, and the model passes the covariance-matrix checks below. See CHANGES_TO_CODE.md for the full history.</p>"' _n
file write `healthsum' `"<p class=meta>Full coefficient/label output for both models is in reg_health.xlsx (sheets Info/Gof/H1_raw/H1/H2) in $dir_reg_out; raw per-process dumps are in raw_results/health/.</p>"' _n

* --- Model summary table ---
file write `healthsum' "<h2>Model summary</h2>" _n
* FI adaptation (2026-08-07, tiinasav): read the debug-subsample fraction
* from health_debug_sample_frac (00A_master_conditions_FI.do) rather than
* hardcoding "30%" here, at the user's request - this text and
* 05_reg_health_FI.do's own "runiform() < ${health_debug_sample_frac}"
* call now share one source of truth instead of two numbers that could
* silently drift apart.
local h1_debugpct = string(${health_debug_sample_frac} * 100, "%3.0f")
file write `healthsum' `"<p class=meta>One row per model, exactly as recorded during the last run of 05_reg_health_FI.do - model type, status (PASS/FAIL/WARN/N-A), whether it ran in health_debug_mode (a `h1_debugpct'% subsample with a looser iterate(50), NOT the real production estimate), N, fit statistic, the sample if-condition, the full estimation command, the VCV eigenvalue stability-check result (max eigenvalue / min-max ratio, H1 only - H2 is a plain probit with no analogous check in this file), and H1's own correlation diagnostic (highest |correlation| between any two trimmed coefficients, and its position pair). <b>Status</b> reflects that same eigenvalue check for H1: PASS if both the largest eigenvalue of H1's own trimmed coefficient covariance matrix is at least 1e-12 (not near-singular) and the smallest/largest eigenvalue ratio is at least 1e-12 (not ill-conditioned); FAIL if either threshold is breached (halts the run in production mode) - or WARN instead of FAIL if health_debug_mode was 1 at estimation time (the check still ran and still failed, but the run was allowed to continue). H2 is a plain probit with no analogous check, so its Status is always N-A. Status and stability values are captured and saved to disk immediately, before any exit-triggering failure, so a FAILING run still shows here accurately instead of leaving this table stale or empty. For what to actually look at in these numbers from SimPaths's own perspective, see the "Models overview" tab on the index page.</p>"' _n

local modeltype_H1 "gologit2"
local modeltype_H2 "probit"

* FI adaptation (2026-08-19, tiinasav): collapsed "Variables" glossary for
* the Sample if-condition column, at the user's request - same pattern as
* 10B_parametric_matching_process_summary_FI.do's own prototype. Covers the
* variables in h1_if_condition/h2_if_condition (00A_master_conditions_FI.do);
* the age threshold those globals also reference (age_becomes_semi_responsible)
* resolves to a plain number in the if-condition text below, not a variable
* name. Definitions traced from data_construction/FI/02_create_variables_FI.do's
* own gen/rename/label var/label define statements.
file write `healthsum' "<details><summary>Variables (Sample if-condition)</summary><ul>" _n
file write `healthsum' `"<li><b>dag</b> - age (stm minus birth year).</li>"' _n
file write `healthsum' `"<li><b>flag_dhe_imp</b> (H1 only) - indicator: self-rated health (dhe) was missing and had to be imputed.</li>"' _n
file write `healthsum' `"<li><b>ded</b> (H2 only) - indicator: currently in continuous education (in full-time education both this wave and the previous one).</li>"' _n
file write `healthsum' `"<li><b>les_c4</b> (H2 only) - labour/economic status: 1 Employed or self-employed, 2 Student, 3 Not employed, 4 Retired.</li>"' _n
file write `healthsum' `"<li><b>flag_deceased</b> - indicator: person has died (excluded from the estimation sample).</li>"' _n
file write `healthsum' "</ul></details>" _n

file write `healthsum' `"<p class=wbhint>Source: diag_05_regression_summary_FI.dta ($dir_reg_data)</p>"' _n

local diagfile "$dir_reg_data/diag_05_regression_summary_FI.dta"
capture use "`diagfile'", clear
if _rc != 0 {
    file write `healthsum' `"<p class=missing-note>diag_05_regression_summary_FI.dta not found in $dir_reg_data - run 05_reg_health_${cc}.do first to populate this table.</p>"' _n
}
else if _N == 0 {
    file write `healthsum' `"<p class=missing-note>diag_05_regression_summary_FI.dta exists but has no rows - the script ran but its own model block(s) may have errored before reaching the frame-append step.</p>"' _n
}
else {
    * FI adaptation (2026-08-03, tiinasav): a diag_05_regression_summary_FI.dta
    * saved by a run of 05_reg_health_FI.do from BEFORE today's edit (which
    * added the stability_max_eig/stability_min_ratio/corr_best_abs/
    * corr_pos_i/corr_pos_j columns) won't have them yet - reading such a
    * stale file would otherwise crash the loop below with "stability_max_eig
    * not found". Backfill all five as missing if not already present, so
    * this report still renders (showing "—" in those columns) instead of
    * erroring; re-run 05_reg_health_FI.do to get real values.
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
    * FI adaptation (2026-08-03, tiinasav): same backfill for the two
    * columns added today (check_status/debug_mode) - see the note above.
    capture confirm variable check_status
    if _rc != 0 gen str48 check_status = ""
    capture confirm variable debug_mode
    if _rc != 0 gen byte debug_mode = .
    * FI adaptation (2026-08-07, tiinasav): same backfill for
    * debug_sample_frac (added alongside health_debug_sample_frac, at the
    * user's request, so this report reads the real subsample fraction H1
    * was estimated at instead of a hardcoded "30%" that could drift out of
    * sync with health_debug_sample_frac). A stale pre-existing diag file
    * falls back to displaying the CURRENT global's value below rather than
    * "—", since that is still a reasonable best guess for what a re-run
    * would use.
    capture confirm variable debug_sample_frac
    if _rc != 0 gen double debug_sample_frac = ${health_debug_sample_frac}

    file write `healthsum' `"<table><colgroup><col class=narrow><col class=modeltype><col class=narrow><col class=narrow><col class=narrow><col class=narrow><col class=narrow><col class=narrow><col class=narrow><col class=narrow><col class=narrow><col class=narrow><col class=narrow><col class=narrow><col class=wide><col class=wide></colgroup>"' _n
    file write `healthsum' `"<thead><tr><th>Process</th><th>Model type</th><th>Status</th><th>Debug mode</th><th class=r>N</th><th>Fit stat</th><th class=r>Value</th><th class=r>Chi2</th><th class=r>Log-lik</th><th class=r>Max eigenvalue</th><th class=r>Min/Max ratio</th><th class=r>Max |corr|</th><th class=r>Corr pos i</th><th class=r>Corr pos j</th><th>Sample if-condition</th><th>Full spec (e(cmdline))</th></tr></thead><tbody>"' _n

    local nrows = _N
    forvalues i = 1/`nrows' {
        local v_process = process[`i']
        local v_modeltype = "`modeltype_`v_process''"
        if `"`v_modeltype'"' == "" local v_modeltype "—"

        * FI adaptation (2026-08-03, tiinasav): render check_status as a
        * colour-coded badge (green PASS / red FAIL / grey N-A) rather than
        * plain text, so the user can see at a glance whether each model
        * actually ran cleanly - a bare string is easy to skim past.
        local v_rawstatus = check_status[`i']
        if "`v_rawstatus'" == "" local v_status `"<span class=badge>—</span>"'
        else if "`v_rawstatus'" == "not yet checked" local v_status `"<span class=badge>not yet checked</span>"'
        else if regexm("`v_rawstatus'", "^PASS") local v_status `"<span class="badge badge-pass">PASS</span>"'
        else if regexm("`v_rawstatus'", "^FAIL") local v_status `"<span class="badge badge-fail" title="`v_rawstatus'">FAIL</span>"'
        else if regexm("`v_rawstatus'", "^N/A") local v_status `"<span class="badge badge-na" title="`v_rawstatus'">N/A</span>"'
        else if regexm("`v_rawstatus'", "^WARN") local v_status `"<span class="badge badge-warn" title="`v_rawstatus'">WARN</span>"'
        else local v_status `"<span class=badge>`v_rawstatus'</span>"'

        local v_debugmode = "—"
        if !missing(debug_mode[`i']) {
            if debug_mode[`i'] == 1 {
                local v_debugpct = string(debug_sample_frac[`i'] * 100, "%3.0f")
                local v_debugmode "Yes (`v_debugpct'% subsample, iterate(50))"
            }
            else local v_debugmode "No (full sample, iterate(200))"
        }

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

        file write `healthsum' `"<tr><td>`v_process'</td><td><span class="badge badge-model">`v_modeltype'</span></td><td>`v_status'</td><td>`v_debugmode'</td><td class=r>`v_n'</td><td>`v_fitname'</td><td class=r>`v_fitval'</td><td class=r>`v_chi2'</td><td class=r>`v_ll'</td><td class=r>`v_maxeig'</td><td class=r>`v_minratio'</td><td class=r>`v_corrabs'</td><td class=r>`v_corri'</td><td class=r>`v_corrj'</td><td class=mono>`v_ifcond'</td><td class=mono>`v_spec'</td></tr>"' _n
    }
    file write `healthsum' "</tbody></table>" _n

    * FI adaptation (2026-08-06, tiinasav): explicit, prominent warning, at
    * the user's request - a WARN badge in the table above is easy to miss
    * (one small icon among sixteen columns). This makes it impossible to
    * miss that at least one model's own numerical-stability check (see
    * "Check 2: ill-conditioning" and "Check 1: near-singularity" in
    * 05_reg_health_FI.do) was downgraded from a hard stop to a warning
    * ONLY because health_debug_mode was 1 for that model's own run - the
    * underlying collinearity/identification problem the check exists to
    * catch has NOT actually been resolved, just not enforced this time.
    quietly count if regexm(check_status, "^WARN")
    if r(N) > 0 {
        file write `healthsum' `"<p class=missing-note><b>Warning:</b> at least one model above ran with <code>health_debug_mode = 1</code> and had a numerical-stability check that would otherwise have HALTED the run (ill-conditioned or near-singular trimmed variance-covariance matrix) - downgraded to a warning instead of a hard stop, per health_debug_mode's own design (a fast, reduced-subsample debug run should not block on a check meant to gate the final production estimate). <b>This is not a production-quality result.</b> Hover the WARN badge above for the exact reason, and see this file's own "RESOLVED" header notes for the same class of problem found and fixed before. Set <code>health_debug_mode = 0</code> in <code>00A_master_conditions_FI.do</code> and re-run before treating these coefficients as final.</p>"' _n
    }

    * FI adaptation (2026-08-07, tiinasav): "Tests for model" section, at the
    * user's request - a compact per-process checklist of which numerical-
    * stability test(s) actually ran and their results. Skips a process
    * entirely (no heading) if its own check_status is blank, "not yet
    * checked", or N/A - H2 has neither test in this file, so it never gets
    * a heading here.
    file write `healthsum' "<h2>Tests for model</h2>" _n
    forvalues i = 1/`nrows' {
        local t_process = process[`i']
        local t_rawstatus = check_status[`i']
        if regexm("`t_rawstatus'", "^PASS|^FAIL|^WARN") {
            file write `healthsum' `"<h3>`t_process'</h3>"' _n
            file write `healthsum' "<h4>Near-singularity / ill-conditioning</h4>" _n
            local t_maxeig = "—"
            if !missing(stability_max_eig[`i']) local t_maxeig = string(stability_max_eig[`i'], "%9.2e")
            local t_minratio = "—"
            if !missing(stability_min_ratio[`i']) local t_minratio = string(stability_min_ratio[`i'], "%9.2e")
            if regexm("`t_rawstatus'", "^PASS") local t_status `"<span class="badge badge-pass">PASS</span>"'
            else if regexm("`t_rawstatus'", "^FAIL") local t_status `"<span class="badge badge-fail" title="`t_rawstatus'">FAIL</span>"'
            else local t_status `"<span class="badge badge-warn" title="`t_rawstatus'">WARN</span>"'
            file write `healthsum' `"<p class=meta>Max eigenvalue: <b>`t_maxeig'</b> (must be at least 1e-12) | Min/Max ratio: <b>`t_minratio'</b> (must be at least 1e-12) | Result: `t_status'</p>"' _n

            if !missing(corr_best_abs[`i']) {
                local t_corrabs = string(corr_best_abs[`i'], "%9.4f")
                file write `healthsum' "<h4>Post-estimation coefficient correlation</h4>" _n
                file write `healthsum' `"<p class=meta>Highest |correlation| between any two of this model's own trimmed coefficients: <b>`t_corrabs'</b> - see the full matrix below.</p>"' _n
            }
        }
    }
}

* --- H1: post-estimation coefficient correlation matrix ---
* FI adaptation (2026-08-07, tiinasav): renders the FULL trimmed-coefficient
* correlation matrix computed by 05_reg_health_FI.do's own corr_best_abs
* diagnostic (persisted to diag_vtrimmed_corr_FI.dta), at the user's
* request, for H1's ESTIMATED COEFFICIENTS' own covariance (the trimmed
* e(V)). H1 only - H2 has no analogous trimmed-coefficient structure in
* this file (plain probit, no pl()-repetition to collapse).
* FI adaptation (2026-08-07, tiinasav): the pre-estimation raw-regressor
* collinearity check (check_collinearity_FI) this section used to sit
* below was removed entirely, at the user's request - it duplicated what
* this post-estimation matrix already shows more usefully (the ESTIMATED
* COEFFICIENTS' own covariance is what actually drives the
* near-singularity/ill-conditioning check, not the raw data). See
* CHANGES_TO_CODE.md for the full history.
file write `healthsum' "<h2>H1: post-estimation coefficient correlation matrix</h2>" _n
file write `healthsum' `"<p class=meta>Correlation between every pair of H1's own ESTIMATED COEFFICIENTS (from the trimmed <code>e(V)</code>, with gologit2's pl()-repeated coefficients collapsed to one each) - the same object the Model summary table's own <code>Max |corr|</code> column already summarizes as a single highest-|correlation| pair; this shows the complete matrix behind that number. A high value here means two coefficients are hard for the model to tell apart empirically (near-collinear in estimation), which is what actually drives the near-singularity/ill-conditioning check above. Values are signed (this is a correlation, not |correlation|); a cell is highlighted at or above <b>${coef_corr_threshold_FI}</b> in absolute value.</p>"' _n

local vtrimdiagfile "$dir_reg_data/diag_vtrimmed_corr_FI.dta"
capture use "`vtrimdiagfile'", clear
if _rc != 0 {
    file write `healthsum' `"<p class=missing-note>diag_vtrimmed_corr_FI.dta not found in $dir_reg_data - run 05_reg_health_${cc}.do first to populate this matrix.</p>"' _n
}
else if _N == 0 {
    file write `healthsum' `"<p class=missing-note>diag_vtrimmed_corr_FI.dta exists but has no rows.</p>"' _n
}
else {
    quietly keep if model == "H1"
    local nf = _N
    if `nf' == 0 {
        file write `healthsum' `"<p class=missing-note>No rows for H1 in diag_vtrimmed_corr_FI.dta - its corr_best_abs diagnostic in 05_reg_health_FI.do may not have run yet.</p>"' _n
    }
    else {
        * Reconstruct H1's own coefficient order (var1 always precedes var2
        * within its own pair - see 05_reg_health_FI.do's own i<j loop that
        * built this file) via a first-appearance scan.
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
        matrix Mvtrim2 = J(`nvars', `nvars', .)
        forvalues k = 1/`nvars' {
            matrix Mvtrim2[`k',`k'] = 1
        }
        forvalues i = 1/`nf' {
            local vv1 = var1[`i']
            local vv2 = var2[`i']
            local posi : list posof "`vv1'" in varorder
            local posj : list posof "`vv2'" in varorder
            if !missing(corr[`i']) {
                matrix Mvtrim2[`posi',`posj'] = corr[`i']
                matrix Mvtrim2[`posj',`posi'] = corr[`i']
            }
        }

        file write `healthsum' `"<div class=matrixwrap>"' _n
        file write `healthsum' `"<table class=corrmatrix><thead><tr><th class=corner></th>"' _n
        forvalues c = 1/`nvars' {
            local vc : word `c' of `varorder'
            file write `healthsum' `"<th class=colhead>`vc'</th>"' _n
        }
        file write `healthsum' "</tr></thead><tbody>" _n
        forvalues r = 1/`nvars' {
            local vr : word `r' of `varorder'
            file write `healthsum' `"<tr><th class=rowhead>`vr'</th>"' _n
            forvalues c = 1/`nvars' {
                local mval = Mvtrim2[`r',`c']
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
                file write `healthsum' `"<td`cellcls'>`celltxt'</td>"' _n
            }
            file write `healthsum' "</tr>" _n
        }
        file write `healthsum' "</tbody></table>" _n
        file write `healthsum' "</div>" _n
    }
}

* --- Explanatory variables and outcome (effect sizes) ---
* FI adaptation (2026-08-04, tiinasav): at the user's request - see
* 01B_reg_education_summary_FI.do's own note for the full rationale.
file write `healthsum' "<h2>Explanatory variables and outcome (effect sizes)</h2>" _n
file write `healthsum' `"<p class=meta>Full per-regressor coefficient table for each model, read directly from reg_health.xlsx (2026-09-10, tiinasav: switched from the raw r(table) dump in raw_results/health/health.xlsx - this is the same sheet the FI-vs-PL comparison chart below already uses, and the same file SimPaths itself reads at simulation time). No p-value/CI here (reg_health.xlsx carries only the point estimate and covariance matrix), so significance is |z|&gt;1.96 instead of P&lt;0.05; rows meeting that threshold are highlighted.</p>"' _n
file write `healthsum' `"<p class=wbhint>Reading the variable names in the ESTIMATION COMMAND (as written in 05_reg_health_FI.do): a capitalized name (Dgn, Dag, ...) is this script's own copy of the lowercase EU-SILC source variable. Prefixes l./li. mean "lagged one period" (li. combines the lag with Stata's own factor operator, i.); a "Ded_" prefix marks an interaction with the in-education dummy (ded). Suffix _sq means squared; _L1 on a variable built by this script (rather than via Stata's live operator) means the same "lagged one period".</p>"' _n
file write `healthsum' `"<p class=wbhint>Reading the variable names in the TABLE BELOW: these are reg_health.xlsx's own cleaned, Java-facing names, already deduplicated to one row per unique regressor (not Stata's raw r(table) notation any more). For H1's own gologit2 rows: a variable in the pl() specification list above satisfies the parallel-lines assumption and appears with a trailing underscore and no category suffix (e.g. "Dgn_") - it has ONE shared coefficient across every dhe threshold; a free (non-pl()) covariate instead gets one row per threshold, each with its own category suffix (e.g. "Dhe_Fair_L1_Poor"). See this page's own pl()-note above the H1 table for the full explanation.</p>"' _n
file write `healthsum' `"<p class=wbhint>Variable types: an indicator is Stata's own term (help fvvarlist) for a 0/1 variable representing one level of a factor - a name ending in a category label (e.g. _Low, _Student, _Q2) is one of these. A factor is the underlying multi-level categorical variable a set of indicators are drawn from. Rather than a separate shared list, each model's own "Variables" glossary below gives the full level set for every factor it uses, right alongside the plain description of every other regressor (continuous or otherwise) - all of a model's variables in one place.</p>"' _n

local effect_sheet1 "Process H1"
* FI adaptation (2026-09-08, tiinasav): clarified why the table below
* never shows an "Excellent" row - same fix as
* 01B_reg_education_summary_FI.do's own E2a label, at the user's request:
* gologit2 with K categories estimates K-1 threshold equations, never one
* for the top category, since it needs no threshold above itself; its own
* effect is implicit in the other thresholds.
local effect_label1 "H1 - outcome: dhe (self-rated health category - gologit2 has one coefficient row per category threshold, never for the top category (Excellent) since it needs no threshold of its own - its effect shows up as the combination of the other thresholds)"
local effect_graph1 "h1_effects"
local effect_graphtitle1 "H1 - outcome: dhe"
local effect_sheet2 "Process H2"
local effect_label2 "H2 - outcome: dlltsd (probability of a limiting long-standing illness/disability)"
local effect_graph2 "h2_effects"
local effect_graphtitle2 "H2 - outcome: dlltsd"

* FI adaptation (2026-09-10, tiinasav): reg_health.xlsx's own sheet names
* (point-estimate+VCV layout, already collapsed to one row per UNIQUE
* regressor - see this file's own header note on the "structure"/
* nonzero_b_structure mechanism) - used by both the table below (since
* entry 377's conversion) and the FI-vs-PL comparison chart (`cz_regsheet'
* further below computes the same H1/H2 mapping independently; kept as a
* separate local there rather than refactored to share this one, to avoid
* touching working chart code while making this change).
local effect_sheet_reg1 "H1"
local effect_sheet_reg2 "H2"

* FI adaptation (2026-12-10, tiinasav): the histograms of the predicted values
* are drawn here from the saved sample files (before: in 05_reg_health_FI.do, so a
* standalone run of this report showed old figures).
do "$dir_scripts/pred_hist_FI.do" "H1_sample" "p1" "in_sample == 1" "H1: predicted probability of Poor health" "Predicted probability" "0.02" "h1_predicted_prob_poor_`cc'.png"
do "$dir_scripts/pred_hist_FI.do" "H1_sample" "p2" "in_sample == 1" "H1: predicted probability of Fair health" "Predicted probability" "0.02" "h1_predicted_prob_fair_`cc'.png"
do "$dir_scripts/pred_hist_FI.do" "H1_sample" "p3" "in_sample == 1" "H1: predicted probability of Good health" "Predicted probability" "0.02" "h1_predicted_prob_good_`cc'.png"
do "$dir_scripts/pred_hist_FI.do" "H1_sample" "p4" "in_sample == 1" "H1: predicted probability of Very Good health" "Predicted probability" "0.02" "h1_predicted_prob_verygood_`cc'.png"
do "$dir_scripts/pred_hist_FI.do" "H1_sample" "p5" "in_sample == 1" "H1: predicted probability of Excellent health" "Predicted probability" "0.02" "h1_predicted_prob_excellent_`cc'.png"
do "$dir_scripts/pred_hist_FI.do" "H2_sample" "p" "in_sample == 1" "H2: predicted probability of long-term sick or disabled" "Predicted probability" "0.02" "h2_predicted_prob_`cc'.png"
* FI adaptation (2026-08-04, tiinasav): moved next to each model's own
* predictor-effect chart below, at the user's request - see
* 01B_reg_education_summary_FI.do's own note on this same move.
local imgfile1 "graphs/h1_predicted_prob_poor_`cc'.png"
local imgcap1  "H1: predicted probability of Poor health"
local imgfile2 "graphs/h1_predicted_prob_fair_`cc'.png"
local imgcap2  "H1: predicted probability of Fair health"
local imgfile3 "graphs/h1_predicted_prob_good_`cc'.png"
local imgcap3  "H1: predicted probability of Good health"
local imgfile4 "graphs/h1_predicted_prob_verygood_`cc'.png"
local imgcap4  "H1: predicted probability of Very Good health"
local imgfile5 "graphs/h1_predicted_prob_excellent_`cc'.png"
local imgcap5  "H1: predicted probability of Excellent health"
local imgfile6 "graphs/h2_predicted_prob_`cc'.png"
local imgcap6  "H2: predicted probability of long-term sick or disabled"
local diagstart1 1
local diagend1   5
local diagstart2 6
local diagend2   6

forvalues k = 1/2 {
    file write `healthsum' `"<h3>`effect_label`k''</h3>"' _n

    * FI adaptation (2026-08-04, tiinasav): moved before the effect-size
    * table below, at the user's request, so the reader learns what each
    * regressor means before meeting it in the table.
    if `k' == 1 {
        file write `healthsum' "<details><summary>Variables (H1)</summary><ul>" _n
        file write `healthsum' `"<li><b>dhe</b> (outcome, factor, 5 levels) - self-rated health: Poor, Fair, Good, VeryGood, Excellent.</li>"' _n
        file write `healthsum' `"<li><b>Ded</b> (indicator) - currently in initial/continuous education. Main effect added 2026-09-25 (pl()-constrained, one shared coefficient); before that H1 had only the interaction Ded_Dgn, inherited from PL.</li>"' _n
        file write `healthsum' `"<li><b>Dgn</b> (factor: dgn, 2 levels) - gender: 0 Female (base), 1 Male.</li>"' _n
        file write `healthsum' `"<li><b>Dag / Dag_sq</b> (continuous) - age / age squared.</li>"' _n
        file write `healthsum' `"<li><b>Ded_Dgn</b> (interaction) - interaction of the in-education dummy with gender (difference between male and female students, given the Ded and Dgn main effects).</li>"' _n
        file write `healthsum' `"<li><b>Dhe_Fair_L1</b> (indicator, lagged) - self-rated health was Fair, relative to the omitted Poor reference (dhe's own base level).</li>"' _n
        // FI adaptation (2026-09-30, tiinasav): replaced the stale Dhe_GoodPlus_L1 entry - the merge was reverted and H1 uses the two separate dummies.
        file write `healthsum' `"<li><b>Dhe_Good_L1 / Dhe_VeryGood_L1</b> (indicators, lagged) - self-rated health was Good / Very good, relative to the omitted Poor reference.</li>"' _n
        file write `healthsum' `"<li><b>Dhe_Excellent_L1</b> (indicator, lagged) - self-rated health was Excellent, relative to the omitted Poor reference.</li>"' _n
        file write `healthsum' `"<li><b>Deh_c4_High / Deh_c4_Low</b> (factor: deh_c4) - own education-level dummies for High and Low, relative to the omitted Na+Medium reference (deh_c4's other two levels; neither has its own dummy in this model).</li>"' _n
        file write `healthsum' `"<li><b>Les_c3_Student_L1 / Les_c3_NotEmployed_L1</b> (factor: les_c3, lagged) - employment-status dummies for Student and NotEmployed, relative to the omitted Employed reference.</li>"' _n
        * FI adaptation (2026-09-25, tiinasav): H1 now uses all four
        * non-base lagged income-quintile dummies (see 05_reg_health_FI.do).
        file write `healthsum' `"<li><b>Ydses_c5_Q2_L1 ... Ydses_c5_Q5_L1</b> (factor: ydses_c5, lagged) - lagged household income-quintile dummies for Q2-Q5, relative to the omitted Q1 (lowest) reference, all pl()-constrained. Until 2026-09-25 H1 had only Q2 (inherited from PL), which contrasted Q2 with Q1+Q3+Q4+Q5 pooled.</li>"' _n
        file write `healthsum' `"<li><b>Dhhtp_c4_CoupleChildren_L1 / Dhhtp_c4_SingleNoChildren_L1 / Dhhtp_c4_SingleChildren_L1</b> (factor: dhhtp_c4, lagged) - household-type dummies, relative to the omitted CoupleNoChildren reference.</li>"' _n
        // FI adaptation (2026-09-04, tiinasav): drgn1 restored to 4 NUTS2012 groups, numbered to match EUROMOD's own donor-file region variable - was 3.
        file write `healthsum' `"<li><b>drgn1 region dummies</b> (factor: drgn1, 4 levels) - 1 Länsi-Suomi (FI19), 2 Helsinki-Uusimaa (FI1B), 3 Etelä-Suomi (FI18/FI1C), 4 Pohjois- ja Itä-Suomi (FI13/FI1A/FI1D); Stata picks its own omitted base.</li>"' _n
        file write `healthsum' `"<li><b>Year_transformed / Year_transformed_sq</b> (continuous) - survey year (centered on 2000) and its square.</li>"' _n
        // FI adaptation (2026-10-01, tiinasav): H1 now has year dummies Y2020/Y2021, as H2 does.
        file write `healthsum' `"<li><b>Y2020 / Y2021</b> (indicators) - individual year dummies (COVID years; 2021 is also the EU-SILC register-based activity-status break), pl()-constrained. Added 2026-10-01; PL's H1 has no year dummies.</li>"' _n
        file write `healthsum' "</ul></details>" _n
    }
    else if `k' == 2 {
        file write `healthsum' "<details><summary>Variables (H2)</summary><ul>" _n
        file write `healthsum' `"<li><b>dlltsd</b> (outcome, indicator) - has a limiting long-standing illness or disability.</li>"' _n
        file write `healthsum' `"<li><b>Dgn</b> (factor: dgn, 2 levels) - gender: 0 Female (base), 1 Male.</li>"' _n
        file write `healthsum' `"<li><b>Dag / Dag_sq</b> (continuous) - age / age squared.</li>"' _n
        file write `healthsum' `"<li><b>Ydses_c5_Q2-Q5</b> (factor: ydses_c5, lagged) - household income-quintile dummies for Q2-Q5, relative to the omitted Q1 (lowest) reference.</li>"' _n
        file write `healthsum' `"<li><b>Deh_c4_High / Deh_c4_Medium</b> (factor: deh_c4) - own education-level dummies for High and Medium, relative to the omitted Na+Low reference (deh_c4's other two levels; neither has its own dummy in this model).</li>"' _n
        file write `healthsum' `"<li><b>Dhe_Poor / Dhe_Fair / Dhe_Good / Dhe_VeryGood</b> (factor: dhe) - current self-rated health dummies, relative to the omitted Excellent reference; the same dummies with (lagged) mark last year's value.</li>"' _n
        file write `healthsum' `"<li><b>Dlltsd</b> (indicator, lagged) - had this same outcome (limiting illness/disability) last year.</li>"' _n
        file write `healthsum' `"<li><b>Dhhtp_c4_CoupleChildren / Dhhtp_c4_SingleNoChildren / Dhhtp_c4_SingleChildren</b> (factor: dhhtp_c4, lagged) - household-type dummies, relative to the omitted CoupleNoChildren reference.</li>"' _n
        file write `healthsum' `"<li><b>drgn1 region dummies</b> (factor: drgn1, 4 levels) - 1 Länsi-Suomi (FI19), 2 Helsinki-Uusimaa (FI1B), 3 Etelä-Suomi (FI18/FI1C), 4 Pohjois- ja Itä-Suomi (FI13/FI1A/FI1D); Stata picks its own omitted base.</li>"' _n
        file write `healthsum' `"<li><b>Year_transformed</b> (continuous) - survey year, centered on 2000.</li>"' _n
        file write `healthsum' `"<li><b>Y2020 / Y2021</b> (indicators) - individual year dummies.</li>"' _n
        file write `healthsum' "</ul></details>" _n
    }

    file write `healthsum' `"<p class=wbhint>Source: reg_health.xlsx, sheet "`effect_sheet_reg`k''"</p>"' _n
    * FI adaptation (2026-09-10, tiinasav): at the user's request, a
    * one-sentence note for H1 specifically, right where a reader first
    * meets its table - variables in the pl() specification list above are
    * constrained to the parallel-lines/proportional-odds assumption
    * (ONE shared coefficient across every dhe threshold), so they appear
    * exactly once below with no outcome-category suffix; a free (non-pl())
    * covariate instead gets one row per threshold, each suffixed by its
    * own category. This resolves a real point of confusion this session:
    * the RAW Stata dump previously used here (raw_results/health.xlsx)
    * showed EVERY row equation-prefixed (e.g. "Poor: 1.Dgn"), including
    * pl()-constrained ones, purely as Stata's own internal bookkeeping for
    * where gologit2 happened to store that (single, shared) coefficient -
    * not a genuine per-category estimate. This table now reads the same
    * cleaned reg_health.xlsx sheet the FI-vs-PL chart below already uses,
    * where a pl()-constrained term's own label genuinely carries no
    * category suffix.
    if `k' == 1 {
        file write `healthsum' `"<p class=wbhint>Variables listed in the pl() specification above satisfy the parallel-lines/proportional-odds assumption and are shown ONCE below, without an outcome-category suffix, since gologit2 estimates a single shared coefficient for them across every dhe threshold; a free (non-pl()) covariate instead gets one row per threshold, each suffixed by its own category (e.g. "_Poor", "_Fair").</p>"' _n
    }
    capture import excel "$dir_reg_out/reg_health.xlsx", sheet("`effect_sheet_reg`k''") clear
    if _rc != 0 {
        file write `healthsum' `"<p class=missing-note>Sheet "`effect_sheet_reg`k''" not found in reg_health.xlsx - run 05_reg_health_${cc}.do first to populate it.</p>"' _n
    }
    else {
        * FI adaptation (2026-09-10, tiinasav): table switched from the raw
        * r(table) dump (raw_results/health/health.xlsx) to this pipeline's
        * own final Java-facing export (reg_health.xlsx), at the user's
        * request - see 02B_reg_leave_parental_home_summary_FI.do's own
        * note on this same conversion for the full rationale. This sheet
        * is already deduplicated to one row per UNIQUE regressor (H1's own
        * "structure"/nonzero_b_structure mechanism collapses repeated
        * pl()-constrained rows across gologit2's own 4 threshold
        * equations - see this file's own "Labels" section), so no
        * equation-prefix/n_eq handling is needed here the way the old
        * raw-dump table needed it. SE is sqrt of the VCV diagonal (column
        * i+1 for row i); no p-value/CI here, so significance is |z|>1.96
        * instead of P<0.05.
        capture tostring A, replace force
        quietly ds
        local allvars `r(varlist)'
        local numvars ""
        foreach v of local allvars {
            if "`v'" != "A" local numvars "`numvars' `v'"
        }
        quietly destring `numvars', replace force

        file write `healthsum' `"<table><colgroup><col class=wide><col class=num><col class=num><col class=num></colgroup>"' _n
        file write `healthsum' `"<thead><tr><th>Explanatory variable</th><th class=r>Coef. (b)</th><th class=r>SE</th><th class=r>z</th></tr></thead><tbody>"' _n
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

            file write `healthsum' `"<tr`v_rowcls'><td class=mono>`v_reg'</td><td class=r>`v_b'</td><td class=r>`v_se'</td><td class=r>`v_z'</td></tr>"' _n
        }
        file write `healthsum' "</tbody></table>" _n

        * FI adaptation (2026-09-10, tiinasav): predictor bar chart
        * re-derived from the same reg_health.xlsx sheet (coefficient + VCV
        * diagonal), coloured by |z|>1.96 instead of P<0.05 - same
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
            * the user's request - H1's own chart was too short. Root
            * cause: gologit2's non-pl() terms get one bar PER threshold
            * (dhe has 5 categories -> 4 cutpoint equations), so H1 alone
            * can have far more bars than a single-equation probit/logit
            * model - the old cap of 15in was clipping the linear formula
            * below (n_bars*0.32+0.3) well before it reached H1's real bar
            * count. Same fix applied to every *B script sharing this
            * identical formula.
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
            file write `healthsum' `"<figure><img src="graphs/`effect_graph`k''_`cc'.png" alt="Predictor effect sizes for `effect_graphtitle`k''"><figcaption>Predictor effect sizes (blue = significant positive (|z|&gt;1.96), red = significant negative, grey = not significant; source: graphs/`effect_graph`k''_`cc'.png)</figcaption></figure>"' _n
        }

        * FI adaptation (2026-09-25, tiinasav): coefficient heat map, at the
        * user's request - same idea as tools/figures/build_h1_heatmap.py.
        * H1: one row per regressor, one column per dhe threshold (each
        * column is its own gologit2 equation: "health better than Poor",
        * "... than Fair", etc.); a pl()-constrained regressor (name ending
        * in a bare "_", one shared coefficient) is one cell spanning all
        * four columns, marked with "*". H2 (plain probit, one equation) gets
        * a single column. Cell text = coefficient, cell colour = z in three
        * strength steps (1.96-4, 4-10, above 10; blue positive, red
        * negative, grey not significant), hover (title) = b, SE and z. Read
        * from the same reg_health.xlsx sheet and the same VCV-diagonal SE as
        * the table above; the data in memory is that sheet, restored after.
        preserve
        gen str80 hm_name = A
        gen double hm_b = B
        gen double hm_se = .
        forvalues i = 2/`=_N' {
            local hm_didx = `i' + 1
            if `hm_didx' <= 26 local hm_dcol = char(64 + `hm_didx')
            else local hm_dcol = char(64 + int((`hm_didx'-1)/26)) + char(65 + mod(`hm_didx'-1,26))
            local hm_v = `hm_dcol'[`i']
            if !missing(`hm_v') & `hm_v' > 0 quietly replace hm_se = sqrt(`hm_v') in `i'
        }
        quietly drop in 1
        quietly drop if missing(hm_name) | hm_name == "" | missing(hm_b)
        gen long hm_order = _n
        gen str12 hm_thr = ""
        gen str80 hm_base = hm_name
        if `k' == 1 {
            foreach hm_t in Poor Fair Good VeryGood {
                quietly replace hm_thr = "`hm_t'" if hm_thr == "" & regexm(hm_name, "_`hm_t'$")
                quietly replace hm_base = regexr(hm_name, "_`hm_t'$", "") if hm_thr == "`hm_t'"
            }
            quietly replace hm_base = regexr(hm_name, "_$", "") if hm_thr == "" & regexm(hm_name, "_$")
        }
        quietly replace hm_thr = "ALL" if hm_thr == ""
        quietly drop if hm_base == "Constant"
        quietly bysort hm_base (hm_order): gen long hm_first = hm_order[1]
        sort hm_first hm_order

        file write `healthsum' `"<p class=wbhint>Coefficient heat map - source: reg_health.xlsx, sheet "`effect_sheet_reg`k''". Cell = coefficient (b), colour = z; hover a cell for b, SE and z.</p>"' _n
        file write `healthsum' `"<table class=heatmap><thead><tr><th>Explanatory variable</th>"' _n
        if `k' == 1 {
            file write `healthsum' `"<th class=hm-c>better than Poor</th><th class=hm-c>better than Fair</th><th class=hm-c>better than Good</th><th class=hm-c>better than VeryGood</th>"' _n
        }
        else {
            file write `healthsum' `"<th class=hm-c>Coefficient (probit)</th>"' _n
        }
        file write `healthsum' "</tr></thead><tbody>" _n

        quietly levelsof hm_first, local(hm_firsts)
        foreach hm_f of local hm_firsts {
            quietly levelsof hm_base if hm_first == `hm_f', local(hm_bname) clean
            file write `healthsum' `"<tr><td class=mono>`hm_bname'</td>"' _n
            quietly count if hm_first == `hm_f' & hm_thr == "ALL"
            if r(N) > 0 local hm_tlist "ALL"
            else local hm_tlist "Poor Fair Good VeryGood"
            foreach hm_t of local hm_tlist {
                quietly count if hm_first == `hm_f' & hm_thr == "`hm_t'"
                if r(N) == 0 {
                    file write `healthsum' `"<td class="hm-c hm-na">—</td>"' _n
                    continue
                }
                quietly summarize hm_b if hm_first == `hm_f' & hm_thr == "`hm_t'", meanonly
                local hm_bv = r(mean)
                quietly summarize hm_se if hm_first == `hm_f' & hm_thr == "`hm_t'", meanonly
                local hm_sev = r(mean)
                local hm_zv = .
                if !missing(`hm_sev') {
                    if `hm_sev' > 0 local hm_zv = `hm_bv' / `hm_sev'
                }

                local hm_cls "hm-ns"
                if !missing(`hm_zv') {
                    local hm_az = abs(`hm_zv')
                    local hm_sgn "n"
                    if `hm_zv' > 0 local hm_sgn "p"
                    if `hm_az' > 10 local hm_cls "hm-`hm_sgn'3"
                    else if `hm_az' > 4 local hm_cls "hm-`hm_sgn'2"
                    else if `hm_az' > 1.96 local hm_cls "hm-`hm_sgn'1"
                }

                local hm_ab = abs(`hm_bv')
                local hm_fmt "%9.2f"
                if `hm_ab' < 0.1 local hm_fmt "%9.3f"
                if `hm_ab' < 0.01 local hm_fmt "%9.4f"
                local hm_bs = trim(string(`hm_bv', "`hm_fmt'"))
                local hm_ses "—"
                if !missing(`hm_sev') local hm_ses = trim(string(`hm_sev', "%9.4f"))
                local hm_zs "—"
                if !missing(`hm_zv') local hm_zs = trim(string(`hm_zv', "%9.2f"))

                local hm_tlab "better than `hm_t'"
                if "`hm_t'" == "ALL" local hm_tlab "all thresholds (shared, pl())"
                if `k' == 2 local hm_tlab "probit"
                local hm_span ""
                local hm_txt "`hm_bs'"
                if "`hm_t'" == "ALL" & `k' == 1 {
                    local hm_span " colspan=4"
                    local hm_txt "`hm_bs' *"
                }
                file write `healthsum' `"<td class="hm-c `hm_cls'"`hm_span' title="`hm_bname', `hm_tlab': b=`hm_bs', SE=`hm_ses', z=`hm_zs'">`hm_txt'</td>"' _n
            }
            file write `healthsum' "</tr>" _n
        }
        file write `healthsum' "</tbody></table>" _n
        file write `healthsum' `"<p class=hm-legend>Colour = z: <span class="hm-sw hm-n3">z &lt; -10</span><span class="hm-sw hm-n2">-10 to -4</span><span class="hm-sw hm-n1">-4 to -1.96</span><span class="hm-sw hm-ns">not significant</span><span class="hm-sw hm-p1">1.96 to 4</span><span class="hm-sw hm-p2">4 to 10</span><span class="hm-sw hm-p3">z &gt; 10</span></p>"' _n
        if `k' == 1 {
            file write `healthsum' `"<p class=wbhint>* = pl()-constrained regressor: one shared coefficient across all four thresholds (proportional odds), drawn as one cell spanning the columns. Constant terms are left out.</p>"' _n
        }
        restore

        * FI adaptation (2026-09-08, tiinasav): FI-vs-PL comparison chart
        * (z-value scatter, symmetric-log axes, 1:1 reference line), at the
        * user's request - always sourced from reg_health.xlsx's
        * point-estimate+VCV sheet (never raw_results/health/health.xlsx,
        * even though this file's own table above uses that richer dump),
        * rendered as inline SVG so each point's own regressor name shows
        * on hover via a native <title> tooltip.
        * FI adaptation (2026-09-08, tiinasav): matching is now fully
        * AUTOMATIC (exact string equality on each side's own cleaned
        * regressor name, via Stata's own merge), at the user's request -
        * replaces the earlier hand-typed per-equation cz_fi/cz_pl/cz_disp
        * mapping lists. See CLAUDE.md's own updated "Regression Summary
        * Report Design System" section for the full rationale. Point
        * tooltips show each side's own raw regressor name, not a
        * hand-written phrase.
        *
        * H1 substantive finding this naturally reproduces (previously
        * hand-documented, now self-showing via the unmatched-detection
        * caption below): FI's own $h1_pl_list
        * (00A_master_conditions_FI.do) constrains Dgn, Les_c3_Student_L1,
        * Les_c3_NotEmployed_L1, Ydses_c5_Q2_L1, Dhhtp_c4_CoupleChildren_L1,
        * Dhhtp_c4_SingleNoChildren_L1, Year_transformed, Deh_c4_Low, and
        * Dag_sq to a SINGLE coefficient (proportional-odds satisfied,
        * trailing-underscore label, e.g. "Dgn_"), but PL's own real header
        * shows every one of these VARYING per threshold instead
        * (Dgn_Poor/Fair/Good/VeryGood etc.) - the two countries' own
        * gologit2 estimations independently chose a DIFFERENT
        * proportional-odds subset for their own data, not a naming
        * mismatch. The reverse also happens for Ded_Dgn/Deh_c4_High (FI
        * varies per threshold, PL constrains to one). A variable whose
        * FI/PL cardinality differs this way (1 FI value vs. 4 PL values,
        * or vice versa) never produces an identical string on both sides,
        * so it naturally falls out to the unmatched-detection caption on
        * BOTH sides - which is itself the substantive finding (FI and PL
        * disagree on which health predictors satisfy the
        * proportional-odds assumption), surfaced automatically rather
        * than hand-curated. (FI's former merged "Dhe_GoodPlus_L1" was
        * reverted; FI and PL now both keep Good_L1/VeryGood_L1 separate.)
        local cz_regsheet = cond(`k' == 1, "H1", "H2")

        capture import excel "$dir_reg_out/reg_health.xlsx", sheet("`cz_regsheet'") clear
        local cz_import_rc = _rc
        if `cz_import_rc' != 0 {
            file write `healthsum' `"<p class=missing-note>Sheet "`cz_regsheet'" not found in reg_health.xlsx - run 05_reg_health_${cc}.do first to populate it.</p>"' _n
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
            capture import excel "$dir_scripts/../../../input/PL/reg_health.xlsx", ///
                sheet("`cz_regsheet'") clear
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
                file write `healthsum' `"<p class=wbhint>Source: reg_health.xlsx (FI) vs. input/PL/reg_health.xlsx (PL), sheet "`cz_regsheet'"</p>"' _n
                file write `healthsum' `"<figure><svg viewBox="0 0 `cz_w' `cz_h'" style="max-width:420px" font-family="system-ui,-apple-system,Segoe UI,sans-serif">"' _n
                file write `healthsum' `"<style>.cz-ax{stroke:#c3c2b7;stroke-width:1}.cz-sig{stroke:#c3c2b7;stroke-width:1;stroke-dasharray:2 3}.cz-ref{stroke:#989691;stroke-width:1.5;stroke-dasharray:5 4}.cz-tick{fill:#898781;font-size:9px}.cz-lab{fill:#52514e;font-size:10.5px}.cz-pt-pos{fill:#2a78d6;stroke:#ffffff;stroke-width:1.5;cursor:pointer}.cz-pt-neg{fill:#dc2626;stroke:#ffffff;stroke-width:1.5;cursor:pointer}.cz-pt-ns{fill:#9ca3af;stroke:#ffffff;stroke-width:1.5;cursor:pointer}.cz-title{fill:#1d4ed8;font-size:12px;font-weight:600}</style>"' _n
                file write `healthsum' `"<text class="cz-title" x="`cz_ml'" y="12" text-anchor="start">`cz_regsheet': FI vs. PL z-values</text>"' _n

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
                    file write `healthsum' `"<line class="`cz_cls'" x1="`cz_px'" y1="`cz_y1'" x2="`cz_px'" y2="`cz_y2'"/>"' _n
                    file write `healthsum' `"<line class="`cz_cls'" x1="`cz_x1'" y1="`cz_py'" x2="`cz_x2'" y2="`cz_py'"/>"' _n
                }

                local cz_d_x1 = string(`cz_ml', "%9.1f")
                local cz_d_y1 = string(`cz_mt' + `cz_ph', "%9.1f")
                local cz_d_x2 = string(`cz_ml' + `cz_pw', "%9.1f")
                local cz_d_y2 = string(`cz_mt', "%9.1f")
                file write `healthsum' `"<line class="cz-ref" x1="`cz_d_x1'" y1="`cz_d_y1'" x2="`cz_d_x2'" y2="`cz_d_y2'"/>"' _n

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
                        file write `healthsum' `"<line class="cz-ax" x1="`cz_pxs'" y1="`cz_ty1'" x2="`cz_pxs'" y2="`cz_ty2'"/>"' _n
                        file write `healthsum' `"<text class="cz-tick" x="`cz_pxs'" y="`cz_tyl'" text-anchor="middle">`cz_lblnum'</text>"' _n

                        local cz_pys = string(`cz_py', "%9.1f")
                        local cz_tx1 = string(`cz_ml' - 3, "%9.1f")
                        local cz_tx2 = string(`cz_ml', "%9.1f")
                        local cz_txl = string(`cz_ml' - 6, "%9.1f")
                        local cz_pysl = string(`cz_py' + 3, "%9.1f")
                        file write `healthsum' `"<line class="cz-ax" x1="`cz_tx1'" y1="`cz_pys'" x2="`cz_tx2'" y2="`cz_pys'"/>"' _n
                        file write `healthsum' `"<text class="cz-tick" x="`cz_txl'" y="`cz_pysl'" text-anchor="end">`cz_lblnum'</text>"' _n
                    }
                }

                local cz_xt_x = string(`cz_ml' + `cz_pw'/2, "%9.1f")
                local cz_xt_y = string(`cz_h' - 4, "%9.1f")
                file write `healthsum' `"<text class="cz-lab" x="`cz_xt_x'" y="`cz_xt_y'" text-anchor="middle">PL z-value</text>"' _n
                local cz_yt_y = string(`cz_mt' + `cz_ph'/2, "%9.1f")
                file write `healthsum' `"<text class="cz-lab" x="10" y="`cz_yt_y'" text-anchor="middle" transform="rotate(-90 10 `cz_yt_y')">FI z-value</text>"' _n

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

                    file write `healthsum' `"<circle class="`cz_ptcls'" cx="`cz_px'" cy="`cz_py'" r="5"><title>`cz_lbl_v': FI z=`cz_zfi_s', PL z=`cz_zpl_s'</title></circle>"' _n
                }

                file write `healthsum' "</svg>" _n

                local cz_fi_disp = subinstr(trim("`cz_unmatched_fi'"), "&", "&amp;", .)
                local cz_fi_disp = subinstr("`cz_fi_disp'", "<", "&lt;", .)
                local cz_fi_disp = subinstr("`cz_fi_disp'", ">", "&gt;", .)
                if `"`cz_fi_disp'"' == "" local cz_fi_disp "(none)"
                local cz_pl_disp = subinstr(trim("`cz_unmatched_pl'"), "&", "&amp;", .)
                local cz_pl_disp = subinstr("`cz_pl_disp'", "<", "&lt;", .)
                local cz_pl_disp = subinstr("`cz_pl_disp'", ">", "&gt;", .)
                if `"`cz_pl_disp'"' == "" local cz_pl_disp "(none)"
                local cz_cap "Hover a point for its own variable name and exact z-values. Point color reflects FI's own coefficient: blue = significant (|z|&gt;1.96) positive, red = significant negative, grey = not significant. Dashed line = 1:1 (y=x); dotted lines = 0 and the +/-1.96 significance boundary on each axis. Regressors are matched automatically by exact name - not included in the comparison (differing name, threshold structure, or country-only regressor) - FI: `cz_fi_disp'; PL: `cz_pl_disp'."
                file write `healthsum' `"<figcaption>`cz_cap'</figcaption></figure>"' _n
            }
        }
        * FI adaptation (2026-08-04, tiinasav): predicted-probability
        * diagnostic image(s) moved here, right after this model's own
        * effect-size chart, at the user's request.
        forvalues j = `diagstart`k''/`diagend`k'' {
            if fileexists("$dir_reg_out/`imgfile`j''") == 0 {
                file write `healthsum' `"<p class=missing-note>`imgfile`j'' not found - run 05_reg_health_${cc}.do to generate it.</p>"' _n
            }
            else {
                file write `healthsum' `"<figure><img src="`imgfile`j''" alt="`imgcap`j''"><figcaption>`imgcap`j'' (source: `imgfile`j'')</figcaption></figure>"' _n
            }
        }
    }

}

// FI adaptation (2026-12-10, tiinasav): word clouds of the explanatory
// variables, one per equation (word size = |z|), written by
// wordcloud_section_FI.do from this run's point-estimate + VCV sheets.
do "$dir_scripts/wordcloud_section_FI.do" `healthsum' "$dir_reg_out/reg_health.xlsx" "H1" "Poor Fair Good VeryGood" "H1 - self-rated health" "intro"
do "$dir_scripts/wordcloud_section_FI.do" `healthsum' "$dir_reg_out/reg_health.xlsx" "H2" "" "H2 - long-term disability" ""

// FI adaptation (2026-12-10, tiinasav): the year-by-year fit diagnostic
// is computed here, right before its section, from the saved estimation
// samples (before: in 05_reg_health_FI.do, so a standalone run of this report showed
// an old result).
do "$dir_scripts/diag_year_fit_${country}.do" "H1 H2"

// FI adaptation (2026-10-01, tiinasav): year-by-year fit (time-trend check)
// section, written by diag_year_fit_section_FI.do from diag_year_fit_FI.do's
// results - shows whether the trend captures each year or a year dummy is needed.
do "$dir_scripts/diag_year_fit_section_${country}.do" `healthsum' "H1 H2"

file write `healthsum' "</body></html>" _n
file close `healthsum'

display "Health summary saved to:"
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
