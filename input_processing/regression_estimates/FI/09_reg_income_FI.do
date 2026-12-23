********************************************************************************
* PROJECT:  		SimPaths EU
* SECTION:			Non-employment/non-benefit income
* OBJECT: 			Final Regresion Models
* AUTHORS:			Daria Popova, Justin van de Ven, Ashley Burdett, Tiina Sävilammi
* LAST UPDATE:		December 2026 TS
* COUNTRY: 			Finland
********************************************************************************
* NOTES:
* 					I1a - Capital income (in cont edu, selection & amount)
* 					I1b - Capital income (not in cont edu, selection & amount)
*
* 					Estimate both
* 					Explored using les_c4 instead of les_c3, but didn't make a
* 						material difference.
*
* 					FI adaptation (2026-08-01, tiinasav): ported from
* 					input_processing/regression_estimates/PL/09_reg_income_PL.do.
* 					Two functional changes vs the PL original:
* 					  1) $dir_input_data now resolves to data_construction/FI's
* 						 own $dir_reg_data, since that pipeline's own
* 						 05_drop_hholds_slice_and_refactoring_FI.do already
* 						 produces this exact "${country}_pooled_ipop.dta" file
* 						 (see 00_master_regression_estimates_FI.do's RESOLVED note).
* 					  2) The region-dummy block (PL's manual
* 						 "tab drgn1, gen(PL)" + rename chain assuming PL's own
* 						 4-category region scheme) was replaced with the
* 						 generic "i.drgn1" factor-variable reference, since
* 						 FI's own drgn1 (data_construction/FI/02_create_variables_FI.do)
* 						 has its own categories. This mirrors the same fix
* 						 already applied in data_construction/FI/04_reweight_FI.do
* 						 ("ib10.drgn1" -> "i.drgn1").
* 					  3) FI adaptation (2026-09-04, tiinasav): drgn1 restored to
* 						 4 NUTS2012 groups, numbered to match EUROMOD's own
* 						 donor-file region variable - was 3 (FI1B+FI1C merged)
* 						 at the time note (2) above was first written.
* 					All other tab/rename blocks below (deh_c3, deh_c4, les_c3,
* 					les_c4, ydses_c5, dhe, dhesp, dehsp_c3, lesdf_c4, dhhtp_c4)
* 					are on generic EU-SILC-harmonized SimPaths-derived
* 					categorical variables with a fixed category count/order by
* 					construction (not PL-specific) and are copied verbatim.
* 					No statistical model specifications (spline knots,
* 					controls, functional forms, year-dummy ranges) were
* 					altered - this is a faithful structural port, not a
* 					re-estimation. FI's own first_sim_year=2011/last_sim_year=2023
* 					match the PL original's year range, so year dummies need
* 					no changes.
*
********************************************************************************

clear all
* FI adaptation (2026-09-25, tiinasav): start time of this script, for the run time
* shown in 09B_reg_income_summary_FI.do's report (computed right before that call).
global rt_start_re09 = clock("`c(current_date)' `c(current_time)'", "DMYhms")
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
capture log using "$dir_reg_log/reg_income.log", replace
if _rc != 0 {
    shell rm "$dir_reg_log/reg_income.log"
    log using "$dir_reg_log/reg_income.log", replace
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
    * 09B_reg_income_summary_FI.do's own summary report - persist the VCV
    * eigenvalue stability-check results each applicable model below already
    * computes and displays (max eigenvalue, min/max ratio), so the report
    * can show them without re-running anything. No new computation. Same
    * addition as 01_reg_education_FI.do's own diagreg frame.
    gen double stability_max_eig = .
    gen double stability_min_ratio = .
    * FI adaptation (2026-08-06, tiinasav): PASS/FAIL/WARN status column, at
    * the user's request - mirrors 05_reg_health_FI.do's/01_reg_education_FI.do's
    * own check_status. Persisted (with an immediate re-save) right after
    * each applicable model's stability values are computed, before either
    * exit-triggering check runs, so a FAILING run still shows here instead
    * of leaving the frame's row for that model empty and never saved.
    gen str64 check_status = ""
}


/********************************* SET EXCEL FILE *****************************/

* Info sheet
putexcel set "$dir_reg_out/reg_income", sheet("Info") replace
putexcel A1 = "Description:", bold
putexcel B1 = "This file contains regression estimates used by process I3, capital income. The data suggests there is no private pension income "

putexcel A2 = "Authors:", bold
putexcel B2 = "Ashley Burdett, Aleksandra Kolndrekaj"
putexcel A3 = "Last edit:", bold
putexcel B3 = "12 Jan 2016 AB"

putexcel A5 = "Process:", bold
putexcel B5 = "Description:", bold

putexcel A6 = "Process I1a"
putexcel B6 = "Logit regression estimates of the probability of receiving capital income "

putexcel A8 = "Process I1b"
putexcel B8 = "OLS regression estimates (ihs) capital income amount -  who receive capital income"

putexcel A12 = "Notes:", bold
putexcel B12 = "Categorical health variable modelled as continuous"
* FI adaptation (2026-08-01, tiinasav): PL's region note below described PL's
* own 4-category region scheme (PL4/PL5/PL6/PL10). FI's drgn1 instead has its
* own 4 categories handled directly via i.drgn1 (see region-dummy block
* below), so this note is updated to describe FI's own regions rather than
* PL's.
* FI adaptation (2026-09-04, tiinasav): drgn1 restored to 4 NUTS2012 groups,
* numbered to match EUROMOD's own donor-file region variable - was 3
* (FI1B+FI1C merged) at the time the note above was first written.
putexcel B12 = "Regions: FI19 = Lansi-Suomi, FI1B = Helsinki-Uusimaa, FI1C = Etela-Suomi, FI1D = Pohjois- ja Ita-Suomi (i.drgn1 factor variable; Stata selects its own base category)."

* Goodness of fit
putexcel set "$dir_reg_out/reg_income", sheet("Gof") modify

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
recode dgn dag dagsq dhe drgn1 stm scedsmpl deh_c3 deh_c4 les_c4 les_c3 ///
	dhhtp_c4 dhe (-9=.)

* Remove children
drop if dag < 16

* Adjust variables

sum yplgrs_dv ypncp ypnoab /*pred_hourly_wage*/

* Time variables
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
* FI adaptation (2026-10-08, tiinasav): compared with the four-digit year.
* stm is the interview year with four digits (02_create_variables_FI.do,
* pb110), and unlike 01-08 this script never subtracts 2000 from it
* (Year_transformed = stm - 2000 below relies on that), so the two-digit
* comparison was never true: every y<year>, and with it Y2020 and Y2021,
* was 0 and the I1a / I1b regressions dropped both dummies. The same bug
* is in PL's 09_reg_income_PL.do (gen y2011 = (stm == 11) and so on,
* Year_transformed = stm - 2000); PL's file is left as it is.
* PL original: gen y`yr' = (stm == `yy') with yy = yr - 2000
local fsy = ${first_sim_year}
local lsy = ${last_sim_year}
forvalues yr = `fsy'/`lsy' {
    gen y`yr' = (stm == `yr')
}
* every generated dummy must be 1 for some observation, else stm is not
* what this block expects
forvalues yr = `fsy'/`lsy' {
    quietly count if y`yr' == 1
    if r(N) == 0 {
        display as error "09_reg_income_FI.do: year dummy y`yr' is 0 for every observation - check that stm is the four-digit interview year."
        exit 459
    }
}

bys swv idhh: gen nwa = _N

gen ypncp_lvl = sinh(ypncp)


* Trim the top captial income percentile
sum ypncp, det
scalar p99 = r(p99)

replace ypncp = . if ypncp >= p99


gen receives_ypncp = (ypncp > 0 & !missing(ypncp))

gen  ypnbihs_dv_sq = ypnbihs_dv^2


* Labeling and formating variables
label def jbf 1 "Employed" 2 "Student" 3 "Not Employed"
label def edd 1 "Degree"	2 "High school" ///
				3 "Other/No Qualification"
label def gdr 1  "Male" 0 "Female"

label def yn	1 "Yes" 0 "No"
label def hht 1 "Couples with No Children" 2 "Couples with Children" ///
				3 "Single with No Children" 4 "Single with Children"

label val dgn gdr
label val les_c3 jbf
label val deh_c3 edd
label val dcpen dcpex yn
label val lesdf_c4 dces
label val ded dlltsd yn
label val dhhtp_c4 hht


label var dgn "Gender"
label var dag "Age"
label var dagsq "Age Squared"
label var drgn1 "Region"
label var stm "Year"
label var les_c3 "Employment Status: 3 Category"
label var deh_c3 "Educational Attainment: 3 Category"
label var dhhtp_c4 "Household Type: 4 Category"
label var dnc "Number of Children in Household"
label var dnc02 "Number of Children aged 0-2 in Household"
label var dhe "Self-rated Health"
label var ydses_c5 "Annual Household Income Quintile"
label var dlltsd "Long-term Sick or Disabled"
label var dcpen "Entered a new Partnership"
label var dcpex "Partnership dissolution"
label var lesdf_c4 "Differential Employment Status"
label var ypnbihs_dv "Personal Non-benefit Gross Income"
label var ypnoab_lvl "Real pension income, level"
label var ypnoab "Real pension income, IHS"
label var ypnbihs_dv_sq "Personal Non-benefit Gross Income Squared"
label var ynbcpdf_dv "Differential Personal Non-Benefit Gross Income"
label var ypncp "Gross real monthly personal non-emp capital income, asinh"

* Alter names and create dummies for automatic labelling
gen Dgn = dgn

gen Ded= ded

gen Dag = dag

gen  Dag_sq = dagsq

* FI adaptation (2026-08-01, tiinasav): PL's original built region dummies via
* a manual "tab drgn1, gen(PL)" + rename chain that assumed PL's own 4-category
* region scheme (PL1-PL4 tabbed and renamed to PL4/PL5/PL6/PL10). FI's own
* drgn1 (data_construction/FI/02_create_variables_FI.do) has its own 4
* categories (1="FI19 - Lansi-Suomi", 2="FI1B - Helsinki-Uusimaa", 3="FI1C -
* Etela-Suomi", 4="FI1D - Pohjois- ja Ita-Suomi"), so the manual tab/rename
* chain does not port over. Use the raw factor variable directly instead,
* letting Stata pick its own valid base category - the same fix already
* applied in data_construction/FI/04_reweight_FI.do ("ib10.drgn1" ->
* "i.drgn1").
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

tab dhhtp_c4, gen(Dhhtp_c4_)
rename Dhhtp_c4_1 Dhhtp_c4_CoupleNoChildren
rename Dhhtp_c4_2 Dhhtp_c4_CoupleChildren
rename Dhhtp_c4_3 Dhhtp_c4_SingleNoChildren
rename Dhhtp_c4_4 Dhhtp_c4_SingleChildren

gen Dnc = dnc

gen Dnc02 = dnc02

gen Year_transformed = stm - 2000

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

gen Ydses_c5 = ydses_c5

gen New_rel = new_rel

gen Dcpyy = dcpyy_st

gen Dcpagdf = dcpagdf

gen Ypnbihs_dv = ypnbihs_dv

gen Ynbcpdf_dv = ynbcpdf_dv

gen Yplgrs_dv = yplgrs_dv

gen Ypncp = ypncp

gen Ln_Ypncp=ln_ypncp

* Age centred
gen Dag_c20 = dag - 20
gen Dag_c20_sq = Dag_c20^2

gen Dag_c42 = dag - 42
gen Dag_c42_sq = Dag_c42^2

* Generate interactions

gen Ded_Dgn = Ded * Dgn
gen Ded_Dag =  Ded * Dag
gen Ded_Dag_sq = Ded *Dag_sq
gen Ded_Dag_c20 = Ded * Dag_c20
gen Ded_Dag_c20_sq = Ded * Dag_c20_sq

xtset idperson swv

* FI adaptation (2026-09-15, tiinasav): RESOLVED (I1a quasi-separation) -
* Ded_Dhe_Fair_L1/Good_L1/VeryGood_L1/Excellent_L1 (Ded x lagged self-rated
* health) dropped from I1a entirely, at the user's own request, rather than
* diagnosed/patched further. Rationale: (1) I1b already excludes these same
* four terms (see its own commented-out varlist below) - inherited
* unchanged from PL's own do-file (confirmed identical in
* regression_estimates/PL/09_reg_income_PL.do), so FI's own I1a dropping
* them too makes the two equations consistent; (2) unlike Ded_Ypncp_L1/L2
* and Ded_Yplgrs_dv_L1/L2 (Ded x OWN lagged outcome - a direct persistence
* channel) or Ded_Dgn (Ded x gender), there is no comparably strong a
* priori mechanism for a student's marginal effect of past general health
* on capital-income receipt to differ from a non-student's - this is the
* weakest-motivated interaction in the model and also the one whose
* extreme (~-15 to -20) coefficients and blank Std. Err. mark it as the
* source of I1a's quasi-separation (see income_summary_FI.html, 8 Sep 2026
* run); (3) PL's own I1a keeps these four terms and converges cleanly on
* PL's data (confirmed: input/PL/reg_income.xlsx's I1a sheet has 35 fully
* populated rows) - so this is a genuine FI-specific specification
* deviation, not a shared bug fix, parallel to how Ded_Dag/Ded_Dag_sq were
* already dropped from PL's/FI's shared abandoned I1a attempt above; (4)
* safe on the Java side - Ded_Dhe_Fair_L1 etc. are pre-existing
* Person.DoublesVariables enum members (never a new name Java must learn),
* so removing them from reg_income.xlsx's I1a sheet just means Java no
* longer finds a coefficient for them, exactly like Ded_Dag_sq's own
* precedent. The lagged health dummies' own MAIN effects (l.Dhe_Fair/
* Good/VeryGood/Excellent) stay in the model unchanged - only the
* Ded-specific interaction is removed. The gen statements that built these
* four terms are removed below since they are now unused everywhere in
* this file (I1b's own copies were already commented out).

gen Ded_Ypncp_L1 = l.Ypncp * Ded
gen Ded_Yplgrs_dv_L1 = l.Yplgrs_dv * Ded
gen Ded_Yplgrs_dv_L2 = l2.Yplgrs_dv * Ded
gen Ded_Ypncp_L2 = l2.Ypncp * Ded

gen Ded_Ln_Ypncp_L1 = l.Ln_Ypncp * Ded
gen Ded_Ln_Ypncp_L2 = l2.Ln_Ypncp * Ded

* Set data
xtset idperson swv


/********************************** ESTIMATION ********************************/

/*************** I1a: PROBABILITY OF RECEIVEING CAPITAL INCOME ****************/

/*
logit receives_ypncp i.dgn dag dagsq ib1.deh_c3 li.les_c4 lib1.dhhtp_c4 ///
	l.dhe l.yplgrs_dv l.ypncp l2.yplgrs_dv l2.ypncp i.drgn1 stm Y2020 ///
	Y2021 if ded == 0 [pweight = dimxwt], vce(cluster idperson) base
removed for multicollinearity issues Ded_Dag*/

* FI adaptation (2026-09-04, tiinasav): a real run hit "convergence not
* achieved" r(430) on this model - several regressors (Deh_c4_Low/Medium/
* High, and the Ded_* interaction terms) showed coefficients around -17 to
* -20, the classic signature of quasi/complete separation. Since this
* script normally runs as part of 00_master_regression_estimates_FI.do's
* uninterrupted "do" chain (not "capture noisily"), an r(430) here kills
* the whole batch process - there is no surviving interactive session
* afterward to run diagnostic tabs against. Added these two checks right
* before the model so the evidence lands in this script's own log
* automatically, whether or not the model itself converges this time.
* FI adaptation (2026-09-10, tiinasav): the ORIGINAL version of this check
* (entry from 2026-09-04) tabbed Deh_c4_Na alone, never crossed with the
* outcome - so it could show "not empty" while still hiding a degenerate
* (all-0 or all-1) outcome within that category. Crossed with
* receives_ypncp now, for real.
capture noisily tab receives_ypncp Deh_c4_Na if ${i1a_if_condition}, missing
capture noisily tab receives_ypncp Ded if ${i1a_if_condition}
* FI adaptation (2026-09-09, tiinasav): same idea, but for the Ded_Dgn
* interaction specifically (currently in education AND male) rather than
* plain Ded - see H1's own Ded_Dgn/Dhe_Fair_L1 incident in
* CHANGES_TO_CODE.md for a worked example of this exact rare-cell pattern
* producing an exact/near-exact singular VCV.
capture noisily tab receives_ypncp Ded_Dgn if ${i1a_if_condition}, missing

* FI adaptation (2026-09-10, tiinasav): the checks above found no empty
* cell, yet the crash still named Deh_c4_Low/Medium/High as extreme
* (coefficients ~-16 to -20). Two real Stata syntax bugs in the previous
* attempt at this (entry 375), both confirmed by a real run's own error
* output, fixed here: (1) "Deh_c4" is not itself a variable - only
* "deh_c4" (the original categorical) and the individual
* "Deh_c4_Na/High/Medium/Low" dummies exist, so "tab Ded Deh_c4" hit
* "ambiguous abbreviation"; fixed by using lowercase deh_c4. (2) tab does
* not accept factor-variable/time-series operators ("l.") directly in its
* varlist ("factor-variable and time-series operators not allowed").
* Since Deh_c4_Low/Medium/High share the SAME omitted base (deh_c4==Na,
* per this model's own "i.Deh_c4_Low i.Deh_c4_Medium i.Deh_c4_High" - no
* dummy for Na) and all three show near-identical extreme coefficients,
* the leading hypothesis is that deh_c4==Na alone (near-)perfectly
* determines receives_ypncp - checked directly by the first tab above and
* by "Ded deh_c4" below.
* FI adaptation (2026-09-15, tiinasav): RESOLVED (I1a quasi-separation) -
* the second front this block used to check, Ded_Dhe_*_L1 (Ded x lagged
* health), is no longer part of the model at all (see this file's own
* RESOLVED note above Ded_Ypncp_L1's gen statement) - the temporary
* diagnostic tabs that materialized l.Dhe_* into plain temp_l_dhe_*
* variables to check THAT interaction's cells are removed accordingly;
* they would no longer test anything the live model actually estimates.
capture noisily tab Ded deh_c4 if ${i1a_if_condition}, missing

logit receives_ypncp i.Dgn c.Dag c.Dag c.Dag_sq l.Dhe_Poor l.Dhe_Fair ///
	l.Dhe_Good l.Dhe_VeryGood l.Dhe_Excellent lc.Ypncp lc.Yplgrs_dv ///
	l2c.Yplgrs_dv l2c.Ypncp Ded_Dgn Ded_Dag_sq ///
	Ded_Ypncp_L1 Ded_Yplgrs_dv_L1 Ded_Yplgrs_dv_L2 Ded_Ypncp_L2 ///
	i.Deh_c4_Low i.Deh_c4_Medium i.Deh_c4_High ///
	li.Les_c4_Student li.Les_c4_NotEmployed li.Les_c4_Retired ///
	li.Dhhtp_c4_CoupleChildren li.Dhhtp_c4_SingleNoChildren ///
	li.Dhhtp_c4_SingleChildren $regions Year_transformed Y2020 Y2021 if ///
	 ${i1a_if_condition} [pweight = dwt], ///
	 vce(cluster idperson) base


* Save raw results
matrix results = r(table)
matrix results = results[1..6,1...]'

putexcel set "$dir_raw_results/income/income", ///
	sheet("Process Capital selection") replace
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
* evidently writes its own Selection.txt more than once per call (draft
* pass, then final pass) - the second write hits a file outreg2 itself
* just created moments earlier in the SAME call. Fix: let outreg2 write to
* a LOCAL (non-FUSE) /tmp path instead, then copy only the finished .doc
* across to the real destination afterward - a single write to that path.
local tmp_i1a "/tmp/simpathsfi_outreg2_I1a"
capture confirm file "`tmp_i1a'.doc"
if _rc == 0 shell rm "`tmp_i1a'.doc"
capture confirm file "`tmp_i1a'.txt"
if _rc == 0 shell rm "`tmp_i1a'.txt"
* FI adaptation (2026-08-04, tiinasav): fixed "invalid syntax" r(198) for
* real this time - two PREVIOUS attempts at this exact line both failed on
* a real run (confirmed directly: the user re-ran after each and hit the
* identical error), because both misdiagnosed the cause as a line-
* continuation/formatting issue. The actual bug: "stats(coef se pval)"
* was placed BEFORE "using", as if it were part of the pre-comma
* varlist/namelist - outreg2.ado's own top-level syntax statement is
* "syntax [anything] [using] ... [, options]", where [anything] silently
* swallows whatever precedes "using" without validating it as a real
* varlist. "stats()" is documented and implemented as a POST-COMMA
* option only (outreg2's own worker program _outreg2 declares "STats
* (string asis)" in its options list) - placed before "using" instead, it
* gets passed through as an uninterpretable pseudo-varlist, which is what
* actually threw r(198). Confirmed against outreg2's own published syntax
* and its .ado source (see CHANGES_TO_CODE.md's entry for this fix for
* sources) - not just inferred from this codebase's own prior (also
* wrong) comments. Fixed by moving stats(coef se pval) to after the
* comma, alongside replace - same fix applied to every outreg2 call in
* this codebase (E1a/E1b/E2a/P1/U1/U2/F1/HO1/H1/H2/R1a/R1b/W1fa/I1b),
* including 08_reg_wages_FI.do's own call, which this file's earlier
* (wrong) comment had cited as the "already correct" reference pattern -
* it had the identical stats()-placement bug and was never actually
* verified working either.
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
outreg2 using "`tmp_i1a'.doc", replace stats(coef se pval) ///
title("Process I1a: Probability Receiving Capital Income") ///
	ctitle(Receives capital income) label side dec(2) noparen ///
	`addstat_clause' ///
	addnote(`"Note: Regression if condition = (${i1a_if_condition})"')

capture confirm file "$dir_raw_results/income/Selection.doc"
if _rc == 0 shell rm "$dir_raw_results/income/Selection.doc"
shell cp "`tmp_i1a'.doc" "$dir_raw_results/income/Selection.doc"


* Save sample inclusion indicator and predicted probabilities
gen in_sample = e(sample)
predict p

* Save sample for estiamte validation
capture quietly save "$dir_reg_data/I1_selection_sample", replace
if _rc != 0 {
	shell rm "$dir_reg_data/I1_selection_sample.dta"
	quietly save "$dir_reg_data/I1_selection_sample", replace
}

* Store model summary statistics
scalar r2_p = e(r2_p)
scalar N_sample = e(N)
scalar chi2 = e(chi2)
scalar ll = e(ll)

* FI adaptation (2026-08-02, tiinasav): record I1a's spec/fit summary - see
* the frame setup note near the top of this file. Scalars are captured into
* locals BEFORE switching into the diagreg frame - inside "frame diagreg {"
* a bare scalar name would be ambiguous with that frame's own same-named
* variable (Stata resolves to the variable, not the scalar), so referencing
* the scalars directly there would silently write missing values.
local diagreg_n      = N_sample
local diagreg_fitval = r2_p
local diagreg_chi2   = chi2
local diagreg_ll     = ll
local diagreg_ifcond "${i1a_if_condition}"
local diagreg_spec   `"`e(cmdline)'"'
frame diagreg {
    local r = _N + 1
    set obs `r'
    replace process = "I1a" in `r'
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
* worked diagnosis. The Ded_Dgn diagnostic tabs added above (I1a/I1b) are
* the fastest way to confirm/rule this out before the eigenvalue ratio
* itself forces an exit(506).
matrix symeigen X lambda = V_trimmed

scalar max_eig = lambda[1,1]

scalar min_ratio = lambda[1, colsof(lambda)] / max_eig

* FI adaptation (2026-08-06, tiinasav): persist I1a's stability scalars and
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
capture frame diagreg: quietly save "$dir_reg_data/diag_09_regression_summary_FI.dta", replace
if _rc != 0 {
    shell rm "$dir_reg_data/diag_09_regression_summary_FI.dta"
    frame diagreg: quietly save "$dir_reg_data/diag_09_regression_summary_FI.dta", replace
}

* FI adaptation (2026-08-06, tiinasav): both checks below gated by
* income_debug_mode, at the user's request - mirrors health_debug_mode's
* own existing WARN-vs-hard-stop pattern in 05_reg_health_FI.do. 1 (debug,
* current default) downgrades a failing check to a warning and lets I1a
* continue; 0 (production) keeps the original hard stop.
* Outcome of max eigenvalue test
if max_eig < 1.0e-12 {
    if ${income_debug_mode} == 1 {
        display as error "WARNING: Maximum eigenvalue is too small (`max_eig') - income_debug_mode, not halting."
        display as error "The Variance-Covariance matrix is likely singular."
        frame diagreg {
            replace check_status = "WARN: near-singular (max eigenvalue < 1e-12) - debug mode, not halted" in `=_N'
        }
        capture frame diagreg: quietly save "$dir_reg_data/diag_09_regression_summary_FI.dta", replace
        if _rc != 0 {
            shell rm "$dir_reg_data/diag_09_regression_summary_FI.dta"
            frame diagreg: quietly save "$dir_reg_data/diag_09_regression_summary_FI.dta", replace
        }
    }
    else {
        display as error "CRITICAL ERROR: Maximum eigenvalue is too small (`max_eig')."
        display as error "The Variance-Covariance matrix is likely singular."
        frame diagreg {
            replace check_status = "FAIL: near-singular (max eigenvalue < 1e-12)" in `=_N'
        }
        capture frame diagreg: quietly save "$dir_reg_data/diag_09_regression_summary_FI.dta", replace
        if _rc != 0 {
            shell rm "$dir_reg_data/diag_09_regression_summary_FI.dta"
            frame diagreg: quietly save "$dir_reg_data/diag_09_regression_summary_FI.dta", replace
        }
        exit 999
    }
}

display "Stability Check Passed: Max Eigenvalue is " max_eig

* Outcome of eigenvalue ratio test
if min_ratio < 1.0e-12 {
    if ${income_debug_mode} == 1 {
        display as error "WARNING: Matrix is ill-conditioned (income_debug_mode - not halting). Min/Max ratio: " min_ratio
        frame diagreg {
            replace check_status = "WARN: ill-conditioned (min/max ratio < 1e-12) - debug mode, not halted" in `=_N'
        }
        capture frame diagreg: quietly save "$dir_reg_data/diag_09_regression_summary_FI.dta", replace
        if _rc != 0 {
            shell rm "$dir_reg_data/diag_09_regression_summary_FI.dta"
            frame diagreg: quietly save "$dir_reg_data/diag_09_regression_summary_FI.dta", replace
        }
    }
    else {
        display as error "Matrix is ill-conditioned. Min/Max ratio: " min_ratio
        frame diagreg {
            replace check_status = "FAIL: ill-conditioned (min/max ratio < 1e-12)" in `=_N'
        }
        capture frame diagreg: quietly save "$dir_reg_data/diag_09_regression_summary_FI.dta", replace
        if _rc != 0 {
            shell rm "$dir_reg_data/diag_09_regression_summary_FI.dta"
            frame diagreg: quietly save "$dir_reg_data/diag_09_regression_summary_FI.dta", replace
        }
        exit 506
    }
}

display "Stability Check Passed. Min/Max ratio: " min_ratio

* Export into Excel
putexcel set "$dir_reg_out/reg_income", sheet("I1a") modify
putexcel B2 = matrix(b_trimmed)
putexcel C2 = matrix(V_trimmed)


* Labels
putexcel set "$dir_reg_out/reg_income", sheet("I1a") modify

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
		labels_no_bl = regexm(labels_no_bl, "^L2\.") :* (regexr(labels_no_bl, "^L2\.", "") :+ "_L2") :+ (!regexm(labels_no_bl, "^L2\.") :* labels_no_bl)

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
    import delimited "$dir_reg_out/temp_labels.txt", clear varnames(1) ///
		encoding(utf8)

	gen n = _n

    * Export labels to Excel
	putexcel set "$dir_reg_out/reg_income", sheet("I1a") ///
		modify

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
putexcel set "$dir_reg_out/reg_income", sheet("Gof") modify

putexcel A5 = ///
	"I1a - Receiving capital income ", ///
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
* drawn by 09B from the saved sample file (pred_hist_FI.do), so a report run
* on its own shows a current figure.

* Clean up
drop in_sample p
scalar drop _all
matrix drop _all
frame drop temp_frame


/********************** I1b: AMOUNT OF CAPITAL INCOME *************************/

xtset idperson swv

* FI adaptation (2026-09-09, tiinasav): generalizing the diagnostic above
* (I1a) and in 05_reg_health_FI.do's own H1 model - I1b is OLS, so the
* concrete failure mode is not category-outcome quasi-separation the way
* it is for a logit/gologit2 model, but Ded_Dgn (in education AND male)
* can still end up with no genuine variation within this specific
* estimation sample, which is exact collinearity with the constant and
* drives the same kind of near/exact singular VCV this script's own
* eigenvalue stability check screens for below.
capture noisily tab Ded_Dgn if ${i1b_if_condition}, missing

reg ln_ypncp i.Dgn c.Dag c.Dag c.Dag_sq l.Dhe_Fair l.Dhe_Good l.Dhe_VeryGood ///
	l.Dhe_Excellent lc.Ln_Ypncp lc.Yplgrs_dv l2c.Yplgrs_dv l2c.Ln_Ypncp ///
	Ded_Dgn /*Ded_Dag Ded_Dag_sq*//*Ded_Dhe_Fair_L1 Ded_Dhe_Good_L1 ///
	Ded_Dhe_VeryGood_L1 Ded_Dhe_Excellent_L1 */ Ded_Ln_Ypncp_L1 ///
	Ded_Yplgrs_dv_L1 Ded_Yplgrs_dv_L2 Ded_Ln_Ypncp_L2 i.Deh_c4_Low ///
	i.Deh_c4_Medium i.Deh_c4_High li.Les_c4_Student li.Les_c4_NotEmployed ///
	li.Les_c4_Retired li.Dhhtp_c4_CoupleChildren ///
	li.Dhhtp_c4_SingleNoChildren li.Dhhtp_c4_SingleChildren $regions ///
	Year_transformed Y2020 Y2021 if ${i1b_if_condition} [pw=dwt], ///
	vce(cluster idperson)

* Save raw results
matrix results = r(table)
matrix results = results[1..6,1...]'

putexcel set "$dir_raw_results/income/income", ///
	sheet("Process I1b") modify
putexcel A3 = matrix(results), names nformat(number_d2)
putexcel J4 = matrix(e(V))

* FI adaptation (2026-08-02, tiinasav): see Selection's own note above on
* why outreg2 writes to a local /tmp path first, then gets copied to the
* real destination.
local tmp_i1b "/tmp/simpathsfi_outreg2_I1b"
capture confirm file "`tmp_i1b'.doc"
if _rc == 0 shell rm "`tmp_i1b'.doc"
capture confirm file "`tmp_i1b'.txt"
if _rc == 0 shell rm "`tmp_i1b'.txt"
* FI adaptation (2026-08-04, tiinasav): same "using" line-break fix as I1a's
* own call above.
* FI adaptation (2026-08-05, tiinasav): same real outreg2/addstat() fix as
* I1a's own call above (see that comment for the full root-cause
* explanation) - guard against a missing e()-return, this time for I1b's
* own single stat, e(r2) (I1b is a plain OLS "reg", not logit, so it has
* no e(chi2)/e(r2_p)/e(ll) to guard - just e(r2)).
local addstat_clause ""
if !missing(e(r2)) local addstat_clause `"addstat("R2", e(r2))"'
outreg2 using "`tmp_i1b'.doc", replace stats(coef se pval) ///
title("Process I1b: Capital Income Amount") ///
	ctitle(Capital amount) label side dec(2) noparen ///
	`addstat_clause' ///
	addnote(`"Note: Regression if condition = (${i1b_if_condition})"')

capture confirm file "$dir_raw_results/income/Amount.doc"
if _rc == 0 shell rm "$dir_raw_results/income/Amount.doc"
shell cp "`tmp_i1b'.doc" "$dir_raw_results/income/Amount.doc"


* Save sample inclusion indicator and predicted probabilities
gen in_sample = e(sample)
predict p
gen sigma = e(rmse)

* Save sample for estimate validation
capture quietly save "$dir_reg_data/I1_level_sample", replace
if _rc != 0 {
	shell rm "$dir_reg_data/I1_level_sample.dta"
	quietly save "$dir_reg_data/I1_level_sample", replace
}

* Store model summary statistics
scalar r2 = e(r2)
scalar N_sample = e(N)
scalar chi2 = e(chi2)
scalar ll = e(ll)

* FI adaptation (2026-08-02, tiinasav): record I1b's spec/fit summary - see
* the frame setup note near the top of this file. I1b is an OLS (reg) model
* for a continuous outcome, not a selection/logit model like I1a: its own
* Gof export further below (sheet "Gof", rows 11-14) reports only R-squared
* and N, never Chi^2/Log-likelihood, and `reg` does not populate e(chi2)/
* e(ll) the same way `logit` does (the scalars above evaluate to missing
* for this model) - so chi2/loglik are left out of this model's row here,
* matching how 01_reg_education_FI.do's own E2a block (gologit2, which also
* doesn't populate e(chi2)/e(ll) the same way) omits them too.
local diagreg_n      = N_sample
local diagreg_fitval = r2
local diagreg_ifcond "${i1b_if_condition}"
local diagreg_spec   `"`e(cmdline)'"'
frame diagreg {
    local r = _N + 1
    set obs `r'
    replace process = "I1b" in `r'
    replace n = `diagreg_n' in `r'
    replace fit_stat_name = "R2" in `r'
    replace fit_stat_value = `diagreg_fitval' in `r'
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
* worked diagnosis. The Ded_Dgn diagnostic tabs added above (I1a/I1b) are
* the fastest way to confirm/rule this out before the eigenvalue ratio
* itself forces an exit(506).
matrix symeigen X lambda = V_trimmed

scalar max_eig = lambda[1,1]

scalar min_ratio = lambda[1, colsof(lambda)] / max_eig

* FI adaptation (2026-08-06, tiinasav): persist I1b's stability scalars and
* a "PASS" check_status IMMEDIATELY, before either exit-triggering check
* below runs - see I1a's own identical note above for the full rationale.
* I1b (reg, OLS) already computes its own eigenvalue/VCV stability check
* above just like I1a, so this is genuine, not invented for a plain OLS
* model.
local diagreg_maxeig    = max_eig
local diagreg_minratio  = min_ratio
frame diagreg {
    replace stability_max_eig   = `diagreg_maxeig'   in `=_N'
    replace stability_min_ratio = `diagreg_minratio' in `=_N'
    replace check_status        = "PASS"             in `=_N'
}
capture frame diagreg: quietly save "$dir_reg_data/diag_09_regression_summary_FI.dta", replace
if _rc != 0 {
    shell rm "$dir_reg_data/diag_09_regression_summary_FI.dta"
    frame diagreg: quietly save "$dir_reg_data/diag_09_regression_summary_FI.dta", replace
}

* FI adaptation (2026-08-06, tiinasav): both checks below gated by
* income_debug_mode - see I1a's own identical note above.
* Outcome of max eigenvalue test
if max_eig < 1.0e-12 {
    if ${income_debug_mode} == 1 {
        display as error "WARNING: Maximum eigenvalue is too small (`max_eig') - income_debug_mode, not halting."
        display as error "The Variance-Covariance matrix is likely singular."
        frame diagreg {
            replace check_status = "WARN: near-singular (max eigenvalue < 1e-12) - debug mode, not halted" in `=_N'
        }
        capture frame diagreg: quietly save "$dir_reg_data/diag_09_regression_summary_FI.dta", replace
        if _rc != 0 {
            shell rm "$dir_reg_data/diag_09_regression_summary_FI.dta"
            frame diagreg: quietly save "$dir_reg_data/diag_09_regression_summary_FI.dta", replace
        }
    }
    else {
        display as error "CRITICAL ERROR: Maximum eigenvalue is too small (`max_eig')."
        display as error "The Variance-Covariance matrix is likely singular."
        frame diagreg {
            replace check_status = "FAIL: near-singular (max eigenvalue < 1e-12)" in `=_N'
        }
        capture frame diagreg: quietly save "$dir_reg_data/diag_09_regression_summary_FI.dta", replace
        if _rc != 0 {
            shell rm "$dir_reg_data/diag_09_regression_summary_FI.dta"
            frame diagreg: quietly save "$dir_reg_data/diag_09_regression_summary_FI.dta", replace
        }
        exit 999
    }
}

display "Stability Check Passed: Max Eigenvalue is " max_eig

* Outcome of eigenvalue ratio test
if min_ratio < 1.0e-12 {
    if ${income_debug_mode} == 1 {
        display as error "WARNING: Matrix is ill-conditioned (income_debug_mode - not halting). Min/Max ratio: " min_ratio
        frame diagreg {
            replace check_status = "WARN: ill-conditioned (min/max ratio < 1e-12) - debug mode, not halted" in `=_N'
        }
        capture frame diagreg: quietly save "$dir_reg_data/diag_09_regression_summary_FI.dta", replace
        if _rc != 0 {
            shell rm "$dir_reg_data/diag_09_regression_summary_FI.dta"
            frame diagreg: quietly save "$dir_reg_data/diag_09_regression_summary_FI.dta", replace
        }
    }
    else {
        display as error "Matrix is ill-conditioned. Min/Max ratio: " min_ratio
        frame diagreg {
            replace check_status = "FAIL: ill-conditioned (min/max ratio < 1e-12)" in `=_N'
        }
        capture frame diagreg: quietly save "$dir_reg_data/diag_09_regression_summary_FI.dta", replace
        if _rc != 0 {
            shell rm "$dir_reg_data/diag_09_regression_summary_FI.dta"
            frame diagreg: quietly save "$dir_reg_data/diag_09_regression_summary_FI.dta", replace
        }
        exit 506
    }
}

display "Stability Check Passed. Min/Max ratio: " min_ratio

* Export into Excel
putexcel set "$dir_reg_out/reg_income", sheet("I1b") modify
putexcel B2 = matrix(b_trimmed)
putexcel C2 = matrix(V_trimmed)


* Labels
putexcel set "$dir_reg_out/reg_income", sheet("I1b") modify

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
		labels_no_bl = regexm(labels_no_bl, "^L2\.") :* (regexr(labels_no_bl, "^L2\.", "") :+ "_L2") :+ (!regexm(labels_no_bl, "^L2\.") :* labels_no_bl)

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
    import delimited "$dir_reg_out/temp_labels.txt", clear varnames(1) ///
		encoding(utf8)

	gen n = _n

    * Export labels to Excel
	putexcel set "$dir_reg_out/reg_income", sheet("I1b") modify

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

* Calculate RMSE
cap drop residuals squared_residuals
predict  residuals , residuals
gen squared_residuals = residuals^2

preserve
keep if receives_ypncp == 1
sum squared_residuals [w = dwt]
di "RMSE for Amount of capital income" sqrt(r(mean))
tempname rmse_i3
scalar `rmse_i3' = sqrt(r(mean))

* FI adaptation (2026-11-27, tiinasav): write I3 on the row that already
* holds it, or else on the first empty row after the header, instead of PL's
* fixed A7. 08 writes W1fa-W1mb on rows 2-5, so A7 left row 6 empty, and
* Java's ExcelAssistant does not accept empty rows inside the data. Stops
* if 08 has not created the file, or if the file has an empty row before
* I3 or more than one I3 row (an old file: re-run 08 and then 09).
capture confirm file "$dir_reg_out/reg_RMSE.xlsx"
if _rc != 0 {
    di as error "reg_RMSE.xlsx not found in $dir_reg_out - run 08_reg_wages_FI.do first."
    exit 601
}
tempname rmse_frame
frame create `rmse_frame'
frame `rmse_frame' {
    import excel using "$dir_reg_out/reg_RMSE.xlsx", sheet("RMSE") allstring clear
    gen long xl_row = _n
    quietly count if A == "I3"
    if r(N) > 1 {
        di as error "reg_RMSE.xlsx has more than one I3 row - re-run 08 and then 09."
        exit 198
    }
    quietly summarize xl_row if A == "I3"
    if r(N) == 1 {
        local rmse_row = r(min)
    }
    else {
        quietly summarize xl_row if xl_row > 1 & missing(A)
        if r(N) > 0 {
            local rmse_row = r(min)
        }
        else {
            local rmse_row = _N + 1
        }
    }
    quietly count if xl_row > 1 & xl_row < `rmse_row' & missing(A)
    if r(N) > 0 {
        di as error "reg_RMSE.xlsx has an empty row before row `rmse_row' - re-run 08 and then 09."
        exit 198
    }
}
frame drop `rmse_frame'

* FI adaptation (2026-08-06, tiinasav): sheet("RMSE") instead of
* sheet("${country}") - see 08_reg_wages_FI.do's own note on its first
* reg_RMSE.xlsx write for the full rationale (Parameters.java hardcodes
* the sheet name "RMSE", not the country code).
putexcel set "$dir_reg_out/reg_RMSE.xlsx", sheet("RMSE") modify
putexcel A`rmse_row' = ("I3") B`rmse_row' = (`rmse_i3')
restore

* Export model fit statistics
putexcel set "$dir_reg_out/reg_income", sheet("Gof") modify

putexcel A11 = ///
	"I1b - Capital income amount", ///
	bold

putexcel A13 = "R-squared"
putexcel B13 = r2
putexcel A14 = "N"
putexcel B14 = N_sample

* FI adaptation (2026-12-10, tiinasav): the histogram of the predicted values is
* drawn by 09B from the saved sample file (pred_hist_FI.do), so a report run
* on its own shows a current figure.

* Clean up
drop in_sample p
scalar drop _all
matrix drop _all
frame drop temp_frame

* FI adaptation (2026-08-02, tiinasav): save the accumulated I1a/I1b spec/fit
* summary for 11B_regression_summary_FI.do to read - ordinary
* capture+shell rm+retry save (see CLAUDE.md), not postfile/postclose.
* Placed here, immediately after I1b's own cleanup: this is the end of the
* actual I1a/I1b estimation work - what follows (the "Private pension
* income" section below) is a separate, standalone diagnostic (histogram +
* category recode + tab of ypnoab_lvl), not part of either model's own
* spec/fit summary.
capture frame diagreg: quietly save "$dir_reg_data/diag_09_regression_summary_FI.dta", replace
if _rc != 0 {
    shell rm "$dir_reg_data/diag_09_regression_summary_FI.dta"
    frame diagreg: quietly save "$dir_reg_data/diag_09_regression_summary_FI.dta", replace
}

* FI adaptation (2026-08-07, tiinasav): "Private pension income"
* diagnostic - histogram + a rough categorical band recode of ypnoab_lvl,
* tabulated for the 20+ population. Until entry 195, this whole snippet
* was inside an unterminated block comment inherited from the PL original
* (see CHANGES_TO_CODE.md entries 194-195) and never executed at all; now
* that it runs, the user asked for it to be added to the reporting
* pipeline too, not just left as console/log-only output like it would
* have been in the PL original. Histogram export follows the same
* capture-quietly/graph-export pattern as I1a/I1b's own predicted-value
* histograms above (graph commands can fail in a headless/batch Stata
* session without a display - must never block the rest of the script).
capture quietly histogram ypnoab_lvl if ypnoab_lvl < 50, ///
    title("Private pension income (ypnoab), levels under 50") ///
    xtitle("ypnoab_lvl") name(pension_income_hist, replace)
capture graph export "$dir_reg_out/graphs/i_pension_income_hist_${country}.png", ///
    replace width(900)

gen ypnoab_cat = 0 if ypnoab_lvl == 0
replace ypnoab_cat = 1 if ypnoab_lvl > 0 & ypnoab_lvl <= 1
replace ypnoab_cat = 2 if ypnoab_lvl > 1 & ypnoab_lvl <= 2
replace ypnoab_cat = 3 if ypnoab_lvl > 2 & ypnoab_lvl <= 3
replace ypnoab_cat = 4 if ypnoab_lvl > 3 & ypnoab_lvl <= 4
replace ypnoab_cat = 5 if ypnoab_lvl > 4 & ypnoab_lvl <= 5
replace ypnoab_cat = 6 if ypnoab_lvl > 5 & ypnoab_lvl != .   // FI adaptation (2026-12-21, tiinasav): PL has "> 4", which overwrote band 5 with 6, so band 5 was always empty

* FI adaptation (2026-08-07, tiinasav): capture the tab's own frequency
* counts (matcell/matrow, standard oneway-tabulate options) into a small
* diag file, at the user's request, so 09B_reg_income_summary_FI.do can
* render this as a table instead of console/log-only output. Own file
* (diag_pension_income_FI.dta) - unrelated to and does not collide with
* diag_09_regression_summary_FI.dta above.
quietly tab ypnoab_cat if dag > 20, matcell(pension_freq) matrow(pension_catvals)
local pension_nrows = rowsof(pension_freq)
tempname pensionf
frame create `pensionf'
frame `pensionf' {
    quietly set obs 0
    gen double category = .
    gen long freq = .
}
forvalues i = 1/`pension_nrows' {
    local pension_cat = pension_catvals[`i',1]
    local pension_n   = pension_freq[`i',1]
    frame `pensionf' {
        local pension_N = _N + 1
        quietly set obs `pension_N'
        replace category = `pension_cat' in `pension_N'
        replace freq = `pension_n' in `pension_N'
    }
}
capture frame `pensionf': quietly save "$dir_reg_data/diag_pension_income_FI.dta", replace
if _rc != 0 {
    shell rm "$dir_reg_data/diag_pension_income_FI.dta"
    frame `pensionf': quietly save "$dir_reg_data/diag_pension_income_FI.dta", replace
}
frame drop `pensionf'

* FI adaptation (2026-08-03, tiinasav): this file never had a closing
* "cap log close" - unlike 01_reg_education_FI.do, the log opened near the
* top of this file (line ~60) was left open past I1a/I1b's own work.
* FI adaptation (2026-08-07, tiinasav): moved to the true end of this
* file's live code (after the pension income diagnostic above), at the
* user's request, so the log captures that diagnostic's own console
* output too, and so 09B_reg_income_summary_FI.do (called right after,
* also moved to the true end) can pick up the PNG/diag file the
* diagnostic just wrote - previously the summary script ran BEFORE this
* diagnostic even existed as live code, so it could never have shown it.
cap log close

* FI adaptation (2026-08-03, tiinasav): auto-generate this script's own
* summary report at the end of every run, same invocation pattern as
* 01_reg_education_FI.do calling 01B_reg_education_summary_FI.do at its own
* end. 09B is also standalone-runnable on its own (see its own
* CONFIGURATION section).
* FI adaptation (2026-09-25, tiinasav): run time of this script so far, shown
* in 09B_reg_income_summary_FI.do's report.
global rt_secs_re09 ""
if "${rt_start_re09}" != "" global rt_secs_re09 = round((clock("`c(current_date)' `c(current_time)'", "DMYhms") - ${rt_start_re09}) / 1000)
// FI adaptation (2026-12-10, tiinasav): the year-by-year fit diagnostic
// for I1a I1b is run by 09B itself (diag_year_fit_FI.do), so a
// summary run on its own shows a current result.
do "$dir_scripts/09B_reg_income_summary_FI.do"
