/*******************************************************************************
* PROJECT:  		SimPaths EU
* SECTION:			Retirement
* OBJECT: 			Probability of retiring by partnerhip status
* AUTHORS:			Daria Popova, Justin van de Ven, Ashley Burdett,
* 					Matteo Richiardi, Aleksandra Kolndrekaj, Tiina Sävilammi
* LAST UPDATE:		December 2026 TS
* COUNTRY: 			Finland
********************************************************************************
* NOTES:
* 		FI adaptation (2026-08-01, tiinasav): ported from
* 		input_processing/regression_estimates/PL/07_reg_retirement_PL.do.
* 		Two functional changes were made relative to the PL original:
* 		(1) $dir_input_data now resolves to data_construction/FI's own
* 		$dir_reg_data, since that pipeline's own
* 		05_drop_hholds_slice_and_refactoring_FI.do already produces this
* 		exact "${country}_pooled_ipop.dta" file (see
* 		00_master_regression_estimates_FI.do's RESOLVED note); (2) the region-dummy block
* 		(PL's `tab drgn1, gen(PL)` + manual renames assuming PL's own 4
* 		region categories in a specific order) was replaced with a plain
* 		`i.drgn1`, since FI's drgn1 (built in
* 		data_construction/FI/02_create_variables_FI.do) has only 3 region
* 		categories and no equivalent fixed rename scheme - this mirrors the
* 		same fix already applied in data_construction/FI/04_reweight_FI.do
* 		("ib10.drgn1" -> "i.drgn1"). No hardcoded numeric age literals
* 		requiring a swap to $age_can_retire/$pension_age_men/
* 		$pension_age_women were found in this file - the retirement age
* 		logic here is driven entirely through ${r1a_if_condition} /
* 		${r1b_if_condition} and pre-computed dagpns* / dagpns_y* variables,
* 		which are already correct for FI as set in
* 		00A_master_conditions_FI.do. FI adaptation (2026-10-02, tiinasav):
* 		the age thresholds behind dagpns* are now year- and sex-specific,
* 		from 00A's pension_age_table (63 to 2019, 64 from 2020 - the ages
* 		Java uses as FixedRetirementAge), no longer the flat
* 		pension_age_men / pension_age_women = 65 named above. All other statistical model
* 		specifications (spline knots, controls, year-dummy ranges) are
* 		unchanged from PL - this is a faithful structural port, not a
* 		re-estimation, since no real Finnish EU-SILC data or Stata access
* 		exists in this environment to justify changing the specification.
* 		FI's own $first_sim_year=2011/$last_sim_year=2023 match PL's year
* 		range, so the year dummies below need no changes either.
*
*******************************************************************************/

clear all
* FI adaptation (2026-09-25, tiinasav): start time of this script, for the run time
* shown in 07B_reg_retirement_summary_FI.do's report (computed right before that call).
global rt_start_re07 = clock("`c(current_date)' `c(current_time)'", "DMYhms")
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
capture log using "$dir_reg_log/reg_retirement.log", replace
if _rc != 0 {
    shell rm "$dir_reg_log/reg_retirement.log"
    log using "$dir_reg_log/reg_retirement.log", replace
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
    * 07B_reg_retirement_summary_FI.do's own summary report - persist the
    * VCV eigenvalue stability-check results each model below already
    * computes and displays (max eigenvalue, min/max ratio), so the report
    * can show them without re-running anything. No new computation. Mirrors
    * the same addition already made in 01_reg_education_FI.do.
    gen double stability_max_eig = .
    gen double stability_min_ratio = .
    * FI adaptation (2026-08-03, tiinasav): correlation-diagnostic columns
    * for R1b's own ill-conditioning check (added below), mirroring the same
    * addition already made in 05_reg_health_FI.do for H1 - highest
    * |correlation| between any two trimmed coefficients, and its position
    * pair, for 07B_reg_retirement_summary_FI.do's own summary report.
    gen double corr_best_abs = .
    gen double corr_pos_i = .
    gen double corr_pos_j = .
    * FI adaptation (2026-08-03, tiinasav): PASS/FAIL status column, mirroring
    * 05_reg_health_FI.do's own fix - previously R1a/R1b's stability values
    * were only written to this frame AFTER both eigenvalue checks passed, so
    * a FAILING run (exit 999/506) left this frame's row for that model with
    * no stability/correlation values at all, and the frame was never saved
    * to disk either (the exit halts the do-file before reaching that final
    * save) - a real run confirmed this exact gap for R1b. check_status
    * starts as "PASS" and both it and the stability/corr values are now
    * persisted (with an immediate re-save) right after computing them,
    * before either exit-triggering check runs.
    gen str64 check_status = ""
}


/********************************* SET EXCEL FILE *****************************/

* Info sheet
putexcel set "$dir_reg_out/reg_retirement", sheet("Info") replace
putexcel A1 = "Description:", bold
putexcel B1 = "Model parameters governing projection of retirement"

putexcel A2 = "Authors:", bold
putexcel B2 = "Ashley Burdett, Aleksandra Kolndrekaj"
putexcel A3 = "Last edit:", bold
putexcel B3 = "12 Jan 2016 AB"

putexcel A5 = "Process:", bold
putexcel B5 = "Description:", bold
putexcel A6 = "R1a"
putexcel B6 = "Probit regression estimates of the probability of retiring, single individuals aged 50+ not yet retired"
putexcel A7 = "R1b"
putexcel B7 = "Probit regression estimates of the probability of retiring, partnered individuals aged 50+ not yet retired"
putexcel A10 = "Notes:", bold
* FI adaptation (2026-08-01, tiinasav): PL's region note referenced its own
* PL4/PL5/PL6/PL10 rename scheme, which no longer applies now that $regions
* uses plain i.drgn1 (see REGION DUMMIES note below) - updated to describe
* FI's own region categories instead.
* FI adaptation (2026-09-04, tiinasav): drgn1 restored to 4 NUTS2012 groups,
* numbered to match EUROMOD's own donor-file region variable (see
* data_construction/FI/02_create_variables_FI.do's REGION section) - was 3.
putexcel B10 = "Regions: drgn1 = 1 Länsi-Suomi (FI19), 2 Helsinki-Uusimaa (FI1B), 3 Etelä-Suomi (FI18/FI1C), 4 Pohjois- ja Itä-Suomi (FI13/FI1A/FI1D); Stata's i.drgn1 picks the omitted (base) category automatically."

putexcel set "$dir_reg_out/reg_retirement", sheet("Gof") modify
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
// FI adaptation (2026-12-21, tiinasav): dhesp, dehsp_c3, dehsp_c4 and lesdf_c4 added. 02 sets them to -9 for
// persons without a partner, so the "tab ..., gen()" dummies below got a
// first dummy for -9 and every name was shifted by one (Dhesp_Poor was
// really "no partner"). The dummies are not used in R1a or R1b, so the
// estimates do not change.
recode dgn dag dagsq deh_c3 deh_c4 dagpns ydses_c5 dlltsd drgn1 stm ///
	dcpst drtren dagpns_sp lessp_c3 dlltsd_sp dcpst dagpns_y dagpns_y1 ///
	dagpns_y_sp dagpns_y1_sp dhesp dehsp_c3 dehsp_c4 lesdf_c4 (-9=.)

* Set data
xtset idperson swv
sort idperson swv

* Sample selection
drop if dag < 16

* Adjust variables

* Time variables
* Centre year around 2000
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


gen lesnr_c2 = .
replace lesnr_c2 = 0 if les_c4 == 1
replace lesnr_c2 = 1 if inrange(les_c4,2,3)

* Labeling and formating variables
label def jbf 1 "Employed" 2 "Student" 3 "Not Employed"
label def edd 1 "Degree"	2 "High school" ///
				3 "Other/No Qualification"
label def gdr 1  "Male" 0 "Female"
label def yn	1 "Yes" 0 "No"
label def hht 1 "Couples with No Children" 2 "Couples with Children" ///
				3 "Single with No Children" 4 "Single with Children"

label val dgn gdr
label val drgn1 rgna
label val les_c3 lessp_c3 jbf
label val deh_c3 dehsp_c3 edd
label val dcpen dcpex dlrtrd dagpns dagpns_sp yn
label val dhhtp_c4 hht

label var dgn "Gender"
label var dag "Age"
label var dagsq "Age Squared"
label var drgn1 "Region"
label var stm "Year"
label var les_c3 "Employment Status: 3 Category"
label var dhe "Self-rated Health"
label var deh_c3 "Educational Attainment: 3 Category"
label var dhhtp_c4 "Household Type: 4 Category"

* Alter names and create dummies for automatic labelling
gen Dgn = dgn

gen Dag = dag

* FI adaptation (2026-08-03, tiinasav): R1a's own VCV eigenvalue check failed
* (min/max ratio 9.34e-13) - the correlation diagnostic (mirroring H1's in
* 05_reg_health_FI.do) pinpointed this to Dag/Dag_sq at correlation -0.9995,
* the classic uncentered-age/age-squared collinearity: R1a/R1b's sample is
* restricted to a narrow age range (50+, via ${age_can_retire}), and raw age
* is nearly linear in raw age-squared over a narrow range far from zero.
* Fix: centre age on $age_can_retire before squaring - Dag_c replaces raw
* Dag as BOTH models' linear age term (below), so the quadratic expansion is
* computed from the centred value, not the raw one. This is a pure
* reparameterisation (same fitted values/predictions as the raw-age
* version, just numerically better-conditioned coefficient estimates) - not
* a specification change, unlike the health-model decisions earlier.
* CONFIRMED (2026-09-10, tiinasav): both R1a's and R1b's own VCV eigenvalue
* checks now pass with Dag_c/Dag_c_sq in place.
* FI adaptation (2026-09-10, tiinasav): renamed the squared term below from
* Dag_sq to Dag_c_sq. Every other model in this pipeline exports a Dag_sq
* that means RAW age-squared, with its own Person.java case; reusing that
* name here for the CENTRED age-squared would have silently applied this
* model's coefficient to the wrong quantity downstream. Dag_c and Dag_c_sq
* now each have their own matching Person.java case.
* Age is recentred on the retirement-eligibility threshold before squaring,
* to distinguish early- from late-retirement age effects (sign of Dag_c)
* and to remove the age/age-squared collinearity described above.
gen Dag_c = Dag - ${age_can_retire}

gen Dag_c_sq = Dag_c^2

* FI adaptation (2026-08-01, tiinasav): PL's original built region dummies
* via `tab drgn1, gen(PL)` followed by a manual rename chain that assumed
* PL's own specific number/order of region categories (4 regions, remapped
* PL1..PL5 -> PL2/PL4/PL5/PL6/PL10). FI's own drgn1 (built in
* data_construction/FI/02_create_variables_FI.do) has its own 4 categories
* (1 Länsi-Suomi, 2 Helsinki-Uusimaa, 3 Etelä-Suomi, 4 Pohjois- ja
* Itä-Suomi), so that rename scheme does not carry over. As already done
* for this same problem in data_construction/FI/04_reweight_FI.do
* ("ib10.drgn1" -> "i.drgn1"), skip the manual tab/rename entirely and use
* the raw factor variable, letting Stata pick its own valid base category.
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
//rename Les_c3_3 Les_c3_NotEmployed

tab les_c4, gen(Les_c4_)
rename Les_c4_1 Les_c4_Employed
rename Les_c4_2 Les_c4_Student
//rename Les_c4_3 Les_c4_NotEmployed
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

tab dehsp_c4, gen(Dehsp_c4_)
rename Dehsp_c4_1 Dehsp_c4_Na
rename Dehsp_c4_2 Dehsp_c4_High
rename Dehsp_c4_3 Dehsp_c4_Medium
rename Dehsp_c4_4 Dehsp_c4_Low

tab lesdf_c4, gen(Lesdf_c4_)
rename Lesdf_c4_1 Lesdf_c4_BothEmployed
rename Lesdf_c4_2 Lesdf_c4_EmpSpouseNotEmp
rename Lesdf_c4_3 Lesdf_c4_NotEmpSpouseEmp
rename Lesdf_c4_4 Lesdf_c4_BothNotEmployed

tab dcpst, gen(Dcpst_)
rename Dcpst_1 Dcpst_Partnered
rename Dcpst_2 Dcpst_Single

tab lessp_c3, gen(Lessp_c3_)
rename Lessp_c3_1 Lessp_c3_Employed
rename Lessp_c3_2 Lessp_c3_Student
rename Lessp_c3_3 Lessp_c3_NotEmployed

gen Dnc = dnc

gen Dnc02 = dnc02

gen Year_transformed = stm

gen Post2015 = (stm >= 16)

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

gen Elig_pen = dagpns_y

gen Elig_pen_L1 = dagpns_y1

gen Reached_Retirement_Age = dagpns

// FI adaptation (2026-12-22, tiinasav): PL builds this from lesnr_c2, which is 1 for
// students and not employed and missing for the retired. Java's Les_c3_NotEmployed_L1
// and Reached_Retirement_Age_Les_c3_NotEmployed_L1 are 1 for not employed or retired
// (Les_c4) and 0 for students, so the estimates and the simulation disagreed for both.
// Built here from les_c4 as Java does. SimPathsEU fixed the same mismatch in PL's
// script on 2026-11-27 (0a7013c); see CHANGES_FI_EU.md, section 2.
gen Les_c3_NotEmployed = inlist(les_c4, 3, 4) if inlist(les_c4, 1, 2, 3, 4)

gen Dlltsd = dlltsd

gen Reached_Retirement_Age_Sp = dagpns_sp

gen Elig_pen_Sp = dagpns_y_sp

gen Elig_pen_L1_Sp = dagpns_y1_sp

gen Dlltsdsp = dlltsd_sp

* Create interactions
cap gen Reached_Retirement_Age_Les = Reached_Retirement_Age * ///
	l.Les_c3_NotEmployed


/***************************** PRELIMINARY ANALYSIS ***************************/

/*
* Age at retirement


* Pooled
twoway (histogram dag if dgn == 1 & drtren == 1, fraction color(blue%50)) ///
	(histogram dag if dgn == 0 & drtren == 1, fraction color(red%50)), ///
	legend(label(1 "men") label(2 "women")) ///
	title("Age at retirement") ytitle("Frequency") ///
	name("retAll", replace)
	graph export "$dir_reg_out/graphs/retirement_age_pooled.png", as(png) name(retAll) replace


* By year
forvalues y = 2010/2023 {
	twoway (histogram dag if dgn == 1 & drtren == 1 & swv == `y', fraction color(blue%50)) ///
		(histogram dag if dgn == 0 & drtren == 1 & swv == `y', fraction color(red%50)), ///
		legend(label(1 "men") label(2 "women")) ///
		title("Age at retirement, `y'") ytitle("Frequency") ///
		name("ret`y'", replace)
}

graph combine ret2010 ret2011 ret2012 ret2013 ret2014 ret2015 ret2016 ret2017 ret2018 ret2019 ret2020 ret2021 ret2022 ret2023
*/


/********************************** ESTIMATION ********************************/

/****************** R1a: PROBABILITY OF RETIREMENT, SINGLE ********************/

xtset idperson swv

* ------------------------------------------------------------
* YEAR DUMMY SPECIFICATIONS (COUNTRY-SPECIFIC)
* ------------------------------------------------------------
* FI adaptation (2026-08-26, tiinasav): Post2015 removed from this
* model's (R1a) own estimation varlist below. Post2015 (PL-inherited:
* gen Post2015 = (stm >= 16), i.e. "year 2016 onward") captured Poland's
* real 2013-2017 statutory retirement-age increase (65/60 -> approx.
* 66/61) and its 1.10.2017 reversal back to 65/60 - a Polish law with no
* Finnish equivalent. FI's own Table 5B (02B_panel_summary_FI.do) and
* Table 25 (age x panel-year employment matrix) show no comparable
* post-2015 level shift in the raw retirement data, so it is dropped
* here rather than kept unexplained. The "gen Post2015 = ..." line
* itself (see the "Year dummies" section above) is left in place, so
* this can be re-added in one line if a future check finds evidence for
* it. See CHANGES_TO_CODE.md.
*
* How to add a country-specific year term to any model in this file (or
* another regression_estimates/FI do-file):
*   Yxxxx             single-year outlier dummy. Already generated for
*                      every year in first_sim_year-last_sim_year (see
*                      the "Year dummies" loop above) - just add the
*                      name to the estimation varlist, e.g. Y2020.
*   Postxxxx           step-shift dummy, "from year xxxx onward". Not
*                      auto-generated - add explicitly, e.g.:
*                        gen Post2015 = (stm >= 16)   // stm = years since 2000
*   Intervalxxxxyyyy   closed year-range dummy, xxxx-yyyy inclusive.
*                      Not auto-generated - add explicitly, e.g.:
*                        gen Interval20162017 = inrange(stm, 16, 17)
* Repeat this same "YEAR DUMMY SPECIFICATIONS (COUNTRY-SPECIFIC)"
* heading at every future FI-specific year-term edit in this codebase,
* so they are easy to find and list in the user guide.
// FI adaptation (2026-10-01, tiinasav): added Y2020 and Y2021 (COVID years; 2021 is also
// the EU-SILC register-based activity status break) at the user's request -
// SimPathsEU's original convention (still in EL/HU/IT and in PL before its
// 2026-01 re-estimation, which dropped them without a documented reason).
// Java already knows Y2020/Y2021 (Person.DoublesVariables). See TODO.md.
probit drtren i.Dgn Dag_c Dag_c_sq i.Elig_pen i.Elig_pen_L1 li.Deh_c4_Medium ///
	li.Deh_c4_Low i.Reached_Retirement_Age li.Les_c3_NotEmployed ///
	li.Ydses_c5_Q2 li.Ydses_c5_Q3 li.Ydses_c5_Q4 li.Ydses_c5_Q5 li.Dlltsd ///
	$regions Year_transformed Y2020 Y2021 ///  Post2015 commented out - see "YEAR DUMMY SPECIFICATIONS (COUNTRY-SPECIFIC)" comment above
	if ${r1a_if_condition} [pw=dwt], vce(robust)

* Save raw results
matrix results = r(table)
matrix results = results[1..6,1...]'

putexcel set "$dir_raw_results/retirement/retirement", ///
	sheet("Process R1a") replace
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
* evidently writes its own R1a.txt more than once per call (draft pass,
* then final pass) - the second write hits a file outreg2 itself just
* created moments earlier in the SAME call. Fix: let outreg2 write to a
* LOCAL (non-FUSE) /tmp path instead, then copy only the finished .doc
* across to the real destination afterward - a single write to that path.
local tmp_r1a "/tmp/simpathsfi_outreg2_R1a"
capture confirm file "`tmp_r1a'.doc"
if _rc == 0 shell rm "`tmp_r1a'.doc"
capture confirm file "`tmp_r1a'.txt"
if _rc == 0 shell rm "`tmp_r1a'.txt"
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
outreg2 using "`tmp_r1a'.doc", replace stats(coef se pval) ///
title("Process R1a: Probability of Retirement, Single") ///
	ctitle(Retire) label side dec(2) noparen ///
	`addstat_clause' ///
	addnote(`"Note: Regression if condition = (${r1a_if_condition})"')

capture confirm file "$dir_raw_results/retirement/R1a.doc"
if _rc == 0 shell rm "$dir_raw_results/retirement/R1a.doc"
shell cp "`tmp_r1a'.doc" "$dir_raw_results/retirement/R1a.doc"

* Save sample inclusion indicator and predicted probabilities
gen in_sample = e(sample)
predict p

* Save sample for estimate validation
capture quietly save "$dir_reg_data/R1a_sample", replace
if _rc != 0 {
	shell rm "$dir_reg_data/R1a_sample.dta"
	quietly save "$dir_reg_data/R1a_sample", replace
}

* Store model summary statistics
scalar r2_p = e(r2_p)
scalar N_sample = e(N)
scalar chi2 = e(chi2)
scalar ll = e(ll)

* FI adaptation (2026-08-02, tiinasav): record R1a's spec/fit summary - see
* the frame setup note near the top of this file. Scalars are captured into
* locals BEFORE switching into the diagreg frame - inside "frame diagreg {"
* a bare scalar name would be ambiguous with that frame's own same-named
* variable (Stata resolves to the variable, not the scalar), so referencing
* the scalars directly there would silently write missing values.
local diagreg_n      = N_sample
local diagreg_fitval = r2_p
local diagreg_chi2   = chi2
local diagreg_ll     = ll
local diagreg_ifcond "${r1a_if_condition}"
local diagreg_spec   `"`e(cmdline)'"'
frame diagreg {
    local r = _N + 1
    set obs `r'
    replace process = "R1a" in `r'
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

* FI adaptation (2026-08-03, tiinasav): correlation diagnostic, mirroring
* H1's in 05_reg_health_FI.do and R1b's own copy further below - see R1b's
* note for the full rationale. R1a is a plain probit, so this is the
* simple form (straight off V_trimmed, no gologit2 pl()-structure masking).
mata:
    Vc = st_matrix("V_trimmed")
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

    nonzero_b_flag = st_matrix("nonzero_b_flag")'
    stripe = st_matrixcolstripe("e(b)")
    varnames = stripe[.,2]
    varnames_no_bl = select(varnames, nonzero_b_flag :== 1)
    labels_no_bl = usubinstr(varnames_no_bl, "1.", "", 1)
    labels_no_bl = regexr(labels_no_bl, "^_cons", "Constant")
    labels_no_bl = regexm(labels_no_bl, "^L\.") :* (regexr(labels_no_bl, "^L\.", "") :+ "_L1") :+ (!regexm(labels_no_bl, "^L\.") :* labels_no_bl)
    labels_no_bl = regexm(labels_no_bl, "^1L.") :* (regexr(labels_no_bl, "^1L.", "") :+ "_L1") :+ (!regexm(labels_no_bl, "1L.") :* labels_no_bl)
    labels_no_bl = regexr(labels_no_bl, "_Dgn_L1$", "_Dgn")

    // FI adaptation (2026-09-09, tiinasav): $regions ("i.drgn1", a raw
    // 4-level factor variable) is not caught by the generic "1." stripping
    // above, which only ever removes a level-1 prefix - so levels 2/3/4
    // need their own explicit map to the Java-compatible FI1B/FI1C/FI1D
    // dummy names, exactly as already fixed in 05_reg_health_FI.do (H1) and
    // 08_reg_wages_FI.do (wages) - see CHANGES_TO_CODE.md for the audit
    // that found this same gap here.
    labels_no_bl = regexr(labels_no_bl, "^${drgn1_lvl2}\.drgn1$", "${drgn1_lvl2_name}")
    labels_no_bl = regexr(labels_no_bl, "^${drgn1_lvl3}\.drgn1$", "${drgn1_lvl3_name}")
    labels_no_bl = regexr(labels_no_bl, "^${drgn1_lvl4}\.drgn1$", "${drgn1_lvl4_name}")

    printf("Diagnostic: position %g = %s, position %g = %s.\n", best_i, labels_no_bl[best_i], best_j, labels_no_bl[best_j])

    st_numscalar("corr_best_abs_s", abs(best_r))
    st_numscalar("corr_pos_i_s", best_i)
    st_numscalar("corr_pos_j_s", best_j)

    // FI adaptation (2026-08-07, tiinasav): export the FULL corr_mat/
    // labels_no_bl (not just the single best_r/i/j extreme above), at the
    // user's request, mirroring 05_reg_health_FI.do's own H1 matrix export -
    // for 07B_reg_retirement_summary_FI.do's own post-estimation
    // coefficient correlation matrix.
    st_numscalar("vtrim_n", n)
    st_matrix("vtrim_corr", corr_mat)
    for (i=1; i<=n; i++) {
        st_local("vtrim_lbl" + strofreal(i), labels_no_bl[i])
    }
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

* FI adaptation (2026-08-03, tiinasav): persist R1a's stability/correlation
* scalars and a "PASS" check_status IMMEDIATELY, before either exit-
* triggering check below runs - see R1b's own note further below for the
* full rationale (a FAILING run previously left this frame's row empty and
* was never saved to disk at all, since exit halts the do-file first).
local diagreg_maxeig    = max_eig
local diagreg_minratio  = min_ratio
local diagreg_corrabs   = corr_best_abs_s
local diagreg_corri     = corr_pos_i_s
local diagreg_corrj     = corr_pos_j_s
frame diagreg {
    replace stability_max_eig   = `diagreg_maxeig'   in `=_N'
    replace stability_min_ratio = `diagreg_minratio' in `=_N'
    replace corr_best_abs       = `diagreg_corrabs'   in `=_N'
    replace corr_pos_i          = `diagreg_corri'     in `=_N'
    replace corr_pos_j          = `diagreg_corrj'     in `=_N'
    replace check_status        = "PASS"              in `=_N'
}
capture frame diagreg: quietly save "$dir_reg_data/diag_07_regression_summary_FI.dta", replace
if _rc != 0 {
    shell rm "$dir_reg_data/diag_07_regression_summary_FI.dta"
    frame diagreg: quietly save "$dir_reg_data/diag_07_regression_summary_FI.dta", replace
}

* FI adaptation (2026-08-07, tiinasav): persist R1a's full trimmed-
* coefficient correlation matrix (corr_mat/labels_no_bl, just exported
* above) to its own diag file, at the user's request, mirroring
* 05_reg_health_FI.do's own H1 export - long format (one row per i<j pair,
* model/var1/var2/corr) for 07B_reg_retirement_summary_FI.do to render as a
* matrix. Own file (diag_vtrimmed_corr_retirement_FI.dta), not
* 05_reg_health_FI.do's diag_vtrimmed_corr_FI.dta - each script owns its
* own diag file throughout this pipeline so two scripts run in the same
* session never overwrite each other's rows. Idempotent per model (drops
* any existing "R1a" rows before appending fresh ones) so this survives a
* re-run of R1a alone without disturbing R1b's own rows already in this
* file, same pattern check_collinearity_FI used to follow.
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
            replace model = "R1a" in `vtrim_N'
            replace var1 = "`vtrim_v1'" in `vtrim_N'
            replace var2 = "`vtrim_v2'" in `vtrim_N'
            if `vtrim_rij' < . replace corr = `vtrim_rij' in `vtrim_N'
        }
    }
}
local vtrim_diagfile "$dir_reg_data/diag_vtrimmed_corr_retirement_FI.dta"
capture confirm file "`vtrim_diagfile'"
if _rc == 0 {
    tempname vtrimoldf
    tempfile vtrimotherrows
    frame create `vtrimoldf'
    frame `vtrimoldf' {
        quietly use "`vtrim_diagfile'", clear
        quietly drop if model == "R1a"
        quietly save "`vtrimotherrows'", replace
    }
    frame drop `vtrimoldf'
    frame `vtrimf' {
        quietly append using "`vtrimotherrows'"
    }
}
capture frame `vtrimf': quietly save "`vtrim_diagfile'", replace
if _rc != 0 {
    shell rm "`vtrim_diagfile'"
    frame `vtrimf': quietly save "`vtrim_diagfile'", replace
}
frame drop `vtrimf'

* FI adaptation (2026-08-06, tiinasav): both checks below gated by
* retirement_debug_mode, at the user's request - mirrors health_debug_mode's
* own existing WARN-vs-hard-stop pattern in 05_reg_health_FI.do. 1 (debug,
* current default) downgrades a failing check to a warning and lets R1a
* continue; 0 (production) keeps the original hard stop.
* Outcome of max eigenvalue test
if max_eig < 1.0e-12 {
    if ${retirement_debug_mode} == 1 {
        display as error "WARNING: Maximum eigenvalue is too small (`max_eig') - retirement_debug_mode, not halting."
        display as error "The Variance-Covariance matrix is likely singular."
        frame diagreg {
            replace check_status = "WARN: near-singular (max eigenvalue < 1e-12) - debug mode, not halted" in `=_N'
        }
        capture frame diagreg: quietly save "$dir_reg_data/diag_07_regression_summary_FI.dta", replace
        if _rc != 0 {
            shell rm "$dir_reg_data/diag_07_regression_summary_FI.dta"
            frame diagreg: quietly save "$dir_reg_data/diag_07_regression_summary_FI.dta", replace
        }
    }
    else {
        display as error "CRITICAL ERROR: Maximum eigenvalue is too small (`max_eig')."
        display as error "The Variance-Covariance matrix is likely singular."
        frame diagreg {
            replace check_status = "FAIL: near-singular (max eigenvalue < 1e-12)" in `=_N'
        }
        capture frame diagreg: quietly save "$dir_reg_data/diag_07_regression_summary_FI.dta", replace
        if _rc != 0 {
            shell rm "$dir_reg_data/diag_07_regression_summary_FI.dta"
            frame diagreg: quietly save "$dir_reg_data/diag_07_regression_summary_FI.dta", replace
        }
        exit 999
    }
}

display "Stability Check Passed: Max Eigenvalue is " max_eig

* Outcome of eigenvalue ratio test
if min_ratio < 1.0e-12 {
    if ${retirement_debug_mode} == 1 {
        display as error "WARNING: Matrix is ill-conditioned (retirement_debug_mode - not halting). Min/Max ratio: " min_ratio
        frame diagreg {
            replace check_status = "WARN: ill-conditioned (min/max ratio < 1e-12) - debug mode, not halted" in `=_N'
        }
        capture frame diagreg: quietly save "$dir_reg_data/diag_07_regression_summary_FI.dta", replace
        if _rc != 0 {
            shell rm "$dir_reg_data/diag_07_regression_summary_FI.dta"
            frame diagreg: quietly save "$dir_reg_data/diag_07_regression_summary_FI.dta", replace
        }
    }
    else {
        display as error "Matrix is ill-conditioned. Min/Max ratio: " min_ratio
        frame diagreg {
            replace check_status = "FAIL: ill-conditioned (min/max ratio < 1e-12)" in `=_N'
        }
        capture frame diagreg: quietly save "$dir_reg_data/diag_07_regression_summary_FI.dta", replace
        if _rc != 0 {
            shell rm "$dir_reg_data/diag_07_regression_summary_FI.dta"
            frame diagreg: quietly save "$dir_reg_data/diag_07_regression_summary_FI.dta", replace
        }
        exit 506
    }
}

display "Stability Check Passed. Min/Max ratio: " min_ratio

* Export into Excel
putexcel set "$dir_reg_out/reg_retirement", sheet("R1a") modify
putexcel B2 = matrix(b_trimmed)
putexcel C2 = matrix(V_trimmed)

* Labels
putexcel set "$dir_reg_out/reg_retirement", sheet("R1a") modify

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
	putexcel set "$dir_reg_out/reg_retirement", sheet("R1a") modify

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
putexcel set "$dir_reg_out/reg_retirement", sheet("Gof") modify

putexcel A3 = "R1a - Retirement single", bold

putexcel A5 = "Pseudo R-squared"
putexcel B5 = r2_p
putexcel A6 = "N"
putexcel B6 = N_sample
putexcel E5 = "Chi^2"
putexcel F5 = chi2
putexcel E6 = "Log likelihood"
putexcel F6 = ll

* FI adaptation (2026-12-10, tiinasav): the histogram of the predicted values is
* drawn by 07B from the saved sample file (pred_hist_FI.do), so a report run
* on its own shows a current figure.

* Clean up
drop in_sample p
scalar drop _all
matrix drop _all
frame drop temp_frame


/***************** R1b: PROBABILITY OF RETIREMENT, PARTNERED ******************/

xtset idperson swv

* Estimation
// FI adaptation (2026-10-01, tiinasav): added Y2020 and Y2021 (COVID years; 2021 is also
// the EU-SILC register-based activity status break) at the user's request -
// SimPathsEU's original convention (still in EL/HU/IT and in PL before its
// 2026-01 re-estimation, which dropped them without a documented reason).
// Java already knows Y2020/Y2021 (Person.DoublesVariables). See TODO.md.
// FI adaptation (2026-10-01, tiinasav): removed Y2022 and Y2023 at the user's
// request - added by PL's 2026-01 re-estimation with no documented reason
// (last two sample years). Whether FI's last years deviate from the trend is
// checked with diag_year_fit_FI.do.
probit drtren i.Dgn Dag_c Dag_c_sq i.Elig_pen i.Elig_pen_L1 ///
	li.Deh_c4_Medium li.Deh_c4_Low i.Reached_Retirement_Age ///
	li.Les_c3_NotEmployed i.Reached_Retirement_Age_Les ///
	li.Ydses_c5_Q2 li.Ydses_c5_Q3 li.Ydses_c5_Q4 li.Ydses_c5_Q5 ///
	li.Dlltsd i.Reached_Retirement_Age_Sp i.Elig_pen_Sp i.Elig_pen_L1_Sp ///
	li.Lessp_c3_Student li.Lessp_c3_NotEmployed li.Dlltsdsp ///
	$regions Year_transformed Y2020 Y2021 if ///
	${r1b_if_condition} [pweight = dwt], vce(robust)

// Year_transformed Year_transformed_sq

* Save raw results
matrix results = r(table)
matrix results = results[1..6,1...]'

putexcel set "$dir_raw_results/retirement/retirement", ///
	sheet("Process R1b") modify
putexcel A3 = matrix(results), names nformat(number_d2)
putexcel J4 = matrix(e(V))

* FI adaptation (2026-08-02, tiinasav): see R1a's own note above on why
* outreg2 writes to a local /tmp path first, then gets copied to the real
* destination.
local tmp_r1b "/tmp/simpathsfi_outreg2_R1b"
capture confirm file "`tmp_r1b'.doc"
if _rc == 0 shell rm "`tmp_r1b'.doc"
capture confirm file "`tmp_r1b'.txt"
if _rc == 0 shell rm "`tmp_r1b'.txt"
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
outreg2 using "`tmp_r1b'.doc", replace stats(coef se pval) ///
title("Process R1b: Probability of Retirement, Partnered") ///
	ctitle(Retire) label side dec(2) noparen ///
	`addstat_clause' ///
	addnote(`"Note: Regression if condition = (${r1b_if_condition})"')

capture confirm file "$dir_raw_results/retirement/R1b.doc"
if _rc == 0 shell rm "$dir_raw_results/retirement/R1b.doc"
shell cp "`tmp_r1b'.doc" "$dir_raw_results/retirement/R1b.doc"

* Save sample inclusion indicator and predicted probabilities
gen in_sample = e(sample)
predict p

graph bar (mean) drtren p if in_sample, over(dag, label(labsize(vsmall)))  ///
	legend(label(1 "observed") label(2 "predicted"))

graph drop _all

* Save sample for estiamte validation
capture quietly save "$dir_reg_data/R1b_sample", replace
if _rc != 0 {
	shell rm "$dir_reg_data/R1b_sample.dta"
	quietly save "$dir_reg_data/R1b_sample", replace
}

* Store model summary statistics
scalar r2_p = e(r2_p)
scalar N_sample = e(N)
scalar chi2 = e(chi2)
scalar ll = e(ll)

* FI adaptation (2026-08-02, tiinasav): record R1b's spec/fit summary - see
* the frame setup note near the top of this file.
local diagreg_n      = N_sample
local diagreg_fitval = r2_p
local diagreg_chi2   = chi2
local diagreg_ll     = ll
local diagreg_ifcond "${r1b_if_condition}"
local diagreg_spec   `"`e(cmdline)'"'
frame diagreg {
    local r = _N + 1
    set obs `r'
    replace process = "R1b" in `r'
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

* FI adaptation (2026-08-03, tiinasav): correlation diagnostic, mirroring the
* one added to H1 in 05_reg_health_FI.do after that model hit the same class
* of ill-conditioning - computes the correlation matrix implied by
* V_trimmed (cov2corr) and reports the single highest-|correlation| pair of
* trimmed coefficients, by NAME (duplicating the label-construction logic
* further below - same reasoning as 05's own note: a failing run exits
* before that Labels section ever runs, so the Excel sheet's REGRESSOR
* column is never populated to cross-reference against). R1b is a plain
* probit (no gologit2 pl()-structure masking needed, unlike H1), so this is
* simpler than H1's version - straight off V_trimmed, no structure matrix.
mata:
    Vc = st_matrix("V_trimmed")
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

    nonzero_b_flag = st_matrix("nonzero_b_flag")'
    stripe = st_matrixcolstripe("e(b)")
    varnames = stripe[.,2]
    varnames_no_bl = select(varnames, nonzero_b_flag :== 1)
    labels_no_bl = usubinstr(varnames_no_bl, "1.", "", 1)
    labels_no_bl = regexr(labels_no_bl, "^_cons", "Constant")
    labels_no_bl = regexm(labels_no_bl, "^L\.") :* (regexr(labels_no_bl, "^L\.", "") :+ "_L1") :+ (!regexm(labels_no_bl, "^L\.") :* labels_no_bl)
    labels_no_bl = regexm(labels_no_bl, "^1L.") :* (regexr(labels_no_bl, "^1L.", "") :+ "_L1") :+ (!regexm(labels_no_bl, "1L.") :* labels_no_bl)
    labels_no_bl = regexr(labels_no_bl, "_Dgn_L1$", "_Dgn")

    // FI adaptation (2026-09-09, tiinasav): $regions ("i.drgn1", a raw
    // 4-level factor variable) is not caught by the generic "1." stripping
    // above, which only ever removes a level-1 prefix - so levels 2/3/4
    // need their own explicit map to the Java-compatible FI1B/FI1C/FI1D
    // dummy names, exactly as already fixed in 05_reg_health_FI.do (H1) and
    // 08_reg_wages_FI.do (wages) - see CHANGES_TO_CODE.md for the audit
    // that found this same gap here.
    labels_no_bl = regexr(labels_no_bl, "^${drgn1_lvl2}\.drgn1$", "${drgn1_lvl2_name}")
    labels_no_bl = regexr(labels_no_bl, "^${drgn1_lvl3}\.drgn1$", "${drgn1_lvl3_name}")
    labels_no_bl = regexr(labels_no_bl, "^${drgn1_lvl4}\.drgn1$", "${drgn1_lvl4_name}")

    printf("Diagnostic: position %g = %s, position %g = %s.\n", best_i, labels_no_bl[best_i], best_j, labels_no_bl[best_j])

    st_numscalar("corr_best_abs_s", abs(best_r))
    st_numscalar("corr_pos_i_s", best_i)
    st_numscalar("corr_pos_j_s", best_j)

    // FI adaptation (2026-08-07, tiinasav): export the FULL corr_mat/
    // labels_no_bl (not just the single best_r/i/j extreme above), at the
    // user's request, mirroring R1a's own export above - for
    // 07B_reg_retirement_summary_FI.do's own post-estimation coefficient
    // correlation matrix.
    st_numscalar("vtrim_n", n)
    st_matrix("vtrim_corr", corr_mat)
    for (i=1; i<=n; i++) {
        st_local("vtrim_lbl" + strofreal(i), labels_no_bl[i])
    }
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

* FI adaptation (2026-08-03, tiinasav): persist R1b's stability/correlation
* scalars and a "PASS" check_status IMMEDIATELY, before either exit-
* triggering check below runs - previously these were only written AFTER
* both checks passed, so a FAILING run (like the one that surfaced this
* exact ill-conditioning) left this frame's row empty and the frame was
* never saved to disk at all (exit halts the do-file before reaching the
* final save at the end of this script). Mirrors the same fix already
* applied to R1a above and to H1 in 05_reg_health_FI.do.
local diagreg_maxeig    = max_eig
local diagreg_minratio  = min_ratio
local diagreg_corrabs   = corr_best_abs_s
local diagreg_corri     = corr_pos_i_s
local diagreg_corrj     = corr_pos_j_s
frame diagreg {
    replace stability_max_eig   = `diagreg_maxeig'   in `=_N'
    replace stability_min_ratio = `diagreg_minratio' in `=_N'
    replace corr_best_abs       = `diagreg_corrabs'   in `=_N'
    replace corr_pos_i          = `diagreg_corri'     in `=_N'
    replace corr_pos_j          = `diagreg_corrj'     in `=_N'
    replace check_status        = "PASS"              in `=_N'
}
capture frame diagreg: quietly save "$dir_reg_data/diag_07_regression_summary_FI.dta", replace
if _rc != 0 {
    shell rm "$dir_reg_data/diag_07_regression_summary_FI.dta"
    frame diagreg: quietly save "$dir_reg_data/diag_07_regression_summary_FI.dta", replace
}

* FI adaptation (2026-08-07, tiinasav): persist R1b's full trimmed-
* coefficient correlation matrix (corr_mat/labels_no_bl, just exported
* above) into the SAME diag_vtrimmed_corr_retirement_FI.dta R1a's own block
* above wrote, at the user's request - idempotent per model (drops any
* existing "R1b" rows before appending fresh ones), same pattern
* check_collinearity_FI used to follow, so re-running R1b alone never
* disturbs R1a's own rows already in this file.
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
            replace model = "R1b" in `vtrim_N'
            replace var1 = "`vtrim_v1'" in `vtrim_N'
            replace var2 = "`vtrim_v2'" in `vtrim_N'
            if `vtrim_rij' < . replace corr = `vtrim_rij' in `vtrim_N'
        }
    }
}
local vtrim_diagfile "$dir_reg_data/diag_vtrimmed_corr_retirement_FI.dta"
capture confirm file "`vtrim_diagfile'"
if _rc == 0 {
    tempname vtrimoldf
    tempfile vtrimotherrows
    frame create `vtrimoldf'
    frame `vtrimoldf' {
        quietly use "`vtrim_diagfile'", clear
        quietly drop if model == "R1b"
        quietly save "`vtrimotherrows'", replace
    }
    frame drop `vtrimoldf'
    frame `vtrimf' {
        quietly append using "`vtrimotherrows'"
    }
}
capture frame `vtrimf': quietly save "`vtrim_diagfile'", replace
if _rc != 0 {
    shell rm "`vtrim_diagfile'"
    frame `vtrimf': quietly save "`vtrim_diagfile'", replace
}
frame drop `vtrimf'

* FI adaptation (2026-08-06, tiinasav): same retirement_debug_mode gate as
* R1a's own checks above - see that comment for the full rationale.
* Outcome of max eigenvalue test
if max_eig < 1.0e-12 {
    if ${retirement_debug_mode} == 1 {
        display as error "WARNING: Maximum eigenvalue is too small (`max_eig') - retirement_debug_mode, not halting."
        display as error "The Variance-Covariance matrix is likely singular."
        frame diagreg {
            replace check_status = "WARN: near-singular (max eigenvalue < 1e-12) - debug mode, not halted" in `=_N'
        }
        capture frame diagreg: quietly save "$dir_reg_data/diag_07_regression_summary_FI.dta", replace
        if _rc != 0 {
            shell rm "$dir_reg_data/diag_07_regression_summary_FI.dta"
            frame diagreg: quietly save "$dir_reg_data/diag_07_regression_summary_FI.dta", replace
        }
    }
    else {
        display as error "CRITICAL ERROR: Maximum eigenvalue is too small (`max_eig')."
        display as error "The Variance-Covariance matrix is likely singular."
        frame diagreg {
            replace check_status = "FAIL: near-singular (max eigenvalue < 1e-12)" in `=_N'
        }
        capture frame diagreg: quietly save "$dir_reg_data/diag_07_regression_summary_FI.dta", replace
        if _rc != 0 {
            shell rm "$dir_reg_data/diag_07_regression_summary_FI.dta"
            frame diagreg: quietly save "$dir_reg_data/diag_07_regression_summary_FI.dta", replace
        }
        exit 999
    }
}

display "Stability Check Passed: Max Eigenvalue is " max_eig

* Outcome of eigenvalue ratio test
if min_ratio < 1.0e-12 {
    if ${retirement_debug_mode} == 1 {
        display as error "WARNING: Matrix is ill-conditioned (retirement_debug_mode - not halting). Min/Max ratio: " min_ratio
        frame diagreg {
            replace check_status = "WARN: ill-conditioned (min/max ratio < 1e-12) - debug mode, not halted" in `=_N'
        }
        capture frame diagreg: quietly save "$dir_reg_data/diag_07_regression_summary_FI.dta", replace
        if _rc != 0 {
            shell rm "$dir_reg_data/diag_07_regression_summary_FI.dta"
            frame diagreg: quietly save "$dir_reg_data/diag_07_regression_summary_FI.dta", replace
        }
    }
    else {
        display as error "Matrix is ill-conditioned. Min/Max ratio: " min_ratio
        frame diagreg {
            replace check_status = "FAIL: ill-conditioned (min/max ratio < 1e-12)" in `=_N'
        }
        capture frame diagreg: quietly save "$dir_reg_data/diag_07_regression_summary_FI.dta", replace
        if _rc != 0 {
            shell rm "$dir_reg_data/diag_07_regression_summary_FI.dta"
            frame diagreg: quietly save "$dir_reg_data/diag_07_regression_summary_FI.dta", replace
        }
        exit 506
    }
}

display "Stability Check Passed. Min/Max ratio: " min_ratio

* Export into Excel
putexcel set "$dir_reg_out/reg_retirement", sheet("R1b") modify
putexcel B2 = matrix(b_trimmed)
putexcel C2 = matrix(V_trimmed)

* Labels
putexcel set "$dir_reg_out/reg_retirement", sheet("R1b") modify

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
		labels_no_bl = regexr(labels_no_bl, "Age_Les$", "Age_Les_c3_NotEmployed_L1")
		//Reached_Retirement_Age_Les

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
	putexcel set "$dir_reg_out/reg_retirement", sheet("R1b") modify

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
putexcel set "$dir_reg_out/reg_retirement", sheet("Gof") modify

putexcel A9 = "R1b - Retirement partnered", bold

putexcel A11 = "Pseudo R-squared"
putexcel B11 = r2_p
putexcel A12 = "N"
putexcel B12 = N_sample
putexcel E11 = "Chi^2"
putexcel F11 = chi2
putexcel E12 = "Log likelihood"
putexcel F12 = ll

* FI adaptation (2026-12-10, tiinasav): the histogram of the predicted values is
* drawn by 07B from the saved sample file (pred_hist_FI.do), so a report run
* on its own shows a current figure.

* Clean up
drop in_sample p
scalar drop _all
matrix drop _all
frame drop temp_frame

graph drop _all

* FI adaptation (2026-08-02, tiinasav): save the accumulated spec/fit
* summary for 11B_regression_summary_FI.do to read - ordinary
* capture+shell rm+retry save (see CLAUDE.md), not postfile/postclose.
capture frame diagreg: quietly save "$dir_reg_data/diag_07_regression_summary_FI.dta", replace
if _rc != 0 {
    shell rm "$dir_reg_data/diag_07_regression_summary_FI.dta"
    frame diagreg: quietly save "$dir_reg_data/diag_07_regression_summary_FI.dta", replace
}

capture log close

* FI adaptation (2026-08-03, tiinasav): auto-generate this script's own
* summary report at the end of every run, same invocation pattern as
* 01_reg_education_FI.do calling 01B_reg_education_summary_FI.do at its own
* end. 07B is also standalone-runnable on its own (see its own
* CONFIGURATION section).
* FI adaptation (2026-09-25, tiinasav): run time of this script so far, shown
* in 07B_reg_retirement_summary_FI.do's report.
global rt_secs_re07 ""
if "${rt_start_re07}" != "" global rt_secs_re07 = round((clock("`c(current_date)' `c(current_time)'", "DMYhms") - ${rt_start_re07}) / 1000)
// FI adaptation (2026-12-10, tiinasav): the year-by-year fit diagnostic
// for R1a R1b is run by 07B itself (diag_year_fit_FI.do), so a
// summary run on its own shows a current result.
do "$dir_scripts/07B_reg_retirement_summary_FI.do"



/*******************************************************************************
* RENAME Year_transformed PER EQUATION (R1a / R1b)
*******************************************************************************/

* FI adaptation (2026-09-15, tiinasav): integrated here from the former
* standalone 99_rename_reg_retirement_year_transformed_FI.do (now deleted), so
* the step lives in the script that produces the file it fixes and cannot be
* forgotten, run out of order, or lost when the master is edited. Behaviour is
* unchanged: it runs at the very end, after 07B's own report, which is exactly
* where 00_master_regression_estimates_FI.do used to call the separate script.
*
* Why it is needed: the export blocks above write the same plain
* "Year_transformed" label onto BOTH R1a's and R1b's own sheets, while Java's
* Person.DoublesVariables has one constant per equation (Year_transformed_R1a,
* Year_transformed_R1b - see src/main/java/simpaths/model/Person.java). Without
* the rename Java cannot tell the two trends apart. A real check of Poland's own
* deployed input/PL/reg_retirement.xlsx (2026-09-08) found BOTH sheets still
* carrying the plain, unrenamed name, so this is not a hypothetical failure.
*
* Verified 2026-09-15 against the real FI file: R1a carries "Year_transformed"
* at A19 and T1, R1b at A26 and AA1 - one row label and one covariance-column
* header each, both of which the exact-match loop below rewrites. The
* standalone script's own "clear all", "set more off" and "args" preamble is
* deliberately not brought across: those only existed so it could be run by
* hand, and have no meaning inline.

local excel_path "$dir_reg_out/reg_retirement"
local old_name   "Year_transformed"
local new_r1a    "Year_transformed_R1a"
local new_r1b    "Year_transformed_R1b"

capture confirm file "`excel_path'"
if _rc {
    capture confirm file "`excel_path'.xlsx"
    if _rc {
        display as error "07_reg_retirement_FI.do (Year_transformed rename): file not found: `excel_path' (.xlsx also not found)"
        exit 601
    }
    local excel_path "`excel_path'.xlsx"
}

foreach sheet in R1a R1b {
    local new_name "`new_r1a'"
    if "`sheet'" == "R1b" local new_name "`new_r1b'"

    import excel using "`excel_path'", sheet("`sheet'") clear allstring
    gen long _row = _n

    local found = 0
    local opened = 0
    ds, has(type string)
    foreach var of varlist `r(varlist)' {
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
    }

    if `found' == 0 {
        display as error "07_reg_retirement_FI.do (Year_transformed rename): no matches for `old_name' found on sheet `sheet' - the sheet should carry it as both a row label and a covariance-column header. Check that the export block above ran."
    }
}

display as text "07_reg_retirement_FI.do: Year_transformed renamed per equation (R1a/R1b)."
