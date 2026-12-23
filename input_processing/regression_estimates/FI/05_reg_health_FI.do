/*******************************************************************************
* PROJECT:  		SimPaths EU
* SECTION:			Health
* OBJECT: 			Health status and Disability
* AUTHORS:			Daria Popova, Justin van de Ven, Ashley Burdett
*					Aleksandra Kolndrekaj, Tiina Sävilammi
* LAST UPDATE:		December 2026 TS
* COUNTRY: 			Finland
********************************************************************************
* NOTES:
* 		FI adaptation (2026-08-01, tiinasav): ported from
* 		input_processing/regression_estimates/PL/05_reg_health_PL.do. Two
* 		functional changes were made relative to the PL original:
* 		 1) $dir_input_data now resolves to data_construction/FI's own
* 		    $dir_reg_data, since that pipeline's own
* 		    05_drop_hholds_slice_and_refactoring_FI.do already produces this
* 		    exact "${country}_pooled_ipop.dta" file (see
* 		    00_master_regression_estimates_FI.do's RESOLVED note).
* 		 2) Replaced PL's manual `tab drgn1, gen(PL)` + rename chain (which
* 		    assumed PL's own region category scheme/order) with the raw
* 		    factor variable `i.drgn1`, since FI's drgn1 (built in
* 		    data_construction/FI/02_create_variables_FI.do) has only 3
* 		    categories. This mirrors the fix already applied in
* 		    data_construction/FI/04_reweight_FI.do ("ib10.drgn1" -> "i.drgn1").
* 		All other categorical tab/rename blocks (deh_c3, deh_c4, les_c3,
* 		l_les_c3, les_c4, ydses_c5, l_ydses_c5, dhe, l_dhe, dhesp, dehsp_c3,
* 		lesdf_c4, dhhtp_c4, l_dhhtp_c4) are generic EU-SILC-harmonized
* 		SimPaths-derived categoricals with a fixed category count/order by
* 		construction and are ported verbatim. ${h1_if_condition} and
* 		${h2_if_condition} are already defined for FI (with FI-appropriate
* 		age thresholds) in 00A_master_conditions_FI.do and are used unchanged.
* 		No statistical model specifications (spline knots, controls,
* 		functional forms, year-dummy ranges) were altered - this is a
* 		structural port, not a re-estimation.
*******************************************************************************/

clear all
set more off
set mem 200m
set type double
set maxvar 30000

* Set off log
cap log close
* FI adaptation (2026-08-02, tiinasav): "log using ..., replace" hit the same
* FUSE read-only-save problem as save/export delimited/postfile (see
* CLAUDE.md's Read-Only-Save Workaround) - applying the same capture+
* shell rm+retry shape (that convention only explicitly listed
* save/export delimited/postfile, log using wasn't covered yet).
capture log using "$dir_reg_log/reg_health.log", replace
if _rc != 0 {
    shell rm "$dir_reg_log/reg_health.log"
    log using "$dir_reg_log/reg_health.log", replace
}

* FI adaptation (2026-09-25, tiinasav): run-time measurement, at the user's
* request, shown in 05B_reg_health_summary_FI.do's report. Timer 51 = whole
* script, 52 = H1 gologit2 only, 53 = H2 probit only. The elapsed seconds
* are handed to 05B through the globals health_runtime_total/_h1/_h2 (set
* right before 05B is called at the end of this file); they are cleared
* here so a failed run never leaves a previous run's numbers behind.
timer clear 51
timer clear 52
timer clear 53
global health_runtime_total ""
global health_runtime_h1 ""
global health_runtime_h2 ""
timer on 51

* FI adaptation (2026-08-02, tiinasav): accumulates one row per model spec
* into an in-memory frame, for 11B_regression_summary_FI.do's HTML report -
* lets the user confirm each model's own N/fit-stats/sample if-condition/
* regressor list after a real run, without opening every reg_*_FI.xlsx by
* hand. Uses a frame rather than postfile/post/postclose - this pipeline
* already found postfile unreliable on this FUSE mount (see
* CHANGES_TO_CODE.md, "Abandon postfile/post/postclose..."); a frame is
* pure in-memory state until the ordinary capture+shell rm+retry save at
* the very end of this file, so it carries no similar risk.
cap frame drop diagreg
frame create diagreg
frame diagreg {
    gen str16 process = ""
    gen double n = .
    gen str32 fit_stat_name = ""
    gen double fit_stat_value = .
    gen double chi2 = .
    gen double loglik = .
    gen strL if_condition = ""
    gen strL spec_cmdline = ""
    * FI adaptation (2026-08-03, tiinasav): two extra columns for
    * 05B_reg_health_summary_FI.do's own summary report - persist the VCV
    * eigenvalue stability-check results that H1's own stability-check block
    * below already computes and displays (max eigenvalue, min/max ratio),
    * so the report can show them without re-running anything. H2 is a plain
    * probit with no analogous stability check in this file, so its own row
    * leaves these missing. No new computation.
    gen double stability_max_eig = .
    gen double stability_min_ratio = .
    * FI adaptation (2026-08-03, tiinasav): three extra columns persisting
    * H1's own pre-existing Mata correlation diagnostic (highest |correlation|
    * between any two trimmed coefficients, and its position pair) - that
    * diagnostic already computes best_r/best_i/best_j via printf below; this
    * just carries the already-computed values into the report. H2 has no
    * analogous diagnostic in this file, so its own row leaves these missing.
    gen double corr_best_abs = .
    gen double corr_pos_i = .
    gen double corr_pos_j = .
    * FI adaptation (2026-08-03, tiinasav): two more columns, at the user's
    * request, so 05B_reg_health_summary_FI.do can show at a glance whether
    * each model actually ran to a clean pass or is mid-failure - and, for
    * H1 specifically, whether it ran in health_debug_mode (a 30% random
    * subsample with a looser iterate(50), NOT the real production
    * estimate - see this file's own health_debug_mode block below) rather
    * than the full sample with iterate(200). check_status starts blank and
    * is set to "PASS" or a specific "FAIL: ..." reason at each model's own
    * stability-check block; debug_mode is 1/0 for H1 (mirrors
    * ${health_debug_mode} at the time H1 was estimated) and left missing
    * for H2, which has no such toggle in this file.
    gen str48 check_status = ""
    gen byte debug_mode = .
    * FI adaptation (2026-08-07, tiinasav): persist the actual subsample
    * fraction H1 was estimated at (health_debug_sample_frac's value at
    * that time), at the user's request, so 05B_reg_health_summary_FI.do
    * can report it directly instead of hardcoding "30%" in its own text -
    * two places that could otherwise silently drift apart. Missing for H2,
    * same as debug_mode above (H2 has no such toggle in this file).
    gen double debug_sample_frac = .
}


/********************************* SET EXCEL FILE *****************************/

* Info sheet
putexcel set "$dir_reg_out/reg_health", sheet("Info") replace
putexcel A1 = "Description:", bold
putexcel B1 = "Model parameters governing projection self-reported health status"

putexcel A2 = "Authors:", bold
putexcel B2 = "Ashley Burdett, Aleksandra Kolndrekaj"
putexcel A3 = "Last edit:", bold
putexcel B3 = "12 Jan 2016 AB"

putexcel A5 = "Process:", bold
putexcel B5 = "Description:", bold
putexcel A6 = "H1"
putexcel B6 = "Generalized ordered logit regression estimates of self reported health status - individuals age 16+"
putexcel B7 = "Covariates that satisfy the parallel lines assumption have one estimate for all categories of the dependent variable and are present once in the table"
putexcel B8 = "Covariates that do not satisfy the parallel lines assumption have an estimate for each estimated category of the dependent variable. These covariates have the dependent variable category appended to their name."
putexcel A11 = "H2"
putexcel B11 = "Probit regression estimates of the probability of being long-term sick or disabled - people aged 16+, non-students and non-retirees."
putexcel A12 = "H1_raw"
putexcel B12 = "Raw generalized ordered logit regression estimates of self reported health status. Useful for the 'Gologit predictor' file."

putexcel A15 = "Notes:", bold
* FI adaptation (2026-08-01, tiinasav): PL's region note described PL's own
* 4-category drgn1 scheme with an omitted category. FI's drgn1 categories
* (see data_construction/FI/02_create_variables_FI.do's REGION section) use
* i.drgn1 directly (Stata picks its own base category) - see point (2) in
* the file-header note above.
* FI adaptation (2026-09-04, tiinasav): drgn1 restored to 4 NUTS2012 groups,
* numbered to match EUROMOD's own donor-file region variable - was 3.
putexcel B15 = "Regions: drgn1 = 1 Lansi-Suomi (FI19), 2 Helsinki-Uusimaa (FI1B), 3 Etela-Suomi (FI18/FI1C), 4 Pohjois- ja Ita-Suomi (FI13/FI1A/FI1D) (i.drgn1 used directly; Stata selects the base category)."

putexcel set "$dir_reg_out/reg_health", sheet("Gof") modify
putexcel A1 = "Goodness of fit", bold


/********************************* PREPARE DATA *******************************/

* Load data
* FI adaptation (2026-08-01, tiinasav): dir_input_data resolves to
* data_construction/FI's own $dir_reg_data - see 00_master_regression_estimates_FI.do's
* RESOLVED note.
use "$dir_input_data/${country}_pooled_ipop", clear
// FI adaptation (2026-12-21, tiinasav): estimation years only, survey years
// first_sim_year - 1 to last_sim_year (00A, program re_estimation_years).
re_estimation_years

* Ensure missing is missing
recode dhe deh_c3 les_c3 les_c4 ydses_c5 dhhtp_c4 drgn1 stm  (0= .) (-9=.)
// FI adaptation (2026-12-21, tiinasav): dhesp, dehsp_c3 and lesdf_c4 added. 02 sets them to -9 for
// persons without a partner, so the "tab ..., gen()" dummies below got a
// first dummy for -9 and every name was shifted by one (Dhesp_Poor was
// really "no partner"). The dummies are not used in H1 or H2, so the
// estimates do not change.
recode dgn dag dagsq deh_c4 dhesp dehsp_c3 lesdf_c4 (-9=.)
replace dlltsd=. if dlltsd==-9
* Set data
xtset idperson swv
sort idperson swv

* Drop children
drop if dag < 16

* Adjust variables
* Time variables
* Centre age aroudn 2000
replace stm = stm - 2000

* Year dummies
* FI adaptation (2026-08-04, tiinasav): dynamized at the user's request -
* generates one dummy per year in ${first_sim_year}-${last_sim_year}
* (currently 2011-2023, set in 00A_master_conditions_FI.do) instead of 13
* hardcoded gen statements, so extending the panel (e.g. a new EU-SILC
* wave) only requires updating last_sim_year in one place, not this block
* in every regression script. Which of these generated dummies this
* model's own estimation command actually includes as a regressor is
* unchanged below - that per-model selection is a deliberate
* specification choice, not something this loop decides.
local fsy = ${first_sim_year}
local lsy = ${last_sim_year}
forvalues yr = `fsy'/`lsy' {
    local yy = `yr' - 2000
    gen y`yr' = (stm == `yy')
}


* Generate lags
gen l_ydses_c5 = ydses_c5[_n-1] if idperson == idperson[_n-1] & ///
	swv == swv[_n-1] + 1

gen l_dhe = dhe[_n-1] if idperson == idperson[_n-1] & ///
	swv == swv[_n-1] + 1

gen l_les_c3 = les_c3[_n-1] if idperson == idperson[_n-1] & ///
	swv == swv[_n-1] + 1

gen l_dhhtp_c4 = dhhtp_c4[_n-1] if idperson == idperson[_n-1] & ///
	swv == swv[_n-1] + 1


* Labeling and formating variables
label def jbf 1 "Employed" 2 "Student" 3 "Not Employed"
label def edd 1 "Degree"	2 "High school" ///
					3 "Other/No Qualification"
label def hht 1 "Couples with No Children" 2 "Couples with Children" ///
				3 "Single with No Children" 4 "Single with Children"
label def gdr 1  "Male" 0 "Female"
label def yn	1 "Yes" 0 "No"
label def dhe 1 "Poor" 2"Fair" 3"Good" 4"VeryGood" 5"Excellent", modify

label val dgn gdr
label val drgn1 rgna
label val dhhtp_c4 hht
label val les_c3 jbf
label val deh_c3 edd
label val ded yn
label var dhe dhe

label var dgn "Gender"
label var dag "Age"
label var dagsq "Age Squared"
label var drgn1 "Region"
label var dhhtp_c4 "Household Type: 4 Category"
label var stm "Year"
label var les_c3 "Employment Status: 3 Category"
label var dhe "Self-rated Health"
label var deh_c3 "Educational Attainment: 3 Category"
label var ydses_c5 "Annual Household Income Quintile"
label var dlltsd "Long-term Sick or Disabled"

* Alter names and create dummies for automatic labelling
gen Dgn = dgn

gen Dag = dag

gen  Dag_sq = dagsq

* FI adaptation (2026-08-01, tiinasav): PL's original built region dummies via
* `tab drgn1, gen(PL)` followed by a rename chain that assumed PL's own
* 4-category drgn1 scheme and category order. FI's drgn1 (built in
* data_construction/FI/02_create_variables_FI.do) has its own 4 categories
* (1 = Lansi-Suomi, 2 = Helsinki-Uusimaa, 3 = Etela-Suomi, 4 = Pohjois- ja
* Ita-Suomi), so that manual tab/rename chain does not carry over. Instead
* we use the raw factor variable directly and let Stata pick its own base
* category - the same fix already applied in
* data_construction/FI/04_reweight_FI.do ("ib10.drgn1" -> "i.drgn1").
* FI adaptation (2026-09-04, tiinasav): drgn1 restored to 4 NUTS2012 groups,
* numbered to match EUROMOD's own donor-file region variable - was 3
* (FI1B+FI1C merged) at the time the note above was first written.
global regions "i.drgn1"

tab deh_c3, gen(Deh_c3_)
rename Deh_c3_1 Deh_c3_High
rename Deh_c3_2 Deh_c3_Medium
rename Deh_c3_3 Deh_c3_Low

tab deh_c4, gen(Deh_c4_)
rename Deh_c4_1 Deh_c4_Na
rename Deh_c4_2 Deh_c4_High
rename Deh_c4_3 Deh_c4_Medium
rename Deh_c4_4 Deh_c4_Low

tab les_c3, gen(Les_c3_)
rename Les_c3_1 Les_c3_Employed
rename Les_c3_2 Les_c3_Student
rename Les_c3_3 Les_c3_NotEmployed

tab l_les_c3, gen(L_Les_c3_)
rename L_Les_c3_1 Les_c3_Employed_L1
rename L_Les_c3_2 Les_c3_Student_L1
rename L_Les_c3_3 Les_c3_NotEmployed_L1

tab les_c4, gen(Les_c4_)
rename Les_c4_1 Les_c4_Employed
rename Les_c4_2 Les_c4_Student
rename Les_c4_3 Les_c4_NotEmployed
rename Les_c4_4 Les_c4_Retired

tab ydses_c5, gen(Ydses_c5_Q)

tab l_ydses_c5, gen(L_Ydses_c5_Q)

tab dhe, gen(Dhe_)
rename Dhe_1 Dhe_Poor
rename Dhe_2 Dhe_Fair
rename Dhe_3 Dhe_Good
rename Dhe_4 Dhe_VeryGood
rename Dhe_5 Dhe_Excellent

tab l_dhe, gen(L_Dhe_c5_)
rename L_Dhe_c5_1 Dhe_Poor_L1
rename L_Dhe_c5_2 Dhe_Fair_L1
rename L_Dhe_c5_3 Dhe_Good_L1
rename L_Dhe_c5_4 Dhe_VeryGood_L1
rename L_Dhe_c5_5 Dhe_Excellent_L1

* ============================================================================
* FI-SPECIFIC, POSSIBLY STILL-CHANGING FIX FOR A CONVERGENCE PROBLEM
* ============================================================================
* FI adaptation (2026-08-03, tiinasav): H1 only (H2 does not use Dhe_Good_L1/
* Dhe_VeryGood_L1 by name - it computes its own lag via li.Dhe_Good/
* li.Dhe_VeryGood off the current-wave dummies, unaffected by this). Merges
* the two lagged health dummies whose coefficients turned out to be
* near-perfectly collinear (corr 0.997) in H1 - see this file's own header
* note near "RESOLVED (2026-08-03)". Dhe_Good_L1 and Dhe_VeryGood_L1 are
* mutually exclusive (both derived from the same categorical l_dhe), so
* their sum is itself a valid 0/1 dummy - "was in Good or Very Good health
* one year ago" - replacing both in H1's covariate list rather than
* arbitrarily dropping one (which would force that category's effect to
* equal the Poor baseline) or forcing them to share a coefficient via pl()
* (tried first; did not resolve the collinearity - see CHANGES_TO_CODE.md).
*
* This is a one-off, hardcoded fix for a collinearity found in FI's own
* real data - NOT a generalized/parametrized mechanism. It was deliberately
* NOT moved to a global (unlike $h1_pl_list above) or turned into a generic
* "merge these categories" parameter, after discussion with the user
* (2026-08-03): the right level of generality was unclear (is this really
* an FI-only quirk of self-rated-health category reporting, or would a
* future country need the same fix for a different variable pair?), so
* building a general-purpose mechanism now would be speculative. If another
* country adaptation hits the same class of problem, revisit this decision
* then, informed by a second real example - see chat history 2026-08-03 for
* the fuller discussion of the alternatives considered.
gen Dhe_GoodPlus_L1 = Dhe_Good_L1 + Dhe_VeryGood_L1
label var Dhe_GoodPlus_L1 "Lagged Health: Good or Very Good (merged, H1 only)"


tab dhesp, gen(Dhesp_)
rename Dhesp_1 Dhesp_Poor
rename Dhesp_2 Dhesp_Fair
rename Dhesp_3 Dhesp_Good
rename Dhesp_4 Dhesp_VeryGood
rename Dhesp_5 Dhesp_Excellent

tab dehsp_c3, gen(Dehsp_c3_)
rename Dehsp_c3_1 Dehsp_c3_High
rename Dehsp_c3_2 Dehsp_c3_Medium
rename Dehsp_c3_3 Dehsp_c3_Low

tab lesdf_c4, gen(Lesdf_c4_)
rename Lesdf_c4_1 Lesdf_c4_BothEmployed
rename Lesdf_c4_2 Lesdf_c4_EmpSpouseNotEmp
rename Lesdf_c4_3 Lesdf_c4_NotEmpSpouseEmp
rename Lesdf_c4_4 Lesdf_c4_BothNotEmployed

tab dhhtp_c4, gen(Dhhtp_c4_)
rename Dhhtp_c4_1 Dhhtp_c4_CoupleNoChildren
rename Dhhtp_c4_2 Dhhtp_c4_CoupleChildren
rename Dhhtp_c4_3 Dhhtp_c4_SingleNoChildren
rename Dhhtp_c4_4 Dhhtp_c4_SingleChildren

tab l_dhhtp_c4, gen(L_Dhhtp_c4_)
rename L_Dhhtp_c4_1 Dhhtp_c4_CoupleNoChildren_L1
rename L_Dhhtp_c4_2 Dhhtp_c4_CoupleChildren_L1
rename L_Dhhtp_c4_3 Dhhtp_c4_SingleNoChildren_L1
rename L_Dhhtp_c4_4 Dhhtp_c4_SingleChildren_L1

gen Dnc = dnc

gen Dnc02 = dnc02

gen Year_transformed = stm
gen Year_transformed_sq = stm * stm

* FI adaptation (2026-08-06, tiinasav): dynamized at the user's request -
* completes entry 160's own year-dummy dynamization, which only covered
* the y<year> generation loop above (see this file's own "Year dummies"
* comment near the top of the file) and missed this second step, which
* capitalizes each already-generated y<year> into this script's own
* Y<year> regressor-naming convention. Extending the panel now only
* requires updating last_sim_year in 00A_master_conditions_FI.do, not
* this block in every regression script.
local fsy = ${first_sim_year}
local lsy = ${last_sim_year}
forvalues yr = `fsy'/`lsy' {
    gen Y`yr' = y`yr'
}
* FI adaptation (2026-08-06, tiinasav): at the user's request - flagging
* this line rather than changing it. Y2223 (a combined "year 2022 or
* 2023" dummy) is generated here but not referenced anywhere in this
* model's own estimation command, nor anywhere else in this file - and
* the identical line already existed, equally unused, in PL's own
* original (regression_estimates/PL's own copy of this script). Why
* this line exists at all - e.g. whether some earlier, now-superseded
* version of this model once used it as a merged-rare-years regressor -
* is an open question neither this codebase's history nor PL's own
* comments answer.
gen Y2223 = (stm == 22 | stm == 23)

gen Dhe = dhe
gen Ded = ded

gen Ydses_c5 = ydses_c5

gen New_rel = new_rel

gen Dcpyy = dcpyy_st

gen Dcpagdf = dcpagdf

gen Ypnbihs_dv = ypnbihs_dv

gen Ynbcpdf_dv = ynbcpdf_dv

gen Ydses_c5_L1 = l_ydses_c5
gen Ydses_c5_Q2_L1 = L_Ydses_c5_Q2
* FI adaptation (2026-09-25, tiinasav): TEST - also create the lagged
* income-quintile dummies Q3-Q5 for H1. PL's original (and FI until now)
* created only Ydses_c5_Q2_L1, so H1's income reference group was Q1 and
* Q3-Q5 pooled together; H2 in the same file already uses all of Q2-Q5.
* Java already knows Ydses_c5_Q3_L1 ... Ydses_c5_Q5_L1
* (Person.DoublesVariables). See TODO.md.
gen Ydses_c5_Q3_L1 = L_Ydses_c5_Q3
gen Ydses_c5_Q4_L1 = L_Ydses_c5_Q4
gen Ydses_c5_Q5_L1 = L_Ydses_c5_Q5

gen Dhe_L1 = l_dhe

gen Dlltsd = dlltsd

* Generate interactions
gen Ded_Dag =  Ded * c.Dag
gen Ded_Dag_sq = Ded * Dag_sq
gen Ded_Dgn = Ded * Dgn

* FI adaptation (2026-09-09, tiinasav): RESOLVED (Ded_Dgn/Dhe_Fair_L1) - a
* full-sample run had found these exactly -1.000000 correlated (coefficient
* covariance, Poor threshold), traced to a genuine quasi-separation: the 2
* people with Ded_Dgn==1 and a Poor outcome that year both had missing
* Dhe_Fair_L1. Fixed by adding Ded_Dgn to $h1_pl_list
* (00A_master_conditions_FI.do), forcing its coefficient to be shared
* across all four dhe categories - confirmed by a real full-sample run:
* VCV stability check passed (min/max eigenvalue ratio 4.553e-12, above the
* 1e-12 threshold) and Ded_Dgn's own coefficient is now identical across
* all four thresholds. The two temporary diagnostic tabs that helped
* confirm this (right here, on Ded_Dgn/Dhe_Fair_L1) have been removed -
* see CHANGES_TO_CODE.md for the full diagnosis. Next-highest remaining
* correlation is 0.9979 between Dhe_VeryGood_L1 and Dhe_Excellent_L1 (own
* VeryGood-threshold coefficients) - passed this run, but worth watching if
* a future run fails again.

/********************************** ESTIMATION ********************************/

/********************** H1: SELF-REPORTED HEALTH STATUS ***********************/

* Generalized ordered logit
sort idperson swv

* Estimation
// NOTE:  Removed for not convergence Ded_Dag Deh_c4_Na
* FI adaptation (2026-08-02, tiinasav): "autofit force" failed on FI's real
* data with r(430) "convergence not achieved" - the stepwise parallel-lines
* search itself completed (9 steps) and printed a "final" coefficient
* table, but gologit2's own re-estimation of that final specification did
* not converge. This is the same class of gologit2 non-convergence already
* solved once for the education imputation model in
* data_construction/FI/02_create_variables_FI.do (see that file's own
* detailed note near "if ${edu_debug_mode} == 1") - the fix there was to
* stop re-running the slow stepwise autofit search every time and instead
* re-estimate directly with an explicit pl() list (autofit's own chosen
* parallel/non-parallel split), which is exactly what gologit2 itself
* printed here ("If you re-estimate this exact same model with gologit2,
* instead of autofit you can save time by using the parameter pl(...)" -
* copied verbatim below) - plus a higher iterate() cap, since the
* education fix's own note suggested trying iterate(200) next when a
* plain autofit re-run still doesn't converge.
*
* FI adaptation (2026-08-02, tiinasav): that pl() fix made H1 converge, but
* then its own trimmed variance-covariance matrix failed the eigenvalue
* stability check below (ill-conditioned, min/max ratio ~4e-17, then
* actually negative ~-1.5e-16 under health_debug_mode - an exact, not just
* near, linear dependency between two parameters' variance). Finding a
* pl() combination that both converges AND passes that check needs
* iterating on the specification, so this reuses the same
* debug/production toggle pattern as edu_debug_mode (see
* 00A_master_conditions_FI.do's own comment on health_debug_mode and
* data_construction/FI/02_create_variables_FI.do's original for the full
* rationale): a fast ~30% random subsample with iterate(50) for quickly
* testing different pl() lists, or the full sample with iterate(200) for
* the real, final production estimate.
*
* FI adaptation (2026-08-02, tiinasav): RESOLVED (Ded_Dag_sq) - dropped
* Ded_Dag_sq entirely (same rationale as this file's own pre-existing
* "Removed for not convergence Ded_Dag" note just above, for the analogous
* Ded*Dag term). Ded_Dag_sq = Ded * Dag_sq, and once BOTH Dag_sq and
* Ded_Dag_sq are pl()-constrained (forced to a single shared coefficient
* across all four dhe categories), they become near-perfectly collinear
* with each other in this sample - the most likely source of the exact
* singularity above. Dropping the interaction (keeping plain Dag_sq)
* removes that redundancy.
*
* FI adaptation (2026-08-03, tiinasav): RESOLVED (Dhe_Good_L1/
* Dhe_VeryGood_L1) - a SECOND, distinct near-exact collinearity (corr
* 0.997) was then found between these two lagged health dummies. First
* attempt (forcing both into pl(), sharing one coefficient) did NOT work -
* their shared coefficients were still ~0.997 correlated, confirming this
* is genuine collinearity between the two REGRESSORS (adjacent self-rated-
* health categories are hard to tell apart empirically), not a
* proportional-odds/pl() artifact. Fix: merged them into one dummy,
* Dhe_GoodPlus_L1 (built above, right after Dhe_Good_L1/Dhe_VeryGood_L1
* are created) - "was in Good or Very Good health one year ago" - and
* reverted pl() back to $h1_pl_list (no manual pl() additions currently
* active; see 00A_master_conditions_FI.do's own note on $h1_pl_list vs
* $h1_pl_list_autofit for how to tell a future manual change apart from
* this original FI-autofit-derived baseline).
if ${health_debug_mode} == 1 {
	set seed 918273
	gen byte health_debug_sample = (runiform() < ${health_debug_sample_frac})
	local health_debug_if   "& health_debug_sample == 1"
	local health_debug_opts "iterate(50)"
}
else {
	local health_debug_if   ""
	local health_debug_opts "iterate(200)"
}

* FI adaptation (2026-09-08, tiinasav): TEMPORARY TEST, at the user's own
* request - Dhe_Good_L1/Dhe_VeryGood_L1 used here separately (unconstrained,
* not in pl()) instead of the merged Dhe_GoodPlus_L1 below, to check
* whether their near-perfect coefficient-covariance collinearity (see this
* file's own "FI-SPECIFIC, POSSIBLY STILL-CHANGING FIX" header above
* Dhe_GoodPlus_L1's own gen statement) is a subsample-size artifact -
* health_debug_sample_frac was raised 0.3 -> 0.5 in 00A_master_conditions_FI.do
* for the same test, mirroring how the earlier Ded_Dgn/Dhe_Fair_L1
* near-singularity in this same model turned out to be exactly that (see
* CHANGES_TO_CODE.md, entry 136). If the near-singularity check still fails
* at 50%, revert this line to Dhe_GoodPlus_L1 (kept defined below,
* unchanged) rather than concluding anything further from this test alone.
* FI adaptation (2026-09-24, tiinasav): TEST - added the Ded main effect
* (plain 0/1 variable, like Ded_Dgn, so it is exported as "Ded_" when shared
* across thresholds). Previously only the interaction Ded_Dgn was included
* (inherited from PL's 05_reg_health_PL.do), which implicitly assumes that
* being in education has no association with health for women. Ded is
* added to $h1_pl_list in 00A_master_conditions_FI.do (shared coefficient)
* because education x Poor health cells are sparse. Java already knows Ded
* (Person.DoublesVariables), so the H1 sheet row "Ded_" loads without any
* Java change. See TODO.md.
* FI adaptation (2026-09-25, tiinasav): TEST - added the lagged
* income-quintile dummies Q3-Q5 next to Q2 (reference group now Q1 alone),
* all four pl()-constrained in 00A_master_conditions_FI.do like Q2 was.
// FI adaptation (2026-10-01, tiinasav): TEST - added year dummies Y2020 and
// Y2021 (COVID years; 2021 is also the EU-SILC register-based activity
// status break), as in H2. PL's H1 has no year dummies either. Both are
// pl()-constrained in 00A_master_conditions_FI.do (one shared coefficient,
// exported as "Y2020_"/"Y2021_"), like Year_transformed. Java already knows
// Y2020/Y2021 (Person.DoublesVariables). See TODO.md.
timer on 52
gologit2 dhe i.Dgn c.Dag c.Dag_sq  Ded Ded_Dgn Dhe_Fair_L1 ///
	Dhe_Good_L1 Dhe_VeryGood_L1 Dhe_Excellent_L1 Deh_c4_High ///
	Deh_c4_Low i.Les_c3_Student_L1 i.Les_c3_NotEmployed_L1 i.Ydses_c5_Q2_L1 ///
	i.Ydses_c5_Q3_L1 i.Ydses_c5_Q4_L1 i.Ydses_c5_Q5_L1 ///
	i.Dhhtp_c4_CoupleChildren_L1 i.Dhhtp_c4_SingleNoChildren_L1 ///
    i.Dhhtp_c4_SingleChildren_L1 $regions Year_transformed ///
	Year_transformed_sq Y2020 Y2021 if ${h1_if_condition} `health_debug_if' [pw=dwt], ///
	`health_debug_opts' ///
	pl(${h1_pl_list})
timer off 52

* Save raw results
matrix results = r(table)
matrix results = results[1..6,1...]'

putexcel set "$dir_raw_results/health/health", ///
	sheet("Process H1") replace
putexcel A3 = matrix(results), names nformat(number_d2)
putexcel J4 = matrix(e(V))

/*
* FI adaptation (2026-08-02, tiinasav): this whole outreg2 block is inside
* a comment (inherited from the PL original, presumably because outreg2
* doesn't cleanly support gologit2's multi-equation output), not currently
* executed. Updated anyway for consistency in case it's ever uncommented -
* outreg2 writes to a local /tmp path first, then gets copied to the real
* destination (pre-emptively clearing the real destination's own .txt
* companion was not enough - outreg2 re-writes it a second time within the
* same call, re-triggering the FUSE lock before the call even finishes).
local tmp_h1 "/tmp/simpathsfi_outreg2_H1"
capture confirm file "`tmp_h1'.doc"
if _rc == 0 shell rm "`tmp_h1'.doc"
capture confirm file "`tmp_h1'.txt"
if _rc == 0 shell rm "`tmp_h1'.txt"
* FI adaptation (2026-08-04, tiinasav): fixed "invalid syntax" r(198) for
* real - see 09_reg_income_FI.do's own note on this same fix for the full
* root-cause explanation (two earlier attempts here misdiagnosed it as a
* line-continuation issue; the actual bug was "stats(coef se pval)"
* placed before "using" instead of after the comma as an option).
* FI adaptation (2026-08-05, tiinasav): fixed a REAL "invalid syntax" r(198)
* bug in outreg2's own addstat() - confirmed by the user bisecting
* option-by-option on a real run, not a syntax-placement issue like the
* three previous (wrong) fix attempts at this codebase's outreg2 calls.
* Root cause: outreg2's addstat() cannot handle a MISSING e()-return -
* confirmed directly: addstat(Chi2, e(chi2)) alone fails identically
* whenever e(chi2) is missing, but works fine when e(chi2) has a real
* value (e.g. addstat(Log-likelihood, e(ll)) alone never failed). e(chi2)
* genuinely comes back missing for a numerically unstable model - I1a
* showed "Wald chi2(24) = ." in its own real output, from vce(cluster)
* interacting with several coefficients affected by quasi-separation (a
* separate, real data/specification issue - not something this fix
* resolves, only the outreg2 crash it was triggering). Fixed by building
* the addstat() argument list conditionally, omitting any stat whose
* e()-return is missing, instead of assuming all three are always
* available - and omitting the whole addstat() option if every stat in
* it is missing (an empty addstat() may not be valid either). Same fix
* applied to every outreg2 call in this codebase using this addstat()
* pattern.
local addstat_opt ""
if !missing(e(r2_p)) local addstat_opt "R2, e(r2_p)"
if !missing(e(chi2)) {
    if `"`addstat_opt'"' == "" local addstat_opt "Chi2, e(chi2)"
    else local addstat_opt "`addstat_opt', Chi2, e(chi2)"
}
if !missing(e(ll)) {
    if `"`addstat_opt'"' == "" local addstat_opt "Log-likelihood, e(ll)"
    else local addstat_opt "`addstat_opt', Log-likelihood, e(ll)"
}
local addstat_clause ""
if `"`addstat_opt'"' != "" local addstat_clause "addstat(`addstat_opt')"
outreg2 using "`tmp_h1'.doc", replace stats(coef se pval) ///
title("Process H1: Self-Reported Health Status") ///
	ctitle(Health) label side dec(2) noparen ///
	`addstat_clause' ///
	addnote(`"Note: Regression if condition = (${h1_if_condition})"')

capture confirm file "$dir_raw_results/health/H1.doc"
if _rc == 0 shell rm "$dir_raw_results/health/H1.doc"
shell cp "`tmp_h1'.doc" "$dir_raw_results/health/H1.doc"
*/

* Save sample inclusion indicator and predicted probabilities
gen in_sample = e(sample)
predict p1 p2 p3 p4 p5

* Save sample for estimate validation
capture quietly save "$dir_reg_data/H1_sample", replace
if _rc != 0 {
    shell rm "$dir_reg_data/H1_sample.dta"
    quietly save "$dir_reg_data/H1_sample", replace
}

* Store model summary statistics
scalar r2_p = e(r2_p)
scalar N_sample = e(N)

* FI adaptation (2026-08-02, tiinasav): record H1's spec/fit summary - see
* the frame setup note near the top of this file. gologit2 doesn't populate
* e(chi2)/e(ll) the same way probit does here, so those two are omitted if
* this file's own scalar block for H1 doesn't compute them.
local diagreg_n      = N_sample
local diagreg_fitval = r2_p
local diagreg_ifcond "${h1_if_condition}"
local diagreg_spec   `"`e(cmdline)'"'
* FI adaptation (2026-08-03, tiinasav): capture health_debug_mode's value
* at the point H1 was actually estimated (see the frame setup note above) -
* a plain "${health_debug_mode}" reference works fine here since it's just
* read into a local, not inside "frame diagreg {" where a bare global would
* be unambiguous anyway (unlike the scalar-vs-variable collision that
* applies to Stata *scalars* referenced inside a frame block).
local diagreg_debugmode = ${health_debug_mode}
local diagreg_samplefrac = ${health_debug_sample_frac}
frame diagreg {
    local r = _N + 1
    set obs `r'
    replace process = "H1" in `r'
    replace n = `diagreg_n' in `r'
    replace fit_stat_name = "Pseudo R2" in `r'
    replace fit_stat_value = `diagreg_fitval' in `r'
    replace if_condition = `"`diagreg_ifcond'"' in `r'
    replace spec_cmdline = `"`diagreg_spec'"' in `r'
    replace debug_mode = `diagreg_debugmode' in `r'
    replace debug_sample_frac = `diagreg_samplefrac' in `r'
    replace check_status = "not yet checked" in `r'
}


* Store results in Excel

* Store estimates in matrices
matrix b = e(b)
matrix V = e(V)

* Raw output
putexcel set "$dir_reg_out/reg_health", sheet("H1_raw") modify
putexcel A1 = matrix(b'), names nformat(number_d2)
putexcel A1 =  "CATEGORY"
putexcel B1 =  "REGRESSOR"
putexcel C1 =  "COEFFICIENT"

* Estimated coefficients
scalar no_coefs_all = colsof(b)

* Eliminate rows and columns containing zeros (baseline cats)
mata:
	// Call matrices into mata
    b = st_matrix("b")

    // Find which coefficients are nonzero
    keep = (b :!= 0)

    // Eliminate zeros
	nonzero_b = select(b, keep)

	// Inspect
	nonzero_b

    // Return to Stata
    st_matrix("nonzero_b", nonzero_b)
	st_matrix("nonzero_b_flag", keep)
end

* Inspect
matrix list b
matrix list nonzero_b
matrix list nonzero_b_flag

* Save dimensions
scalar no_nonzero_b = colsof(nonzero_b)
scalar no_nonzero_b_per = no_nonzero_b / 4 // number of categories-1

* Address repetition of proportional odds covariates

* Generate repetition/unique observation flag
mata:
	// Import matrices into mata
	nonzero_b_mata = st_matrix("nonzero_b")

	// Generate binary vector =1 if coefficient repeated
	n = cols(nonzero_b_mata)
	repetition_flag = J(n, 1, 0)

	// use tolerance based comparison to avoid precision errors
	tol = 1e-8

		for (i = 1; i <= n; i++) {
			for (j = 1; j <= n; j++) {
				if (i != j && abs(nonzero_b_mata[i] - nonzero_b_mata[j]) < tol) {
					repetition_flag[i] = 1
					break
				}
			}
	}
	repetition_flag

	// Generate binary vector =1 if coefficient not repeated
	unique_flag  = 1 :- repetition_flag

	// Return to Stata
	st_matrix("repetition_flag", repetition_flag')
	st_matrix("unique_flag", unique_flag')

end

* Generate vector to multiply the coef vector with to eliminate the
* repetitions of coefficients for vars that satify the proportional odds
* assumptions
matrix structure_a = J(1,no_nonzero_b_per,1)
matrix structure_b = unique_flag[1,no_nonzero_b_per+1..no_nonzero_b]
matrix structure = structure_a, structure_b

* Inspect
matrix list structure_a
matrix list structure_b
matrix list structure
matrix list nonzero_b

* Eliminate repetitions
mata:
	// Call matrices into mata
	var = st_matrix("var")
	structure = st_matrix("structure")
	nonzero_b = st_matrix("nonzero_b")

	// Convert reptitions into zeros
	b_structure = structure :* nonzero_b

	b_structure

	// Eliminate zeros
	keep = (b_structure :!= 0)

	nonzero_b_structure = select(b_structure, keep)

	// Export to Stata
	st_matrix("b_structure", b_structure)
	st_matrix("nonzero_b_structure", nonzero_b_structure)

end

matrix list nonzero_b_structure

* Export into Excel
putexcel set "$dir_reg_out/reg_health", sheet("H1") modify
putexcel A1 = matrix(nonzero_b_structure'), names nformat(number_d2)


* Variance-covariance matrix
* ELiminate zeros (baseline categories)
mata:
    V = st_matrix("V")
    b = st_matrix("b")

    // Find which coefficients are nonzero
    keep = (b :!= 0)

	// Eliminate zeros
    V_trimmed = select(V, keep)
    V_trimmed = select(V_trimmed', keep)'

	V_trimmed

    // Return to Stata
    st_matrix("var", V_trimmed)
end

matrix list var

* Address repetition due to proportional odds being satisfied for some covars
matrix square_structure_a = J(no_nonzero_b,1,1) * structure
matrix square_structure_b = square_structure_a'

matrix list square_structure_a
matrix list square_structure_b
mata:
	// Call matrices into mata
	var = st_matrix("var")

	// Create structure matrix (0 = eliminate)
	square_structure_a = st_matrix("square_structure_a")
	square_structure_b = st_matrix("square_structure_b")

	// Element-by-element multiplication
	square_structure = square_structure_a :* square_structure_b
	var_structure = square_structure :* var

	// Eliminate zeros
	row_keep = rowsum(abs(var_structure)) :!= 0
	col_keep = colsum(abs(var_structure)) :!= 0

	nonzero_var_structure = select(select(var_structure, row_keep), col_keep)

	// Return to Stata
	st_matrix("nonzero_var_structure", nonzero_var_structure)
end

matrix list nonzero_var_structure

* Export to Excel
putexcel set "$dir_reg_out/reg_health", sheet("H1") modify
putexcel C2 = matrix(nonzero_var_structure)

*=======================================================================
* FI adaptation (2026-08-02, tiinasav): diagnostic for the ill-conditioning
* check below, mirroring the rigorous, evidence-based approach already used
* for a similar gologit2 collinearity problem in the education imputation
* model (data_construction/FI/02_create_variables_FI.do's own Cramer's V +
* age-R2 diagnostic, near "collinearity check among the gologit2 education
* model's regressors") - rather than guessing which term to drop from the
* specification (as was done for Ded_Dag_sq), this computes the
* CORRELATION matrix implied by nonzero_var_structure (cov2corr) and
* reports the single highest-|correlation| pair of trimmed coefficients -
* the direct post-estimation analogue of Cramer's V, since the object at
* risk here is the coefficient covariance matrix itself, not the raw
* regressors (H1 already converges; the education model didn't). Printed
* BEFORE the eigenvalue checks below so it still shows up in the log even
* if those then exit the do-file. Cross-reference the two position
* numbers this prints against the REGRESSOR column order in the exported
* Excel sheet (same column order as nonzero_var_structure) to identify
* which two terms they are.
mata:
	Vc = st_matrix("nonzero_var_structure")
	d = sqrt(diagonal(Vc))
	corr_mat = Vc :/ (d * d')

	n = rows(corr_mat)
	best_r = .
	best_i = .
	best_j = .
	for (i=1; i<=n; i++) {
		for (j=i+1; j<=n; j++) {
			if (best_r == . | abs(corr_mat[i,j]) > abs(best_r)) {
				best_r = corr_mat[i,j]
				best_i = i
				best_j = j
			}
		}
	}
	printf("Diagnostic: highest |correlation| between any two trimmed coefficients is %9.6f, between positions %g and %g (out of %g).\n", best_r, best_i, best_j, n)

	// FI adaptation (2026-08-03, tiinasav): print the actual REGRESSOR
	// names at positions best_i/best_j, not just their numeric positions -
	// a real run showed this check can fail (exit 999/506) BEFORE the
	// "Labels" section further below ever runs, so the Excel sheet's own
	// REGRESSOR column is never populated to cross-reference against. This
	// duplicates that section's own label-construction logic (same
	// nonzero_b_flag/unique_flag/structure matrices, already computed
	// earlier in this same code path, well before this diagnostic) purely
	// to print the two names here - no new computation, no change to what
	// gets written to Excel.
	nonzero_b_flag  = st_matrix("nonzero_b_flag")'
	unique_flag     = st_matrix("unique_flag")'
	structure_lbl   = st_matrix("structure")'
	stripe          = st_matrixcolstripe("e(b)")
	catnames        = stripe[.,1]
	varnames        = stripe[.,2]
	varnames_no_bl  = select(varnames, nonzero_b_flag :== 1)
	catnames_no_bl  = select(catnames, nonzero_b_flag :== 1)
	labels_no_bl    = regexm(varnames_no_bl, "^L_") :* (regexr(varnames_no_bl, "^L_", "") :+ "_L1") :+ (!regexm(varnames_no_bl, "^L_") :* varnames_no_bl)

	// FI adaptation (2026-09-08, tiinasav): same drgn1 rename as the
	// production "Labels" section further below (see that block's own
	// fuller comment) - kept in sync here purely so this diagnostic
	// printout shows the same clean names, not because this feeds Excel.
	labels_no_bl    = regexr(labels_no_bl, "^${drgn1_lvl2}\.drgn1$", "${drgn1_lvl2_name}")
	labels_no_bl    = regexr(labels_no_bl, "^${drgn1_lvl3}\.drgn1$", "${drgn1_lvl3_name}")
	labels_no_bl    = regexr(labels_no_bl, "^${drgn1_lvl4}\.drgn1$", "${drgn1_lvl4_name}")
	labels_no_bl    = labels_no_bl :+ "_" :+ (catnames_no_bl :* (unique_flag[1::rows(labels_no_bl)] :!= 0))
	labels_no_bl    = usubinstr(labels_no_bl, "1.", "", 1)
	labels_no_bl    = regexr(labels_no_bl, "^_cons", "Constant")
	corr_labels     = select(labels_no_bl, structure_lbl[1::rows(labels_no_bl)] :== 1)
	printf("Diagnostic: position %g = %s, position %g = %s.\n", best_i, corr_labels[best_i], best_j, corr_labels[best_j])

	// FI adaptation (2026-08-03, tiinasav): hand the already-computed
	// best_r/best_i/best_j scalars back to Stata so they can be persisted
	// into H1's own diagreg row below, for 05B_reg_health_summary_FI.do's
	// summary report. No new computation - this just returns values the
	// printf calls just above already display.
	st_numscalar("corr_best_abs_s", abs(best_r))
	st_numscalar("corr_pos_i_s", best_i)
	st_numscalar("corr_pos_j_s", best_j)

	// FI adaptation (2026-08-07, tiinasav): export the FULL corr_mat/
	// corr_labels (not just the single best_r/i/j extreme handled above),
	// at the user's request, so 05B_reg_health_summary_FI.do can render the
	// complete trimmed-coefficient correlation matrix - the post-estimation
	// analogue of the raw-regressor matrix already shown in "Pre-estimation
	// collinearity check", but for the ESTIMATED COEFFICIENTS' own
	// covariance (e(V)), not the raw data. st_local() called from inside a
	// mata block sets an ordinary Stata local in the calling do-file's own
	// scope, same mechanism st_numscalar() above already uses for scalars.
	st_numscalar("vtrim_n", n)
	st_matrix("vtrim_corr", corr_mat)
	for (i=1; i<=n; i++) {
		st_local("vtrim_lbl" + strofreal(i), corr_labels[i])
	}
end
*=======================================================================

* FI adaptation (2026-08-03, tiinasav): persist the correlation diagnostic
* (just computed and printed above) into H1's own diagreg row - that row
* was already appended earlier in this same code path (see "Store model
* summary statistics" above), so it is addressed via its last row (_N).
local diagreg_corrabs = corr_best_abs_s
local diagreg_corri   = corr_pos_i_s
local diagreg_corrj   = corr_pos_j_s
frame diagreg {
    replace corr_best_abs = `diagreg_corrabs' in `=_N'
    replace corr_pos_i    = `diagreg_corri'   in `=_N'
    replace corr_pos_j    = `diagreg_corrj'   in `=_N'
}

* FI adaptation (2026-08-07, tiinasav): persist the full trimmed-coefficient
* correlation matrix (corr_mat/corr_labels, just exported above) to its own
* diag file, at the user's request, so 05B_reg_health_summary_FI.do can
* render it as a matrix - long format (one row per i<j pair,
* model/var1/var2/corr) so the rendering code can loop over it the same way
* regardless of variable count. H1 only - H2 has no analogous
* trimmed-coefficient structure in this file (plain probit, no
* pl()-repetition to collapse).
local vtrim_nvars = vtrim_n
matrix Mvtrim = vtrim_corr
tempname vtrimf
frame create `vtrimf'
frame `vtrimf' {
    quietly set obs 0
    gen str32 model = ""
    gen str80 var1 = ""
    gen str80 var2 = ""
    gen double corr = .
}
forvalues i = 1/`vtrim_nvars' {
    local vtrim_jstart = `i' + 1
    forvalues j = `vtrim_jstart'/`vtrim_nvars' {
        local vtrim_v1  "`vtrim_lbl`i''"
        local vtrim_v2  "`vtrim_lbl`j''"
        local vtrim_rij = Mvtrim[`i',`j']
        frame `vtrimf' {
            local vtrim_N = _N + 1
            quietly set obs `vtrim_N'
            replace model = "H1" in `vtrim_N'
            replace var1 = "`vtrim_v1'" in `vtrim_N'
            replace var2 = "`vtrim_v2'" in `vtrim_N'
            if `vtrim_rij' < . replace corr = `vtrim_rij' in `vtrim_N'
        }
    }
}
capture frame `vtrimf': quietly save "$dir_reg_data/diag_vtrimmed_corr_FI.dta", replace
if _rc != 0 {
    shell rm "$dir_reg_data/diag_vtrimmed_corr_FI.dta"
    frame `vtrimf': quietly save "$dir_reg_data/diag_vtrimmed_corr_FI.dta", replace
}
frame drop `vtrimf'


*=======================================================================
* Eigenvalue stability check for trimmed variance-covariance matrix

* FI adaptation (2026-09-09, tiinasav): a zero (or near-zero, after
* listwise deletion of missing lagged/interaction regressors) cell in an
* interaction term or a threshold-varying category is a common root cause
* of the exact/near-exact singularity this eigenvalue check screens for -
* H1's own Ded_Dgn/Dhe_Fair_L1 incident (see CHANGES_TO_CODE.md) is exactly
* this pattern: 2 people with Ded_Dgn==1 and a Poor outcome both had
* missing Dhe_Fair_L1, so the two variables became perfectly collinear
* within that threshold once listwise deletion dropped them. The temporary
* diagnostic tabs above (right after Ded_Dgn's own "gen") are the fastest
* way to confirm/rule this out before the eigenvalue ratio itself forces
* an exit(506).
matrix symeigen X lambda = nonzero_var_structure

* Largest eigenvalue
scalar max_eig = lambda[1,1]

* Ratio of smallest to largest eigenvalue
scalar min_ratio = lambda[1, colsof(lambda)] / max_eig

* FI adaptation (2026-08-03, tiinasav): persist H1's stability-check
* scalars into its diagreg row and save the frame to disk IMMEDIATELY -
* before either exit-triggering check below runs, and before knowing
* whether the check will pass. Previously this capture only happened AFTER
* "Stability Check Passed" (i.e. only in the passing branch), and the frame
* was only ever saved once, at the very end of the whole file - so on a
* FAILING run, this model's real (failing) eigenvalue values were never
* captured, and diag_05_regression_summary_FI.dta was never (re)written at
* all, since "exit 506"/"exit 999" halts the do-file before reaching that
* final save. A failing run now leaves an accurate, up-to-date trace in
* 05B_reg_health_summary_FI.do's own report instead of none - this is what
* lets that report actually answer "did the model run correctly?".
* check_status starts as "PASS" here and is overwritten to a specific
* "FAIL: ..." reason (with another immediate re-save) if either check
* below actually fails.
local diagreg_maxeig    = max_eig
local diagreg_minratio  = min_ratio
frame diagreg {
    replace stability_max_eig   = `diagreg_maxeig'   in `=_N'
    replace stability_min_ratio = `diagreg_minratio' in `=_N'
    replace check_status        = "PASS"             in `=_N'
}
capture frame diagreg: quietly save "$dir_reg_data/diag_05_regression_summary_FI.dta", replace
if _rc != 0 {
    shell rm "$dir_reg_data/diag_05_regression_summary_FI.dta"
    frame diagreg: quietly save "$dir_reg_data/diag_05_regression_summary_FI.dta", replace
}

* Check 1: near-singularity
* FI adaptation (2026-08-03, tiinasav): same debug-mode downgrade as Check 2
* just below, for consistency (both checks guard the same trimmed VCV, just
* from different angles) - see Check 2's own comment for the full rationale.
if max_eig < 1.0e-12 {
    if ${health_debug_mode} == 1 {
        display as error "WARNING: Variance-covariance matrix is near singular (health_debug_mode - not halting)."
        display as error "Max eigenvalue = " max_eig
        frame diagreg {
            replace check_status = "WARN: near-singular (max eigenvalue < 1e-12) - debug mode, not halted" in `=_N'
        }
        capture frame diagreg: quietly save "$dir_reg_data/diag_05_regression_summary_FI.dta", replace
        if _rc != 0 {
            shell rm "$dir_reg_data/diag_05_regression_summary_FI.dta"
            frame diagreg: quietly save "$dir_reg_data/diag_05_regression_summary_FI.dta", replace
        }
    }
    else {
        display as error "CRITICAL ERROR: Variance-covariance matrix is near singular."
        display as error "Max eigenvalue = " max_eig
        frame diagreg {
            replace check_status = "FAIL: near-singular (max eigenvalue < 1e-12)" in `=_N'
        }
        capture frame diagreg: quietly save "$dir_reg_data/diag_05_regression_summary_FI.dta", replace
        if _rc != 0 {
            shell rm "$dir_reg_data/diag_05_regression_summary_FI.dta"
            frame diagreg: quietly save "$dir_reg_data/diag_05_regression_summary_FI.dta", replace
        }
        exit 999
    }
}

* Check 2: ill-conditioning
* FI adaptation (2026-08-03, tiinasav): downgraded to a non-halting warning
* under health_debug_mode, at the user's request - H1 is estimated only to
* feed predicted category probabilities into the simulation, not for
* standalone interpretation of individual coefficients, so an ill-
* conditioned VCV during FAST DEBUG ITERATION (a reduced random subsample,
* not the final estimate) doesn't need to stop the whole pipeline. In
* PRODUCTION (health_debug_mode == 0) this remains a hard stop - a final
* run's ill-conditioned VCV must still be caught before its coefficients
* are baked into the simulation, since it signals at least two terms are
* not separately identified (their individual point estimates may not be
* stable/reproducible even though the model's overall fit is fine).
if min_ratio < 1.0e-12 {
    if ${health_debug_mode} == 1 {
        display as error "WARNING: Matrix is ill-conditioned (health_debug_mode - not halting)."
        display as error "Min/Max eigenvalue ratio = " min_ratio
        frame diagreg {
            replace check_status = "WARN: ill-conditioned (min/max ratio < 1e-12) - debug mode, not halted" in `=_N'
        }
        capture frame diagreg: quietly save "$dir_reg_data/diag_05_regression_summary_FI.dta", replace
        if _rc != 0 {
            shell rm "$dir_reg_data/diag_05_regression_summary_FI.dta"
            frame diagreg: quietly save "$dir_reg_data/diag_05_regression_summary_FI.dta", replace
        }
    }
    else {
        display as error "Matrix is ill-conditioned."
        display as error "Min/Max eigenvalue ratio = " min_ratio
        frame diagreg {
            replace check_status = "FAIL: ill-conditioned (min/max ratio < 1e-12)" in `=_N'
        }
        capture frame diagreg: quietly save "$dir_reg_data/diag_05_regression_summary_FI.dta", replace
        if _rc != 0 {
            shell rm "$dir_reg_data/diag_05_regression_summary_FI.dta"
            frame diagreg: quietly save "$dir_reg_data/diag_05_regression_summary_FI.dta", replace
        }
        exit 506
    }
}

display "VCV stability check passed."
display "Max eigenvalue: " max_eig
display "Min/Max ratio: " min_ratio
*=======================================================================

* FI adaptation (2026-08-03, tiinasav): persist H1's stability-check
* scalars (just computed above) into its own diagreg row - see the frame
* setup note near the top of this file. H1's row was already appended
* earlier in this same code path, so it is addressed via its last row (_N).
local diagreg_maxeig   = max_eig
local diagreg_minratio = min_ratio
frame diagreg {
    replace stability_max_eig   = `diagreg_maxeig'   in `=_N'
    replace stability_min_ratio = `diagreg_minratio' in `=_N'
}


* Labels
putexcel set "$dir_reg_out/reg_health", sheet("H1") modify

putexcel A1 = "REGRESSOR"
putexcel B1 = "COEFFICIENT"

* Create temporary frame
* FI adaptation (2026-08-02, tiinasav): Mata's fopen(..., "w") inside this
* frame block errors r(602) "file already exists" if temp_labels.txt is
* already on disk (unlike Stata's own save/putexcel, which handle
* "replace" natively) - a real run hit this because an earlier
* interrupted attempt left a stale copy behind (this block's own
* end-of-block cleanup only ever runs AFTER a successful pass, so it
* can't help if an earlier run crashed before reaching it). Clearing it
* here too, before fopen, makes this block resilient to whatever state a
* previous run left on disk.
capture confirm file "$dir_reg_out/temp_labels.txt"
if _rc == 0 shell rm "$dir_reg_out/temp_labels.txt"

frame create temp_frame
frame temp_frame: {

    mata:
		// Import matrices from Stata
		nonzero_b_flag = st_matrix("nonzero_b_flag")'
		unique_flag = st_matrix("unique_flag")'
		structure = st_matrix("structure")'
		stripe = st_matrixcolstripe("e(b)")

		// Extract variable and category names
		catnames = stripe[.,1]
		varnames = stripe[.,2]
		varnames_no_bl = select(varnames, nonzero_b_flag :== 1)
		catnames_no_bl = select(catnames, nonzero_b_flag :== 1)

		// Create and clean labels
		// Address lags
		labels_no_bl = regexm(varnames_no_bl, "^L_") :* (regexr(varnames_no_bl, "^L_", "") :+ "_L1") :+ (!regexm(varnames_no_bl, "^L_") :* varnames_no_bl)

		// FI adaptation (2026-09-08, tiinasav): H1 is the only model in this
		// pipeline that still uses drgn1 as a raw, un-renamed multi-level
		// factor variable ($regions = "i.drgn1" - see this file's own
		// gologit2 command above), so its non-base levels never got the
		// same "rename each level to its own Java-compatible dummy" pass
		// that 01-07/09's own models already give every other categorical
		// variable. Renamed here to match Person.DoublesVariables (Java)
		// and data_construction/FI/02_create_variables_FI.do's own drgn1
		// value labels exactly (1=FI19/base, dropped by nonzero_b_flag
		// above like every other base level; 2=FI1B, 3=FI1C, 4=FI1D) -
		// confirmed from that file's own "lab define drgn1" block, never
		// guessed. Exact-match regexr so nothing else is touched.
		labels_no_bl = regexr(labels_no_bl, "^${drgn1_lvl2}\.drgn1$", "${drgn1_lvl2_name}")
		labels_no_bl = regexr(labels_no_bl, "^${drgn1_lvl3}\.drgn1$", "${drgn1_lvl3_name}")
		labels_no_bl = regexr(labels_no_bl, "^${drgn1_lvl4}\.drgn1$", "${drgn1_lvl4_name}")

		// Add category
		labels_no_bl = labels_no_bl :+ "_" :+ (catnames_no_bl :* (unique_flag[1::rows(labels_no_bl)] :!= 0))

		// Remove 1.
		labels_no_bl = usubinstr(labels_no_bl, "1.", "", 1)

		// Constant
		labels_no_bl = regexr(labels_no_bl, "^_cons", "Constant")

		nonzero_labels_structure = select(labels_no_bl, structure[1::rows(labels_no_bl)] :== 1)

		// Add v1
		nonzero_labels_structure = "v1"\nonzero_labels_structure

		// Create temp file with results
		fh = fopen("$dir_reg_out/temp_labels.txt", "w")
		for (i=1; i<=rows(nonzero_labels_structure); i++) {
			fput(fh, nonzero_labels_structure[i])
		}
		fclose(fh)
    end

    * Import cleaned labels into Stata as new dataset
    import delimited "$dir_reg_out/temp_labels.txt", clear varnames(1) ///
		encoding(utf8)
	gen n = _n

    * Export labels to Excel
    putexcel set "$dir_reg_out/reg_health", sheet("H1") modify

	* Vertical labels
    sum n, meanonly
	local N = r(max)+1

	forvalue i = 2/`N' {
		local j = `i' - 1
		putexcel A`i' = v1[`j']
	}

	* Horizontal labels
	sum n, meanonly
	* FI adaptation (2026-09-15, tiinasav): was "r(max) + 1" - off-by-one.
	* The vertical loop above needs its own +1 because it starts at row 2;
	* this one starts at column 1, so the same +1 ran one iteration too many
	* and wrote a blank header cell one column past the last real covariance
	* column. Java then read an unnamed extra column ("Bootstrap validation:
	* blank value name"), and RegressionUtils.bootstrap could not invert the
	* matrix. See CHANGES_TO_CODE.md for the audit of all 14 affected sites.
	local N = r(max)

	forvalues j = 1/`N' {
		local n = `j'+2 // Shift by 2 to start from column C
		local col ""

		while `n' > 0 {
			local rem = mod(`n' - 1, 26)
			local col = char(65 + `rem') + "`col'"
			local n = floor((`n' - 1)/26)
		}

		putexcel `col'1 = v1[`j']
	}

    * Clean up
    * FI adaptation (2026-08-02, tiinasav): a bare/cap "erase" on this
    * exact file halted a real run elsewhere in this file series with r(608)
    * "file ... is read-only" (a stale lock from an earlier interrupted run on
    * this FUSE mount - see CLAUDE.md's Read-Only-Save Workaround). Stata's own
    * erase is subject to the same OS-level read-only block as save/log using
    * and can't clear it; shell rm can, so use that instead.
    capture confirm file "$dir_reg_out/temp_labels.txt"
    if _rc == 0 shell rm "$dir_reg_out/temp_labels.txt"
}


* Export model fit statistics
putexcel set "$dir_reg_out/reg_health", sheet("Gof") modify

putexcel A3 = "H1 - Health status", bold

putexcel A5 = "Pseudo R-squared"
putexcel B5 = r2_p
putexcel A6 = "N"
putexcel B6 = N_sample

* FI adaptation (2026-12-10, tiinasav): the histogram of the predicted values is
* drawn by 05B from the saved sample file (pred_hist_FI.do), so a report run
* on its own shows a current figure.

* Clean up
drop in_sample p1 p2 p3 p4 p5
scalar drop _all
matrix drop _all
frame drop temp_frame


/**************** H2: PROBABILITY LONG-TERM SICK OR DISABLED ******************/

xtset idperson stm

* Estimation
timer on 53
probit dlltsd i.Dgn c.Dag c.Dag_sq li.Ydses_c5_Q2 li.Ydses_c5_Q3 ///
	li.Ydses_c5_Q4 li.Ydses_c5_Q5 i.Deh_c4_High i.Deh_c4_Medium ///
	i.Dhe_Poor i.Dhe_Fair i.Dhe_Good i.Dhe_VeryGood li.Dhe_Poor li.Dhe_Fair ///
	li.Dhe_Good li.Dhe_VeryGood l.Dlltsd li.Dhhtp_c4_CoupleChildren ///
	li.Dhhtp_c4_SingleNoChildren li.Dhhtp_c4_SingleChildren $regions ///
	Year_transformed Y2020 Y2021 if ${h2_if_condition} [pw=dwt], vce(robust)
timer off 53

* Save raw results
matrix results = r(table)
matrix results = results[1..6,1...]'

putexcel set "$dir_raw_results/health/health", sheet("Process H2") modify
putexcel A3 = matrix(results), names nformat(number_d2)
putexcel J4 = matrix(e(V))

* FI adaptation (2026-08-02, tiinasav): see H1's own note above on why
* outreg2 writes to a local /tmp path first, then gets copied to the real
* destination.
local tmp_h2 "/tmp/simpathsfi_outreg2_H2"
capture confirm file "`tmp_h2'.doc"
if _rc == 0 shell rm "`tmp_h2'.doc"
capture confirm file "`tmp_h2'.txt"
if _rc == 0 shell rm "`tmp_h2'.txt"
* FI adaptation (2026-08-04, tiinasav): fixed "invalid syntax" r(198) for
* real - see 09_reg_income_FI.do's own note on this same fix for the full
* root-cause explanation (two earlier attempts here misdiagnosed it as a
* line-continuation issue; the actual bug was "stats(coef se pval)"
* placed before "using" instead of after the comma as an option).
* FI adaptation (2026-08-05, tiinasav): fixed a REAL "invalid syntax" r(198)
* bug in outreg2's own addstat() - confirmed by the user bisecting
* option-by-option on a real run, not a syntax-placement issue like the
* three previous (wrong) fix attempts at this codebase's outreg2 calls.
* Root cause: outreg2's addstat() cannot handle a MISSING e()-return -
* confirmed directly: addstat(Chi2, e(chi2)) alone fails identically
* whenever e(chi2) is missing, but works fine when e(chi2) has a real
* value (e.g. addstat(Log-likelihood, e(ll)) alone never failed). e(chi2)
* genuinely comes back missing for a numerically unstable model - I1a
* showed "Wald chi2(24) = ." in its own real output, from vce(cluster)
* interacting with several coefficients affected by quasi-separation (a
* separate, real data/specification issue - not something this fix
* resolves, only the outreg2 crash it was triggering). Fixed by building
* the addstat() argument list conditionally, omitting any stat whose
* e()-return is missing, instead of assuming all three are always
* available - and omitting the whole addstat() option if every stat in
* it is missing (an empty addstat() may not be valid either). Same fix
* applied to every outreg2 call in this codebase using this addstat()
* pattern.
local addstat_opt ""
if !missing(e(r2_p)) local addstat_opt "R2, e(r2_p)"
if !missing(e(chi2)) {
    if `"`addstat_opt'"' == "" local addstat_opt "Chi2, e(chi2)"
    else local addstat_opt "`addstat_opt', Chi2, e(chi2)"
}
if !missing(e(ll)) {
    if `"`addstat_opt'"' == "" local addstat_opt "Log-likelihood, e(ll)"
    else local addstat_opt "`addstat_opt', Log-likelihood, e(ll)"
}
local addstat_clause ""
if `"`addstat_opt'"' != "" local addstat_clause "addstat(`addstat_opt')"
outreg2 using "`tmp_h2'.doc", replace stats(coef se pval) ///
title("Process H2: Probability Long-Term Sick or Disabled") ///
	ctitle(Disabled/Long-term sick) label side dec(2) noparen ///
	`addstat_clause' ///
	addnote(`"Note: Regression if condition = (${h2_if_condition})"')

capture confirm file "$dir_raw_results/health/H2.doc"
if _rc == 0 shell rm "$dir_raw_results/health/H2.doc"
shell cp "`tmp_h2'.doc" "$dir_raw_results/health/H2.doc"

* Save sample inclusion indicator and predicted probabilities
gen in_sample = e(sample)
predict p

* Save sample for later use (internal validation)
capture quietly save "$dir_reg_data/H2_sample", replace
if _rc != 0 {
    shell rm "$dir_reg_data/H2_sample.dta"
    quietly save "$dir_reg_data/H2_sample", replace
}

* Store model summary statistics
scalar r2_p = e(r2_p)
scalar N_sample = e(N)
scalar chi2 = e(chi2)
scalar ll = e(ll)

* FI adaptation (2026-08-02, tiinasav): record H2's spec/fit summary - see
* the frame setup note near the top of this file. Scalars are captured into
* locals BEFORE switching into the diagreg frame - inside "frame diagreg {"
* a bare scalar name would be ambiguous with that frame's own same-named
* variable (Stata resolves to the variable, not the scalar), so referencing
* the scalars directly there would silently write missing values.
local diagreg_n      = N_sample
local diagreg_fitval = r2_p
local diagreg_chi2   = chi2
local diagreg_ll     = ll
local diagreg_ifcond "${h2_if_condition}"
local diagreg_spec   `"`e(cmdline)'"'
frame diagreg {
    local r = _N + 1
    set obs `r'
    replace process = "H2" in `r'
    replace n = `diagreg_n' in `r'
    replace fit_stat_name = "Pseudo R2" in `r'
    replace fit_stat_value = `diagreg_fitval' in `r'
    replace chi2 = `diagreg_chi2' in `r'
    replace loglik = `diagreg_ll' in `r'
    replace if_condition = `"`diagreg_ifcond'"' in `r'
    replace spec_cmdline = `"`diagreg_spec'"' in `r'
    * FI adaptation (2026-08-03, tiinasav): H2 is a plain probit with no
    * trimmed-VCV eigenvalue check in this file (unlike H1's gologit2) - say
    * so explicitly rather than leaving check_status blank, so
    * 05B_reg_health_summary_FI.do's report doesn't read as "check
    * status unknown/missing" for a model that was never expected to have one.
    replace check_status = "N/A (no VCV eigenvalue check for this model)" in `r'
}

* Store results in Excel

* Store estimates in matrices
matrix b = e(b)
matrix V = e(V)

* Eliminate rows and columns containing zeros (baseline cats)
mata:
	// Call matrices into mata
    V = st_matrix("V")
    b = st_matrix("b")

    // Find which coefficients are nonzero
    keep = (b :!= 0)

	// Eliminate zeros
	b_trimmed = select(b, keep)
    V_trimmed = select(V, keep)
    V_trimmed = select(V_trimmed', keep)'

	// Inspection
	b_trimmed
	V_trimmed

    // Return to Stata
    st_matrix("b_trimmed", b_trimmed')
    st_matrix("V_trimmed", V_trimmed)
	st_matrix("nonzero_b_flag", keep)
end

* Export into Excel
putexcel set "$dir_reg_out/reg_health", sheet("H2") modify
putexcel B2 = matrix(b_trimmed)
putexcel C2 = matrix(V_trimmed)


* Labels
putexcel set "$dir_reg_out/reg_health", sheet("H2") modify

putexcel A1 = "REGRESSOR"
putexcel B1 = "COEFFICIENT"

* Use frame and Mata to extract nice labels from colstripe of e(b)
* FI adaptation (2026-08-02, tiinasav): Mata's fopen(..., "w") inside this
* frame block errors r(602) "file already exists" if temp_labels.txt is
* already on disk (unlike Stata's own save/putexcel, which handle
* "replace" natively) - a real run hit this because an earlier
* interrupted attempt left a stale copy behind (this block's own
* end-of-block cleanup only ever runs AFTER a successful pass, so it
* can't help if an earlier run crashed before reaching it). Clearing it
* here too, before fopen, makes this block resilient to whatever state a
* previous run left on disk.
capture confirm file "$dir_reg_out/temp_labels.txt"
if _rc == 0 shell rm "$dir_reg_out/temp_labels.txt"

frame create temp_frame
frame temp_frame: {

    mata:
		// Import matrices from Stata
		nonzero_b_flag = st_matrix("nonzero_b_flag")'
		stripe = st_matrixcolstripe("e(b)")

		// Extract and variable and category names
		varnames = stripe[.,2]
		varnames_no_bl = select(varnames, nonzero_b_flag :== 1)

		// Create label vector
		labels_no_bl = usubinstr(varnames_no_bl, "1.", "", 1)
		// FI adaptation (2026-09-10, tiinasav): H2's own drgn1 fix - a
		// background audit this session found that entry 372's drgn1 fix
		// (i.drgn1's non-base levels never getting the generic "1."-strip
		// above, so 2.drgn1/3.drgn1/4.drgn1 leaked into Excel unmapped) had
		// only ever been applied to H1's own two Mata blocks in this same
		// file - H2 has its OWN separate Labels block here, which this
		// same gap still existed in until now. Same exact-match regexr,
		// same 00A globals, as every other model.
		labels_no_bl = regexr(labels_no_bl, "^${drgn1_lvl2}\.drgn1$", "${drgn1_lvl2_name}")
		labels_no_bl = regexr(labels_no_bl, "^${drgn1_lvl3}\.drgn1$", "${drgn1_lvl3_name}")
		labels_no_bl = regexr(labels_no_bl, "^${drgn1_lvl4}\.drgn1$", "${drgn1_lvl4_name}")
		labels_no_bl = regexr(labels_no_bl, "^_cons", "Constant")
		labels_no_bl = regexm(labels_no_bl, "^L\.") :* (regexr(labels_no_bl, "^L\.", "") :+ "_L1") :+ (!regexm(labels_no_bl, "^L\.") :* labels_no_bl)
		labels_no_bl = regexm(labels_no_bl, "^1L.") :* (regexr(labels_no_bl, "^1L.", "") :+ "_L1") :+ (!regexm(labels_no_bl, "1L.") :* labels_no_bl)
		labels_no_bl = regexr(labels_no_bl, "_Dgn_L1$", "_Dgn")

		labels_no_bl

		nonzero_labels_structure = "v1"\labels_no_bl

		// Create temp file
		fh = fopen("$dir_reg_out/temp_labels.txt", "w")
		for (i=1; i<=rows(nonzero_labels_structure); i++) {
			fput(fh, nonzero_labels_structure[i])
		}
		fclose(fh)
    end

    * Import cleaned labels into Stata
    import delimited "$dir_reg_out/temp_labels.txt", clear varnames(1) ///
		encoding(utf8)

	gen n = _n

    * Export labels to Excel
	putexcel set "$dir_reg_out/reg_health", sheet("H2") modify

	* Vertical labels
    summarize n, meanonly
	local N = r(max)+1
	forvalue i = 2/`N' {
		local j = `i' - 1
		putexcel A`i' = v1[`j']
	}

	* Horizontal labels
	summarize n, meanonly
	* FI adaptation (2026-09-15, tiinasav): was "r(max) + 1" - off-by-one.
	* The vertical loop above needs its own +1 because it starts at row 2;
	* this one starts at column 1, so the same +1 ran one iteration too many
	* and wrote a blank header cell one column past the last real covariance
	* column. Java then read an unnamed extra column ("Bootstrap validation:
	* blank value name"), and RegressionUtils.bootstrap could not invert the
	* matrix. See CHANGES_TO_CODE.md for the audit of all 14 affected sites.
	local N = r(max)

	forvalues j = 1/`N' {
		local n = `j'+2 // Shift by 2 to start from column C
		local col ""

		while `n' > 0 {
			local rem = mod(`n' - 1, 26)
			local col = char(65 + `rem') + "`col'"
			local n = floor((`n' - 1)/26)
		}

		putexcel `col'1 = v1[`j']
	}

    * Clean up
    * FI adaptation (2026-08-02, tiinasav): a bare/cap "erase" on this
    * exact file halted a real run elsewhere in this file series with r(608)
    * "file ... is read-only" (a stale lock from an earlier interrupted run on
    * this FUSE mount - see CLAUDE.md's Read-Only-Save Workaround). Stata's own
    * erase is subject to the same OS-level read-only block as save/log using
    * and can't clear it; shell rm can, so use that instead.
    capture confirm file "$dir_reg_out/temp_labels.txt"
    if _rc == 0 shell rm "$dir_reg_out/temp_labels.txt"
}

* Export model fit statistics
putexcel set "$dir_reg_out/reg_health", sheet("Gof") modify

putexcel A15 = "H2 -  Long-term sick or disabled", bold
putexcel A17 = "Pseudo R-squared"
putexcel B17 = r2_p
putexcel A18 = "N"
putexcel B18 = N_sample
putexcel E17 = "Chi^2"
putexcel F17 = chi2
putexcel E18 = "Log likelihood"
putexcel F18 = ll

* FI adaptation (2026-12-10, tiinasav): the histogram of the predicted values is
* drawn by 05B from the saved sample file (pred_hist_FI.do), so a report run
* on its own shows a current figure.

* Clean up
drop in_sample p
scalar drop _all
matrix drop _all
frame drop temp_frame

* FI adaptation (2026-08-02, tiinasav): save the accumulated H1/H2 spec/fit
* summary for 11B_regression_summary_FI.do to read - ordinary
* capture+shell rm+retry save (see CLAUDE.md), not postfile/postclose.
capture frame diagreg: quietly save "$dir_reg_data/diag_05_regression_summary_FI.dta", replace
if _rc != 0 {
    shell rm "$dir_reg_data/diag_05_regression_summary_FI.dta"
    frame diagreg: quietly save "$dir_reg_data/diag_05_regression_summary_FI.dta", replace
}

* FI adaptation (2026-09-25, tiinasav): stop the run-time timers (see the
* note after "log using" above) and pass the elapsed seconds to 05B.
timer off 51
quietly timer list
global health_runtime_total = trim(string(r(t51), "%12.1f"))
global health_runtime_h1 = trim(string(r(t52), "%12.1f"))
global health_runtime_h2 = trim(string(r(t53), "%12.1f"))
display "Run time: total ${health_runtime_total} s (H1 ${health_runtime_h1} s, H2 ${health_runtime_h2} s)"

capture log close

* FI adaptation (2026-08-03, tiinasav): auto-generate this script's own
* summary report at the end of every run, same invocation pattern as
* 01_reg_education_FI.do calling 01B_reg_education_summary_FI.do at its own
* end. 05B is also standalone-runnable on its own (see its own
* CONFIGURATION section).
// FI adaptation (2026-12-10, tiinasav): the year-by-year fit diagnostic
// for H1 H2 is run by 05B itself (diag_year_fit_FI.do), so a
// summary run on its own shows a current result.
do "$dir_scripts/05B_reg_health_summary_FI.do"

cap erase "$dir_reg_out/temp.dta"
