********************************************************************************
* PROJECT:              SimPaths EU
* DO-FILE NAME:         01B_fix_pl031_gap_FI.do
* DESCRIPTION:          Backfills pl031 for 2018-2020, which the cumulative
*                        panel leaves largely missing for those years.
********************************************************************************
* COUNTRY:              FI
* AUTHORS:              Tiina Sävilammi
* LAST UPDATE:          December 2026 TS
* NOTE:                 Called from 00_master_data_set_construction_FI.do - see
*                        master file for further details. Run AFTER
*                        01_prepare_pooled_data_FI.do and BEFORE
*                        02_create_variables_FI.do.
********************************************************************************
/*
WHY THIS SCRIPT EXISTS

  panel_summary_FI.html Table 5 shows pl031 coverage collapsing in
  2018-2020 (71% / 44% / 21% of n obs that year), with pl032 (its
  replacement) also at 0% those same years.

  Eurostat/GESIS renamed the "self-defined current economic status"
  variable from pl031 to pl032 starting with the 2021 EU-SILC release,
  without backcoding pre-2021 years into the new variable. FI's
  cumulative panel (built by eusilcpanel_loop.do) is backward-selected:
  each rotation group's data is taken from its MOST RECENT available
  release. So for 2018-2020, an increasing share of rows are sourced from
  2021+ releases whose P-file has neither pl031 (renamed away) nor pl032
  (never asked retrospectively) — hence the gap. PL/HU hit the exact same
  problem (see the "AB" comment in 02_create_variables_PL.do) and fixed
  it by merging in an older, non-backward-selected panel that still had
  pl031; no such panel exists for FI, so this script rebuilds the fix
  from the raw per-release CSVs directly.

HOW THIS SCRIPT WORKS, IN FOUR STEPS

  1. Record current pl031 coverage for 2018-2020 (for the before/after
     report at the end).

  2. For each release in `releases_to_scan' (2018-2023: 2021-2023 are
     included speculatively in case a transitional release kept pl031
     alongside pl032, each guarded by a "does pl031 exist" check that
     skips it otherwise), import its raw longitudinal P-file CSV. Each
     release
     file covers FOUR calendar years, not just the one matching its own
     filename (confirmed empirically: the 2018-vintage file has 46,910
     rows total, of which only 13,376 are year==2018). So every release
     is scanned for ALL THREE gap years, not just its own — e.g. the 2020
     release may carry an intact pl031 value for a 2018 person whose OWN
     2018 release doesn't have them at all (their current panel row for
     2018 must be sourced, via backward selection, from a later release
     the 2018 file itself never covered).

     A release's window only looks BACKWARD from its own year, so among
     the guaranteed-to-have-pl031 releases (2018-2020): 2018 can be found
     in all three (2018/2019/2020), 2019 in two (2019/2020), but 2020
     only in 2020 itself — no pre-2021 release reaches forward to it,
     making 2020 structurally the hardest of the three if 2021-2023
     turn out not to have pl031. If any of 2021/2022/2023 DO still carry
     it, their windows reach back far enough to help ALL three gap years
     symmetrically (e.g. the 2023 release's window would reach back to
     2020), which is exactly why they're worth trying despite the 2021
     rename.

  3. A person-year can now have several candidate pl031 values (one from
     each release that happened to carry them). Keep only one: the
     release closest to that calendar year (its own "home" release)
     wins, falling back to a neighbouring release otherwise.

  4. Merge the recovered values into the pooled panel on
     (year, country, pb030) and fill pl031 ONLY where it is currently
     missing. Every other column, and every year outside 2018-2020, is
     left untouched.

  This will usually not reach 100% coverage. Some person-years' current
  panel row may be sourced from a 2021+ release that NO pre-2021 release
  ever covered at all (e.g. a household that only entered the sample in
  2021+). That residual gap is a genuine data-availability limit, not a
  bug — the diagnostics printed while this script runs make it visible
  rather than silent.

  WHY MATCH ON pb030 (not upid/uhid): upid/uhid are synthetic IDs that
  eusilcpanel_loop.do constructs from country + rotation group + dropout
  year + pid — artifacts of ITS OWN backward-selection logic, which can
  differ between releases for the same real person. pb030 is the P-file's
  raw, release-native person ID, so it is the right key for reconciling
  data ACROSS releases. It is formatted here exactly as
  eusilcpanel_loop.do formats it when building MasterP.dta (~line 550 of
  that script: tostring pb030, format("%15.0f")), so it matches the
  pooled data's own pb030 column directly — no separate "pid" variable is
  created here, because the pooled data already has an unrelated one
  (inherited from the R-file's rb030) and reusing that name would collide
  with it.

  INPUT:
    ${dir_data}/${country}-SILC_pooled_all_obs_01.dta
      (output of 01_prepare_pooled_data_FI.do)
    `csv_path'/${country}/<release_year>/UDB_l${country}<yy>P.csv
      (raw longitudinal P-file releases; same source and naming
      eusilcpanel_loop.do reads from — see its CONFIGURATION section)

  OUTPUT:
    ${dir_data}/${country}-SILC_pooled_all_obs_01.dta (overwritten in place)

  If a future panel rebuild changes which years are affected, or GESIS
  backfills pl032 for these years, update `gap_years' below and re-check
  Table 5 before assuming this script is still needed.
*/
********************************************************************************

cap log close

* EDIT: path to the raw EU-SILC longitudinal release CSVs. Must match
* csv_path in eusilcpanel_loop.do (data_preprocessing/) since this script
* reads from the same source.
* FI adaptation (2026-12-23, tiinasav): the path is the global
* path_eusilc_csv_FI (YOUR OWN PATHS in 00A), the same
* global eusilcpanel_loop.do reads, so the two cannot differ.
local csv_path "${path_eusilc_csv_FI}"
if "`csv_path'" == "" | strpos("`csv_path'", "/path/to/") > 0 {
    display as error "01B_fix_pl031_gap_FI.do: global path_eusilc_csv_FI is empty or still has its example value. Set it under YOUR OWN PATHS in 00A_master_conditions_FI.do and run that file first."
    exit 198
}

* Years to fix (see Table 5 for current coverage) and the releases to
* search for them. Kept as two separate locals in case a future gap
* affects different years than it does releases to search — today they
* happen to be identical.
local gap_years      "2018 2019 2020"
* FI adaptation (2026-07-09, tiinasav): a release's longitudinal window
* only looks BACKWARD from its own publication year (release R covers
* roughly R-3 to R), so year 2020 can only ever be found in the 2020
* release itself — 2018/2019 releases don't reach forward to 2020, and
* releases from 2021 onward are assumed to have dropped pl031 in favour
* of pl032. 2021-2023 are included here anyway, each guarded by a "does
* pl031 exist in this file" check, in case any of them kept both
* variables during a transition period — cheap to try, safe to fail.
local releases_to_scan "2018 2019 2020 2021 2022 2023"
local gap_years_commas : subinstr local gap_years " " ", ", all


/* ============================================================
   STEP 1 — snapshot pl031 coverage for the gap years, BEFORE the fix
   ============================================================ */

preserve
    use "${dir_data}/${country}-SILC_pooled_all_obs_01.dta", clear
    keep if inlist(year, `gap_years_commas')
    gen byte has_p     = (pb010 != .)              // P-file-matched (adult) row
    gen byte has_pl031 = (pl031 != . & pl031 > 0)
    collapse (sum) n_obs_before = has_p (sum) n_pl031_before = has_pl031, by(year)
    tempfile before_counts
    save `before_counts'
restore


/* ============================================================
   STEP 2 — scan every release for every gap year, pool the results
   ============================================================ */

* explicit clear: 01_prepare_pooled_data_FI.do leaves its pooled dataset in
* memory when this script runs right after it in the same session, and
* "save, emptyok" only tolerates zero observations — it does not clear()
clear
tempfile recovered
save `recovered', emptyok replace

foreach relyr of local releases_to_scan {
    local year_short = substr("`relyr'", 3, 2)
    local filepath "`csv_path'/${country}/`relyr'/UDB_l${country}`year_short'P.csv"

    display " "
    display "--- Release `relyr': `filepath' ---"
    cap confirm file "`filepath'"
    if _rc != 0 {
        display as error "  File not found, skipping this release."
        continue
    }

    import delimited using "`filepath'", case(upper) asdouble clear
    cap tostring PB020, replace

    * EU-SILC CSVs come with uppercase variable names; the rest of this
    * pipeline (and the pooled data being matched against) uses lowercase
    foreach var of varlist _all {
        local new_var = lower("`var'")
        cap rename `var' `new_var'
    }

    cap confirm variable pl031
    if _rc != 0 {
        display "  This release has no pl031 column — skipping (expected for 2021+)."
        continue
    }

    * pb030 must be formatted identically to how eusilcpanel_loop.do
    * formats it when building MasterP.dta — see the note at the top of
    * this file for why pb030 (not upid) is the matching key
    tostring pb030, replace format("%15.0f")
    gen year    = pb010
    gen country = pb020

    display "  Years present in this release's P-file:"
    tab year

    * This release file spans 4 calendar years; keep whichever of THIS
    * script's gap years happen to fall inside it (usually all 3, or a
    * subset near this release's own year)
    keep if inlist(year, `gap_years_commas') & country == "${country}"
    keep year country pb030 pl031
    rename pl031 pl031_orig
    gen source_release = `relyr'
    display "  -> " _N " rows kept (any gap year found in this release)"

    duplicates drop year country pb030 source_release, force

    append using `recovered'
    save `recovered', replace
}

describe using `recovered'
if r(N) == 0 {
    display as error "No rows recovered from any release — check csv_path and file availability. Pooled data left unchanged."
    // FI adaptation (2026-10-02, tiinasav): exit 198 instead of a plain exit.
    // A plain exit ends only this do-file, so 00_master_data_set_construction_FI.do
    // went on to 02 with the pl031 gap unfilled and no visible error; a non-zero
    // return code stops the master here.
    exit 198
}


/* ============================================================
   STEP 3 — one value per person-year: prefer the closest ("home") release
   ============================================================ */

use `recovered', clear
gen priority = abs(source_release - year)        // 0 = this IS the home release
sort year country pb030 priority
duplicates drop year country pb030, force         // keeps the lowest-priority row per key
drop priority source_release

display " "
display "--- Recovered rows per gap year, after keeping one value per person ---"
tab year

tempfile recovered_final
save `recovered_final'
local recovered `recovered_final'


/* ============================================================
   STEP 4 — merge into the pooled panel; fill pl031 only where missing
   ============================================================ */

use "${dir_data}/${country}-SILC_pooled_all_obs_01.dta", clear

merge m:1 year country pb030 using `recovered'

* _merge==1: pooled-panel row with no match in any scanned release — the
*            data genuinely was not found (real data-availability gap).
* _merge==2: a recovered CSV row with no match in the pooled panel. Such a
*            row has only year, country, pb030 and pl031_orig, so it would
*            enter the panel as a near-empty orphan observation (and get
*            pl031 filled below). Dropped right after the tabulation.
* _merge==3: matched — these are the rows that can actually be filled.
display " "
display "--- Merge outcome by year (1=panel only, 2=recovered CSV only, 3=matched) ---"
tab year _merge if inlist(year, `gap_years_commas')

drop if _merge == 2

display " "
display "--- Of the matched (_merge==3) rows, how many actually had pl031 missing and got filled ---"
tab year if pl031 == . & pl031_orig != . & _merge == 3

replace pl031 = pl031_orig if pl031 == . & pl031_orig != .

drop pl031_orig _merge


/* ============================================================
   STEP 5 — before/after report, then save
   ============================================================ */

preserve
    keep if inlist(year, `gap_years_commas')
    gen byte has_p     = (pb010 != .)
    gen byte has_pl031 = (pl031 != . & pl031 > 0)
    collapse (sum) n_obs_after = has_p (sum) n_pl031_after = has_pl031, by(year)
    merge 1:1 year using `before_counts', nogen
    gen pct_before = n_pl031_before / n_obs_before * 100
    gen pct_after  = n_pl031_after  / n_obs_after  * 100
    display " "
    display "--- pl031 coverage before vs after this script ---"
    list year n_obs_before n_pl031_before pct_before n_obs_after n_pl031_after pct_after, sep(0)
restore

* FI adaptation (2026-07-29, tiinasav): try the normal save first - only
* delete-and-retry if it actually fails (a genuine read-only leftover from
* FUSE). Previously this unconditionally deleted the file before every
* save, which meant "save ..., replace" always found nothing to replace and
* printed its own harmless-but-noisy "(file ... not found)" note on every
* single run, not just when the read-only workaround was actually needed.
capture quietly save "${dir_data}/${country}-SILC_pooled_all_obs_01.dta", replace
if _rc != 0 {
	shell rm "${dir_data}/${country}-SILC_pooled_all_obs_01.dta"
	quietly save "${dir_data}/${country}-SILC_pooled_all_obs_01.dta", replace
}

display "Run finished on $S_DATE at $S_TIME"
capture log close
