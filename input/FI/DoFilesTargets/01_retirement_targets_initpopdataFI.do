/*******************************************************************************
* PROJECT:        SimPaths EU
* SECTION:        ALIGNMENT PROCEDURES
*
* AUTHORS:        Codex, tiinasav
* LAST UPDATE:    14/12/2026
* COUNTRY:        EU
*
* DATA:           Initial populations
*
* DESCRIPTION:    This do-file constructs retirement targets using initial
*                population data. It:
*                  - Imports initial population CSV files by year
*                  - Computes the share of retired persons (labC4 == 4)
*                    among those with non-missing labour status
*                  - Exports the results to Excel
*
* NOTE:           This EU version uses refactored variable names from the
*                initial populations (e.g., idPers, labC4, wgtCrossMainSurvey).
*
* STATA REQ:      Stata 13+. `import delimited` uses `case(preserve)` to
*                retain the camelCase column names of the refactored
*                initial-population CSVs.
*
* SET-UP:         1. Run input_processing/00A_master_conditions_FI.do first,
*                    in the same Stata session (sets country, first_sim_year,
*                    last_sim_year, dir_input_cc, dir_targets_work - see the
*                    FI adaptation note below)
*                 2. Ensure population_initial_FI_YYYY.csv files exist under
*                    input/FI/InitialPopulations/
*
*******************************************************************************/
*
* FI adaptation (2026-09-04, tiinasav): adapted from input/PL/DoFilesTargets/01_retirement_targets_initpopdataEU.do
*                for the FI country instance. Deviations from the PL
*                original (all marked inline below):
*                  - Directory/country/year globals are NOT self-contained
*                    here (unlike PL's original) - they are read from
*                    input_processing/00A_master_conditions_FI.do, which
*                    must be run first in the same Stata session (matching
*                    this pipeline's established convention elsewhere -
*                    see e.g. 02_create_variables_FI.do's own
*                    bridge_impute_seed/fi_hrs_cat_cutoffs checks). This
*                    replaces PL's own dir_w/country/min_year/max_year
*                    globals, avoiding a second, easily-out-of-sync copy of
*                    values 00A already defines centrally (country,
*                    first_sim_year/last_sim_year, dir_input_cc).
*                  - dir_input_data (PL's name) is renamed dir_targets_input
*                    here - 00A_master_conditions_FI.do already defines its
*                    OWN, unrelated dir_input_data global (the
*                    regression_estimates/FI pooled starting-population
*                    data, see 00A ~line 205); reusing the same name here
*                    would silently overwrite it for the rest of the Stata
*                    session, the same class of bug already hit once with
*                    dir_do/dir_log (see 00A's own comment on that
*                    incident). PL's original pointed dir_input_data at
*                    input/PL/InitialPopulationsACTUAL, a folder that does
*                    NOT exist anywhere in this repo (it is the original
*                    author's own local, non-training data folder on their
*                    machine). dir_targets_input instead points at
*                    ${dir_input_cc}/InitialPopulations, this project's
*                    actual documented convention for real
*                    starting-population data (see CLAUDE.md).
*                  - dir_output: PL's original wrote to
*                    input/PL/DoFilesTargets, but the actual shipped
*                    input/PL/alignment_targets_*.xlsx files live one
*                    level up, in input/PL/ directly - where
*                    Parameters.java's resolveCountryFile() actually looks
*                    (confirmed by inspection: PL's shipped files are NOT
*                    where PL's own current dir_output would place them,
*                    so this was not blindly copied). This FI copy writes
*                    directly to ${dir_input_cc} (= input/FI/), matching
*                    where Java needs it.
*                  - dir_working_data uses 00A's dir_targets_work (created
*                    there via `cap mkdir` on a fresh checkout) instead of
*                    a script-local scratch folder.
*                  - min_year/max_year replaced with 00A's own
*                    first_sim_year/last_sim_year (currently 2011-2023) -
*                    the years the panel_summary_FI Table 4/Table 6
*                    diagnostics already confirm FI's
*                    population_initial_FI_YYYY.csv covers.
*                  - variable names in the body (demAge, labC4,
*                    wgtCrossMainSurvey, healthDsblLongtermFlag, idPartner,
*                    idBu, idMother, idFather, demMaleFlag,
*                    demAdultChildFlag) are UNCHANGED from PL's original -
*                    confirmed by direct inspection of
*                    05_drop_hholds_slice_and_refactoring_FI.do's own
*                    final rename statements that FI's population_initial_
*                    FI_YYYY.csv uses these exact same names, so no
*                    translation is needed here.

clear all


* --- READ GLOBALS FROM 00A_master_conditions_FI.do -------------------------- *
* FI adaptation (2026-09-04, tiinasav): run input_processing/00A_master_conditions_FI.do first, in
* the same Stata session, to set country/first_sim_year/last_sim_year/
* dir_input_cc/dir_targets_work - matching this pipeline's established
* "check for it, error out with a named message" convention (see e.g.
* 02_create_variables_FI.do's bridge_impute_seed check) rather than
* silently assuming a prior script already ran.
if "${dir_input_cc}" == "" {
    display as error "dir_input_cc is empty - run input_processing/00A_master_conditions_FI.do first (in this same Stata session), then re-run this file."
    exit 198
}

* Directory structure - all derived from 00A's globals, not redefined here
global dir_targets_input "${dir_input_cc}/InitialPopulations"
global dir_working_data "${dir_targets_work}"
global dir_output       "${dir_input_cc}"


* Initialise file that will store retirement shares for all years

capture confirm file "${dir_working_data}/retirement_shares_${country}_initpopdata.dta"
if _rc {
    clear
    capture quietly save "${dir_working_data}/retirement_shares_${country}_initpopdata.dta", emptyok
    if _rc != 0 {
        shell rm "${dir_working_data}/retirement_shares_${country}_initpopdata.dta"
        quietly save "${dir_working_data}/retirement_shares_${country}_initpopdata.dta", emptyok
    }
}


* ========================================================================== *

// Loop over all years in the requested range
foreach y of numlist $first_sim_year/$last_sim_year {

	* Build file name for the given year and import initial population data
	local file = subinstr("population_initial_${country}_YYYY.csv","YYYY","`y'",.)
	import delimited using "${dir_targets_input}/`file'", clear case(preserve)

	bys idPers: keep if _n == 1 // keep one obs per idPers

	// Alignment target: share of retired persons among those with non-missing labC4
	gen byte isRetired = (labC4 == 4)
    collapse (mean) retired_share = isRetired if (labC4 != .) [pw = wgtCrossMainSurvey]

	gen year = `y'

	* Append to cumulative file for all years
	append using "${dir_working_data}/retirement_shares_${country}_initpopdata.dta"
	duplicates drop
	capture quietly save "${dir_working_data}/retirement_shares_${country}_initpopdata.dta", replace
	if _rc != 0 {
		shell rm "${dir_working_data}/retirement_shares_${country}_initpopdata.dta"
		quietly save "${dir_working_data}/retirement_shares_${country}_initpopdata.dta", replace
	}

}

* -------------------------------------------------------------------------- *
* POST-PROCESSING: export aggregated results to Excel
* -------------------------------------------------------------------------- *


use "${dir_working_data}/retirement_shares_${country}_initpopdata.dta", clear

* Sort by year for neat export
sort year

* Create/overwrite Excel file that will hold all sheets
putexcel set "${dir_output}/alignment_targets_retirement.xlsx", replace


* Build separate matrices for year and share (written with explicit Excel formats)
mkmat year,          matrix(Yr)
mkmat retired_share, matrix(Sh)

* Point putexcel at the output file and the group-specific sheet
putexcel set "${dir_output}/alignment_targets_retirement.xlsx", sheet("retirement") modify

* Write headers
putexcel A1=("year") B1=("retired_share")

* Write data: years as integers, shares with 7 decimal places
putexcel A2=matrix(Yr), nformat("0")
putexcel B2=matrix(Sh), nformat("0.000000")

* --- INFO SHEET ------------------------------------------------------------ *
local today "`c(current_date)'"
putexcel set "${dir_output}/alignment_targets_retirement.xlsx", sheet("info") modify
putexcel A1=("Field")       B1=("Value")
putexcel A2=("Target")      B2=("Share of retired persons among adults with non-missing labour status")
putexcel A3=("Population")  B3=("All persons in the initial population with non-missing labC4")
putexcel A4=("Definition")  B4=("labC4 == 4 (Retired)")
putexcel A5=("Age filter")  B5=("None (all ages included)")
putexcel A6=("Weighting")   B6=("Population weights (wgtCrossMainSurvey)")
putexcel A7=("Source")      B7=("EU-SILC-based SimPaths initial populations")
putexcel A8=("Country")     B8=("${country}")
putexcel A9=("Years")       B9=("${first_sim_year}-${last_sim_year}")
putexcel A10=("Do-file")    B10=("01_retirement_targets_initpopdataFI.do")
putexcel A11=("Produced")   B11=("`today'")
