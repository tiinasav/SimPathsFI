/*******************************************************************************
* PROJECT:  		SimPaths EU
* SECTION:			Partnership
* OBJECT: 			Entering a partnership & exiting a relationship
* AUTHORS:			Daria Popova, Justin van de Ven, Ashley Burdett
*					Aleksandra Kolndrekaj, Tiina Sävilammi
* LAST UPDATE:		December 2026 TS
* COUNTRY: 			Finland
********************************************************************************
* NOTES:
* 		FI adaptation (2026-08-01, tiinasav): ported from PL's original
* 		(input_processing/regression_estimates/PL/03_reg_partnership_PL.do).
* 		Two functional changes were made:
* 		(1) $dir_input_data now resolves to data_construction/FI's own
* 		$dir_reg_data, since that pipeline's own
* 		05_drop_hholds_slice_and_refactoring_FI.do already produces this
* 		exact "${country}_pooled_ipop.dta" file (see
* 		00_master_regression_estimates_FI.do's RESOLVED note);
* 		(2) the region dummy block (PL's "tab drgn1, gen(PL)" + manual
* 		rename chain, which hardcoded PL's own region category scheme) was
* 		replaced with a plain "i.drgn1", matching FI's own drgn1 categories
* 		(see data_construction/FI/02_create_variables_FI.do's REGION
* 		section) and the identical fix already applied in
* 		data_construction/FI/04_reweight_FI.do. All other categorical
* 		dummy blocks (deh_c3, deh_c4, les_c3, les_c4, ydses_c5, dhe, dhesp,
* 		dehsp_c3, dehsp_c4, lesdf_c4) are generic EU-SILC-harmonized
* 		SimPaths-derived categories with a fixed category count/order and
* 		are ported unchanged. Every "save ..., replace" below uses the
* 		read-only-save capture/retry workaround (see CLAUDE.md). No
* 		statistical model specification (spline knots, controls,
* 		functional forms, year-dummy ranges) was altered - this is a
* 		faithful structural port, not a re-estimation.
* 		FI adaptation (2026-09-04, tiinasav): drgn1 restored to 4 NUTS2012
* 		groups, numbered to match EUROMOD's own donor-file region variable -
* 		was 3 (FI1B+FI1C merged) at the time note (2) above was first
* 		written.
*******************************************************************************/

clear all
* FI adaptation (2026-09-25, tiinasav): start time of this script, for the run time
* shown in 03B_reg_partnership_summary_FI.do's report (computed right before that call).
global rt_start_re03 = clock("`c(current_date)' `c(current_time)'", "DMYhms")
set more off
set mem 200m
set type double
set maxvar 30000

* Set off log file
cap log close
* FI adaptation (2026-08-02, tiinasav): "log using ..., replace" hit the same
* FUSE read-only-save problem as save/export delimited/postfile (see
* CLAUDE.md's Read-Only-Save Workaround) - applying the same capture+
* shell rm+retry shape (that convention only explicitly listed
* save/export delimited/postfile, log using wasn't covered yet).
capture log using "$dir_reg_log/reg_partnership.log", replace
if _rc != 0 {
    shell rm "$dir_reg_log/reg_partnership.log"
    log using "$dir_reg_log/reg_partnership.log", replace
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
    * 03B_reg_partnership_summary_FI.do's own summary report - persist the
    * VCV eigenvalue stability-check results each model below already
    * computes and displays (max eigenvalue, min/max ratio), so the report
    * can show them without re-running anything. No new computation. Same
    * pattern already applied to 01_reg_education_FI.do's own diagreg frame.
    gen double stability_max_eig = .
    gen double stability_min_ratio = .
    * FI adaptation (2026-08-06, tiinasav): PASS/FAIL/WARN status column, at
    * the user's request - mirrors 05_reg_health_FI.do's/01_reg_education_FI.do's
    * own check_status. Persisted (with an immediate re-save) right after
    * each model's stability values are computed, before either
    * exit-triggering check runs, so a FAILING run still shows here instead
    * of leaving the frame's row for that model empty and never saved.
    gen str64 check_status = ""
}


/********************************* SET EXCEL FILE *****************************/

* Info sheet
putexcel set "$dir_reg_out/reg_partnership", sheet("Info") replace
putexcel A1 = "Description:", bold
putexcel B1 = "Model parameters for relationship status projection"

putexcel A2 = "Authors:", bold
putexcel B2 = "Ashley Burdett, Aleksandra Kolndrekaj"
putexcel A3 = "Last edit:", bold
putexcel B3 = "12 Jan 2016 AB"

putexcel A5 = "Process:", bold
putexcel B5 = "Description:", bold
putexcel A6 = "U1"
putexcel B6 = "Probit regression estimates  probability of entering  a partnership - single respondents aged 18+ "

putexcel A7 = "U2"
putexcel B7 = "Probit regression estimates of probability of exiting a partnership - cohabiting women aged 18+, not in a same sex relationship"

putexcel A10 = "Notes:", bold
* FI adaptation (2026-08-01, tiinasav): PL's original note here described
* PL's own region coding (PL4/PL5/PL6/PL10, Poludniowy omitted). FI's drgn1
* uses i.drgn1 directly (see NOTES above), so the note is updated to
* describe FI's own regions instead.
* FI adaptation (2026-09-04, tiinasav): drgn1 restored to 4 NUTS2012 groups,
* numbered to match EUROMOD's own donor-file region variable - was 3.
putexcel B10 = "Regions: drgn1 = 1 Länsi-Suomi (FI19), 2 Helsinki-Uusimaa (FI1B), 3 Etelä-Suomi (FI18/FI1C), 4 Pohjois- ja Itä-Suomi (FI13/FI1A/FI1D) (see data_construction/FI/02_create_variables_FI.do). Base category chosen automatically by Stata via i.drgn1."


putexcel set "$dir_reg_out/reg_partnership", sheet("Gof") modify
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
recode dcpen dgn dag dagsq ydses_c5 dnc dnc02 dhe deh_c3 deh_c4 dehsp_c3   ///
	dehsp_c4 les_c3 les_c4 ypnbihs_dv dnc dnc02 dhe dhesp dcpyy dcpagdf ///
	dhhtp_c4 lesdf_c4 drgn1 stm dcpex dcpyy_st* (-9=.)

* Sample selection
drop if dag < 16

* Adjust variables

* Adjust time
replace stm = stm - 2000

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


recode ynbcpdf_dv (-999=.)
cap gen ypnbihs_dv_sq = ypnbihs_dv^2


* Labeling and formating variables
label def jbf 1 "Employed" 2 "Student" 3 "Not Employed"
label def gdr 1  "Male" 0 "Female"
label def yn	1 "Yes" 0 "No"
label def dces 1 "Both Employed" 2 "Employed, Spouse Not Employed" ///
				3 "Not Employed, Spouse Employed" 4 "Both Not Employed"
label def hht 1 "Couples with No Children" 2 "Couples with Children" ///
				3 "Single with No Children" 4 "Single with Children"

label val dgn gdr
label val drgn1 rgna
label val les_c3 lessp_c3 jbf
label val deh_c3 dehsp_c3 edd
label val dcpen dcpex yn
label val lesdf_c4 dces
label val dhhtp_c4 hht

label var dgn "Gender"
label var dag "Age"
label var dagsq "Age Squared"
label var drgn1 "Region"
label var stm "Year"
label var les_c3 "Employment Status: 3 Category"
label var dhe "Self-rated Health"
label var dcpen "Entered a new Partnership"
label var dcpex "Partnership dissolution"
label var deh_c3 "Educational Attainment: 3 Category"
label var dnc "Number of Children in Household"
label var dnc02 "Number of Children aged 0-2 in Household"
label var ydses_c5 "Gross Annual Household Income Quintile"
label var lesdf_c4 "Differential Employment Status"
label var ypnbihs_dv "Personal Non-benefit Gross Income"
label var ypnbihs_dv_sq "Personal Non-benefit Gross Income Squared"
label var ynbcpdf_dv "Differential Personal Non-Benefit Gross Income"
label var dhhtp_c4 "Household Type: 4 Category"


* Alter names and create dummies for automatic labelling
gen Dgn = dgn

gen Dag = dag

gen  Dag_sq = dagsq

* FI adaptation (2026-08-01, tiinasav): PL's original manually tabulated
* drgn1 into country-prefixed dummies and renamed them (tab drgn1,
* gen(PL) / rename PL5 PL10 / ...) to line up with PL's own 4-region
* scheme (Poludniowy omitted as base). FI's drgn1 has 4 categories of its
* own (1 Länsi-Suomi, 2 Helsinki-Uusimaa, 3 Etelä-Suomi, 4 Pohjois- ja
* Itä-Suomi - see data_construction/FI/02_create_variables_FI.do's REGION
* section), so that manual rename chain does not apply here. Following the
* same fix already used in data_construction/FI/04_reweight_FI.do
* ("ib10.drgn1" -> "i.drgn1"), this uses the raw factor variable directly
* and lets Stata pick its own valid base category.
* FI adaptation (2026-09-04, tiinasav): drgn1 restored to 4 NUTS2012 groups,
* numbered to match EUROMOD's own donor-file region variable - was 3.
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

gen Dhe = dhe

gen Ded = ded

gen Ydses_c5 = ydses_c5

gen New_rel = new_rel

gen Dcpyy = dcpyy_st

gen Dcpagdf = dcpagdf

gen Ypnbihs_dv = ypnbihs_dv

gen Ynbcpdf_dv = ynbcpdf_dv


* Generate lagged variables
xtset idperson swv

gen L1_Dnc = l.Dnc

gen L1_Dehsp_c3_Medium = l.Dehsp_c3_Medium

* Generate interactions
gen Dgn_Les_c4_Student = Dgn * Les_c4_Student
gen Dgn_Les_c4_NotEmployed = Dgn * Les_c4_NotEmployed
gen Dgn_Les_c4_Retired = Dgn * Les_c4_Retired

gen Dgn_Les_c4_Student_L1 = Dgn * l.Les_c4_Student
gen Dgn_Les_c4_NotEmployed_L1 = Dgn * l.Les_c4_NotEmployed
gen Dgn_Les_c4_Retired_L1 = Dgn * l.Les_c4_Retired

gen Ded_Dag =  Ded * Dag
gen Ded_Dag_sq = Ded * Dag_sq
gen Ded_Dgn = Ded * Dgn

gen Ded_Dnc_L1 = Ded * l.Dnc

gen Ded_Dnc02_L1 = Ded *l.Dnc02

forvalues i = 1(1)5 {

	gen Ded_Ydses_c5_Q`i'_L1 = Ded * l.Ydses_c5_Q`i'

}

gen Ded_Dehsp_c4_Na_L1 = l.Dehsp_c4_Na * Ded
gen Ded_Dehsp_c4_High_L1 = l.Dehsp_c4_High * Ded
gen Ded_Dehsp_c4_Medium_L1 = l.Dehsp_c4_Medium * Ded
gen Ded_Dehsp_c4_Low_L1 = l.Dehsp_c4_Low * Ded

gen Ded_Dhesp_Good_L1 = l.Dhesp_Good * Ded
gen Ded_Dhesp_Fair_L1 = l.Dhesp_Fair * Ded

gen Ded_Dhe_Fair_L1 = l.Dhe_Fair*Ded
gen Ded_Dhe_Good_L1 = l.Dhe_Good*Ded
gen Ded_Dhe_VeryGood_L1 = l.Dhe_VeryGood*Ded
gen Ded_Dhe_Excellent_L1 = l.Dhe_Excellent*Ded


/********************************** ESTIMATION ********************************/

/******************** U1: PROBABILITY FORMING PARTNERSHIP *********************/

xtset idperson swv
fre dcpen if (dag >= 18 & ssscp != 1)

* Estimation
* FI adaptation (2026-09-09, tiinasav): generalizing the diagnostic added
* to 05_reg_health_FI.do's own H1 model (see CHANGES_TO_CODE.md) - Ded_Dgn
* is a rare-cell interaction (currently in education AND male) that can
* leave zero observations in a specific outcome category once other
* missing regressors are dropped via listwise deletion, which then drives
* that category's own coefficient to an extreme value and can make the
* post-estimation VCV exactly/near-exactly singular (see this script's own
* eigenvalue stability check below). Tabulating here surfaces an empty
* cell before the model itself hits an ill-conditioning exit.
capture noisily tab dcpen Ded_Dgn if ${u1_if_condition}, missing

* FI adaptation (2026-09-15, tiinasav): small descriptive table for 03B's
* own report, at the user's request - counts and shares of persons who
* started cohabitation (dcpen==1) within U1's own estimation sample
* (${u1_if_condition}), broken down by education level. Reuses the same
* Deh_c4_Na/Low/Medium/High dummies the probit command below actually
* estimates on (generated above at "tab deh_c4, gen(Deh_c4_)") rather than
* re-deriving categories from deh_c4's own raw value label - guarantees
* this table's own categories match U1's exactly. Unweighted counts (no
* [pw=dwt]) - this describes the estimation sample's own composition, not
* a population estimate. Saved separately from diag_03_regression_summary_
* FI.dta (that frame tracks model fit stats across U1/U2 together; this is
* U1-specific and unrelated in shape), same capture+shell rm+retry save
* pattern as everywhere else in this file (see CLAUDE.md).
* FI adaptation (2026-09-15, tiinasav): added a Gender column, at the
* user's request - Dgn is already 0 Female/1 Male throughout this codebase
* (see e.g. 09B_reg_income_summary_FI.do's own glossary), so each
* education level is now split into its own Female/Male row (8 rows total)
* rather than pooling both genders as before.
preserve
// FI adaptation (2026-12-21, tiinasav): "& !missing(dcpen)" added, as in the
// third table below. u1_if_condition does not restrict partnership status,
// and dcpen is missing for those partnered last year, so n_total counted
// them too and share_pct was far too low.
keep if ${u1_if_condition} & !missing(dcpen)
cap frame drop u1_edu_partnership
frame create u1_edu_partnership
frame u1_edu_partnership {
    gen str16 education_level = ""
    gen str8 gender = ""
    gen long n_total = .
    gen long n_started = .
    gen double share_pct = .
}
foreach lvl in Low Medium High Na {
    foreach g in 0 1 {
        local genderlbl = cond(`g' == 0, "Female", "Male")
        quietly count if Deh_c4_`lvl' == 1 & Dgn == `g'
        local n_tot = r(N)
        quietly count if Deh_c4_`lvl' == 1 & Dgn == `g' & dcpen == 1
        local n_start = r(N)
        local pct = cond(`n_tot' > 0, 100 * `n_start' / `n_tot', .)
        frame u1_edu_partnership {
            local r = _N + 1
            set obs `r'
            replace education_level = "`lvl'" in `r'
            replace gender = "`genderlbl'" in `r'
            replace n_total = `n_tot' in `r'
            replace n_started = `n_start' in `r'
            replace share_pct = `pct' in `r'
        }
    }
}
capture frame u1_edu_partnership: quietly save "$dir_reg_data/diag_03_u1_education_partnership_FI.dta", replace
if _rc != 0 {
    shell rm "$dir_reg_data/diag_03_u1_education_partnership_FI.dta"
    frame u1_edu_partnership: quietly save "$dir_reg_data/diag_03_u1_education_partnership_FI.dta", replace
}
frame drop u1_edu_partnership
restore

* FI adaptation (2026-09-15, tiinasav): second descriptive table, at the
* user's request - cell frequencies for dgn x l.les_c4 x dcpen (gender x
* lagged employment status x started cohabitation), same U1 estimation
* sample and same table shape as the education-level table above. Uses
* the lagged Les_c4_Employed/Student/NotEmployed/Retired dummies already
* generated above ("tab les_c4, gen(Les_c4_)") - all four categories
* shown here (unlike the probit itself, which omits Employed as the base)
* since this is a descriptive cross-tab, not a re-derivation of the model.
preserve
keep if ${u1_if_condition} & !missing(dcpen)   // FI adaptation (2026-12-21, tiinasav): "& !missing(dcpen)" added, see the education table above
cap frame drop u1_gender_lesc4_partnership
frame create u1_gender_lesc4_partnership
frame u1_gender_lesc4_partnership {
    gen str8 gender = ""
    gen str16 lagged_activity_status = ""
    gen long n_total = .
    gen long n_started = .
    gen double share_pct = .
}
foreach g in 0 1 {
    local genderlbl = cond(`g' == 0, "Female", "Male")
    foreach lesc4 in Employed Student NotEmployed Retired {
        quietly count if Dgn == `g' & l.Les_c4_`lesc4' == 1
        local n_tot = r(N)
        quietly count if Dgn == `g' & l.Les_c4_`lesc4' == 1 & dcpen == 1
        local n_start = r(N)
        local pct = cond(`n_tot' > 0, 100 * `n_start' / `n_tot', .)
        frame u1_gender_lesc4_partnership {
            local r = _N + 1
            set obs `r'
            replace gender = "`genderlbl'" in `r'
            replace lagged_activity_status = "`lesc4'" in `r'
            replace n_total = `n_tot' in `r'
            replace n_started = `n_start' in `r'
            replace share_pct = `pct' in `r'
        }
    }
}
capture frame u1_gender_lesc4_partnership: quietly save "$dir_reg_data/diag_03_u1_gender_lesc4_partnership_FI.dta", replace
if _rc != 0 {
    shell rm "$dir_reg_data/diag_03_u1_gender_lesc4_partnership_FI.dta"
    frame u1_gender_lesc4_partnership: quietly save "$dir_reg_data/diag_03_u1_gender_lesc4_partnership_FI.dta", replace
}
frame drop u1_gender_lesc4_partnership
restore

* FI adaptation (2026-09-25, tiinasav): students' partnership formation is
* estimated from students in lagged income quintiles Q1-Q2 only. Students in
* Q3-Q5 lived with their parents last year almost without exception and
* practically none of them started cohabiting in the data (03B's table "In
* education, lagged income quintile and partnership formation"), so probit
* already dropped Ded_Ydses_c5_Q3-Q5_L1 and their observations for perfect
* prediction. The exclusion is now explicit and the three interactions are
* removed from the command; the estimates are unchanged.
local u1_excl_students_q345 "!(Ded == 1 & inlist(l.ydses_c5, 3, 4, 5))"
// FI adaptation (2026-09-25, tiinasav): replaced Deh_c4 with Ded because Deh_c4 has a different interpretation in Java and Ded and Deh_c4 are the same groups in this regression input.
// FI adaptation (2026-10-01, tiinasav): added Y2020 and Y2021 (COVID years; 2021 is also
// the EU-SILC register-based activity status break) at the user's request -
// SimPathsEU's original convention (still in EL/HU/IT and in PL before its
// 2026-01 re-estimation, which dropped them without a documented reason).
// Java already knows Y2020/Y2021 (Person.DoublesVariables). See TODO.md.
probit dcpen c.Dag c.Dag_sq Dgn lc.Dnc lc.Dnc02 li.Ydses_c5_Q2 ///
	li.Ydses_c5_Q3 li.Ydses_c5_Q4 li.Ydses_c5_Q5 /*Ded_Dag*/ Ded_Dag_sq ///
	Ded_Dgn Ded_Dnc_L1 Ded_Dnc02_L1 Ded_Ydses_c5_Q2_L1 ///
	i.Ded i.Deh_c4_High ///
	i.Deh_c4_Low li.Les_c4_Student li.Les_c4_NotEmployed ///
	li.Les_c4_Retired Dgn_Les_c4_Student_L1 Dgn_Les_c4_NotEmployed_L1 ///
	Dgn_Les_c4_Retired_L1 i.Dhe_Fair i.Dhe_Good i.Dhe_VeryGood ///
	i.Dhe_Excellent $regions Year_transformed Y2020 Y2021 if ///
	${u1_if_condition} & `u1_excl_students_q345' [pw=dwt], vce(robust)

* Save raw results
matrix results = r(table)
matrix results = results[1..6,1...]'

putexcel set "$dir_raw_results/partnership/partnership", ///
	sheet("Process U1") replace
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
* evidently writes its own U1.txt more than once per call (draft pass,
* then final pass) - the second write hits a file outreg2 itself just
* created moments earlier in the SAME call. Fix: let outreg2 write to a
* LOCAL (non-FUSE) /tmp path instead, then copy only the finished .doc
* across to the real destination afterward - a single write to that path.
local tmp_u1 "/tmp/simpathsfi_outreg2_U1"
capture confirm file "`tmp_u1'.doc"
if _rc == 0 shell rm "`tmp_u1'.doc"
capture confirm file "`tmp_u1'.txt"
if _rc == 0 shell rm "`tmp_u1'.txt"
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
outreg2 using "`tmp_u1'.doc", replace stats(coef se pval) ///
title("Process U1: Probability Form partnership") ///
	ctitle(Form partnership) label side dec(2) noparen ///
	`addstat_clause' ///
	addnote(`"Note: Regression if condition = (${u1_if_condition} & `u1_excl_students_q345')"')

capture confirm file "$dir_raw_results/partnership/U1.doc"
if _rc == 0 shell rm "$dir_raw_results/partnership/U1.doc"
shell cp "`tmp_u1'.doc" "$dir_raw_results/partnership/U1.doc"

* Save sample inclusion indicator and predicted probabilities
gen in_sample = e(sample)
predict p

* FI adaptation (2026-09-25, tiinasav): two descriptive tables for 03B's
* own report, at the user's request. Placed right after the U1 probit (not
* with the other tables above) because they read U1's own e(sample) and
* e(b), which are still in memory here - predict does not replace e().
*
* Table 1: Ded x lagged household income quintile x dcpen. Two samples:
* "at risk" = u1_if_condition with non-missing dcpen (dcpen is defined
* only for persons single last year), and U1's own estimation sample
* e(sample) (listwise deletion of missing regressors, minus any
* observations probit drops for perfect prediction). For Ded==1 rows it
* also records whether the matching Ded_Ydses_c5_Q<k>_L1 coefficient was
* estimated: a cell with no starters predicts dcpen==0 perfectly, so
* probit drops the dummy together with its observations, and
* reg_partnership.xlsx gets no row for it. The lag is taken before "keep"
* below, so it is computed on the full panel rather than the restricted
* sample.
gen u1diag_ydses_L1 = l.ydses_c5
* FI adaptation (2026-09-25, tiinasav): lived with a parent last year, at
* the user's request, to check whether the lagged quintile of a student
* mostly reflects living with parents (a parent in the same household
* shares its capital income with every adult member, 02_create_variables
* FI.do, while study grants are excluded from non-benefit income). A parent
* in the household = idmother or idfather set. Lagged like the quintile.
* Not adultchildflag, which also excludes persons whose parents are
* retired.
gen byte u1diag_par = ((idmother > 0 & !missing(idmother)) | (idfather > 0 & !missing(idfather)))
gen byte u1diag_par_L1 = l.u1diag_par
local u1diag_est_2 = 0
local u1diag_est_3 = 0
local u1diag_est_4 = 0
local u1diag_est_5 = 0
forvalues q = 2/5 {
    capture local u1diag_se = _se[Ded_Ydses_c5_Q`q'_L1]
    if _rc == 0 {
        if `u1diag_se' > 0 & `u1diag_se' < . local u1diag_est_`q' = 1
    }
}
preserve
keep if ${u1_if_condition} & !missing(dcpen)
cap frame drop u1_ded_ydses_partnership
frame create u1_ded_ydses_partnership
frame u1_ded_ydses_partnership {
    gen byte ded = .
    gen str8 lagged_quintile = ""
    gen long n_risk = .
    gen long n_risk_started = .
    gen long n_est = .
    gen long n_est_started = .
    gen str8 estimated = ""
    gen long n_par_known = .
    gen long n_par = .
    gen long n_par_started = .
}
foreach d in 1 0 {
    foreach q in 1 2 3 4 5 9 {
        if `q' == 9 {
            local qlbl "Missing"
            local qcond "missing(u1diag_ydses_L1)"
        }
        else {
            local qlbl "Q`q'"
            local qcond "u1diag_ydses_L1 == `q'"
        }
        quietly count if Ded == `d' & `qcond'
        local n1 = r(N)
        quietly count if Ded == `d' & `qcond' & dcpen == 1
        local n2 = r(N)
        quietly count if Ded == `d' & `qcond' & in_sample == 1
        local n3 = r(N)
        quietly count if Ded == `d' & `qcond' & in_sample == 1 & dcpen == 1
        local n4 = r(N)
        quietly count if Ded == `d' & `qcond' & !missing(u1diag_par_L1)
        local n5 = r(N)
        quietly count if Ded == `d' & `qcond' & u1diag_par_L1 == 1
        local n6 = r(N)
        quietly count if Ded == `d' & `qcond' & u1diag_par_L1 == 1 & dcpen == 1
        local n7 = r(N)
        local estlbl "-"
        if `d' == 1 & inrange(`q', 2, 5) local estlbl = cond(`u1diag_est_`q'' == 1, "yes", "no")
        * FI adaptation (2026-09-25, tiinasav): Q3-Q5 students are now excluded from U1 explicitly.
        if `d' == 1 & inrange(`q', 3, 5) local estlbl "excluded"
        if `d' == 1 & `q' == 1 local estlbl "ref."
        frame u1_ded_ydses_partnership {
            local r = _N + 1
            set obs `r'
            replace ded = `d' in `r'
            replace lagged_quintile = "`qlbl'" in `r'
            replace n_risk = `n1' in `r'
            replace n_risk_started = `n2' in `r'
            replace n_est = `n3' in `r'
            replace n_est_started = `n4' in `r'
            replace estimated = "`estlbl'" in `r'
            replace n_par_known = `n5' in `r'
            replace n_par = `n6' in `r'
            replace n_par_started = `n7' in `r'
        }
    }
}
capture frame u1_ded_ydses_partnership: quietly save "$dir_reg_data/diag_03_u1_ded_ydses_partnership_FI.dta", replace
if _rc != 0 {
    shell rm "$dir_reg_data/diag_03_u1_ded_ydses_partnership_FI.dta"
    frame u1_ded_ydses_partnership: quietly save "$dir_reg_data/diag_03_u1_ded_ydses_partnership_FI.dta", replace
}
frame drop u1_ded_ydses_partnership

* Table 2: Ded x Deh_c4_Na in the same "at risk" sample, to show that the
* two dummies coincide here. deh_c4 is set to Na only if age is under 16
* or ded==1 (02_create_variables_FI.do), and U1's sample starts at age 18,
* so every off-diagonal cell should be 0. Java computes the two
* differently (Deh_c4_Na only up to age 18, Ded for the whole initial
* education spell - see documentation/REGRESSIOTARKISTUS_FI.md).
cap frame drop u1_ded_na
frame create u1_ded_na
frame u1_ded_na {
    gen byte ded = .
    gen byte deh_c4_na = .
    gen long n = .
}
foreach d in 0 1 {
    foreach na in 0 1 {
        quietly count if Ded == `d' & Deh_c4_Na == `na'
        local n_cell = r(N)
        frame u1_ded_na {
            local r = _N + 1
            set obs `r'
            replace ded = `d' in `r'
            replace deh_c4_na = `na' in `r'
            replace n = `n_cell' in `r'
        }
    }
}
capture frame u1_ded_na: quietly save "$dir_reg_data/diag_03_u1_ded_na_FI.dta", replace
if _rc != 0 {
    shell rm "$dir_reg_data/diag_03_u1_ded_na_FI.dta"
    frame u1_ded_na: quietly save "$dir_reg_data/diag_03_u1_ded_na_FI.dta", replace
}
frame drop u1_ded_na
restore
drop u1diag_ydses_L1 u1diag_par u1diag_par_L1


* Save sample for later use (internal validation)
capture quietly save "$dir_reg_data/U1_sample", replace
if _rc != 0 {
	shell rm "$dir_reg_data/U1_sample.dta"
	quietly save "$dir_reg_data/U1_sample", replace
}

* Store model summary statistics
scalar r2_p = e(r2_p)
scalar N_sample = e(N)
scalar chi2 = e(chi2)
scalar ll = e(ll)

* FI adaptation (2026-08-02, tiinasav): record U1's spec/fit summary - see
* the frame setup note near the top of this file. Scalars are captured into
* locals BEFORE switching into the diagreg frame - inside "frame diagreg {"
* a bare scalar name would be ambiguous with that frame's own same-named
* variable (Stata resolves to the variable, not the scalar), so referencing
* the scalars directly there would silently write missing values.
local diagreg_n      = N_sample
local diagreg_fitval = r2_p
local diagreg_chi2   = chi2
local diagreg_ll     = ll
* FI adaptation (2026-09-25, tiinasav): U1's own sample now also excludes
* students in lagged quintiles Q3-Q5 (see the note above the probit).
local diagreg_ifcond "${u1_if_condition} & `u1_excl_students_q345'"
local diagreg_spec   `"`e(cmdline)'"'
frame diagreg {
    local r = _N + 1
    set obs `r'
    replace process = "U1" in `r'
    replace n = `diagreg_n' in `r'
    replace fit_stat_name = "Pseudo R2" in `r'
    replace fit_stat_value = `diagreg_fitval' in `r'
    replace chi2 = `diagreg_chi2' in `r'
    replace loglik = `diagreg_ll' in `r'
    replace if_condition = `"`diagreg_ifcond'"' in `r'
    replace spec_cmdline = `"`diagreg_spec'"' in `r'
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

* FI adaptation (2026-08-06, tiinasav): persist U1's stability scalars and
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
capture frame diagreg: quietly save "$dir_reg_data/diag_03_regression_summary_FI.dta", replace
if _rc != 0 {
    shell rm "$dir_reg_data/diag_03_regression_summary_FI.dta"
    frame diagreg: quietly save "$dir_reg_data/diag_03_regression_summary_FI.dta", replace
}

* FI adaptation (2026-08-06, tiinasav): both checks below gated by
* partnership_debug_mode, at the user's request - mirrors
* health_debug_mode's own existing WARN-vs-hard-stop pattern in
* 05_reg_health_FI.do. 1 (debug, current default) downgrades a failing
* check to a warning and lets U1 continue; 0 (production) keeps the
* original hard stop.
* Outcome of max eigenvalue test
if max_eig < 1.0e-12 {
    if ${partnership_debug_mode} == 1 {
        display as error "WARNING: Maximum eigenvalue is too small (`max_eig') - partnership_debug_mode, not halting."
        display as error "The Variance-Covariance matrix is likely singular."
        frame diagreg {
            replace check_status = "WARN: near-singular (max eigenvalue < 1e-12) - debug mode, not halted" in `=_N'
        }
        capture frame diagreg: quietly save "$dir_reg_data/diag_03_regression_summary_FI.dta", replace
        if _rc != 0 {
            shell rm "$dir_reg_data/diag_03_regression_summary_FI.dta"
            frame diagreg: quietly save "$dir_reg_data/diag_03_regression_summary_FI.dta", replace
        }
    }
    else {
        display as error "CRITICAL ERROR: Maximum eigenvalue is too small (`max_eig')."
        display as error "The Variance-Covariance matrix is likely singular."
        frame diagreg {
            replace check_status = "FAIL: near-singular (max eigenvalue < 1e-12)" in `=_N'
        }
        capture frame diagreg: quietly save "$dir_reg_data/diag_03_regression_summary_FI.dta", replace
        if _rc != 0 {
            shell rm "$dir_reg_data/diag_03_regression_summary_FI.dta"
            frame diagreg: quietly save "$dir_reg_data/diag_03_regression_summary_FI.dta", replace
        }
        exit 999
    }
}

display "Stability Check Passed: Max Eigenvalue is " max_eig

* Outcome of eigenvalue ratio test
if min_ratio < 1.0e-12 {
    if ${partnership_debug_mode} == 1 {
        display as error "WARNING: Matrix is ill-conditioned (partnership_debug_mode - not halting). Min/Max ratio: " min_ratio
        frame diagreg {
            replace check_status = "WARN: ill-conditioned (min/max ratio < 1e-12) - debug mode, not halted" in `=_N'
        }
        capture frame diagreg: quietly save "$dir_reg_data/diag_03_regression_summary_FI.dta", replace
        if _rc != 0 {
            shell rm "$dir_reg_data/diag_03_regression_summary_FI.dta"
            frame diagreg: quietly save "$dir_reg_data/diag_03_regression_summary_FI.dta", replace
        }
    }
    else {
        display as error "Matrix is ill-conditioned. Min/Max ratio: " min_ratio
        frame diagreg {
            replace check_status = "FAIL: ill-conditioned (min/max ratio < 1e-12)" in `=_N'
        }
        capture frame diagreg: quietly save "$dir_reg_data/diag_03_regression_summary_FI.dta", replace
        if _rc != 0 {
            shell rm "$dir_reg_data/diag_03_regression_summary_FI.dta"
            frame diagreg: quietly save "$dir_reg_data/diag_03_regression_summary_FI.dta", replace
        }
        exit 506
    }
}

display "Stability Check Passed. Min/Max ratio: " min_ratio

* Export into Excel
putexcel set "$dir_reg_out/reg_partnership", sheet("U1") modify
putexcel B2 = matrix(b_trimmed)
putexcel C2 = matrix(V_trimmed)


* Labels
putexcel set "$dir_reg_out/reg_partnership", sheet("U1") modify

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
	putexcel set "$dir_reg_out/reg_partnership", sheet("U1") modify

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
putexcel set "$dir_reg_out/reg_partnership", sheet("Gof") modify

putexcel A5 = "U1 - Partnership formation", ///
	bold

putexcel A7 = "Pseudo R-squared"
putexcel B7 = r2_p
putexcel A8 = "N"
putexcel B8 = N_sample
putexcel E7 = "Chi^2"
putexcel F7 = chi2
putexcel E8 = "Log likelihood"
putexcel F8 = ll

* FI adaptation (2026-12-10, tiinasav): the histogram of the predicted values is
* drawn by 03B from the saved sample file (pred_hist_FI.do), so a report run
* on its own shows a current figure.

* Clean up
drop in_sample p
scalar drop _all
matrix drop _all
frame drop temp_frame


/******************* U2: PROBABILITY TERMINATE PARTNERSHIP ********************/

xtset idperson swv
fre dcpex if (dgn == 0 & dag >= 18 & ssscp != 1)


* Estimation
// FI adaptation (2026-10-01, tiinasav): added Y2020 and Y2021 (COVID years; 2021 is also
// the EU-SILC register-based activity status break) at the user's request -
// SimPathsEU's original convention (still in EL/HU/IT and in PL before its
// 2026-01 re-estimation, which dropped them without a documented reason).
// Java already knows Y2020/Y2021 (Person.DoublesVariables). See TODO.md.
probit dcpex Dag Dag_sq Ded_Dag Ded_Dag_sq li.Dehsp_c4_Na li.Dehsp_c4_Medium ///
	li.Dehsp_c4_Low li.Dhesp_Fair li.Dhesp_Good li.Dhe_Fair li.Dhe_Good ///
	li.Dhe_VeryGood li.Dhe_Excellent Ded_Dehsp_c4_Na_L1 ///
	Ded_Dehsp_c4_Medium_L1 Ded_Dehsp_c4_Low_L1 Ded_Dhesp_Fair_L1 ///
	Ded_Dhesp_Good_L1 li.Deh_c4_Na li.Deh_c4_Low li.Deh_c4_High ///
	li.Dhesp_VeryGood li.Dhesp_Excellent l.Dcpyy l.New_rel l.Dcpagdf l.Dnc ///
	l.Dnc02 li.Lesdf_c4_EmpSpouseNotEmp li.Lesdf_c4_NotEmpSpouseEmp ///
	li.Lesdf_c4_BothNotEmployed l.Ypnbihs_dv l.Ynbcpdf_dv $regions ///
	Year_transformed Y2020 Y2021 if ${u2_if_condition} ///
	[pw=dwt], vce(robust)

* Save raw results
matrix results = r(table)
matrix results = results[1..6,1...]'

putexcel set "$dir_raw_results/partnership/partnership", sheet("Process U2") ///
	modify
putexcel A3 = matrix(results), names nformat(number_d2)
putexcel J4 = matrix(e(V))

* FI adaptation (2026-08-02, tiinasav): see U1's own note above on why
* outreg2 writes to a local /tmp path first, then gets copied to the real
* destination.
local tmp_u2 "/tmp/simpathsfi_outreg2_U2"
capture confirm file "`tmp_u2'.doc"
if _rc == 0 shell rm "`tmp_u2'.doc"
capture confirm file "`tmp_u2'.txt"
if _rc == 0 shell rm "`tmp_u2'.txt"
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
outreg2 using "`tmp_u2'.doc", replace stats(coef se pval) ///
title("Process U2: Probability Terminating Partnership") ///
	ctitle(End partnership) label side dec(2) noparen ///
	`addstat_clause' ///
	addnote(`"Note: Regression if condition = (${u2_if_condition})"')

capture confirm file "$dir_raw_results/partnership/U2.doc"
if _rc == 0 shell rm "$dir_raw_results/partnership/U2.doc"
shell cp "`tmp_u2'.doc" "$dir_raw_results/partnership/U2.doc"

* Save sample inclusion indicator and predicted probabilities
gen in_sample = e(sample)
predict p

* FI adaptation (2026-09-25, tiinasav): check table for 03B's report, at
* the user's request - does U2 contain any women in education, or with a
* partner in education, and did any of them dissolve their partnership?
* U2's command includes li.Deh_c4_Na, li.Dehsp_c4_Na and the Ded_*
* interactions, but none of them reached reg_partnership.xlsx. If a group
* has no dissolutions (dcpex==1), its dummies predict dcpex==0 perfectly
* and probit drops them together with their observations. Rows: own
* in-education status this year (Ded, used in the Ded_* interactions),
* own Na last year (l.Deh_c4_Na), partner's Na last year (l.Dehsp_c4_Na),
* and everybody else. Two samples: "at risk" = u2_if_condition with
* non-missing dcpex, and U2's own estimation sample e(sample). Counted on
* the full panel (no keep), so the lags are exact. The "estimated" flags
* are read from U2's own e(b) (still in memory here - predict does not
* replace e()).
* The flags scan e(b)'s own column names, so the exact spelling Stata
* uses for a lagged factor level (1L.x or 1L1.x) does not matter; an
* omitted term ("o." in its name) or one with a zero SE counts as not
* estimated.
local u2diag_est_ded "no"
local u2diag_est_na "no"
local u2diag_est_spna "no"
* FI adaptation (2026-09-25, tiinasav): Dnc02_L1 row added, at the user's
* request - l.Dnc02 is in U2's command but not in reg_partnership.xlsx.
local u2diag_est_dnc02 "no"
local u2diag_cols : colnames e(b)
foreach c of local u2diag_cols {
    if strpos("`c'", "o.") > 0 continue
    capture local u2diag_se = _se[`c']
    if _rc != 0 continue
    if !(`u2diag_se' > 0 & `u2diag_se' < .) continue
    if regexm("`c'", "^Ded_") local u2diag_est_ded "yes"
    if regexm("`c'", "^1L[0-9]*\.Deh_c4_Na$") local u2diag_est_na "yes"
    if regexm("`c'", "^1L[0-9]*\.Dehsp_c4_Na$") local u2diag_est_spna "yes"
    if regexm("`c'", "^L[0-9]*\.Dnc02$") local u2diag_est_dnc02 "yes"
}
cap frame drop u2_edu_dissolution
frame create u2_edu_dissolution
frame u2_edu_dissolution {
    gen str60 grp = ""
    gen str40 terms = ""
    gen long n_risk = .
    gen long n_risk_diss = .
    gen long n_est = .
    gen long n_est_diss = .
    gen str8 estimated = ""
}
local u2diag_risk "${u2_if_condition} & !missing(dcpex)"
forvalues g = 1/5 {
    if `g' == 1 {
        local glbl "In education this year (Ded = 1)"
        local gterm "Ded_Dag, Ded_Dag_sq, Ded_Dehsp_*, Ded_Dhesp_*"
        local gcond "Ded == 1"
        local gest "`u2diag_est_ded'"
    }
    if `g' == 2 {
        local glbl "Own education Na last year (l.Deh_c4_Na = 1)"
        local gterm "Deh_c4_Na_L1"
        local gcond "L.Deh_c4_Na == 1"
        local gest "`u2diag_est_na'"
    }
    if `g' == 3 {
        local glbl "Partner's education Na last year (l.Dehsp_c4_Na = 1)"
        local gterm "Dehsp_c4_Na_L1"
        local gcond "L.Dehsp_c4_Na == 1"
        local gest "`u2diag_est_spna'"
    }
    if `g' == 4 {
        local glbl "Children aged 0-2 last year (l.Dnc02 > 0)"
        local gterm "Dnc02_L1"
        local gcond "L.Dnc02 > 0 & !missing(L.Dnc02)"
        local gest "`u2diag_est_dnc02'"
    }
    if `g' == 5 {
        local glbl "None of the three education groups above"
        local gterm "-"
        // FI adaptation (2026-12-21, tiinasav): "& !missing(...)" added. A
        // missing lag (first wave, panel gap) passed "!= 1", so rows with
        // unknown lagged education were counted here although groups 2 and
        // 3 leave them out.
        local gcond "Ded != 1 & L.Deh_c4_Na != 1 & L.Dehsp_c4_Na != 1 & !missing(L.Deh_c4_Na, L.Dehsp_c4_Na)"
        local gest "-"
    }
    quietly count if `u2diag_risk' & `gcond'
    local n1 = r(N)
    quietly count if `u2diag_risk' & `gcond' & dcpex == 1
    local n2 = r(N)
    quietly count if in_sample == 1 & `gcond'
    local n3 = r(N)
    quietly count if in_sample == 1 & `gcond' & dcpex == 1
    local n4 = r(N)
    frame u2_edu_dissolution {
        local r = _N + 1
        set obs `r'
        replace grp = "`glbl'" in `r'
        replace terms = "`gterm'" in `r'
        replace n_risk = `n1' in `r'
        replace n_risk_diss = `n2' in `r'
        replace n_est = `n3' in `r'
        replace n_est_diss = `n4' in `r'
        replace estimated = "`gest'" in `r'
    }
}
capture frame u2_edu_dissolution: quietly save "$dir_reg_data/diag_03_u2_edu_dissolution_FI.dta", replace
if _rc != 0 {
    shell rm "$dir_reg_data/diag_03_u2_edu_dissolution_FI.dta"
    frame u2_edu_dissolution: quietly save "$dir_reg_data/diag_03_u2_edu_dissolution_FI.dta", replace
}
frame drop u2_edu_dissolution

* Save sample for later use (internal validation)
capture quietly save "$dir_reg_data/U2_sample", replace
if _rc != 0 {
	shell rm "$dir_reg_data/U2_sample.dta"
	quietly save "$dir_reg_data/U2_sample", replace
}

* Store model summary statistics
scalar r2_p = e(r2_p)
scalar N_sample = e(N)
scalar chi2 = e(chi2)
scalar ll = e(ll)

* FI adaptation (2026-08-02, tiinasav): record U2's spec/fit summary - see
* the frame setup note near the top of this file.
local diagreg_n      = N_sample
local diagreg_fitval = r2_p
local diagreg_chi2   = chi2
local diagreg_ll     = ll
local diagreg_ifcond "${u2_if_condition}"
local diagreg_spec   `"`e(cmdline)'"'
frame diagreg {
    local r = _N + 1
    set obs `r'
    replace process = "U2" in `r'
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

* FI adaptation (2026-08-06, tiinasav): persist U2's stability scalars and
* a "PASS" check_status IMMEDIATELY, before either exit-triggering check
* below runs - see U1's own identical note above for the full rationale.
local diagreg_maxeig    = max_eig
local diagreg_minratio  = min_ratio
frame diagreg {
    replace stability_max_eig   = `diagreg_maxeig'   in `=_N'
    replace stability_min_ratio = `diagreg_minratio' in `=_N'
    replace check_status        = "PASS"             in `=_N'
}
capture frame diagreg: quietly save "$dir_reg_data/diag_03_regression_summary_FI.dta", replace
if _rc != 0 {
    shell rm "$dir_reg_data/diag_03_regression_summary_FI.dta"
    frame diagreg: quietly save "$dir_reg_data/diag_03_regression_summary_FI.dta", replace
}

* FI adaptation (2026-08-06, tiinasav): both checks below gated by
* partnership_debug_mode - see U1's own identical note above.
* Outcome of max eigenvalue test
if max_eig < 1.0e-12 {
    if ${partnership_debug_mode} == 1 {
        display as error "WARNING: Maximum eigenvalue is too small (`max_eig') - partnership_debug_mode, not halting."
        display as error "The Variance-Covariance matrix is likely singular."
        frame diagreg {
            replace check_status = "WARN: near-singular (max eigenvalue < 1e-12) - debug mode, not halted" in `=_N'
        }
        capture frame diagreg: quietly save "$dir_reg_data/diag_03_regression_summary_FI.dta", replace
        if _rc != 0 {
            shell rm "$dir_reg_data/diag_03_regression_summary_FI.dta"
            frame diagreg: quietly save "$dir_reg_data/diag_03_regression_summary_FI.dta", replace
        }
    }
    else {
        display as error "CRITICAL ERROR: Maximum eigenvalue is too small (`max_eig')."
        display as error "The Variance-Covariance matrix is likely singular."
        frame diagreg {
            replace check_status = "FAIL: near-singular (max eigenvalue < 1e-12)" in `=_N'
        }
        capture frame diagreg: quietly save "$dir_reg_data/diag_03_regression_summary_FI.dta", replace
        if _rc != 0 {
            shell rm "$dir_reg_data/diag_03_regression_summary_FI.dta"
            frame diagreg: quietly save "$dir_reg_data/diag_03_regression_summary_FI.dta", replace
        }
        exit 999
    }
}

display "Stability Check Passed: Max Eigenvalue is " max_eig

* Outcome of eigenvalue ratio test
if min_ratio < 1.0e-12 {
    if ${partnership_debug_mode} == 1 {
        display as error "WARNING: Matrix is ill-conditioned (partnership_debug_mode - not halting). Min/Max ratio: " min_ratio
        frame diagreg {
            replace check_status = "WARN: ill-conditioned (min/max ratio < 1e-12) - debug mode, not halted" in `=_N'
        }
        capture frame diagreg: quietly save "$dir_reg_data/diag_03_regression_summary_FI.dta", replace
        if _rc != 0 {
            shell rm "$dir_reg_data/diag_03_regression_summary_FI.dta"
            frame diagreg: quietly save "$dir_reg_data/diag_03_regression_summary_FI.dta", replace
        }
    }
    else {
        display as error "Matrix is ill-conditioned. Min/Max ratio: " min_ratio
        frame diagreg {
            replace check_status = "FAIL: ill-conditioned (min/max ratio < 1e-12)" in `=_N'
        }
        capture frame diagreg: quietly save "$dir_reg_data/diag_03_regression_summary_FI.dta", replace
        if _rc != 0 {
            shell rm "$dir_reg_data/diag_03_regression_summary_FI.dta"
            frame diagreg: quietly save "$dir_reg_data/diag_03_regression_summary_FI.dta", replace
        }
        exit 506
    }
}

display "Stability Check Passed. Min/Max ratio: " min_ratio

* Export into Excel
putexcel set "$dir_reg_out/reg_partnership", sheet("U2") modify
putexcel B2 = matrix(b_trimmed)
putexcel C2 = matrix(V_trimmed)

* Labels
putexcel set "$dir_reg_out/reg_partnership", sheet("U2") modify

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
		labels_no_bl = regexm(labels_no_bl, "^c\.") :* (regexr(labels_no_bl, "^c\.", "") :+ "") :+ (!regexm(labels_no_bl, "^c\.") :* labels_no_bl)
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
    import delimited "$dir_reg_out/temp_labels.txt", clear varnames(1) encoding(utf8)

	gen n = _n

    * Export labels to Excel
	putexcel set "$dir_reg_out/reg_partnership", sheet("U2") modify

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
putexcel set "$dir_reg_out/reg_partnership", sheet("Gof") modify

putexcel A11 = ///
	"U2 - Partnership termination", bold

putexcel A13 = "Pseudo R-squared"
putexcel B13 = r2_p
putexcel A14 = "N"
putexcel B14 = N_sample
putexcel E13 = "Chi^2"
putexcel F13 = chi2
putexcel E14 = "Log likelihood"
putexcel F14 = ll

* FI adaptation (2026-12-10, tiinasav): the histogram of the predicted values is
* drawn by 03B from the saved sample file (pred_hist_FI.do), so a report run
* on its own shows a current figure.

* Clean up
drop in_sample p
scalar drop _all
matrix drop _all
frame drop temp_frame

* FI adaptation (2026-08-02, tiinasav): save the accumulated spec/fit
* summary for 11B_regression_summary_FI.do to read - ordinary
* capture+shell rm+retry save (see CLAUDE.md), not postfile/postclose.
capture frame diagreg: quietly save "$dir_reg_data/diag_03_regression_summary_FI.dta", replace
if _rc != 0 {
    shell rm "$dir_reg_data/diag_03_regression_summary_FI.dta"
    frame diagreg: quietly save "$dir_reg_data/diag_03_regression_summary_FI.dta", replace
}

capture log close

* FI adaptation (2026-08-03, tiinasav): auto-generate this script's own
* summary report at the end of every run, same invocation pattern as
* 01_reg_education_FI.do calling 01B_reg_education_summary_FI.do at its
* own end. 03B is also standalone-runnable on its own (see its own
* CONFIGURATION section).
* FI adaptation (2026-09-25, tiinasav): run time of this script so far, shown
* in 03B_reg_partnership_summary_FI.do's report.
global rt_secs_re03 ""
if "${rt_start_re03}" != "" global rt_secs_re03 = round((clock("`c(current_date)' `c(current_time)'", "DMYhms") - ${rt_start_re03}) / 1000)
// FI adaptation (2026-12-10, tiinasav): the year-by-year fit diagnostic
// for U1 U2 is run by 03B itself (diag_year_fit_FI.do), so a
// summary run on its own shows a current result.
do "$dir_scripts/03B_reg_partnership_summary_FI.do"
