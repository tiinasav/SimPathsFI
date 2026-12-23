/*******************************************************************************
* PROJECT:  		SimPaths EU
* SECTION:			Wage regression
* OBJECT: 			Heckman selection regressions
* AUTHORS:			Daria Popova, Justin van de Ven, Ashley Burdett, Tiina Sävilammi
* LAST UPDATE:		December 2026 TS
* COUNTRY: 			Finland
********************************************************************************
* NOTES: 			Strategy: Pooled cross-sectional regressions.
* 					1) Heckman estimated on the sub-sample of individuals
* 						who are not observed working in previous period.
*   					=> Wage equation does not controls for lagged wage
* 					2) Heckman estimated on the sub-sample of individuals who
* 						are observed working in previous period.
*    					=> Wage equation controls for lagged wage
* 					Specification of selection equation is the same in the
* 						two samples
*
* 					Import labour cost index to create a measure of wage growth.
* 					Make sure loaded into the external_data subfolder.
*
* 					Update the winsorization process if alter data
* 					Update CPI if apply to a different country
*
* TO DO: 			Explore using the centering adjustment when adding
* 					random draw: -e(sigma)^2/2
*
* FI adaptation (2026-08-01, tiinasav): ported verbatim from
* 		input_processing/regression_estimates/PL/08_reg_wages_PL.do. The
* 		Heckman wage/selection specifications, exclusion restrictions,
* 		year-dummy range and control variables are UNCHANGED from the PL
* 		original - no real Finnish EU-SILC data or Stata access is available
* 		in this environment to justify re-estimating or respecifying anything
* 		here. Two points flagged inline below:
* 		(1) $dir_input_data now resolves to data_construction/FI's own
* 			$dir_reg_data, since that pipeline's own
* 			05_drop_hholds_slice_and_refactoring_FI.do already produces this
* 			exact "${country}_pooled_ipop.dta" file (see
* 			00_master_regression_estimates_FI.do's RESOLVED note).
* 		(2) RESOLVED - the real-wage-growth series is now built by
* 			input_processing/00C_generate_time_series_factor_FI.do (sourced
* 			from cpi_YYYY/avg_wage_YYYY/gdp_YYYY in
* 			00A_master_conditions_FI.do) and imported from the canonical
* 			input/${country}/time_series_factor.xlsx path - see the note
* 			right above the "import excel" call below.
* 		Region controls: unlike most other files in this series, this file
* 		does not do a manual "tab drgn1, gen(...)" + rename + "global regions"
* 		dance - it already references the raw region variable directly as
* 		"i.drgn1" inside the wage_eqn/seln_eqn globals. This is already
* 		country-agnostic and requires no change for FI (FI's own drgn1 has
* 		4 categories: 1 = Länsi-Suomi (FI19), 2 = Helsinki-Uusimaa (FI1B),
* 		3 = Etelä-Suomi (FI18/FI1C), 4 = Pohjois- ja Itä-Suomi
* 		(FI13/FI1A/FI1D); Stata will select a valid omitted base category
* 		automatically). Copied verbatim - see also the read-only
* 		save workaround applied to every "save ..., replace" per CLAUDE.md.
* 		All ${W1fa_if_condition}/${W1ma_if_condition}/${W1fb_if_condition}/
* 		${W1mb_if_condition} globals are already defined with FI-appropriate
* 		age thresholds in 00A_master_conditions_FI.do and are used unchanged.
*******************************************************************************/

clear all
* FI adaptation (2026-09-25, tiinasav): start time of this script, for the run time
* shown in 08B_reg_wages_summary_FI.do's report (computed right before that call).
global rt_start_re08 = clock("`c(current_date)' `c(current_time)'", "DMYhms")
set more off
set mem 200m
set type double
set maxvar 30000

* ============================================================================
* FI adaptation (2026-08-03, tiinasav): heckman_extract() Mata helper
* ============================================================================
* Replaces the old write-to-Excel/reimport/hardcoded-column-range approach
* (used 8 times below, one per wage/selection equation x W1fa/W1ma/W1fb/
* W1mb) that a real run broke with "variable AP not found", and the
* all-zero-column-detection safety net that briefly replaced it. Both
* existed only to work out, after the fact, which coefficients belonged to
* which equation - by guessing Excel column letters, then by scanning for
* zero blocks. Neither is needed: Stata's own heckman command already
* tags every coefficient with its equation name ("lwage_hour", "select", or
* "mills" for the twostep mills-lambda correction - visible as the
* "lwage_hour:"/"select:"/"/mills" headers in this file's own regression
* output above), stored in e(b)'s column stripe. Reading that stripe
* directly means there is nothing left to infer from a spreadsheet - and
* nothing that breaks when a country's region-category count differs (the
* actual root cause of the original bug: drgn1 appears in both equations,
* so FI's narrower 3-category region variable shrinks both blocks compared
* to PL's, moving every column boundary a hardcoded letter could reference).
*
* Call after "matrix b = e(b)" / "matrix V = e(V)" for a given heckman
* model, ALWAYS prefixed with "mata:" (e.g. "mata: heckman_extract(...)") -
* a bare "heckman_extract(...)" line is parsed by Stata's own command
* interpreter, not Mata, and fails with "command heckman_extract is
* unrecognized" (r199), since this is a Mata function, not a Stata
* ado-command. Arguments:
*   wanted_eqs       - space-separated equation names to KEEP, e.g.
*                      "lwage_hour mills" for a wage-equation output sheet,
*                      "select" for a selection-equation output sheet.
*                      Matched as whole tokens (padded with spaces
*                      internally) so "select" cannot accidentally match a
*                      hypothetical "select2".
*   outb / outv      - names of the Stata matrices to create, holding the
*                      trimmed coefficient row vector / VCV.
*   outlabels_local  - name of the Stata LOCAL macro to fill with a
*                      space-separated list of labels, same order as
*                      outb/outv's columns - use directly in place of the
*                      old hardcoded var_list. Every ALWAYS-ZERO base/
*                      omitted factor-variable level is now dropped
*                      entirely (from outb/outv as well as this label
*                      list) via the same "keep only b!=0" heuristic
*                      02_reg_leave_parental_home_FI.do's own extraction
*                      block (and every other 01-07/09 model) already
*                      uses - matches PL's own convention of never writing
*                      a name for a coefficient that is mechanically fixed
*                      at zero.
*                      FI adaptation (2026-09-08, tiinasav): a survived
*                      coefficient's raw Stata name is now first checked
*                      against an explicit lookup table (see raw_names/
*                      mapped_names below) before falling back to the
*                      old generic "."/"#" -> "_" + capitalise-first-
*                      letter cleanup. This file is the ONLY regression
*                      script in this pipeline that runs its estimation
*                      directly on raw, un-renamed factor-variable syntax
*                      (i.L1les_c3, ib1.deh_c4, li.mar, li.child, i.dhe,
*                      i.drgn1, i.pt, dagsq, real_wage_growth) instead of
*                      first renaming variables to match
*                      Person.DoublesVariables (Java) the way 01-07/09 all
*                      do - so the old generic cleanup alone produced
*                      names like "2_deh_c4"/"Dagsq"/"Lambda" that Java's
*                      enum has no matching constant for (Java would
*                      either fail to load the coefficient or silently
*                      drop it - see CHANGES_TO_CODE.md for the full
*                      investigation). Every raw_names/mapped_names pair
*                      below is confirmed against this project's own
*                      value-label definitions - never guessed - as
*                      documented at each pair's own request.
mata:
void heckman_extract(string scalar wanted_eqs, string scalar outb,
	string scalar outv, string scalar outlabels_local)
{
	real matrix b, V, bk, Vk
	string matrix stripe
	string colvector eqnames, varnames
	real colvector keep
	real scalar i, n, j, found
	string scalar wanted_padded, drop_padded, lbl, labels
	string rowvector raw_names, mapped_names

	// FI adaptation (2026-09-08, tiinasav): raw Stata coefficient name ->
	// Person.DoublesVariables (Java) / PL-compatible name. Confirmed
	// against data_construction/FI/02_create_variables_FI.do's own value
	// labels: deh_c4 (line ~3441: 1 high/base, 2 medium, 3 low), dhe
	// (~1927: 1 Poor/base .. 5 Excellent), drgn1 (~823-828: 1 FI19/base,
	// 2 FI1B, 3 FI1C, 4 FI1D), l1_les_c3 (~3002: 1 Employed/base,
	// 2 Student, 3 Not employed). "1L.mar"/"1L.child" are the lag+
	// indicator forms of the binary partnership/children flags (li.mar/
	// li.child in this file's own seln_eqn) - confirmed against a real
	// run's own raw output (see CHANGES_TO_CODE.md). Base/omitted levels
	// (deh_c4 1, dhe 1, drgn1 1, L1les_c3 1, mar/child/pt level 0) need no
	// entry here - they are always-zero and dropped by the "b!=0" filter
	// below before this table is ever consulted.
	// FI adaptation (2026-09-09, tiinasav): the drgn1 raw-level -> region-
	// dummy-name entries below now reference 00A_master_conditions_FI.do's
	// own drgn1_lvl2/3/4(_name) globals instead of hardcoding "2.drgn1"/
	// "FI1B" etc. directly here - see that file's own comment for the
	// rationale (CLAUDE.md's "Parameters Belong in 00A_master_conditions_FI.do"
	// convention, extended to regression_estimates/FI) and CHANGES_TO_CODE.md
	// entry 372. The other entries (deh_c4/dhe/les_c3 levels) are shared
	// EU-SILC-harmonized codings, not a Finland-specific choice, so they stay
	// as literals here.
	raw_names    = ("dagsq", "2.deh_c4", "3.deh_c4",
	                "2.deh_c4#c.dag", "3.deh_c4#c.dag",
	                "2.dhe", "3.dhe", "4.dhe", "5.dhe",
	                "${drgn1_lvl2}.drgn1", "${drgn1_lvl3}.drgn1", "${drgn1_lvl4}.drgn1",
	                "2.L1les_c3", "3.L1les_c3",
	                "1.pt", "real_wage_growth", "L.lwage_hour",
	                "1L.mar", "1L.child", "lambda")
	mapped_names = ("Dag_sq", "Deh_c4_Medium", "Deh_c4_Low",
	                "Deh_c4_Medium_Dag", "Deh_c4_Low_Dag",
	                "Dhe_Fair", "Dhe_Good", "Dhe_VeryGood", "Dhe_Excellent",
	                "${drgn1_lvl2_name}", "${drgn1_lvl3_name}", "${drgn1_lvl4_name}",
	                "Les_c3_Student_L1", "Les_c3_NotEmployed_L1",
	                "Pt", "RealWageGrowth", "L1_log_hourly_wage",
	                "Dcpst_Partnered_L1", "D_Children_L1", "InverseMillsRatio")

	b = st_matrix("b")
	V = st_matrix("V")
	stripe   = st_matrixcolstripe("b")
	eqnames  = stripe[.,1]
	varnames = stripe[.,2]

	n = cols(b)
	keep = J(n, 1, 0)
	wanted_padded = " " + wanted_eqs + " "
	// FI adaptation (2026-11-30, tiinasav): coefficients estimated but not
	// exported (global w08_drop_raw, e.g. the self-employment terms of
	// w08_selfemp_terms - Java has no such status).
	drop_padded = " " + st_global("w08_drop_raw") + " "
	// FI adaptation (2026-11-24, tiinasav): Stata 15+ names the free
	// parameters' equations with a leading slash - heckman twostep stores
	// lambda under "/mills", not "mills" (a real run's output shows the
	// "/mills" header). The wanted name "mills" never matched, so
	// InverseMillsRatio was missing from FI's reg_wages.xlsx (TODO.md). The
	// leading slash is now dropped before matching.
	for (i=1; i<=n; i++) {
		if (substr(eqnames[i], 1, 1) == "/") eqnames[i] = substr(eqnames[i], 2, .)
	}
	for (i=1; i<=n; i++) {
		// FI adaptation (2026-09-08, tiinasav): also require a nonzero
		// coefficient (unless it's the constant) - drops always-zero
		// base/omitted factor-variable levels entirely, matching the
		// "keep = (b :!= 0)" convention 01-07/09's own extraction blocks
		// already use, rather than exporting a "0b."-style row Java has
		// no name for and PL never writes either.
		if (strpos(wanted_padded, " " + eqnames[i] + " ") > 0 & (varnames[i] == "_cons" | b[1,i] != 0)) keep[i] = 1
		if (strpos(drop_padded, " " + varnames[i] + " ") > 0) keep[i] = 0
	}

	bk = select(b, keep')
	Vk = select(select(V, keep), keep')
	st_matrix(outb, bk)
	st_matrix(outv, Vk)

	labels = ""
	for (i=1; i<=n; i++) {
		if (keep[i]) {
			lbl = varnames[i]
			if (lbl == "_cons") {
				lbl = "Constant"
			}
			else {
				found = 0
				for (j=1; j<=cols(raw_names); j++) {
					if (lbl == raw_names[j]) {
						lbl = mapped_names[j]
						found = 1
						break
					}
				}
				if (!found) {
					lbl = subinstr(lbl, "#", "_", .)
					lbl = subinstr(lbl, ".", "_", .)
					if (strlen(lbl) > 0) lbl = strupper(substr(lbl,1,1)) + substr(lbl,2,.)
				}
			}
			labels = labels + " " + lbl
		}
	}
	st_local(outlabels_local, strtrim(labels))
}
end
* ============================================================================

* Set off log
cap log close
* FI adaptation (2026-08-02, tiinasav): "log using ..., replace" hit the same
* FUSE read-only-save problem as save/export delimited/postfile (see
* CLAUDE.md's Read-Only-Save Workaround) - applying the same capture+
* shell rm+retry shape (that convention only explicitly listed
* save/export delimited/postfile, log using wasn't covered yet).
capture log using "$dir_reg_log/reg_wages.log", replace
if _rc != 0 {
    shell rm "$dir_reg_log/reg_wages.log"
    log using "$dir_reg_log/reg_wages.log", replace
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
    * FI adaptation (2026-08-03, tiinasav): one extra column for
    * 08B_reg_wages_summary_FI.do's own summary report - persist each
    * model's own already-computed RMSE (sqrt of the mean squared residual,
    * already written to reg_RMSE.xlsx below), so the report can
    * show it without re-running anything. This file has no eigenvalue/VCV
    * stability check (unlike 01/03/04/05/07/09 - verified: no
    * "matrix symeigen" call anywhere in this file), so RMSE fills that
    * column's role here instead. No new computation.
    gen double rmse = .
}


/********************************* SET EXCEL FILE *****************************/

* Info sheet - first stage
putexcel set "$dir_reg_out/reg_employmentSelection", sheet("Info") ///
	replace
putexcel A1 = "Description:", bold
putexcel B1 = "This file contains regression estimates from the first stage of the Heckman selection model used to estimates wages."

putexcel A2 = "Authors:", bold
// FI adaptation (2026-10-07, tiinasav): FI author and edit date added (PL: "Ashley Burdett, Aleksandra Kolndrekaj", "12 Jan 2016 AB")
putexcel B2 = "Ashley Burdett, Aleksandra Kolndrekaj, Tiina Sävilammi"
putexcel A3 = "Last edit:", bold
putexcel B3 = "October 2026 TS"

putexcel A5 = "Process:", bold
putexcel B5 = "Description:", bold
putexcel A6 = "W1fa-sel"
putexcel B6 = "First stage Heckman selection estimates for women that do not have an observed wage in the previous year"
putexcel A7 = "W1ma-sel"
putexcel B7 = "First stage Heckman selection estimates for women that do not have an observed wage in the previous year"
putexcel A8 = "W1fb-sel"
putexcel B8 = "First stage Heckman selection estimates for women that have an observed wage in the previous year"
putexcel A9 = "W1mb-sel"
putexcel B9 = "First stage Heckman selection estimates for men that have an observed wage in the previous year"

putexcel A12 = "Notes:", bold
putexcel B12 = "Estimated on panel data unlike the labour supply estimates"
putexcel B13 = "Predicted wages used as input into union parameters and income process estimates"
putexcel B14 = "Two-step Heckman command is used which does not permit weights"
* FI adaptation (2026-08-01, tiinasav): region description text updated to
* 		match FI's own drgn1 categories (see header note above) - the PL
* 		original described PL's NUTS-based regions here. The i.drgn1 term
* 		itself in the regression globals below is unchanged/verbatim.
* FI adaptation (2026-09-04, tiinasav): drgn1 restored to 4 NUTS2012 groups,
* 		numbered to match EUROMOD's own donor-file region variable - was 3.
putexcel B15 = "Regions: 1 = Lansi-Suomi (FI19), 2 = Helsinki-Uusimaa (FI1B), 3 = Etela-Suomi (FI18/FI1C), 4 = Pohjois- ja Ita-Suomi (FI13/FI1A/FI1D). Stata selects the omitted base category automatically."
putexcel B16 = "Estimate the models without the lagged wage observation on the full working age sample. Choice made because otherwise the reduction in the sample size makes the sigma used when correcting the bias when transforming the log wages to wage levels too large."

* Info sheet - second stage
putexcel set "$dir_reg_out/reg_wages", sheet("Info") replace
putexcel A1 = "Description:", bold
putexcel B1 = "This file contains regression estimates used to calculate potential wages for males and females in the simulation."

putexcel A2 = "Authors:", bold
// FI adaptation (2026-10-07, tiinasav): FI author and edit date added (PL: "Ashley Burdett, Aleksandra Kolndrekaj", "12 Jan 2016 AB")
putexcel B2 = "Ashley Burdett, Aleksandra Kolndrekaj, Tiina Sävilammi"
putexcel A3 = "Last edit:", bold
putexcel B3 = "October 2026 TS"

putexcel A5 = "Process:", bold
putexcel B5 = "Description:", bold
putexcel A6 = "W1fa"
putexcel B6 = "Heckman selection estimates using women that do not have an observed wage in the previous year"
putexcel A7 = "W1ma"
putexcel B7 = "Heckman selection estimates using men that do not have an observed wage in the previous year"
putexcel A8 = "W1fb"
putexcel B8 = "Heckman selection estimates using women that have an observed wage in the previous year"
putexcel A9 = "W1mb"
putexcel B9 = "Heckman selection estimates using men that have an observed wage in the previous year"

putexcel A12 = "Notes:", bold
putexcel B12 = "Estimated on panel data unlike the labour supply estimates"
putexcel B13 = "Predicted wages used as input into union parameters and income process estimates"
putexcel B14 = "Two-step Heckman command is used which does not permit weights"
* FI adaptation (2026-08-01, tiinasav): see equivalent note on the first
* 		"Regions:" line above - same update applied here for consistency.
* FI adaptation (2026-09-04, tiinasav): drgn1 restored to 4 NUTS2012 groups,
* 		numbered to match EUROMOD's own donor-file region variable - was 3.
putexcel B15 = "Regions: 1 = Lansi-Suomi (FI19), 2 = Helsinki-Uusimaa (FI1B), 3 = Etela-Suomi (FI18/FI1C), 4 = Pohjois- ja Ita-Suomi (FI13/FI1A/FI1D). Stata selects the omitted base category automatically."
putexcel B16 = "Estimate the models without the lagged wage observation on the full working age sample. Choice made because otherwise the reduction in the sample size makes the sigma used when correcting the bias when transforming the log wages to wage levels too large."
* FI adaptation (2026-11-25, tiinasav): the sample change of 2026-11-25.
putexcel B17 = "FI: hourly wages below the employees' ${w08_trim_lo_pct}st percentile (all years pooled) are left out of both stages; the self-employed are in."
* FI adaptation (2026-11-30, tiinasav): the self-employment terms of w08_selfemp_terms.
if "${w08_selfemp_terms}" == "1" {
    putexcel B18 = "FI: w08_selfemp_terms = 1 - the wage equations include a self-employment dummy and its shifts for part-time and long hours (i.sed 1.sed#1.pt 1.sed#1.ot); these are left out of the exported coefficients, so Java predicts every wage as an employee's, and the RMSE comes from the employees' residuals."
}
else {
    putexcel B18 = "FI: w08_selfemp_terms = 0 - no self-employment term."
}


/********************************* PREPARE DATA *******************************/

* Convert real wage growth into .dta file

* FI adaptation (2026-08-01, tiinasav): RESOLVED - time_series_factor.xlsx is
* now built by input_processing/00C_generate_time_series_factor_FI.do (from
* cpi_YYYY/avg_wage_YYYY/gdp_YYYY in 00A_master_conditions_FI.do) and written
* to $dir_input_cc (input/${country}/, the canonical location Parameters.java's
* resolveCountryFile() also reads - not $dir_reg_data, which is where PL's own
* original (inconsistently, per that file's own stale "external_data
* subfolder" comment) actually read its copy from). Run
* 00C_generate_time_series_factor_FI.do first (it hard-stops until
* gdp_YYYY globals exist).
import excel "$dir_input_cc/time_series_factor.xlsx", ///
	sheet("wage_growth") firstrow clear

rename Year swv

gen stm = swv - 2000
drop swv

rename Value real_wage_growth

capture quietly save "$dir_reg_data/growth_rates", replace
if _rc != 0 {
    shell rm "$dir_reg_data/growth_rates.dta"
    quietly save "$dir_reg_data/growth_rates", replace
}

* Load main dataset
* FI adaptation (2026-08-01, tiinasav): dir_input_data resolves to
* data_construction/FI's own $dir_reg_data - see 00_master_regression_estimates_FI.do's
* RESOLVED note.
use "$dir_input_data/${country}_pooled_ipop.dta", clear
// FI adaptation (2026-12-21, tiinasav): estimation years only, survey years
// first_sim_year - 1 to last_sim_year (00A, program re_estimation_years).
re_estimation_years

* Set data
xtset idperson swv
sort idperson swv

* Ensure missing is missing
recode deh_c3 deh_c4 obs_earning lhw drgn1 dhe les_c3 les_c4 (-9=.)

* Drop children
drop if dag < ${age_seek_employment}

* Adjust variables

* Time variables
* Centre time variables
replace stm = stm - 2000
replace swv = swv - 2010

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

sort idperson swv

gen L1les_c3 = L.les_c3

replace deh_c3 = . if deh_c4 == 0

* Merge in wage growth index
merge m:1 stm using "$dir_reg_data/growth_rates", keep(3) nogen ///
	keepusing(real_wage_growth)

* Check idperson and stm ensures uniqueness
duplicates tag idperson stm, gen(dup)

sort idperson stm
xtset idperson stm

* Total hours work per week (average)
gen hours = 0
replace hours = lhw if ((lhw > 0) & (lhw < .))
label var hours "Hours worked per week"

* Hour groups
gen hrs1 = (hours >   0) * (hours < 10)
gen hrs2 = (hours >= 10) * (hours < 15)
gen hrs3 = (hours >= 15) * (hours < 20)
gen hrs4 = (hours >= 20) * (hours < 25)
gen hrs5 = (hours >= 25) * (hours < 30)
gen hrs6 = (hours >= 30) * (hours < 35)
gen hrs7 = (hours >= 35) * (hours < 40)


lab var yplgrs_dv "Gross personal employment income, IHS"

* Hourly wage
gen wage_hour = obs_earnings_hourly

* Winsorize
sum wage_hour, det
replace wage_hour = . if wage_hour <= 0
replace wage_hour = . if wage_hour >= r(p99)

gen lwage_hour = ln(wage_hour)
label var lwage_hour "Log gross hourly wage"

gen lwage_hour_2 = lwage_hour^2
label var lwage_hour_2 "Squared log gross hourly wage"

* Part-time dummy
// FI adaptation (2026-10-07, tiinasav): part-time = FI's first working hours
// category (1 to the first cutoff of fi_hrs_cat_cutoffs in 00A, now 1-34 h),
// not PL's 1-25 h. Java's Pt (Person.java) compares the hours category's
// representative hours (17 / 37 / 50 for FI) with
// Parameters.MIN_HOURS_FULL_TIME_EMPLOYED = 25, so in the simulation Pt = 1
// for exactly the 1-34 h category; with 1-25 h here the coefficient was
// estimated on a different group than the one Java applies it to (user
// decision 2026-10-07). PL's line: gen pt = (hours > 0) * (hours <= 25)
// FI adaptation (2026-10-12, tiinasav): the representative-hours argument
// above holds only with discrete hours; Java draws hours within the category
// (USE_CONTINUOUS_LABOUR_SUPPLY_HOURS), so with 25 a draw of 25-34 h was
// full-time. MIN_HOURS_FULL_TIME_EMPLOYED is now 35 for FI
// (input/FI/parameters.xlsx), which makes Java's Pt the same 1-34 h as here.
if "${fi_hrs_cat_cutoffs}" == "" {
    display as error "08_reg_wages_FI.do: global fi_hrs_cat_cutoffs (00A_master_conditions_FI.do) is not set - run 00A first."
    exit 198
}
local fi_pt_max : word 1 of ${fi_hrs_cat_cutoffs}
gen pt = (hours >  0) * (hours <= `fi_pt_max')
label var pt "Works part-time (1-`fi_pt_max' hours, FI's first hours category)"
* FI adaptation (2026-11-25, tiinasav): the employees' lower trim below
* needs the panel's self-employment flag of the wage observation
* (obs_selfemp, data construction 02, CHANGES_TO_CODE.md entry 925).
* Part-time stays the interview hours'
* (user decision 2026-11-25: Mills correction and the lower trim only; the
* income year's part-time, obs_pt_incyr, is not used).
capture confirm variable obs_selfemp
if _rc != 0 {
    display as error "08_reg_wages_FI.do: obs_selfemp not in the panel - rerun data construction 02-05 (CHANGES_TO_CODE.md entry 925)."
    exit 111
}
recode obs_selfemp (-9 = .)

* FI adaptation (2026-11-30, tiinasav): optional self-employment terms in the
* wage equations (00A w08_selfemp_terms; diag_08_ot_test_FI.do's versions _d
* and _c, user decision 2026-11-30 to try them in the simulation). With 1, each
* W1 wage equation adds a self-employment dummy and its shifts for part-time
* and long hours (more than the second cutoff of fi_hrs_cat_cutoffs). Java has
* no self-employment status, so heckman_extract() leaves these terms out of
* reg_wages.xlsx (global w08_drop_raw): Java predicts every wage as an
* employee's, and the RMSE comes from the employees' residuals (w08_rmse_if).
* Part-time stays by the interview hours, as in the deployed equations.
if "${w08_selfemp_terms}" != "0" & "${w08_selfemp_terms}" != "1" {
    display as error "08_reg_wages_FI.do: global w08_selfemp_terms (00A_master_conditions_FI.do) must be 0 or 1 - run 00A first."
    exit 198
}
local fi_ot_min : word 2 of ${fi_hrs_cat_cutoffs}
gen byte sed = (obs_selfemp == 1)
label var sed "Self-employed (wage observation, obs_selfemp)"
gen byte ot = (hours > `fi_ot_min' & !missing(hours))
label var ot "Works long hours (more than `fi_ot_min' hours)"
local w08_se_x ""
local w08_rmse_if ""
global w08_drop_raw ""
if "${w08_selfemp_terms}" == "1" {
    local w08_se_x "i.sed 1.sed#1.pt 1.sed#1.ot"
    local w08_rmse_if "if sed != 1"
    global w08_drop_raw "1.sed 1.sed#1.pt 1.sed#1.ot"
    display as text "08: self-employment terms in the wage equations (w08_selfemp_terms = 1): `w08_se_x' - estimated, not exported."
}

* Create exclusion restrictions
* Relationship status
gen mar = (dcpst == 1)
label var mar "In a partnership"

* Children
gen any02 = dnc02 > 0 & dnc02 != .
label var any02 "Has children between 0-2 years old"

cap gen child = (dnc > 0 & dnc != .)
label var child "Has children"

* Set data
sort idperson stm
xtset idperson stm

* Flag to identify observations to be included in the estimation sample
* Need to have been observed at least once in the past and activity information
* is not missing in the previous observation
bys idperson (swv): gen obs_count_ttl = _N
bys idperson(swv): gen obs_count = _n

gen in_sample = (obs_count_ttl > 1 & obs_count > 1)
replace in_sample = 0 if swv != swv[_n-1] +1 & idperson == idperson[_n-1]
replace in_sample = 0 if les_c3 == . | obs_earning == .

* Flag to distinguish the two samples (prev work and not)
xtset idperson swv
sort idperson swv

capture drop previouslyWorking

gen previouslyWorking = (L1.lwage_hour != .)
replace previouslyWorking = . if in_sample == 0

* FI adaptation (2026-11-25, tiinasav): lower-tail trim (user decision
* 2026-11-25, after diag_08_ot_test_FI.do). Hourly wages below the
* employees' w08_trim_lo_pct-th percentile (00A; obs_selfemp != 1, all years
* pooled, unweighted, after the top trim above) are left out of both stages
* of every equation, and in W1fb / W1mb also a row whose previous wave's
* wage is trimmed (its lagged wage is a regressor): mostly measurement
* errors, and the self-employed make most of the lowest wages, so the limit
* comes from the employees. Unlike the top trim, the wage is not set
* missing (that would count the person as not working in the selection
* equation). The self-employed stay in (user decision 2026-11-25); optional
* self-employment terms since 2026-11-30, see w08_selfemp_terms above.
* (User decision of 2026-11-25, later the same day: the Mills correction
* and this trim only; part-time stays by the interview hours.)
if "${w08_trim_lo_pct}" == "" {
    display as error "08_reg_wages_FI.do: global w08_trim_lo_pct (00A_master_conditions_FI.do) is not set - run 00A first."
    exit 198
}
quietly _pctile wage_hour if !missing(wage_hour) & obs_selfemp != 1, percentiles(${w08_trim_lo_pct})
local w08_lo_cut = r(r1)
gen byte w08_lo = (!missing(wage_hour) & wage_hour < `w08_lo_cut')
gen byte w08_ok_a = (w08_lo != 1)
gen byte w08_ok_b = (w08_lo != 1 & L.w08_lo != 1)
quietly count if w08_lo == 1
local w08_n_lo = r(N)
quietly count if w08_lo == 1 & obs_selfemp == 1
local w08_n_lo_se = r(N)
display as text "08: lower trim at the employees' ${w08_trim_lo_pct}st percentile, " %5.2f `w08_lo_cut' " EUR an hour (2015 prices): `w08_n_lo' wage observations left out, `w08_n_lo_se' of them self-employed."
local w08_ca "& w08_ok_a == 1"
local w08_cb "& w08_ok_b == 1"

* Prep storage
capture drop lwage_hour_hat wage_hour_hat esample

gen lwage_hour_hat = .
gen wage_hour_hat = .
gen esample = .
gen pred_hourly_wage = .

* FI adaptation (2026-11-24, tiinasav): no PL counterpart. Size of each
* equation's selection correction, for 08B's Mills section (user request
* 2026-11-24). Called right after each heckman: lambda (SE), rho and sigma
* from e(); the inverse Mills ratio (heckman's predict, mills: normal density
* over normal distribution of the selection score, as Java's
* Person.getInverseMillsRatio) and its effect on the hourly wage,
* exp(lambda x ratio) - 1, averaged over the employed (wage observed) and
* the not employed of the estimation sample. Java adds the same correction
* to the potential wage of the not employed. One row per call in the matrix
* fi08_mills_m, saved to diag_08_mills_FI.dta before 08B is called.
capture program drop fi08_mills
program define fi08_mills
    args row
    tempvar imr eff
    quietly predict double `imr' if e(sample), mills
    quietly gen double `eff' = exp(e(lambda) * `imr') - 1 if e(sample)
    foreach g in 1 0 {
        local c = cond(`g' == 1, "!missing(lwage_hour)", "missing(lwage_hour)")
        quietly summarize `imr' if e(sample) & `c'
        local imr`g' = cond(r(N) > 0, r(mean), .)
        quietly summarize `eff' if e(sample) & `c'
        local eff`g' = cond(r(N) > 0, r(mean), .)
    }
    matrix fi08_mills_m = nullmat(fi08_mills_m) \ (`row', e(lambda), e(selambda), e(rho), e(sigma), e(N_selected), e(N_nonselected), `imr1', `imr0', `eff1', `eff0')
end
capture matrix drop fi08_mills_m


/********************************** ESTIMATION ********************************/

/******************** WAGES: FEMALE, NO PREV WAGE OBSERVED ********************/

global wage_eqn "lwage_hour dag dagsq ib1.deh_c4 ib1.deh_c4#c.dag i.dhe i.drgn1 i.pt real_wage_growth y2020 y2021 `w08_se_x'"
global seln_eqn "i.L1les_c3 dag dagsq ib1.deh_c4 ib1.deh_c4#c.dag li.mar li.child i.dhe i.drgn1 y2020 y2021"
local filter = "${W1fa_if_condition} & previouslyWorking == 0 `w08_ca'"

heckman $wage_eqn if ${W1fa_if_condition} `w08_ca', select($seln_eqn) twostep mills(lambda)
fi08_mills 1 // FI adaptation (2026-11-24, tiinasav): size of the selection correction, for 08B


* Save raw results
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
* evidently writes its own W1fa.txt more than once per call (draft pass,
* then final pass) - the second write hits a file outreg2 itself just
* created moments earlier in the SAME call. Fix: let outreg2 write to a
* LOCAL (non-FUSE) /tmp path instead, then copy only the finished .doc
* across to the real destination afterward - a single write to that path.
local tmp_w1fa "/tmp/simpathsfi_outreg2_W1fa"
capture confirm file "`tmp_w1fa'.doc"
if _rc == 0 shell rm "`tmp_w1fa'.doc"
capture confirm file "`tmp_w1fa'.txt"
if _rc == 0 shell rm "`tmp_w1fa'.txt"
outreg2 using "`tmp_w1fa'.doc", replace stats(coef se pval) ///
	title("Heckman-corrected wage equation estimated on the sample of women who were not in employment last year") ///
	ctitle(Not working women) label side dec(2) noparen

capture confirm file "$dir_raw_results/wages/W1fa.doc"
if _rc == 0 shell rm "$dir_raw_results/wages/W1fa.doc"
shell cp "`tmp_w1fa'.doc" "$dir_raw_results/wages/W1fa.doc"

* Obtain predicted values (log wage) with selection correction
predict pred if `filter', ycond
replace lwage_hour_hat = pred if `filter'

gen in_sample_fnpw = e(sample)

* Correct bias when transforming from log to levels
cap drop epsilon
gen epsilon = rnormal()*e(sigma)

replace pred_hourly_wage = exp(lwage_hour_hat + epsilon) if `filter'

* Save sample validation
capture quietly save "$dir_reg_data/Female_NPW_sample", replace
if _rc != 0 {
    shell rm "$dir_reg_data/Female_NPW_sample.dta"
    quietly save "$dir_reg_data/Female_NPW_sample", replace
}

cap drop pred epsilon

* FI adaptation (2026-08-02, tiinasav): record W1fa's spec/fit summary - see
* the frame setup note near the top of this file. Scalars are captured into
* locals BEFORE switching into the diagreg frame - inside "frame diagreg {"
* a bare scalar name would be ambiguous with that frame's own same-named
* variable (Stata resolves to the variable, not the scalar), so referencing
* the scalars directly there would silently write missing values. This
* heckman call is a single two-step command that estimates both the
* selection and wage equations at once (no separate selection-stage
* estimation command exists in this file - the "W1fa-sel" sheet is just a
* different slice of this same e(b)/e(V)), so only one row is logged per
* group rather than a separate "-sel" row. heckman twostep does not
* populate e(r2_p)/e(chi2)/e(ll) the way probit/gologit2 do, so those
* fields are left missing here, per the same "omit what's not computed"
* principle as 01_reg_education_FI.do's E2a block.
local diagreg_n      = e(N)
local diagreg_ifcond "${W1fa_if_condition} `w08_ca'"
local diagreg_spec   `"`e(cmdline)'"'
frame diagreg {
    local r = _N + 1
    set obs `r'
    replace process = "W1fa" in `r'
    replace n = `diagreg_n' in `r'
    replace if_condition = `"`diagreg_ifcond'"' in `r'
    replace spec_cmdline = `"`diagreg_spec'"' in `r'
}

* Formatted results
* Clean up matrix of estimates
* Note: Zeros values are eliminated
matrix b = e(b)
matrix V = e(V)

* FI adaptation (2026-08-03, tiinasav): coefficients + VCV extracted
* directly via heckman_extract() (defined near the top of this file, see
* its own header comment for the full rationale) - replaces the old
* write-to-Excel/reimport/trim-zero-rows-twice-via-transpose/write-to-a-
* scratch-copy-of-reg_wages_FI.xlsx/reimport-again/guess-a-hardcoded-
* column-range dance (roughly 70 lines) with one direct call reading
* e(b)'s own equation-name metadata. Output layout (B2 = coefficient
* column, C2 onward = VCV) is unchanged from the old Females_NLW matrix,
* so nothing downstream of this sheet needs to change.
mata: heckman_extract("lwage_hour mills", "nonzero_b", "var", "w1fa_wage_labels")

putexcel set "$dir_reg_out/reg_wages", sheet("W1fa") modify
putexcel B2 = matrix(nonzero_b'), nformat(number_d2)
putexcel C2 = matrix(var)

* Labelling
putexcel set "$dir_reg_out/reg_wages", sheet("W1fa") modify

* FI adaptation (2026-08-03, tiinasav): labels now come directly from
* heckman_extract()'s own output (`w1fa_wage_labels', built from e(b)'s
* real coefficient names) instead of this hand-typed list, which both
* assumed PL's own region-dummy count/names ("PL4 PL5 PL6 PL10") and had
* to be kept in perfect manual sync with whatever the extraction step
* above produced - exactly the kind of position-dependent assumption that
* broke for FI. Labels will read a little differently than the old
* PL-style names (Stata's own coefficient names, cleaned up rather than
* re-styled) but are always correct and aligned with the actual data,
* whatever a given country's coefficient count turns out to be.
local var_list `w1fa_wage_labels'

putexcel A1 = "REGRESSOR"
putexcel B1 = "COEFFICIENT"

local i = 1
foreach var in `var_list' {
	local ++i

	putexcel A`i' = "`var'"

}

local i = 2
foreach var in `var_list' {
    local ++i

    if `i' <= 26 {
        local letter = char(64 + `i')  // Convert 1=A, 2=B, ..., 26=Z
        putexcel `letter'1 = "`var'"
    }
    else {
        local first = char(64 + int((`i' - 1) / 26))  // First letter: A-Z
        local second = char(65 + mod((`i' - 1), 26)) // Second letter: A-Z
        putexcel `first'`second'1 = "`var'"  // Correctly places AA-ZZ
    }
}

* Calculate RMSE
capture drop residuals squared_residuals

gen residuals = lwage_hour - lwage_hour_hat
gen squared_residuals = residuals^2

preserve
keep if `filter'
sum squared_residuals `w08_rmse_if'
di "RMSE for Not employed women:  " sqrt(r(mean))

* FI adaptation (2026-08-06, tiinasav): sheet("RMSE") instead of
* sheet("${country}") - Parameters.java's own resolveCountryFile()+
* loadCoefficientMap() call for this file hardcodes the sheet name "RMSE"
* (see src/main/java/simpaths/data/Parameters.java, the "//RMSE" line),
* not the country code, so a sheet literally named "FI" would not be found
* at runtime even though the FILENAME (reg_RMSE.xlsx, already bare) is
* correct. Confirmed against input/PL/reg_RMSE.xlsx, whose own real,
* already-deployed sheet is named "RMSE", not "PL" - PL's original
* sheet("${country}") (regression_estimates/PL/08_reg_wages_PL.do) must
* have been renamed by hand at deployment; fixing it here instead makes
* this file directly copyable, no manual rename needed, same as every
* other reg_*.xlsx in this pipeline.
* FI adaptation (2026-11-30, tiinasav): update the existing file instead of
* recreating it, so that the I3 row written by 09_reg_income_FI.do stays when
* 08 is re-run alone (user request 2026-11-30). A new file only if none exists.
capture confirm file "$dir_reg_out/reg_RMSE.xlsx"
if _rc == 0 {
    putexcel set "$dir_reg_out/reg_RMSE.xlsx", sheet("RMSE") modify
}
else {
    putexcel set "$dir_reg_out/reg_RMSE.xlsx", sheet("RMSE") replace
}
putexcel A1 = ("REGRESSOR") B1 = ("COEFFICIENT") ///
	A2 = ("W1fa") B2 = (sqrt(r(mean)))

* FI adaptation (2026-08-03, tiinasav): capture W1fa's own RMSE (just
* computed above via sqrt(r(mean)), already written to
* reg_RMSE.xlsx) into its diagreg row for
* 08B_reg_wages_summary_FI.do's own report - see the frame setup note near
* the top of this file. W1fa's diagreg row was already appended earlier
* (see the "record W1fa's spec/fit summary" block above, before this RMSE
* value existed), so this uses the same `=_N' follow-up pattern as
* 01_reg_education_FI.do's own stability-check update.
local diagreg_rmse = sqrt(r(mean))
frame diagreg {
    replace rmse = `diagreg_rmse' in `=_N'
}

* FI adaptation (2026-12-10, tiinasav): the histogram of the predicted values is
* drawn by 08B from the saved sample file (pred_hist_FI.do), so a report run
* on its own shows a current figure.

restore

* First stage (selection equation)
* FI adaptation (2026-08-03, tiinasav): same heckman_extract() replacement
* as the wage block above, keeping only the "select" equation this time -
* no preserve/import needed any more since heckman_extract() reads
* directly from the "b"/"V" matrices already in memory, not from the
* loaded dataset.
mata: heckman_extract("select", "nonzero_b", "var", "w1fa_sel_labels")

putexcel set "$dir_reg_out/reg_employmentSelection", ///
	sheet("W1fa-sel") modify
putexcel B2 = matrix(nonzero_b'), nformat(number_d2)
putexcel C2 = matrix(var)

* Labelling
putexcel set "$dir_reg_out/reg_employmentSelection", ///
	sheet("W1fa-sel") modify

* FI adaptation (2026-08-03, tiinasav): labels now come directly from
* heckman_extract()'s own output (`w1fa_sel_labels', built from e(b)'s
* real coefficient names) instead of the old hand-typed list (which
* referenced PL's own region dummies "PL4 PL5 PL6 PL10" and had to be kept
* in manual sync with the extraction step - see the W1fa wage-block's own
* note above for the fuller rationale).
local var_list `w1fa_sel_labels'

putexcel A1 = "REGRESSOR"
putexcel B1 = "COEFFICIENT"

local i = 1
foreach var in `var_list' {
	local ++i

	putexcel A`i' = "`var'"

}

local i = 2
foreach var in `var_list' {
    local ++i

    if `i' <= 26 {
        local letter = char(64 + `i')  // Convert 1=A, 2=B, ..., 26=Z
        putexcel `letter'1 = "`var'"
    }
    else {
        local first = char(64 + int((`i' - 1) / 26))  // First letter: A-Z
        local second = char(65 + mod((`i' - 1), 26)) // Second letter: A-Z
        putexcel `first'`second'1 = "`var'"  // Correctly places AA-ZZ
    }
}

cap drop lambda


/********************* WAGES: MALE, NO PREV WAGE OBSERVED *********************/

global wage_eqn "lwage_hour dag dagsq i.deh_c4 i.deh_c4#c.dag i.dhe i.drgn1 i.pt real_wage_growth y2020 y2021 `w08_se_x'"
global seln_eqn "i.L1les_c3 dag dagsq i.deh_c4 i.deh_c4#c.dag li.mar li.child i.dhe i.drgn1 y2020 y2021"
local filter = "${W1ma_if_condition} & previouslyWorking == 0 `w08_ca'"

heckman $wage_eqn if ${W1ma_if_condition} `w08_ca', select($seln_eqn) ///
	twostep mills(lambda)
fi08_mills 2 // FI adaptation (2026-11-24, tiinasav): size of the selection correction, for 08B

* Obtain predicted values (log wage) with selection correction
predict pred if `filter', ycond 	// ycond -> include IMR in prediction
replace lwage_hour_hat = pred if `filter'

gen in_sample_mnpw = e(sample)

* Correct bias transforming from log to levels
gen epsilon = rnormal()*e(sigma)

replace pred_hourly_wage = exp(lwage_hour_hat + epsilon) if `filter'

* Save sample for validation
capture quietly save "$dir_reg_data/Male_NPW_sample", replace
if _rc != 0 {
    shell rm "$dir_reg_data/Male_NPW_sample.dta"
    quietly save "$dir_reg_data/Male_NPW_sample", replace
}
cap drop pred epsilon

* FI adaptation (2026-08-02, tiinasav): record W1ma's spec/fit summary - see
* the frame setup note near the top of this file and the equivalent W1fa
* note above (single heckman two-step command covers both selection and
* wage equations, so only one row is logged; e(r2_p)/e(chi2)/e(ll) are not
* populated by heckman twostep, so those fields are left missing).
local diagreg_n      = e(N)
local diagreg_ifcond "${W1ma_if_condition} `w08_ca'"
local diagreg_spec   `"`e(cmdline)'"'
frame diagreg {
    local r = _N + 1
    set obs `r'
    replace process = "W1ma" in `r'
    replace n = `diagreg_n' in `r'
    replace if_condition = `"`diagreg_ifcond'"' in `r'
    replace spec_cmdline = `"`diagreg_spec'"' in `r'
}

* Formatted results
* Clean up matrix of estimates
* Note: Zeros values are eliminated
matrix b = e(b)
matrix V = e(V)

* FI adaptation (2026-08-03, tiinasav): heckman_extract() replacement - see
* the identical W1fa wage-block's own note above for the full rationale.
mata: heckman_extract("lwage_hour mills", "nonzero_b", "var", "w1ma_wage_labels")

putexcel set "$dir_reg_out/reg_wages", sheet("W1ma") modify
putexcel B2 = matrix(nonzero_b'), nformat(number_d2)
putexcel C2 = matrix(var)

* Labelling
putexcel set "$dir_reg_out/reg_wages", sheet("W1ma") modify

* FI adaptation (2026-08-03, tiinasav): labels from heckman_extract() -
* see the W1fa wage-block's own note above for the full rationale.
local var_list `w1ma_wage_labels'

putexcel A1 = "REGRESSOR"
putexcel B1 = "COEFFICIENT"

local i = 1
foreach var in `var_list' {
	local ++i

	putexcel A`i' = "`var'"

}

local i = 2
foreach var in `var_list' {
    local ++i

    if `i' <= 26 {
        local letter = char(64 + `i')  // Convert 1=A, 2=B, ..., 26=Z
        putexcel `letter'1 = "`var'"
    }
    else {
        local first = char(64 + int((`i' - 1) / 26))  // First letter: A-Z
        local second = char(65 + mod((`i' - 1), 26)) // Second letter: A-Z
        putexcel `first'`second'1 = "`var'"  // Correctly places AA-ZZ
    }
}

* Calculate RMSE
cap drop residuals squared_residuals

gen residuals = lwage_hour - lwage_hour_hat
gen squared_residuals = residuals^2

preserve

keep if `filter'
sum squared_residuals `w08_rmse_if'
di "RMSE for Not employed men: " sqrt(r(mean))

putexcel set "$dir_reg_out/reg_RMSE.xlsx", sheet("RMSE") modify
putexcel A3 = ("W1ma") B3 = (sqrt(r(mean)))

* FI adaptation (2026-08-03, tiinasav): capture W1ma's own RMSE into its
* diagreg row - see W1fa's equivalent note above for the full rationale
* (`=_N' follow-up, since W1ma's diagreg row was already appended earlier).
local diagreg_rmse = sqrt(r(mean))
frame diagreg {
    replace rmse = `diagreg_rmse' in `=_N'
}

* FI adaptation (2026-12-10, tiinasav): the histogram of the predicted values is
* drawn by 08B from the saved sample file (pred_hist_FI.do), so a report run
* on its own shows a current figure.

restore

* First stage (selection equation)
* FI adaptation (2026-08-03, tiinasav): heckman_extract() replacement - see
* the identical W1fa-sel block above for the full rationale.
mata: heckman_extract("select", "nonzero_b", "var", "w1ma_sel_labels")

putexcel set "$dir_reg_out/reg_employmentSelection", ///
	sheet("W1ma-sel") modify
putexcel B2 = matrix(nonzero_b'), nformat(number_d2)
putexcel C2 = matrix(var)

* Labelling
putexcel set "$dir_reg_out/reg_employmentSelection", ///
	sheet("W1ma-sel") modify

* FI adaptation (2026-08-03, tiinasav): labels from heckman_extract() - see
* the W1fa-sel block's own note above for the full rationale.
local var_list `w1ma_sel_labels'

putexcel A1 = "REGRESSOR"
putexcel B1 = "COEFFICIENT"

local i = 1
foreach var in `var_list' {
	local ++i

	putexcel A`i' = "`var'"

}

local i = 2
foreach var in `var_list' {
    local ++i

    if `i' <= 26 {
        local letter = char(64 + `i')  // Convert 1=A, 2=B, ..., 26=Z
        putexcel `letter'1 = "`var'"
    }
    else {
        local first = char(64 + int((`i' - 1) / 26))  // First letter: A-Z
        local second = char(65 + mod((`i' - 1), 26)) // Second letter: A-Z
        putexcel `first'`second'1 = "`var'"  // Correctly places AA-ZZ
    }
}

cap drop lambda

*/
/********************** WAGES: FEMALE, PREV WAGE OBSERVED *********************/

global wage_eqn "lwage_hour L1.lwage_hour dag dagsq i.deh_c4 i.deh_c4#c.dag i.dhe i.drgn1 i.pt real_wage_growth y2020 y2021 `w08_se_x'"
global seln_eqn "dag dagsq i.deh_c4 i.deh_c4#c.dag li.mar li.child i.dhe i.drgn1 y2020 y2021"

heckman $wage_eqn if ${W1fb_if_condition} `w08_cb', select($seln_eqn) twostep
fi08_mills 3 // FI adaptation (2026-11-24, tiinasav): size of the selection correction, for 08B

* Internal validation
* Obtain predicted values (log wage) with selection correction
predict pred if ${W1fb_if_condition} `w08_cb', ycond
	// ycond -> include IMR in prediction
replace lwage_hour_hat = pred if ${W1fb_if_condition} `w08_cb'

gen in_sample_fpw = 1 if e(sample) == 1

* Correct bias transforming from log to levels
gen epsilon = rnormal()* e(sigma)

replace pred_hourly_wage = exp(lwage_hour_hat + epsilon) if ${W1fb_if_condition} `w08_cb'


* Save sample for validation
capture quietly save "$dir_reg_data/Female_PW_sample", replace
if _rc != 0 {
    shell rm "$dir_reg_data/Female_PW_sample.dta"
    quietly save "$dir_reg_data/Female_PW_sample", replace
}

cap drop pred epsilon

* FI adaptation (2026-08-02, tiinasav): record W1fb's spec/fit summary - see
* the frame setup note near the top of this file and the equivalent W1fa
* note above (single heckman two-step command covers both selection and
* wage equations, so only one row is logged; e(r2_p)/e(chi2)/e(ll) are not
* populated by heckman twostep, so those fields are left missing).
local diagreg_n      = e(N)
local diagreg_ifcond "${W1fb_if_condition} `w08_cb'"
local diagreg_spec   `"`e(cmdline)'"'
frame diagreg {
    local r = _N + 1
    set obs `r'
    replace process = "W1fb" in `r'
    replace n = `diagreg_n' in `r'
    replace if_condition = `"`diagreg_ifcond'"' in `r'
    replace spec_cmdline = `"`diagreg_spec'"' in `r'
}

* Formatted results
* Clean up matrix of estimates
* Note: Zeros values are eliminated
matrix b = e(b)
matrix V = e(V)

* FI adaptation (2026-08-03, tiinasav): heckman_extract() replacement - see
* the identical W1fa wage-block's own note above for the full rationale.
* (W1fb's wage equation includes an extra L1_log_hourly_wage term vs
* W1fa/W1ma - this needs no special handling, it is simply another
* coefficient tagged with the "lwage_hour" equation name like all the rest.)
mata: heckman_extract("lwage_hour mills", "nonzero_b", "var", "w1fb_wage_labels")

putexcel set "$dir_reg_out/reg_wages", sheet("W1fb") modify
putexcel B2 = matrix(nonzero_b'), nformat(number_d2)
putexcel C2 = matrix(var)

* Labelling
putexcel set "$dir_reg_out/reg_wages", sheet("W1fb") modify

* FI adaptation (2026-08-03, tiinasav): labels from heckman_extract() - see
* the W1fa wage-block's own note above for the full rationale.
local var_list `w1fb_wage_labels'

putexcel A1 = "REGRESSOR"
putexcel B1 = "COEFFICIENT"

local i = 1
foreach var in `var_list' {
	local ++i

	putexcel A`i' = "`var'"

}

local i = 2
foreach var in `var_list' {
    local ++i

    if `i' <= 26 {
        local letter = char(64 + `i')  // Convert 1=A, 2=B, ..., 26=Z
        putexcel `letter'1 = "`var'"
    }
    else {
        local first = char(64 + int((`i' - 1) / 26))  // First letter: A-Z
        local second = char(65 + mod((`i' - 1), 26)) // Second letter: A-Z
        putexcel `first'`second'1 = "`var'"  // Correctly places AA-ZZ
    }
}

* Calculate RMSE
// Note: Sigma reported in the estimated regressions is the standard deviation
//	 		of the residuals (=RMSE assuming residuals are normally distributed)

preserve

keep if ${W1fb_if_condition} `w08_cb'

cap drop residuals squared_residuals
gen residuals = lwage_hour - lwage_hour_hat
gen squared_residuals = residuals^2

sum squared_residuals `w08_rmse_if'
di "RMSE for Employed women: " sqrt(r(mean))

putexcel set "$dir_reg_out/reg_RMSE.xlsx", sheet("RMSE") modify
putexcel A4 = ("W1fb") B4 = (sqrt(r(mean)))

* FI adaptation (2026-08-03, tiinasav): capture W1fb's own RMSE into its
* diagreg row - see W1fa's equivalent note above for the full rationale
* (`=_N' follow-up, since W1fb's diagreg row was already appended earlier).
local diagreg_rmse = sqrt(r(mean))
frame diagreg {
    replace rmse = `diagreg_rmse' in `=_N'
}

* FI adaptation (2026-12-10, tiinasav): the histogram of the predicted values is
* drawn by 08B from the saved sample file (pred_hist_FI.do), so a report run
* on its own shows a current figure.

restore

* First stage (selection equation)
* FI adaptation (2026-08-03, tiinasav): heckman_extract() replacement - see
* the identical W1fa-sel block above for the full rationale.
mata: heckman_extract("select", "nonzero_b", "var", "w1fb_sel_labels")

putexcel set "$dir_reg_out/reg_employmentSelection", ///
	sheet("W1fb-sel") modify
putexcel B2 = matrix(nonzero_b'), nformat(number_d2)
putexcel C2 = matrix(var)

* Labelling
putexcel set "$dir_reg_out/reg_employmentSelection", ///
	sheet("W1fb-sel") modify

* FI adaptation (2026-08-03, tiinasav): labels from heckman_extract() - see
* the W1fa-sel block's own note above for the full rationale.
local var_list `w1fb_sel_labels'

putexcel A1 = "REGRESSOR"
putexcel B1 = "COEFFICIENT"

local i = 1
foreach var in `var_list' {
	local ++i

	putexcel A`i' = "`var'"

}

local i = 2
foreach var in `var_list' {
    local ++i

    if `i' <= 26 {
        local letter = char(64 + `i')  // Convert 1=A, 2=B, ..., 26=Z
        putexcel `letter'1 = "`var'"
    }
    else {
        local first = char(64 + int((`i' - 1) / 26))  // First letter: A-Z
        local second = char(65 + mod((`i' - 1), 26)) // Second letter: A-Z
        putexcel `first'`second'1 = "`var'"  // Correctly places AA-ZZ
    }
}

cap drop lambda


/*********************** WAGES: MEN, PREV WAGE OBSERVED ***********************/
/*
NOTE: Explored using log age due to signs of age and age squared, but in
age validaition there is very little difference - main contrast among those
age > 65.
*/


global wage_eqn "lwage_hour L1.lwage_hour dag dagsq i.deh_c4 i.deh_c4#c.dag i.dhe i.drgn1 i.pt real_wage_growth y2020 y2021 `w08_se_x'"
global seln_eqn "dag dagsq i.deh_c4 i.deh_c4#c.dag li.mar li.child i.dhe i.drgn1 y2020 y2021"
*/
/*
gen ldag = ln(dag)

global wage_eqn "lwage_hour L1.lwage_hour ldag i.deh_c4 i.deh_c4#c.ldag i.dhe i.drgn1 i.pt real_wage_growth y2020 y2021"
global seln_eqn "ldag i.deh_c4 i.deh_c4#c.ldag i.mar i.child i.dhe i.drgn1 y2020 y2021"
*/


heckman $wage_eqn if ${W1mb_if_condition} `w08_cb', select($seln_eqn) twostep
fi08_mills 4 // FI adaptation (2026-11-24, tiinasav): size of the selection correction, for 08B


* Obtain predicted values (log wage) with selection correction
predict pred if ${W1mb_if_condition} `w08_cb', ycond
	// ycond -> include IMR in prediction
replace lwage_hour_hat = pred if ${W1mb_if_condition} `w08_cb'

gen in_sample_mpw = e(sample)


* Correct bias transforming from log to levels
gen epsilon = rnormal()*e(sigma)

replace pred_hourly_wage = exp(lwage_hour_hat + epsilon) if ${W1mb_if_condition} `w08_cb'

gen pred_level_noshock = exp(lwage_hour_hat)


* Save sample for validation
capture quietly save "$dir_reg_data/Male_PW_sample", replace
if _rc != 0 {
    shell rm "$dir_reg_data/Male_PW_sample.dta"
    quietly save "$dir_reg_data/Male_PW_sample", replace
}

cap drop pred epsilon

* FI adaptation (2026-08-02, tiinasav): record W1mb's spec/fit summary - see
* the frame setup note near the top of this file and the equivalent W1fa
* note above (single heckman two-step command covers both selection and
* wage equations, so only one row is logged; e(r2_p)/e(chi2)/e(ll) are not
* populated by heckman twostep, so those fields are left missing).
local diagreg_n      = e(N)
local diagreg_ifcond "${W1mb_if_condition} `w08_cb'"
local diagreg_spec   `"`e(cmdline)'"'
frame diagreg {
    local r = _N + 1
    set obs `r'
    replace process = "W1mb" in `r'
    replace n = `diagreg_n' in `r'
    replace if_condition = `"`diagreg_ifcond'"' in `r'
    replace spec_cmdline = `"`diagreg_spec'"' in `r'
}

* Formatted results (almost)
* Note: Zeros values are eliminated
matrix b = e(b)
matrix V = e(V)

* FI adaptation (2026-08-03, tiinasav): heckman_extract() replacement - see
* the identical W1fa wage-block's own note above for the full rationale.
mata: heckman_extract("lwage_hour mills", "nonzero_b", "var", "w1mb_wage_labels")

putexcel set "$dir_reg_out/reg_wages", sheet("W1mb") modify
putexcel B2 = matrix(nonzero_b'), nformat(number_d2)
putexcel C2 = matrix(var)

* Labelling
putexcel set "$dir_reg_out/reg_wages", sheet("W1mb") modify

* FI adaptation (2026-08-03, tiinasav): labels from heckman_extract() - see
* the W1fa wage-block's own note above for the full rationale.
local var_list `w1mb_wage_labels'

putexcel A1 = "REGRESSOR"
putexcel B1 = "COEFFICIENT"

local i = 1
foreach var in `var_list' {
	local ++i

	putexcel A`i' = "`var'"

}

local i = 2
foreach var in `var_list' {
    local ++i

    if `i' <= 26 {
        local letter = char(64 + `i')  // Convert 1=A, 2=B, ..., 26=Z
        putexcel `letter'1 = "`var'"
    }
    else {
        local first = char(64 + int((`i' - 1) / 26))  // First letter: A-Z
        local second = char(65 + mod((`i' - 1), 26)) // Second letter: A-Z
        putexcel `first'`second'1 = "`var'"  // Correctly places AA-ZZ
    }
}

* Calculate RMSE
// Note: Sigma reported in the estimated regressions is the standard deviation
//	 		of the residuals (=RMSE assuming residuals are normally distributed)
cap drop residuals squared_residuals
gen residuals = lwage_hour - lwage_hour_hat
gen squared_residuals = residuals^2

preserve

keep if ${W1mb_if_condition} `w08_cb'
sum squared_residuals `w08_rmse_if'
di "RMSE for Employed men: " sqrt(r(mean))

putexcel set "$dir_reg_out/reg_RMSE.xlsx", sheet("RMSE") modify
putexcel A5 = ("W1mb") B5 = (sqrt(r(mean)))

* FI adaptation (2026-08-03, tiinasav): capture W1mb's own RMSE into its
* diagreg row - see W1fa's equivalent note above for the full rationale
* (`=_N' follow-up, since W1mb's diagreg row was already appended earlier).
local diagreg_rmse = sqrt(r(mean))
frame diagreg {
    replace rmse = `diagreg_rmse' in `=_N'
}

* FI adaptation (2026-12-10, tiinasav): the histogram of the predicted values is
* drawn by 08B from the saved sample file (pred_hist_FI.do), so a report run
* on its own shows a current figure.

restore

* First stage (selection equation)
* FI adaptation (2026-08-03, tiinasav): heckman_extract() replacement - see
* the identical W1fa-sel block above for the full rationale.
mata: heckman_extract("select", "nonzero_b", "var", "w1mb_sel_labels")

putexcel set "$dir_reg_out/reg_employmentSelection", ///
	sheet("W1mb-sel") modify
putexcel B2 = matrix(nonzero_b'), nformat(number_d2)
putexcel C2 = matrix(var)

* Labelling
putexcel set "$dir_reg_out/reg_employmentSelection", ///
	sheet("W1mb-sel") modify

* FI adaptation (2026-08-03, tiinasav): labels from heckman_extract() - see
* the W1fa-sel block's own note above for the full rationale.
local var_list `w1mb_sel_labels'

putexcel A1 = "REGRESSOR"
putexcel B1 = "COEFFICIENT"

local i = 1
foreach var in `var_list' {
	local ++i

	putexcel A`i' = "`var'"

}

local i = 2
foreach var in `var_list' {
    local ++i

    if `i' <= 26 {
        local letter = char(64 + `i')  // Convert 1=A, 2=B, ..., 26=Z
        putexcel `letter'1 = "`var'"
    }
    else {
        local first = char(64 + int((`i' - 1) / 26))  // First letter: A-Z
        local second = char(65 + mod((`i' - 1), 26)) // Second letter: A-Z
        putexcel `first'`second'1 = "`var'"  // Correctly places AA-ZZ
    }
}

cap drop lambda


/*
* Analyse all

analyseFit "esample == 1"
analyseFit "esample == 1 & dgn == 0"	// women
analyseFit "esample == 1 & dgn == 1"	// men


* Analyse fit per year:
forvalues year = 11/23 {
	di "Current year: `year'"
	analyseFit2 "esample == 1 & stm == `year'" "nocorr" "Year 20`year' all obs prv emp" "all_`year'_graph.png"
	analyseFit2 "esample == 1 & dgn == 0 & stm == `year'" "nocorr" "Year 20`year' women prv emp"	"women_`year'_graph.png"  // women
	analyseFit2 "esample == 1 & dgn == 1 & stm == `year'" "nocorr" "Year 20`year' men prv emp" "men_`year'_graph.png"	// men
	analyseFit2 "esample == 1 & dgn == 1 & deh_c3 == 1 & stm == `year'" "nocorr" "Year 20`year' men prv emp high ed" "men_highed_`year'_graph.png"	// men
}
*/

* FI adaptation (2026-11-24, tiinasav): no PL counterpart. Data for the
* external validation section of 08B (user request 2026-11-24): the observed
* and the predicted hourly wage of the employed in the four estimation
* samples (wage observed, hours above 0), weighted by dwt when the panel has
* it. pred_hourly_wage is exp(prediction + a normal draw with the equation's
* sigma), the way Java adds its random term; read before the fill-in below.
* (1) diag_08_extval_level_FI.dta: by sex and hours class (fi_hrs_cat_cutoffs:
*     1-34 / 35-40 / 41+), p10 and median in the euros of ls_wage_ref_year
*     (the year of 00A's StatFin 15ax figures), from the income years that
*     have an earnings level index ati_YYYY: wage (2015 prices) x cpi_YYYY /
*     100 x ati_ref / ati_YYYY.
* (2) diag_08_extval_year_FI.dta: by income year (stm) and sex, median and
*     mean in 2015 prices, with Statistics Finland's average wage income
*     avg_wage_YYYY (StatFin 11py) as the external series of the yearly
*     trend.
* FI adaptation (2026-11-25, tiinasav): avg_wage_YYYY is no longer divided
* by cpi_YYYY. StatFin 11py's own note says its euro figures are "in the value
* of the latest statistical year (in real terms)", so the series is real
* already, and deflating it again made it fall too steeply where inflation
* was high (2022-2023). Only its index (base year = 100) is shown, so the
* money year does not matter.
* The data in memory is preserved; nothing here changes the estimates.
preserve
    gen byte ev_s = (in_sample_fnpw == 1 | in_sample_mnpw == 1 | in_sample_fpw == 1 | in_sample_mpw == 1) & !missing(wage_hour) & hours > 0 & !missing(hours) & !missing(pred_hourly_wage)
    quietly keep if ev_s == 1
    local ev_c1 : word 1 of ${fi_hrs_cat_cutoffs}
    local ev_c2 : word 2 of ${fi_hrs_cat_cutoffs}
    gen byte hcat = cond(hours <= `ev_c1', 1, cond(hours <= `ev_c2', 2, 3))
    gen int year = 2000 + stm
    capture confirm variable dwt
    if _rc == 0 gen double ev_w = dwt
    else gen double ev_w = 1
    quietly drop if missing(ev_w) | ev_w <= 0
    gen byte one = 1
    keep year dgn hcat wage_hour pred_hourly_wage ev_w one
    tempfile ev_base ev_y ev_l ev_lb
    quietly save `ev_base'

    * (2) by year and sex, 2015 prices
    collapse (p50) o_p50 = wage_hour p_p50 = pred_hourly_wage (mean) o_mean = wage_hour p_mean = pred_hourly_wage (rawsum) n = one [aw = ev_w], by(year dgn)
    quietly save `ev_y'
    use `ev_base', clear
    collapse (p50) o_p50 = wage_hour p_p50 = pred_hourly_wage (mean) o_mean = wage_hour p_mean = pred_hourly_wage (rawsum) n = one [aw = ev_w], by(year)
    gen byte dgn = 9
    quietly append using `ev_y'
    gen double ext_real = .
    quietly levelsof year, local(ev_years)
    foreach y of local ev_years {
        if "${avg_wage_`y'}" != "" quietly replace ext_real = ${avg_wage_`y'} if year == `y'
    }
    label var ext_real "StatFin 11py average wage income, EUR a month, real (latest year's money)"
    gen str11 run_date = "`c(current_date)'"
    capture quietly save "$dir_reg_data/diag_08_extval_year_FI.dta", replace
    if _rc != 0 {
        shell rm "$dir_reg_data/diag_08_extval_year_FI.dta"
        quietly save "$dir_reg_data/diag_08_extval_year_FI.dta", replace
    }

    * (1) by sex and hours class, euros of ls_wage_ref_year
    use `ev_base', clear
    local ev_ref "${ls_wage_ref_year}"
    gen double o_ref = .
    gen double p_ref = .
    local ev_used ""
    if "`ev_ref'" != "" & "${ati_`ev_ref'}" != "" {
        quietly levelsof year, local(ev_years)
        foreach y of local ev_years {
            if "${ati_`y'}" != "" & "${cpi_`y'}" != "" {
                quietly replace o_ref = wage_hour * (${cpi_`y'} / 100) * (${ati_`ev_ref'} / ${ati_`y'}) if year == `y'
                quietly replace p_ref = pred_hourly_wage * (${cpi_`y'} / 100) * (${ati_`ev_ref'} / ${ati_`y'}) if year == `y'
                local ev_used "`ev_used' `y'"
            }
        }
    }
    quietly keep if !missing(o_ref, p_ref)
    if _N > 0 {
        quietly save `ev_lb'
        collapse (p10) o_p10 = o_ref p_p10 = p_ref (p50) o_p50 = o_ref p_p50 = p_ref (rawsum) n = one [aw = ev_w], by(dgn hcat)
        quietly save `ev_l'
        use `ev_lb', clear
        collapse (p10) o_p10 = o_ref p_p10 = p_ref (p50) o_p50 = o_ref p_p50 = p_ref (rawsum) n = one [aw = ev_w], by(hcat)
        gen byte dgn = 9
        quietly append using `ev_l'
        quietly save `ev_l', replace
        use `ev_lb', clear
        collapse (p10) o_p10 = o_ref p_p10 = p_ref (p50) o_p50 = o_ref p_p50 = p_ref (rawsum) n = one [aw = ev_w], by(dgn)
        gen byte hcat = 9
        quietly append using `ev_l'
        quietly save `ev_l', replace
        use `ev_lb', clear
        collapse (p10) o_p10 = o_ref p_p10 = p_ref (p50) o_p50 = o_ref p_p50 = p_ref (rawsum) n = one [aw = ev_w]
        gen byte dgn = 9
        gen byte hcat = 9
        quietly append using `ev_l'
        gen str40 years = trim("`ev_used'")
        gen int ref_year = `ev_ref'
        gen str11 run_date = "`c(current_date)'"
        capture quietly save "$dir_reg_data/diag_08_extval_level_FI.dta", replace
        if _rc != 0 {
            shell rm "$dir_reg_data/diag_08_extval_level_FI.dta"
            quietly save "$dir_reg_data/diag_08_extval_level_FI.dta", replace
        }
    }
    else display as text "08: external validation by hours class skipped - no income year with both cpi_YYYY and ati_YYYY, or ls_wage_ref_year or its ati_YYYY not set (00A)."
restore

* Save for use in the do file estimating non-employment income

// use predicted wage for all
// use the observed wage for those that are working today and not in any
//	estimation sample above (first observation for an individual)

replace pred_hourly_wage = exp(lwage_hour) if missing(pred_hourly_wage)
// this need the propose to use in the pension estimation and matching
// parameters

// WHAT IS THIS?

/*
replace les_c3 = orig_les_c3
drop orig_les_c3
*/

capture quietly save "$dir_reg_data/${country}-_pooled_ipop2.dta", replace
if _rc != 0 {
    shell rm "$dir_reg_data/${country}-_pooled_ipop2.dta"
    quietly save "$dir_reg_data/${country}-_pooled_ipop2.dta", replace
}

* FI adaptation (2026-08-02, tiinasav): save the accumulated W1fa/W1ma/W1fb/
* W1mb spec/fit summary for 11B_regression_summary_FI.do to read - ordinary
* capture+shell rm+retry save (see CLAUDE.md), not postfile/postclose.
capture frame diagreg: quietly save "$dir_reg_data/diag_08_regression_summary_FI.dta", replace
if _rc != 0 {
    shell rm "$dir_reg_data/diag_08_regression_summary_FI.dta"
    frame diagreg: quietly save "$dir_reg_data/diag_08_regression_summary_FI.dta", replace
}


* FI adaptation (2026-11-24, tiinasav): the selection correction of the four
* equations (fi08_mills, above), for 08B's Mills section.
preserve
    clear
    capture confirm matrix fi08_mills_m
    if _rc == 0 {
        matrix colnames fi08_mills_m = row lam se_lam rho sigma n_sel n_nonsel imr_sel imr_non eff_sel eff_non
        quietly svmat double fi08_mills_m, names(col)
        gen str4 model = word("W1fa W1ma W1fb W1mb", row)
        gen str11 run_date = "`c(current_date)'"
        capture quietly save "$dir_reg_data/diag_08_mills_FI.dta", replace
        if _rc != 0 {
            shell rm "$dir_reg_data/diag_08_mills_FI.dta"
            quietly save "$dir_reg_data/diag_08_mills_FI.dta", replace
        }
    }
restore

capture log close

* FI adaptation (2026-08-03, tiinasav): auto-generate this script's own
* summary report at the end of every run, same invocation pattern as
* 01_reg_education_FI.do calling 01B_reg_education_summary_FI.do at its own
* end. 08B is also standalone-runnable on its own (see its own
* CONFIGURATION section).
* FI adaptation (2026-09-25, tiinasav): run time of this script so far, shown
* in 08B_reg_wages_summary_FI.do's report.
global rt_secs_re08 ""
if "${rt_start_re08}" != "" global rt_secs_re08 = round((clock("`c(current_date)' `c(current_time)'", "DMYhms") - ${rt_start_re08}) / 1000)
// FI adaptation (2026-12-10, tiinasav): the year-by-year fit diagnostic
// for W1fa W1ma W1fb W1mb is run by 08B itself (diag_year_fit_FI.do), so a
// summary run on its own shows a current result.
do "$dir_scripts/08B_reg_wages_summary_FI.do"
