********************************************************************************
* PROJECT:              SimPathsFI
* DO-FILE NAME:         05_drop_hholds_slice_and_refactoring_FI.do
* DESCRIPTION:          Drops the incomplete households 04_reweight_FI.do only
* 						flagged (never removed), rescales weights to Finland's
* 						actual population, and slices the result into one
* 						per-year file under the final simulation codebook -
* 						this is the last step before the population is ready
* 						for SimPathsFI's Java pipeline.
********************************************************************************
* COUNTRY:              FI
* DATA:         	    EU-SILC panel dataset
* AUTHORS: 				Daria Popova, Tiina Sävilammi
* LAST UPDATE:         	December 2026 TS
* NOTE:					Called from 00_master_data_set_construction_FI.do - see
* 						master file for further details.
*						Use -9 for missing values
*
* INPUT:   $dir_data/${country}-SILC_pooled_all_obs_04.dta
*          (output of 04_reweight_FI.do)
*
* OUTPUT:  Data: $dir_data/${country}_pooled_ipop_pre.dta
*                (missing-value households removed, weights not yet rescaled)
*                $dir_data/${country}_pooled_ipop.dta
*                (weights rescaled to Finland's population - "our unique
*                dataset", per the original PL comment)
*                $dir_data/refactored/population_initial_${country}_YYYY.dta
*                and matching .csv, one pair per year, $first_sim_year-
*                $last_sim_year - final simulation input, under the
*                simulation codebook's variable names
*
*          Diagnostics (for 05B_finalpop_summary_FI.do):
*            $dir_data/diag_05_drop_summary.dta,
*            $dir_data/diag_05_reassignment.dta,
*            $dir_data/diag_05_zerowt_after_rescale.dta,
*            $dir_data/diag_05_pop_weights_by_year.dta,
*            $dir_data/diag_05_final_population_by_year.dta
*
* FI adaptation (2026-07-30, tiinasav): renamed from
* 05_drop_hholds_slice_and_refactoring_PL.do (this same file, previously
* sitting in this FI folder as an unrenamed PL copy - not
* input_processing/data_construction/PL's own, separate, untouched copy).
* Functional changes, each flagged inline where they occur: (1) the
* frequency-weight section hardcoded Poland's own Eurostat population
* totals (pl_pop) - replaced with Finland's own totals (Eurostat demo_pjan,
* geo=FI, supplied by tiinasav 2026-07-30), stored as fi_pop_YYYY globals
* in 00A_master_conditions_FI.do following this project's existing
* parametrisable-value convention (see cpi_YYYY/avg_wage_YYYY there), not
* hardcoded in this file - see the FREQUENCY WEIGHTS section below;
* (2) the single-child idhh-reassignment fix a few lines below is
* flagged by PL's own comment as "not a general fix" - kept as a harmless
* no-op safety net (it only fires if a household ever has zero adults) but
* now counted and surfaced in 05B, rather than trusted blindly; (3) added
* the read-only-save workaround (shell rm before every save) used
* throughout the rest of this pipeline; (4) added diagnostics throughout
* (drop counts, reassignment count, population-weight multiplier by year,
* final population size by year) for a new 05B_finalpop_summary_FI.do,
* mirroring 02B/03B/04B; (5) added a second "drop if dwt <= 0" right after
* the weight-rescaling step (FREQUENCY WEIGHTS section) - PL's original
* only ever dropped zero-weight rows BEFORE rescaling, so a small positive
* weight rounding down to exactly 0 during rescaling could silently
* reintroduce one, and did in FI's own data (year 2012, one row) - see the
* inline comment at that section for the full trace. Not yet wired into
* 00_master_data_set_construction_FI.do (that do-call is still commented
* out there, consistent with 01B-04 also still being commented out pending
* staged, manually-verified rollout).
********************************************************************************

* FI adaptation (2026-07-30, tiinasav): required-globals check, same
* pattern and reasoning as 03_create_benefit_units_FI.do's own equivalent
* check - if this script is run directly without re-running
* 00_master_data_set_construction_FI.do (or at least 00A_master_conditions_FI.do)
* in this same Stata session, an undefined global silently substitutes to
* an empty string, producing a cryptic error far from the actual cause.
* Checked explicitly here instead, so a missing global fails immediately
* with a clear message naming the culprit - added after a real run hit
* exactly this (a bare "global fi_pop_2011 is not defined" from the
* per-year check further down, with no earlier warning that 00A simply
* hadn't been (re-)run this session).
* FI adaptation (2026-09-25, tiinasav): start time of this script, for the run time
* shown in 05B_finalpop_summary_FI.do's report (computed right before that call).
global rt_start_dc05 = clock("`c(current_date)' `c(current_time)'", "DMYhms")
local missing_globals ""
// FI adaptation (2026-12-21, tiinasav): dir_do added (dc_check_rows_FI.do).
foreach g in country dir_data dir_work dir_do age_becomes_responsible ///
	first_sim_year last_sim_year {
	if "${`g'}" == "" local missing_globals "`missing_globals' `g'"
}

if `"`missing_globals'"' != "" {
	display as error "ERROR: the following required global(s) are not set:`missing_globals'"
	display as error "Run 00_master_data_set_construction_FI.do first (or at least 00A_master_conditions_FI.do, in this same Stata session) before running this file - a global added there after this session's 00A was last run will not be picked up automatically."
	exit 198
}

cap log close
// FI adaptation (2026-08-31, tiinasav): enabled at the user's request - see
// 02_create_variables_FI.do's identical fix for the full rationale.
cap mkdir "${dir_log}"
capture log using "${dir_log}/05_finalise_input_data.log", replace
if _rc != 0 {
	shell rm "${dir_log}/05_finalise_input_data.log"
	log using "${dir_log}/05_finalise_input_data.log", replace
}

use "$dir_data/${country}-SILC_pooled_all_obs_04.dta", clear

quietly count
scalar drop05_n_start = r(N)


/****************************** LIMIT SAMPLE **********************************/

* If any person in the household has missing values, drop the whole household:
* FI adaptation (2026-07-30, tiinasav): this is the "real drop" of the
* households 03/04 only ever flagged/reweighted, never removed - see
* 04B_reweight_summary_FI.do's Overview point 2 for the full three-stage
* explanation (03 flags, 04 reweights, 05 drops).
quietly count if dropHH == 1
scalar drop05_n_droppedhh_rows = r(N)
drop if dropHH == 1 /*(102,582 observations deleted in PL)*/

drop dropObs dropHH

* Drop if hh weight = 0:
quietly count if dwt == 0
scalar drop05_n_zerowt_rows = r(N)
drop if dwt == 0 // 19,271 in PL

quietly count
scalar drop05_n_after_drops = r(N)

preserve
	clear
	set obs 1
	gen long n_start           = drop05_n_start
	gen long n_dropped_hh_rows = drop05_n_droppedhh_rows
	gen long n_zero_weight_rows = drop05_n_zerowt_rows
	gen long n_after_drops     = drop05_n_after_drops
	capture quietly save "$dir_data/diag_05_drop_summary.dta", replace
	if _rc != 0 {
		shell rm "$dir_data/diag_05_drop_summary.dta"
		quietly save "$dir_data/diag_05_drop_summary.dta", replace
	}
restore

* Final check for same sex households
assert ssscp != 1
assert dgn != dgnsp if idpartner > 0

* Final check for number of adults
drop adult child  //drop old vars
gen child = dag < ${age_becomes_responsible}
gen adult = 1 - child
bys stm idhh: egen adult_count = sum(adult)
bys stm idbenefitunit: egen adult_count2 = sum(adult)

/*
There is one child that is in their mothers benefit unit but not their home for
one year. Adjust here. This is not a general fix and should be updated for
different countries.
*/

* FI adaptation (2026-07-30, tiinasav): PL's own comment above already flags
* this as a narrow, PL-specific patch, not a general fix. It is a no-op for
* any household that already has at least one adult (adult_count == 0 is
* the only condition that triggers the reassignment below), so it is safe
* to leave in place for FI - but its correctness for whatever caused THIS
* condition in FI's own data has not been checked, so the exact row count
* it actually touches is captured here and surfaced in 05B. If that count
* is nonzero, verify the affected household(s) by hand before trusting this
* fix for FI, rather than assuming PL's fix generalises.
quietly count if adult_count == 0
scalar drop05_n_reassigned = r(N)

bysort swv idbenefitunit (child): replace idhh = idhh[_n-1] if adult_count == 0
drop adult_count adult_count2 adult child
gen child = dag < ${age_becomes_responsible}
gen adult = 1 - child
bys stm idhh: egen adult_count = sum(adult)
bys stm idbenefitunit: egen adult_count2 = sum(adult)

preserve
	clear
	set obs 1
	gen long n_reassigned_rows = drop05_n_reassigned
	capture quietly save "$dir_data/diag_05_reassignment.dta", replace
	if _rc != 0 {
		shell rm "$dir_data/diag_05_reassignment.dta"
		quietly save "$dir_data/diag_05_reassignment.dta", replace
	}
restore

assert adult_count >= 1
assert adult_count2 >= 1

* Final check for orphans 
assert (idfather > 0 | idmother > 0) if ///
	(dag > 0 & dag < ${age_becomes_responsible} )

* Check for duplicates in terms of stm and idperson
cap drop duplicate 
duplicates tag stm idperson , generate(duplicate)
assert duplicate == 0 

cap drop duplicate 
duplicates tag swv idperson , generate(duplicate)
assert duplicate == 0 

sort idperson swv 

//cf _all using "$dir_data/${country}_pooled_ipop.dta"

capture quietly save "$dir_data/${country}_pooled_ipop_pre.dta", replace
if _rc != 0 {
	shell rm "$dir_data/${country}_pooled_ipop_pre.dta"
	quietly save "$dir_data/${country}_pooled_ipop_pre.dta", replace
}
// panel dataset with missing values removed

/*************************** GENERATE FREQUENCY WEIGHTS ***********************/
/*
Total population figures for Poland from 2011 to 2023:
https://ec.europa.eu/eurostat/databrowser/view/demo_pjan/default/...
	table?lang=en&category=demo.demo_pop
*/
* FI adaptation (2026-07-30, tiinasav): Finland's own population totals,
* replacing Poland's hardcoded pl_pop values above. Sourced from Eurostat
* demo_pjan (freq=A, unit=NR, age=TOTAL, sex=T, geo=FI, population on 1
* January) - the same series PL's own figures came from - supplied by
* tiinasav since this session's own network access could not reach
* ec.europa.eu/stat.fi to fetch/verify it directly. Following this
* project's existing convention for parametrisable, year-indexed values
* (see cpi_YYYY/avg_wage_YYYY in 00A_master_conditions_FI.do), the actual
* figures live as fi_pop_YYYY globals there, not hardcoded here - this
* section only reads them. When adapting for a new country or extending
* the simulated year range, add fi_pop_YYYY globals there through
* last_sim_year rather than editing this file.
local fi_pop_verified 1
if `fi_pop_verified' == 0 {
	display as error "ERROR: Finland's population totals (fi_pop_YYYY globals) are unfilled placeholders."
	display as error "Fill in Finland's population on 1 January for $first_sim_year-$last_sim_year"
	display as error "as fi_pop_YYYY globals in 00A_master_conditions_FI.do, from Eurostat demo_pjan"
	display as error "(geo=FI, sex=T, age=TOTAL) or Tilastokeskus's vaerak table, then set local"
	display as error "fi_pop_verified to 1 above this message to proceed."
	exit 198
}

* FI adaptation (2026-07-30, tiinasav): checks each year's global with the
* same "${...}" == "" emptiness test used everywhere else in this codebase
* (e.g. the missing_globals check just above), not "confirm global" - a
* real run showed "confirm global" reporting a global as undefined even
* though "display "${fi_pop_2011}"" printed its value correctly right
* after in the same session, so it is not a reliable existence check here.
* FI adaptation (2026-07-30, tiinasav): starts at first_sim_year - 1, not
* first_sim_year - the panel at this point still includes that
* "estimation sample" year (02_create_variables_FI.do's own KEEP RELEVANT
* WAVES section keeps it deliberately), and a real 05B run showed its own
* Table 3 with a blank ("fi_pop_2010 not defined") population/multiplier
* for exactly that year. last_sim_year is still the correct upper bound -
* the simulation itself never runs past it, so no fi_pop_YYYY beyond it
* is needed.
* FI adaptation (2026-12-21, tiinasav): the loop now runs over the interview
* years (stm) that are in the data, not over first_sim_year - 1 ...
* last_sim_year as described above. The data reaches last_data_year (2024),
* and the 2024 rows got no fi_pop, so their dwt was missing. Every weighted
* regression then left 2024 out without saying so, while the unweighted
* ones used it (08, and through 08 also 10 and the labour supply wage). All
* years in the data now get a weight. Which years each regression uses is
* set in one place instead: program re_estimation_years in 00A, survey years
* first_sim_year - 1 to last_sim_year. The initial populations sliced below
* stay first_sim_year-last_sim_year.
quietly count if missing(stm)
if r(N) > 0 {
	display as error "ERROR: " r(N) " rows have no interview year (stm), so they cannot get a population weight."
	exit 459
}
quietly levelsof stm, local(fi_pop_years)
display as text "Population weights for the interview years in the data: `fi_pop_years'"
cap gen fi_pop = .
foreach yr of local fi_pop_years {
	if "${fi_pop_`yr'}" == "" {
		display as error "ERROR: global fi_pop_`yr' is not defined in 00A_master_conditions_FI.do."
		exit 198
	}
	replace fi_pop = ${fi_pop_`yr'} if stm == `yr'
}

cap drop surv_pop
//bys stm: gen surv_pop = _N //gen survey hhs population for each calendar year
bys stm: egen surv_pop = total(dwt_adjusted)
bys stm: sum surv_pop

cap drop multiplier
gen multiplier = fi_pop / surv_pop

cap gen dwtfq = round(dwt * multiplier)  // rounding causes some difference
//cap drop dwt_sampling
//rename dwt dwt_sampling
replace dwt = dwtfq
bys stm: sum dwt*

* FI adaptation (2026-07-30, tiinasav): the year-loop's final
* "assert dwt > 0 & dwt < ." intermittently failed with "1 contradiction"
* (year 2012, idperson 32015147210001, dwt==0) - traced by instrumenting
* every remaining assert in that block, which showed the idperson checks
* moments earlier had all passed cleanly every time; a genuine idperson
* duplicate can only ever fail in groups of 2+ rows via bysort, never as a
* single flagged row, so "1 contradiction" was never actually consistent
* with that check. The real cause: "drop if dwt == 0" in the LIMIT SAMPLE
* section above only ever ran on the PRE-rescale weight - rounding a small
* positive weight against this year's multiplier just above can legitimately
* produce exactly 0 (this row's original dwt was small enough that
* round(dwt*multiplier) rounded down to 0), silently reintroducing a
* zero-weight row after the point meant to remove them. This is a latent
* gap inherited unmodified from PL's own
* 05_drop_hholds_slice_and_refactoring_PL.do (identical drop-then-rescale
* order, same missing re-check, same later "assert dwt > 0 & dwt < ." -
* PL's own file was not edited, per CLAUDE.md convention; documented here
* and in CHANGES_TO_CODE.md instead). Re-applying the same drop here, now
* that the true final weight is known, keeps this section's own stated
* policy ("no zero-weight people in the sample") consistent regardless of
* whether rounding is what produced the zero.
quietly count if dwt <= 0
scalar drop05_n_zerowt_after_rescale = r(N)
drop if dwt <= 0

preserve
	clear
	set obs 1
	gen long n_zerowt_after_rescale = drop05_n_zerowt_after_rescale
	capture quietly save "$dir_data/diag_05_zerowt_after_rescale.dta", replace
	if _rc != 0 {
		shell rm "$dir_data/diag_05_zerowt_after_rescale.dta"
		quietly save "$dir_data/diag_05_zerowt_after_rescale.dta", replace
	}
restore

* FI adaptation (2026-07-30, tiinasav): captures fi_pop/surv_pop/multiplier
* by year for 05B_finalpop_summary_FI.do - previously only ever visible as
* console output from the "bys stm: sum" lines above, never persisted.
preserve
	collapse (firstnm) fi_pop surv_pop multiplier, by(stm)
	rename stm swv
	capture quietly save "$dir_data/diag_05_pop_weights_by_year.dta", replace
	if _rc != 0 {
		shell rm "$dir_data/diag_05_pop_weights_by_year.dta"
		quietly save "$dir_data/diag_05_pop_weights_by_year.dta", replace
	}
restore

preserve
collapse (sum) dwt, by(stm)
restore

* FI adaptation (2026-12-21, tiinasav): every row must now have a weight. A
* row with a missing dwt drops out of every weighted regression without
* notice, which is how the 2024 rows were left out until now.
quietly count if missing(dwt)
if r(N) > 0 {
	display as error "ERROR: " r(N) " rows have no weight (dwt) after the rescale, by interview year:"
	tab stm if missing(dwt), missing
	exit 459
}

* FI adaptation (2026-12-21, tiinasav): no empty rows, one row per person
* and wave (dc_check_rows_FI.do).
do "$dir_do/dc_check_rows_FI.do" "05: before saving the pooled data" bu

sort idperson swv

//cf _all using "$dir_data/${country}_pooled_ipop.dta"

capture quietly save "$dir_data/${country}_pooled_ipop.dta", replace
if _rc != 0 {
	shell rm "$dir_data/${country}_pooled_ipop.dta"
	quietly save "$dir_data/${country}_pooled_ipop.dta", replace
}
// our unique data set :)


/*********************** SLICE UP DATA INTO CROSS SECTIONS *******************/
* FI adaptation (2026-07-30, tiinasav): ensures the output subfolder exists
* on a fresh checkout - the saves below fail otherwise, since Stata's
* "save" does not create missing directories.
cap mkdir "$dir_data/refactored"

* FI adaptation (2026-07-30, tiinasav): accumulates final population size
* (persons, households) across all years for 05B_finalpop_summary_FI.do -
* this is the number the simulation actually starts from, downstream of
* every drop/reweight/rescale step in 03-05 (compare against 04B's Table 6,
* which is the pre-05-drop "before" snapshot of the same population).
* FI adaptation (2026-07-30, tiinasav): originally used "postfile"/"post"/
* "postclose" (Stata's own idiom for exactly this - accumulate one row per
* loop iteration, write the dataset once at the end). Abandoned after a
* real run showed THREE separate, genuinely different failure points from
* that one mechanism on this FUSE mount: the initial "postfile ..., replace"
* call itself failing, its shell-rm+retry still leaving "postclose" failing
* later with "file ... not found" (r(601)), and - even after wrapping
* postclose in its own retry too - the file still never actually appearing
* on disk (05B's Table 4 kept reporting "File not found" after an
* otherwise fully successful run). "postfile" evidently keeps an internal
* buffer/handle open across the ENTIRE year loop that this environment
* cannot reliably flush to disk at postclose, no matter how the close
* itself is retried - unlike a plain "save", which opens and writes the
* file in one shot each time it is called. Replaced with the exact same
* accumulate-into-locals-then-save-once pattern already used (and already
* proven reliable across many runs) for every OTHER diagnostic in this
* file: build up per-year values in three space-separated locals during
* the loop, then construct and save the dataset ONCE after the loop ends,
* using the standard capture/shell-rm/retry save pattern - no postfile
* handle spanning the loop at all.
local diag05_years    ""
local diag05_npersons ""
local diag05_nhh      ""

forvalues yy = $first_sim_year/$last_sim_year {

	* Load pooled data with missing values removed
	use "$dir_data/${country}_pooled_ipop.dta", clear

	rename *, l

	* Limit year
	global year = `yy'
	keep if stm == $year

	* Check for duplicates
	* FI adaptation (2026-07-30, tiinasav): PL's original asserted
	* "duplicate == 0" using the tag generated BEFORE "duplicates drop"
	* runs, which is stale by the time of the assert - a first attempt at
	* fixing this by re-tagging after the drop still failed on a real FI
	* run ("1 contradiction in 24,275 observations"), so re-tagging alone
	* was not enough to explain what's happening here. Replaced with
	* "isid", Stata's own built-in idiom for "does this variable uniquely
	* identify the observations right now" - it recomputes fresh from the
	* CURRENT dataset with no dependency on any previously generated
	* variable, so there is no staleness question left to get wrong. If
	* this still fails, it means "duplicates drop idperson, force" itself
	* is not leaving idperson unique - a genuinely different problem
	* worth its own investigation with the real data, not a rewording of
	* this check.
	* FI adaptation (2026-07-30, tiinasav): explicit, labelled test prints
	* added at the user's request - Stata's own "duplicates" console output
	* is too terse to tell which of several near-identical calls in this
	* block a given number belongs to. Each step below is now unambiguous:
	* row count, then an INDEPENDENT duplicate check via plain
	* bysort/count (not relying on any "duplicates"-command-generated
	* variable, so it cannot be stale or mis-keyed), both before and after
	* each drop.
	display as text ">>> BLOCK 1 (idhh+idperson tag, idperson drop) - year `yy'"
	quietly count
	display as text ">>> [1a] rows before any check: " r(N)

	duplicates report idhh idperson
	cap drop duplicate
	duplicates tag idhh idperson , generate(duplicate)
	quietly count if duplicate > 0
	display as text ">>> [1b] rows flagged duplicate on (idhh,idperson) by 'duplicates tag': " r(N)

	quietly bysort idperson: gen byte _dup_check_1 = (_N > 1)
	quietly count if _dup_check_1 == 1
	display as text ">>> [1c] rows with a duplicated idperson BEFORE the drop (independent bysort check): " r(N)
	drop _dup_check_1

	duplicates drop idperson, force
	quietly count
	display as text ">>> [1d] rows remaining AFTER 'duplicates drop idperson': " r(N)

	quietly bysort idperson: gen byte _dup_check_2 = (_N > 1)
	quietly count if _dup_check_2 == 1
	display as text ">>> [1e] rows with a duplicated idperson AFTER the drop (independent bysort check - should be 0): " r(N)
	drop _dup_check_2

	quietly count if missing(idperson)
	display as text ">>> [1f] rows with idperson MISSING right before isid (block 1): " r(N)

	* FI adaptation (2026-07-30, tiinasav): "isid idperson" itself failed
	* ("1 contradiction") even on data where [1e]/[1f]-equivalent counts
	* both independently confirmed 0 duplicates and 0 missing right before
	* the call - so isid's own internal check is disagreeing with two
	* separately-verified, transparent counts on the exact same data.
	* Replaced with the same two checks spelled out directly (no "isid"
	* involved at all), so there is nothing left that could disagree with
	* what was just measured above.
	assert !missing(idperson)

	* FI adaptation (2026-07-30, tiinasav): a plain bysort/count(_N>1)
	* re-run on unchanged data ([2d] then [2e]'s own equivalent check
	* moments later) gave 0 both times, yet the direct assert on that same
	* computed flag still failed with "1 contradiction" further down -
	* i.e. the identical bysort/count computation gave a DIFFERENT answer
	* the second time it ran on the same data. That is the signature of a
	* genuine IEEE-754 NaN bit pattern in idperson (not Stata's own "."
	* missing code, which sorts/compares predictably) - NaN is defined to
	* never equal itself, so sort-based grouping (bysort, duplicates) can
	* place it inconsistently from one call to the next. "x != x" is true
	* only for a real NaN and does not depend on sorting at all, so it
	* catches this reliably where the bysort-based checks above did not.
	quietly count if idperson != idperson
	display as text ">>> [1g] rows where idperson != idperson (NaN check, block 1): " r(N)
	if r(N) > 0 {
		list idhh idperson stm swv dag dgn if idperson != idperson
	}

	quietly bysort idperson: gen byte _isid_check_1 = (_N > 1)
	assert _isid_check_1 == 0
	drop _isid_check_1

	display as text ">>> BLOCK 2 (idperson tag+drop) - year `yy'"
	quietly count
	display as text ">>> [2a] rows before any check: " r(N)

	duplicates report idperson
	cap drop duplicate
	duplicates tag idperson , generate(duplicate)
	quietly count if duplicate > 0
	display as text ">>> [2b] rows flagged duplicate on idperson by 'duplicates tag': " r(N)

	duplicates drop idperson, force
	quietly count
	display as text ">>> [2c] rows remaining AFTER 'duplicates drop idperson': " r(N)

	quietly bysort idperson: gen byte _dup_check_3 = (_N > 1)
	quietly count if _dup_check_3 == 1
	display as text ">>> [2d] rows with a duplicated idperson AFTER the drop (independent bysort check - should be 0): " r(N)
	drop _dup_check_3

	quietly count if missing(idperson)
	display as text ">>> [2e] rows with idperson MISSING right before isid (block 2): " r(N)

	* FI adaptation (2026-07-30, tiinasav): [1f]/[2e] confirmed 0 duplicates
	* AND 0 missing right before this exact spot on a real run, yet
	* "isid idperson" still failed here with "1 contradiction in 24,275
	* observations" - i.e. isid disagreed with two independently-verified
	* counts of the same data. Replaced with the same two checks spelled
	* out directly (no "isid" involved), matching the block 1 fix above.
	assert !missing(idperson)

	* FI adaptation (2026-07-30, tiinasav): see the matching [1g] comment
	* in block 1 above for the full reasoning - "x != x" is true only for
	* a genuine IEEE-754 NaN and, unlike bysort/duplicates, does not
	* depend on sort order, so it catches a NaN reliably even where the
	* bysort-based checks above gave an inconsistent answer from one call
	* to the next on the same data.
	quietly count if idperson != idperson
	display as text ">>> [2f] rows where idperson != idperson (NaN check, block 2): " r(N)
	if r(N) > 0 {
		list idhh idperson stm swv dag dgn if idperson != idperson
	}

	quietly bysort idperson: gen byte _isid_check_2 = (_N > 1)
	assert _isid_check_2 == 0
	drop _isid_check_2
	display as text ">>> [2g] idperson uniqueness check PASSED - year `yy'"

	* FI adaptation (2026-07-30, tiinasav): a genuine idperson duplicate
	* detected via bysort/(_N>1) can never produce a SINGLE flagged row -
	* duplicates always come in groups of 2 or more, so both/all copies
	* would show _N>1 together. The repeatedly-observed "1 contradiction in
	* 24,275 observations" is therefore structurally inconsistent with the
	* idperson check above (which [1a]-[2g]'s diagnostics all independently
	* confirmed clean) and must belong to one of the asserts below instead -
	* none of which were previously labelled, so the failure was silently
	* running past the idperson check and being misattributed to it. Each
	* remaining assert below now gets its own count+list diagnostic first,
	* so whichever one actually fails is identified immediately rather than
	* inferred from log position.

	* Check for same sex households
	quietly count if ssscp == 1
	display as text ">>> [3a] rows with ssscp==1 (flagged same-sex couple) - year `yy': " r(N)
	if r(N) > 0 {
		list idhh idperson idpartner dgn dgnsp ssscp if ssscp == 1
	}
	assert ssscp != 1
	display as text ">>> [3b] same-sex-couple-flag check PASSED - year `yy'"

	quietly count if dgn == dgnsp & idpartner > 0
	display as text ">>> [3c] rows with dgn==dgnsp & idpartner>0 - year `yy': " r(N)
	if r(N) > 0 {
		list idhh idperson idpartner dgn dgnsp if dgn == dgnsp & idpartner > 0
	}
    assert dgn != dgnsp if idpartner > 0
	display as text ">>> [3d] partner-gender-mismatch check PASSED - year `yy'"

    * Check for number of adults
    drop adult child adult_count adult_count2 //drop old vars
    gen child = dag < ${age_becomes_responsible}
    gen adult = 1 - child
    bys stm idhh: egen adult_count = sum(adult)
    bys stm idbenefitunit: egen adult_count2 = sum(adult)

	quietly count if adult_count < 1
	display as text ">>> [4a] rows in a household (idhh) with zero adults - year `yy': " r(N)
	if r(N) > 0 {
		list idhh idperson dag child adult adult_count if adult_count < 1
	}
    assert adult_count >= 1
	display as text ">>> [4b] household adult-count check PASSED - year `yy'"

	quietly count if adult_count2 < 1
	display as text ">>> [4c] rows in a benefit unit (idbenefitunit) with zero adults - year `yy': " r(N)
	if r(N) > 0 {
		list idhh idbenefitunit idperson dag child adult adult_count2 if adult_count2 < 1
	}
    assert adult_count2 >= 1
	display as text ">>> [4d] benefit-unit adult-count check PASSED - year `yy'"

	* Check for orphans
	quietly count if (idfather <= 0 & idmother <= 0) & ///
		(dag > 0 & dag < ${age_becomes_responsible})
	display as text ">>> [5a] orphaned children (no father AND no mother linked) - year `yy': " r(N)
	if r(N) > 0 {
		list idhh idperson dag idfather idmother if ///
			(idfather <= 0 & idmother <= 0) & (dag > 0 & dag < ${age_becomes_responsible})
	}
    assert  (idfather > 0 | idmother > 0) if ///
		(dag > 0 & dag < ${age_becomes_responsible})
	display as text ">>> [5b] orphan check PASSED - year `yy'"

	* Check weight is not zero and non-missing
	quietly count if !(dwt > 0 & dwt < .)
	display as text ">>> [6a] rows with zero/missing dwt weight - year `yy': " r(N)
	if r(N) > 0 {
		list idhh idperson dwt if !(dwt > 0 & dwt < .)
	}
	assert dwt > 0 & dwt < .
	display as text ">>> [6b] weight check PASSED - year `yy'"
	//sum of weights
	cap gen one = 1
	sum one [w = dwt]

	* FI adaptation (2026-07-30, tiinasav): captures this year's final N
	* persons/households for 05B_finalpop_summary_FI.do, right after every
	* check/dedup above but before the variable list is cut down to the
	* simulation codebook - row counts are unaffected by that renaming, so
	* the exact point doesn't matter, only that it's after all the drops.
	quietly count
	local drop05_n_persons_yr = r(N)
	quietly bysort idhh: gen byte drop05_tag_hh = (_n == 1)
	quietly count if drop05_tag_hh == 1
	local drop05_n_hh_yr = r(N)
	drop drop05_tag_hh
	local diag05_years    "`diag05_years' `yy'"
	local diag05_npersons "`diag05_npersons' `drop05_n_persons_yr'"
	local diag05_nhh      "`diag05_nhh' `drop05_n_hh_yr'"

	* Limit saved variables
	keep idhh idbenefitunit idperson idpartner idmother idfather swv dgn dag ///
	dnc02 dnc ded deh_c3 deh_c4 sedex dlltsd dhe ydses_c5 yplgrs_dv ///
	ypnbihs_dv yptciihs_dv dcpyy dcpagdf ynbcpdf_dv der dehm_c4 dehf_c4 stm ///
	dhh_owned lhw drgn1 dct les_c4 adultchildflag dwt obs_earnings_hourly ///
	l1_obs_earnings_hourly ypncp ypnoab ydisp l1_les_c4 liwwh 
	
	order idhh idbenefitunit idperson idpartner idmother idfather swv dgn ///
	dag dnc02 dnc ded deh_c3 deh_c4 sedex dlltsd dhe ydses_c5 yplgrs_dv ///
	ypnbihs_dv yptciihs_dv dcpyy dcpagdf ynbcpdf_dv der dehm_c4 dehf_c4 stm ///
	dhh_owned lhw drgn1 dct les_c4 adultchildflag dwt obs_earnings_hourly ///
	l1_obs_earnings_hourly ypncp ypnoab ydisp l1_les_c4 liwwh 
	
	recode idhh idbenefitunit idperson idpartner idmother idfather swv dgn ///
	dag dnc02 dnc ded deh_c3 deh_c4 sedex dlltsd dhe ydses_c5 ///
	yplgrs_dv ypnbihs_dv yptciihs_dv dcpyy dcpagdf ynbcpdf_dv der ///
	dehm_c4 dehf_c4 stm dhh_owned lhw drgn1 dct les_c4 adultchildflag dwt ///
	obs_earnings_hourly l1_obs_earnings_hourly ypncp ypnoab ydisp l1_les_c4 ///
	liwwh (missing = -9)
	
	* Rename Variables following new Codebook
	
	* Identifiers
	rename idhh idHh
	rename idbenefitunit idBu
	rename idperson idPers
	rename idpartner idPartner
	rename idmother idMother
	rename idfather idFather

	* Time 
	rename stm statInterviewYear
	rename swv statCollectionWave

	* Location 
	rename drgn1 demRgn
	rename dct demCountry
	
	* Weights 
	rename dwt wgtCrossMainSurvey
	
	* Demographics 
	rename dgn demMaleFlag
	rename dag demAge
	//rename dcpst demPartnerStatus
	rename dnc02 demNChild0to2
	rename dnc demNChild
	//rename ssscp demPartnerSameSexFlag
	//rename dcpen demEnterPartnerFlag
	rename dcpyy demPartnerNYear
	//rename dcpex demExitPartnerFlag
	rename dcpagdf demAgePartnerDiff
	//rename sedag demAgeEduRangeFlag
	//rename sprfm demFertFlag
	//rename dchpd demNChild0
	//rename dagsp demAgePartner
	rename adultchildflag demAdultChildFlag
	//rename dhhtp_c4 demCompHhC4	
	//rename dhhtp_c8 demCompHhC8
	//rename multiplier demPopSurveyShare
	//rename dot demEthnC4
	//rename dot01 demEthnC6

	* Education 
	rename deh_c3 eduHighestC3
	rename deh_c4 eduHighestC4	
	//rename dehsp_c3 eduHighestPartnerC3
	//rename dehsp_c4 eduHighestPartnerC4
	rename ded eduSpellFlag
	rename sedex eduExitSampleFlag
	rename der eduReturnFlag	
	rename dehm_c4 eduHighestMotherC4
	rename dehf_c4 eduHighestFatherC4
	
	* Labour market 
	//rename les_c3 labStatusC3	
	rename les_c4 labC4
	rename l1_les_c4 labC4L1
	//rename lessp_c3 labStatusPartnerC3
	//rename lessp_c4 labStatusPartnerC4
	//rename lesdf_c4 labStatusPartnerAndOwnC4	
	rename lhw labHrsWorkWeek
	//rename l1_lhw labHrsWorkWeekL1	
	
	* Income, labour, wealth 
	rename obs_earnings_hourly labWageHrly
	rename l1_obs_earnings_hourly labWageHrlyL1

	//rename liquid_wealth wealthLiq
	//rename tot_pen wealthPensValue
	//rename nvmhome wealthPrptyValue

	//rename total_wealth wealthTotValue   
	//rename mortgage_debt wealthMortgageDebtValue  
	//rename housing_wealth wealthPrptyValue 
	//rename total_pensions wealthPensValue 
	
	rename ydses_c5 yHhQuintilesMonthC5	
	rename ynbcpdf_dv yPersAndPartnerGrossDiffMonth
	rename dhh_owned wealthPrptyFlag
	
	//rename econ_benefits yBenReceivedFlag
	//rename econ_benefits_nonuc yBenNonUCReceivedFlag
	//rename econ_benefits_uc yBenUCReceivedFlag

	rename ypncp yCapitalPersMonth
	rename ypnoab yPensPersGrossMonth
	rename yplgrs_dv yEmpPersGrossMonth
	rename ypnbihs_dv yNonBenPersGrossMonth
	rename yptciihs_dv yMiscPersGrossMonth
	rename ydisp yPersDispMonth               

	//rename unemp labUnempFlag
	rename liwwh labEmpNyear

	* Health & wellbeing 
	rename dlltsd healthDsblLongtermFlag
	rename dhe healthSelfRated
	//rename dhesp healthPartnerSelfRated	
	//rename dhm healthWbScore0to36
	//rename dhm_ghq healthPsyDstrss0to12
	//rename dhe_mcs healthMentalMcs
	//rename dhe_pcs healthPhysicalPcs
	//rename dhe_mcssp healthMentalPartnerMcs
	//rename dhe_pcssp healthPhysicalPartnerPcs
	//rename dls demLifeSatScore0to10
	//rename financial_distress yFinDstrssFlag	
	
	gsort idHh idBu idPers

	capture quietly save "$dir_data/refactored/population_initial_${country}_${year}.dta", replace
	if _rc != 0 {
		shell rm "$dir_data/refactored/population_initial_${country}_${year}.dta"
		quietly save "$dir_data/refactored/population_initial_${country}_${year}.dta", replace
	}

	recode demMaleFlag (-9 = 0)

	* FI adaptation (2026-07-30, tiinasav): switched to the same "try the
	* normal save/export first, only shell rm + retry if that actually
	* fails" pattern used for every .dta save in this pipeline (see the
	* .dta save right above this) - the previous version unconditionally
	* deleted the file before every export whenever it already existed,
	* which meant "export ..., replace" always found nothing to replace
	* and printed its own harmless-but-noisy "(file ... not found)" note
	* on every single run, not just when the read-only workaround was
	* actually needed. See CLAUDE.md's "Read-Only-Save Workaround"
	* convention for the general rule this follows.
	capture quietly export delimited using ///
		"$dir_data/refactored/population_initial_${country}_${year}.csv", ///
		nolabel replace
	if _rc != 0 {
		shell rm "$dir_data/refactored/population_initial_${country}_${year}.csv"
		quietly export delimited using ///
			"$dir_data/refactored/population_initial_${country}_${year}.csv", ///
			nolabel replace
	}

}

* FI adaptation (2026-07-30, tiinasav): builds and saves
* diag_05_final_population_by_year.dta ONCE here, from the
* diag05_years/diag05_npersons/diag05_nhh locals accumulated during the
* loop above - see the comment where those locals are declared (SLICE UP
* DATA INTO CROSS SECTIONS section) for why "postfile"/"post"/"postclose"
* was abandoned in favour of this. word() pulls the i'th space-separated
* value out of each accumulator local; the three locals are guaranteed to
* have the same word count since all three are appended to exactly once,
* together, on every loop iteration.
local diag05_n_years : word count `diag05_years'
preserve
	clear
	quietly set obs `diag05_n_years'
	gen int year = .
	gen long n_persons = .
	gen long n_households = .
	forvalues i = 1/`diag05_n_years' {
		quietly replace year          = `: word `i' of `diag05_years''  in `i'
		quietly replace n_persons     = `: word `i' of `diag05_npersons'' in `i'
		quietly replace n_households  = `: word `i' of `diag05_nhh''     in `i'
	}
	capture quietly save "$dir_data/diag_05_final_population_by_year.dta", replace
	if _rc != 0 {
		shell rm "$dir_data/diag_05_final_population_by_year.dta"
		quietly save "$dir_data/diag_05_final_population_by_year.dta", replace
	}
restore

/***************************** CLEAN UP AND EXIT ******************************/

#delimit ;
local files_to_drop 
	//was_wealthdata.dta
	;
#delimit cr // cr stands for carriage return
/*
foreach file of local files_to_drop {
	erase "$dir_data/`file'"
}
*/


/************************* RUN 05B FINALPOP SUMMARY ****************************/
* FI adaptation (2026-07-30, tiinasav): same pattern as 02/03/04 calling
* their own "B" summary do-files at their own end - now that
* diag_05_drop_summary.dta/diag_05_reassignment.dta/
* diag_05_pop_weights_by_year.dta/diag_05_final_population_by_year.dta
* above exist, run 05B_finalpop_summary_FI.do automatically so
* finalpop_summary_FI.html is always regenerated immediately after a 05
* run. Note that a real run of this script will have already stopped at
* the fi_pop_verified check above unless that section has been filled in
* with real, sourced population figures - this call is unreachable until
* then, by design.
* FI adaptation (2026-09-25, tiinasav): run time of this script so far, shown
* in 05B_finalpop_summary_FI.do's report.
global rt_secs_dc05 ""
if "${rt_start_dc05}" != "" global rt_secs_dc05 = round((clock("`c(current_date)' `c(current_time)'", "DMYhms") - ${rt_start_dc05}) / 1000)
do "$dir_do/05B_finalpop_summary_FI.do"

/**************************** REFRESH INDEX.HTML *******************************/
* FI adaptation (2026-07-30, tiinasav): same reasoning as
* 03/04's own equivalent call - index.html is only ever regenerated by
* whichever of index_FI.do's callers ran most recently, so call it again
* here too, after 05B has just produced its own report.
do "$dir_do/index_FI.do"

* FI adaptation (2026-09-04, tiinasav): log close moved here, after the 05B
* and index_FI.do calls above - see 02_create_variables_FI.do's own matching
* note for why (a crash inside 05B/index_FI.do was invisible in the log,
* since logging had already stopped before either of them ran).
cap log close

