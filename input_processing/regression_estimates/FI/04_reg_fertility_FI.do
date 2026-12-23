/*******************************************************************************
* PROJECT:  		SimPaths EU
* SECTION:			Fertility
* OBJECT: 			Having a child
* AUTHORS:			Daria Popova, Justin van de Ven, Ashley Burdett, Tiina Sävilammi
*					Aleksandra Kolndrekaj, Tiina Sävilammi
* LAST UPDATE:		December 2026 TS
* COUNTRY: 			Finland
********************************************************************************
* NOTES:			Simplified the fertility process for those in this initial
* 						education spell. Exclude l.dnc, l.dnc02, li.ydses_c5
* 						and model health as a continuous variable.
*
* 					Make sure the raw fertility rate file is in the data folder.
* 					Ensure the same numbers as used in SimPaths
*
* 					FI adaptation (2026-08-01, tiinasav): ported from
* 					input_processing/regression_estimates/PL/04_reg_fertility_PL.do.
* 					Two functional changes vs the PL original:
* 					  1) $dir_input_data now resolves to data_construction/FI's
* 					     own $dir_reg_data, since that pipeline's own
* 					     05_drop_hholds_slice_and_refactoring_FI.do already
* 					     produces this exact "${country}_pooled_ipop.dta" file
* 					     (see 00_master_regression_estimates_FI.do's RESOLVED note).
* 					  2) Replaced PL's manual "tab drgn1, gen(PL)" + rename chain
* 					     (which assumed PL's own region category scheme) with
* 					     the raw factor variable i.drgn1, since FI's drgn1 has
* 					     its own categories (see data_construction/FI/02_create_variables_FI.do's
* 					     REGION section) - same fix already applied in
* 					     data_construction/FI/04_reweight_FI.do.
* 					  3) FI adaptation (2026-09-04, tiinasav): drgn1 restored to
* 					     4 NUTS2012 groups, numbered to match EUROMOD's own
* 					     donor-file region variable - was 3 (FI1B+FI1C merged)
* 					     at the time note (2) above was first written.
* 					All "save" calls also use the read-only-save two-step
* 					capture/retry workaround per CLAUDE.md.
*
* 					FI adaptation (2026-08-02, tiinasav): RESOLVED - a real run
* 					failed on "projections_fertility.xlsx not found" in
* 					$dir_reg_data (this file's own regression_estimates/FI/data
* 					working folder - no such file existed there, or anywhere
* 					for FI). The "import excel" line below now reads from
* 					$dir_input_cc (input/FI/, the canonical path
* 					Parameters.java's resolveCountryFile() reads) instead,
* 					built by the new 00D_generate_projections_fertility_FI.do
* 					(FI adaptation (2026-11-27, tiinasav): the file now holds
* 					births per 1000 women aged 18-49 from
* 					align_popProjections.xlsx, the scale Java gives
* 					FertilityRate, not the TFR) - avoiding the same
* 					separate-working-copy drift risk already identified and
* 					fixed for time_series_factor.xlsx (see 00C's own header
* 					note and 08_reg_wages_FI.do's updated import line).
*******************************************************************************/

clear all
* FI adaptation (2026-09-25, tiinasav): start time of this script, for the run time
* shown in 04B_reg_fertility_summary_FI.do's report (computed right before that call).
global rt_start_re04 = clock("`c(current_date)' `c(current_time)'", "DMYhms")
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
capture log using "$dir_reg_log/reg_fertility.log", replace
if _rc != 0 {
    shell rm "$dir_reg_log/reg_fertility.log"
    log using "$dir_reg_log/reg_fertility.log", replace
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
    * 04B_reg_fertility_summary_FI.do's own summary report - persist the
    * VCV eigenvalue stability-check results F1 below already computes and
    * displays (max eigenvalue, min/max ratio), so the report can show them
    * without re-running anything. No new computation. Mirrors
    * 01_reg_education_FI.do's identical diagreg frame extension.
    gen double stability_max_eig = .
    gen double stability_min_ratio = .
    * FI adaptation (2026-08-06, tiinasav): PASS/FAIL/WARN status column, at
    * the user's request - mirrors 05_reg_health_FI.do's/01_reg_education_FI.do's
    * own check_status. Persisted (with an immediate re-save) right after
    * F1's stability values are computed, before either exit-triggering
    * check runs, so a FAILING run still shows here instead of leaving the
    * frame's row for F1 empty and never saved.
    gen str64 check_status = ""
}


/********************************* SET EXCEL FILE *****************************/

* Info sheet
putexcel set "$dir_reg_out/reg_fertility", sheet("Info") replace
putexcel A1 = "Description:", bold
putexcel B1 = "Model parameters governing projection of fertility"

putexcel A2 = "Authors:", bold
putexcel B2 = "Ashley Burdett, Aleksandra Kolndrekaj"
putexcel A3 = "Last edit:", bold
putexcel B3 = "12 Jan 2016 AB"

putexcel A5 = "Process:", bold
putexcel B5 = "Description:", bold
putexcel A6 = "F1"
putexcel B6 = "Probit regression estimates of the probability of having a child for women"


putexcel A8 = "Notes:", bold
* FI adaptation (2026-08-01, tiinasav): PL's own region note (PL4/PL5/PL6/
* PL10, Poludniowy omitted) described PL's region scheme, which no longer
* applies since this file uses i.drgn1 directly - updated to describe FI's
* own regions instead.
* FI adaptation (2026-09-04, tiinasav): drgn1 restored to 4 NUTS2012 groups,
* numbered to match EUROMOD's own donor-file region variable - was 3.
putexcel B8 = "Regions: drgn1 = 1 Länsi-Suomi (FI19), 2 Helsinki-Uusimaa (FI1B), 3 Etelä-Suomi (FI18/FI1C), 4 Pohjois- ja Itä-Suomi (FI13/FI1A/FI1D); Stata's i.drgn1 picks the omitted (base) category automatically."

putexcel set "$dir_reg_out/reg_fertility", sheet("Gof") modify
putexcel A1 = "Goodness of fit", bold


/********************************* PREPARE DATA *******************************/

* Convert the fertility rate into a .dta file
* FI adaptation (2026-08-02, tiinasav): reads from $dir_input_cc
* (input/FI/), not $dir_reg_data - see this file's own header note.
// FI adaptation (2026-12-22, tiinasav): read without firstrow, and the year
// taken from the header row instead of from the column letter. PL imports
// with firstrow, drops the variable named Fertility (column A) and counts
// the years from column B = 2011. A real run on 2026-12-22 stopped at
// "drop Fertility" (variable not found) after "(36 vars, 1 obs)", so the
// import had not named column A Fertility. Without firstrow every variable
// is named by its column letter, whatever the header cells hold. The sheet,
// as 00D_generate_projections_fertility_FI.do writes it: A1 "Fertility" and
// the years in B1, C1, ...; A2 "Value" and the rates below them. A sheet of
// another shape stops the run here, with its contents listed.
// FI adaptation (2026-12-22, tiinasav): the next run stopped here, and the
// listing showed why: A1 of the sheet 00D had written on Linux was empty
// (A2 "Value", the years and the rates were all there). 00D now writes A1
// again and checks the sheet itself. An empty A1 is not accepted here
// either: Java (ExcelAssistant.loadCoefficientMap) reads A1 as the header
// of the key column and fails on an empty cell.
import excel "$dir_input_cc/projections_fertility.xlsx", sheet("FertilityByYear") clear
local fert_ok = (_N == 2 & c(k) >= 2)
if `fert_ok' {
	capture confirm string variable A
	if _rc != 0 local fert_ok = 0
}
if `fert_ok' {
	if strtrim(A[1]) != "Fertility" | strtrim(A[2]) != "Value" local fert_ok = 0
}
if `fert_ok' {
	foreach v of varlist _all {
		if "`v'" == "A" continue
		capture confirm numeric variable `v'
		if _rc != 0 local fert_ok = 0
	}
}
if !`fert_ok' {
	display as error "04_reg_fertility_FI.do: the FertilityByYear sheet of $dir_input_cc/projections_fertility.xlsx is not in the layout 00D writes (A1 Fertility and the years in row 1, A2 Value and the rates in row 2, numbers only from column B on). What it holds:"
	describe, short
	if _N > 0 list in 1/`=min(5, _N)', noobs
	exit 459
}
drop A
// promote keeps the rates in double precision (PL's xpose without it may
// store them as float).
xpose, clear promote
rename (v1 v2) (swv dplfr)
quietly count if missing(swv) | missing(dplfr) | swv != round(swv)
if r(N) > 0 {
	display as error "04_reg_fertility_FI.do: `r(N)' columns of the FertilityByYear sheet have no whole year in row 1 or no rate in row 2."
	list swv dplfr, noobs sep(0)
	exit 459
}
isid swv
display as text "04_reg_fertility_FI.do: fertility rate read for the years " swv[1] "-" swv[_N] " (" _N " years)."

capture quietly save "$dir_reg_data/fertility_rate", replace
if _rc != 0 {
	shell rm "$dir_reg_data/fertility_rate.dta"
	quietly save "$dir_reg_data/fertility_rate", replace
}


* Load main data
* FI adaptation (2026-08-01, tiinasav): dir_input_data resolves to
* data_construction/FI's own $dir_reg_data - see 00_master_regression_estimates_FI.do's
* RESOLVED note.
use "$dir_input_data/${country}_pooled_ipop", clear
// FI adaptation (2026-12-21, tiinasav): estimation years only, survey years
// first_sim_year - 1 to last_sim_year (00A, program re_estimation_years).
re_estimation_years

* Ensure missing is missing
// FI adaptation (2026-12-21, tiinasav): dhesp, dehsp_c3 and lesdf_c4 added. 02 sets them to -9 for
// persons without a partner, so the "tab ..., gen()" dummies below got a
// first dummy for -9 and every name was shifted by one (Dhesp_Poor was
// really "no partner"). The dummies are not used in F1, so the
// estimates do not change.
recode dhe dnc dnc02 deh_c3 les_c3 ydses_c5 dcpst drgn1 sprfm scedsmpl ///
	 dchpd dhesp dehsp_c3 lesdf_c4 (-9=. )


* Sample selection
drop if dag < 16

* Adjust variables

* Time transformations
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

* Have any number of children dummy
tab dchpd
replace dchpd = 1 if dchpd == 2 | dchpd == 3 | dchpd == 4 | dchpd == 5



* Labeling and formating variables
label def jbf 1 "Employed" 2 "Student" 3 "Not Employed"
label def edd 1 "Degree"	2 "High school" ///
				3 "Other/No Qualification"
label def hht 1 "Couples with No Children" 2 "Couples with Children" ///
				3 "Single with No Children" 4 "Single with Children"
label def gdr 1  "Male" 0 "Female"
label def yn	1 "Yes" 0 "No"

label val dgn gdr
label val drgn1 rgna
label val dhhtp_c4 hht
label val les_c3 jbf
label val deh_c3 edd
label val ded yn

label var dgn "Gender"
label var dag "Age"
label var dagsq "Age Squared"
label var drgn1 "Region"
label var dhhtp_c4 "Household Type: 4 Category"
label var stm "Year"
label var les_c3 "Employment Status: 3 Category"
label var dhe "Self-rated Health"
label var deh_c3 "Educational Attainment: 3 Category"
label var dnc "Number of Children in Household"
label var dnc02 "Number of Children aged 0-2 in Household"
label var ydses_c5 "Annual Household Income Quintile"


* Alter names and create dummies for automatic labelling
gen Dgn = dgn

gen Dag = dag

gen Dag_sq = dagsq
xtset idperson swv

* FI adaptation (2026-08-01, tiinasav): PL's manual "tab drgn1, gen(PL)" +
* rename chain assumed PL's own region category scheme (4 regions renumbered
* into PL4/PL5/PL6/PL10). FI's drgn1 has its own 4 categories (see
* data_construction/FI/02_create_variables_FI.do's REGION section: 1="FI19 -
* Länsi-Suomi", 2="FI1B - Helsinki-Uusimaa", 3="FI1C - Etelä-Suomi",
* 4="FI1D - Pohjois- ja Itä-Suomi"), so this uses the raw factor variable
* i.drgn1 directly, letting Stata pick its own base category - same fix
* already applied in data_construction/FI/04_reweight_FI.do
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
gen Deh_c4=deh_c4

gen Ydses_c5 = ydses_c5

gen New_rel = new_rel

gen Dcpyy = dcpyy_st

gen Dcpagdf = dcpagdf

gen Ypnbihs_dv = ypnbihs_dv

gen Ynbcpdf_dv = ynbcpdf_dv

gen Ded_2 = 1 - ded

* Generate interactions
gen Les_c4_Student_Dgn = Dgn * Les_c4_Student
gen Les_c4_NotEmployed_Dgn = Dgn * Les_c4_NotEmployed
gen Les_c4_Retired_Dgn = Dgn * Les_c4_Retired

gen Ded_Dag =  Ded * c.Dag
gen Ded_Dag_sq = Ded * Dag_sq
gen Ded_Dgn = Ded * Dgn

gen Ded_Dhe_Poor=Ded * Dhe_Poor
gen Ded_Dhe_Fair=Ded * Dhe_Fair
gen Ded_Dhe_Good=Ded * Dhe_Good
gen Ded_Dhe_VeryGood=Ded * Dhe_VeryGood
gen Ded_Dhe_Excellent=Ded * Dhe_Excellent

gen Ded_Dcpst_Single = Dcpst_Single * Ded

* Lagged interactions
xtset idperson swv
gen Ded_Dcpst_Single_L1 = l.Dcpst_Single * Ded

* Set data
xtset idperson swv

* Merge in fertility rate
merge m:1 swv using "$dir_reg_data/fertility_rate"

drop if _m == 2
drop _m

gen FertilityRate = dplfr

sort idperson swv


/********************************** ESTIMATION ********************************/

/*********************** F1: PROBABILITY OF HAVING A CHILD ********************/

xtset idperson swv
tab dchpd if (sprfm == 1  & dgn == 0)

* Estimation
// FI adaptation (2026-10-01, tiinasav): removed Ded_Dcpst_Single and
// Ded_Dcpst_Single_L1 at the user's request. A real run (2026-10-01) did not
// converge (r(430)): Ded_Dcpst_Single predicted failure perfectly (single
// students had no births, 1710 obs dropped), Ded_Dcpst_Single_L1 was 4.5 with
// SE 6.3, and 1.Ded ran off to about -12 with no SE (the deployed F1 already
// had Ded = -11.6, i.e. the separation predates the Y2020/Y2021 addition, which
// only tipped it into non-convergence). The partnership effect for students
// cannot be estimated from FI's data; Ded and Ded_Dag stay. The two tables
// below show the cells behind this decision.
tab dchpd Dcpst_Single if Ded == 1 & ${f1_if_condition}, missing
* tab does not accept time-series operators, so the lag is materialised first.
capture drop tmp_l_dcpst_single
gen tmp_l_dcpst_single = L.Dcpst_Single
tab dchpd tmp_l_dcpst_single if Ded == 1 & ${f1_if_condition}, missing
drop tmp_l_dcpst_single
// FI adaptation (2026-10-01, tiinasav): added Y2020 and Y2021 (COVID years; 2021 is also
// the EU-SILC register-based activity status break) at the user's request -
// SimPathsEU's original convention (still in EL/HU/IT and in PL before its
// 2026-01 re-estimation, which dropped them without a documented reason).
// Java already knows Y2020/Y2021 (Person.DoublesVariables). See TODO.md.
probit dchpd i.Ded Dag Dag_sq i.Dhe_Fair i.Dhe_Good i.Dhe_VeryGood ///
	i.Dhe_Excellent i.Dcpst_Single li.Dcpst_Single Ded_Dag /*Ded_Dag_sq*/ ///
	Ded_Dhe_Poor Ded_Dhe_Fair  ///
	Ded_Dhe_Good Ded_Dhe_VeryGood Ded_Dhe_Excellent li.Ydses_c5_Q2 ///
	li.Ydses_c5_Q3 li.Ydses_c5_Q4 li.Ydses_c5_Q5 l.Dnc l.Dnc02 i.Deh_c4_Low ///
	i.Deh_c4_High FertilityRate li.Les_c3_Student li.Les_c3_NotEmployed ///
	Year_transformed Year_transformed_sq Y2020 Y2021 $regions if ${f1_if_condition} ///
	[pw=dwt], vce(robust)

* Save raw results
matrix results = r(table)
matrix results = results[1..6,1...]'

putexcel set "$dir_raw_results/fertility/fertility", ///
	sheet("Process F1") replace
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
* evidently writes its own F1.txt more than once per call (draft pass,
* then final pass) - the second write hits a file outreg2 itself just
* created moments earlier in the SAME call. Fix: let outreg2 write to a
* LOCAL (non-FUSE) /tmp path instead, then copy only the finished .doc
* across to the real destination afterward - a single write to that path.
local tmp_f1 "/tmp/simpathsfi_outreg2_F1"
capture confirm file "`tmp_f1'.doc"
if _rc == 0 shell rm "`tmp_f1'.doc"
capture confirm file "`tmp_f1'.txt"
if _rc == 0 shell rm "`tmp_f1'.txt"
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
outreg2 using "`tmp_f1'.doc", replace stats(coef se pval) ///
title("Process F1: Probability of Having a Child") ///
	ctitle(Birth) label side dec(2) noparen ///
	`addstat_clause' ///
	addnote(`"Note: Regression if condition = (${f1_if_condition})"')

capture confirm file "$dir_raw_results/fertility/F1.doc"
if _rc == 0 shell rm "$dir_raw_results/fertility/F1.doc"
shell cp "`tmp_f1'.doc" "$dir_raw_results/fertility/F1.doc"

* Save sample inclusion indicator and predicted probabilities
gen in_sample = e(sample)
predict p

* Save sample for estimate validation
capture quietly save "$dir_reg_data/F1_sample", replace
if _rc != 0 {
	shell rm "$dir_reg_data/F1_sample.dta"
	quietly save "$dir_reg_data/F1_sample", replace
}

* Store model summary statistics
scalar r2_p = e(r2_p)
scalar N_sample = e(N)
scalar chi2 = e(chi2)
scalar ll = e(ll)

* FI adaptation (2026-08-02, tiinasav): record F1's spec/fit summary - see
* the frame setup note near the top of this file. Scalars are captured into
* locals BEFORE switching into the diagreg frame - inside "frame diagreg {"
* a bare scalar name would be ambiguous with that frame's own same-named
* variable (Stata resolves to the variable, not the scalar), so referencing
* the scalars directly there would silently write missing values.
local diagreg_n      = N_sample
local diagreg_fitval = r2_p
local diagreg_chi2   = chi2
local diagreg_ll     = ll
local diagreg_ifcond "${f1_if_condition}"
local diagreg_spec   `"`e(cmdline)'"'
frame diagreg {
    local r = _N + 1
    set obs `r'
    replace process = "F1" in `r'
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
* forces an exit(506). (Ded_Dgn itself is generated but unused in this
* file's own live model - see CHANGES_TO_CODE.md - so this note is for any
* future interaction added here, not a currently-active risk.)
matrix symeigen X lambda = V_trimmed

scalar max_eig = lambda[1,1]

scalar min_ratio = lambda[1, colsof(lambda)] / max_eig

* FI adaptation (2026-08-06, tiinasav): persist F1's stability scalars and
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
capture frame diagreg: quietly save "$dir_reg_data/diag_04_regression_summary_FI.dta", replace
if _rc != 0 {
    shell rm "$dir_reg_data/diag_04_regression_summary_FI.dta"
    frame diagreg: quietly save "$dir_reg_data/diag_04_regression_summary_FI.dta", replace
}

* FI adaptation (2026-08-06, tiinasav): both checks below gated by
* fertility_debug_mode, at the user's request - mirrors health_debug_mode's
* own existing WARN-vs-hard-stop pattern in 05_reg_health_FI.do. 1 (debug,
* current default) downgrades a failing check to a warning and lets F1
* continue; 0 (production) keeps the original hard stop.
* Outcome of max eigenvalue test
if max_eig < 1.0e-12 {
    if ${fertility_debug_mode} == 1 {
        display as error "WARNING: Maximum eigenvalue is too small (`max_eig') - fertility_debug_mode, not halting."
        display as error "The Variance-Covariance matrix is likely singular."
        frame diagreg {
            replace check_status = "WARN: near-singular (max eigenvalue < 1e-12) - debug mode, not halted" in `=_N'
        }
        capture frame diagreg: quietly save "$dir_reg_data/diag_04_regression_summary_FI.dta", replace
        if _rc != 0 {
            shell rm "$dir_reg_data/diag_04_regression_summary_FI.dta"
            frame diagreg: quietly save "$dir_reg_data/diag_04_regression_summary_FI.dta", replace
        }
    }
    else {
        display as error "CRITICAL ERROR: Maximum eigenvalue is too small (`max_eig')."
        display as error "The Variance-Covariance matrix is likely singular."
        frame diagreg {
            replace check_status = "FAIL: near-singular (max eigenvalue < 1e-12)" in `=_N'
        }
        capture frame diagreg: quietly save "$dir_reg_data/diag_04_regression_summary_FI.dta", replace
        if _rc != 0 {
            shell rm "$dir_reg_data/diag_04_regression_summary_FI.dta"
            frame diagreg: quietly save "$dir_reg_data/diag_04_regression_summary_FI.dta", replace
        }
        exit 999
    }
}

display "Stability Check Passed: Max Eigenvalue is " max_eig

* Outcome of eigenvalue ratio test
if min_ratio < 1.0e-12 {
    if ${fertility_debug_mode} == 1 {
        display as error "WARNING: Matrix is ill-conditioned (fertility_debug_mode - not halting). Min/Max ratio: " min_ratio
        frame diagreg {
            replace check_status = "WARN: ill-conditioned (min/max ratio < 1e-12) - debug mode, not halted" in `=_N'
        }
        capture frame diagreg: quietly save "$dir_reg_data/diag_04_regression_summary_FI.dta", replace
        if _rc != 0 {
            shell rm "$dir_reg_data/diag_04_regression_summary_FI.dta"
            frame diagreg: quietly save "$dir_reg_data/diag_04_regression_summary_FI.dta", replace
        }
    }
    else {
        display as error "Matrix is ill-conditioned. Min/Max ratio: " min_ratio
        frame diagreg {
            replace check_status = "FAIL: ill-conditioned (min/max ratio < 1e-12)" in `=_N'
        }
        capture frame diagreg: quietly save "$dir_reg_data/diag_04_regression_summary_FI.dta", replace
        if _rc != 0 {
            shell rm "$dir_reg_data/diag_04_regression_summary_FI.dta"
            frame diagreg: quietly save "$dir_reg_data/diag_04_regression_summary_FI.dta", replace
        }
        exit 506
    }
}

display "Stability Check Passed. Min/Max ratio: " min_ratio

* Export into Excel
putexcel set "$dir_reg_out/reg_fertility", sheet("F1") modify
putexcel B2 = matrix(b_trimmed)
putexcel C2 = matrix(V_trimmed)

* Labels
putexcel set "$dir_reg_out/reg_fertility", sheet("F1") modify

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
    import delimited "$dir_reg_out/temp_labels.txt", clear varnames(1) encoding(utf8)

	gen n = _n

    * Export labels to Excel
	putexcel set "$dir_reg_out/reg_fertility", sheet("F1") modify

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
putexcel set "$dir_reg_out/reg_fertility", sheet("Gof") modify

putexcel A9 = "F1 - Fertility ", bold

putexcel A11 = "Pseudo R-squared"
putexcel B11 = r2_p
putexcel A12 = "N"
putexcel B12 = N_sample
putexcel E11 = "Chi^2"
putexcel F11 = chi2
putexcel E12 = "Log likelihood"
putexcel F12 = ll

* FI adaptation (2026-12-10, tiinasav): the histogram of the predicted values is
* drawn by 04B from the saved sample file (pred_hist_FI.do), so a report run
* on its own shows a current figure.

* Clean up
drop in_sample p
scalar drop _all
matrix drop _all
frame drop temp_frame


* FI adaptation (2026-08-02, tiinasav): save the accumulated F1 spec/fit
* summary for 11B_regression_summary_FI.do to read - ordinary
* capture+shell rm+retry save (see CLAUDE.md), not postfile/postclose.
capture frame diagreg: quietly save "$dir_reg_data/diag_04_regression_summary_FI.dta", replace
if _rc != 0 {
    shell rm "$dir_reg_data/diag_04_regression_summary_FI.dta"
    frame diagreg: quietly save "$dir_reg_data/diag_04_regression_summary_FI.dta", replace
}

capture log close

* FI adaptation (2026-08-03, tiinasav): auto-generate this script's own
* summary report at the end of every run, same invocation pattern as
* 01_reg_education_FI.do calling 01B_reg_education_summary_FI.do at its
* own end. 04B is also standalone-runnable on its own (see its own
* CONFIGURATION section).
* FI adaptation (2026-09-25, tiinasav): run time of this script so far, shown
* in 04B_reg_fertility_summary_FI.do's report.
global rt_secs_re04 ""
if "${rt_start_re04}" != "" global rt_secs_re04 = round((clock("`c(current_date)' `c(current_time)'", "DMYhms") - ${rt_start_re04}) / 1000)
// FI adaptation (2026-12-10, tiinasav): the year-by-year fit diagnostic
// for F1 is run by 04B itself (diag_year_fit_FI.do), so a
// summary run on its own shows a current result.
do "$dir_scripts/04B_reg_fertility_summary_FI.do"

