/*******************************************************************************
* PROJECT:  		SimPaths EU
* SECTION:			Leaving the Parental Home
* OBJECT: 			Probit Model
* AUTHORS:			Daria Popova, Justin van de Ven, Ashley Burdett
*					Aleksandra Kolndrekaj, Tiina Sävilammi
* LAST UPDATE:		December 2026 TS
* COUNTRY: 			Finland
********************************************************************************
* NOTES:
*				https://notesfrompoland.com/2024/07/03/one-third-of-poles-aged-25-34-live-with-parents/?utm_source=chatgpt.com
*
* FI adaptation (2026-08-01, tiinasav): ported from
* input_processing/regression_estimates/PL/02_reg_leave_parental_home_PL.do.
* Two functional changes were made:
*   (1) $dir_input_data now resolves to data_construction/FI's own
*       $dir_reg_data, since that pipeline's own
*       05_drop_hholds_slice_and_refactoring_FI.do already produces this
*       exact "${country}_pooled_ipop.dta" file (see
*       00_master_regression_estimates_FI.do's RESOLVED note).
*   (2) Replaced PL's manual "tab drgn1, gen(PL)" + rename chain (which
*       assumed PL's own region category count/order) with a plain
*       "i.drgn1" factor-variable reference, since FI's own drgn1 (see
*       data_construction/FI/02_create_variables_FI.do's REGION section) has
*       its own categories - the same fix already applied to drgn1 elsewhere
*       in this pipeline, see data_construction/FI/04_reweight_FI.do's own
*       inline FI-adaptation comment about "ib10.drgn1" -> "i.drgn1".
*   (3) FI adaptation (2026-09-04, tiinasav): drgn1 restored to 4 NUTS2012
*       groups, numbered to match EUROMOD's own donor-file region variable -
*       was 3 (FI1B+FI1C merged) at the time note (2) above was first
*       written.
* All other regression specification details (spline knots, controls,
* functional forms, year-dummy ranges) are unchanged from the PL original -
* this is a structural port, not a re-estimation, since no real Finnish
* EU-SILC data or Stata access exists in this environment to justify
* changing the specification. FI's own $first_sim_year=2011/$last_sim_year=
* 2023 match the PL original's year range, so the year dummies below need
* no changes either.
*******************************************************************************/

clear all
* FI adaptation (2026-09-25, tiinasav): start time of this script, for the run time
* shown in 02B_reg_leave_parental_home_summary_FI.do's report (computed right before that call).
global rt_start_re02 = clock("`c(current_date)' `c(current_time)'", "DMYhms")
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
capture log using "$dir_reg_log/reg_leaveParentalHome.log", replace
if _rc != 0 {
    shell rm "$dir_reg_log/reg_leaveParentalHome.log"
    log using "$dir_reg_log/reg_leaveParentalHome.log", replace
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
}


/********************************* SET EXCEL FILE *****************************/

* Info sheet
putexcel set "$dir_reg_out/reg_leave_parental_home", sheet("Info") ///
	replace
putexcel A1 = "Description:", bold
putexcel B1 = "Model parameters governing leaving parental home process"

putexcel A2 = "Authors:", bold
putexcel B2 = "Ashley Burdett, Aleksandra Kolndrekaj"
putexcel A3 = "Last edit:", bold
putexcel B3 = "12 Jan 2016 AB"

putexcel A5 = "Process:", bold
putexcel B5 = "Description:", bold
putexcel A6 = "P1"
putexcel B6 = "Probit regression estimates for leaving the parental home, transitioning out of adult child status"

putexcel A11 = "Notes:", bold
putexcel B11 = "DV is synchronised with the adult child definition"

putexcel set "$dir_reg_out/reg_leave_parental_home", sheet("Gof") modify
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
recode dlftphm ded dgn dag drgn1 stm deh_c3 deh_c4 les_c4 les_c3 ydses_c5 ///
	(-9=.)

* Set data
xtset idperson swv
sort idperson swv

* Remove children
drop if dag < 15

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


* Labeling and formating variables
label def jbg 1 "Employed" 2 "Student" 3 "Not employed" 4 "Retired"
label def edd 1 "Degree"	2 "High school" ///
				3 "Other/No Qualification"
label def hht 1 "Couples with No Children" 2 "Couples with Children" ///
				3 "Single with No Children" 4 "Single with Children"
label def gdr 1  "Male" 0 "Female"
label def yn	1 "Yes" 0 "No"

label val dgn gdr
label val drgn1 rgna
label val dhhtp_c4 hht
label val les_c4 jbg
label val deh_c3 edd
label val ded yn

label var dgn "Gender"
label var dag "Age"
label var dagsq "Age Squared"
label var drgn1 "Region"
label var dhhtp_c4 "Household Type: 4 Category"
label var stm "Year"
label var les_c4 "Employment Status: 4 Category"
label var dhe "Self-rated Health"
label var deh_c3 "Educational Attainment: 3 Category"
label var deh_c4 "Educational Attainment: 4 Category"
label var ydses_c5 "Annual Household Income Quintile"
label var dlltsd "Long-term Sick or Disabled"

* Alter names and create dummies for automatic labelling
gen Dgn = dgn

gen Dag = dag

gen  Dag_sq = dagsq

* FI adaptation (2026-08-01, tiinasav): PL's original manually recoded region
* dummies via "tab drgn1, gen(PL)" + a chain of renames that assumed PL's own
* region category count/order (4 categories PL4/PL5/PL6/PL10). FI's own
* drgn1 (see data_construction/FI/02_create_variables_FI.do's REGION
* section) has its own categories, so that scheme does not carry over. This
* uses the raw factor variable instead, letting Stata pick its own valid
* base category - the same fix already applied to drgn1 in
* data_construction/FI/04_reweight_FI.do (see its own "ib10.drgn1" ->
* "i.drgn1" inline comment).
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

tab ydses_c5, gen(Ydses_c5_Q)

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


/********************************** ESTIMATION ********************************/

/**************** P1: PROBABILITY OF LEAVING THE PARENTAL HOME ****************/

xtset idperson swv
fre dlftphm if (ded == 0 & dag >= 18)

* Estimation
// FI adaptation (2026-10-01, tiinasav): added Y2020 and Y2021 (COVID years; 2021 is also
// the EU-SILC register-based activity status break) at the user's request -
// SimPathsEU's original convention (still in EL/HU/IT and in PL before its
// 2026-01 re-estimation, which dropped them without a documented reason).
// Java already knows Y2020/Y2021 (Person.DoublesVariables). See TODO.md.
// FI adaptation (2026-10-01, tiinasav): removed Y2016 and Y2018 at the user's
// request - added by PL's 2026-01 re-estimation with no documented reason
// (presumably PL-specific outlier years). Check with diag_year_fit_FI.do.
probit dlftphm i.Dgn Dag Dag_sq li.Deh_c4_Medium li.Deh_c4_Low ///
	li.Les_c3_Student li.Les_c3_NotEmployed li.Ydses_c5_Q2 li.Ydses_c5_Q3 ///
	li.Ydses_c5_Q4 li.Ydses_c5_Q5 $regions Year_transformed ///
	Year_transformed_sq i.Y2020 i.Y2021 if ${p1_if_condition} [pw=dwt], ///
	vce(robust)


* Save raw results
matrix results = r(table)
matrix results = results[1..6,1...]'

putexcel set "$dir_raw_results/leave_parental_home/leave_parental_home", ///
	sheet("Process P1") replace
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
* evidently writes its own P1.txt more than once per call (draft pass,
* then final pass) - the second write hits a file outreg2 itself just
* created moments earlier in the SAME call. Fix: let outreg2 write to a
* LOCAL (non-FUSE) /tmp path instead, then copy only the finished .doc
* across to the real destination afterward - a single write to that path.
local tmp_p1 "/tmp/simpathsfi_outreg2_P1"
capture confirm file "`tmp_p1'.doc"
if _rc == 0 shell rm "`tmp_p1'.doc"
capture confirm file "`tmp_p1'.txt"
if _rc == 0 shell rm "`tmp_p1'.txt"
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
outreg2 using "`tmp_p1'.doc", replace stats(coef se pval) ///
title("Process P1: Probability Leave the Parental Home") ///
	ctitle(Leave home) label side dec(2) noparen ///
	`addstat_clause' ///
	addnote(`"Note: Regression if condition = (${p1_if_condition})"')

capture confirm file "$dir_raw_results/leave_parental_home/P1.doc"
if _rc == 0 shell rm "$dir_raw_results/leave_parental_home/P1.doc"
shell cp "`tmp_p1'.doc" "$dir_raw_results/leave_parental_home/P1.doc"

* Save sample inclusion indicator and predicted probabilities
gen in_sample = e(sample)
predict p

* Save sample for estiamte validation
capture quietly save "$dir_reg_data/P1_sample", replace
if _rc != 0 {
    shell rm "$dir_reg_data/P1_sample.dta"
    quietly save "$dir_reg_data/P1_sample", replace
}

* Store model summary statistics
scalar r2_p = e(r2_p)
scalar N_sample = e(N)
scalar chi2 = e(chi2)
scalar ll = e(ll)

* FI adaptation (2026-08-02, tiinasav): record P1's spec/fit summary - see
* the frame setup note near the top of this file. Scalars are captured into
* locals BEFORE switching into the diagreg frame - inside "frame diagreg {"
* a bare scalar name would be ambiguous with that frame's own same-named
* variable (Stata resolves to the variable, not the scalar), so referencing
* the scalars directly there would silently write missing values.
local diagreg_n      = N_sample
local diagreg_fitval = r2_p
local diagreg_chi2   = chi2
local diagreg_ll     = ll
local diagreg_ifcond "${p1_if_condition}"
local diagreg_spec   `"`e(cmdline)'"'
frame diagreg {
    local r = _N + 1
    set obs `r'
    replace process = "P1" in `r'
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

* Export into Excel
putexcel set "$dir_reg_out/reg_leave_parental_home", sheet("P1") modify
putexcel B2 = matrix(b_trimmed)
putexcel C2 = matrix(V_trimmed)


* Labels
putexcel set "$dir_reg_out/reg_leave_parental_home", sheet("P1") modify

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
	putexcel set "$dir_reg_out/reg_leave_parental_home", ///
		sheet("P1") modify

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
putexcel set "$dir_reg_out/reg_leave_parental_home", sheet("Gof") modify

putexcel A3 = "P1 - Leaving the parental home ", bold

putexcel A5 = "Pseudo R-squared"
putexcel B5 = r2_p
putexcel A6 = "N"
putexcel B6 = N_sample
putexcel E5 = "Chi^2"
putexcel F5 = chi2
putexcel E6 = "Log likelihood"
putexcel F6 = ll

* FI adaptation (2026-12-10, tiinasav): the histogram of the predicted values is
* drawn by 02B from the saved sample file (pred_hist_FI.do), so a report run
* on its own shows a current figure.

* Clean up
drop in_sample p
scalar drop _all
matrix drop _all
frame drop temp_frame

* FI adaptation (2026-08-02, tiinasav): save the accumulated spec/fit
* summary for 11B_regression_summary_FI.do to read - ordinary
* capture+shell rm+retry save (see CLAUDE.md), not postfile/postclose.
capture frame diagreg: quietly save "$dir_reg_data/diag_02_regression_summary_FI.dta", replace
if _rc != 0 {
    shell rm "$dir_reg_data/diag_02_regression_summary_FI.dta"
    frame diagreg: quietly save "$dir_reg_data/diag_02_regression_summary_FI.dta", replace
}

capture log close

cap erase "$dir_reg_out/temp.dta"

* FI adaptation (2026-08-03, tiinasav): auto-generate this script's own
* summary report at the end of every run, same invocation pattern as
* 01_reg_education_FI.do calling 01B_reg_education_summary_FI.do at its own
* end. 02B is also standalone-runnable on its own (see its own
* CONFIGURATION section).
* FI adaptation (2026-09-25, tiinasav): run time of this script so far, shown
* in 02B_reg_leave_parental_home_summary_FI.do's report.
global rt_secs_re02 ""
if "${rt_start_re02}" != "" global rt_secs_re02 = round((clock("`c(current_date)' `c(current_time)'", "DMYhms") - ${rt_start_re02}) / 1000)
// FI adaptation (2026-12-10, tiinasav): the year-by-year fit diagnostic
// for P1 is run by 02B itself (diag_year_fit_FI.do), so a
// summary run on its own shows a current result.
do "$dir_scripts/02B_reg_leave_parental_home_summary_FI.do"
