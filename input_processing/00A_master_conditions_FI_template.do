/*******************************************************************************
* PROJECT:             	SimPaths EU
* DO-FILE NAME:        	00A_master_conditions_FI_template.do (your copy:
* 						00A_master_conditions_FI.do)
* DESCRIPTION:         	Sets out the assumptions and conditions imposed in the 
* 						creation of the unique dataset and the if conditions 
* 						imposed when estimating the processes for SimPaths.  
********************************************************************************
* COUNTRY:              FI
* AUTHORS: 				Tiina Sävilammi
* LAST UPDATE:          December 2026 TS
********************************************************************************
* TEMPLATE - HOW TO USE (user decision 2026-12-23)
*
*   1. Copy this file to 00A_master_conditions_FI.do in the same folder:
*      remove "_template" from the name of the copy, before you run it.
*      Keep the template itself: git would see a renamed template as deleted.
*   2. In the copy, replace the example paths under YOUR OWN PATHS (right
*      below this header) with your own folders. Run the copy, never the
*      template: the template stops with an error.
*   3. The copy is in .gitignore and is never committed. The template is
*      committed, so never write your own paths into it.
*   4. The copy does not change when the template does. After a git pull
*      that changes the template, copy it again and write your paths again.
********************************************************************************
*   -----------------------------------------------------------------------
*    Assumptions imposed to align the SILC data with simulation rules:
*   -----------------------------------------------------------------------
*
*   - Retirement:
*       - Treated as an absorbing state
*       - Must retire by a specified maximum age
*       - Cannot retire before a specified minimum age
*
*   - Education:
*       - Leave education no earlier than a specified minimum age
*       - Must leave the initial education spell by a specified maximum age
*       - Cannot return to education after retirement
*
*   - Work:
*       - Can work from a specified minimum age
*       - Activity status and hours of work populated consistently:
*           → Assume not working if report hours = 0 
*           → Assume hours = 0 if not working
* 		- If missing partial information, don't assume the missing is 0 and 
* 			impute (hot-deck)
*
*   - Leaving the parental home:
*       - Can leave from a specified minimum age
* 		- Become the effective head of hh even when living with parents when 
* 			paretns retire or reach state retirment age
*
*   - Home ownership:
*       - Can own a home from a specified minimum age
*
*   - Partnership formation:
*       - Can form a partnership from a specified minimum age
*
*   - Disability:
*       - Treated as a subsample of the not-employed population
*
*   The relevant age thresholds are defined in globals defined in "DEFINE 
* 	PARAMETERS" section below. 
* 	Throughout also construct relevant flags and produce a log file 
* 	"flag_descriptives.xlsx" to see the extent of the adjustments to the raw 
* 	data. 
*
*   -----------------------------------------------------------------------
*    Additional notes on implementation: 
*   -----------------------------------------------------------------------
*
*   - Impute health score (generalized ordered logit model).
*   - Constructing age is not straight forward as not directly reported in the 
* 	  data, therefore: 
*       → Use interview age (RX010) where available
*       → Otherwise use age at end of interview year (PX020). This results in 
* 			upward bias of age.
*   - Set education = 0 (na) while in initial education spell. 
*
*   -----------------------------------------------------------------------
*   Remaining disparities between initial populations and simulation rules:
*   -----------------------------------------------------------------------
*
*   - Ages at which females can have a child. [Be informed by the sample?]
*	  Permit teenage mothers in this script (deal with in 03_ )
*   - A few higher/older education spells (30+) that last multiple years 
*     in the simulation can only return to education for single year spells. 
* 	- Number of children vars (all ages or 0-2) don't account for feasibility 
* 		of age at birth of the mother. 
*
*******************************************************************************/


/*******************************************************************************
* YOUR OWN PATHS
*******************************************************************************/

* FI adaptation (2026-12-23, tiinasav): the machine-specific paths are set
* here, in your own copy of this template (see HOW TO USE above). The values
* below are examples: replace them in the copy. Use forward slashes, also on
* Windows (e.g. C:/Users/<name>/SimPathsFI), and no slash at the end. R and
* Python read the same folders from environment variables (README.md, "Your
* own paths").

* This repository's folder, the one that holds input/ and input_processing/.
* 00A sets dir_work to <this folder>/input_processing and dir_input_cc to
* <this folder>/input/<country>; 00C and 00D set dir_input_cc the same way.
global path_repo_FI       "/path/to/SimPathsFI"

* Working folder outside the repository (dir_ind, as in PL's master files).
* The EU-SILC panel is built in its subfolder eusilc_panel:
* eusilcpanel_loop.do writes MasterD/H/R/P.dta there, and 00A sets
* dir_long_eusilc to it.
global dir_ind            "/path/to/stata_work"

* EU-SILC longitudinal release as delivered by Eurostat, with the CSV files
* in <country>/<year>/. Read only: no script writes there.
global path_eusilc_csv_FI "/path/to/EU-SILC_release"

* Folder of Eurostat's population totals (demo_pjan).
* process_total_population_csv.do reads
* eurostat_totalpopulation_by_country.tsv there and saves
* totalpopulation_2006_2024.dta there; eusilcpanel_loop.do reads the .dta.
* A copy of the TSV is in the repository, in
* input_processing/source_data_external/eurostat_total_population/.
global path_totalpop_FI   "/path/to/total_population"

* EUROMOD, for the labour supply pipeline (PL's global names). em_python: a
* Python with the euromod package. em_models: the EUROMOD model folder, the
* parent of XMLParam/. See EUROMOD_FI.md.
global em_python          "/path/to/python"
global em_models          "/path/to/EUROMOD_model"


/*******************************************************************************
* DEFINE DIRECTORIES
*******************************************************************************/

* FI adaptation (2026-08-25, tiinasav): moved here from
* data_construction/FI/00_master_data_set_construction_FI.do, at the
* user's request - the goal is that every country-specific value lives
* in ONE place (this file) or in the input/<CC>/ Excel files, rather than
* split across each pipeline's own master script. This also lets
* lightweight standalone scripts (e.g. data_construction/FI/index_FI.do)
* get everything they need from a single "do 00A_master_conditions_FI.do",
* instead of needing the full (expensive) 00_master_data_set_construction_FI.do
* run just for path globals.
*
* FI adaptation (2026-08-25, tiinasav): superseded the moment above
* landed - moving dir_work INTO this file meant NEITHER master script
* could use ${dir_work} to locate this file any more (a hardcoded literal
* path was tried briefly in both, then removed again). At the user's
* explicit request, this file is now REQUIRED TO BE RUN MANUALLY, FIRST,
* before EITHER master script (data_construction/FI's own
* 00_master_data_set_construction_FI.do and regression_estimates/FI's own
* 00_master_regression_estimates_FI.do) - neither one calls this file via
* a "do" any more; each instead checks dir_work/country are already set
* and stops with a clear error naming this file if not. This is exactly
* what the goal of moving dir_work here in the first place was for: no
* hardcoded, user/machine-specific path to this file needs to live in any
* 00-master file at all.
*
* FI adaptation (2026-08-26, tiinasav): dir_ind/dir_long_eusilc moved here
* too, superseding the "deliberately NOT moved" note above - that
* reasoning turned out to be wrong. A grep scoped to
* 00_master_data_set_construction_FI.do's own text found no other
* REFERENCE to dir_long_eusilc within that one file, but missed that
* 02B_panel_summary_FI.do - a separate file, reached only via
* 00_master_data_set_construction_FI.do's own do-chain through
* 02_create_variables_FI.do's tail call - reads ${dir_long_eusilc}
* directly (its own "masters_path" local). Running 00A manually then
* 02_create_variables_FI.do directly (the documented, established
* workflow for this pipeline) left dir_long_eusilc unset, and
* 02B_panel_summary_FI.do's own `use "`masters_path'/MasterR.dta"` failed
* with a generic "file /MasterR.dta not found" (masters_path resolved to
* an empty string) instead of a clear, named error - real bug hit by the
* user. Moved here so "run 00A first" actually sets everything the rest
* of the pipeline needs, matching this section's own stated goal above.
*
* FI adaptation (2026-12-23, tiinasav): the machine-specific paths are set
* under YOUR OWN PATHS at the top of this file, in each user's own copy of
* 00A_master_conditions_FI_template.do (user decision 2026-12-23; until then
* they came from a local file in the Stata PERSONAL folder). Stop with a
* clear message if path_repo_FI does not lead to the repository, if the
* copy does not exist (the template itself was run), or if dir_ind still
* has its example value. dir_work and dir_input_cc below are built from
* path_repo_FI, still without "..".
capture confirm file "${path_repo_FI}/input_processing/00A_master_conditions_FI_template.do"
if _rc != 0 {
    display as error "00A: path_repo_FI does not lead to the SimPathsFI repository: ${path_repo_FI}"
    display as error "Copy input_processing/00A_master_conditions_FI_template.do to 00A_master_conditions_FI.do (remove _template from the name), write your own paths under YOUR OWN PATHS at the top of the copy, and run the copy."
    exit 601
}
capture confirm file "${path_repo_FI}/input_processing/00A_master_conditions_FI.do"
if _rc != 0 {
    display as error "00A: input_processing/00A_master_conditions_FI.do not found - run your own copy, not the template."
    display as error "Copy 00A_master_conditions_FI_template.do to 00A_master_conditions_FI.do (remove _template from the name), write your own paths there, and run the copy."
    exit 601
}
if "${dir_ind}" == "" | strpos("${dir_ind}", "/path/to/") > 0 {
    display as error "00A: dir_ind is empty or still has the example value (${dir_ind}). Write your own folder under YOUR OWN PATHS at the top of this file."
    exit 198
}
global dir_work "${path_repo_FI}/input_processing"
* FI adaptation (2026-08-31, tiinasav): dir_do here is a data_construction/FI
* default only - regression_estimates/FI's own 00_master_regression_estimates_FI.do
* OVERWRITES this global with its own value (regression_estimates/FI/${country})
* right after 00A (this file) is run. Because both files use the SAME global
* name, re-running 00A_master_conditions_FI.do in the same Stata session
* AFTER starting the regression pipeline silently reverts dir_do back to
* this data_construction/FI value, while regression_estimates/FI's
* dir_reg_data (derived from dir_do only once, in that other file) is left
* stale, pointing at the now-abandoned regression_estimates/FI path - a
* real run hit exactly this (retirement_summary_FI.html written under
* data_construction/FI; a "file not found" error still naming the stale
* regression_estimates/FI/data path). If you need to re-run 00A mid-session
* (e.g. to go back and re-run a data_construction/FI script), re-run
* 00_master_regression_estimates_FI.do's directory-setup section again
* afterward, before running any regression_estimates/FI script.
global dir_do "$dir_work/data_construction/FI"
global dir_data "$dir_work/data"
global dir_log "$dir_work/log"
global dir_graphs "$dir_work/graphs"

* Individual
* FI adaptation (2026-12-23, tiinasav): dir_ind is set under YOUR OWN PATHS
* at the top of this file.

* Directory containing the 2005-2024 EU-SILC longitudinal panel
* (MasterR/MasterP/MasterD/MasterH.dta), read by 02B_panel_summary_FI.do
global dir_long_eusilc "$dir_ind/eusilc_panel"


/*******************************************************************************
* DEFIN THE PARAMETERS
*******************************************************************************/

global country "FI"

* FI adaptation (2026-08-31, tiinasav): regression_estimates/FI's own
* directory globals, moved here from that pipeline's own
* 00_master_regression_estimates_FI.do, at the user's request - permanently
* closes the dir_do/dir_log name collision fixed (for dir_do only) earlier
* the same day: both master scripts used to set a global literally called
* dir_do (and dir_log) for two DIFFERENT folders, so whichever one ran
* LAST in a session silently won, leaving the other pipeline pointing at
* the wrong folder for the rest of the session (see CHANGES_TO_CODE.md
* entries 280-281 for the full incident this rename closes). The
* regression_estimates/FI names are renamed here to avoid re-creating that
* same collision under one roof: dir_do -> dir_reg_out, dir_log ->
* dir_reg_log (data_construction/FI's own dir_do/dir_log above are
* untouched). Placed after "global country" above because dir_reg_out
* depends on it. All $dir_do/$dir_log references inside
* regression_estimates/FI's own .do files were updated to the new names in
* the same change (284 occurrences across 26 files, confirmed by grep) -
* data_construction/FI's files were NOT touched, since they never used
* these two regression-only globals in the first place.

* Directory containing the regression_estimates/FI SCRIPT FILES themselves -
* no country nesting (this is the code, not any particular run's output).
global dir_scripts "$dir_work/regression_estimates/FI"

* Directory containing regression_estimates/FI's OWN output for this run
* (reg_*.xlsx, html summaries, graphs, diag_*.dta).
global dir_reg_out "$dir_scripts/${country}"

* Directory containing data files generated by the regression_estimates/FI
* pipeline (kept separate from data_construction/FI's own $dir_work/data to
* avoid colliding with its diag_*.dta files - mirrors PL's original
* separate regression-estimates data folder)
global dir_reg_data "$dir_reg_out/data"

* Directory containing regression_estimates/FI's own log files
global dir_reg_log "$dir_reg_out/log"

* Directory containing raw regression results (per-process .doc/.xlsx dumps)
global dir_raw_results "$dir_reg_out/raw_results"

* Directory containing the pooled starting-population dataset
* regression_estimates/FI's scripts estimate on - this is
* data_construction/FI's own $dir_reg_data (produced by
* 05_drop_hholds_slice_and_refactoring_FI.do), not a separate
* "initial_populations" pipeline. Currently the same VALUE as dir_data
* above, but kept under its own name since regression_estimates/FI's
* scripts already reference it that way.
global dir_input_data "$dir_work/data"

* Shared with 00C_generate_time_series_factor_FI.do (which defines this
* same global identically). Points at input/${country}/, the canonical
* location Parameters.java's resolveCountryFile() reads (a sibling of
* input_processing/ at the project root, not under $dir_work).
* FI adaptation (2026-09-10, tiinasav): replaced "$dir_work/../input/${country}"
* (a relative ".." traversal) with a direct absolute path, at the user's own
* diagnosis - on this machine's mounted filesystem, Stata's fileexists() kept
* reporting the old 11_reg_labour_supply_FI.do's (removed 2026-09-30) own EUROMOD-donor-folder check as
* not found even once dir_input_euromod_donor's own displayed value was
* confirmed to be the exact right location (input_processing/.. cancels out
* to the same path algebraically, but evidently not reliably via fileexists()
* on this mount). Mirrors dir_work's own hardcoded absolute path above rather
* than deriving it via "..". Keep in sync with 00C/00D's own copies if this
* path ever changes.
* FI adaptation (2026-12-23, tiinasav): the repository folder comes from
* path_repo_FI (YOUR OWN PATHS, at the top of this file), as in 00C and 00D.
global dir_input_cc "${path_repo_FI}/input/${country}"

* Scratch folder for input/FI/DoFilesTargets/01-05_*.do's own intermediate
* .dta files (retirement/disability/inSchool/partnered/employment shares,
* accumulated year-by-year before export to the alignment_targets_*.xlsx
* files under $dir_input_cc). Nested under $dir_data rather than under
* $dir_input_cc itself, so these working files don't sit alongside the
* actual input/FI/ Excel files Parameters.java reads.
global dir_targets_work "$dir_data/DoFilesTargets"
cap mkdir "$dir_targets_work"

* On a fresh checkout of this repo none of regression_estimates/FI's own
* output folders exist yet - every putexcel/save/graph export in that
* pipeline would fail on a missing directory without these.
cap mkdir "$dir_reg_out"
cap mkdir "$dir_reg_data"
cap mkdir "$dir_reg_log"
cap mkdir "$dir_raw_results"
cap mkdir "$dir_raw_results/education"
cap mkdir "$dir_raw_results/leave_parental_home"
cap mkdir "$dir_raw_results/partnership"
cap mkdir "$dir_raw_results/fertility"
cap mkdir "$dir_raw_results/health"
cap mkdir "$dir_raw_results/home_ownership"
cap mkdir "$dir_raw_results/retirement"
cap mkdir "$dir_raw_results/wages"
cap mkdir "$dir_raw_results/income"
cap mkdir "$dir_reg_out/graphs"

* FI adaptation (2026-11-04, tiinasav): Stata session settings and the
* required-globals check of the regression estimates pipeline, moved here
* from 00_master_regression_estimates_FI.do at the user's request, so one
* regression script can also be run on its own:
*     do "<dir_work>/00A_master_conditions_FI.do"
*     re_setup
*     do "$dir_scripts/<script>.do"
* The names start with re_ (regression estimates), apart from the data
* construction pipeline, whose master keeps its own settings. re_setup
* clears the data, matrices, Mata and stored estimates (set maxvar needs
* that) but keeps the globals;
* it does not run "clear all", which would also drop the program itself.
* The check runs when re_setup is called, after the whole of this file, so
* it can include globals defined further down (vcv_eig_tol).
global re_maxvar 30000
global re_matsize 1000
* FI adaptation (2026-12-21, tiinasav): first_sim_year and last_sim_year added
* (program re_estimation_years, see below).
global re_required_globals "dir_work country dir_scripts dir_reg_out dir_reg_data dir_reg_log dir_raw_results dir_input_data dir_input_cc vcv_eig_tol first_sim_year last_sim_year"
capture program drop re_setup
program define re_setup
    // FI adaptation (2026-11-04, tiinasav): also matrices, Mata and stored
    // estimates - set maxvar refused to run while a previous run's matrices
    // and Mata objects (e.g. wb_export_fv's) were in memory (user's run).
    clear
    clear matrix
    clear mata
    estimates clear
    set more off
    set type double
    set maxvar ${re_maxvar}
    capture set matsize ${re_matsize}
    local missing ""
    foreach g of global re_required_globals {
        if "${`g'}" == "" local missing "`missing' `g'"
    }
    if "`missing'" != "" {
        display as error "re_setup: required global(s) not set:`missing'. Run 00A_master_conditions_FI.do first, in this Stata session."
        exit 198
    }
end

* FI adaptation (2026-12-21, tiinasav): no PL counterpart. The program
* re_estimation_years keeps the rows of the estimation years, survey years
* (swv) first_sim_year - 1 to last_sim_year (see the note below
* last_data_year). Every regression script calls it right after loading the
* pooled data, so all models are estimated on the same years. It is the file
* regression_estimates/FI/ADO/re_estimation_years.ado, not a program defined
* here: every regression script starts with "clear all", which drops the
* programs in memory (a real run of 01_reg_education_FI.do stopped on
* 2026-12-21 with "command re_estimation_years is unrecognized"). The
* adopath survives "clear all", and Stata loads the program from the folder
* on its next call. The program drop removes a copy an older 00A left in
* memory, so the .ado file is the one used.
capture program drop re_estimation_years
adopath ++ "${dir_scripts}/ADO"

global first_sim_year "2011"

global last_sim_year "2023"

* EU-SILC panel year range — distinct from first/last_sim_year which control
* the simulation window. Use these in data_construction scripts for loops over
* all survey years in the constructed panel.
global first_data_year "2005"
global last_data_year  "2024"

* FI adaptation (2026-12-21, tiinasav): no PL counterpart. Estimation years
* of the regressions: survey years (swv) first_sim_year - 1 to last_sim_year,
* the simulation years above (user decision 2026-12-21: no separate globals
* for them). Every script in regression_estimates/FI keeps only these years
* (program re_estimation_years above), and so do the labour supply wages,
* which come from 08.
*   - first_sim_year - 1 is the first wave that 02 keeps (the "estimation
*     sample" year of its KEEP RELEVANT WAVES section). It is the lag year
*     of first_sim_year. Its own rows have no lagged values, so they enter
*     only models without lagged regressors, as before. Starting at
*     first_sim_year would drop this wave, and with it the lags of
*     first_sim_year.
*   - last_sim_year is the last complete survey year of this EU-SILC extract.
* Why 2024 is in the data but in no regression and no simulation: in this
* extract the 2024 survey year is incomplete. The data was downloaded
* before all of 2024 had been delivered to EU-SILC; for example, 7,166 of
* the 21,612 persons of 2024 have no household in the household register
* (D file; see 01_prepare_pooled_data_FI.do). 02-05 still process 2024 like
* every other year (05 gives it a weight too), for two reasons:
*   - EU-SILC income refers to the year before the survey, so the 2024 rows
*     give the 2023 incomes: 02 takes a 2023 row's observed hourly wage and
*     the income-year flags from the next wave (f.yplgrs_mnth, f.fi_pt_inc,
*     f.fi_se_inc). Where the 2024 row is missing, the 2023 wage is imputed
*     as for any person without a next wave;
*   - the pipeline is not limited to part of the data it receives.
* The initial populations of the simulation are first_sim_year-last_sim_year
* (05), so 2024 is not simulated either.
* Planned: after the repository is made public, replace this extract with
* complete 2024 and 2025 survey years (FORK_MIGRATION.md, "Julkistamisen
* jälkeen"); then raise last_data_year and last_sim_year.

* FI adaptation (2026-12-04, tiinasav): no PL counterpart. Last year of the
* index series in input/FI/time_series_factor.xlsx
* (00C_generate_time_series_factor_FI.do). It can be later than
* last_data_year: the EUROMOD donor set has the system year 2025
* (fi_2025_std.txt), and Java converts donor incomes with the inflation
* sheet's index of the system year. 00C requires each series (cpi_YYYY,
* gdp_YYYY, avg_wage_YYYY below) through last_data_year and extends it year
* by year up to ts_last_year while the year's global exists. avg_wage_2025
* (StatFin 11py) was not yet published on 2026-12-04, so wage_growth ends in
* 2024; Java's own extension (Parameters.extendValueTimeSeries) covers later
* years of a sheet.
global ts_last_year "2025"

* FI adaptation (2026-09-04, tiinasav): WARNING - drgn1 (region, see data_construction/FI/02_create_variables_FI.do's REGION section) is fully reliable only from ~2010/2011 onward; pre-2010 db040 uses the old NUTS2005 codes, which can never produce drgn1 = 2 (Helsinki-Uusimaa has no NUTS2005 predecessor code).

* FI adaptation (2026-09-09, tiinasav): drgn1's own Stata factor-variable
* level -> Java-compatible region-dummy name mapping, moved here from being
* hardcoded separately inside every regression_estimates/FI/0X_reg_*_FI.do
* script's own label-cleanup Mata block (per this file's own "Parameters
* Belong in 00A_master_conditions_FI.do" convention, extended from
* data_construction/FI to regression_estimates/FI at the user's request -
* 00A is already a required prior run for both pipelines in the same Stata
* session, see 00_master_regression_estimates_FI.do's own check). Source:
* data_construction/FI/02_create_variables_FI.do's own "lab define
* drgn1"/rgna value label - 1 = Lansi-Suomi (FI19), the base/reference
* category Stata always omits from i.drgn1's own output, so it never needs
* an entry here; 2 = Helsinki-Uusimaa (FI1B); 3 = Etela-Suomi (FI1C);
* 4 = Pohjois- ja Ita-Suomi (FI1D). Every regression script that uses
* $regions ("i.drgn1", a raw factor variable) directly in its own
* estimation command must map these three levels to the names below in its
* own label-cleanup step, e.g.:
*     regexr(labels_no_bl, "^${drgn1_lvl2}\.drgn1$", "${drgn1_lvl2_name}")
* - Java's Person.DoublesVariables enum (src/main/java/simpaths/model/
* Person.java) only recognises the semantic names, never drgn1's own raw
* numeric levels; see CHANGES_TO_CODE.md entry 372 for the full audit that
* found this mapping missing (except in 05_reg_health_FI.do/08_reg_wages_FI.do)
* across the other 7 regression scripts.
* FI adaptation (2026-09-28, tiinasav): the reference level (1 = FI19) is
* spelled out too, for the labour supply pipeline (labour_supply/
* do-files_FI/, script 1), which builds one dummy per region from this
* list - drgn1_lvl1, drgn1_lvl2, ... read in order until the first
* undefined one - uses level 1 as the omitted reference in its Excel
* output, and drops households whose region code is not in the list
* (Aland, which SimPaths FI does not model). The same numeric codes are
* EUROMOD FI's own drgn2 codes (Region.java), so editing this list here
* updates both pipelines. The 0X_reg_*_FI.do scripts never read
* drgn1_lvl1 (Stata omits the base level from their own output).
global drgn1_lvl1      "1"
global drgn1_lvl1_name "FI19"
global drgn1_lvl2      "2"
global drgn1_lvl2_name "FI1B"
global drgn1_lvl3      "3"
global drgn1_lvl3_name "FI1C"
global drgn1_lvl4      "4"
global drgn1_lvl4_name "FI1D"

* FI adaptation (2026-08-01, tiinasav): added so 00C_generate_time_series_factor_FI.do
* doesn't hardcode its own bare "2015" local. This is a Stata-side MIRROR of
* the Java model's own Parameters.BASE_PRICE_YEAR constant
* (src/main/java/simpaths/data/Parameters.java) - it is NOT the same
* variable and is not read from the Java source at runtime; the two must be
* kept in sync manually. Parameters.BASE_PRICE_YEAR is the model-wide anchor
* year that ALL monetary values are normalised to (tax/benefit imputation,
* disposable income, wage regressions, etc.) - the model requires a
* EUROMOD tax database for exactly this year (Parameters.java throws if
* none exists). If Parameters.BASE_PRICE_YEAR is ever changed in the Java
* code, this global must be updated to match, or 00C's output (and the
* wage/GDP regressors it feeds) will silently normalise to the wrong year.
global base_price_year 2015

* FI adaptation (2026-07-20, tiinasav): added so the max number of waves an
* individual can appear in is configurable per country instead of hardcoded.
* Maximum number of waves an individual can appear in the EU-SILC longitudinal
* panel (rotation group length). Used e.g. in 02_create_variables_FI.do to
* impute time-invariant characteristics (dgn) forward/backward across waves
* via l`i'.var lags. FI's EU-SILC rotation groups follow individuals for 4 years.
* When adapting for a new country, set this to that country's rotation length.
global panel_max_waves 4

* FI adaptation (2026-07-29, tiinasav): moved here from
* 02_create_variables_FI.do (previously a local defined inline right above
* the education gologit2 model) so the debug/production toggle lives
* alongside this pipeline's other central settings instead of buried deep
* inside a 6000+ line do-file. Controls whether the education gologit2
* model (Table 16) estimates on a fast ~30% random subsample with
* iterate(50) capped (1 = debug, for quick iteration while investigating
* convergence/specification issues) or the full sample with no iteration
* cap (0 = production - the default, and what any final/reported run
* should use).
global edu_debug_mode 1

* FI adaptation (2026-08-02, tiinasav): same toggle, for H1 (self-rated
* health, gologit2) in regression_estimates/FI/05_reg_health_FI.do. That
* model's "autofit force" call hit r(430) non-convergence on FI's real
* data - fixed once already by switching to an explicit pl() list (see
* that file's own note), but the resulting trimmed variance-covariance
* matrix then failed its own eigenvalue stability check (ill-conditioned,
* min/max ratio ~4e-17) - likely because too many pl()-constrained terms
* are collinear with each other. Set to 1 to estimate H1 on a fast ~30%
* random subsample with iterate(50) capped, for quickly testing different
* pl() combinations; 0 (default - production) for the full sample with
* iterate(200) and no subsampling.
* FI adaptation (2026-09-08, tiinasav): set back to 0 (full sample), at the
* user's own request, for the next real run - the 50% debug-subsample test
* (health_debug_sample_frac raised to 0.5, see below) confirmed
* Dhe_Good_L1/Dhe_VeryGood_L1 identify cleanly as separate, sane
* coefficients (z=-0.82 and z=1.998 respectively in the VeryGood
* threshold, opposite signs, ordinary standard errors) once the subsample
* is large enough - a full production run is the next, stronger check of
* the same subsample-size-artifact hypothesis.
global health_debug_mode 0

* FI adaptation (2026-08-07, tiinasav): the actual subsample fraction
* health_debug_mode's H1 block samples at, pulled out to its own global at
* the user's request, after 05B_reg_health_summary_FI.do's own report text
* was found hardcoding "30%" separately from 05_reg_health_FI.do's own
* "runiform() < 0.3" - two places that could silently drift apart if either
* was ever edited alone. Not an externally-sourced figure like the
* Eurostat/Tilastokeskus constants elsewhere in this file - just a
* debug-speed convenience default (smaller subsample = faster iterate()
* while testing pl() specifications); change it here and both
* 05_reg_health_FI.do's own sampling and 05B's report text stay in sync.
* FI adaptation (2026-09-08, tiinasav): raised 0.3 -> 0.5 for one test run,
* at the user's own request - checking whether the H1 near-singularity
* between Dhe_Good_L1/Dhe_VeryGood_L1 (see 05_reg_health_FI.do's own
* "FI-SPECIFIC, POSSIBLY STILL-CHANGING FIX" header) is a subsample-size
* artifact, the same way the earlier Ded_Dgn/Dhe_Fair_L1 near-singularity
* in this same model turned out to be (see CHANGES_TO_CODE.md, entry 136:
* resolved between a 30% and a 50% subsample, no model change needed).
* Revert to 0.3 (or remove this override) once this specific test is done,
* unless the result is kept as the new debug-speed default.
global health_debug_sample_frac 0.5

* FI adaptation (2026-08-06, tiinasav): one debug-mode toggle per
* regression_estimates/FI script that already has a post-estimation VCV
* eigenvalue stability check (near-singularity / ill-conditioning), at the
* user's request - "show what checks were actually done, with results,
* and let each one be downgraded to a warning instead of a hard stop."
* Unlike edu_debug_mode/health_debug_mode above, these do NOT also toggle
* a subsample/iterate() speed-up - that was never asked for here, and
* every model these gate (probit/logit/gologit2/OLS, single-equation
* except 01's E2a) is fast enough to estimate on the full sample already;
* these globals ONLY control what happens when that model's own
* near-singularity/ill-conditioning check fails: 1 (debug, current
* default) prints a WARNING and lets the script continue past it; 0
* (production) is a hard stop (`exit 999`/`exit 506`), same as
* health_debug_mode's own existing behaviour for H1. Scripts 02 (leave
* parental home), 08 (wages), and 10 (parametric matching) have no
* analogous check at all (documented in each of those files' own header/
* inline notes - a plain probit or RMSE-based or moment-calculation model
* has nothing for this kind of check to inspect), so they get no toggle.
global education_debug_mode 1
global partnership_debug_mode 1
global fertility_debug_mode 1
global home_ownership_debug_mode 1
global retirement_debug_mode 1
global income_debug_mode 1

* FI adaptation (2026-08-03, tiinasav): H1's gologit2 pl() specification,
* centralized here at the user's request so any future country adaptation
* only needs to edit this one global instead of the estimation command
* inside regression_estimates/FI/05_reg_health_FI.do. Two globals:
*   - $h1_pl_list_autofit: the ORIGINAL list gologit2's own "autofit force"
*     printed on FI's real data (2026-08-02, commit 495a0cf) - a frozen
*     historical baseline, not meant to be edited. 05B_reg_health_summary_FI.do
*     diffs $h1_pl_list against this to highlight any manual tuning.
*   - $h1_pl_list: the list ACTUALLY passed to gologit2's pl() option.
*     Starts equal to $h1_pl_list_autofit minus Ded_Dag_sq (that whole
*     covariate was dropped from H1 on 2026-08-02 - see 05's own note near
*     "RESOLVED - dropped Ded_Dag_sq entirely" - so it can no longer appear
*     in pl() either). Edit THIS global (not 05's estimation command) when
*     tuning H1's pl()/free split for FI or a future country.
global h1_pl_list_autofit "0b.Dhhtp_c4_SingleChildren_L1 1.Dhhtp_c4_SingleChildren_L1 0b.Dgn 1.Dgn 0b.Les_c3_Student_L1 0b.Les_c3_NotEmployed_L1 0b.Ydses_c5_Q2_L1 1.Ydses_c5_Q2_L1 0b.Dhhtp_c4_CoupleChildren_L1 1.Dhhtp_c4_CoupleChildren_L1 0b.Dhhtp_c4_SingleNoChildren_L1 1b.drgn1 Ded_Dag_sq Year_transformed Deh_c4_Low Dag_sq"

* FI adaptation (2026-09-09, tiinasav): added Ded_Dgn to $h1_pl_list (not
* to the frozen $h1_pl_list_autofit baseline above). Root cause, per
* CHANGES_TO_CODE.md entries 367-369: Ded_Dgn (in education AND male) has
* a genuinely rare cell whose overlap with the Poor outcome is small
* enough that, once combined with Dhe_Fair_L1's own missingness, the
* Poor-threshold coefficients for Ded_Dgn and Dhe_Fair_L1 become exactly
* collinear (coefficient-covariance correlation -1.000000) - unlike the
* Dhe_Good_L1/Dhe_VeryGood_L1 case, pl() is the right tool here because
* the problem is specific to ONE threshold (Poor), not genuine collinearity
* between the two regressors across all thresholds: forcing Ded_Dgn's own
* coefficient to be shared across all four dhe categories removes the
* degree of freedom that the Poor threshold alone cannot support. Not yet
* run/confirmed in this sandbox (no Stata installation available here) -
* the two TEMPORARY diagnostic tabs in 05_reg_health_FI.do (right after
* Ded_Dgn's own "gen") stay in place until a real run confirms this
* resolves the ill-conditioning check.
* FI adaptation (2026-09-24, tiinasav): TEST - added Ded (in continuous
* education, main effect) to $h1_pl_list, together with adding Ded itself to
* H1's gologit2 covariates in 05_reg_health_FI.do. Until now H1 had only the
* interaction Ded_Dgn (inherited from PL) without the Ded main effect, which
* forces studying to have no association with self-rated health for women.
* Ded is pl()-constrained (one shared coefficient across all thresholds) for
* the same sparsity reason as Ded_Dgn: few people in education report Poor
* health. See TODO.md. If the test is not kept, remove Ded from this list
* and from 05's gologit2 call.
* FI adaptation (2026-09-25, tiinasav): TEST - added the lagged
* income-quintile dummies Ydses_c5_Q3_L1, Ydses_c5_Q4_L1, Ydses_c5_Q5_L1
* (same 0b./1. form as the existing Ydses_c5_Q2_L1 entry) so all four
* quintile dummies share one coefficient across thresholds, as Q2 already
* did. They are new covariates in 05_reg_health_FI.do's H1 call (reference
* group is now Q1 alone). See TODO.md.
// FI adaptation (2026-10-01, tiinasav): TEST - added Y2020 and Y2021 (new
// year dummies in 05_reg_health_FI.do's H1 call) so each shares one
// coefficient across thresholds, like Year_transformed.
global h1_pl_list "0b.Dhhtp_c4_SingleChildren_L1 1.Dhhtp_c4_SingleChildren_L1 0b.Dgn 1.Dgn 0b.Les_c3_Student_L1 0b.Les_c3_NotEmployed_L1 0b.Ydses_c5_Q2_L1 1.Ydses_c5_Q2_L1 0b.Dhhtp_c4_CoupleChildren_L1 1.Dhhtp_c4_CoupleChildren_L1 0b.Dhhtp_c4_SingleNoChildren_L1 1b.drgn1 Year_transformed Deh_c4_Low Dag_sq Ded_Dgn Ded 0b.Ydses_c5_Q3_L1 1.Ydses_c5_Q3_L1 0b.Ydses_c5_Q4_L1 1.Ydses_c5_Q4_L1 0b.Ydses_c5_Q5_L1 1.Ydses_c5_Q5_L1 Y2020 Y2021"

* FI adaptation (2026-07-27, tiinasav): added so the EU-SILC age top-coding
* threshold is configurable per country instead of hardcoded. The age
* variable (dag, in 02_create_variables_FI.do) is capped at this age and
* ages at or above it are re-imputed from a SHARE-informed log-normal draw.
* PL's original do-file hardcodes 78. FI's raw EU-SILC data (RX010) is
* empirically capped at 80, not 78 (see diag_age_topcoding_raw_by_year.dta /
* Table 14 in 02B_panel_summary_FI.do) - set to 80 here for FI. When adapting
* for a new country, check that country's raw max age (Table 14) and set
* this to match, rather than assuming 78.
global age_max_topcode 80

* FI adaptation (2026-07-27, tiinasav): log-normal distribution parameters used
* in 02_create_variables_FI.do to impute the age of top-coded (>= $age_max_topcode)
* individuals, replacing the SHARE-derived values (meanlog 4.4 for both sexes,
* sdlog 0.043 male / 0.037 female) inherited from the PL original. Computed
* from Statistics Finland StatFin table 11rd ("Väestö iän (1-v. 0-112) ja
* sukupuolen mukaan"), population counts by single-year age (ages
* $age_max_topcode-99, plus the 100+ bucket treated as age 100) and sex,
* pooled over 2006-2024 (the same EU-SILC panel period as $first_data_year-
* $last_data_year), weighted mean/SD of ln(age). Query date: 2026-07-27.
* When adapting for a new country, recompute from that country's own
* population-by-age statistics rather than reusing these. Raw extract
* archived at
* input_processing/source_data_external/age_imputation/11rd_vaesto_ika_sukupuoli_2006-2025.csv
global age_impute_meanlog_m 4.4346
global age_impute_sdlog_m   0.0444
global age_impute_meanlog_f 4.4464
global age_impute_sdlog_f   0.0501

* HICP (all-items, annual average index, base 2015=100)
* Source: Eurostat prc_hicp_aind, COICOP CP00, geo=FI. Last update: 2026-07-01.
* When adapting for a new country or year: update last_data_year and add cpi_YYYY
* values through that year. These globals are used in 02_create_variables to fill
* the CPI panel column and to compute inflation adjustments. Raw extract
* archived at
* input_processing/source_data_external/hicp/prc_hicp_aind_FI_2005-2025.tsv
global cpi_2005  82.21
global cpi_2006  83.26
global cpi_2007  84.57
global cpi_2008  87.89
global cpi_2009  89.32
global cpi_2010  90.83
global cpi_2011  93.85
global cpi_2012  96.81
global cpi_2013  98.96
global cpi_2014 100.16
global cpi_2015 100
global cpi_2016 100.39
global cpi_2017 101.23
global cpi_2018 102.42
global cpi_2019 103.58
global cpi_2020 103.98
global cpi_2021 106.12
global cpi_2022 113.74
global cpi_2023 118.67
global cpi_2024 119.83
global cpi_2025 122.01

* At-risk-of-poverty line as a share of the dwt-weighted median of real
* equivalised household disposable income (HY020/HX050), per wave.
* Source: Eurostat/Tilastokeskus at-risk-of-poverty definition (60% of median),
* also the UK SimPaths wellbeing module's choice (variable_update.do).
* Used in 02_create_variables_FI.do's WELLBEING section (econ_poverty).
* FI adaptation (2026-10-15, tiinasav): new global, no PL equivalent.
global pov_line_share 0.6

* External benchmarks for the panel's equivalised income and poverty
* (02B Table 33). Indexed by INCOME year; EU-SILC survey year t carries
* income year t-1, so 02B compares panel survey year t with these values
* for year t-1.
* statfin_med_dispinc_YYYY: median equivalised disposable money income,
*   EUR/year, excl. capital gains, internationally comparable concept,
*   sample data (the same income survey sample EU-SILC FI is drawn from).
*   Source: Tilastokeskus StatFin tjt/11x3.px, Tulokasite = 8otos,
*   Tiedot = P50 (Mediaani). Fetched 2026-10-19. Constant prices (the 2022
*   real fall shows they are deflated); the table does not state the base
*   year - 02B assumes the latest statistics year, 2024, and rescales the
*   panel's 2015-price median with cpi_2024. Year-on-year changes do not
*   depend on that assumption.
* statfin_pov60_YYYY: at-risk-of-poverty rate, % of persons (60 % of the
*   median), disposable money income excl. capital gains.
*   Source: Tilastokeskus StatFin eot/13wk.px, Tulokasite = 8,
*   Tiedot = pt_aste60, Ika and Sukupuoli = total. Fetched 2026-10-19.
* To extend: add the next income year from the same tables.
* FI adaptation (2026-10-19, tiinasav): new globals, no PL equivalent.
global statfin_med_dispinc_2008 28301
global statfin_med_dispinc_2009 28826
global statfin_med_dispinc_2010 29132
global statfin_med_dispinc_2011 29264
global statfin_med_dispinc_2012 29195
global statfin_med_dispinc_2013 29316
global statfin_med_dispinc_2014 29093
global statfin_med_dispinc_2015 29003
global statfin_med_dispinc_2016 29314
global statfin_med_dispinc_2017 29738
global statfin_med_dispinc_2018 29859
global statfin_med_dispinc_2019 30277
global statfin_med_dispinc_2020 30165
global statfin_med_dispinc_2021 30734
global statfin_med_dispinc_2022 29612
global statfin_med_dispinc_2023 29269
global statfin_pov60_2008 13.9
global statfin_pov60_2009 13.2
global statfin_pov60_2010 13.8
global statfin_pov60_2011 13.2
global statfin_pov60_2012 11.9
global statfin_pov60_2013 12.9
global statfin_pov60_2014 12.5
global statfin_pov60_2015 11.7
global statfin_pov60_2016 11.5
global statfin_pov60_2017 12.1
global statfin_pov60_2018 11.8
global statfin_pov60_2019 12.3
global statfin_pov60_2020 10.9
global statfin_pov60_2021 12.7
global statfin_pov60_2022 12.3
global statfin_pov60_2023 12.7
global statfin_pov60_2024 13.5

* Mean age of men and women marrying a spouse of the other sex, by year of
* marriage (all previous civil statuses). External benchmark for the age gap
* of newly matched partners in 10B_parametric_matching_process_summary_FI.do:
* in an opposite-sex couple the mean of the husbands' ages minus the mean of
* the wives' ages is the mean age gap within couples. Not exact here: the
* table counts residents of Finland, so a marriage with a spouse living
* abroad has only one of the two (the counts of men and women differ by
* 1-5 %).
*   Source: Tilastokeskus StatFin ssaaty/121m.px ("Avioliiton solmineet iän
*   (1-v.) ja aikaisemman siviilisäädyn mukaan"), Aikaisempi siviilisääty =
*   SSS (total), Tiedot = vm21_1 (men) / vm21_2 (women), puoliso eri
*   sukupuolta. Fetched 2026-12-11 (table updated 2026-05-07). Mean over
*   single years of age; the open classes 0-15 and 80- count as 15 and 82.
*   Raw extract:
*   input_processing/source_data_external/partnership/121m_avioliiton_solmineet_ika_2006-2025.csv
* To extend: add the next year from the same table and query.
* FI adaptation (2026-12-11, tiinasav): new globals, no PL equivalent.
global statfin_marr_age_m_2006 35.10
global statfin_marr_age_m_2007 35.28
global statfin_marr_age_m_2008 35.54
global statfin_marr_age_m_2009 35.61
global statfin_marr_age_m_2010 35.57
global statfin_marr_age_m_2011 36.03
global statfin_marr_age_m_2012 36.33
global statfin_marr_age_m_2013 36.02
global statfin_marr_age_m_2014 36.08
global statfin_marr_age_m_2015 36.68
global statfin_marr_age_m_2016 37.06
global statfin_marr_age_m_2017 37.30
global statfin_marr_age_m_2018 37.10
global statfin_marr_age_m_2019 37.60
global statfin_marr_age_m_2020 38.17
global statfin_marr_age_m_2021 37.40
global statfin_marr_age_m_2022 37.65
global statfin_marr_age_m_2023 37.67
global statfin_marr_age_m_2024 37.77
global statfin_marr_age_m_2025 37.57
global statfin_marr_age_f_2006 32.53
global statfin_marr_age_f_2007 32.72
global statfin_marr_age_f_2008 33.05
global statfin_marr_age_f_2009 33.05
global statfin_marr_age_f_2010 33.07
global statfin_marr_age_f_2011 33.40
global statfin_marr_age_f_2012 33.79
global statfin_marr_age_f_2013 33.39
global statfin_marr_age_f_2014 33.53
global statfin_marr_age_f_2015 34.16
global statfin_marr_age_f_2016 34.53
global statfin_marr_age_f_2017 34.82
global statfin_marr_age_f_2018 34.68
global statfin_marr_age_f_2019 35.19
global statfin_marr_age_f_2020 35.78
global statfin_marr_age_f_2021 35.10
global statfin_marr_age_f_2022 35.48
global statfin_marr_age_f_2023 35.58
global statfin_marr_age_f_2024 35.74
global statfin_marr_age_f_2025 35.48

* Average monthly wage income (ages 18–64), EUR/month (annual / 12)
* Source: Tilastokeskus StatFin tjt/11py.px, palkkatulot keskiarvo. Last update: 2026-07-02.
* FI adaptation (2026-11-25, tiinasav): the figures are REAL, not nominal. The
* table's own note: "Euromääräiset tiedot on esitetty viimeisimmän tilastovuoden
* rahassa (reaalisena)" - here the money of 2024, the latest year at the
* 2026-07-02 extract. Each new release restates the whole series in its own
* latest year's money; the year-to-year ratios stay the same. Do not deflate
* them again with cpi_YYYY. Java's wage_growth sheet (00C) is read as real wage
* growth (RealWageGrowth), so it can use them as they are.
* When adapting for a new country or year: add avg_wage_YYYY through last_data_year.
* Raw extract archived at
* input_processing/source_data_external/wages/11py_palkkatulot_keskiarvo_18-64_2005-2024.csv
global avg_wage_2005  2259.00
global avg_wage_2006  2337.83
global avg_wage_2007  2397.00
global avg_wage_2008  2442.83
global avg_wage_2009  2408.50
global avg_wage_2010  2432.17
global avg_wage_2011  2467.92
global avg_wage_2012  2492.08
global avg_wage_2013  2484.50
global avg_wage_2014  2480.17
global avg_wage_2015  2518.50
global avg_wage_2016  2557.33
global avg_wage_2017  2605.50
global avg_wage_2018  2695.58
global avg_wage_2019  2770.33
global avg_wage_2020  2756.92
global avg_wage_2021  2843.58
global avg_wage_2022  2808.75
global avg_wage_2023  2749.42
global avg_wage_2024  2760.42

* Weeks per month: converts weekly hours to monthly hours wherever an hourly
* wage and a monthly income meet - 02_create_variables_FI.do (observed hourly
* wage, monthly labour income), labour supply script 1 (observed hourly wage,
* earnings of the hours alternatives), the adult children's script 1 and
* diagnostics/ls_income_obs_hyp_FI.do. The value of Java's
* Parameters.WEEKS_PER_MONTH = 365.25 / (7 * 12) = 4.348214..., so the wages
* estimated here and the monthly earnings Java builds from them use one
* conversion.
* FI adaptation (2026-12-04, tiinasav): user decision 2026-12-04; before, 02
* used 4.33 and the labour supply scripts 4.3 (both inherited from PL).
global weeks_per_month = 365.25 / (7 * 12)

* Real GDP at market prices, reference year 2015 prices, EUR million
* (annual total = sum of the year's 4 quarters - GDP is a flow variable).
* Source: Tilastokeskus StatFin QNA table 132h ("Bruttokansantuote ja -tulo
* sekä tarjonta ja kysyntä neljännesvuosittain"), taloustoimi B1GMH
* "Bruttokansantuote markkinahintaan", tiedot "Alkuperäinen sarja, viitevuosi
* 2015, miljoonaa euroa" (original/unadjusted series, reference year 2015
* prices - i.e. real, not nominal/current-price, volume). Supplied by
* tiinasav 2026-08-01; annual sums computed from the quarterly figures she
* provided (verified against known Finnish macro history: -8.1% in 2009 and
* -2.5% in 2020 match the financial-crisis and Covid-19 GDP contractions).
* TEMPORARY: this is a stand-in for StatFin's annual national-accounts
* table (statfin_vtp_pxt_11sf.px, "Bruttokansantuote ja -tulo sekä tarjonta
* ja kysyntä"), which currently errors for the user - switch to that table's
* own real/reference-year-price GDP series once it works again, and verify
* the two vintages are consistent (quarterly first releases can be revised
* by the time annual figures are finalised). Used in
* input_processing/00C_generate_time_series_factor_FI.do to build the "gdp"
* sheet of input/FI/time_series_factor.xlsx (rebased there to base_price_year).
* Raw (quarterly) extract archived at
* input_processing/source_data_external/gdp/132h_bkt_neljannesvuosittain_2005Q1-2026Q1.csv
* - the still-missing annual 11sf table is NOT in source_data_external/ (it
* has never been successfully fetched, per the note above).
global gdp_2005 201095
global gdp_2006 209178
global gdp_2007 220292
global gdp_2008 222019
global gdp_2009 204089
global gdp_2010 210554
global gdp_2011 215585
global gdp_2012 212301
global gdp_2013 210221
global gdp_2014 209216
global gdp_2015 210192
global gdp_2016 215598
global gdp_2017 222720
global gdp_2018 225377
global gdp_2019 228419
global gdp_2020 222729
global gdp_2021 228690
global gdp_2022 230435
global gdp_2023 227464
global gdp_2024 229481
// FI adaptation (2026-12-04, tiinasav): 2025 = sum of 2025Q1-2025Q4 of the
// same archived extract (55207 + 58232 + 57228 + 60658), for the inflation
// and gdp sheets' year 2025 (ts_last_year above).
global gdp_2025 231325

* Total population, 1 January, all ages and sexes
* Source: Eurostat demo_pjan (freq=A, unit=NR, age=TOTAL, sex=T, geo=FI).
* Supplied by tiinasav 2026-07-30 (this session's own network access could
* not reach ec.europa.eu to fetch/verify it directly - see
* 05_drop_hholds_slice_and_refactoring_FI.do's git history for that
* blocker). 05 only ever actually reads first_sim_year-1 through
* last_sim_year (currently 2010-2023) - the full 2005-2025 series below is
* kept anyway, at the user's own request, so the figures are already on
* hand if first_sim_year/last_sim_year are ever widened, rather than
* needing another lookup later. When adapting for a new country or
* extending the year range: add fi_pop_YYYY through last_sim_year, AND one
* year before first_sim_year (the "estimation sample" year
* 02_create_variables_FI.do's KEEP RELEVANT WAVES section already keeps
* data for) - 05 fills fi_pop for first_sim_year-1 through last_sim_year,
* not just the simulated years themselves (added 2026-07-30 after
* fi_pop_2010 was found missing from 05B's own Table 3, verified against
* real Eurostat figures the user supplied directly, not guessed). Used in
* 05_drop_hholds_slice_and_refactoring_FI.do to rescale survey weights to
* the true population.
global fi_pop_2005 5236611
global fi_pop_2006 5255580
global fi_pop_2007 5276955
global fi_pop_2008 5300484
global fi_pop_2009 5326314
global fi_pop_2010 5351427
global fi_pop_2011 5375276
global fi_pop_2012 5401267
global fi_pop_2013 5426674
global fi_pop_2014 5451270
global fi_pop_2015 5471753
global fi_pop_2016 5487308
global fi_pop_2017 5503297
global fi_pop_2018 5513130
global fi_pop_2019 5517919
global fi_pop_2020 5525292
global fi_pop_2021 5533793
global fi_pop_2022 5548241
global fi_pop_2023 5563970
global fi_pop_2024 5603851
global fi_pop_2025 5635971

* Total fertility rate (kokonaishedelmällisyysluku), whole country (KOKO MAA).
* Source: Tilastokeskus StatFin table 12du "Kokonaishedelmällisyys- ja
* bruttouusiutumisluku maakunnittain, 1990-2025"
* (https://pxdata.stat.fi/PXWeb/pxweb/fi/StatFin/StatFin__synt/), Alue = KOKO
* MAA, Tiedot = Kokonaishedelmällisyysluku. Supplied by tiinasav 2026-08-02
* (this session's own network access could not open pxdata.stat.fi directly
* to verify - see 05_drop_hholds_slice_and_refactoring_FI.do's git history
* for the same Eurostat/StatFin network-access blocker hit earlier).
* FI adaptation (2026-11-27, tiinasav): no longer used by
* 00D_generate_projections_fertility_FI.do, which now computes the fertility
* rate from input/FI/align_popProjections.xlsx (see fertrate_age_min below);
* kept for reference and comparison. Raw extract archived at
* input_processing/source_data_external/fertility/12du_kokonaishedelmallisyysluku_2006-2025.csv
global tfr_2006 1.837
global tfr_2007 1.829
global tfr_2008 1.846
global tfr_2009 1.864
global tfr_2010 1.870
global tfr_2011 1.827
global tfr_2012 1.801
global tfr_2013 1.747
global tfr_2014 1.710
global tfr_2015 1.650
global tfr_2016 1.567
global tfr_2017 1.489
global tfr_2018 1.407
global tfr_2019 1.347
global tfr_2020 1.370
global tfr_2021 1.458
global tfr_2022 1.316
global tfr_2023 1.257
global tfr_2024 1.252
global tfr_2025 1.305

* FI adaptation (2026-11-27, tiinasav): age range of the women in the
* fertility rate written by 00D_generate_projections_fertility_FI.do, which
* computes 1000 times the age-0 population over the women of these ages from
* input/FI/align_popProjections.xlsx (StatFin 11re/14wx) - the same formula
* Java uses for the F1 regressor FertilityRate
* (Parameters.calculateFertilityRatesFromProjections). Must equal
* Parameters.MIN_AGE_MATERNITY and MAX_AGE_MATERNITY (18 and 49): in the model
* nobody under 18 gives birth, so the rate is births per woman who can. With
* the TFR (about 1.8) as the regressor, Java's value (about 56) drove the
* birth probability to 1 from 2012 on (user decision 2026-11-27).
global fertrate_age_min 18
global fertrate_age_max 49


* Define threshold ages
/*
The thresholds defined below ensure consistency between the assumptions 
applied in the simulation and the structure of the initial population data. 
They specify the ages at which certain life-course transitions are permitted 
or enforced within the model. These limits reflect both modelling conventions 
and empirical considerations drawn from observed data.
*/
 	
* Age become an adult in various dimensions	
global age_becomes_responsible 18 

global age_becomes_semi_responsible 16 

global age_seek_employment 16 
	
// FI adaptation (2026-12-22, tiinasav): the E1a, E1b and E2 sample
// conditions below no longer use age_leave_school. They start at the
// variable edu_min_leave_age, which 01_reg_education_FI.do reads by
// interview year from input/FI/scenario_minAgeLeaveEducation.xlsx: 16 up to
// 2020, 17 in 2021 and 18 from 2022 (the extended compulsory education,
// Oppivelvollisuuslaki 1214/2020). age_leave_school stays 16: 02 codes
// persons under it as students, and it matches the constant
// MIN_AGE_TO_LEAVE_EDUCATION in input/FI/parameters.xlsx, which Java still
// uses in every year (TODO.md).
global age_leave_school 16 

global age_form_partnership 18 

global age_have_child_min 18 	

global age_leave_parental_home 18

global age_own_home 18

global age_can_retire 50

global age_force_retire 75

// FI adaptation (2026-12-18, tiinasav): code self-reported pensioners who
// receive disability benefits as long-term sick or disabled when they are
// below the lowest old-age pension age. 1 = on, 0 = off (the PL coding,
// where a self-reported pensioner is always retired).
// Why: until statistics year 2019 (EU-SILC 2020), Statistics Finland used
// registers to move interviewed pensioners who received a disability
// pension to "long-term sick" (pitkäaikaissairas). The correction was then
// dropped, and a time-series revision also removed it from statistics years
// 2018-2019 (Statistics Finland, Tulo- ja elinolotilasto, Elinolotilasto
// methodology notes; statistics year t = EU-SILC year t+1). The same persons
// are therefore coded differently in EU-SILC releases before and after the
// change. The share of the disabled (pl031 == 8) falls with the release, not
// with the calendar year, while the share receiving disability benefits
// (py130g > 0) stays flat (input_processing/diag_activity_sources_FI.do,
// tables 6, 7 and 9).
// What it does: 02_create_variables_FI.do applies the old coding to every
// year. A person is coded les_c4 = 3 and dlltsd = 1 (flag_dis_reclass)
// when all of these hold:
//   - self-reported retired: pl031 == 7 | pl030 == 5 | pl032 == 3;
//   - receives disability benefits: py130g > 0 (income year t-1);
//   - is younger than the pension age of the interview year (stm).
// The pension age is read by sex from the Retirement_age sheet of
// input/FI/scenario_retirementAgeFixed.xlsx, the file Java reads as
// FixedRetirementAge. A year before the file's first year takes that first
// year's age, as Java's Parameters.extendValueTimeSeries does. Above the
// pension age a disability pension has turned into an old-age pension, so
// those persons stay retired.
global dis_reclass_pyd 1

// FI adaptation (2026-08-31, tiinasav): random seed for the "0 0 NA 1"
// dlrtrd bridge-gap imputation in 02_create_variables_FI.do (at the
// user's request) - each such gap gets ONE random draw deciding which
// candidate year inside it is the transition year (a fair coin flip for
// a single-missing-year gap, uniform over more candidates for a longer
// one). Arbitrary but fixed value, not sourced from any external data -
// exists purely so re-running the pipeline reproduces the SAME random
// resolution every time, rather than a silently different one on every
// run. Change only if you deliberately want a different draw.
global bridge_impute_seed 20260831

global age_force_leave_spell1_edu 30
	// EXCLUSIVE upper bound (used downstream as "dag < ${age_force_leave_spell1_edu}"):
	// last age counted as still in the first continuous education spell is 29.
	// Mirrored on the Java side by Parameters.MAX_AGE_TO_STAY_IN_CONTINUOUS_EDUCATION
	// (input/FI/parameters.xlsx, KEY MAX_AGE_TO_STAY_IN_CONTINUOUS_EDUCATION), which
	// uses an INCLUSIVE convention instead ("demAge <= ..." stays a student) - so its
	// matching value is 29, not 30. The two are already equivalent; do not "fix" this
	// pair to read the same raw number on both sides without also flipping one side's
	// convention, or the actual last-age-in-education cutoff will shift by a year.

global age_have_child_max 49
	// Empirically checked against real FI EU-SILC data (2026-08-25,
	// tiinasav) via Table 12 in panel_summary_FI.html (diag_fertility_age.dta,
	// 02_create_variables_FI.do): 2,925 observed births (dchpd==1, dgn==0),
	// smooth unimodal distribution peaking at ages 30-34, consistent with
	// known FI fertility patterns. Only 1 birth (0.03%) falls above this
	// cutoff (at age 50) and gets flagged/dropped by flag_old_mother below -
	// negligible information loss, so 49 is a well-calibrated cutoff for FI,
	// not just an inherited PL default.

global age_cannot_separate 79

global age_max_dep_child 17   
	// used for defining BU and number of dependent children variables in data construction   

global age_adult 18
	// used when slicing up hh level income information in data construction

* FI adaptation (2026-07-29, tiinasav): moved here from 03_create_benefit_units_FI.do
* (previously a bare "20" literal inline). Assumed age gap between a child and
* the adult household member most likely to be their parent, used only when a
* child's mother/father id is missing from the data ("orphans" in 03's own
* terminology - not actual orphans, just unreported parent links) and a
* substitute parent must be picked from the same household by age proximity
* (target age = child's age + this gap). Kept at PL's original value of 20;
* when adapting for a new country, consider that country's typical age gap
* between parents and children instead of assuming this holds for FI too.
global age_gap_orphan_parent 20

* Pension-eligibility age by calendar year and sex: pension_age_table
* FI adaptation (2026-10-02, tiinasav): replaces the single pension_age_men /
* pension_age_women = 65 / 65. PL's 02_create_variables_PL.do hardcoded its
* year- and sex-specific ages (men 65/66/65, women 60/61/60) inline; here they
* are a table, one row per calendar year, each row "<year> <age men> <age women>",
* read by 02_create_variables_FI.do (dagpns, dagpns_y, dagpns_y1 and the spouse
* versions; also the adult child flag) and by the labour supply data
* preparation. Another country only needs its own rows here. Every interview
* year (stm) in the data must have a row - 02 stops otherwise.
* Value used for FI: the lowest flexible old-age pension age (alin joustava
* vanhuuseläkeikä), not the 65 of the national pension (kansaneläke). Java uses
* the same ages (input/FI/scenario_retirementAgeFixed.xlsx, read as
* TimeSeriesVariable.FixedRetirementAge) for the same R1a/R1b regressors
* (Reached_Retirement_Age, Elig_pen, Elig_pen_L1, spouse versions), so these
* rows must equal that file's for every year both cover.
* Sources: 2010-2024 as in scenario_retirementAgeFixed.xlsx (Työntekijän
* eläkelaki 395/2006; the 2017 reform raised the age from 63 by 3 months per
* birth cohort from the 1955 cohort on). 2005-2009 (not in the xlsx): 63, the
* lower limit of the flexible 63-68 old-age pension age of the 2005 pension
* reform. 2004 (before that reform): 65, the earnings-related old-age
* pension age of the time (an earlier start was possible only as a
* permanently reduced early old-age pension). The data reach 2004 although
* first_data_year is 2005: the interview year stm can be one year before
* the wave year swv (late-year interviews pooled into the next wave, or
* stm from the household-level fallback - see 02's note on stm), so the
* earliest wave gives stm = 2004 (02 stops on a year with no row).
* Sexes equal (Finland's age is sex-neutral). Extend with the xlsx when
* last_data_year moves past 2024 (2025: 65).
global pension_age_table ""
global pension_age_table "${pension_age_table} 2004 65 65"
global pension_age_table "${pension_age_table} 2005 63 63"
global pension_age_table "${pension_age_table} 2006 63 63"
global pension_age_table "${pension_age_table} 2007 63 63"
global pension_age_table "${pension_age_table} 2008 63 63"
global pension_age_table "${pension_age_table} 2009 63 63"
global pension_age_table "${pension_age_table} 2010 63 63"
global pension_age_table "${pension_age_table} 2011 63 63"
global pension_age_table "${pension_age_table} 2012 63 63"
global pension_age_table "${pension_age_table} 2013 63 63"
global pension_age_table "${pension_age_table} 2014 63 63"
global pension_age_table "${pension_age_table} 2015 63 63"
global pension_age_table "${pension_age_table} 2016 63 63"
global pension_age_table "${pension_age_table} 2017 63 63"
global pension_age_table "${pension_age_table} 2018 63 63"
global pension_age_table "${pension_age_table} 2019 63 63"
global pension_age_table "${pension_age_table} 2020 64 64"
global pension_age_table "${pension_age_table} 2021 64 64"
global pension_age_table "${pension_age_table} 2022 64 64"
global pension_age_table "${pension_age_table} 2023 64 64"
global pension_age_table "${pension_age_table} 2024 64 64"

/*******************************************************************************
* PROCESS IF CONDITIONS
*******************************************************************************/

* Education 
* FI adaptation (2026-12-22, tiinasav): E1a, E1b and E2 start at the yearly
* school-leaving age, the variable edu_min_leave_age, instead of the constant
* age_leave_school. 01_reg_education_FI.do creates the variable from
* input/FI/scenario_minAgeLeaveEducation.xlsx by interview year (16 up to
* 2020, 17 in 2021, 18 from 2022), so persons still in compulsory education
* are not in the samples. The conditions work only in 01, where the variable
* exists; a missing value would leave the row out, and 01 stops if any row
* with an age lacks it.
global e1a_if_condition "dag >= edu_min_leave_age & dag < ${age_force_leave_spell1_edu} & l.les_c4 == 2 & flag_deceased != 1"

* FI adaptation (2026-12-21, tiinasav): "& !missing(l.les_c4)" added to e1b,
* and "& !missing(les_c4)" to e2 and h2. "!=" is true for a missing value, so
* without it a row with unknown activity status would enter the sample. No
* effect on the current data: 03 drops adults with les_c4 == -9, and E1b's
* lagged regressors drop the rows where l.les_c4 is missing (first wave, gaps).
global e1b_if_condition "dag >= edu_min_leave_age & l.les_c4 != 4 & l.les_c4 != 2 & !missing(l.les_c4) & flag_deceased != 1"

global e2_if_condition "dag >= edu_min_leave_age & l.les_c4 == 2 & les_c4 != 2 & !missing(les_c4) & flag_deceased != 1"

* Leave the parental home 
global p1_if_condition "ded == 0 & dag >= ${age_leave_parental_home} & flag_deceased != 1"

* Partnership 
global u1_if_condition "dag >= ${age_form_partnership} & ssscp != 1 & flag_deceased != 1"

global u2_if_condition "dgn == 0 & dag >= ${age_form_partnership} & l.ssscp != 1 & dag < ${age_cannot_separate} & flag_deceased != 1 & flag_deceased != 1"

* Fertility 
global f1_if_condition "dag >= ${age_have_child_min} & dag <= ${age_have_child_max} & dgn == 0 & flag_deceased != 1"

* Health 
global h1_if_condition "dag >= ${age_becomes_semi_responsible} & flag_dhe_imp == 0 & flag_deceased != 1"

* FI adaptation (2026-12-21, tiinasav): "& !missing(les_c4)" added, see e1b above.
global h2_if_condition "dag >= ${age_becomes_semi_responsible} & ded == 0 & les_c4 != 4 & les_c4 != 2 & !missing(les_c4) & flag_deceased != 1"

* Wellbeing models
* FI adaptation (2026-10-20, tiinasav): new, no PL equivalent. Models ported
* from UK SimPaths (simpaths/SimPaths, input/InitialPopulations/compile/
* RegressionEstimates): 12_reg_financial_distress_FI.do (UK
* 11_reg_financial_distress.do), 13_reg_health_wellbeing_FI.do (DLS1/DLS2 of
* UK 13_reg_health_wellbeing.do) and 14_reg_health_h1_exposures_FI.do (extended
* health module: H1b and H1b_all). Samples as in the UK scripts:
* persons 16+; DLS2 ages 25-64, estimated separately by sex.
* FI adaptation (2026-11-04, tiinasav): 14 now estimates H1b and H2b, the
* deployed H1 and H2 (05) with this year's exposures, on H1's and H2's own
* conditions (h1_if_condition, h2_if_condition); its stage-2 globals
* h1x2_age_min, h1x2_age_max and h1b_if_condition are removed.
* FI adaptation (2026-11-04, tiinasav): 14 estimates H1b only (H2b
* dropped), so it no longer reads h2_if_condition; that global stays, as
* 05's H2 condition.
global fd_if_condition   "dag >= ${age_becomes_semi_responsible} & flag_deceased != 1"
global dls1_if_condition "dag >= ${age_becomes_semi_responsible} & flag_deceased != 1"
global dls2_age_min 25
global dls2_age_max 64
* FI adaptation (2026-10-27, tiinasav): flag_deceased != 1 dropped from the
* person fixed-effects samples (DLS2 here; then also 14's stage-2 H1b/H1b_all, removed 2026-11-04), at the user's
* request. flag_deceased marks the record of a person who died in the
* previous year (RB110 = 6); such records have no PW010 or PH010 answer of
* their own, so the condition removed next to nothing.
global dls2_if_condition "dag >= ${dls2_age_min} & dag <= ${dls2_age_max}"
* Extended health module (14): fast/full toggle with the same meaning as
* health_debug_mode/health_debug_sample_frac, kept separate so the deployed
* H1 (05) and 14 can run at different settings. 0 = full sample; 1 = random
* subsample of h1x_debug_sample_frac.
global h1x_debug_mode 0
global h1x_debug_sample_frac 0.5
* FI adaptation (2026-11-04, tiinasav): h1x2_age_min, h1x2_age_max
* (2026-10-21) and h1b_if_condition (2026-10-27), the age range and sample
* condition of 14's stage-2 models, removed with those models.
* FI adaptation (2026-10-27, tiinasav): h1x2_min_changers and h1x2_vif_max
* (automatic selection of the stage-2 controls of the removed B models in 14)
* deleted, 14 now has fixed controls.

* FI adaptation (2026-08-07, tiinasav): flag threshold for the post-
* estimation trimmed-coefficient correlation matrix (the corr_best_abs
* diagnostic's full matrix view, in 05B_reg_health_summary_FI.do and
* 07B_reg_retirement_summary_FI.do) - renamed from collin_corr_threshold_FI
* (2026-08-06) at the user's request, after the pre-estimation
* check_collinearity_FI check this threshold originally served was removed
* entirely (it duplicated what the post-estimation matrix already showed
* more usefully - see CHANGES_TO_CODE.md for the full history). Not sourced
* from external data - this is an internal methodological threshold, not an
* empirical figure; 0.90 is a commonly used rule-of-thumb cutoff for
* flagging a pairwise |correlation| as a candidate redundancy. Change it
* here to make the check stricter (closer to 1) or looser (closer to 0) for
* every caller at once.
global coef_corr_threshold_FI 0.90

* Home ownership
global ho1_if_condition "dag >= ${age_own_home} & flag_deceased != 1"

* Retirement 
global r1a_if_condition "dcpst == 2 & dag >= ${age_can_retire} & flag_deceased != 1"

global r1b_if_condition "ssscp != 1 & dcpst == 1 & dag >= ${age_can_retire} & flag_deceased != 1"

* Wages
global W1fa_if_condition "dgn == 0 & dag >= ${age_seek_employment} & dag <= ${age_force_retire} & deh_c4 != 0 & flag_deceased != 1"

global W1ma_if_condition "dgn == 1 & dag >= ${age_seek_employment} & dag <= ${age_force_retire} & deh_c4 != 0 & flag_deceased != 1"

global W1fb_if_condition "dgn == 0 & dag >= ${age_seek_employment} & dag <= ${age_force_retire} & deh_c4 != 0 & previouslyWorking == 1 & flag_deceased != 1"

global W1mb_if_condition "dgn == 1 & dag >= ${age_seek_employment} & dag <= ${age_force_retire} & deh_c4 != 0 & previouslyWorking == 1 & flag_deceased != 1"

* Capital income 
global i1a_if_condition "dag >= ${age_becomes_semi_responsible} & flag_deceased != 1" 

global i1b_if_condition "dag >= ${age_becomes_semi_responsible} & receives_ypncp == 1 & flag_deceased != 1" 

* Labour supply
* FI adaptation (2026-08-24, tiinasav): weekly-hours category CUTOFFS used
* to build the discrete hours-of-work variable for the labour-supply utility
* regression (since 2026-09-30 by the labour supply pipeline,
* labour_supply/do-files_FI/FI master-elast.do; first written for the old
* 11_reg_labour_supply_FI.do, removed that day). Deliberately a single
* space-separated LIST, not two named globals (fi_hrs_parttime_max/
* fi_hrs_fulltime_max, this entry's own first draft) - at the user's
* request, so the number of non-zero hours categories is not hardcoded to
* exactly 3: N cutoffs here always means N+1 non-zero categories
* (1-c1, c1+1-c2, ..., cN+1-max), read by looping over the list rather than
* by name. This also makes the same pattern directly reusable for another
* country later (e.g. IT's own 4-category, gender-asymmetric scheme could
* in principle be expressed as separate fi_hrs_cat_cutoffs-style globals
* per gender, though FI's own is symmetric - see below). Currently 34 40 =
* 3 categories (1-34, 35-40, 41+), matching Statistics Finland's usual
* part-time/full-time split at 35h plus a further split at 40h (the
* standard Finnish full-time working week) for "long hours"/overtime.
* These must be kept manually in sync with
* src/main/java/simpaths/model/enums/Labour.java's CATEGORY_FI_1/2/3 hour
* bounds, read at simulation runtime - Stata and Java do not share a single
* source of truth for these numbers. PRELIMINARY: the user is checking the
* actual observed weekly-hours distribution by year and by gender (Table 23/
* Figures 19-20, 02B_panel_summary_FI.do) before confirming the exact
* cutoffs and whether they should stay symmetric across gender or split
* (like IT's own asymmetric scheme) - do not treat "34 40" as final.
global fi_hrs_cat_cutoffs "34 40"

* FI adaptation (2026-09-28, tiinasav): the 40+ hours term of the labour
* supply pipeline (labour_supply/do-files_FI/), by the user's decision of
* 2026-09-28: its Excel output uses PL's own regressor names
* Hrs_40plus_Male / Hrs_40plus_Female, and the Stata dummy follows Java's
* FI branch for those names (BenefitUnit.java: Hrs_40plus = CATEGORY_FI_2
* or CATEGORY_FI_3), i.e. hours bracket 2 or 3 = at least 35 hours, the
* Finnish full-time week (Poland's brackets make the same rule mean
* exactly 40+). The old 11_reg_labour_supply_FI.do's own
* MaleHoursAbove40/FemaleHoursAbove40 (>= 40 hours) went with that script
* (removed 2026-09-30).

* FI adaptation (2026-09-17, tiinasav): EUROMOD invocation for the
* labour-supply-utility discrete-choice model - written for the old
* 11_reg_labour_supply_FI.do (PART C), used since 2026-09-30, when that
* script was removed, by the labour supply pipeline's fi_run_euromod.ado
* (labour_supply/do-files_FI/ADO/). At the user's explicit request (2026-09-17), this follows PL's
* own real, proven mechanism (input_processing/labour_supply/do-files/std
* singles and couples data preparation/1-input and output data-std
* model.do, ~line 3737): Stata `export delimited` builds an EUROMOD input
* file with "fake ID" hours-alternative batching, `shell` calls EUROMOD
* directly (once per wage-imputation pass), then `import delimited` reads
* the disposable-income result back in - NOT the R-connector workflow
* EUROMOD_FI.md documents for donor-population generation (that remains
* the right tool for THAT separate use case; this is a different one).
*
* PL's own literal mechanism (`shell "${em_exe}" -emPath "${em_models}"
* -sys PL_2018 -data PL_2019_b3 -forceOutputInEuro`) calls a native
* Windows console executable (EM_ExecutableCaller.exe) that reads/writes
* fixed file paths under its own model tree. FI's build runs on Linux, and
* EUROMOD_FI.md's own section 2 already confirms the ONLY EUROMOD access
* point verified working on this server is the `euromod` PyPI package
* (via a specific conda Python env, not a native .exe/mono setup) - so
* em_exe below points at a small wrapper script (input_processing/
* labour_supply/run_euromod_fi.py, added alongside this change) that takes
* the same shape of CLI arguments PL's own shell call does (input path,
* system name, dataset name, output path) but drives them through that
* confirmed-working `euromod.Model(...).countries['FI'].systems[...].run()`
* API instead of a native executable. The two-step "build input file,
* shell out, read output file back" STRUCTURE PL's own do-files use is
* unchanged - only the thing on the other end of `shell` is adapted to
* what actually exists on this Linux server.
* FI adaptation (2026-12-23, tiinasav): em_python is set under YOUR OWN
* PATHS at the top of this file: a Python with the euromod package. FI
* master-elast.do stops if it is empty.

* Wrapper script this file's own shell call below invokes (see the note
* above) - lives alongside the fetched PL labour_supply do-files rather
* than under regression_estimates/FI, since it is a general EUROMOD-access
* helper, not specific to any one 0X_reg_*_FI.do script.
global em_script "$dir_work/labour_supply/run_euromod_fi.py"

* ---------------------------------------------------------------------------
* LABOUR SUPPLY PIPELINE - PL master-elast.do NAMES
* FI adaptation (2026-10-05, tiinasav): the labour supply pipeline's settings
* under the global names of PL's master-elast.do (and its scripts), so FI
* master-elast.do and the FI scripts read them as PL's do, without a second,
* 00A-only name for each (user decision 2026-10-05; previously em_model_path,
* ls_em_dataset, ls_em_policy_year (as "2021"), ls_impmethod, ls_max_lhw,
* ls_max_hours_java and dir_em_io here, copied to PL's names in FI
* master-elast.do). The names are generic but unique in this project: see
* the register of globals set outside this file at the end of 00A.
* ---------------------------------------------------------------------------
* em_models (PL: em_models): model tree MODEL_PATH, exactly as confirmed working in EUROMOD_FI.md
* section 3/4 (the JRC public model release, unzipped locally - NOT a
* network path, see that file's own "purkka paikalliselle levylle, älä
* verkkolevylle" note).
* FI adaptation (2026-12-23, tiinasav): em_models is set under YOUR OWN
* PATHS at the top of this file, under PL's name, as this block's names
* are. FI master-elast.do stops if it is empty.

* file_input (PL: file_input, "PL_2019_b3"): EUROMOD FI input dataset the new pipeline starts from,
* also the dataset name fi_run_euromod.ado passes to EUROMOD (the old
* 11_reg_labour_supply_FI.do's own em_dataset_name went with that script,
* removed 2026-09-30). Script 1 reads the file
* itself (em_models/Input/<dataset>.txt), so the dataset must be on
* disk, not only registered in the model. Registered FI datasets, their
* years and system pairings: EUROMOD_FI.md section 4.
* FI_2022_b1_2015_03_e2: collected 2022, incomes 2021
* (yearCollection/yearInc), paired with FI_2021-FI_2024; on disk (read by
* labour_supply/test_id_match_euromod_panel_FI.do, 2026-09-28).
* FI adaptation (2026-09-28, tiinasav): changed from FI_2024_b1_2015_03_e2
* (user decision 2026-09-28): the 2024 EU-SILC data is still incomplete,
* EUROMOD FI has no dataset collected in 2023, and a 2022 dataset lets
* self-rated health come straight from the SimPaths panel by id (see
* ls_health_panel_year below).
global file_input "FI_2022_b1_2015_03_e2"
*
* policy_year (PL: policy_year, "PL_2018"): EUROMOD policy system the
* pipeline's EUROMOD runs use, written as EUROMOD names it (FI_<year>;
* 11B takes the year from it for the earnings level index). The income year of file_input - PL's own convention (PL
* runs PL_2018 on its 2019 data because EU-SILC incomes refer to the
* previous year; user decision 2026-09-28), and EUROMOD's own bestMatch
* system for this dataset. Must be one of the systems the dataset is
* paired with (FI_2021-FI_2024 here).
global policy_year "FI_2021"
*
* impmethod (PL: impmethod, "1"): PL's wage imputation for the labour supply alternatives -
* 1 = predicted wages for everyone, 2 = predicted wages for the
* non-working and observed wages for the working. PL uses 1.
global impmethod "1"
*
* max_lhw (PL: max_lhw, 126): cap on weekly hours worked (lhw) in the EUROMOD input data -
* PL's 168 hours a week minus 6 x 7 hours of sleep.
global max_lhw 126
*
* max_hours_java (FI only, no PL counterpart): Stata-side mirror of Parameters.MAX_LABOUR_HOURS_IN_WEEK
* (Java, 60) - the top hours bracket's upper end when FI master-elast.do
* computes each bracket's representative hours (Labour.getHours()
* midpoints). Not read from Java: keep in sync by hand, like
* base_price_year above.
global max_hours_java 60
*
* n_draws (PL: n_draws, 100, set in each of 4a-4d): number of
* extreme-value draws behind each simulated labour supply elasticity in
* 4a-4d. FI adaptation (2026-10-05, tiinasav): moved here from 4a-4d.
global n_draws 100                  // elasticity draws per person
*
* em_input / em_output (PL: em_input / em_output, the model's own Input\ and
* Output\ folders): scratch folder for the Stata-exported EUROMOD input
* file and the wrapper script's own output file - FI's Python wrapper
* takes explicit paths, so both are the same folder and the original
* EUROMOD input dataset is never overwritten. Nested under $dir_reg_data
* like this pipeline's other scratch output.
global em_input "$dir_reg_data/euromod_ls"
global em_output "$dir_reg_data/euromod_ls"
cap mkdir "$em_input"
* ---------------------------------------------------------------------------

* FI adaptation (2026-09-28, tiinasav): settings of the new labour supply
* pipeline (labour_supply/do-files_FI/, run by "FI master-elast.do"), kept
* here per this file's "parameters belong in 00A" convention.
*
* ls_health_panel_year: SimPaths panel wave (swv) whose self-rated health
* (dhe) is merged onto the EUROMOD persons by id
* (do-files_FI/add_original_SILC_vars.do). Must equal the collection year
* of file_input (that file stops otherwise): the ids are EU-SILC's own
* and stay the same from year to year, so another wave would still match
* the persons who were in the panel that year, but with that year's
* health. labour_supply/test_id_match_euromod_panel_FI.do (2026-09-28):
* EUROMOD FI_2022_b1 against panel wave 2022 matched 20,551 of 20,585
* panel persons, all with the same sex and a consistent age.
global ls_health_panel_year "2022"
*
* ls_em_region_var: EUROMOD FI's region variable - drgn2, whose codes are
* the drgn1_lvlK codes above (FI19, FI1B, FI1C, FI1D). EUROMOD FI's own
* drgn1 (NUTS1) is 1 for all of mainland Finland (EUROMOD_FI.md), so it
* cannot be used. Must match Country.java's getRegionVariableName() for FI.
global ls_em_region_var "drgn2"
*
* ls_lowwage_threshold: hourly wage (EUR) splitting script 1's Heckman
* wage equations into a low-wage and a normal-wage group. PL splits at 10
* PLN/hour; PL's own comments give no rule for the number - they note
* Poland's 2019 average gross hourly wage (30.74 PLN) and minimum hourly
* wage (14.70 PLN), and the split sits below the minimum wage (PL's mean
* trimmed hourly wage in the data is 22.56 PLN, so 10 PLN = 0.44 x mean).
* Finland has no statutory minimum wage. A number here (EUR/hour)
* overrides ls_lowwage_pctile below; empty = use ls_lowwage_pctile.
global ls_lowwage_threshold ""
*
* ls_lowwage_pctile: FI adaptation (2026-09-30, tiinasav): percentile of
* the observed hourly wage (temp_obs_wage) of the workers in script 1's
* labour supply sample (temp_not_flexible = 0), women and men together as
* PL's single split, that script 1 uses as the low-wage threshold when
* ls_lowwage_threshold is empty (user decision 2026-09-30: the 10th
* percentile). Replaces PL's ratio 10 / 22.55925 x FI's mean trimmed
* hourly wage, which gave 10.65 EUR/hour in the 2026-09-29 run. The value
* used is printed and shown in the 11B report.
global ls_lowwage_pctile 10
*
* fi_ls_ben_b1/b2/b3: benefits EUROMOD FI takes from the input data - the
* observed amounts it passes through unchanged, as opposed to the ones it
* computes from its rules (the _s variables of its output) - for script
* 1's benefit counterfactual assumptions (moved here from FI master-elast.do;
* the adult children chain uses the same lists). PL's own lists (bcc
* bchunlp bma ysv / bed bsaot / pdi00 pdinw) are PL's EUROMOD variables.
* PL's rules:
*   b1: taken from the input data, compatible with work, depend on
*       yem/lhw -> set to 0
*   b2: taken from the input data, not compatible with work, do not
*       depend on yem/lhw -> must equal the observed amount in every
*       alternative (checked)
*   b3: taken from the input data, not compatible with work, received in
*       the observed state -> person dropped from the estimation sample
* (PL's own comments call these "not simulated"; this file says "taken
* from the input data" - both kinds of benefit are in EUROMOD's output.)
* FI adaptation (2026-09-30, tiinasav): filled from the benefit and pension
* variables of FI_2022_b1_2015_03_e2 with a recipient in the labour supply
* sample (beforeheckman.dta of the 2026-09-29 run) that EUROMOD FI_2021
* takes from the input data (no _s counterpart in its output). Computed by
* EUROMOD, so not listed: bed00 bunct bunmt bunnc bma bcc bch bsa00 bho00
* bhope (bma and bcc nevertheless in b3 since 2026-10-16, see below) and
* the national pension parts (pdimmtu_s poammtu_s psummtu_s).
* Not listed either: the aggregates bed bun bhl bfa bsa bho pdi poa (sums of the
* components below and above) and the months-of-receipt variables (*my).
* User to review; proposed by the rules above:
*   b1 (set to 0): bhl00 sickness allowance, bunot other unemployment
*      benefits - received for spells off work, paid in the observed state
*      only, mostly to people who also work;
*   b2 (kept): bedot other education benefits (as PL's bed), bfaot other
*      family benefits, bsaot other social assistance (as PL), bhoot other
*      housing benefits, poa00 earnings-related old-age pension, psu
*      survivors' pension, poaca pensioner's care allowance, pdida
*      disability allowance, pdica care allowance - independent of own
*      earnings and hours;
*   b3 (person dropped): pdi00 earnings-related disability pension, as PL
*      drops disability pension recipients (517 persons of the labour
*      supply sample in the 2026-09-29 run; alternative: b2, if partial
*      disability pensioners should stay in the sample).
* FI adaptation (2026-10-16, tiinasav): b3 also bma (parental allowance)
* and bcc (child home care allowance) - user decision 2026-10-16, as UK
* (bmaer bmana) and IT (bmals bmase) drop their maternity benefit
* recipients. EUROMOD FI computes both, but from inputs that are the same
* in every hours alternative (months of receipt, the observed state), so
* without this a recipient would get them at 37 and 50 hours too; and the
* observed 0 or low hours reflect the leave, not a labour supply choice.
* UK's and IT's lines add lhw == 0, but lhw is there the alternative's
* hours, so every recipient loses the 0-hour rows and the data structure
* check after the drops removes the person altogether - the same result
* as the b3 rule here. The amount tested is the observed one of the input data
* (copied into every alternative by the full_info merge of script 1).
* FI adaptation (2026-10-16, tiinasav): scripts 1 drop also the partner of
* a b3 recipient in a flexible couple (user decision 2026-10-16), for every
* b3 variable, pdi00 included.
* FI adaptation (2026-11-10, tiinasav): correction to the two notes above -
* EUROMOD FI_2021 computes bcc (bcc_fi, from its own rules, paid only if
* the input bcc is above 0) but not bma: no bma policy is on, so the input
* amount passes through as it is (user's em_unemp_vars_FI.py run
* 2026-11-10; labour_supply/arkisto/L1_L7_FI/00_inventaario.md, section O).
* FI adaptation (2026-11-10, tiinasav): bma and bcc out of the b3 lists
* again (user decision 2026-11-10: the recipients into the labour supply
* sample); fi_ls_family_alt.ado sets both by hours alternative.
* FI adaptation (2026-12-08, tiinasav): one rule of the family benefits
* (user decision 2026-12-08, CHANGES 943; first tested on the branch
* experimental/fam-leave-full-year, 2026-12-07): the family leave takes the
* whole year or none of it, as the hours choice in SimPaths, in the labour
* supply estimation and in the donors (donors_fullyear_FI.do) alike - none
* at hours above 0, where the earnings are those of a whole year; at 0
* hours the observed recipients' parental allowance for their own observed
* months and the home care allowance for the rest of the year to one
* parent with a child aged 1-2 (rules in fi_ls_family_alt.ado's header).
* In the simulation of 2026-12-07 the employment of the mothers of children
* under 3 had risen from 34 % to 49 % in the first year with the rule
* before it: the donors at hours above 0 kept their leave months and
* benefits, and SimPaths gave them on top of a whole year's earnings.
* Removed with the rule's settings (commit 2f6d705 still has them):
* ls_fam_alt (0 = the recipients dropped by the b3 lists, 1 = this rule,
* 2 = the observed leave in every hours alternative and work in the other
* months, the default 2026-11-10 to 2026-12-07), ls_fam_months (draw /
* mean / full), ls_fam_min_cell, ls_fam_seed and ls_fam_drop_leave (with 2:
* the recipients with at least 12 leave months dropped).
*
* ls_fam_bcc_base / ls_fam_flag_eur: FI adaptation (2026-11-10, tiinasav):
* settings of fi_ls_family_alt.ado (scripts 1, after fi_ls_unemp_alt.ado,
* and donors_fullyear_FI.do).
*   ls_fam_bcc_base: who gets the home care allowance at 0 hours - "all" =
*     every parent with a child aged 1-2 (non-take-up included, as among
*     the donors Java's 0-hour incomes come from); "rec" = only a family
*     (the person or the partner) with the allowance in the input data.
*   ls_fam_flag_eur: the bcc amount (EUR a month) of a parent who becomes a
*     recipient - bcc_fi reads the input amount only as the condition above
*     0 and computes the allowance itself (as ls_ub_flag_eur below).
global ls_fam_bcc_base "all"        // home care allowance at 0 hours to all parents with a child aged 1-2 (all) or recipients (rec)
global ls_fam_flag_eur 1            // amount flagging a new home care allowance recipient, EUR
* FI adaptation (2026-11-13, tiinasav): bedot (education benefits other
* than the study grant, e.g. the adult education allowance) moved from b2
* to b1 (user decision 2026-11-13). Under Finnish rules the adult education
* allowance is paid on study leave, is based on earlier earnings and is
* reduced by the earnings during the leave, so it does not go with work;
* kept as observed (b2) it was paid at 37 and 50 hours too. Variants
* prepared before this keep bedot in b2.
* FI adaptation (2026-11-13, tiinasav): bsaot (social assistance other than
* the basic social assistance that EUROMOD computes, bsa00: the
* supplementary and preventive social assistance) moved from b2 to b1 (user
* decision 2026-11-13). PL kept its bsaot in b2 as a one-off payment, but
* in Finland both are means-tested against all the family's income, so the
* amount depends on the earnings and the hours.
* FI adaptation (2026-11-13, tiinasav): bhoot (housing benefits other than
* the ones EUROMOD computes, bho00, bhosd and bhope - a residual, 46
* recipients in the input data) moved from b2 to b1 (user decision
* 2026-11-13): housing benefits are means-tested against income.
* FI adaptation (2026-11-16, tiinasav): pdi00 (disability pensions and the
* rehabilitation subsidy, full and partial) moved from b3 to b2 (user
* decision 2026-11-16). The flexible persons exclude those who report
* themselves pensioners or disabled (les 4 and 8), so the recipients left
* are mostly partial pensioners or on the rehabilitation subsidy; the
* pension is kept as observed in every alternative. Those of them who
* work part-time are dropped by fi_ls_pens_pt below.
* FI adaptation (2026-11-20, tiinasav): bed00 (the study grant of the income
* year) into b3 (user decision 2026-11-20): its
* flexible recipients are dropped, in a flexible couple together with the
* partner. The flexible persons exclude only those who report themselves
* students at the interview (les 6, 2022), while bed00 is the income year's
* (2021), so recipients who reported work or unemployment stayed in. At 0
* hours they got the labour market subsidy of fi_ls_unemp_alt.ado rule 6
* and EUROMOD then paid no study grant (ls_sim_benefits_by_model_FI.do, run
* 2026-11-20: L6 11.6 % with the grant at the observed hours, none at 0
* hours). A student partner who is not flexible (les 6) is not checked and
* keeps the observed grant in every alternative: it does not depend on the
* partner's income, and the household sums of that run were the same at 0
* and 37 hours. bed00 is computed by EUROMOD from the input amount; the
* drop tests the input amount (copied into every alternative).
global fi_ls_ben_b1 "bhl00 bunot bedot bsaot bhoot"
global fi_ls_ben_b2 "bfaot poa00 psu poaca pdida pdica pdi00"
* FI adaptation (2026-12-08, tiinasav): bma and bcc no longer by ls_fam_alt
* (removed, CHANGES 943): never in the b3 lists, which fi_ls_family_alt.ado
* checks
global fi_ls_ben_b3 "bed00"
* fi_ls_pens_pt: FI adaptation (2026-11-16, tiinasav): pensions whose
* flexible recipient is dropped when his or her observed hours class is
* part-time (bracket 1, 1-34 h), in a flexible couple together with the
* partner (user decision 2026-11-16: a partial pension combined with
* part-time work is not a free choice of hours). Every flexible group:
* L1-L7. Recipients at 0 hours or above 34 hours stay, with the pension
* as observed (b2). Empty = nobody dropped.
global fi_ls_pens_pt "pdi00 poa00"
* fi_ls_ben_b3_cpl: FI adaptation (2026-11-05, tiinasav): benefits for which
* script 1 drops a couple with only one flexible partner (temp_singles_dep,
* sheets SingleDep_Females / SingleDep_Males) whole, when either partner
* receives one - also the partner who is not flexible (user decision
* 2026-11-05). The persons living without a partner and the adult children
* are dropped as potential workers only (b3 above), the couples whose both
* partners are flexible whole (b3 above). Not pdi00: a partner unable to
* work is one of the reasons the partner is not flexible.
* FI adaptation (2026-11-10, tiinasav): empty (see above) - the couple
* stays, a partner who is not flexible keeps the observed amounts in every
* hours alternative.
* FI adaptation (2026-12-08, tiinasav): empty always; "bma bcc" with
* ls_fam_alt 0 until its removal (CHANGES 943).
global fi_ls_ben_b3_cpl ""
*
* FI adaptation (2026-09-29, tiinasav): run and model settings of the new
* labour supply pipeline that were set in FI master-elast.do or written
* into its scripts as numbers, moved here per this file's "parameters
* belong in 00A" convention (user's question 2026-09-29). Values
* unchanged. Ages that already have a global above are reused, not
* duplicated: age_becomes_semi_responsible (PH010 is asked from this age),
* age_form_partnership (script 1 lifts a partnered minor's age to it),
* age_max_dep_child (child indicator), age_seek_employment /
* age_force_retire (working-age sample), age_max_topcode (id test).
*
* ls_debug_share: debug subset - the share of households script 1 keeps
* from the EUROMOD input data right after import (whole households, so
* partner and parent links stay intact), between 0 and 1; 1 = full data.
* The households are taken evenly across idhh order (with 0.5 every
* second household), not at random, so no seed is needed and the subset
* is the same on every run. 2026-09-29: replaces ls_debug_max_hh (the
* first N households, N = 2000 while debugging since 2026-09-21), which
* left the Heckman selection samples too small (W1: 169 women); half the
* data at the user's request. MUST be 1 for a final, reportable run.
* Set to 1 (full data) later on 2026-09-29, at the user's request, to see
* whether the small health and education categories still cause problems
* in the Heckman samples with all households.
global ls_debug_share 1
*
* ls_adult_child_min_age: minimum age for script 1's adult-child flag
* (EUROMOD dag = age at the end of the income year) - PL's 17.
* FI adaptation (2026-10-13, tiinasav): age_becomes_responsible (18, Java's
* AGE_TO_BECOME_RESPONSIBLE) instead of PL's 17 (user decision). Java keeps
* younger persons as dependent children in their parents' benefit unit, so
* the adult children's models L6 / L7 never apply to them. The flag only
* selects the L6 / L7 estimation samples (adult children 2 and 3); the
* split of the EUROMOD households in adult children 1 uses its own age,
* age_seek_employment.
global ls_adult_child_min_age ${age_becomes_responsible}
*
* ls_adult_child_parent_gap: script 1 does not flag a person as an adult
* child when every co-resident parent is at most this many years older -
* PL's 15.
global ls_adult_child_parent_gap 15
*
* ls_elderly_partner_age: age from which script 1's temp_p_elderly counts
* a partner as elderly - PL's 70.
global ls_elderly_partner_age 70
*
* ls_wage_pctile_low / ls_wage_pctile_high / ls_wage_trim: how script 1
* handles outlying observed hourly wages of workers before the Heckman
* wage equations. The two percentiles are the cut points (PL's 1 and 99).
* ls_wage_trim chooses what happens beyond them:
*   0 = winsorise (default, PL's active code): a wage below / above the
*       cut point is replaced by the cut point's value; nobody is dropped.
*   1 = trim (PL's commented-out alternative): a worker whose wage is
*       outside the cut points is dropped TOGETHER WITH THEIR WHOLE
*       HOUSEHOLD (user decision 2026-09-29), so no partner or child is
*       left in the data without them. PL's own version dropped only the
*       person.
* (User decisions 2026-09-29: cut points moved here; trimming added as an
* option, whole households.)
global ls_wage_pctile_low 1
global ls_wage_pctile_high 99
global ls_wage_trim 0
*
* ls_othinc_pctile_low / ls_othinc_pctile_high: FI adaptation (2026-11-20,
* tiinasav): 4a-4d drop the cases whose other market income (EUROMOD's
* ils_origy - ils_earns: capital and property income, private pensions and
* transfers) in the observed alternative is below the low or above the
* high percentile (weighted by dwt, within sex in L1/L2, L4/L5 and L6/L7;
* couples together in L3), with all their alternatives (user decision
* 2026-11-20; do-files_FI/ADO/fi_ls_othinc_trim.ado). The amount is the
* household's whose income is the model's (L6/L7: the adult child's own).
* Why: 11B's income by type graph showed L1 women with two children at a
* mean other market income of about 10,000 EUR a month; such income does
* not vary with the hours, but a few very large amounts can carry the
* income squared and leisure x income coefficients. Empty = no cut on
* that side. Changes only the estimation (4a-4d), not the data
* preparation.
global ls_othinc_pctile_low 1
global ls_othinc_pctile_high 99
*
* ls_wage_lowtail_eur: FI adaptation (2026-10-02, tiinasav): hourly wage
* limits (whole EUR) for the low-tail table of the observed hourly wage in
* the 11B report (script 1, before the cut points above): the share of
* workers below each limit, by sex. For checking which lowest wages the
* data imply against Statistics Finland's hourly earnings, and whether a
* floor is needed (user's question, 2026-10-02). Only for the report;
* changes no estimate.
global ls_wage_lowtail_eur "3 5 8 10"
*
* ls_wage_ref_*: FI adaptation (2026-10-02, tiinasav): Statistics Finland's
* hourly earnings of employees (total earnings per paid hour, whole
* country, all sectors), 1st decile and median by sex, for the same
* low-tail table. Source: StatFin 15b4 (Palkkarakenne), 2024 - the only year
* the table has; retrieved 2026-10-02, copy in
* source_data_external/wages/15b4_tuntiansiot_desiilit_2024.csv. 11B scales
* them to the EUROMOD data's income year (policy_year) with the
* earnings level index ati_YYYY below (StatFin 14uu, 1964 = 100; copy in
* source_data_external/wages/14uu_ansiotasoindeksi_2020-2024.csv), which
* assumes the 1st decile grew as fast as the average. Update both when
* palkkarakenne publishes a new year or policy_year changes.
* FI adaptation (2026-11-11, tiinasav): ati_2020 added (StatFin 14uu,
* retrieved 2026-11-11, table updated 2026-10-15; 2021-2022 unchanged) for
* ls_ub_lag_wage prev (fi_ls_unemp_alt.ado), which needs the year before
* policy_year's too.
global ls_wage_ref_year 2024
global ls_wage_ref_p10_all   13.68
global ls_wage_ref_p10_men   14.09
global ls_wage_ref_p10_women 13.40
global ls_wage_ref_med_all   20.21
global ls_wage_ref_med_men   21.60
global ls_wage_ref_med_women 19.20
* ls_wage_ref_ft_* / ls_wage_ref_pt_*: FI adaptation (2026-11-23, tiinasav):
* the same hourly earnings (total earnings per paid hour, whole country, all
* sectors, ls_wage_ref_year 2024) for full-time and part-time employees
* separately, 1st decile and median by sex. Source: StatFin 15ax
* (Palkkarakenne, Palkansaajan työaika = Kokoaikatyö / Osa-aikatyö),
* retrieved 2026-11-23, copy in
* source_data_external/wages/15ax_tuntiansiot_tyoaika_2024.csv. 11B
* compares them with the observed and the hypothetical hourly wage by hours
* class (labour_supply/do-files_FI/diagnostics/ls_income_obs_hyp_FI.do):
* part-time with the 1-34 h class, full-time with 35+ h, scaled to the
* income year with ati_YYYY as the 15b4 figures above. Update with them.
global ls_wage_ref_ft_p10_all   14.70
global ls_wage_ref_ft_p10_men   15.16
global ls_wage_ref_ft_p10_women 14.34
global ls_wage_ref_ft_med_all   21.27
global ls_wage_ref_ft_med_men   22.68
global ls_wage_ref_ft_med_women 20.08
global ls_wage_ref_pt_p10_all   12.06
global ls_wage_ref_pt_p10_men   12.05
global ls_wage_ref_pt_p10_women 12.07
global ls_wage_ref_pt_med_all   17.46
global ls_wage_ref_pt_med_men   17.89
global ls_wage_ref_pt_med_women 17.22
global ati_2020 3313
global ati_2021 3393
global ati_2022 3475
global ati_2023 3623
global ati_2024 3745
*
* w08_sf2021_*: FI adaptation (2026-11-24, tiinasav): Statistics Finland's
* hourly earnings of employees in 2021 (total earnings per paid hour, whole
* country, all sectors and occupations), 1st decile, median and mean, for
* regression_estimates/FI/diag_08_ot_test_FI.do (external validation of the
* 08 wage equations in the income year 2021, without index scaling).
* Source: StatFin_Passiivi 13rq_2021 (all / full-time / part-time) and
* 13rr_2021 (men / women), Palkkarakenne 2021, retrieved 2026-11-24; copy in
* source_data_external/wages/13rq_13rr_tuntiansiot_2021.csv. The 2021
* tables do not cross sex with full-/part-time (15ax does, from 2024 on).
global w08_sf2021_p10_all    13.19
global w08_sf2021_med_all    18.88
global w08_sf2021_mean_all   21.63
global w08_sf2021_p10_ft     13.86
global w08_sf2021_med_ft     19.70
global w08_sf2021_mean_ft    22.48
global w08_sf2021_p10_pt     11.45
global w08_sf2021_med_pt     15.56
global w08_sf2021_mean_pt    17.72
global w08_sf2021_p10_men    14.00
global w08_sf2021_med_men    20.77
global w08_sf2021_mean_men   23.79
global w08_sf2021_p10_women  12.77
global w08_sf2021_med_women  17.66
global w08_sf2021_mean_women 19.84
*
* w08_trim_lo_pct: FI adaptation (2026-11-25, tiinasav): lower-tail trim of
* regression_estimates/FI/08_reg_wages_FI.do (user decision 2026-11-25,
* after diag_08_ot_test_FI.do): hourly wages below this percentile of the
* employees' wages (panel obs_selfemp != 1, all years pooled) are left out
* of both stages of the W1 equations. 1 = the 1st percentile (2.29 EUR an
* hour in 2021 euros in the test). Empty stops 08.
global w08_trim_lo_pct 1
*
* w08_selfemp_terms: FI adaptation (2026-11-30, tiinasav): 1 = the W1 wage
* equations of 08_reg_wages_FI.do include a self-employment dummy and its
* shifts for part-time and long hours (diag_08_ot_test_FI.do's versions _d and
* _c); they are estimated but not exported, so Java predicts every wage as an
* employee's, and the RMSE comes from the employees' residuals. 0 = no
* self-employment term (the equations deployed on 2026-11-25). User decision
* 2026-11-30: 1 was tried and did not remove the first-year drop in
* simulated employment (the cause was the labour supply placeholder file), so
* back to 0 for now. The final choice waits for a comparison of the other
* outputs the wage equations affect (incomes, poverty, partner matching, the
* income quintiles used by other models). The labour supply utility models are
* estimated with the wages of 0; with 1 they would have to be estimated again.
global w08_selfemp_terms 0
*
* ls_idtest_wave_span / ls_idtest_age_tol / ls_idtest_hhsize_tol:
* labour_supply/test_id_match_euromod_panel_FI.do - how many panel waves
* either side of ls_health_panel_year it compares, and how far a match may
* be from the expected age difference (years) and from the EUROMOD
* household size (persons) and still count as plausible.
global ls_idtest_wave_span 1
global ls_idtest_age_tol 1
global ls_idtest_hhsize_tol 1
*
* ls_heck_se_flag: fi_heckman_diag.ado (called after every heckman in
* script 1) flags a coefficient whose standard error is above this, or
* missing, in the 11B report. The coefficients are on the log-wage and
* probit scales, where a standard error of 10 is already implausible: the
* debug run's W1 selection equation had about 205 for the health dummies
* and the constant (separation), its other standard errors under 1.2.
global ls_heck_se_flag 10
*
* ls_small_cell: the 11B report's cross-tabulations of the labour supply
* sample (health, education and region by sex and wage group) highlight a
* cell with fewer persons than this (and an empty cell in red): the
* categories that can make a Heckman selection probit or wage equation
* break down (user's request 2026-09-29).
global ls_small_cell 10
*
* ls_drop_unmatched_hh: 1 = script 1 drops every EUROMOD household none of
* whose members is in the SimPaths panel wave ls_health_panel_year (the
* id-link test's "In EUROMOD only" households, 416 of 9,069 in 2022:
* removed by the SimPaths data construction or never in the panel files),
* so that no adult's health has to be filled in by the most-likely-category
* model; 0 = keep them and fill in their health. The other direction needs
* no switch: every panel household of the wave is in the EUROMOD data.
* (User decision 2026-09-29: drop households found in only one data set.)
global ls_drop_unmatched_hh 1
*
* ls_lhw_selfrep: FI adaptation (2026-11-30, tiinasav): 1 = script 1 sets
* the observed weekly hours lhw to 0 for a person whose hours EUROMOD
* imputed (lhw_f 4: no hours at the interview) and who reported at the
* interview not being employed (the panel wave's les_c4 2-4, by the same
* id link as the health). EU-SILC asks pl060 only of the self-reported
* employed (pl032 1), so EUROMOD's lhw for the others comes from the
* income year's earnings: in FI_2022_b1, 91 % of the mothers of a child
* born in the income year with hours had imputed hours. The starting
* population sets the hours of the self-reported not employed to 0
* (02_create_variables_FI.do), so with 1 the choice of the utility models
* follows the same definition. 0 = EUROMOD's lhw as it is (PL). (User
* decision 2026-11-30.)
global ls_lhw_selfrep 1
*
* ls_child_terms: FI adaptation (2026-12-01, tiinasav): child terms,
* leisure x 1[the youngest child is aged 0 / 1 / 2], in the couples' utility
* model (L3, script 4c). The youngest child is own or the partner's, as in
* Java's benefit unit, and its age is the age at the interview from the
* panel wave ls_health_panel_year (script 1, temp_ych_int): the age the
* starting population has and Java adds one to each year (EUROMOD's dag is
* the age at the end of the income year, up to a year less). Meant with
* ls_lhw_selfrep 1: with EUROMOD's imputed hours the mothers at home look
* as if they worked. The estimates are judged in 11B's table "Employment
* by the youngest child's age" before the workbook goes to input/FI.
*   0 = no child terms (run A of 2026-12-01).
*   1 = both partners': FemaleLeisure_YoungestChild0-2 and
*       MaleLeisure_YoungestChild0-2 on the Couples sheet (run B of
*       2026-12-02; Java reads them, BenefitUnit.java).
*   2 = the woman's only, FemaleLeisure_YoungestChild0-2 (run C of
*       2026-12-03: the man's three were not significant in run B, z -1.32 /
*       -0.77 / 1.24, jointly p about 0.28); Java treats the missing men's
*       rows as 0.
* FI adaptation (2026-12-03, tiinasav): child terms only in L3 (user
* decision 2026-12-03). Until then 4a and 4b (L1, L2, L4, L5) had them too,
* but their samples had 1-7 persons per age (run A of 2026-12-01: L1 women
* 1 / 3 / 2 with a youngest child aged 0 / 1 / 2, L4 women 4 / 3 / 0, L5 men
* 2 / 7 / 6; L3 95 / 70 / 54 couples), so none was estimated in run B.
* FI adaptation (2026-12-03, tiinasav): 1, run B's setting, was made the
* default on 2026-12-03 (until then the value here was 0 and run B was run
* with 1 set by hand).
* FI adaptation (2026-12-03, tiinasav): 2, run C's setting, is the default
* (user decision 2026-12-03, after comparing runs B and C in 11B: dropping
* the man's terms leaves the other coefficients within 0.3 standard errors
* and the mothers' and the group fit as they were; only the fathers of
* children aged 0-2 fit less well, cells of 54-95 couples).
global ls_child_terms 2
*
* ls_child_min_n: FI adaptation (2026-12-01, tiinasav): with ls_child_terms
* 1 or 2, 4c warns when fewer than this many couples have a youngest child
* of an age, or when all or none of the partners with a child term work:
* its coefficient then rests on few cases or cannot be estimated. A warning
* only, the terms stay in the model. (Until 2026-12-03 4a and 4b also left
* such a term out of L1, L2, L4 and L5.)
global ls_child_min_n 20
*
* ls_child_copy: FI adaptation (2026-12-08, tiinasav): 1 = the woman's
* child terms of L3 (FemaleLeisure_YoungestChild0-2 on the Couples sheet)
* are copied as they are onto the sheets of L1 (Single_female, script 4a)
* and L4 (SingleDep_Females, script 4b) by script 4e ("4e-child terms to
* L1 and L4_FI.do"), which FI master-elast.do runs after 4a-4d (user
* decision 2026-12-08: "v1" of diagnostics/ls_child_terms_L1L4_FI.do). The
* samples of L1 and L4 have 1-7 mothers per child age, too few to estimate
* the terms, and without them L1 and L4 predicted 87 % and 47 % of the
* mothers of a youngest child aged 0 to work (observed 0 % and 3 %; the
* diagnostic's run of 2026-12-08). The other coefficients of L1 and L4 stay
* as 4a and 4b estimate them, without the terms; the copied rows get L3's
* variances and covariance 0 with the other rows. 4e also redoes 11B's fit
* of the L1 and L4 women by the youngest child's age and by group with the
* terms. Needs ls_child_terms 1 or 2. 0 = no copy: L1 and L4 without child
* terms, as until 2026-12-08.
global ls_child_copy 1
*
* ls_l12_drop_others: FI adaptation (2026-11-16, tiinasav): 1 = script 1
* drops the whole household of a flexible person without a partner
* (temp_singles_indep, groups L1/L2) when it has members other than that
* person and his or her own children under age_becomes_responsible (user
* decision 2026-11-16). The income of the labour supply models is the
* household's (script 2a: ils_dispy summed over idhh), so e.g. the
* pensions of parents in the same household counted as the person's
* income, while Java's is the benefit unit's and an adult forms a benefit
* unit of their own from age_becomes_responsible. 0 = keep them (as before
* 2026-11-16). Takes effect in variants prepared after the change.
* FI adaptation (2026-11-16, tiinasav): set to 0 for now (user decision
* 2026-11-16, later the same day). The persons it drops go to the adult
* children chain, and until its household copies (ls_ac_hh_copy below) are
* verified on a real run, the adult children there may lose the labour
* market subsidy's means test against the parents' income that they have
* in this chain (their parents are in the same EUROMOD household here).
* FI adaptation (2026-11-19, tiinasav): back to 1 (user decision
* 2026-11-19). The adult children's model now borrows L1/L2's income terms
* (L1-L7 validation, step VAL, now in labour_supply/arkisto/), so L1/L2
* must not hold adult children whose income is the household's with their
* parents' incomes. The household
* copies of ls_ac_hh_copy have been in every adult children run since
* 2026-11-16 (S3 read the parents' incomes from them). Takes effect in
* the variants prepared after this change.
global ls_l12_drop_others 1
*
* ls_ac_hh_copy: FI adaptation (2026-11-16, tiinasav): 1 = adult children 1
* gives each adult child (temp_singles_indep == 1 and temp_adultchildflag ==
* 1) a copy of the other members of his or her original household in the
* EUROMOD run, with the parent links kept (user decision 2026-11-16), so
* that EUROMOD FI means-tests the labour market subsidy against the
* parents' income (bunmt_fi: GetParentsIncome over tu_household_fi when
* idfather > 0 or idmother > 0; the subsidy falls by 50 % of the parents'
* income above 1,781 EUR/month in FI_2021, to 50 % at least) and computes
* the general housing allowance for the whole dwelling. The copies keep
* their observed hours and earnings in every alternative. The adult
* child's income stays his or her own (with own children): adult
* children 2 and 3 leave the copies out of hhcon. 0 = PL's split only
* (every adult a household of his or her own, no parents in EUROMOD).
global ls_ac_hh_copy 1
*
* ls_elast_wage_factor: FI adaptation (2026-10-05, tiinasav): gross wage
* multiplier of the elasticity runs (3a, 3b, adult children 3: yivwg, yem
* and yse times this factor) - PL's 1.1, a 10 % increase. 4a-4d divide the
* simulated hours change by (factor - 1), so the elasticity follows any
* change here (PL: a hardcoded 10 * (...)).
global ls_elast_wage_factor 1.1     // wage x 1.1 in elasticity runs
*
* ls_seed / ls_seed_draws: FI adaptation (2026-10-05, tiinasav): random
* seeds of the labour supply pipeline, PL's values. ls_seed: script 1, 2a,
* 2b, adult children 1 and 2, and the estimation part of 4a, 4b and 4d (the
* wage imputation draws and sampling). ls_seed_draws: the elasticity draws
* of 4a-4d.
global ls_seed 1                    // seed: samples, wage draws
global ls_seed_draws 339487731      // seed: elasticity draws
*
* ls_ben_invar_tol: FI adaptation (2026-10-05, tiinasav): largest allowed
* difference (EUR per month) between a person's benefit in an hours
* alternative and its mean over their alternatives, in script 1's and
* adult children 1's check that the benefits taken from the input data
* (fi_ls_ben_b2) stay the same across hours choices - PL's 0.1.
global ls_ben_invar_tol 0.1         // benefit check tolerance, EUR
*
* ls_unemp_alt: FI adaptation (2026-10-14, tiinasav): the unemployment
* benefits scripts 1 and adult children 1 give EUROMOD FI in each hours
* alternative (do-files_FI/ADO/fi_ls_unemp_alt.ado; user decisions
* 2026-10-14). EUROMOD FI_2021 pays the earnings-related allowance (bunct),
* the basic allowance (bunnc) and the labour market subsidy (bunmt) only to
* a person with the input data's amount above 0, for the input data's
* months of receipt and whatever the hours, or to a new unemployed person
* flagged by its LMA add-on; it does not read les
* (labour_supply/em_unemp_vars_FI.py, run 2026-10-14).
*   0 = the input data's benefits in every hours alternative (as before)
*   1 = none at hours above 0; at 0 hours the observed recipients 12 months
*       of their observed kind (the earnings-related or basic allowance
*       first, the labour market subsidy for the rest), the observed
*       employees the earnings-related allowance if they meet the work
*       condition, else the labour market subsidy (12 months less the
*       waiting period)
*   2 = as 1, and at part-time hours (below ls_sov_max_hours_YYYY) the
*       kind received at 0 hours, adjusted to the earnings: the
*       earnings-related and basic allowance by fi_ls_unemp_adj.ado with
*       the rules below, the labour market subsidy by EUROMOD's own means
*       test of the earnings (75 % above 311 EUR a month in FI_2021; user
*       decision 2026-10-15). Scripts 1 and adult children 1 then run
*       EUROMOD twice: the first run gives each person's full monthly
*       allowance at 0 hours (fi_ls_unemp_level.ado), which the elasticity
*       runs reuse.
* FI adaptation (2026-11-20, tiinasav): default 1 (user decision
* 2026-11-20, previously 2): the model chosen in the L1-L7 work of
* 2026-11 has no adjusted benefit at hours above 0. EUROMOD FI_2021 has no
* adjusted allowance of its own, and the one of value 2 is this pipeline's
* own approximation; with ls_ub_elig_lag 1 the benefit at 0 hours is the
* lagged eligibility of rules 5-7 and 9. Value 2 stays available.
global ls_unemp_alt 1               // unemployment benefits by hours alternative
*
* ls_ub_employed: FI adaptation (2026-10-15, tiinasav): with ls_unemp_alt 1
* or 2, whether an observed employee without an unemployment benefit gets
* one in the hours alternatives (fi_ls_unemp_alt.ado rules 3 and 4).
*   0 = no: no unemployment benefit in any hours alternative. The observed
*       recipients' rules are the same with 0 and 1.
*   1 = yes: the earnings-related allowance or the labour market subsidy at
*       0 hours, and with ls_unemp_alt 2 the adjusted one at part-time
*       hours (user decisions 2026-10-14)
* FI adaptation (2026-10-16, tiinasav): default 0 (user decision
* 2026-10-16, previously 1). Rules 3 and 4 are assigned by the observed
* choice: the work condition is read from the same year's earnings, so the
* benefit at 0 hours goes exactly to those who chose work and lowers their
* income gain from work. With 1 (run of 2026-10-15) the marginal utility of
* income was negative for nearly all of L1-L7; with 0 (run of 2026-10-16)
* for none of L1-L5 and for 52 % of L6/L7. Rules 3 and 4 stay in the ado
* for a later version that reads the work condition from the previous
* year (the EU-SILC panel) instead of the observed choice.
global ls_ub_employed 0             // observed employees: unemployment benefit at 0 hours
*
* ls_ub_elig_lag: FI adaptation (2026-10-16, tiinasav): with ls_unemp_alt 1
* or 2, who gets an unemployment benefit at 0 hours (fi_ls_unemp_alt.ado;
* user decision 2026-10-16, a trial).
*   1 = every flexible person, by the previous panel wave's activity status
*       (the SimPaths panel's l1_les_c4, through add_original_SILC_vars.do):
*       employed - the earnings-related allowance with the waiting period
*       and the karenssi (rule 5); not employed - the labour market subsidy
*       for 12 months (rule 6). A person not in the previous wave is drawn
*       employed or not by a logit on education, region and sex. The
*       observed benefit receipt is not used, and ls_ub_employed has no
*       effect.
*   0 = as before 2026-10-16: the observed recipients (rule 2), and the
*       observed employees with ls_ub_employed = 1 (rules 3 and 4).
* Why: rules 2-4 take who gets a benefit from the same year's observations,
* so the benefit at 0 hours is assigned by the observed choice (endogenous
* eligibility): with the employees (ls_ub_employed 1) the marginal utility
* of income turned negative; without them the recipients' work gain alone
* is lowered. The previous wave's status is measured before the choice and
* applied by one rule to everyone. To go back: 0 here (the code of rules
* 2-4 is unchanged; last commit before the trial 4bebe9c).
global ls_ub_elig_lag 1             // benefit at 0 hours by the previous wave's status (1) or the observed year (0)
*
* ls_ub_lag_kind: FI adaptation (2026-11-06, tiinasav): with ls_ub_elig_lag
* 1 and ls_unemp_alt 1, what the rules give at 0 hours (user decision
* 2026-11-06, the benefit rules compared in the L1-L7 work,
* labour_supply/arkisto/L1_L7_FI/). fi_ls_unemp_alt.ado; empty counts as
* full.
*   full  = rules 5 and 6: employed in the previous wave - the
*           earnings-related allowance; not employed - the labour market
*           subsidy (the default, the chosen model)
*   basic = the labour market subsidy for everyone, also those employed in
*           the previous wave (rule 7, with the waiting period and the
*           karenssi) - no earnings-related allowance for anyone
*   none  = no unemployment benefit at 0 hours (rule 8)
global ls_ub_lag_kind "full"        // rules at 0 hours with ls_ub_elig_lag 1: full, basic or none
* ls_ub_lag_wc: FI adaptation (2026-11-10, tiinasav): with ls_ub_elig_lag 1
* and ls_ub_lag_kind full, 1 = the earnings-related allowance at 0 hours
* (rule 5) only if EUROMOD's own work condition holds on the observed
* liwmy and liwwh, as rules 3 and 4 check it (min(liwmy x
* ls_ub_qpertot_YYYY / 12, liwwh months) >= ls_ub_qpermin_YYYY); a person
* employed in the previous wave who fails it gets the labour market
* subsidy for the months of rule 5 (rule 7: waiting period and karenssi)
* (user decision 2026-11-10). Rule 7 rather than rule 6 (subsidy 12
* months): in the act of 2021 (tyottomyysturvalaki 1290/2002, versions
* 2020/1271 and 2021/1015 at finlex.fi, read 2026-11-10) the 90 days of
* chapter 2 a section 1 (resigning without a valid reason) concern the
* "tyottomyysetuus", which chapter 1 section 5 defines as the
* unemployment allowance and the labour market subsidy, and chapter 7
* section 10 has the subsidy's own waiting period of five working days;
* the coronavirus waiver of the waiting period covered periods starting
* 16.3.-31.12.2020 only. 0 = no check, every person employed in the
* previous wave gets the earnings-related allowance (the rule before
* 2026-11-10). Fund membership is not in the data and is not checked.
* FI adaptation (2026-11-11, tiinasav): 0 also means that employment in the
* previous panel wave (les_c4) counts as the work condition (user decision
* 2026-11-11).
* FI adaptation (2026-11-20, tiinasav): default 0 (user decision
* 2026-11-20, previously 1): the setting of the model chosen in the L1-L7
* work of 2026-11.
global ls_ub_lag_wc 0               // work condition of the earnings-related allowance with ls_ub_lag_kind full (1) or none (0)
* ls_ub_lag_wage: FI adaptation (2026-11-11, tiinasav): with ls_ub_elig_lag
* 1 and ls_ub_lag_kind full, the wage basis (yempv) of the earnings-related
* allowance of rule 5 (user decision 2026-11-11, the L1-L7 work,
* labour_supply/arkisto/L1_L7_FI/):
*   ft   = own earnings in the full-time alternative of the income year
*          (the rule before 2026-11-11);
*   prev = the wage before the income year, as the allowance is based on
*          the wage before unemployment: the previous panel wave's employee
*          cash income per month worked (panel l1_ypl_ub_mnth,
*          data_construction/FI 02, CHANGES entry 924; at
*          panel wave 2022 the income of 2020, nominal euros); where it is
*          missing or 0, the earnings in the full-time alternative scaled
*          to the previous year with the earnings level index
*          ati_<year - 1> / ati_<year> below (year = the legislation year
*          of policy_year, fi_ls_ub_year.ado).
* FI adaptation (2026-11-20, tiinasav): default prev (user decision
* 2026-11-20, previously ft): the setting of the model chosen in the L1-L7
* work of 2026-11. It needs the panel variable l1_ypl_ub_mnth (data
* construction 02, 2026-11-11, CHANGES entry 924).
global ls_ub_lag_wage "prev"        // wage basis of rule 5: ft (full-time alternative) or prev (previous year)
*
* ls_ub_member: FI adaptation (2026-11-17, tiinasav): unemployment fund
* membership in rule 5 of fi_ls_unemp_alt.ado (ls_ub_elig_lag 1,
* ls_ub_lag_kind full; user decision 2026-11-17). 1 = a person employed in
* the previous wave gets the earnings-related allowance at 0 hours only if
* a member, else the basic allowance (rule 9): observed with the
* earnings-related allowance in the income year = member, with the basic
* allowance = not; the others drawn with the probability of a logit among
* those observed recipients (age group, education, the previous wave's
* wage quartile where the data has it; seed ls_seed + 1). The data has no
* membership: the L1-L7 report of 2026-11-16 (L1_L7_FI_2026-11-13, section 11)
* gave 82.8 % with the earnings-related allowance among the recipients of
* either, from 40 % under 25 to 94 % at 55+ and from 76 % to 88 % by
* education (both p < 0.001; sex p = 0.58, work history p = 0.26 given
* age). 0 = everyone a member (before 2026-11-17).
* FI adaptation (2026-11-17, tiinasav): the adult children chain's model is
* estimated on the recipients of both chains (user decision 2026-11-17;
* fi_ls_unemp_alt.ado's memsave / memadd). Tested with
* labour_supply/arkisto/do-files_FI/diagnostics/ls_ub_member_test_FI.do (pseudo
* R2 0.19, AUC 0.78 out of sample; sex, sex x education and the other
* regressors tried add little) and compared with the register (Kauhanen
* 2021, Labore Raportteja 44): 85.5 % members among the wage earners who
* meet the work condition in 2011-2017, the model 86.3 % for the
* employees of these data.
global ls_ub_member 1
*
* ---------------------------------------------------------------------------
* UNEMPLOYMENT BENEFIT RULES BY POLICY YEAR (labour supply)
* FI adaptation (2026-10-15, tiinasav): user decision 2026-10-15 - the rules
* fi_ls_unemp_alt.ado and fi_ls_unemp_adj.ado apply are kept here by
* legislation year, as <name>_YYYY. The ados take YYYY from policy_year
* (FI_2021 gives 2021) and stop, naming the missing global, if the year has
* no values. To add a year: copy the _2021 lines, rename them _YYYY and fill
* in that year's values from their sources (EUROMOD's constants of system
* FI_YYYY with labour_supply/em_var_readers_FI.py; the legislation).
*
* EUROMOD FI_2021's own constants (ConstDef_fi, read with
* em_var_readers_FI.py, user run 2026-10-14):
* ls_ub_qpermin_YYYY / ls_ub_qpertot_YYYY: work condition UB_QperMin /
* UB_QperTot, months - bunct_fi function 8: min(liwmy x UB_QperTot / 12,
* liwwh) >= UB_QperMin; fi_ls_unemp_alt.ado applies it to the observed
* employees at 0 hours, as EUROMOD does not check it for a recipient in
* the input data. 2021: 6 months of work within 28 months, so a full-year
* worker meets it with a work history of at least 6 months.
* ls_ub_wait_days_YYYY / ls_ub_days_in_m_YYYY: waiting period
* (bun_wait_per, days) and payment days a month (bun_days_in_m); a new
* unemployed person's months of receipt are 12 - wait / days, as EUROMOD's
* LMA route deducts them (user decision 2026-10-15): 11.77 months in 2021
* before the karenssi below.
global ls_ub_qpermin_2021 6          // work condition: minimum months (EUROMOD UB_QperMin)
global ls_ub_qpertot_2021 28         // work condition: review period, months (EUROMOD UB_QperTot)
global ls_ub_wait_days_2021 5        // waiting period, days (EUROMOD bun_wait_per)
global ls_ub_days_in_m_2021 21.5     // payment days a month (EUROMOD bun_days_in_m)
* ls_ub_karenssi_days_YYYY: FI adaptation (2026-10-16, tiinasav): the
* karenssi of resigning without a valid reason, calendar days from the end
* of the employment (user decision 2026-10-16). Source: the unemployment
* security act (työttömyysturvalaki 1290/2002) chapter 2a section 1
* subsection 1 point 1, as amended by 128/2019 (in force in 2021): no
* benefit for 90 days. It applies to all three benefits. Only rules 3 and 4
* of fi_ls_unemp_alt.ado use it (observed employees at 0 hours, i.e. with
* ls_ub_employed = 1): the choice of 0 hours is taken as resigning, so
* their months of receipt are 12 - wait / days_in_m - karenssi x 12 / 365,
* 8.81 months in 2021. Not modelled: a valid reason (which removes the
* karenssi) and the 60-day karenssi of a dismissal for the employee's own
* fault (point 2).
global ls_ub_karenssi_days_2021 90   // karenssi of resigning without a valid reason, calendar days
*
* Adjusted benefit of part-time work (soviteltu päiväraha), ls_unemp_alt 2.
* EUROMOD FI_2021 has none: no switched-off function of the bun policies
* adjusts to earnings (em_unemp_vars_FI.py, user run 2026-10-15). So
* fi_ls_unemp_adj.ado computes it for each month, adjusted = max(0, full -
* ls_sov_rate x max(0, earnings - that month's protected amount)), for the
* earnings-related allowance also adjusted + earnings <= ls_sov_cap x the
* allowance's wage basis (yempv), and takes the mean of the 12 months.
* Values of 2021 given by the user (2026-10-15): 50 % of the earnings above
* the protected amount; protected amount 500 EUR a month in January to
* November 2021 (temporarily raised from 300) and 300 EUR in December; cap
* 100 % of the wage basis in 2021 (normally 90 %).
* ls_sov_max_hours_YYYY: weekly hours up to which part-time work gives the
* adjusted benefit - the law's part-time work of at most 80 % of the
* field's full-time hours (about 30 of 37.5); with the representative
* hours 17, 37 and 50 any value from 17 to 36 gives the same result.
global ls_sov_rate_2021 0.5          // reduction per EUR of earnings above the protected amount
global ls_sov_protect_2021 "500 500 500 500 500 500 500 500 500 500 500 300"   // protected amount EUR a month, January to December
global ls_sov_cap_2021 1             // adjusted benefit + earnings <= cap x wage basis (earnings-related allowance)
global ls_sov_max_hours_2021 30      // part-time limit of the adjusted benefit, weekly hours
* ---------------------------------------------------------------------------
*
* ls_ub_flag_eur: FI adaptation (2026-10-14, tiinasav): the amount (EUR a
* month) fi_ls_unemp_alt.ado and fi_ls_unemp_adj.ado give bunct, bunnc or
* bunmt of a person who becomes a recipient without an observed amount.
* EUROMOD FI's unemployment benefits read the amount only as the condition
* above 0 and compute the benefit themselves (em_unemp_vars_FI.py). The
* disposable income ils_dispy and the benefits ils_ben contain only the
* simulated amounts (bunct_s, bunnc_s, bunmt_s), not the input amounts
* (user's check of FI_2021's income lists, 2026-10-15); the input amounts
* are only in il_bed00 and il_bed00_elig - the student's own income limit
* and eligibility of the study grant (bed00_fi functions 7-8), not the
* parents' income test (il_bed00_par) - and in ils_origrepy.
global ls_ub_flag_eur 1             // amount flagging a new recipient, EUR
*
* vcv_eig_tol: FI adaptation (2026-10-05, tiinasav): eigenvalue tolerance
* of the covariance-matrix checks before an estimate is exported: a
* largest eigenvalue, or a smallest / largest ratio, below this stops the
* run as near-singular / ill-conditioned. Shared by labour supply script 1
* (its four Heckman blocks) and regression_estimates/FI/01_reg_education_FI.do;
* PL's 1.0e-12 in both.
global vcv_eig_tol 1.0e-12          // VCV singularity tolerance
*
* ls_wage_source / ls_wage08_wb / ls_java_min_hours_ft: FI adaptation
* (2026-10-07, tiinasav): the hourly wage behind the labour supply hours
* alternatives (user decision 2026-10-07, after the test
* arkisto/do-files_FI/diagnostics/ls_4a_wage08_test_FI.do turned the
* income coefficients of
* L1-L2 positive). "08" = SimPaths' own wage equations, computed as Java
* computes the full-time potential wage (Person.updateFullTimeHourlyEarnings):
* the linear score of W1fa/W1ma/W1fb/W1mb in ls_wage08_wb, Pt = 0, no
* random term (labour_supply/do-files_FI/add_wage08_FI.do, called by
* script 1); alternatives under ls_java_min_hours_ft hours get the
* part-time coefficient exp(b_Pt), as Person.getHourlyWageRate. Outside the
* labour supply sample, persons the 08 wage cannot be computed for keep
* script 1's Heckman wage; inside it, add_wage08_FI.do stops (2026-10-12).
* "heckman" = PL's own wage imputation of script 1 (yivwg). ls_wage08_wb:
* the workbook Java reads (input/FI/reg_wages.xlsx), so the wage the utility
* models are estimated with is the one the simulation uses - copy
* 08_reg_wages_FI.do's new reg_wages.xlsx there before a run.
* ls_java_min_hours_ft: Stata-side mirror of Java's
* Parameters.MIN_HOURS_FULL_TIME_EMPLOYED, whose FI value comes from
* input/FI/parameters.xlsx (it overrides Java's default of 25); keep in
* sync by hand.
* FI adaptation (2026-10-12, tiinasav): 35 (was 25), the lower bound of FI's
* second hours category (fi_hrs_cat_cutoffs "34 40"), so the whole 1-34 h
* category is part-time also with Java's continuous hours, as in 08's pt
* (user decision 2026-10-12). With the representative hours 17 / 37 / 50 the
* labour supply pipeline is unchanged (17 is under both 25 and 35).
global ls_wage_source "08"           // 08 = SimPaths wage equations; heckman = PL
global ls_wage08_wb "${dir_input_cc}/reg_wages.xlsx"
global ls_java_min_hours_ft 35       // Java's full-time threshold, hours/week (input/FI/parameters.xlsx)
*
* ls_yse_parts: FI adaptation (2026-10-13, tiinasav): EUROMOD FI's
* self-employment income components, in place of PL's yseag / ysebs
* (agriculture / business, which FI's data does not have). In EUROMOD FI's
* output yse equals the sum of these, whatever yse the input had (L1-L5
* persons of arkisto/do-files_FI/diagnostics/ls_outlier_income_FI.do, run
* 2026-10-13), so the
* self-employment income script 1 gives each hours alternative must go
* into them, as PL puts it into yseag / ysebs. EUROMOD's LMA add-on
* documentation lists yse00 and yse01 as Finland's gross regular
* self-employment income. The labour supply pipeline splits each
* alternative's yse over them in the person's observed proportions
* (do-files_FI/ADO/fi_yse_parts.ado, scripts 1 and adult children 1) and
* raises them with yse in the elasticity runs (3a, 3b, adult children 3).
* Extend the list if EUROMOD FI's data gets more yse parts.
global ls_yse_parts "yse00 yse01"   // EUROMOD FI's parts of yse


********************************************************************************
* EUROMOD DONORS: FULL-YEAR INPUT DATA
* FI adaptation (2026-12-07, tiinasav): no PL counterpart (user decisions
* 2026-12-07). labour_supply/do-files_FI/donors_fullyear_FI.do writes a
* copy of the EUROMOD input data file_input in which the flexible persons of
* the labour supply pipeline are in work or out of work the whole year, as
* in its hours alternatives (rules in that script's header);
* tools/euromod_donor_run_FI.R runs the EUROMOD systems of SimPaths' donor
* set (input/FI/EUROMODoutput) on it. The script follows this file's labour
* supply settings above (ls_lhw_selfrep, ls_unemp_alt and ls_ub_*,
* ls_fam_bcc_base and ls_fam_flag_eur; ls_fam_alt until 2026-12-08) and
* reads script 1's files, so it is run after the labour supply pipeline's
* script 1.
* don_fy_suffix: the copy is file_input followed by this, in the folder of
* the input data (em_models/Input). It must not be empty, so the original,
* which the labour supply pipeline reads, is never overwritten; the R
* script's INPUT_FILE names the same file.
global don_fy_suffix "_fy"           // name of the full-year copy: file_input + this



********************************************************************************
* REGISTER OF GLOBALS SET OUTSIDE THIS FILE
* FI adaptation (2026-10-05, tiinasav): Stata globals live for the whole
* session, so a name set by one script is seen by every script run after it
* (user's request: keep the names unique project-wide, with the list here).
* Every global defined in this file is unique. The globals below are set by
* other FI scripts; none of them is defined in this file, and no two of them
* mean different things. Before adding a new script or a new global: check
* the name against this file (its global definitions and this register) and
* against the repository, and add the new name to this register if the
* script sets it outside 00A. PL's own scripts are not covered.
*
* Labour supply master (labour_supply/do-files_FI/FI master-elast.do),
* PL's names, derived from this file's directories and settings:
*   path do_files do_files_std do_files_adult_ch do_files_specifications
*   local_data log results results_wi summary_table results_ls sheet
*   em_original file_output n_choices n_workchoices
*   min_hours_<k>_<g> lhw_rep_<k>_<g>   (k = hours bracket, g = 0 women, 1 men)
*   ls_report_partial   (FI only: 1 = 11B called before 4a-4d, 0 = after 4d)
*   rt_start_ls rt_secs_ls   (FI only: run-time timer of the pipeline, shown by 11B)
* Labour supply scripts (do-files_FI, set while they run):
*   file_log (each script's own log name), heckmanwage heckmanselection
*   n_wagevars n_selectionvars fi_ls_regions_all fi_ls_regions_out
*   fi_ls_regions_heck fi_ls_region_names_out fi_ls_benvars_in   (script 1)
*   incomex lx fixedcostx   (2a, 2b, adult children 2)
*   vars_long   (4c; since 2026-12-03 the models of 4a-4d are written out,
*   without PL's vars, vars_0 and vars_1)
*   lhw_rep_2_0 lhw_rep_2_1   (donors_fullyear_FI.do, only when FI
*   master-elast.do has not set them in the session: the master's own
*   formula, so the same value)
* Regression scripts (regression_estimates/FI):
*   regions   (01-07 and 09, the same value "i.drgn1" in each)
*   rt_start_reNN rt_secs_reNN   (run-time timers, NN = script number)
*   health_runtime_h1 health_runtime_h2 health_runtime_total   (05)
*   wage_eqn seln_eqn   (08)
* Data construction (data_construction/FI):
*   rt_start_dcNN rt_secs_dcNN   (run-time timers, NN = script number)
*   year   (05: the year being sliced, inside its loop)
* Set again outside this file, with the same value as here:
*   dir_input_cc   (00C and 00D, same value - see their own notes)
********************************************************************************
