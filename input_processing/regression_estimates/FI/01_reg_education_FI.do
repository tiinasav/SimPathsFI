/*******************************************************************************
* PROJECT:  		SimPaths EU
* SECTION:			Education
* OBJECT: 			Final Probit Models
* AUTHORS:			Daria Popova, Justin van de Ven, Ashley Burdett,
*					Aleksandra Kolndrekaj, Tiina Sävilammi
* LAST UPDATE:		December 2026 TS
* COUNTRY: 			Finland
********************************************************************************
* NOTES:
* 		FI adaptation (2026-08-01, tiinasav): ported from
* 		input_processing/regression_estimates/PL/01_reg_education_PL.do.
* 		Two functional changes relative to the PL original:
* 		(1) $dir_input_data now resolves to data_construction/FI's own
* 		$dir_reg_data, since that pipeline's 05_drop_hholds_slice_and_refactoring_FI.do
* 		already produces this exact "${country}_pooled_ipop.dta" file (see
* 		00_master_regression_estimates_FI.do's RESOLVED note);
* 		(2) the region dummy block ("tab drgn1, gen(PL)" + renames +
* 		"global regions") assumed PL's own region category scheme, so it was
* 		replaced with a plain "i.drgn1" (same fix already applied in
* 		data_construction/FI/04_reweight_FI.do for its own region term).
* 		All other blocks (tab/rename chains for deh_c3, deh_c4, dcpst,
* 		les_c3, ydses_c5; spline knots; year dummies; if-conditions;
* 		estimation commands) are a faithful, unchanged structural port - no
* 		re-estimation has been performed since no FI EU-SILC data or Stata
* 		access is available in this environment.
* 		FI adaptation (2026-12-22, tiinasav): E1a, E1b and E2 start at the
* 		school-leaving age of the year (variable edu_min_leave_age, read from
* 		input/FI/scenario_minAgeLeaveEducation.xlsx after the children are
* 		dropped) instead of 16: 16 up to 2020, 17 in 2021 and 18 from 2022,
* 		the extended compulsory education.
*******************************************************************************/

clear all
* FI adaptation (2026-09-25, tiinasav): start time of this script, for the run time
* shown in 01B_reg_education_summary_FI.do's report (computed right before that call).
global rt_start_re01 = clock("`c(current_date)' `c(current_time)'", "DMYhms")
set more off
set mem 200m
set type double
set maxvar 30000

* Set off log
cap log close
* FI adaptation (2026-08-02, tiinasav): "log using ..., replace" hit the same
* FUSE read-only-save problem as save/export delimited/postfile (see
* CLAUDE.md's Read-Only-Save Workaround) - a real run failed here with
* r(608) "file ... is read-only". That convention only listed
* save/export delimited/postfile explicitly, so this command wasn't
* covered yet - applying the same capture+shell rm+retry shape.
capture log using "$dir_reg_log/reg_education.log", replace
if _rc != 0 {
    shell rm "$dir_reg_log/reg_education.log"
    log using "$dir_reg_log/reg_education.log", replace
}

* FI adaptation (2026-08-02, tiinasav): accumulates one row per model spec
* (E1a/E1b/E2a) into an in-memory frame, for 11B_regression_summary_FI.do's
* HTML report - lets the user confirm each model's own N/fit-stats/sample
* if-condition/regressor list after a real run, without opening every
* reg_*_FI.xlsx by hand. Uses a frame rather than postfile/post/postclose -
* this pipeline already found postfile unreliable on this FUSE mount (see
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
    * 01B_reg_education_summary_FI.do's own summary report - persist the
    * VCV eigenvalue stability-check results each model below already
    * computes and displays (max eigenvalue, min/max ratio), so the report
    * can show them without re-running anything. No new computation.
    gen double stability_max_eig = .
    gen double stability_min_ratio = .
    * FI adaptation (2026-08-06, tiinasav): PASS/FAIL/WARN status column, at
    * the user's request - mirrors 05_reg_health_FI.do's/07_reg_retirement_FI.do's
    * own check_status. Persisted (with an immediate re-save) right after
    * each model's stability values are computed, before either
    * exit-triggering check runs, so a FAILING run still shows here instead
    * of leaving the frame's row for that model empty and never saved.
    gen str64 check_status = ""
}


/********************************* SET EXCEL FILE *****************************/

* Info sheet
putexcel set "$dir_reg_out/reg_education", sheet("Info") replace
putexcel A1 = "Description:", bold
putexcel B1 = "Model parameters governing projection of education status"

putexcel A2 = "Authors:", bold
putexcel B2 = "Ashley Burdett, Aleksandra Kolndrekaj"
putexcel A3 = "Last edit:", bold
putexcel B3 = "12 Jan 2016 AB"

putexcel A5 = "Process:", bold
putexcel B5 = "Description:", bold
putexcel A6 = "E1a"
putexcel B6 = "Probit regression estimates of exiting education"
putexcel A7 = "E1b"
putexcel B7 = "Probit regression estimates of returning to education"
putexcel A8 = "E2"
// FI adaptation (2026-12-22, tiinasav): B8 and B9 name the yearly
// school-leaving age instead of 16+.
putexcel B8 = "Generalized ordered logit regression estimates of education attainment - individuals at or above the school-leaving age of the year (16 up to 2020, 17 in 2021, 18 from 2022; scenario_minAgeLeaveEducation.xlsx) exiting education in t."
putexcel A9 = "E2a_raw"
putexcel B9 = "Raw generalized ordered logit regression estimates of education attainment - individuals at or above the school-leaving age of the year exiting education. Useful for the 'Gologit predictor' file."

putexcel A11 = "Notes:", bold
* FI adaptation (2026-08-01, tiinasav): replaced PL's own region-code note
* (PL4/PL5/PL6/PL10) with a description of FI's own drgn1 groups - see point
* below in REGION DUMMIES for the corresponding regression-side change.
putexcel B11 = "Regions: drgn1 groups Finland into 3 time-consistent NUTS2-based groups - see data_construction/FI/02_create_variables_FI.do for definitions."


putexcel set "$dir_reg_out/reg_education", sheet("Gof") modify
putexcel A1 = "Goodness of fit", bold


/********************************* PREPARE DATA *******************************/

* Load data
* FI adaptation (2026-08-01, tiinasav): dir_input_data resolves to
* data_construction/FI's own $dir_reg_data - that pipeline's own
* 05_drop_hholds_slice_and_refactoring_FI.do produces this exact file (see
* 00_master_regression_estimates_FI.do's RESOLVED note).
use "$dir_input_data/${country}_pooled_ipop.dta", clear
// FI adaptation (2026-12-21, tiinasav): estimation years only, survey years
// first_sim_year - 1 to last_sim_year (00A, program re_estimation_years).
re_estimation_years

* Ensure missing is missing
// FI adaptation (2026-12-21, tiinasav): les_c4 added. E1a, E1b and E2 select
// on les_c4 and l.les_c4, and an unrecoded -9 would pass "!= 2" and "!= 4".
// No effect on the current data (03 drops adults with les_c4 == -9).
recode ded dgn dag der dagsq drgn1 stm deh_c3 deh_c4 les_c3 les_c4 ydses_c5 (-9 = .)

* Set data
xtset idperson swv
sort idperson swv

* Remove children
drop if dag < 15

// FI adaptation (2026-12-22, tiinasav): yearly school-leaving age for the
// E1a, E1b and E2 sample conditions (00A). Compulsory education was extended
// to age 18 for those born in 2005 or later (Oppivelvollisuuslaki 1214/2020,
// in force 1 Aug 2021), so the first age at which a person may leave
// education is 16 up to 2020, 17 in 2021 and 18 from 2022. The ages come
// from the sheet Min_age_leave_education (Year, Value) of
// input/FI/scenario_minAgeLeaveEducation.xlsx, which Java is to read for the
// same limit (TODO.md). They are looked up by the interview year stm, the
// year dag refers to, as 02 does for the pension age; a row without stm
// uses swv. A year before the sheet's first year takes the first year's age
// and a year after its last year the last year's age, as Java's
// Parameters.extendValueTimeSeries does for a series that is flat at both
// ends. This block must stay before stm is centred on 2000 below.
local missing_globals ""
if "${dir_input_cc}" == ""     local missing_globals "`missing_globals' dir_input_cc"
if "${age_leave_school}" == "" local missing_globals "`missing_globals' age_leave_school"
if `"`missing_globals'"' != "" {
    display as error "01_reg_education_FI.do: missing global(s):`missing_globals' - define them in 00A_master_conditions_FI.do."
    exit 198
}
local mle_xlsx "${dir_input_cc}/scenario_minAgeLeaveEducation.xlsx"
capture confirm file "`mle_xlsx'"
if _rc != 0 {
    display as error "01_reg_education_FI.do: `mle_xlsx' not found - it gives the school-leaving age for the E1a, E1b and E2 samples."
    exit 601
}
// Read the sheet into a local "<year> <age> ..." and restore the data before
// using it.
local mle_list ""
preserve
    import excel "`mle_xlsx'", sheet("Min_age_leave_education") firstrow case(lower) clear
    capture confirm numeric variable year value
    if _rc != 0 {
        display as error "`mle_xlsx', sheet Min_age_leave_education: expected numeric columns Year and Value."
        exit 198
    }
    drop if missing(year)
    capture assert !missing(value) & value == int(value) & inrange(value, 10, 25)
    if _rc != 0 {
        display as error "`mle_xlsx', sheet Min_age_leave_education: every Value must be a whole age between 10 and 25."
        exit 198
    }
    capture isid year
    if _rc != 0 {
        display as error "`mle_xlsx', sheet Min_age_leave_education: a year appears more than once."
        exit 459
    }
    sort year
    local mle_y0 = year[1]
    local mle_y1 = year[_N]
    local mle_a0 = value[1]
    local mle_a1 = value[_N]
    forvalues i = 1/`=_N' {
        local mle_list "`mle_list' `=year[`i']' `=value[`i']'"
    }
restore
gen int mle_year = cond(!missing(stm), stm, swv)
gen byte edu_min_leave_age = .
local mle_n : word count `mle_list'
forvalues i = 1(2)`mle_n' {
    local mle_yr  : word `i' of `mle_list'
    local mle_age : word `=`i'+1' of `mle_list'
    quietly replace edu_min_leave_age = `mle_age' if mle_year == `mle_yr'
}
quietly replace edu_min_leave_age = `mle_a0' if mle_year < `mle_y0'
quietly replace edu_min_leave_age = `mle_a1' if mle_year > `mle_y1' & !missing(mle_year)
lab var edu_min_leave_age "Minimum age to leave education in the interview year"
// A row with an age but no school-leaving age would silently fall out of
// the samples ("dag >= ." is false), so stop instead: its year is missing
// or falls in a gap of the sheet.
quietly count if !missing(dag) & missing(edu_min_leave_age)
if r(N) > 0 {
    display as error "01_reg_education_FI.do: `r(N)' rows with an age have no school-leaving age - their interview year is missing or not in `mle_xlsx'."
    tab mle_year if !missing(dag) & missing(edu_min_leave_age), missing
    exit 459
}
drop mle_year
display as text "School-leaving age from `mle_xlsx' (years `mle_y0'-`mle_y1'), by interview year:"
tab stm edu_min_leave_age if !missing(dag)
display as text "Persons aged ${age_leave_school} or more but under the year's school-leaving age, by interview year and age (left out of the E1a, E1b and E2 samples):"
tab stm dag if dag >= ${age_leave_school} & dag < edu_min_leave_age & !missing(dag)


* Adjust variables

* Create student flag
cap gen Dst = .
replace Dst = 0 if les_c3 !=2
replace Dst = 1 if les_c3 == 2
replace Dst = . if les_c3 == .

* Centering age
gen Dag_c = dag - 23
gen Dag_c_sq = Dag_c * Dag_c

* Age transformtions

* Knots
gen Dag_knot17 = max(0, dag - 17)
gen Dag_knot23 = max(0, dag - 23)
gen Dag_knot26 = max(0, dag - 26)

* Age linear spline
gen Dag_post25 = (dag > 25) * (dag - 25)

* Age quadratic spline
gen Dag_post21 = (dag > 21) * (dag - 21)
gen Dag_post18_sq = (dag > 18) * (dag - 18) * (dag - 18)
gen Dag_post21_sq = (dag > 21) * (dag - 21) * (dag - 21)
gen Dag_post25_sq = (dag > 25) * (dag - 25) * (dag - 25)
gen Dag_post26_sq = (dag > 26) * (dag - 26) * (dag - 26)

* Age cubic spline
mkspline rcs = dag, cubic knots(18 21 23 26)

* Time transformations
* Year centered around 2000 (- helps to avoid invertability issue)
replace stm = stm - 2000
fre stm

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

* Year linear spline
gen year_post2020 = (stm > 20) * (stm - 20)

* 2022-2023
gen y2223 = (stm == 22 | stm == 23)

gen Post2020 = (stm >= 20)

gen Post2020_trend = max(0, stm - 20)

* Recode educational attianment ascending
recode deh_c3 (1 = 3) (3 = 1), gen(deh_c3_recoded)

* Labelling and formatting variables
label def jbf 1 "Employed" 2 "Student" 3 "Not Employed"
label def gdr 1  "Male" 0 "Female"
label def yn	1 "Yes" 0 "No"
label def hht 1 "Couples with No Children" 2 "Couples with Children" ///
				3 "Single with No Children" 4 "Single with Children"
lab def deh_c3_recoded 1 "Low" 2 "Medium" 3 "High"

label val dgn gdr
label val les_c3 jbf
label val ded yn
label val dhhtp_c4 hht
label val deh_c3_recoded deh_c3_recoded

label var dgn "Gender"
label var dag "Age"
label var dagsq "Age Squared"
label var drgn1 "Region"
label var stm "Year"
label var les_c3 "Employment Status: 3 Category"
label var deh_c3 "Educational Attainment: 3 Category"
label var deh_c4 "Educational Attainment: 4 Category"
label var dhhtp_c4 "Household Type: 4 Category"
label var dnc "Number of Children in Household"
label var dnc02 "Number of Children aged 0-2 in Household"

* Alter names and create dummies for automatic labelling
gen Dgn = dgn

gen Dag = dag

gen Dag_sq = dagsq

* FI adaptation (2026-08-01, tiinasav): PL's manual "tab drgn1, gen(PL)" +
* rename chain assumed PL's own region category scheme (5 categories in a
* specific order). FI's drgn1 has its own categories (see
* data_construction/FI/02_create_variables_FI.do's REGION section), so this
* uses "i.drgn1" directly and lets Stata pick its own valid base category -
* the same fix already applied in data_construction/FI/04_reweight_FI.do.
* FI adaptation (2026-09-04, tiinasav): drgn1 restored to 4 NUTS2012 groups,
* numbered to match EUROMOD's own donor-file region variable - was 3
* (FI1B+FI1C merged) at the time the note above was first written.
global regions "i.drgn1"

tab deh_c3, gen(Deh_c3_)
rename Deh_c3_1 Deh_c3_High
rename Deh_c3_3 Deh_c3_Low

tab deh_c4, gen(Deh_c4_)
rename Deh_c4_1 Deh_c4_Na
rename Deh_c4_2 Deh_c4_High
rename Deh_c4_3 Deh_c4_Medium
rename Deh_c4_4 Deh_c4_Low

gen Deh_c4_Na_L1 = l.Deh_c4_Na
gen Deh_c4_High_L1 = l.Deh_c4_High
gen Deh_c4_Medium_L1 = l.Deh_c4_Medium
gen Deh_c4_Low_L1 = l.Deh_c4_Low

gen Ded_L1 = l.ded

tab dcpst, gen(Dcpst_)
rename Dcpst_1 Dcpst_Partnered
rename Dcpst_2 Dcpst_Single

tab les_c3, gen(Les_c3_)
rename Les_c3_1 Les_c3_Employed
rename Les_c3_2 Les_c3_Student
rename Les_c3_3 Les_c3_NotEmployed

tab ydses_c5, gen(Ydses_c5_Q)

gen Ydses_c5_Q2_L1 = l.Ydses_c5_Q2
gen Ydses_c5_Q3_L1 = l.Ydses_c5_Q3
gen Ydses_c5_Q4_L1 = l.Ydses_c5_Q4
gen Ydses_c5_Q5_L1 = l.Ydses_c5_Q5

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


/********************************** ESTIMATION ********************************/

/****************** E1a: PROBABILITY OF REMAINING IN EDUCATION ****************/

xtset idperson swv

// FI adaptation (2026-12-22, tiinasav): the yearly school-leaving age
// edu_min_leave_age (see above) replaces 16, as in the E1a condition.
fre Dst if (dag >= edu_min_leave_age & dag <= 29)

* Estimation
// FI adaptation (2026-10-01, tiinasav): added Y2020 (COVID years; 2021 is also
// the EU-SILC register-based activity status break) at the user's request -
// SimPathsEU's original convention (still in EL/HU/IT and in PL before its
// 2026-01 re-estimation, which dropped them without a documented reason).
// Java already knows Y2020/Y2021 (Person.DoublesVariables). See TODO.md.
// FI adaptation (2026-10-02, tiinasav): removed Y2022 and Y2023 at the user's
// request - added by PL's 2026-01 re-estimation with no documented reason. In
// FI they would also absorb the extension of compulsory education (from
// autumn 2021) into dummies that are zero in projection years; whether 2022-
// 2023 deviate from the trend is now checked with diag_year_fit_FI.do.
probit Dst i.Dgn Dag Dag_knot17 Dag_knot23 Dag_knot26 Ded_L1  ///
	l.Ydses_c5_Q2 l.Ydses_c5_Q3 l.Ydses_c5_Q4 l.Ydses_c5_Q5 $regions ///
	Year_transformed Y2020 Y2021 if ${e1a_if_condition} ///
	[pw=dwt], vce(robust)

* Save raw results
matrix results = r(table)
matrix results = results[1..6,1...]'

putexcel set "$dir_raw_results/education/education", sheet("Process E1a") ///
	replace
putexcel A3 = matrix(results), names nformat(number_d2)
putexcel J4 = matrix(e(V))

* FI adaptation (2026-08-02, tiinasav): outreg2 hit the same FUSE
* read-only-save problem as save/export delimited/postfile/log using (see
* CLAUDE.md's Read-Only-Save Workaround) - but on its OWN internal
* same-basename .txt working file, not the .doc named below (a real run
* failed with r(608) "file .../E1a.txt is read-only" even though this call
* only names "E1a.doc"). outreg2 doesn't expose a capture-then-retry hook
* the way save/log do.
* FI adaptation (2026-08-02, tiinasav): pre-emptively shell rm-ing the
* target before the call (the fix above) did NOT resolve this - it
* recurred on a fresh, confirmed-pulled run. This matches a failure mode
* already diagnosed elsewhere in this codebase (CHANGES_TO_CODE.md's
* postclose saga): this FUSE mount can re-lock a file immediately after a
* first write closes it, blocking a second write to the same path within
* one session. outreg2 evidently writes its own E1a.txt more than once
* per call (draft pass, then final pass) - the second write hits a file
* outreg2 itself just created moments earlier in the SAME call, so
* clearing it beforehand can't help. Fix: let outreg2 write to a LOCAL
* (non-FUSE) /tmp path instead, where repeated writes in one session are
* not affected, then copy only the finished .doc across to the real
* destination afterward - a single write to that path, which the
* established shell rm/retry pattern already handles.
local tmp_e1a "/tmp/simpathsfi_outreg2_E1a"
capture confirm file "`tmp_e1a'.doc"
if _rc == 0 shell rm "`tmp_e1a'.doc"
capture confirm file "`tmp_e1a'.txt"
if _rc == 0 shell rm "`tmp_e1a'.txt"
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
outreg2 using "`tmp_e1a'.doc", replace stats(coef se pval) ///
title("Process E1a: Probability Remaining In Education") ///
	ctitle(Continuing student) label side dec(2) noparen ///
	`addstat_clause' ///
	addnote(`"Note: Regression if condition = (${e1a_if_condition})"')

capture confirm file "$dir_raw_results/education/E1a.doc"
if _rc == 0 shell rm "$dir_raw_results/education/E1a.doc"
shell cp "`tmp_e1a'.doc" "$dir_raw_results/education/E1a.doc"

* Save sample inclusion indicator and predicted probabilities
gen in_sample = e(sample)
predict p

* Save sample estimate validation
capture quietly save "$dir_reg_data/E1a_sample", replace
if _rc != 0 {
    shell rm "$dir_reg_data/E1a_sample.dta"
    quietly save "$dir_reg_data/E1a_sample", replace
}

* Store model summary statistics
scalar r2_p = e(r2_p)
scalar N_sample = e(N)
scalar chi2 = e(chi2)
scalar ll = e(ll)

* FI adaptation (2026-08-02, tiinasav): record E1a's spec/fit summary - see
* the frame setup note near the top of this file. Scalars are captured into
* locals BEFORE switching into the diagreg frame - inside "frame diagreg {"
* a bare scalar name would be ambiguous with that frame's own same-named
* variable (Stata resolves to the variable, not the scalar), so referencing
* the scalars directly there would silently write missing values.
local diagreg_n      = N_sample
local diagreg_fitval = r2_p
local diagreg_chi2   = chi2
local diagreg_ll     = ll
local diagreg_ifcond "${e1a_if_condition}"
local diagreg_spec   `"`e(cmdline)'"'
frame diagreg {
    local r = _N + 1
    set obs `r'
    replace process = "E1a" in `r'
    replace n = `diagreg_n' in `r'
    replace fit_stat_name = "Pseudo R2" in `r'
    replace fit_stat_value = `diagreg_fitval' in `r'
    replace chi2 = `diagreg_chi2' in `r'
    replace loglik = `diagreg_ll' in `r'
    replace if_condition = `"`diagreg_ifcond'"' in `r'
    replace spec_cmdline = `"`diagreg_spec'"' in `r'
}


* Save estimates for use in SimPaths

* Store estimates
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

* Eigenvalue tests for var-cov invertablility in SimPaths
* FI adaptation (2026-09-09, tiinasav): a zero (or near-zero, after
* listwise deletion of missing lagged/interaction regressors) cell in an
* interaction term or a threshold-varying category is a common root cause
* of the exact/near-exact singularity this eigenvalue check screens for -
* see H1's own Ded_Dgn/Dhe_Fair_L1 incident in CHANGES_TO_CODE.md for a
* worked diagnosis. A "tab <outcome> <interaction/category> if <sample
* condition>, missing" run right before the estimation command is the
* fastest way to confirm/rule this out before the eigenvalue ratio itself
* forces an exit(506).
matrix symeigen X lambda = V_trimmed

scalar max_eig = lambda[1,1]

scalar min_ratio = lambda[1, colsof(lambda)] / max_eig

* FI adaptation (2026-08-06, tiinasav): persist E1a's stability scalars and
* a "PASS" check_status IMMEDIATELY, before either exit-triggering check
* below runs, at the user's request - mirrors the same fix already applied
* to H1 (05_reg_health_FI.do) and R1a/R1b (07_reg_retirement_FI.do, task
* "Verify R1a/R1b age-centering fix resolves VCV ill-conditioning"):
* previously these were only written AFTER both checks passed, so a
* FAILING run left this frame's row empty and the frame was never saved to
* disk at all (exit halts the do-file before reaching the final save).
local diagreg_maxeig    = max_eig
local diagreg_minratio  = min_ratio
frame diagreg {
    replace stability_max_eig   = `diagreg_maxeig'   in `=_N'
    replace stability_min_ratio = `diagreg_minratio' in `=_N'
    replace check_status        = "PASS"             in `=_N'
}
capture frame diagreg: quietly save "$dir_reg_data/diag_01_regression_summary_FI.dta", replace
if _rc != 0 {
    shell rm "$dir_reg_data/diag_01_regression_summary_FI.dta"
    frame diagreg: quietly save "$dir_reg_data/diag_01_regression_summary_FI.dta", replace
}

* FI adaptation (2026-08-06, tiinasav): both checks below gated by
* education_debug_mode, at the user's request - mirrors health_debug_mode's
* own existing WARN-vs-hard-stop pattern in 05_reg_health_FI.do. 1 (debug,
* current default) downgrades a failing check to a warning and lets E1a
* continue; 0 (production) keeps the original hard stop.
* Outcome of max eigenvalue test
// FI adaptation (2026-10-05, tiinasav): tolerance from 00A (vcv_eig_tol, shared with the labour supply script 1) - was 1.0e-12 here.
if max_eig < $vcv_eig_tol {
    if ${education_debug_mode} == 1 {
        display as error "WARNING: Maximum eigenvalue is too small (`max_eig') - education_debug_mode, not halting."
        display as error "The Variance-Covariance matrix is likely singular."
        frame diagreg {
            replace check_status = "WARN: near-singular (max eigenvalue < $vcv_eig_tol) - debug mode, not halted" in `=_N'
        }
        capture frame diagreg: quietly save "$dir_reg_data/diag_01_regression_summary_FI.dta", replace
        if _rc != 0 {
            shell rm "$dir_reg_data/diag_01_regression_summary_FI.dta"
            frame diagreg: quietly save "$dir_reg_data/diag_01_regression_summary_FI.dta", replace
        }
    }
    else {
        display as error "CRITICAL ERROR: Maximum eigenvalue is too small (`max_eig')."
        display as error "The Variance-Covariance matrix is likely singular."
        frame diagreg {
            replace check_status = "FAIL: near-singular (max eigenvalue < $vcv_eig_tol)" in `=_N'
        }
        capture frame diagreg: quietly save "$dir_reg_data/diag_01_regression_summary_FI.dta", replace
        if _rc != 0 {
            shell rm "$dir_reg_data/diag_01_regression_summary_FI.dta"
            frame diagreg: quietly save "$dir_reg_data/diag_01_regression_summary_FI.dta", replace
        }
        exit 999
    }
}

display "Stability Check Passed: Max Eigenvalue is " max_eig

* Outcome of eigenvalue ratio test
// FI adaptation (2026-10-05, tiinasav): tolerance from 00A (vcv_eig_tol, shared with the labour supply script 1) - was 1.0e-12 here.
if min_ratio < $vcv_eig_tol {
    if ${education_debug_mode} == 1 {
        display as error "WARNING: Matrix is ill-conditioned (education_debug_mode - not halting). Min/Max ratio: " min_ratio
        frame diagreg {
            replace check_status = "WARN: ill-conditioned (min/max ratio < $vcv_eig_tol) - debug mode, not halted" in `=_N'
        }
        capture frame diagreg: quietly save "$dir_reg_data/diag_01_regression_summary_FI.dta", replace
        if _rc != 0 {
            shell rm "$dir_reg_data/diag_01_regression_summary_FI.dta"
            frame diagreg: quietly save "$dir_reg_data/diag_01_regression_summary_FI.dta", replace
        }
    }
    else {
        display as error "Matrix is ill-conditioned. Min/Max ratio: " min_ratio
        frame diagreg {
            replace check_status = "FAIL: ill-conditioned (min/max ratio < $vcv_eig_tol)" in `=_N'
        }
        capture frame diagreg: quietly save "$dir_reg_data/diag_01_regression_summary_FI.dta", replace
        if _rc != 0 {
            shell rm "$dir_reg_data/diag_01_regression_summary_FI.dta"
            frame diagreg: quietly save "$dir_reg_data/diag_01_regression_summary_FI.dta", replace
        }
        exit 506
    }
}

display "Stability Check Passed. Min/Max ratio: " min_ratio

* Export into Excel
putexcel set "$dir_reg_out/reg_education", sheet("E1a") modify
putexcel B2 = matrix(b_trimmed)
putexcel C2 = matrix(V_trimmed)


* Labels
preserve
putexcel set "$dir_reg_out/reg_education", sheet("E1a") modify

putexcel A1 = "REGRESSOR"
putexcel B1 = "COEFFICIENT"

* FI adaptation (2026-08-02, tiinasav): Mata's fopen(..., "w") below errors
* r(602) "file already exists" if temp_labels.txt is already on disk (unlike
* Stata's own save/putexcel, which handle "replace" natively) - a real run
* hit this because an earlier interrupted attempt left a stale copy behind
* (this file's own end-of-block cleanup only ever runs AFTER a successful
* pass, so it can't help if an earlier run crashed before reaching it).
* Clearing it here too, before fopen, makes this block resilient to
* whatever state a previous run left on disk.
capture confirm file "$dir_reg_out/temp_labels.txt"
if _rc == 0 shell rm "$dir_reg_out/temp_labels.txt"

* Use frame and Mata to extract nice labels from colstripe of e(b)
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
		labels_no_bl = regexr(labels_no_bl, "^_cons", "Constant")
		labels_no_bl = regexm(labels_no_bl, "^L\.") :* (regexr(labels_no_bl, "^L\.", "") :+ "_L1") :+ (!regexm(labels_no_bl, "^L\.") :* labels_no_bl)
		labels_no_bl = regexm(labels_no_bl, "^1L.") :* (regexr(labels_no_bl, "^1L.", "") :+ "_L1") :+ (!regexm(labels_no_bl, "1L.") :* labels_no_bl)

		// FI adaptation (2026-09-09, tiinasav): $regions ("i.drgn1", a raw
		// 4-level factor variable) is not caught by the generic "1."
		// stripping above, which only ever removes a level-1 prefix - so
		// levels 2/3/4 need their own explicit map to the Java-compatible
		// FI1B/FI1C/FI1D dummy names, exactly as already fixed in
		// 05_reg_health_FI.do (H1) and 08_reg_wages_FI.do (wages) - see
		// CHANGES_TO_CODE.md for the audit that found this same gap here.
		labels_no_bl = regexr(labels_no_bl, "^${drgn1_lvl2}\.drgn1$", "${drgn1_lvl2_name}")
		labels_no_bl = regexr(labels_no_bl, "^${drgn1_lvl3}\.drgn1$", "${drgn1_lvl3_name}")
		labels_no_bl = regexr(labels_no_bl, "^${drgn1_lvl4}\.drgn1$", "${drgn1_lvl4_name}")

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
    putexcel set "$dir_reg_out/reg_education", sheet("E1a") modify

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
    * FI adaptation (2026-08-02, tiinasav): this bare "erase" (no cap prefix)
    * halted a real run with r(608) "file ... is read-only" - a stale lock
    * from an earlier interrupted run on this FUSE mount (see CLAUDE.md's
    * Read-Only-Save Workaround). Stata's own erase is subject to the same
    * OS-level read-only block as save/log using and can't clear it;
    * shell rm can, so use that instead (matches the fix already applied to
    * outreg2's own internal file elsewhere in this file).
    capture confirm file "$dir_reg_out/temp_labels.txt"
    if _rc == 0 shell rm "$dir_reg_out/temp_labels.txt"
}

restore

* Export model fit statistics
putexcel set "$dir_reg_out/reg_education", sheet("Gof") modify

putexcel A3 = "E1a - Leaving education", bold

putexcel A5 = "Pseudo R-squared"
putexcel B5 = r2_p
putexcel A6 = "N"
putexcel B6 = N_sample
putexcel E5 = "Chi^2"
putexcel F5 = chi2
putexcel E6 = "Log likelihood"
putexcel F6 = ll

* FI adaptation (2026-12-10, tiinasav): the histogram of the predicted values is
* drawn by 01B from the saved sample file (pred_hist_FI.do), so a report run
* on its own shows a current figure.

* Clean up
drop in_sample p
scalar drop _all
matrix drop _all
frame drop temp_frame


/****************** E1b: PROBABILITY OF RETURNING TO EDUCATION ****************/


xtset idperson swv

// FI adaptation (2026-12-22, tiinasav): the yearly school-leaving age
// edu_min_leave_age replaces 16, as in the E1b condition.
fre der if (dag >= edu_min_leave_age & l.les_c4 != 4 & l.les_c4 != 2)
replace der = . if der == -9

* Estimation
// FI adaptation (2026-10-01, tiinasav): added Y2020 (COVID years; 2021 is also
// the EU-SILC register-based activity status break) at the user's request -
// SimPathsEU's original convention (still in EL/HU/IT and in PL before its
// 2026-01 re-estimation, which dropped them without a documented reason).
// Java already knows Y2020/Y2021 (Person.DoublesVariables). See TODO.md.
probit der i.Dgn Dag Dag_sq li.Dcpst_Partnered li.Deh_c4_High ///
	 li.Deh_c4_Low li.Les_c3_NotEmployed li.Les_c3_Employed l.Dnc l.Dnc02 ///
	 $regions Year_transformed Year_transformed_sq Y2020 Y2021 if ///
	 ${e1b_if_condition} [pw=dwt], vce(robust)

* Save raw results
matrix results = r(table)
matrix results = results[1..6,1...]'

putexcel set "$dir_raw_results/education/education", sheet("Process E1b") ///
	modify
putexcel A3 = matrix(results), names nformat(number_d2)
putexcel J4 = matrix(e(V))

* FI adaptation (2026-08-02, tiinasav): see E1a's own note above on why
* outreg2 writes to a local /tmp path first, then gets copied to the real
* destination - pre-emptively clearing the real destination's own .txt
* companion was not enough (outreg2 re-writes it a second time within the
* same call, re-triggering the FUSE lock before the call even finishes).
local tmp_e1b "/tmp/simpathsfi_outreg2_E1b"
capture confirm file "`tmp_e1b'.doc"
if _rc == 0 shell rm "`tmp_e1b'.doc"
capture confirm file "`tmp_e1b'.txt"
if _rc == 0 shell rm "`tmp_e1b'.txt"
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
// FI adaptation (2026-12-22, tiinasav): the addnote global is written with
// the opening brace after the dollar sign, as for E1a and E2a. PL writes it
// without that brace, so its closing brace was printed into the note.
outreg2 using "`tmp_e1b'.doc", replace stats(coef se pval) ///
title("Process E1b: Probability Returning To Education") ///
	ctitle(Returning student) label side dec(2) noparen ///
	`addstat_clause' ///
	addnote(`"Note: Regression if condition = (${e1b_if_condition})"')

capture confirm file "$dir_raw_results/education/E1b.doc"
if _rc == 0 shell rm "$dir_raw_results/education/E1b.doc"
shell cp "`tmp_e1b'.doc" "$dir_raw_results/education/E1b.doc"


* Save sample inclusion indicator and predicted probabilities
gen in_sample = e(sample)
predict p

* Save sample for later use (internal validation)
capture quietly save "$dir_reg_data/E1b_sample", replace
if _rc != 0 {
    shell rm "$dir_reg_data/E1b_sample.dta"
    quietly save "$dir_reg_data/E1b_sample", replace
}

* Store model summary statistics
scalar r2_p = e(r2_p)
scalar N_sample = e(N)
scalar chi2 = e(chi2)
scalar ll = e(ll)

* FI adaptation (2026-08-02, tiinasav): record E1b's spec/fit summary - see
* the frame setup note near the top of this file.
local diagreg_n      = N_sample
local diagreg_fitval = r2_p
local diagreg_chi2   = chi2
local diagreg_ll     = ll
local diagreg_ifcond "${e1b_if_condition}"
local diagreg_spec   `"`e(cmdline)'"'
frame diagreg {
    local r = _N + 1
    set obs `r'
    replace process = "E1b" in `r'
    replace n = `diagreg_n' in `r'
    replace fit_stat_name = "Pseudo R2" in `r'
    replace fit_stat_value = `diagreg_fitval' in `r'
    replace chi2 = `diagreg_chi2' in `r'
    replace loglik = `diagreg_ll' in `r'
    replace if_condition = `"`diagreg_ifcond'"' in `r'
    replace spec_cmdline = `"`diagreg_spec'"' in `r'
}

* Prepare to store results in Excel

* Eliminate rows and columns containing zeros (baseline cats)
matrix b = e(b)
matrix V = e(V)


mata:
    V = st_matrix("V")
    b = st_matrix("b")

    // Find which coefficients are nonzero
    keep = (b :!= 0)

	// Eliminate zeros
	b_trimmed = select(b, keep)
    V_trimmed = select(V, keep)
    V_trimmed = select(V_trimmed', keep)'

	b_trimmed
	V_trimmed

    // Return to Stata
    st_matrix("b_trimmed", b_trimmed')
    st_matrix("V_trimmed", V_trimmed)
	st_matrix("nonzero_b_flag", keep)
end

* Eigenvalue tests for var-cov invertablility in SimPaths
* FI adaptation (2026-09-09, tiinasav): a zero (or near-zero, after
* listwise deletion of missing lagged/interaction regressors) cell in an
* interaction term or a threshold-varying category is a common root cause
* of the exact/near-exact singularity this eigenvalue check screens for -
* see H1's own Ded_Dgn/Dhe_Fair_L1 incident in CHANGES_TO_CODE.md for a
* worked diagnosis. A "tab <outcome> <interaction/category> if <sample
* condition>, missing" run right before the estimation command is the
* fastest way to confirm/rule this out before the eigenvalue ratio itself
* forces an exit(506).
matrix symeigen X lambda = V_trimmed

scalar max_eig = lambda[1,1]

scalar min_ratio = lambda[1, colsof(lambda)] / max_eig

* FI adaptation (2026-08-06, tiinasav): persist E1b's stability scalars and
* a "PASS" check_status IMMEDIATELY, before either exit-triggering check
* below runs - see E1a's own identical note above for the full rationale.
local diagreg_maxeig    = max_eig
local diagreg_minratio  = min_ratio
frame diagreg {
    replace stability_max_eig   = `diagreg_maxeig'   in `=_N'
    replace stability_min_ratio = `diagreg_minratio' in `=_N'
    replace check_status        = "PASS"             in `=_N'
}
capture frame diagreg: quietly save "$dir_reg_data/diag_01_regression_summary_FI.dta", replace
if _rc != 0 {
    shell rm "$dir_reg_data/diag_01_regression_summary_FI.dta"
    frame diagreg: quietly save "$dir_reg_data/diag_01_regression_summary_FI.dta", replace
}

* FI adaptation (2026-08-06, tiinasav): both checks below gated by
* education_debug_mode - see E1a's own identical note above.
* Outcome of max eigenvalue test
// FI adaptation (2026-10-05, tiinasav): tolerance from 00A (vcv_eig_tol, shared with the labour supply script 1) - was 1.0e-12 here.
if max_eig < $vcv_eig_tol {
    if ${education_debug_mode} == 1 {
        display as error "WARNING: Maximum eigenvalue is too small (`max_eig') - education_debug_mode, not halting."
        display as error "The Variance-Covariance matrix is likely singular."
        frame diagreg {
            replace check_status = "WARN: near-singular (max eigenvalue < $vcv_eig_tol) - debug mode, not halted" in `=_N'
        }
        capture frame diagreg: quietly save "$dir_reg_data/diag_01_regression_summary_FI.dta", replace
        if _rc != 0 {
            shell rm "$dir_reg_data/diag_01_regression_summary_FI.dta"
            frame diagreg: quietly save "$dir_reg_data/diag_01_regression_summary_FI.dta", replace
        }
    }
    else {
        display as error "CRITICAL ERROR: Maximum eigenvalue is too small (`max_eig')."
        display as error "The Variance-Covariance matrix is likely singular."
        frame diagreg {
            replace check_status = "FAIL: near-singular (max eigenvalue < $vcv_eig_tol)" in `=_N'
        }
        capture frame diagreg: quietly save "$dir_reg_data/diag_01_regression_summary_FI.dta", replace
        if _rc != 0 {
            shell rm "$dir_reg_data/diag_01_regression_summary_FI.dta"
            frame diagreg: quietly save "$dir_reg_data/diag_01_regression_summary_FI.dta", replace
        }
        exit 999
    }
}

display "Stability Check Passed: Max Eigenvalue is " max_eig

* Outcome of eigenvalue ratio test
// FI adaptation (2026-10-05, tiinasav): tolerance from 00A (vcv_eig_tol, shared with the labour supply script 1) - was 1.0e-12 here.
if min_ratio < $vcv_eig_tol {
    if ${education_debug_mode} == 1 {
        display as error "WARNING: Matrix is ill-conditioned (education_debug_mode - not halting). Min/Max ratio: " min_ratio
        frame diagreg {
            replace check_status = "WARN: ill-conditioned (min/max ratio < $vcv_eig_tol) - debug mode, not halted" in `=_N'
        }
        capture frame diagreg: quietly save "$dir_reg_data/diag_01_regression_summary_FI.dta", replace
        if _rc != 0 {
            shell rm "$dir_reg_data/diag_01_regression_summary_FI.dta"
            frame diagreg: quietly save "$dir_reg_data/diag_01_regression_summary_FI.dta", replace
        }
    }
    else {
        display as error "Matrix is ill-conditioned. Min/Max ratio: " min_ratio
        frame diagreg {
            replace check_status = "FAIL: ill-conditioned (min/max ratio < $vcv_eig_tol)" in `=_N'
        }
        capture frame diagreg: quietly save "$dir_reg_data/diag_01_regression_summary_FI.dta", replace
        if _rc != 0 {
            shell rm "$dir_reg_data/diag_01_regression_summary_FI.dta"
            frame diagreg: quietly save "$dir_reg_data/diag_01_regression_summary_FI.dta", replace
        }
        exit 506
    }
}

display "Stability Check Passed. Min/Max ratio: " min_ratio

* Export into Excel
putexcel set "$dir_reg_out/reg_education", sheet("E1b") modify
putexcel B2 = matrix(b_trimmed)
putexcel C2 = matrix(V_trimmed)


* Labels
putexcel set "$dir_reg_out/reg_education", sheet("E1b") modify

putexcel A1 = "REGRESSOR"
putexcel B1 = "COEFFICIENT"

* FI adaptation (2026-08-02, tiinasav): Mata's fopen(..., "w") below errors
* r(602) "file already exists" if temp_labels.txt is already on disk (unlike
* Stata's own save/putexcel, which handle "replace" natively) - a real run
* hit this because an earlier interrupted attempt left a stale copy behind
* (this file's own end-of-block cleanup only ever runs AFTER a successful
* pass, so it can't help if an earlier run crashed before reaching it).
* Clearing it here too, before fopen, makes this block resilient to
* whatever state a previous run left on disk.
capture confirm file "$dir_reg_out/temp_labels.txt"
if _rc == 0 shell rm "$dir_reg_out/temp_labels.txt"

* Use frame and Mata to extract nice labels from colstripe of e(b)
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
		labels_no_bl = regexr(labels_no_bl, "^_cons", "Constant")
		labels_no_bl = regexm(labels_no_bl, "^L\.") :* (regexr(labels_no_bl, "^L\.", "") :+ "_L1") :+ (!regexm(labels_no_bl, "^L\.") :* labels_no_bl)
		labels_no_bl = regexm(labels_no_bl, "^1L.") :* (regexr(labels_no_bl, "^1L.", "") :+ "_L1") :+ (!regexm(labels_no_bl, "1L.") :* labels_no_bl)

		// FI adaptation (2026-09-09, tiinasav): $regions ("i.drgn1", a raw
		// 4-level factor variable) is not caught by the generic "1."
		// stripping above, which only ever removes a level-1 prefix - so
		// levels 2/3/4 need their own explicit map to the Java-compatible
		// FI1B/FI1C/FI1D dummy names, exactly as already fixed in
		// 05_reg_health_FI.do (H1) and 08_reg_wages_FI.do (wages) - see
		// CHANGES_TO_CODE.md for the audit that found this same gap here.
		labels_no_bl = regexr(labels_no_bl, "^${drgn1_lvl2}\.drgn1$", "${drgn1_lvl2_name}")
		labels_no_bl = regexr(labels_no_bl, "^${drgn1_lvl3}\.drgn1$", "${drgn1_lvl3_name}")
		labels_no_bl = regexr(labels_no_bl, "^${drgn1_lvl4}\.drgn1$", "${drgn1_lvl4_name}")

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
    import delimited "$dir_reg_out/temp_labels.txt", clear varnames(1) encoding(utf8)

	gen n = _n

    * Export labels to Excel
    putexcel set "$dir_reg_out/reg_education", sheet("E1b") modify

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
		local col = char(66 + `j')  // 66 = ASCII for 'B', so D=68, E=69, etc.
		putexcel `col'1 = v1[`j']
	}

    * Clean up
    * FI adaptation (2026-08-02, tiinasav): see E1a's own note above on why
    * "erase" is replaced with "shell rm" here (E1a's block hit r(608) on
    * this exact file with a bare, unwrapped "erase").
    capture confirm file "$dir_reg_out/temp_labels.txt"
    if _rc == 0 shell rm "$dir_reg_out/temp_labels.txt"
}

* Export model fit statistics
putexcel set "$dir_reg_out/reg_education", sheet("Gof") modify

putexcel A8 = "E1b - Returning to education", bold

putexcel A10 = "Pseudo R-squared"
putexcel B10 = r2_p
putexcel A11 = "N"
putexcel B11 = N_sample
putexcel E10 = "Chi^2"
putexcel F10 = chi2
putexcel E11 = "Log likelihood"
putexcel F11 = ll

* FI adaptation (2026-12-10, tiinasav): the histogram of the predicted values is
* drawn by 01B from the saved sample file (pred_hist_FI.do), so a report run
* on its own shows a current figure.

* Clean up
drop in_sample p
scalar drop _all
matrix drop _all
frame drop temp_frame


/****************** E2: EDUCATION ATTAINMENT WHEN LEAVE SCHOOL ****************/

// FI adaptation (2026-12-22, tiinasav): the yearly school-leaving age
// edu_min_leave_age replaces 16, as in the E2 condition.
fre deh_c3 if Dag >= edu_min_leave_age & l.les_c4 == 2 & les_c4!=2

sort idperson swv
xtset idperson swv

// FI adaptation (2026-10-01, tiinasav): added Y2020 and Y2021 (COVID years; 2021 is also
// the EU-SILC register-based activity status break) at the user's request -
// SimPathsEU's original convention (still in EL/HU/IT and in PL before its
// 2026-01 re-estimation, which dropped them without a documented reason).
// Java already knows Y2020/Y2021 (Person.DoublesVariables). See TODO.md.
// FI adaptation (2026-10-01, tiinasav): removed Y2022 at the user's request -
// added by PL's 2026-01 re-estimation with no documented reason (possible
// PL-specific causes: the EU-SILC pe040 to pe041 switch, the Polish school
// reform). Whether FI needs a 2022 term is checked with diag_year_fit_FI.do.
gologit2 deh_c3_recoded i.Dgn Dag Dag_sq $regions Year_transformed ///
	Year_transformed_sq Y2020 Y2021 if ${e2_if_condition} [pw=dwt], autofit

* Save raw results
matrix results = r(table)
matrix results = results[1..6,1...]'

putexcel set "$dir_raw_results/education/education", sheet("Process E2") ///
	modify
putexcel A3 = matrix(results), names nformat(number_d2)
putexcel J4 = matrix(e(V))

/*
* FI adaptation (2026-08-02, tiinasav): this whole outreg2 block is inside
* a comment (inherited from the PL original, presumably because outreg2
* doesn't cleanly support gologit2's multi-equation output) - not currently
* executed, so it isn't part of the read-only failure the user hit on
* E1a/E1b. Updated anyway for consistency in case it's ever uncommented -
* see E1a's own note above on why outreg2 writes to a local /tmp path
* first, then gets copied to the real destination.
local tmp_e2 "/tmp/simpathsfi_outreg2_E2"
capture confirm file "`tmp_e2'.doc"
if _rc == 0 shell rm "`tmp_e2'.doc"
capture confirm file "`tmp_e2'.txt"
if _rc == 0 shell rm "`tmp_e2'.txt"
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
outreg2 using "`tmp_e2'.doc", replace stats(coef se pval) ///
title("Process E2: Educational Attainment When Leave School") ///
	ctitle(Education level) label side dec(2) noparen ///
	`addstat_clause' ///
	addnote(`"Note: Regression if condition = (${e2_if_condition})"')

capture confirm file "$dir_raw_results/education/E2.doc"
if _rc == 0 shell rm "$dir_raw_results/education/E2.doc"
shell cp "`tmp_e2'.doc" "$dir_raw_results/education/E2.doc"
*/

* Save sample inclusion indicator and predicted probabilities
gen in_sample = e(sample)
predict p1 p2 p3

* Save sample for estimates validation
capture quietly save "$dir_reg_data/E2a_sample", replace
if _rc != 0 {
    shell rm "$dir_reg_data/E2a_sample.dta"
    quietly save "$dir_reg_data/E2a_sample", replace
}

* Store model summary statistics
scalar r2_p = e(r2_p)
scalar N_sample = e(N)

* FI adaptation (2026-08-02, tiinasav): record E2a's spec/fit summary - see
* the frame setup note near the top of this file. gologit2 doesn't populate
* e(chi2)/e(ll) the same way as probit here, so those two are left missing.
local diagreg_n      = N_sample
local diagreg_fitval = r2_p
local diagreg_ifcond "${e2_if_condition}"
local diagreg_spec   `"`e(cmdline)'"'
frame diagreg {
    local r = _N + 1
    set obs `r'
    replace process = "E2a" in `r'
    replace n = `diagreg_n' in `r'
    replace fit_stat_name = "Pseudo R2" in `r'
    replace fit_stat_value = `diagreg_fitval' in `r'
    replace if_condition = `"`diagreg_ifcond'"' in `r'
    replace spec_cmdline = `"`diagreg_spec'"' in `r'
}

* Store results in Excel

* Store estimates in matrices
matrix b = e(b)
matrix V = e(V)

* Raw output
putexcel set "$dir_reg_out/reg_education", sheet("E2a_raw") modify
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
scalar no_nonzero_b_per = no_nonzero_b / 2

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

* Generate vector to multiply the coef vector with to eliminate the repetitions
* of coefficients for vars that satify the proportional odds assumptions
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
putexcel set "$dir_reg_out/reg_education", sheet("E2a") modify
putexcel A1 = matrix(nonzero_b_structure'), names nformat(number_d2)


* Variance-covariance matrix
* Eliminate zeros (baseline categories)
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
putexcel set "$dir_reg_out/reg_education", sheet("E2a") modify
putexcel C2 = matrix(nonzero_var_structure)

*=======================================================================
* Eigenvalue stability check for trimmed variance-covariance matrix

* FI adaptation (2026-09-09, tiinasav): a zero (or near-zero, after
* listwise deletion of missing lagged/interaction regressors) cell in an
* interaction term or a threshold-varying category is a common root cause
* of the exact/near-exact singularity this eigenvalue check screens for -
* see H1's own Ded_Dgn/Dhe_Fair_L1 incident in CHANGES_TO_CODE.md for a
* worked diagnosis. A "tab <outcome> <interaction/category> if <sample
* condition>, missing" run right before the estimation command is the
* fastest way to confirm/rule this out before the eigenvalue ratio itself
* forces an exit(506).
matrix symeigen X lambda = nonzero_var_structure

* Largest eigenvalue
scalar max_eig = lambda[1,1]

* Ratio of smallest to largest eigenvalue
scalar min_ratio = lambda[1, colsof(lambda)] / max_eig

* FI adaptation (2026-08-06, tiinasav): persist E2a's stability scalars and
* a "PASS" check_status IMMEDIATELY, before either check below runs, and
* gate both checks by education_debug_mode - at the user's request, same
* pattern as E1a/E1b above and H1 in 05_reg_health_FI.do.
local diagreg_maxeig    = max_eig
local diagreg_minratio  = min_ratio
frame diagreg {
    replace stability_max_eig   = `diagreg_maxeig'   in `=_N'
    replace stability_min_ratio = `diagreg_minratio' in `=_N'
    replace check_status        = "PASS"             in `=_N'
}
capture frame diagreg: quietly save "$dir_reg_data/diag_01_regression_summary_FI.dta", replace
if _rc != 0 {
    shell rm "$dir_reg_data/diag_01_regression_summary_FI.dta"
    frame diagreg: quietly save "$dir_reg_data/diag_01_regression_summary_FI.dta", replace
}

* Check 1: near-singularity
// FI adaptation (2026-10-05, tiinasav): tolerance from 00A (vcv_eig_tol, shared with the labour supply script 1) - was 1.0e-12 here.
if max_eig < $vcv_eig_tol {
    if ${education_debug_mode} == 1 {
        display as error "WARNING: Variance-covariance matrix is near singular (education_debug_mode - not halting)."
        display as error "Max eigenvalue = " max_eig
        frame diagreg {
            replace check_status = "WARN: near-singular (max eigenvalue < $vcv_eig_tol) - debug mode, not halted" in `=_N'
        }
        capture frame diagreg: quietly save "$dir_reg_data/diag_01_regression_summary_FI.dta", replace
        if _rc != 0 {
            shell rm "$dir_reg_data/diag_01_regression_summary_FI.dta"
            frame diagreg: quietly save "$dir_reg_data/diag_01_regression_summary_FI.dta", replace
        }
    }
    else {
        display as error "CRITICAL ERROR: Variance-covariance matrix is near singular."
        display as error "Max eigenvalue = " max_eig
        frame diagreg {
            replace check_status = "FAIL: near-singular (max eigenvalue < $vcv_eig_tol)" in `=_N'
        }
        capture frame diagreg: quietly save "$dir_reg_data/diag_01_regression_summary_FI.dta", replace
        if _rc != 0 {
            shell rm "$dir_reg_data/diag_01_regression_summary_FI.dta"
            frame diagreg: quietly save "$dir_reg_data/diag_01_regression_summary_FI.dta", replace
        }
        exit 999
    }
}

* Check 2: ill-conditioning
// FI adaptation (2026-10-05, tiinasav): tolerance from 00A (vcv_eig_tol, shared with the labour supply script 1) - was 1.0e-12 here.
if min_ratio < $vcv_eig_tol {
    if ${education_debug_mode} == 1 {
        display as error "WARNING: Matrix is ill-conditioned (education_debug_mode - not halting)."
        display as error "Min/Max eigenvalue ratio = " min_ratio
        frame diagreg {
            replace check_status = "WARN: ill-conditioned (min/max ratio < $vcv_eig_tol) - debug mode, not halted" in `=_N'
        }
        capture frame diagreg: quietly save "$dir_reg_data/diag_01_regression_summary_FI.dta", replace
        if _rc != 0 {
            shell rm "$dir_reg_data/diag_01_regression_summary_FI.dta"
            frame diagreg: quietly save "$dir_reg_data/diag_01_regression_summary_FI.dta", replace
        }
    }
    else {
        display as error "Matrix is ill-conditioned."
        display as error "Min/Max eigenvalue ratio = " min_ratio
        frame diagreg {
            replace check_status = "FAIL: ill-conditioned (min/max ratio < $vcv_eig_tol)" in `=_N'
        }
        capture frame diagreg: quietly save "$dir_reg_data/diag_01_regression_summary_FI.dta", replace
        if _rc != 0 {
            shell rm "$dir_reg_data/diag_01_regression_summary_FI.dta"
            frame diagreg: quietly save "$dir_reg_data/diag_01_regression_summary_FI.dta", replace
        }
        exit 506
    }
}

display "VCV stability check passed."
display "Max eigenvalue: " max_eig
display "Min/Max ratio: " min_ratio
*=======================================================================


* Labels
putexcel set "$dir_reg_out/reg_education", sheet("E2a") modify

putexcel A1 = "REGRESSOR"
putexcel B1 = "COEFFICIENT"

* FI adaptation (2026-08-02, tiinasav): see E1a's own note above on why
* temp_labels.txt is pre-emptively cleared before Mata's fopen(..., "w").
capture confirm file "$dir_reg_out/temp_labels.txt"
if _rc == 0 shell rm "$dir_reg_out/temp_labels.txt"

preserve

* Create temporary frame - Main file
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
		labels_no_bl = varnames_no_bl :+ "_" :+ (catnames_no_bl :* (unique_flag[1::rows(varnames_no_bl)] :!= 0))
		labels_no_bl = usubinstr(labels_no_bl, "1.", "", 1)
		labels_no_bl = regexr(labels_no_bl, "^_cons", "Constant")

		// FI adaptation (2026-09-09, tiinasav): $regions ("i.drgn1", a raw
		// 4-level factor variable) needs the same numeric-level -> region-
		// dummy-name map as every other model - see 00A_master_conditions_FI.do's
		// own drgn1_lvl2/3/4(_name) globals. E2a's own labels always end in
		// "_" or "_<threshold>" (gologit2's own "parallel lines" convention,
		// confirmed against JAS-mine's own RegressionUtils.
		// populateMultinomialCoefficientMap(), which requires every
		// regressor key to end in "_" + an outcome-category enum value, or a
		// bare trailing "_" for a coefficient shared across all thresholds -
		// github.com/jasmineRepo/JAS-mine-core) - so, unlike the other
		// models' exact-match regexr, this one is a PREFIX match that
		// preserves whatever trailing "_" or "_<threshold>" already follows,
		// rather than stripping it (that trailing structure is required by
		// Java, not an artifact to clean up).
		labels_no_bl = regexr(labels_no_bl, "^${drgn1_lvl2}\.drgn1_", "${drgn1_lvl2_name}_")
		labels_no_bl = regexr(labels_no_bl, "^${drgn1_lvl3}\.drgn1_", "${drgn1_lvl3_name}_")
		labels_no_bl = regexr(labels_no_bl, "^${drgn1_lvl4}\.drgn1_", "${drgn1_lvl4_name}_")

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
    import delimited "$dir_reg_out/temp_labels.txt", clear varnames(1) encoding(utf8)
	gen n = _n

    * Export labels to Excel
    putexcel set "$dir_reg_out/reg_education", sheet("E2a") modify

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
    * FI adaptation (2026-08-02, tiinasav): see E1a's own note above on why
    * "erase" is replaced with "shell rm" here (E1a's block hit r(608) on
    * this exact file with a bare, unwrapped "erase").
    capture confirm file "$dir_reg_out/temp_labels.txt"
    if _rc == 0 shell rm "$dir_reg_out/temp_labels.txt"
}

* Export model fit statistics
putexcel set "$dir_reg_out/reg_education", sheet("Gof") modify

putexcel A13 = "E2a - Educational attainment", bold

putexcel A15 = "Pseudo R-squared"
putexcel B15 = r2_p
putexcel A16 = "N"
putexcel B16 = N_sample

* FI adaptation (2026-12-10, tiinasav): the histogram of the predicted values is
* drawn by 01B from the saved sample file (pred_hist_FI.do), so a report run
* on its own shows a current figure.

drop in_sample
scalar drop r2_p N_sample

restore

cap erase "$dir_reg_out/temp.dta"

* FI adaptation (2026-08-02, tiinasav): save the accumulated E1a/E1b/E2a
* spec/fit summary (now including each model's own stability-check
* scalars, see the frame setup note near the top of this file) for
* 01B_reg_education_summary_FI.do to read - ordinary capture+shell
* rm+retry save (see CLAUDE.md), not postfile/postclose.
capture frame diagreg: quietly save "$dir_reg_data/diag_01_regression_summary_FI.dta", replace
if _rc != 0 {
    shell rm "$dir_reg_data/diag_01_regression_summary_FI.dta"
    frame diagreg: quietly save "$dir_reg_data/diag_01_regression_summary_FI.dta", replace
}

cap log close

* FI adaptation (2026-08-03, tiinasav): auto-generate this script's own
* summary report at the end of every run, same invocation pattern as
* data_construction/FI's 02_create_variables_FI.do calling
* 02B_panel_summary_FI.do at its own end. 01B is also standalone-runnable
* on its own (see its own CONFIGURATION section).
* FI adaptation (2026-09-25, tiinasav): run time of this script so far, shown
* in 01B_reg_education_summary_FI.do's report.
global rt_secs_re01 ""
if "${rt_start_re01}" != "" global rt_secs_re01 = round((clock("`c(current_date)' `c(current_time)'", "DMYhms") - ${rt_start_re01}) / 1000)
// FI adaptation (2026-12-10, tiinasav): the year-by-year fit diagnostic
// for E1a E1b E2a is run by 01B itself (diag_year_fit_FI.do), so a
// summary run on its own shows a current result.
do "$dir_scripts/01B_reg_education_summary_FI.do"


/*******************************************************************************
* RENAME Year_transformed PER EQUATION (E1a / E1b / E2a)
*******************************************************************************/

* FI adaptation (2026-09-15, tiinasav): integrated here from the former
* standalone 99_rename_reg_education_year_transformed_FI.do (now deleted), so
* the step lives in the script that produces the file it fixes and cannot be
* forgotten, run out of order, or lost when the master is edited. Behaviour is
* otherwise unchanged: it runs at the very end, after 01B's own report, which
* is exactly where 00_master_regression_estimates_FI.do used to call the
* separate script. The standalone script's own "clear all", "set more off" and
* "args" preamble is deliberately not brought across - those only existed so it
* could be run by hand, and have no meaning inline.
*
* Why it is needed: the export blocks above write the same plain
* "Year_transformed" (and "Year_transformed_sq") label onto every one of
* E1a/E1b/E2a's own sheets, while Java's Person.DoublesVariables has one
* constant per equation - Year_transformed_E1a, _E1b, _E2a and
* Year_transformed_sq_E1b, _sq_E2a (src/main/java/simpaths/model/Person.java
* lines 2427-2436). Without the rename Java cannot tell the three trends apart.
*
* Verified 2026-09-15 against the real deployed files:
*   - FI E1a carries "Year_transformed" only; E1b carries both it and
*     "Year_transformed_sq". Poland's own deployed input/PL/reg_education.xlsx
*     already shows the renamed forms on E1a and E1b, so this exact-match part
*     of the logic is known to work.
*   - E2a is different, and the PL original's prefix logic did NOT produce a
*     name Java accepts. FI's E2a carries the labels "Year_transformed_" and
*     "Year_transformed_sq_" - a TRAILING UNDERSCORE with no equation suffix
*     after it (PL's own deployed E2a carries the identical dangling-underscore
*     form, unrenamed, so this comes from the shared export code, not from the
*     FI adaptation). A bare prefix substitution therefore yields
*     "Year_transformed_E2a_" - kept exactly as-is (see 2026-09-16 note at the
*     E2a rename itself for why an earlier attempt to strip this trailing
*     underscore down to "Year_transformed_E2a" broke a different, earlier
*     Java-side step instead). The plain-prefix pass also skips names that
*     start with the _sq_ prefix so the result no longer depends on which pass
*     writes the cell last.
*
* Note: new_sq_e1a below has no Person.DoublesVariables counterpart (Java
* defines Year_transformed_sq_E1b and _sq_E2a, but no _sq_E1a). It is harmless
* because FI's E1a carries no squared trend term for it to match, and is kept
* so the logic stays symmetric if one is ever added - but if E1a does gain a
* squared term, Java needs a matching constant before this name is deployed.

local excel_path       "$dir_reg_out/reg_education"
local old_name         "Year_transformed"
local old_sq           "Year_transformed_sq"
local old_prefix       "Year_transformed_"
local old_sq_prefix    "Year_transformed_sq_"
local new_e1a          "Year_transformed_E1a"
local new_e1b          "Year_transformed_E1b"
local new_e2a_prefix   "Year_transformed_E2a_"
local new_sq_e1a       "Year_transformed_sq_E1a"
local new_sq_e1b       "Year_transformed_sq_E1b"
local new_sq_e2a_prefix "Year_transformed_sq_E2a_"

capture confirm file "`excel_path'"
if _rc {
    capture confirm file "`excel_path'.xlsx"
    if _rc {
        display as error "01_reg_education_FI.do (Year_transformed rename): file not found: `excel_path' (.xlsx also not found)"
        exit 601
    }
    local excel_path "`excel_path'.xlsx"
}

foreach sheet in E1a E1b E2a {
    import excel using "`excel_path'", sheet("`sheet'") clear allstring
    gen long _row = _n

    local found = 0
    local opened = 0
    ds, has(type string)
    foreach var of varlist `r(varlist)' {
        if inlist("`sheet'", "E1a", "E1b") {
            local new_name "`new_e1a'"
            local new_sq_name "`new_sq_e1a'"
            if "`sheet'" == "E1b" {
                local new_name "`new_e1b'"
                local new_sq_name "`new_sq_e1b'"
            }

            quietly levelsof _row if `var' == "`old_name'", local(rows)
            if "`rows'" != "" {
                local found = 1
                if `opened' == 0 {
                    putexcel set "`excel_path'", sheet("`sheet'") modify
                    local opened = 1
                }
                foreach r of local rows {
                    putexcel `var'`r' = "`new_name'"
                }
            }

            quietly levelsof _row if `var' == "`old_sq'", local(rows_sq)
            if "`rows_sq'" != "" {
                local found = 1
                if `opened' == 0 {
                    putexcel set "`excel_path'", sheet("`sheet'") modify
                    local opened = 1
                }
                foreach r of local rows_sq {
                    putexcel `var'`r' = "`new_sq_name'"
                }
            }
        }

        if "`sheet'" == "E2a" {
            * FI adaptation (2026-09-15, tiinasav): the "& strpos(...
            * old_sq_prefix ...) != 1" guard is new. Without it this pass also
            * matched the squared term (Year_transformed_sq_ starts with
            * Year_transformed_ too) and wrote the wrong name into its cell;
            * the correct name only survived because the sq pass below re-read
            * the ORIGINAL in-memory string and overwrote the same cell
            * afterwards. Excluding the sq names here makes the two passes
            * disjoint, so the outcome no longer depends on write order.
            quietly levelsof _row if strpos(`var', "`old_prefix'") == 1 ///
                & strpos(`var', "`old_sq_prefix'") != 1, local(rows_prefix)
            if "`rows_prefix'" != "" {
                local found = 1
                if `opened' == 0 {
                    putexcel set "`excel_path'", sheet("`sheet'") modify
                    local opened = 1
                }
                foreach r of local rows_prefix {
                    local cell = `"`= `var'[`r']'"'
                    local newcell : subinstr local cell "`old_prefix'" "`new_e2a_prefix'"
                    * FI adaptation (2026-09-16, tiinasav): RESOLVED - stopped
                    * stripping the trailing underscore (previous fix,
                    * 2026-09-15). A real run hit "Failed to allocate all
                    * supplied regressors in multinomial remapping"
                    * (RegressionUtils.populateMultinomialCoefficientMap) at
                    * Parameters.java:1360 (regEducationE2a), even with the
                    * stripped name deployed. CONFIRMED against JAS-mine-core's
                    * own public source (github.com/jasmineRepo/JAS-mine-core,
                    * src/main/java/microsim/statistics/regression/
                    * RegressionUtils.java, populateMultinomialCoefficientMap):
                    * the method first matches each regressor name against
                    * "_" + <enum constant> (e.g. "_Low", "_Medium") to build
                    * each category's own coefficients; anything still
                    * unmatched is then checked with key.endsWith("_") - a
                    * BARE trailing underscore, nothing else - and, if so,
                    * added as a pl()-shared term common to every category. A
                    * name matching NEITHER rule is never allocated at all,
                    * and the method throws once added != regressors.size().
                    * "Year_transformed_E2a" (no trailing underscore) matches
                    * neither rule - not "_Low"/"_Medium" (ends in "_E2a") and
                    * not a bare "_" (last character is "a") - so it could
                    * never be allocated, guaranteeing this exact exception.
                    * "Year_transformed_E2a_" (trailing underscore restored)
                    * matches the second rule; the method strips exactly that
                    * one trailing character, leaving "Year_transformed_E2a" -
                    * matching Person.DoublesVariables exactly. E1a/E1b
                    * (BinomialRegression, no threshold structure) and R1a/R1b
                    * (also BinomialRegression) never hit this because
                    * populateMultinomialCoefficientMap is only ever called for
                    * GeneralisedOrderedRegression models - only E2a's own
                    * Year_transformed rename could have exposed it.
                    putexcel `var'`r' = "`newcell'"
                }
            }

            quietly levelsof _row if strpos(`var', "`old_sq_prefix'") == 1, local(rows_sq_prefix)
            if "`rows_sq_prefix'" != "" {
                local found = 1
                if `opened' == 0 {
                    putexcel set "`excel_path'", sheet("`sheet'") modify
                    local opened = 1
                }
                foreach r of local rows_sq_prefix {
                    local cell = `"`= `var'[`r']'"'
                    local newcell : subinstr local cell "`old_sq_prefix'" "`new_sq_e2a_prefix'"
                    * FI adaptation (2026-09-16, tiinasav): RESOLVED - same
                    * un-strip as the plain-prefix pass above (see its own
                    * fuller note).
                    putexcel `var'`r' = "`newcell'"
                }
            }
        }
    }

    if `found' == 0 {
        display as error "01_reg_education_FI.do (Year_transformed rename): no matches found on sheet `sheet' - each sheet should carry the trend term as both a row label and a covariance-column header. Check that the export block above ran."
    }
}

display as text "01_reg_education_FI.do: Year_transformed renamed per equation (E1a/E1b/E2a)."
