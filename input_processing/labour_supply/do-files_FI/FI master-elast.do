**************************************************************************
* 			Project: ESPON
*           EU SILC (PL_2019_b3)
*           Master file using std model plus single adult chidren (split) hhs for Poland
*
*           Author: Zhechun He, Daria Popova, Tiina Sävilammi
*           Credit: Matteo Richiardi, Francesco Figari
*           Latest revision: Tiina Sävilammi (FI adaptation)
*           Date revised: December 2026
************************************************************************
// FI adaptation (2026-09-28, tiinasav): this is SimPathsEU's own PL master
// (input_processing/labour_supply/do-files/PL master-elast.do, SimPathsEU
// develop, PR #198) adapted for Finland - EUROMOD FI input data
// file_input, system policy_year (00A). PL's header above is kept
// apart from the author/revision lines (Tiina Sävilammi added last, per
// CLAUDE.md; PL's own last revision was 20 March 2026 by Daria Popova).
// Every deviation
// from PL below is marked with an "FI adaptation" comment, so this file and
// every script it calls can be compared with PL's own line by line.
//
// HOW TO RUN: from 00_master_regression_estimates_FI.do, or standalone
// after 00A_master_conditions_FI.do in the same Stata session - it sets
// every directory/EUROMOD global this file maps onto PL's own globals
// below (checked first, see "required globals").
//
// FI conventions applied throughout this tree (do-files_FI/):
// - Paths use forward slashes: the FI build runs on Linux, and a
//   backslash in front of a macro ("...\$file_output") stops Stata from
//   expanding it on every platform.
// - save / export delimited / log using / graph export / esttab ... using /
//   estimates save become fi_save / fi_export_delimited / fi_log_using /
//   fi_graph_export / fi_esttab / fi_estimates_save (do-files_FI/ADO/):
//   the same two-step FUSE read-only pattern
//   as CLAUDE.md's "Read-Only-Save Workaround", one word per PL line.
//   Saves to Stata tempfiles (local disk) stay plain `save'.
// - PL's EUROMOD call (the Windows EM_ExecutableCaller.exe via `shell')
//   becomes fi_run_euromod (do-files_FI/ADO/fi_run_euromod.ado), which
//   drives FI's Python wrapper run_euromod_fi.py - one line per call site.
************************************************************************
//note: "_indep" means singles are without partner, "_dep" means singles are not real singles, but live with non-flexible partner
//note: wage1:predicted wage for everyone. wage2:predicted wage for non-workers only. In the ls estimation, only wage1 is used.
************************************************************************


clear all
set more off
set type double
set maxvar 30000
set matsize 1000
//version 14

// FI adaptation (2026-09-28, tiinasav): required globals, set by
// 00A_master_conditions_FI.do (none of these exist in PL's master - PL
// hardcodes its own paths below). String-emptiness test rather than
// `confirm global', per CLAUDE.md (confirm global proved unreliable here).
// `clear all' above does not drop globals, so this check can follow it.
local missing_globals ""
foreach g in dir_work dir_scripts dir_reg_out dir_reg_data dir_reg_log dir_input_data country fi_hrs_cat_cutoffs em_python em_models em_script em_input em_output age_seek_employment age_force_retire age_max_dep_child age_becomes_semi_responsible age_form_partnership age_max_topcode pension_age_table file_input policy_year ls_health_panel_year ls_em_region_var drgn1_lvl1 drgn1_lvl1_name drgn1_lvl2 drgn1_lvl2_name ls_debug_share impmethod max_lhw max_hours_java ls_adult_child_min_age ls_adult_child_parent_gap ls_elderly_partner_age ls_idtest_wave_span ls_idtest_age_tol ls_idtest_hhsize_tol ls_wage_pctile_low ls_wage_pctile_high ls_wage_trim ls_wage_lowtail_eur ls_elast_wage_factor n_draws ls_seed ls_seed_draws vcv_eig_tol ls_ben_invar_tol ls_heck_se_flag ls_drop_unmatched_hh ls_lhw_selfrep ls_child_terms ls_child_min_n ls_child_copy ls_lowwage_pctile ls_wage_source ls_wage08_wb ls_java_min_hours_ft ls_yse_parts {
    if "${`g'}" == "" local missing_globals "`missing_globals' `g'"
}
if "`missing_globals'" != "" {
    display as error "FI master-elast.do: required global(s) not set:`missing_globals'"
    display as error "Run 00A_master_conditions_FI.do first (in this same Stata session), then re-run this file."
    exit 198
}

// FI adaptation (2026-10-06, tiinasav): run time of the whole pipeline for
// labour_supply_summary_FI.html, as in the other regression scripts
// (rt_start_reNN / rt_secs_reNN). rt_secs_ls is set right before each 11B call.
global rt_start_ls = clock("`c(current_date)' `c(current_time)'", "DMYhms")

// FI adaptation (2026-09-28, tiinasav): community commands PL's scripts
// rely on without saying so - checked up front so a missing one stops
// here with the install command, not halfway through script 1.
// esttab/eststo/estadd: estout package; fre. (excelcol dropped
// 2026-09-29: the FI tree uses its own fi_excelcol.ado, see ADO/.)
local missing_cmds ""
foreach cmd in esttab eststo estadd fre {
    capture which `cmd'
    if _rc != 0 local missing_cmds "`missing_cmds' `cmd'"
}
if "`missing_cmds'" != "" {
    display as error "FI master-elast.do: community command(s) not installed:`missing_cmds'"
    display as error "Install with: ssc install estout / ssc install fre"
    exit 199
}

/*Save add_partner_variables.ado add_mother_variables.ado and add_father_variables.ado in your ADO directory*/
// FI adaptation (2026-09-28, tiinasav): instead of copying the .ado files
// by hand, put do-files_FI/ADO/ at the FRONT of the adopath (`++'), so
// this tree's own FI copies (and the fi_* FUSE/EUROMOD helpers) win over
// PL's originals under do-files/ADO/, which the old
// 11_reg_labour_supply_FI.do (removed 2026-09-30) added with a plain `adopath +'. Set after
// `clear all' on purpose, and survives the `clear all' each sub-script
// starts with (the adopath is not cleared; .ado programs are re-loaded
// from disk on their next call).

*directories
// FI adaptation (2026-09-28, tiinasav): PL's own Windows paths
// (D:\Dasha\ESSEX\...) replaced by FI's directory globals from
// 00A_master_conditions_FI.do. Code stays under input_processing/
// labour_supply/do-files_FI/ (this tree); everything the pipeline
// writes goes under the regression output folder ($dir_reg_out), in a
// labour_supply/ subfolder so nothing collides with 08_reg_wages_FI.do's
// own reg_wages.xlsx or with the old 11_reg_labour_supply_FI.do's own
// reg_labourSupplyUtility.xlsx while both pipelines existed (the old one
// was removed 2026-09-30).
global path "${dir_work}/labour_supply"
global do_files "${path}/do-files_FI"
global do_files_std "${do_files}/std singles and couples data preparation"
global do_files_adult_ch "${do_files}/adult children data preparation"
global do_files_specifications "${do_files}/model specifications"

adopath ++ "${do_files}/ADO"

global local_data "${dir_reg_data}/labour_supply" //folder to store data produced
global log "${dir_reg_log}/labour_supply"

global results "${dir_reg_out}/labour_supply" //folder to store LS results
global results_wi "${results}/wage imputation" //folder to store wage imputation results and graphs

global summary_table "${results}/summary_table" //workbook (summary_table.xlsx) for general summary tables for all models

// FI adaptation (2026-09-28, tiinasav): PL creates its own folders by
// hand; created here instead (cap mkdir is harmless when they exist).
// $summary_table is a workbook path (putexcel set "${summary_table}" in
// 4a-4d), not a folder, despite PL's own comment - so it is not created.
foreach d in "${local_data}" "${log}" "${results}" "${results_wi}" "${results_wi}/all" {
    cap mkdir "`d'"
}


**********************************************************************************************

// FI adaptation (2026-09-28, tiinasav): PL's EUROMOD globals. em_models,
// em_input and em_output are set in 00A_master_conditions_FI.do under PL's
// names (since 2026-10-05; before that they were copied here from 00A's
// em_model_path and dir_em_io): em_models is the local EUROMOD model tree
// (EUROMOD_FI.md); PL overwrites the model's own Input\<dataset>.txt with
// the synthetic population and reads Output\<system>_std.txt back, while
// FI's Python wrapper takes explicit --input/--output paths, so em_input
// and em_output are one scratch folder and the original input file is
// never overwritten. em_exe: no FI counterpart - fi_run_euromod.ado calls
// ${em_python} ${em_script} instead of EM_ExecutableCaller.exe.
// em_original: where the original EUROMOD input dataset lives (PL:
// Input\Original).
*PL original: global em_models "${path}/EUROMOD_RELEASES_I6.39+" //folder with the input, output etc. EUROMOD folders

global em_original "${em_models}/Input" //EUROMOD original data folder

*PL original: global em_input "${em_models}\Input\" //EUROMOD input folder
*PL original: global em_output "${em_models}\Output\" //EUROMOD output folder

// FI adaptation (2026-09-28, tiinasav): FI dataset/system, both set in 00A
// under PL's names file_input and policy_year (since 2026-10-05). PL runs the 2018 system on its 2019
// data because EU-SILC incomes refer to the previous year (see PL's own
// comment kept below); FI follows the same convention (user decision
// 2026-09-28): FI_2022_b1_2015_03_e2 (collected 2022, incomes 2021) with
// system FI_2021, which is also EUROMOD's own bestMatch for it.
// file_output follows automatically.
*PL original: global file_input = "PL_2019_b3"
*PL original: global policy_year ="PL_2018"
global file_output = lower("${policy_year}") + "_std" //EUROMOD's own Output_Std naming, lower case (EUROMOD_FI.md)
*PL original: global file_output="pl_2018_std" //here output file is 2018 because 2018 system will be used with the 2019 data (2018 earnings)

// FI adaptation (2026-09-28, tiinasav): the original EUROMOD input file
// must exist before anything runs (PL's own check for this is commented
// out in script 1). Stops with the path it looked for, rather than a
// bare "file not found" deep inside script 1.
capture confirm file "${em_original}/${file_input}.txt"
if _rc != 0 {
    display as error "FI master-elast.do: EUROMOD FI input dataset not found: ${em_original}/${file_input}.txt"
    display as error "Script 1 starts from EUROMOD's own input data (PL: Input/Original/PL_2019_b3.txt). Put the FI input file there, or point em_original at the folder that holds it."
    exit 601
}

// FI adaptation (2026-10-05, tiinasav): impmethod set in 00A under PL's name.
*PL original: global impmethod "1" //predicted wages for everyone
*global impmethod "2" //predicted wages for non-working, observed wages for working
// FI adaptation (2026-10-07, tiinasav): scripts 1-3 and adult children 1-3
// now build only the method in use (PL builds both), so the value must be
// one of the two methods.
if !inlist("${impmethod}", "1", "2") {
    display as error "impmethod (00A_master_conditions_FI.do) must be 1 or 2; it is ${impmethod}."
    exit 198
}

// FI adaptation (2026-09-28, tiinasav): optional debug subsetting - no PL
// counterpart. Script 1 keeps only a share of the HOUSEHOLDS of the input
// data right after import (whole households, so partner and parent links
// stay intact - the old 11_reg_labour_supply_FI.do's per-row cut broke
// family links at small N). 1 = full data; MUST be 1 for a final,
// reportable run.
// FI adaptation (2026-09-29, tiinasav): the setting itself moved to
// 00A_master_conditions_FI.do, with the pipeline's other tunable values;
// later the same day a share (ls_debug_share, now 0.5) replaced the
// household count ls_debug_max_hh (2000), at the user's request.
if !(${ls_debug_share} > 0 & ${ls_debug_share} <= 1) {
    display as error "ls_debug_share (00A_master_conditions_FI.do) must be above 0 and at most 1 (1 = full data); it is ${ls_debug_share}."
    exit 198
}
display "FI debug subset: ls_debug_share = ${ls_debug_share} of the households (1 = full data)"

*=======================================================================
* Globals used in Simpaths

// FI adaptation (2026-09-28, tiinasav): age_seek_employment (16),
// age_force_retire (75) and age_max_dep_child (17) are already set by
// 00A_master_conditions_FI.do, with the same values as PL's here - not
// redefined, so the whole FI pipeline keeps one source for each.
*global age_seek_employment 16

*global age_force_retire 75

// FI adaptation (2026-10-05, tiinasav): max_lhw set in 00A under PL's name.
*PL original: global max_lhw 126 //ensure lhw is not above weekly maximum of 168 minus 6*7 hours of sleep

*global age_max_dep_child 17

/*-----------------------------------------------------------------------------------------------
* HOURS DISCRETISATION – POLAND 2018
-----------------------------------------------------------------------------------------------*/
// FI adaptation (2026-09-28, tiinasav): Finland's bands are 1-34 / 35-40 /
// 41+ (PL: 1-39 / 40 / 41+), built from fi_hrs_cat_cutoffs in
// 00A_master_conditions_FI.do - the one place FI's cutoffs are set, kept
// in sync by hand with Labour.java's CATEGORY_FI_1/2/3. N cutoffs give N+1
// work brackets plus non-work, same symmetric bands for women (_0) and
// men (_1). Note: several PL sub-scripts redefine n_choices/min_hours_*
// locally with PL's own values; the FI copies drop those so these win.
local fi_cuts ${fi_hrs_cat_cutoffs}
global n_choices      = wordcount("`fi_cuts'") + 2        // 1 non-work + work brackets
global n_workchoices  = $n_choices - 1                     // work choices only


* Female
global min_hours_1_0  = 1         // FI: [1,34] - based on Java (Labour.java: any positive hours are category 1)
* Male
global min_hours_1_1  = 1         // FI: [1,34] - based on Java (Labour.java: any positive hours are category 1)
forvalues k = 2/$n_workchoices {
    local c : word `=`k'-1' of `fi_cuts'
    global min_hours_`k'_0 = `c' + 1   // FI: [35,40] for k=2, [41,+inf) for k=3
    global min_hours_`k'_1 = `c' + 1
}
display "FI hours brackets: n_choices=$n_choices, min hours women: ${min_hours_1_0} ${min_hours_2_0} ${min_hours_3_0}, men: ${min_hours_1_1} ${min_hours_2_1} ${min_hours_3_1}"

// FI adaptation (2026-09-28, tiinasav): representative weekly hours per
// bracket (script 1's temp_lhw_dobs_*; PL hardcodes 20/40/50 there). PL's
// 20/40/50 are exactly what Java assigns a PL bracket in discrete mode:
// Labour.getHours() returns the integer midpoint (min+max)/2 of each
// category, with MAX_LABOUR_HOURS_IN_WEEK = 60 (Parameters.java) as the
// top bracket's max - (1+39)/2=20, 40, (41+60)/2=50. FI applies the same
// rule to its own brackets, so the hours used to estimate are the hours
// the simulation will use: (1+34)/2=17, (35+40)/2=37, (41+60)/2=50.
// max_hours_java must be kept in sync by hand with Parameters.java.
// FI adaptation (2026-09-29, tiinasav): set in 00A (max_hours_java, under
// that name since 2026-10-05).
forvalues k = 1/$n_workchoices {
    foreach g in 0 1 {
        if `k' < $n_workchoices local kmax = ${min_hours_`=`k'+1'_`g'} - 1
        else local kmax = $max_hours_java
        global lhw_rep_`k'_`g' = floor((${min_hours_`k'_`g'} + `kmax') / 2)
    }
}
display "FI representative hours (Java discrete-mode midpoints): women ${lhw_rep_1_0} ${lhw_rep_2_0} ${lhw_rep_3_0}, men ${lhw_rep_1_1} ${lhw_rep_2_1} ${lhw_rep_3_1}"

// FI adaptation (2026-09-28, tiinasav): the FI model settings script 1
// needs beyond PL's own globals - the low-wage split
// (ls_lowwage_threshold, else ls_lowwage_pctile), the region list (drgn1_lvlK / ls_em_region_var),
// the EUROMOD dataset and system (file_input, policy_year), the
// panel wave self-rated health is merged from (ls_health_panel_year) and the non-simulated benefit
// lists (fi_ls_ben_b1/b2/b3) - are set in 00A_master_conditions_FI.do, per
// its "parameters belong in 00A" convention (user decision 2026-09-28).
// Self-rated health: see add_original_SILC_vars.do (SimPaths panel, by id).

*=======================================================================

* Set Excel file

* Info sheet

// FI adaptation (2026-09-28, tiinasav): FI workbook name (PL:
// reg_labourSupplyUtility_PL) and FI texts. The Info sheet is written with
// `replace', so it creates the workbook; 4a-4d then add one sheet each
// with `modify'. putexcel is left as PL has it, not wrapped in the FUSE
// retry: a shell rm on retry would delete sheets already written, and the
// old 11_reg_labour_supply_FI.do's identical modify pattern wrote all 7
// sheets on real runs without a read-only error.
// FI adaptation (2026-11-20, tiinasav): the workbook is reg_labourSupplyUtility.xlsx
// like the other regressions' reg_<x>.xlsx (user decision 2026-11-20) -
// before: reg_labourSupplyUtility_FI.xlsx, PL: reg_labourSupplyUtility_PL.xlsx.
putexcel set "$results/reg_labourSupplyUtility", sheet("Info") replace
putexcel A1 = ("Description:")
putexcel B1 = ("Regression estimates used by the labour supply process for the following subsamples:")
putexcel B2 = ("1- Single females")
putexcel B3 = ("2- Single males")
putexcel B4 = ("3- Couples with two labour flexible")
putexcel B5 = ("4- Singles with dependent, females")
putexcel B6 = ("5- Singles with dependent, males")
putexcel B7 = ("6- Single adult children, females")
putexcel B8 = ("7- Single adult children, males")

putexcel A10 = ("Notes:")
putexcel B10 = ("Added filter for single adult children to ensure consistency with sample used in simulation")
putexcel B11 = ("Subtracted 6 hours of sleep per day from lhw")
putexcel B12 = ("Finland: adapted from SimPathsEU's PL labour supply scripts; EUROMOD FI input data ${file_input}, system ${policy_year}; hours bands 1-34 / 35-40 / 41+")

putexcel A15 =("Last update: September 2026 by Tiina Sävilammi (PL original: 20 March 2026 by Daria Popova)")

*****************************************************************************************************************************
* Set Excel file for wages
* Info sheet - first stage
putexcel set "$results_wi/reg_employment_selection", sheet("Info") replace
putexcel A1 = "Description:"
putexcel B1 = "This file contains regression estimates from the first stage of the Heckman selection model used to estimates wages."
putexcel A2 = "Authors:	Daria Popova (PL original); FI adaptation: Tiina Sävilammi"
putexcel A3 = "Last edit: September 2026"

putexcel A5 = "Process:", bold
putexcel B5 = "Description:", bold
putexcel A6 = "W1-sel"
putexcel B6 = "First stage Heckman selection estimates for women (low wages)"
putexcel A7 = "M1-sel"
putexcel B7 = "First stage Heckman selection estimates for men (low wages)"
putexcel A8 = "W2-sel"
putexcel B8 = "First stage Heckman selection estimates for women (normal wages)"
putexcel A9 = "M2-sel"
putexcel B9 = "First stage Heckman selection estimates for men (normal wages)"

putexcel A11 = "Notes:", bold
putexcel B11 = "Estimated on EUROMOD input data ${file_input}"
putexcel B12 = "Two-step Heckman command is used which does not permit weights"
putexcel B13 = "Labour supply pipeline only - SimPaths' own wage equations come from 08_reg_wages_FI.do (EU-SILC panel)"

* Info sheet - second stage
putexcel set "$results_wi/reg_wages", sheet("Info") replace
putexcel A1 = "Description:"
putexcel B1 = "This file contains regression estimates used to calculate potential wages for males and females in the simulation."
putexcel A2 = "Authors:	Daria Popova (PL original); FI adaptation: Tiina Sävilammi"
putexcel A3 = "Last edit: September 2026"

putexcel A5 = "Process:", bold
putexcel B5 = "Description:", bold
putexcel A6 = "W1"
putexcel B6 = "Second stage Heckman selection estimates for women (low wages)"
putexcel A7 = "M1"
putexcel B7 = "Second stage Heckman selection estimates for men (low wages)"
putexcel A8 = "W2"
putexcel B8 = "Second stage Heckman selection estimates for women (normal wages)"
putexcel A9 = "M2"
putexcel B9 = "Second stage Heckman selection estimates for men (normal wages)"


putexcel A11 = "Notes:", bold
putexcel B11 = "Estimated on EUROMOD input data ${file_input}"
putexcel B12 = "Two-step Heckman command is used which does not permit weights"
putexcel B13 = "Labour supply pipeline only - SimPaths' own wage equations come from 08_reg_wages_FI.do (EU-SILC panel)"



*=======================================================================
*           std singles and couples
*=======================================================================

// FI adaptation (2026-09-28, tiinasav): no PL counterpart. Before script 1
// merges self-rated health from the SimPaths panel by id
// (add_original_SILC_vars.do), test that the EUROMOD dataset's ids match
// panel wave ls_health_panel_year better than the neighbouring waves
// (input_processing/labour_supply/test_id_match_euromod_panel_FI.do, which
// stops the run if they do not). It saves its table for
// labour_supply_summary_FI.html and refreshes that report.
// FI adaptation (2026-09-30, tiinasav): the whole chain runs again (the
// stages a run had already completed were commented out temporarily on
// 2026-09-29/30 while 4a-4d were being fixed). To continue a partly
// completed run, comment out the stages already completed: their output
// files in local_data are what the later scripts read.
// FI adaptation (2026-10-06, tiinasav): TEMPORARY - every stage before
// 4a-4d is commented out (lines marked *TEMP 2026-10-06*) for the
// impmethod = 2 test (user's request): scripts 1-3 and adult children 1-3
// already build both wage versions (wage1 and wage2 files in local_data)
// in every run, so 4a-4d, the diagnostic and 11B can be rerun on the
// previous full run's files. Remove the prefixes to run
// the whole chain again.
// FI adaptation (2026-10-07, tiinasav): prefixes removed - the whole chain
// runs again, now with the wage from 08_reg_wages_FI.do (ls_wage_source in
// 00A, add_wage08_FI.do), which changes script 1's EUROMOD runs.
// FI adaptation (2026-10-07, tiinasav): since 2026-10-07 scripts 1-3 build
// only the method in use (impmethod), so a run with the stages below
// commented out needs the wage<impmethod> files of an earlier full run with
// the same impmethod. The two wage imputation workbooks' Info sheets
// (reg_employment_selection, reg_wages above) are marked *TEMP too: written
// with replace, they would otherwise wipe script 1's Heckman sheets on a
// run that skips script 1.
// FI adaptation (2026-12-23, tiinasav): the id test runs only if its file
// exists, so a copy of the repository without it (the minimal public
// version) does not stop here. Only a missing file is skipped: a test that
// runs and fails still stops the run (exit 459), because health would
// otherwise be merged from the wrong panel wave. Without the test, nothing
// checks that file_input and ls_health_panel_year in 00A belong together.
local id_test "${dir_work}/labour_supply/test_id_match_euromod_panel_FI.do"
capture confirm file "`id_test'"
if _rc == 0 do "`id_test'"
else display as error "WARNING: test_id_match_euromod_panel_FI.do not found - the id link test was skipped; check that file_input and ls_health_panel_year in 00A_master_conditions_FI.do belong together."

//-input and output data in EM
do "$do_files_std/1-input and output data-std model.do" //for std singles and couples, get wage estimates, impute wages in two ways, run EM

// FI adaptation (2026-09-28, tiinasav): no PL counterpart. Refresh
// labour_supply_summary_FI.html now that script 1 has saved how many
// persons got health from the panel and how many were filled
// (diag_11_ls_dhe_source_FI.dta); capture, so a report failure never stops
// the pipeline. ls_report_partial = 1 makes 11B state that the 4a-4d parts
// still show the previous run's files; the final refresh after 4d sets 0.
global ls_report_partial 1
global rt_secs_ls = round((clock("`c(current_date)' `c(current_time)'", "DMYhms") - ${rt_start_ls}) / 1000)
capture noisily do "${dir_scripts}/11B_reg_labour_supply_summary_FI.do"
if _rc != 0 display as error "WARNING: 11B_reg_labour_supply_summary_FI.do failed (rc=" _rc ") - pipeline continues; the HTML report was not refreshed."

//-target samples
do "$do_files_std/2a-singles sample-std model.do" //get sample for single and generate the vbls needed for ls (std singles)

do "$do_files_std/2b-couples sample-std model.do" //get sample for couple and generate the vbls needed for ls (std couples)

//-run EM in preparation for computing elasticity
do "$do_files_std/3a-EM single wage elasticity-std model.do" //run EM to get the ils_dispy for sample of singles resulting from a 10% increase in gross wage (std singles)

do "$do_files_std/3b-EM couple wage elasticity-std model.do" //run EM to get the ils_dispy for sample of couples resulting from a 10% increase in gross wage (std couples)


*=======================================================================
*           single adult children (split hhs)
*=======================================================================

//-input and output data in EM
do "$do_files_adult_ch/1-input and output data-dropped sample.do" //for adult children, split households, run EM

//-target samples
do "$do_files_adult_ch/2-singles sample-dropped sample.do" //get sample for single and generate the vbls needed for ls (single adult children)

//-run EM in preparation for computing elasticity
do "$do_files_adult_ch/3-EM single wage elasticity-adult_ch.do" //run EM to get the ils_dispy for sample of singles resulting from a 10% increase in gross wage


// FI adaptation (2026-09-28, tiinasav): PL's master keeps 22 earlier
// model versions here (LS_v1 ... LS_v22, each calling its own
// "4a..4d - vN.do" variants) inside one commented-out block. Removed: those
// variant scripts were never published with PR #198 (only the "- final"
// versions exist), and the block was not run by PL either. "final" below
// is PL's v20 specification (see PL's own comment on results_ls).

*=======================================================================
*           LS models -clogit - baseline specification without fixed cost - final version to be used in the model
*=======================================================================
*These globals have to be updated for the version of the LS model
global results_ls "${results}/LS_final" //folder to store LS results - v20: baseline model without fixed costs + 40plus hours dummy + liwwh & liwwh squared
global sheet "LS_final"

// FI adaptation (2026-09-28, tiinasav): result subfolders 4a-4d write into
// (PL creates them by hand).
foreach d in "${results_ls}" "${results_ls}/singles-ind" "${results_ls}/singles-dep" "${results_ls}/couples" "${results_ls}/singles-adch" {
    cap mkdir "`d'"
}

do  "$do_files_specifications/4a-singles_indep_elast-std model - final.do"

do  "$do_files_specifications/4b-singles_dep_elast-std model - final.do"

do  "$do_files_specifications/4c-couples elast-std model - final.do"

do  "$do_files_specifications/4d-singles_indep_elast-adult_ch - final.do"

// FI adaptation (2026-12-08, tiinasav): no PL counterpart. With 00A's
// ls_child_copy 1, the woman's child terms of L3 (4c) are copied as they
// are onto the sheets of L1 and L4 (Single_female, SingleDep_Females), and
// the fit records of the L1 and L4 women are redone with them (user
// decision 2026-12-08). With ls_child_copy 0 it only checks that those
// sheets have no copied rows. Not under capture: it writes the workbook.
do  "$do_files_specifications/4e-child terms to L1 and L4_FI.do"

// FI adaptation (2026-10-12, tiinasav): arkisto/do-files_FI/diagnostics/4a_diag_income_coefficients_FI.do
// (4a's model in four variants plus PL's deployed coefficients, run here
// since 2026-10-05) is no longer run by the master - user decision
// 2026-10-12, 11B no longer shows it. It can still be run by hand after
// this master (see its header).

// FI adaptation (2026-10-06, tiinasav): no PL counterpart. Diagnostic of
// the persons whose household income does not rise with hours in any
// working alternative (diag_11_ls_flat_income_FI.dta, shown by 11B).
// Changes no production output; capture, so a failure never stops the
// pipeline.
capture noisily do "$do_files/diagnostics/ls_flat_income_diag_FI.do"
if _rc != 0 display as error "WARNING: ls_flat_income_diag_FI.do failed (rc=" _rc ") - pipeline continues."

// FI adaptation (2026-10-06, tiinasav): no PL counterpart. Box plots of
// income by hours alternative, worker type and income type for each
// estimation sample (graphs ls_income_box_*_FI.png, shown by 11B).
// Changes no production output; capture, as above.
capture noisily do "$do_files/diagnostics/ls_income_by_alt_box_FI.do"
if _rc != 0 display as error "WARNING: ls_income_by_alt_box_FI.do failed (rc=" _rc ") - pipeline continues."

// FI adaptation (2026-10-06, tiinasav): no PL counterpart. Box plots of the
// imputed and the observed wage by chosen hours, per utility model L1-L7
// (graphs ls_wage_hours_box_*_FI.png, shown by 11B). Capture, as above.
capture noisily do "$do_files/diagnostics/ls_wage_by_hours_box_FI.do"
if _rc != 0 display as error "WARNING: ls_wage_by_hours_box_FI.do failed (rc=" _rc ") - pipeline continues."

// FI adaptation (2026-10-07, tiinasav): no PL counterpart. Marginal utility
// of income at income percentiles 5-96, by hours level, per utility model
// L1-L7 (graphs ls_mu_income_*_FI.png, shown by 11B). Capture, as above.
capture noisily do "$do_files/diagnostics/ls_mu_by_income_FI.do"
if _rc != 0 display as error "WARNING: ls_mu_by_income_FI.do failed (rc=" _rc ") - pipeline continues."

// FI adaptation (2026-11-23, tiinasav): no PL counterpart. Observed and
// hypothetical earnings at the observed hours, employees and self-employed
// side by side (graph ls_income_obs_hyp_FI.png, shown by 11B). Capture, as
// above.
capture noisily do "$do_files/diagnostics/ls_income_obs_hyp_FI.do"
if _rc != 0 display as error "WARNING: ls_income_obs_hyp_FI.do failed (rc=" _rc ") - pipeline continues."

// FI adaptation (2026-12-01, tiinasav): no PL counterpart. Family leave and
// work of the parents of children under 3 (diag_11_ls_famleave_FI.dta, the
// 11B table "Parents of children under 3"); run here since 2026-12-01 so
// the table has this run's ls_lhw_selfrep rule (it reads script 1's
// temp_dhe.dta). Capture, as above.
capture noisily do "$do_files/diagnostics/ls_family_leave_shares_FI.do"
if _rc != 0 display as error "WARNING: ls_family_leave_shares_FI.do failed (rc=" _rc ") - pipeline continues."

// FI adaptation (2026-10-05, tiinasav): no PL counterpart. Final refresh of
// labour_supply_summary_FI.html, now with this run's 4a-4d outputs
// (reg_labourSupplyUtility.xlsx, summary_table.xlsx and the 2a/2b/adult
// children 2 estimation samples). Capture, as above.
global ls_report_partial 0
global rt_secs_ls = round((clock("`c(current_date)' `c(current_time)'", "DMYhms") - ${rt_start_ls}) / 1000)
capture noisily do "${dir_scripts}/11B_reg_labour_supply_summary_FI.do"
if _rc != 0 display as error "WARNING: 11B_reg_labour_supply_summary_FI.do failed (rc=" _rc ") - the HTML report was not refreshed after 4a-4d."
