/*******************************************************************************
* PROJECT:        SimPaths EU
* SECTION:        ALIGNMENT PROCEDURES
*
* AUTHORS:        Mariia Vartuzova (MV), tiinasav
* LAST UPDATE:    14/12/2026
* COUNTRY:        EU
*
* DATA:           Initial populations
*
* DESCRIPTION:    This do-file constructs partnership targets using initial
*                population data. It:
*                  - Imports initial population CSV files by year
*                  - Infers partnership from BU co-residency logic
*                    (not idPartner field), consistent with SimPaths
*                    getPartner() — a person is partnered if at least one
*                    other adult (demAge >= 18) shares their benefit unit and
*                    is neither their mother nor their father
*                  - Computes the weighted share of partnered adults aged 18+
*                  - Exports the results to Excel
*
* NOTE:           This EU version uses refactored variable names from the
*                initial populations (e.g., idPers, idBu, idMother, idFather,
*                wgtCrossMainSurvey).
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
* FI adaptation (2026-09-04, tiinasav): adapted from input/PL/DoFilesTargets/04_partnership_targets_initpopEU.do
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


* Initialise file that will store partnered shares for all years
clear
capture quietly save "${dir_working_data}/partnered_shares_${country}_initpopdata.dta", emptyok replace
if _rc != 0 {
    shell rm "${dir_working_data}/partnered_shares_${country}_initpopdata.dta"
    quietly save "${dir_working_data}/partnered_shares_${country}_initpopdata.dta", emptyok replace
}

* ========================================================================== *

// Loop over all years in the requested range
foreach y of numlist $first_sim_year/$last_sim_year {

	* Build file name for the given year and import initial population data
	local file = subinstr("population_initial_${country}_YYYY.csv","YYYY","`y'",.)
	import delimited using "${dir_targets_input}/`file'", clear case(preserve)

	bys idPers: keep if _n == 1 // keep one obs per idPers

	* Ensure ID variables are numeric (needed for joinby and merge)
	destring idPers idBu idMother idFather, replace force

	* Keep only adults eligible for partnership and required variables
	keep if demAge >= 18
	keep idBu idPers idMother idFather wgtCrossMainSurvey

	* Save full eligible population for later merge
	tempfile eligible_pop
	save `eligible_pop', replace

	* --- Step A: build list of BU adult members for self-join ---
	keep idBu idPers
	rename idPers other_idPers
	tempfile bu_adults
	save `bu_adults', replace

	* --- Step B: self-join on idBu ---
	* Each person is expanded against all adults in their BU
	use `eligible_pop', clear
	joinby idBu using `bu_adults'

	* Remove self-matches
	drop if other_idPers == idPers

	* Remove cases where the co-resident is this person's parent
	drop if other_idPers == idMother | other_idPers == idFather

	* Each remaining row means a qualifying co-resident exists
	gen byte has_partner = 1

	* Reduce to one row per person: partnered = 1 if any qualifying row
	collapse (max) partnered = has_partner, by(idBu idPers)

	* --- Step C: merge partnered flags back into full eligible population ---
	* joinby silently drops persons with no qualifying co-resident, so we
	* restore them from the saved eligible population and assign partnered = 0
	tempfile partnered_flags
	save `partnered_flags', replace

	use `eligible_pop', clear
	merge 1:1 idBu idPers using `partnered_flags', keep(master match) nogen
	replace partnered = 0 if missing(partnered)

	* Alignment target: weighted share of partnered adults
	collapse (mean) partnered_share = partnered [pw = wgtCrossMainSurvey]
	gen year = `y'

	* Append to cumulative file for all years
	append using "${dir_working_data}/partnered_shares_${country}_initpopdata.dta"
	duplicates drop
	capture quietly save "${dir_working_data}/partnered_shares_${country}_initpopdata.dta", replace
	if _rc != 0 {
		shell rm "${dir_working_data}/partnered_shares_${country}_initpopdata.dta"
		quietly save "${dir_working_data}/partnered_shares_${country}_initpopdata.dta", replace
	}

}

* -------------------------------------------------------------------------- *
* POST-PROCESSING: export aggregated results to Excel
* -------------------------------------------------------------------------- *

use "${dir_working_data}/partnered_shares_${country}_initpopdata.dta", clear

* Sort by year for neat export
sort year

* Create/overwrite Excel file that will hold all sheets
putexcel set "${dir_output}/alignment_targets_partnered_share.xlsx", replace

* Build separate matrices for year and share (written with explicit Excel formats)
mkmat year,            matrix(Yr)
mkmat partnered_share, matrix(Sh)

* Point putexcel at the output file and the sheet
putexcel set "${dir_output}/alignment_targets_partnered_share.xlsx", sheet("partnered") modify

* Write headers
putexcel A1=("year") B1=("partnered_share")

* Write data: years as integers, shares with 7 decimal places
putexcel A2=matrix(Yr), nformat("0")
putexcel B2=matrix(Sh), nformat("0.000000")

* --- INFO SHEET ------------------------------------------------------------ *
local today "`c(current_date)'"
putexcel set "${dir_output}/alignment_targets_partnered_share.xlsx", sheet("info") modify
putexcel A1=("Field")       B1=("Value")
putexcel A2=("Target")      B2=("Share of partnered persons among adults aged 18+")
putexcel A3=("Population")  B3=("All persons aged 18+ in the initial population")
putexcel A4=("Definition")  B4=("Partnered = at least one non-parent adult co-resident in the same benefit unit (BU co-residency logic, not idPartner field)")
putexcel A5=("Age filter")  B5=("demAge >= 18")
putexcel A6=("Weighting")   B6=("Person-level population weights (wgtCrossMainSurvey)")
putexcel A7=("Note")        B7=("Partnership inferred from BU co-residency consistent with SimPaths getPartner() logic; idPartner is not used")
putexcel A8=("Source")      B8=("EU-SILC-based SimPaths initial populations")
putexcel A9=("Country")     B9=("${country}")
putexcel A10=("Years")      B10=("${first_sim_year}-${last_sim_year}")
putexcel A11=("Do-file")    B11=("04_partnership_targets_initpopFI.do")
putexcel A12=("Produced")   B12=("`today'")
