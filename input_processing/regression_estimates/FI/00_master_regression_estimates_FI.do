/*******************************************************************************
* PROJECT:              SimPaths EU
* DO-FILE NAME:         00_master_regression_estimates_FI.do
* DESCRIPTION:          Main do-file to estimate the behavioural regression
* 						parameters for SimPathsFI (education, leaving the
* 						parental home, partnership, fertility, health, home
* 						ownership, retirement, wages, income, and the
* 						parametric partner-matching process) using EU-SILC.
* COUNTRY:              Finland
* DATA:         	    GESIS - EU SILC
* AUTHORS: 				Daria Popova, Justin van de Ven, Ashley Burdett,
* 						Aleksandra Kolndrekaj, Tiina Sävilammi
* LAST UPDATE:          November 2026 TS
********************************************************************************
* NOTES:
* 		FI adaptation (2026-08-01, tiinasav): copied from PL's original
* 		(input_processing/regression_estimates/PL/00_master_regression_estimates_PL.do),
* 		renamed to this pipeline's _FI convention. Directory globals below
* 		follow the same absolute-path convention already established in
* 		data_construction/FI/00_master_data_set_construction_FI.do (this
* 		user's own mounted filesystem), rather than PL's original personal
* 		Box-storage paths, which don't exist in this environment.
*
* 		RESOLVED (2026-08-01, tiinasav): every one of 01-09 below loads a
* 		common input dataset via "$dir_input_data/${country}_pooled_ipop.dta".
* 		This was initially left as an unset placeholder (PL's original
* 		pointed $dir_input_data at a legacy "initial_populations" pipeline
* 		that doesn't exist in this repo), but the user pointed out that
* 		PL's own data_construction/PL/05_drop_hholds_slice_and_refactoring_PL.do
* 		saves that exact file itself (line ~122: "save
* 		"$dir_reg_data/${country}_pooled_ipop.dta", replace" - the pooled panel,
* 		missing-value households dropped, weights rescaled to the true
* 		population, saved right before the per-year slicing loop). FI's own
* 		already-adapted data_construction/FI/05_drop_hholds_slice_and_refactoring_FI.do
* 		saves the identical file, to the identical name, in its own
* 		$dir_reg_data (see that file's OUTPUT header note and its "capture
* 		quietly save "$dir_reg_data/${country}_pooled_ipop.dta", replace" call).
* 		So dir_input_data below is simply data_construction/FI's own
* 		$dir_reg_data - no new pipeline or guessed mapping needed. The previous
* 		per-file hard-stop guards (in 01-09) have been removed accordingly.
*******************************************************************************/

* Stata packages to install
/*
ssc install fre
ssc install tsspell
ssc install carryforward
ssc install outreg2
ssc install gologit2
*/

* FI adaptation (2026-11-04, tiinasav): the session settings (set more off,
* set type double, set maxvar 30000, set matsize 1000) and the
* required-globals check below moved into 00A_master_conditions_FI.do as the
* program re_setup, at the user's request; called in the DIRECTORIES
* section. "clear all" is no longer run here: it would drop re_setup, which
* 00A defines (re_setup clears the data itself). "macro drop _all" stays
* removed (2026-08-25: it would wipe the globals of 00A).


/*******************************************************************************
* DIRECTORIES
*******************************************************************************/

* FI adaptation (2026-08-31, tiinasav): dir_scripts/dir_reg_out/dir_reg_data/
* dir_reg_log/dir_raw_results/dir_input_data/dir_input_cc (and their mkdir
* calls) moved into 00A_master_conditions_FI.do, at the user's request -
* eliminates the dir_do/dir_log name collision this file used to create
* every time it ran: 00A_master_conditions_FI.do (shared with
* data_construction/FI, run manually before this master per the
* 2026-08-25 note that used to sit here) sets its OWN dir_do/dir_log for
* data_construction/FI's purposes; this file used to overwrite those same
* two names with its own, different values right after. Whichever ran
* LAST in a given Stata session silently won, leaving the OTHER
* pipeline's dir_do/dir_log pointing at the wrong folder for the rest of
* the session - a real run hit exactly this (see CHANGES_TO_CODE.md
* entries 280-281 for the full incident and the "FI/FI" doubled-path bug
* entry 280 also fixed along the way). dir_do is now dir_reg_out in
* 00A (data_construction/FI keeps its own dir_do, untouched, unrenamed);
* dir_log is now dir_reg_log for the same reason. All $dir_do/$dir_log
* references across this pipeline's own .do files were updated to the new
* names in the same change (284 occurrences across 26 files, confirmed by
* grep). This file now only VERIFIES 00A has set everything it needs,
* rather than defining any of it itself.
// FI adaptation (2026-11-04, tiinasav): the check (and the session
// settings) is now 00A's program re_setup; its list of required globals is
// 00A's re_required_globals.
re_setup


/*******************************************************************************
* DEFINE PARAMETERS & PROCESS IF CONDITIONS
*******************************************************************************/

* FI adaptation (2026-08-31, tiinasav): this section now starts directly
* with 00C/00D - the directory globals it used to define here have moved
* into 00A_master_conditions_FI.do (see the required-globals check above).

* FI adaptation (2026-08-01, tiinasav): PL's own master never had to build
* time_series_factor.xlsx (that legacy pipeline hand-maintained it) - here it
* must run before 08_reg_wages_FI.do, which imports its wage_growth sheet.
* Only needs 00A's globals, not any other script's output, so it can run
* immediately after 00A and before 01-10.
do "${dir_work}/00C_generate_time_series_factor_FI.do"

* FI adaptation (2026-08-02, tiinasav): a real run of 04_reg_fertility_FI.do
* failed on "projections_fertility.xlsx not found" - unlike EL/HU/IT/PL, no
* such file existed yet for FI anywhere in the repo. Builds
* input/FI/projections_fertility.xlsx - mirroring 00C's own approach - only
* needs 00A's globals, so it can run immediately after 00C and before 01-10.
* FI adaptation (2026-11-27, tiinasav): the rate now comes from
* input/FI/align_popProjections.xlsx (births per 1000 women aged 18-49),
* not from the tfr_YYYY globals.
do "${dir_work}/00D_generate_projections_fertility_FI.do"


/*******************************************************************************
* EXECUTE FILES
*******************************************************************************/

* FI adaptation (2026-08-03, tiinasav): the old single monolithic
* 11B_regression_summary_FI.do (re-run after every one of 01-09 below) has
* been replaced, at the user's request, with one standalone summary script
* per regression script (01B-10B), each of which is now called
* automatically at the very end of its own parent script (see e.g.
* 01_reg_education_FI.do's own trailing "do 01B_reg_education_summary_FI.do"
* call) and each of which refreshes the shared tabbed index.html in turn
* (regression_estimates/FI/index_FI.do) - so no separate summary call is
* needed here at all; every one of 01-10 already regenerates its own
* report (and the shared index) as part of running.

do "$dir_scripts/01_reg_education_${country}.do"

* FI adaptation (2026-09-15, tiinasav): the "Year_transformed" per-equation
* rename that used to run here as a separate script
* (99_rename_reg_education_year_transformed_FI.do) now lives at the end of
* 01_reg_education_FI.do itself, so it cannot be separated from the file it
* fixes. Nothing to call from here any more; see that script's own
* "RENAME Year_transformed PER EQUATION" block for what it does and why.

do "$dir_scripts/02_reg_leave_parental_home_${country}.do"

do "$dir_scripts/03_reg_partnership_${country}.do"

do "$dir_scripts/04_reg_fertility_${country}.do"

do "$dir_scripts/05_reg_health_${country}.do"

do "$dir_scripts/06_reg_home_ownership_${country}.do"

do "$dir_scripts/07_reg_retirement_${country}.do"

* FI adaptation (2026-09-15, tiinasav): as with 01 above, R1a/R1b's own
* "Year_transformed" rename now lives at the end of 07_reg_retirement_FI.do
* rather than in a separate script called from here.

do "$dir_scripts/08_reg_wages_${country}.do"

do "$dir_scripts/09_reg_income_${country}.do"

do "$dir_scripts/10_parametric_matching_process_${country}.do"

* FI adaptation (2026-09-30, tiinasav): the labour supply utility model
* (regression 11) is estimated by the labour supply pipeline,
* input_processing/labour_supply/do-files_FI/FI master-elast.do, which is
* run separately (it runs EUROMOD for every hours alternative and takes
* hours) and writes its report with 11B_reg_labour_supply_summary_FI.do.
* The old 11_reg_labour_supply_FI.do, called here until now inside
* "capture noisily", was removed at the user's request. Calling the new
* pipeline from here belongs to deployment, the step after roadmap row 15
* (labour_supply/README.md).

* FI adaptation (2026-10-20, tiinasav): wellbeing models ported from UK
* SimPaths (numbered 12-14 because 11 is labour supply here). 13 must run
* after 08/09, which recreate reg_RMSE.xlsx; 13 adds its DLS rows to it.
* 14 is an experiment and does not change the deployed H1. Each script
* writes its own report (12B-14B) and refreshes index.html.
do "$dir_scripts/12_reg_financial_distress_${country}.do"

do "$dir_scripts/13_reg_health_wellbeing_${country}.do"

do "$dir_scripts/14_reg_health_h1_exposures_${country}.do"

/*******************************************************************************
* MANUAL STEP STILL REQUIRED: copy $dir_reg_out's reg_*.xlsx files into input/FI/
*
* FI adaptation (2026-08-05, tiinasav): the ten scripts above write their
* own coefficient workbooks directly into $dir_reg_out, using the SAME bare
* filenames Parameters.java's resolveCountryFile() expects at runtime -
* e.g. reg_health.xlsx, reg_education.xlsx, no "_${country}" suffix.
* (Previously, before this same-day change, each file carried a
* "_${country}" suffix, which meant deploying a fresh run meant renaming
* ten files by hand, one at a time.) SimPaths itself still never reads
* from $dir_reg_out - at runtime it resolves each file via
* Parameters.java's resolveCountryFile(country, fileName), which reads
* input/<country>/<fileName>, a completely different directory
* ($dir_input_cc above). Because the filenames already match exactly, the
* one remaining manual step is a plain copy, no renaming:
*
*     cp $dir_reg_out/reg_*.xlsx $dir_input_cc/
*
* ($dir_input_cc, i.e. input/FI/, does not exist yet in this repo -
* create it first if it isn't already there.) Nothing in this pipeline
* runs that copy automatically - it still has to be done by hand (or
* with a short script written for this purpose) before a SimPaths run
* can pick up freshly re-estimated parameters.
*
* FI adaptation (2026-08-06, tiinasav): this directory itself moved, at
* the user's request - it is now regression_estimates/FI/${country}/ (an
* extra per-country subfolder under this same regression_estimates/FI/
* code folder, empty on a fresh checkout), NOT regression_estimates/FI/
* itself. The reg_*.xlsx FILENAMES were already unaffected by this move
* (still bare, per the paragraph above) - only the FOLDER they land in
* changed. FI adaptation (2026-08-31, tiinasav): this global was
* dir_do until this same day, when it was renamed to dir_reg_out and
* moved into 00A_master_conditions_FI.do (see the required-globals check
* near the top of this file) - the cp command above already reads the new
* name so it still resolves correctly with no further edit needed here.
*
* Not FI-specific: every other country (input/PL/, input/EL/, input/HU/,
* input/IT/) already has its own bare-named copies of these same files
* checked into the repo - meaning an equivalent copy step was already
* done once for each of them (by hand, outside this repo's own scripts;
* no do-file anywhere automates it for any country).
*******************************************************************************/
