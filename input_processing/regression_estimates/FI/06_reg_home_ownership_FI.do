/*******************************************************************************
* PROJECT:  		SimPaths EU
* SECTION:			Home ownership
* OBJECT: 			Probabilty of being a homeowner
* AUTHORS:			Daria Popova, Justin van de Ven, Ashley Burdett,
* 					Aleksandra Kolndrekaj, Tiina Sävilammi
* LAST UPDATE:		December 2026 TS
* COUNTRY: 			Finland
********************************************************************************
* NOTES:
* 		FI adaptation (2026-08-01, tiinasav): ported from
* 		input_processing/regression_estimates/PL/06_reg_home_ownership_PL.do.
* 		Two functional changes from the PL original:
* 		  1) $dir_input_data now resolves to data_construction/FI's own
* 		     $dir_reg_data, since that pipeline's own
* 		     05_drop_hholds_slice_and_refactoring_FI.do already produces this
* 		     exact "${country}_pooled_ipop.dta" file (see
* 		     00_master_regression_estimates_FI.do's RESOLVED note).
* 		  2) The region-dummy block (PL's `tab drgn1, gen(PL)` + manual
* 		     renames PL1..PL5 -> PL2/PL4/PL5/PL6/PL10) assumed PL's own
* 		     5-category region scheme and is not portable. FI's drgn1 has
* 		     its own categories (see data_construction/FI/02_create_variables_FI.do's
* 		     REGION section), so this file uses the raw factor variable
* 		     `i.drgn1` directly instead, matching the same fix already
* 		     applied in data_construction/FI/04_reweight_FI.do.
* 		  3) FI adaptation (2026-09-04, tiinasav): drgn1 restored to 4
* 		     NUTS2012 groups, numbered to match EUROMOD's own donor-file
* 		     region variable - was 3 (FI1B+FI1C merged) at the time note
* 		     (2) above was first written.
* 		All other statistical specifications (spline knots, controls,
* 		year-dummy range, functional forms) are unchanged from the PL
* 		original - this is a structural port, not a re-estimation, since no
* 		real Finnish EU-SILC data or Stata access is available in this
* 		environment to justify changing the specification.
*******************************************************************************/

clear all
* FI adaptation (2026-09-25, tiinasav): start time of this script, for the run time
* shown in 06B_reg_home_ownership_summary_FI.do's report (computed right before that call).
global rt_start_re06 = clock("`c(current_date)' `c(current_time)'", "DMYhms")
set more off
set mem 200m
set type double
set maxvar 30000

* Set off log
cap log close
* FI adaptation (2026-09-09, tiinasav): enabled - this line had been left
* commented out (unlike every other 0X_reg_*_FI.do script) since this
* file's own FI adaptation, so a real run here never left a persistent
* log to reconstruct diagnostic output from afterward. Same capture+
* shell rm+retry shape as 01/02/03/04/05/07/08/09's own "log using" line
* (see CLAUDE.md's Read-Only-Save Workaround).
capture log using "$dir_reg_log/reg_home_ownership.log", replace
if _rc != 0 {
    shell rm "$dir_reg_log/reg_home_ownership.log"
    log using "$dir_reg_log/reg_home_ownership.log", replace
}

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
    * 06B_reg_home_ownership_summary_FI.do's own summary report - persist
    * the VCV eigenvalue stability-check results HO1's own check below
    * already computes and displays (max eigenvalue, min/max ratio), so the
    * report can show them without re-running anything. No new computation.
    * Same pattern as 01_reg_education_FI.do's own diagreg frame extension.
    gen double stability_max_eig = .
    gen double stability_min_ratio = .
    * FI adaptation (2026-08-06, tiinasav): PASS/FAIL/WARN status column, at
    * the user's request - mirrors 05_reg_health_FI.do's/01_reg_education_FI.do's
    * own check_status. Persisted (with an immediate re-save) right after
    * HO1's stability values are computed, before either exit-triggering
    * check runs, so a FAILING run still shows here instead of leaving the
    * frame's row for HO1 empty and never saved.
    gen str64 check_status = ""
}


/********************************* SET EXCEL FILE *****************************/

* Info sheet
putexcel set "$dir_reg_out/reg_home_ownership", sheet("Info") replace
putexcel A1 = "Description:", bold
putexcel B1 = "Model parameters governing projection of home ownership"

putexcel A2 = "Authors:", bold
putexcel B2 = "Ashley Burdett, Aleksandra Kolndrekaj"
putexcel A3 = "Last edit:", bold
putexcel B3 = "12 Jan 2016 AB"

putexcel A5 = "Process:", bold
putexcel B5 = "Description:", bold
putexcel A6 = "HO1"
putexcel B6 = "Probit regression estimates of the probability of being a home owner, aged 18+, head of benefit unit"

putexcel A10 = "Notes:", bold
putexcel B10 = "Have combined dhhtp_c4 and lessp_c3 into a single variable with 8 cateogries, dhhtp_c8"
// FI adaptation (2026-09-04, tiinasav): drgn1 restored to 4 NUTS2012 groups, numbered to match EUROMOD's own donor-file region variable - was 3.
putexcel B11 = "Regions: use i.drgn1 directly (FI has 4 regions: FI19 Länsi-Suomi, FI1B Helsinki-Uusimaa, FI1C Etelä-Suomi, FI1D Pohjois- ja Itä-Suomi); Stata selects its own base category."
putexcel B12 = "Estimated on the sample of benefit unit heads."


putexcel set "$dir_reg_out/reg_home_ownership", sheet("Gof") modify
putexcel A1 = "Goodness of fit", bold


/********************************* PREPARE DATA *******************************/

* Load data
* FI adaptation (2026-08-01, tiinasav): dir_input_data resolves to
* data_construction/FI's own $dir_reg_data - see 00_master_regression_estimates_FI.do's
* RESOLVED note.
use "$dir_input_data/${country}_pooled_ipop.dta", clear
// FI adaptation (2026-12-21, tiinasav): estimation years only, survey years
// first_sim_year - 1 to last_sim_year (00A, program re_estimation_years).
re_estimation_years

* Ensure missing is missing
// FI adaptation (2026-12-21, tiinasav): dhesp, dehsp_c3 and lesdf_c4 added. 02 sets them to -9 for
// persons without a partner, so the "tab ..., gen()" dummies below got a
// first dummy for -9 and every name was shifted by one (Dhesp_Poor was
// really "no partner"). The dummies are not used in HO1, so the
// estimates do not change.
// dhh_owned_ind added too: it is the head's dhh_owned, -9 when tenure is
// unknown, and probit would count -9 as an owner (any nonzero value is 1).
// No such rows today: HH021 is never missing from 2010 on (02).
recode dhh_owned dgn dag dagsq les_c3 deh_c3 deh_c4 dhe yptciihs_dv  ///
	ydses_c5 drgn1 dhhtp_c4 lessp_c3 stm les_c4 dhhtp_c8 ///
	dhesp dehsp_c3 lesdf_c4 dhh_owned_ind (-9=.)

* Set data
xtset idperson swv
sort idperson swv

* Remove children
drop if dag < 16

* Adjust variables
* Time variables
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

* Only keep head of benefit unit
egen tag_bu_wave = tag(idbenefitunit swv)
count if tag_bu_wave
local n_bu_before = r(N)
display "Number of benefit unit–wave combinations BEFORE selecting head: `n_bu_before'"

* Sort benefit unit members within each wave:
* 1. Highest non-benefit income (ypnbihs_dv)
* 2. Highest age (dag)
* 3. Lowest idperson (idperson)
gsort idbenefitunit swv -ypnbihs_dv -dag idperson

* Tag the first person (the "head") per benefit unit and wave
bysort idbenefitunit swv: gen benunit_head = (_n == 1)

* Keep only benefit unit heads
keep if benunit_head == 1

* Count unique benefit-unit–wave combinations AFTER head selection
drop tag_bu_wave
egen tag_bu_wave = tag(idbenefitunit swv)
count if tag_bu_wave
local n_bu_after = r(N)
display "Number of benefit unit–wave combinations AFTER selecting head: `n_bu_after'"

* Ensure benefit unit–wave counts match before and after head selection
assert `n_bu_before' == `n_bu_after'

* FI adaptation (2026-08-03, tiinasav): capture the benefit-unit x wave
* sample-integrity check just performed above (counts before/after head
* selection, and whether they match) into its own small one-row dataset,
* for 06B_reg_home_ownership_summary_FI.do's own report. The assert above
* is left untouched - this only records its inputs/outcome for reporting,
* using preserve/restore so the main estimation dataset in memory is
* unaffected. Standard capture+shell rm+retry save (see CLAUDE.md's
* Read-Only-Save Workaround).
local diag_match = (`n_bu_before' == `n_bu_after')
preserve
clear
set obs 1
gen double n_before = `n_bu_before'
gen double n_after = `n_bu_after'
gen byte match_flag = `diag_match'
capture quietly save "$dir_reg_data/diag_06_sample_integrity.dta", replace
if _rc != 0 {
    shell rm "$dir_reg_data/diag_06_sample_integrity.dta"
    quietly save "$dir_reg_data/diag_06_sample_integrity.dta", replace
}
restore

* Verify only one head per benefit unit per wave
by idbenefitunit swv, sort: gen n = _N
assert n == 1

sort idperson swv

* Labeling and formating variables
label def jbf 1 "Employed" 2 "Student" 3 "Not Employed"
label def edd 1 "Degree"	2 "High school" ///
					3 "Other/No Qualification"
label def gdr 1 "Male" 0 "Female"
label def yn	1 "Yes" 0 "No"
label def hht 1 "Couples with No Children" 2 "Couples with Children" ///
				3 "Single with No Children" 4 "Single with Children"

label val dgn gdr
label val drgn1 rgna
label val les_c3 lessp_c3 jbf
label val deh_c3 dehsp_c3 edd
label val dcpen dcpex dlrtrd yn
label val dhhtp_c4 hht

label var dgn "Gender"
label var dag "Age"
label var dagsq "Age Squared"
label var drgn1 "Region"
label var stm "Year"
label var les_c3 "Employment Status: 5 Category"
label var dhe "Self-rated Health"
label var deh_c3 "Educational Attainment: 3 Category"
label var dhhtp_c4 "Household Type: 4 Category"

* Alter names and create dummies for automatic labelling
gen Dgn = dgn

gen Dag = dag

gen  Dag_sq = dagsq

* FI adaptation (2026-08-01, tiinasav): PL's manual `tab drgn1, gen(PL)` +
* rename chain assumed PL's own 5-category region scheme (PL1..PL5 mapped to
* PL2/PL4/PL5/PL6/PL10). FI's drgn1 has its own 4 categories (see
* data_construction/FI/02_create_variables_FI.do's REGION section: FI19
* Länsi-Suomi, FI1B Helsinki-Uusimaa, FI1C Etelä-Suomi, FI1D Pohjois- ja
* Itä-Suomi), so the manual tab/rename chain is dropped and the raw factor
* variable is used directly, letting Stata pick its own valid base category
* - the same fix already applied in data_construction/FI/04_reweight_FI.do
* (ib10.drgn1 -> i.drgn1).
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
* FI adaptation (2026-09-25, tiinasav): in-education dummy for HO1 (replaces
* Deh_c4_Na in the probit below; see the note there).
gen Ded = ded

tab les_c3, gen(Les_c3_)
rename Les_c3_1 Les_c3_Employed
rename Les_c3_2 Les_c3_Student
rename Les_c3_3 Les_c3_NotEmployed

tab les_c4, gen(Les_c4_)
rename Les_c4_1 Les_c4_Employed
rename Les_c4_2 Les_c4_Student
rename Les_c4_3 Les_c4_NotEmployed
rename Les_c4_4 Les_c4_Retired

tab ydses_c5, gen(Ydses_c5_Q)

tab dhe, gen(Dhe_)
rename Dhe_1 Dhe_Poor
rename Dhe_2 Dhe_Fair
rename Dhe_3 Dhe_Good
rename Dhe_4 Dhe_VeryGood
rename Dhe_5 Dhe_Excellent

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

tab dcpst, gen(Dcpst_)
rename Dcpst_1 Dcpst_Partnered
rename Dcpst_2 Dcpst_Single

tab dhhtp_c8, gen(Dhhtp_c8_)

gen Dnc = dnc

gen Dnc02 = dnc02

gen Year_transformed = stm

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

gen Ydses_c5 = ydses_c5

gen New_rel = new_rel

gen Dcpyy = dcpyy_st

gen Dcpagdf = dcpagdf

gen Ypnbihs_dv = ypnbihs_dv

gen Ynbcpdf_dv = ynbcpdf_dv

gen Yptciihs_dv = yptciihs_dv

gen Dhh_owned = dhh_owned

* Generate interactions
gen Les_c4_Student_L1_Dgn = Dgn * Les_c4_Student
gen Les_c4_NotEmployed_L1_Dgn = Dgn * Les_c4_NotEmployed
gen Les_c4_Retired_L1_Dgn = Dgn * Les_c4_Retired


/********************************** ESTIMATION ********************************/

/********************** HO1: PROBABILITY OF OWNING HOME ***********************/

xtset idperson swv

* Estimation
// FI adaptation (2026-09-25, tiinasav): replaced Deh_c4 with Ded because Deh_c4 has a different interpretation in Java and Ded and Deh_c4 are the same groups in this regression input.
probit dhh_owned_ind i.Dgn Dag Dag_sq il.Dhhtp_c8_2 il.Dhhtp_c8_3 ///
	il.Dhhtp_c8_4 il.Dhhtp_c8_5 il.Dhhtp_c8_6 il.Dhhtp_c8_7 il.Dhhtp_c8_8 ///
	il.Les_c3_Student il.Les_c3_NotEmployed i.Ded ///
	i.Deh_c4_Medium i.Deh_c4_Low il.Dhe_Fair il.Dhe_Good il.Dhe_VeryGood ///
	il.Dhe_Excellent li.Ydses_c5_Q2 li.Ydses_c5_Q3 li.Ydses_c5_Q4 ///
	li.Ydses_c5_Q5 l.Yptciihs_dv l.Dhh_owned $regions Year_transformed ///
	Y2020 Y2021 if ${ho1_if_condition} [pw=dwt], vce(cluster idperson)

* Save raw results
matrix results = r(table)
matrix results = results[1..6,1...]'

putexcel set "$dir_raw_results/home_ownership/home_ownership", ///
	sheet("Process HO1") replace
putexcel A3 = matrix(results), names nformat(number_d2)
putexcel J4 = matrix(e(V))

* FI adaptation (2026-08-02, tiinasav): outreg2 hit the same FUSE
* read-only-save problem as save/export delimited/postfile/log using (see
* CLAUDE.md's Read-Only-Save Workaround) - but on its OWN internal
* same-basename .txt working file, not the .doc named below. outreg2
* doesn't expose a capture-then-retry hook the way save/log do, so
* pre-emptively clearing both files here is the correct fix for this
* command specifically - this does not contradict CLAUDE.md's "don't
* pre-emptively shell rm" rule, which is scoped to save/export
* delimited/postfile (those already handle a normal writable "replace"
* correctly; outreg2's internal file does not).
* FI adaptation (2026-08-02, tiinasav): pre-emptively shell rm-ing the real
* destination (above) did NOT resolve this - it recurred on a confirmed
* fresh-pulled run. This matches a failure mode already diagnosed
* elsewhere in this codebase (CHANGES_TO_CODE.md's postclose saga): this
* FUSE mount can re-lock a file immediately after a first write closes it,
* blocking a second write to the same path within one session. outreg2
* evidently writes its own HO1.txt more than once per call (draft pass,
* then final pass) - the second write hits a file outreg2 itself just
* created moments earlier in the SAME call. Fix: let outreg2 write to a
* LOCAL (non-FUSE) /tmp path instead, then copy only the finished .doc
* across to the real destination afterward - a single write to that path.
local tmp_ho1 "/tmp/simpathsfi_outreg2_HO1"
capture confirm file "`tmp_ho1'.doc"
if _rc == 0 shell rm "`tmp_ho1'.doc"
capture confirm file "`tmp_ho1'.txt"
if _rc == 0 shell rm "`tmp_ho1'.txt"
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
outreg2 using "`tmp_ho1'.doc", replace stats(coef se pval) ///
title("Process H01: Probability Own Home") ///
	ctitle(Own home) label side dec(2) noparen ///
	`addstat_clause' ///
	addnote(`"Note: Regression if condition = (${ho1_if_condition}). Only estimated on benefit unit heads."')

capture confirm file "$dir_raw_results/home_ownership/HO1.doc"
if _rc == 0 shell rm "$dir_raw_results/home_ownership/HO1.doc"
shell cp "`tmp_ho1'.doc" "$dir_raw_results/home_ownership/HO1.doc"

* Save sample inclusion indicator and predicted probabilities
gen in_sample = e(sample)
predict p

* FI adaptation (2026-09-25, tiinasav): cross-tab of Ded x Deh_c4_Na for
* 06B's report, at the user's request - shows that the two dummies are the
* same group in HO1's input, so replacing Deh_c4_Na with Ded above does not
* change the estimates. deh_c4 is set to Na only if age is under 16 or
* ded==1 (02_create_variables_FI.do), and HO1's sample starts at age 18.
* Two samples: "at risk" = ho1_if_condition with non-missing
* dhh_owned_ind, and HO1's own estimation sample e(sample). Java computes
* the two dummies differently (Deh_c4_Na only up to age 18, Ded for the
* whole initial education spell - see documentation/REGRESSIOTARKISTUS_FI.md).
cap frame drop ho1_ded_na
frame create ho1_ded_na
frame ho1_ded_na {
    gen str12 sample = ""
    gen byte ded = .
    gen byte deh_c4_na = .
    gen long n = .
}
foreach s in risk est {
    if "`s'" == "risk" local scond "${ho1_if_condition} & !missing(dhh_owned_ind)"
    else local scond "in_sample == 1"
    foreach d in 0 1 {
        foreach na in 0 1 {
            quietly count if `scond' & Ded == `d' & Deh_c4_Na == `na'
            local n_cell = r(N)
            frame ho1_ded_na {
                local r = _N + 1
                set obs `r'
                replace sample = "`s'" in `r'
                replace ded = `d' in `r'
                replace deh_c4_na = `na' in `r'
                replace n = `n_cell' in `r'
            }
        }
    }
}
capture frame ho1_ded_na: quietly save "$dir_reg_data/diag_06_ho1_ded_na_FI.dta", replace
if _rc != 0 {
    shell rm "$dir_reg_data/diag_06_ho1_ded_na_FI.dta"
    frame ho1_ded_na: quietly save "$dir_reg_data/diag_06_ho1_ded_na_FI.dta", replace
}
frame drop ho1_ded_na

* Save sample for stimate validation
capture quietly save "$dir_reg_data/HO1a_sample", replace
if _rc != 0 {
    shell rm "$dir_reg_data/HO1a_sample.dta"
    quietly save "$dir_reg_data/HO1a_sample", replace
}

* Store model summary statistics
scalar r2_p = e(r2_p)
scalar N_sample = e(N)
scalar chi2 = e(chi2)
scalar ll = e(ll)

* FI adaptation (2026-08-02, tiinasav): record HO1's spec/fit summary - see
* the frame setup note near the top of this file. Scalars are captured into
* locals BEFORE switching into the diagreg frame - inside "frame diagreg {"
* a bare scalar name would be ambiguous with that frame's own same-named
* variable (Stata resolves to the variable, not the scalar), so referencing
* the scalars directly there would silently write missing values.
local diagreg_n      = N_sample
local diagreg_fitval = r2_p
local diagreg_chi2   = chi2
local diagreg_ll     = ll
local diagreg_ifcond "${ho1_if_condition}"
local diagreg_spec   `"`e(cmdline)'"'
frame diagreg {
    local r = _N + 1
    set obs `r'
    replace process = "HO1" in `r'
    replace n = `diagreg_n' in `r'
    replace fit_stat_name = "Pseudo R2" in `r'
    replace fit_stat_value = `diagreg_fitval' in `r'
    replace chi2 = `diagreg_chi2' in `r'
    replace loglik = `diagreg_ll' in `r'
    replace if_condition = `"`diagreg_ifcond'"' in `r'
    replace spec_cmdline = `"`diagreg_spec'"' in `r'
}


* Store results in Excel

* Store estimates
matrix b = e(b)
matrix V = e(V)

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

* FI adaptation (2026-08-06, tiinasav): persist HO1's stability scalars and
* a "PASS" check_status IMMEDIATELY, before either exit-triggering check
* below runs, at the user's request - mirrors the same fix already applied
* to H1 (05_reg_health_FI.do) and E1a/E1b/E2a (01_reg_education_FI.do):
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
capture frame diagreg: quietly save "$dir_reg_data/diag_06_regression_summary_FI.dta", replace
if _rc != 0 {
    shell rm "$dir_reg_data/diag_06_regression_summary_FI.dta"
    frame diagreg: quietly save "$dir_reg_data/diag_06_regression_summary_FI.dta", replace
}

* FI adaptation (2026-08-06, tiinasav): both checks below gated by
* home_ownership_debug_mode, at the user's request - mirrors
* health_debug_mode's own existing WARN-vs-hard-stop pattern in
* 05_reg_health_FI.do. 1 (debug, current default) downgrades a failing
* check to a warning and lets HO1 continue; 0 (production) keeps the
* original hard stop.
* Outcome of max eigenvalue test
if max_eig < 1.0e-12 {
    if ${home_ownership_debug_mode} == 1 {
        display as error "WARNING: Maximum eigenvalue is too small (`max_eig') - home_ownership_debug_mode, not halting."
        display as error "The Variance-Covariance matrix is likely singular."
        frame diagreg {
            replace check_status = "WARN: near-singular (max eigenvalue < 1e-12) - debug mode, not halted" in `=_N'
        }
        capture frame diagreg: quietly save "$dir_reg_data/diag_06_regression_summary_FI.dta", replace
        if _rc != 0 {
            shell rm "$dir_reg_data/diag_06_regression_summary_FI.dta"
            frame diagreg: quietly save "$dir_reg_data/diag_06_regression_summary_FI.dta", replace
        }
    }
    else {
        display as error "CRITICAL ERROR: Maximum eigenvalue is too small (`max_eig')."
        display as error "The Variance-Covariance matrix is likely singular."
        frame diagreg {
            replace check_status = "FAIL: near-singular (max eigenvalue < 1e-12)" in `=_N'
        }
        capture frame diagreg: quietly save "$dir_reg_data/diag_06_regression_summary_FI.dta", replace
        if _rc != 0 {
            shell rm "$dir_reg_data/diag_06_regression_summary_FI.dta"
            frame diagreg: quietly save "$dir_reg_data/diag_06_regression_summary_FI.dta", replace
        }
        exit 999
    }
}

display "Stability Check Passed: Max Eigenvalue is " max_eig

* Outcome of eigenvalue ratio test
if min_ratio < 1.0e-12 {
    if ${home_ownership_debug_mode} == 1 {
        display as error "WARNING: Matrix is ill-conditioned (home_ownership_debug_mode - not halting). Min/Max ratio: " min_ratio
        frame diagreg {
            replace check_status = "WARN: ill-conditioned (min/max ratio < 1e-12) - debug mode, not halted" in `=_N'
        }
        capture frame diagreg: quietly save "$dir_reg_data/diag_06_regression_summary_FI.dta", replace
        if _rc != 0 {
            shell rm "$dir_reg_data/diag_06_regression_summary_FI.dta"
            frame diagreg: quietly save "$dir_reg_data/diag_06_regression_summary_FI.dta", replace
        }
    }
    else {
        display as error "Matrix is ill-conditioned. Min/Max ratio: " min_ratio
        frame diagreg {
            replace check_status = "FAIL: ill-conditioned (min/max ratio < 1e-12)" in `=_N'
        }
        capture frame diagreg: quietly save "$dir_reg_data/diag_06_regression_summary_FI.dta", replace
        if _rc != 0 {
            shell rm "$dir_reg_data/diag_06_regression_summary_FI.dta"
            frame diagreg: quietly save "$dir_reg_data/diag_06_regression_summary_FI.dta", replace
        }
        exit 506
    }
}

display "Stability Check Passed. Min/Max ratio: " min_ratio

* Export into Excel
putexcel set "$dir_reg_out/reg_home_ownership", sheet("HO1") modify
putexcel B2 = matrix(b_trimmed)
putexcel C2 = matrix(V_trimmed)

* Labels
putexcel set "$dir_reg_out/reg_home_ownership", sheet("HO1") modify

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
		labels_no_bl = regexr(labels_no_bl, "^_cons", "Constant")
		labels_no_bl = regexm(labels_no_bl, "^L\.") :* (regexr(labels_no_bl, "^L\.", "") :+ "_L1") :+ (!regexm(labels_no_bl, "^L\.") :* labels_no_bl)
		labels_no_bl = regexm(labels_no_bl, "^1L.") :* (regexr(labels_no_bl, "^1L.", "") :+ "_L1") :+ (!regexm(labels_no_bl, "1L.") :* labels_no_bl)
		labels_no_bl = regexr(labels_no_bl, "_Dgn_L1$", "_Dgn")

		labels_no_bl = regexr(labels_no_bl, "EmpSpouseNotEmp_L1$", "EmployedSpouseNotEmployed_L1")
		labels_no_bl = regexr(labels_no_bl, "NotEmpSpouseEmp_L1$", "NotEmployedSpouseEmployed_L1")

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
	putexcel set "$dir_reg_out/reg_home_ownership", sheet("HO1") modify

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
putexcel set "$dir_reg_out/reg_home_ownership", sheet("Gof") modify

putexcel A3 = "HO1 - Home ownership", bold

putexcel A5 = "Pseudo R-squared"
putexcel B5 = r2_p
putexcel A6 = "N"
putexcel B6 = N_sample
putexcel E5 = "Chi^2"
putexcel F5 = chi2
putexcel E6 = "Log likelihood"
putexcel F6 = ll

* FI adaptation (2026-12-10, tiinasav): the histogram of the predicted values is
* drawn by 06B from the saved sample file (pred_hist_FI.do), so a report run
* on its own shows a current figure.

drop in_sample p
scalar drop r2_p N_sample chi2 ll

* FI adaptation (2026-08-02, tiinasav): save the accumulated spec/fit
* summary for 11B_regression_summary_FI.do to read - ordinary
* capture+shell rm+retry save (see CLAUDE.md), not postfile/postclose.
capture frame diagreg: quietly save "$dir_reg_data/diag_06_regression_summary_FI.dta", replace
if _rc != 0 {
    shell rm "$dir_reg_data/diag_06_regression_summary_FI.dta"
    frame diagreg: quietly save "$dir_reg_data/diag_06_regression_summary_FI.dta", replace
}

capture log close

* FI adaptation (2026-08-03, tiinasav): auto-generate this script's own
* summary report at the end of every run, same invocation pattern as
* 01_reg_education_FI.do calling 01B_reg_education_summary_FI.do right
* after its own "cap log close". This file's own "log using" line is
* commented out (unlike 01's), but "capture log close" is still present
* here as this file's own final cleanup step, so the call is placed
* immediately after it, matching this file's own actual ending.
* 06B is also standalone-runnable on its own (see its own CONFIGURATION
* section).
* FI adaptation (2026-09-25, tiinasav): run time of this script so far, shown
* in 06B_reg_home_ownership_summary_FI.do's report.
global rt_secs_re06 ""
if "${rt_start_re06}" != "" global rt_secs_re06 = round((clock("`c(current_date)' `c(current_time)'", "DMYhms") - ${rt_start_re06}) / 1000)
// FI adaptation (2026-12-10, tiinasav): the year-by-year fit diagnostic
// for HO1 is run by 06B itself (diag_year_fit_FI.do), so a
// summary run on its own shows a current result.
do "$dir_scripts/06B_reg_home_ownership_summary_FI.do"
