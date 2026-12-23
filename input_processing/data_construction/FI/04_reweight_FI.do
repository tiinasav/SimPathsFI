********************************************************************************
* PROJECT:              SimPathsFI
* DO-FILE NAME:         04_reweight_FI.do
* DESCRIPTION:          Weight adjustment to account for using households
* 						without missing values (dropped in
* 						03_create_benefit_units_FI.do), then slices the
* 						pooled panel into one starting-population file per
* 						simulation year.
********************************************************************************
* COUNTRY:              FI
* DATA:         	    EU-SILC panel dataset
* AUTHORS: 				Daria Popova, Tiina Sävilammi
* LAST UPDATE:          September 2026 TS
* NOTE:					Called from 00_master_data_set_construction_FI.do -
* 						see master file for further details.
*						Use -9 for missing values.
* 						Adjusts weights using the inverse probability of not
* 						having missing data at the household level (a probit
* 						model of household completeness on education/age/
* 						gender/marital-status/household-size/region/year),
* 						enforces that a few variables agree across all
* 						members of the same benefit unit, then slices the
* 						result into $first_sim_year-$last_sim_year yearly
* 						population_initial_fs_${country}_YYYY.dta files.
*
* 						INPUT:  ${country}-SILC_pooled_all_obs_03.dta
* 						        (output of 03_create_benefit_units_FI.do)
*
* 						OUTPUT:
* 						  Data: $dir_data/${country}-SILC_pooled_all_obs_04.dta
* 						        (dwt reweighted; dwt_sampling keeps the
* 						        original pre-adjustment weight)
* 						        $dir_data/population_initial_fs_${country}_YYYY.dta
* 						        one file per year, $first_sim_year-$last_sim_year
*
* 						  Diagnostics (for 04B_reweight_summary_FI.do):
* 						    $dir_data/diag_rw_weights_by_year.dta,
* 						    $dir_data/diag_rw_probit_fit.dta,
* 						    $dir_data/diag_rw_weight_multiplier.dta,
* 						    $dir_data/diag_rw_weight_multiplier_hist.dta,
* 						    $dir_data/diag_rw_large_multiplier_hh.dta,
* 						    $dir_data/diag_rw_data_integrity.dta,
* 						    $dir_data/diag_rw_bu_consistency.dta,
* 						    $dir_data/diag_rw_population_by_year.dta
*
* 						FI adaptation (2026-07-29, tiinasav): copied from PL's
* 						identical original
* 						(input_processing/data_construction/PL/04_reweight_PL.do,
* 						renamed here to match this pipeline's _FI naming
* 						convention). Two functional fixes for FI use, both
* 						flagged inline where they occur: (1) the
* 						"i.deh_c3*i.dagcat" interaction terms were manually
* 						multiplied by dgn via a hardcoded list of variable
* 						names with two categories commented out (presumably
* 						empty cells in PL's own data) - replaced with a
* 						dynamic "ds" lookup so whichever interaction terms
* 						actually exist for a given country/sample all get
* 						included, instead of silently missing some or
* 						erroring on others; (2) the probit's region term
* 						hardcoded PL's own region code (10) as the omitted
* 						base category ("ib10.drgn1") - Finland's own region
* 						coding has no reason to share that same code, so this
* 						is now a plain "i.drgn1" (Stata picks its own valid
* 						default base category regardless of the country's
* 						coding scheme). Also added the read-only-save
* 						workaround (shell rm before every save) used
* 						throughout the rest of this pipeline - 04 had none of
* 						it before, since it was never adapted at all. Not yet
* 						wired into 00_master_data_set_construction_FI.do
* 						(that do-call is still commented out there,
* 						consistent with 01B/02/03 also still being commented
* 						out pending staged, manually-verified rollout).
********************************************************************************

* FI adaptation (2026-09-25, tiinasav): start time of this script, for the run time
* shown in 04B_reweight_summary_FI.do's report (computed right before that call).
global rt_start_dc04 = clock("`c(current_date)' `c(current_time)'", "DMYhms")
cap log close
// FI adaptation (2026-08-31, tiinasav): enabled at the user's request - see
// 02_create_variables_FI.do's identical fix for the full rationale.
cap mkdir "$dir_log"
capture log using "$dir_log/04_reweight_and_slice.log", replace
if _rc != 0 {
	shell rm "$dir_log/04_reweight_and_slice.log"
	log using "$dir_log/04_reweight_and_slice.log", replace
}

use "$dir_data/${country}-SILC_pooled_all_obs_03.dta", clear

* 1. Adjust weights by estimating a probit model for inclusion in the 
* restricted sample of households without missing values.
assert stm == swv //swv = year 
sort stm idhh

* 1.1. Define a dummy variable classifying households as complete or not
cap gen complete_hh = (dropHH != 1)

* 1.2. Define independent variables for probit
sum dgn dag drgn1
cap gen drop_indicator = .
replace drop_indicator = 1 if dgn < 0 | dag < 0 | drgn1 < 0

by stm idhh: egen max_drop_indicator = max(drop_indicator)
drop if max_drop_indicator == 1

recode deh_c3 dcpst stm (-9 = .)
sum deh_c3 dcpst

tab deh_c3, gen(educ) //Generate education level dummies
egen dagcat = cut(dag), at(0,20,30,40,50,60,70,80,120)
tab dagcat, gen(dagcat) //Generate age group dummies
tab dcpst, gen(dcpstcat) //Marital status categories

cap drop hh_size
bys stm idhh: gen hh_size = _N
sum hh_size

* Generate dummies for education and age categories & interact them with gender
* (1 = male)
* FI adaptation (2026-07-29, tiinasav): PL's original hardcoded exactly
* which _IdehXdag_* terms to multiply by dgn (with 2 of them commented out,
* presumably because those particular education x age cells were empty in
* PL's own data, so "xi" never created them). That fixed list has no reason
* to match which cells are empty (or not) in FI's data - looked up
* dynamically instead via "ds", so whichever interaction terms "xi" actually
* created for this run's data all get included, and none are assumed to
* exist that don't.
xi i.deh_c3*i.dagcat
ds _IdehXdag_2_* _IdehXdag_3_*
foreach var of varlist `r(varlist)' {

		replace `var' = `var'*dgn

}
 
* 1.3. Create hh level dataset
collapse (firstnm) drgn1 (max) _IdehXdag* dcpstcat* complete_hh (mean) ///
	hh_size dwt, by(stm idhh)

duplicates report idhh stm

* FI adaptation (2026-07-30, tiinasav): captures whether the collapse above
* actually produced one row per (stm, idhh) as intended - "collapse ...,
* by(stm idhh)" guarantees this by construction, so a nonzero count here
* would mean something upstream is wrong (e.g. idhh not unique within a
* year for some other reason), not that this specific line can fail on its
* own. Uses "duplicates tag" (not "duplicates report"'s own r() results,
* which aren't a documented scripting interface) so the count is exact and
* unambiguous. Surfaced in 04B's new data-integrity table at the user's
* request, after auditing this script's console output for diagnostics
* that weren't visible anywhere in the HTML summary yet.
quietly duplicates tag idhh stm, gen(rw_hh_year_dup)
scalar rw_n_hh_year_rows = _N
quietly count if rw_hh_year_dup > 0
scalar rw_n_duplicate_hh_year = r(N)
drop rw_hh_year_dup

replace complete_hh = 1 if complete_hh >= 0.5 & complete_hh < 1
replace complete_hh = 0 if complete_hh < 0.5 & complete_hh > 0  
bys stm: sum drgn1 _IdehXdag* dcpstcat* hh_size dwt
bys stm: fre complete_hh

recode hh_size (1=1) (2=2) (3=3) (4=4) (5/max=5), gen(hhsize_cat)
recode hh_size (1=1) (2=2) (3=3) (4/max=4) , gen(hhsize_cat2)
fre hhsize_cat*


* 1.4. Household-level probit
/* 
Model probabiltiy of being a complete household conditional on presence of
people of certain education age gender combination, marital status and region.
*/
* FI adaptation (2026-07-29, tiinasav): "ib10.drgn1" forced PL's own region
* code 10 as the omitted base category - Finland's region coding has no
* reason to share that code. Plain "i.drgn1" lets Stata pick its own valid
* default base category regardless of the country's own region-code scheme.
probit complete_hh _Ideh* dcpstcat* i.hhsize_cat2 i.drgn1 i.stm , ///
	vce(robust) /*iterate(20)*/

* FI adaptation (2026-07-29, tiinasav): captures basic probit fit stats for
* 04B_reweight_summary_FI.do's new Table 1 - previously never surfaced
* anywhere (only ever visible in the Stata console if someone happened to
* scroll back to this specific point in a run's output).
scalar rw_n_obs      = e(N)
scalar rw_pseudo_r2  = e(r2_p)
scalar rw_ll         = e(ll)
quietly count if complete_hh == 1
scalar rw_n_complete = r(N)
quietly count if complete_hh == 0
scalar rw_n_incomplete = r(N)

preserve
	clear
	set obs 1
	gen long n_obs           = rw_n_obs
	gen long n_complete_hh   = rw_n_complete
	gen long n_incomplete_hh = rw_n_incomplete
	gen double pseudo_r2     = rw_pseudo_r2
	gen double log_likelihood = rw_ll
	capture quietly save "$dir_data/diag_rw_probit_fit.dta", replace
	if _rc != 0 {
		shell rm "$dir_data/diag_rw_probit_fit.dta"
		quietly save "$dir_data/diag_rw_probit_fit.dta", replace
	}
restore

* Predict probability of being a complete household
predict pr_comphh

sum pr_comphh if complete_hh == 0
sum pr_comphh if complete_hh == 1

* FI adaptation (2026-07-30, tiinasav): captures the two "sum" lines above
* as scalars, for 04B's new data-integrity table. Pseudo R2 (Table 1) says
* how well the probit fits overall, but not whether it actually tells
* complete and incomplete households apart - if the predicted probability
* looked similar for both groups, the model would have no real
* discriminating power even with a respectable pseudo R2. A clearly lower
* mean/median predicted probability for the incomplete group than the
* complete group is the sign that the model is picking up a real signal.
quietly summarize pr_comphh if complete_hh == 0, detail
scalar rw_pr_incomplete_mean = r(mean)
scalar rw_pr_incomplete_p50  = r(p50)
quietly summarize pr_comphh if complete_hh == 1, detail
scalar rw_pr_complete_mean = r(mean)
scalar rw_pr_complete_p50  = r(p50)

gen inv_pr_comphh = 1/pr_comphh
sum inv_pr_comphh

/*
Need to only adjust the weights for complete households included in the 
sample, so drop the rest 
*/
keep if complete_hh == 1

* FI adaptation (2026-07-29, tiinasav): captures the distribution of the
* predicted completeness probability and the resulting weight multiplier
* (1/probability) for 04B_reweight_summary_FI.do's new Table 2, added at
* the user's request after asking how to judge whether the reweighting
* model's fit (Table 1's pseudo R2) is actually good enough to trust -
* pseudo R2 alone doesn't reveal whether any household ends up with an
* extreme, destabilising weight multiplier from a near-zero predicted
* probability, which matters more for inverse-probability weighting than
* the pseudo R2 itself. Computed here, right after keeping only complete
* households (the ones that actually receive the adjusted weight).
quietly summarize pr_comphh, detail
scalar rw_prob_min = r(min)
scalar rw_prob_p50 = r(p50)
scalar rw_prob_max = r(max)

quietly summarize inv_pr_comphh, detail
scalar rw_mult_min = r(min)
scalar rw_mult_p50 = r(p50)
scalar rw_mult_p95 = r(p95)
scalar rw_mult_max = r(max)

quietly count
scalar rw_n_mult_base = r(N)
quietly count if inv_pr_comphh > 5
scalar rw_n_mult_gt5 = r(N)
quietly count if inv_pr_comphh > 10
scalar rw_n_mult_gt10 = r(N)
quietly count if inv_pr_comphh > 20
scalar rw_n_mult_gt20 = r(N)

preserve
	clear
	set obs 1
	gen double prob_min      = rw_prob_min
	gen double prob_p50      = rw_prob_p50
	gen double prob_max      = rw_prob_max
	gen double mult_min      = rw_mult_min
	gen double mult_p50      = rw_mult_p50
	gen double mult_p95      = rw_mult_p95
	gen double mult_max      = rw_mult_max
	gen long   n_complete_hh = rw_n_mult_base
	gen long   n_mult_gt5    = rw_n_mult_gt5
	gen long   n_mult_gt10   = rw_n_mult_gt10
	gen long   n_mult_gt20   = rw_n_mult_gt20
	capture quietly save "$dir_data/diag_rw_weight_multiplier.dta", replace
	if _rc != 0 {
		shell rm "$dir_data/diag_rw_weight_multiplier.dta"
		quietly save "$dir_data/diag_rw_weight_multiplier.dta", replace
	}
restore

* FI adaptation (2026-07-29, tiinasav): binned distribution of the weight
* multiplier for a histogram under 04B's Table 2, added at the user's
* request. inv_pr_comphh is always >= 1 (it's 1/a probability), so bins
* start there; a full 8-row scaffold is merged in so every bin appears
* even with zero households in it (needed for a stable-looking chart).
preserve
	gen byte mult_bin = .
	replace mult_bin = 1 if inv_pr_comphh <  1.5
	replace mult_bin = 2 if inv_pr_comphh >= 1.5 & inv_pr_comphh < 2
	replace mult_bin = 3 if inv_pr_comphh >= 2   & inv_pr_comphh < 3
	replace mult_bin = 4 if inv_pr_comphh >= 3   & inv_pr_comphh < 5
	replace mult_bin = 5 if inv_pr_comphh >= 5   & inv_pr_comphh < 10
	replace mult_bin = 6 if inv_pr_comphh >= 10  & inv_pr_comphh < 20
	replace mult_bin = 7 if inv_pr_comphh >= 20  & inv_pr_comphh < 50
	replace mult_bin = 8 if inv_pr_comphh >= 50

	gen byte one = 1
	collapse (sum) n_hh = one, by(mult_bin)
	tempfile mult_bin_counts
	save `mult_bin_counts'

	clear
	set obs 8
	gen byte mult_bin = _n
	merge 1:1 mult_bin using `mult_bin_counts', nogen
	replace n_hh = 0 if missing(n_hh)

	gen str12 bin_label = ""
	replace bin_label = "1.0-1.5x" if mult_bin == 1
	replace bin_label = "1.5-2x"   if mult_bin == 2
	replace bin_label = "2-3x"     if mult_bin == 3
	replace bin_label = "3-5x"     if mult_bin == 4
	replace bin_label = "5-10x"    if mult_bin == 5
	replace bin_label = "10-20x"   if mult_bin == 6
	replace bin_label = "20-50x"   if mult_bin == 7
	replace bin_label = "50x+"     if mult_bin == 8

	sort mult_bin
	capture quietly save "$dir_data/diag_rw_weight_multiplier_hist.dta", replace
	if _rc != 0 {
		shell rm "$dir_data/diag_rw_weight_multiplier_hist.dta"
		quietly save "$dir_data/diag_rw_weight_multiplier_hist.dta", replace
	}
restore

* FI adaptation (2026-07-30, tiinasav): lists the individual households behind
* the ">5x" tail of the histogram above, for 04B's new drill-down table, added
* at the user's request after asking which variable combinations produce the
* large multipliers. Deliberately excludes dcpstcat (marital status): those
* dummies were collapsed from person-level with (max), so a household with
* members of different marital statuses can have more than one dcpstcat flag
* == 1 at once, which would render as a misleading single-label decode here.
* year/region/household-size category are all genuinely household-level and
* unambiguous. Sorted by multiplier descending so the most extreme cases are
* listed first; capped at the 200 largest to keep the file (and the 04B table)
* a manageable size even if a future run has a much longer tail.
preserve
	keep if inv_pr_comphh > 5
	keep stm idhh drgn1 hhsize_cat2 pr_comphh inv_pr_comphh
	gsort -inv_pr_comphh
	quietly count
	if r(N) > 200 {
		display "Note: `=r(N)' households have multiplier > 5x; keeping the 200 largest for diag_rw_large_multiplier_hh.dta."
		keep in 1/200
	}
	capture quietly save "$dir_data/diag_rw_large_multiplier_hh.dta", replace
	if _rc != 0 {
		shell rm "$dir_data/diag_rw_large_multiplier_hh.dta"
		quietly save "$dir_data/diag_rw_large_multiplier_hh.dta", replace
	}
restore

*2. Multiply ind weights by the inverse of the predicted prob of inclusion
gen dwt_adjusted = dwt*inv_pr_comphh

replace dwt_adjusted = dwt if missing(dwt_adjusted) 

sum dwt*

keep stm idhh dwt_adjusted

count

* FI adaptation (2026-07-29, tiinasav): added the read-only-save workaround
* (shell rm before every save) used throughout the rest of this pipeline -
* 04 had none of it before, since it was never adapted at all. Tries the
* normal save first and only falls back to shell rm + retry if that
* actually fails (a genuine read-only leftover), so this doesn't print a
* "not found" note on every normal run - see CHANGES_TO_CODE.md for the
* full story on why this pattern looks the way it does.
capture quietly save "$dir_data/temp_adjusted_dwt", replace
if _rc != 0 {
	shell rm "$dir_data/temp_adjusted_dwt.dta"
	quietly save "$dir_data/temp_adjusted_dwt", replace
}

*3. Weight adjustment to account for using household without missing values
use "$dir_data/${country}-SILC_pooled_all_obs_03.dta", clear

count

cap drop _merge

merge m:1 stm idhh using "$dir_data/temp_adjusted_dwt.dta", ///
	keepusing (dwt_adjusted)
fre _merge
* Master-only rows (_merge==1) are members of incomplete households (dropped
* from the probit sample above, so never matched) - they keep their original
* dwt via the "missing(dwt_adjusted)" fallback below. Using-only rows
* (_merge==2) can't occur here since temp_adjusted_dwt.dta's own stm/idhh
* keys are a subset of this dataset's.

* FI adaptation (2026-07-30, tiinasav): captures the _merge breakdown as
* scalars, for 04B's new data-integrity table - if _merge==2 rows ever
* did occur (contradicting the comment above), the "keep if _merge==1|3"
* line right after this would silently drop them with nothing else in
* this script's output flagging it. This, plus the duplicates check after
* the household-level collapse and the probit-discrimination check after
* "predict pr_comphh" above, are the three checks in this script that
* verify an assumption rather than just describing a distribution -
* added together after auditing this script's full console output for
* diagnostics not yet surfaced anywhere in 04B.
quietly count if _merge == 1
scalar rw_merge_master_only = r(N)
quietly count if _merge == 2
scalar rw_merge_using_only = r(N)
quietly count if _merge == 3
scalar rw_merge_matched = r(N)

preserve
	clear
	set obs 1
	gen long n_hh_year_rows      = rw_n_hh_year_rows
	gen long n_duplicate_hh_year = rw_n_duplicate_hh_year
	gen long merge_master_only   = rw_merge_master_only
	gen long merge_using_only    = rw_merge_using_only
	gen long merge_matched       = rw_merge_matched
	gen double pr_incomplete_mean = rw_pr_incomplete_mean
	gen double pr_incomplete_p50  = rw_pr_incomplete_p50
	gen double pr_complete_mean   = rw_pr_complete_mean
	gen double pr_complete_p50    = rw_pr_complete_p50
	capture quietly save "$dir_data/diag_rw_data_integrity.dta", replace
	if _rc != 0 {
		shell rm "$dir_data/diag_rw_data_integrity.dta"
		quietly save "$dir_data/diag_rw_data_integrity.dta", replace
	}
restore

keep if _merge == 1 | _merge == 3

gen dwt_sampling = dwt //keep original weights before any adjustment 

replace dwt = dwt_adjusted if (!missing(dwt_adjusted)) 
	//keep weights adjusted for probability of being complete hhs 

	drop _merge

sum dwt dwt_adjusted dwt_sampling
/*	
Cannot have missing values in continuous variables - recode to 0 for now: 
(But note this treatment of missings is generally valid - e.g. people without 
a partner don't have years in partnership etc.)

recode dcpyy dcpagdf ynbcpdf_dv dnc02 dnc ypnbihs_dv yptciihs_dv ypncp ///
	ypnoab yplgrs_dv stm swv /*dhe dhesp*/ (-9 . = 0)
*/
 
* Ensure consistency of benefit unit data
* FI adaptation (2026-07-29, tiinasav): PL's own comment here ("not fully
* sorted so can result in slightly different dataset each time") flagged a
* real reproducibility gap - sorting only by idbenefitunit and -dag leaves
* ties (two members of the same age) in whatever arbitrary order Stata's
* sort happens to produce that run, so which member's dwt/drgn1/etc. gets
* copied to the rest of the benefit unit below could vary run to run. Added
* idperson as a deterministic final tie-breaker (same convention used
* elsewhere in this pipeline, e.g. 03_create_benefit_units_FI.do's own
* benefit-unit-head selection).
gsort stm idbenefitunit -dag idperson

* FI adaptation (2026-07-29, tiinasav): captures, for 04B_reweight_summary_FI.do's
* new Table 3, how many observations get overwritten by each variable's own
* consistency-enforcement step below - previously invisible, no diagnostic
* existed for this at all.
local bu_vars "dwt drgn1 dhhtp_c4 ydses_c5 dnc02 dnc"
local n_bu_vars = 6
quietly count
local n_bu_total = r(N)

tokenize `bu_vars'
forvalues i = 1/`n_bu_vars' {
	local vv "``i''"
	bys stm idbenefitunit: gen byte changed_`vv' = (`vv' != `vv'[1])
	quietly count if changed_`vv' == 1
	local n_changed_`i' = r(N)
}

preserve
	clear
	set obs `n_bu_vars'
	gen str20 var_name = ""
	gen long n_changed = .
	gen long n_total = `n_bu_total'
	forvalues i = 1/`n_bu_vars' {
		local vv "``i''"
		replace var_name  = "`vv'" in `i'
		replace n_changed = `n_changed_`i'' in `i'
	}
	capture quietly save "$dir_data/diag_rw_bu_consistency.dta", replace
	if _rc != 0 {
		shell rm "$dir_data/diag_rw_bu_consistency.dta"
		quietly save "$dir_data/diag_rw_bu_consistency.dta", replace
	}
restore

drop changed_*

foreach vv of varlist dwt drgn1 dhhtp_c4 ydses_c5 dnc02 dnc {

	bys stm idbenefitunit /*(`vv')*/: replace `vv' = `vv'[1] if (`vv'!=`vv'[1])

}

/******************* SAVE DIAGNOSTICS FOR 04B_reweight_summary_FI.do *******************/
* FI adaptation (2026-07-29, tiinasav): weight distribution by year, for
* 04B's new Table 2 - previously only ever visible via the single pooled
* "sum dwt dwt_adjusted dwt_sampling" a little further up, never broken
* down by year or persisted.
preserve
	collapse (mean) mean_dwt_sampling=dwt_sampling mean_dwt_adjusted=dwt_adjusted ///
		mean_dwt_final=dwt (count) n_persons=dwt, by(stm)
	rename stm swv
	capture quietly save "$dir_data/diag_rw_weights_by_year.dta", replace
	if _rc != 0 {
		shell rm "$dir_data/diag_rw_weights_by_year.dta"
		quietly save "$dir_data/diag_rw_weights_by_year.dta", replace
	}
restore


/*********************************** SAVE *************************************/
sort idperson swv

//cf _all using "$dir_data/${country}-SILC_pooled_all_obs_04.dta"

capture quietly save "$dir_data/${country}-SILC_pooled_all_obs_04.dta", replace
if _rc != 0 {
	shell rm "$dir_data/${country}-SILC_pooled_all_obs_04.dta"
	quietly save "$dir_data/${country}-SILC_pooled_all_obs_04.dta", replace
}



* FI adaptation (2026-07-29, tiinasav): population size by year (persons and
* distinct households, after dropping zero-weight observations - the same
* filter the slicing loop below applies), for 04B's new Table 4 - the
* final, headline "how big is each year's starting population" figure,
* previously never persisted anywhere. Computed once here in a single pass,
* rather than re-deriving it inside the loop below.
preserve
	drop if dwt == 0
	bysort stm idhh: gen byte tag_hh = (_n == 1)
	collapse (count) n_persons=dwt (sum) n_households=tag_hh, by(stm)
	rename stm swv
	capture quietly save "$dir_data/diag_rw_population_by_year.dta", replace
	if _rc != 0 {
		shell rm "$dir_data/diag_rw_population_by_year.dta"
		quietly save "$dir_data/diag_rw_population_by_year.dta", replace
	}
restore

* Slice the original pooled dataset into years
* FI adaptation (2026-07-29, tiinasav): added the read-only-save workaround
* to this loop's own save - previously had none, see this file's own
* header note.
forvalues yy = $first_sim_year/$last_sim_year {

	use "$dir_data/${country}-SILC_pooled_all_obs_04.dta", clear

	* FI adaptation (2026-07-29, tiinasav): 05_drop_hholds_slice_and_refactoring_FI.do
	* does its own, separate "drop if dwt == 0" on its own final ipop
	* dataset - this looks redundant but isn't: this script's
	* population_initial_fs_*.dta files still include the incomplete
	* (dropHH==1) households 05 will go on to drop, and are used by
	* 06_check_yearly_data_FI.do as a "before" snapshot to compare against
	* 05's fully processed output - each script needs its own copy of this
	* filter to produce a self-consistent, comparable artifact. Don't
	* remove either copy without checking 06's comparison logic first.
	drop if dwt == 0

	* limit year
	keep if stm == `yy'

	capture quietly save "$dir_data/population_initial_fs_${country}_`yy'.dta", replace
	if _rc != 0 {
		shell rm "$dir_data/population_initial_fs_${country}_`yy'.dta"
		quietly save "$dir_data/population_initial_fs_${country}_`yy'.dta", replace
	}

}

/***************************** CLEAN UP AND EXIT ******************************/

#delimit ;
local files_to_drop 
	temp_adjusted_dwt.dta
	;
#delimit cr // cr stands for carriage return

foreach file of local files_to_drop {

	* FI adaptation (2026-07-29, tiinasav): same read-only workaround as
	* every save in this file - Stata's own "erase" fails with "file ... is
	* read-only; cannot be modified or erased" on a leftover read-only file,
	* same as "save ..., replace" does.
	capture erase "$dir_data/`file'"
	if _rc != 0 shell rm "$dir_data/`file'"

}


/************************* RUN 04B REWEIGHT SUMMARY ****************************/
* FI adaptation (2026-07-29, tiinasav): same pattern as 02/03 calling their
* own "B" summary do-files at their own end - now that
* diag_rw_weights_by_year.dta/diag_rw_probit_fit.dta/diag_rw_bu_consistency.dta/
* diag_rw_population_by_year.dta above exist, run
* 04B_reweight_summary_FI.do automatically so reweight_summary_FI.html is
* always regenerated immediately after a 04 run. 04B remains fully runnable
* on its own at any time during development too (see its own docstring,
* Option B) - this is simply the "run it automatically once 04 is done"
* path (Option A).
* FI adaptation (2026-09-25, tiinasav): run time of this script so far, shown
* in 04B_reweight_summary_FI.do's report.
global rt_secs_dc04 ""
if "${rt_start_dc04}" != "" global rt_secs_dc04 = round((clock("`c(current_date)' `c(current_time)'", "DMYhms") - ${rt_start_dc04}) / 1000)
do "$dir_do/04B_reweight_summary_FI.do"

/**************************** REFRESH INDEX.HTML *******************************/
* FI adaptation (2026-07-29, tiinasav): same reasoning as
* 03_create_benefit_units_FI.do's own equivalent call - index.html is only
* ever regenerated by whichever of index_FI.do's callers ran most recently,
* so call it again here too, after 04B has just produced its own report.
do "$dir_do/index_FI.do"

* FI adaptation (2026-09-04, tiinasav): log close moved here, after the 04B
* and index_FI.do calls above - see 02_create_variables_FI.do's own matching
* note for why (a crash inside 04B/index_FI.do was invisible in the log,
* since logging had already stopped before either of them ran).
cap log close
