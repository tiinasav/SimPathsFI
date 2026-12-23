/*******************************************************************************
* PROJECT:              SimPathsFI
* DO-FILE NAME:         00D_generate_projections_fertility_FI.do
* DESCRIPTION:          Builds input/FI/projections_fertility.xlsx - the
* 						fertility-rate-by-year workbook ("FertilityByYear"
* 						sheet; births per 1000 women aged 18-49, computed
* 						from input/FI/align_popProjections.xlsx) read by
* 						regression_estimates/FI/04_reg_fertility_FI.do
* 						and, at simulation runtime, by Parameters.java
* 						(resolveCountryFile - see FertilityAlignment.java).
********************************************************************************
* COUNTRY:              Finland
* AUTHORS: 				Tiina Sävilammi
* LAST UPDATE:          December 2026 TS
********************************************************************************
* NOTES:
* 		FI adaptation (2026-08-02, tiinasav): new file. A real run of
* 		04_reg_fertility_FI.do failed on "projections_fertility.xlsx not
* 		found" - unlike EL/HU/IT/PL, no such file existed yet anywhere for
* 		FI (confirmed by search - no do-file in this repo produces it for
* 		any country; every other country's copy is a hand-placed external
* 		artefact). Rather than hand-author FI's own version the same
* 		undocumented way, this script builds it from sourced tfr_YYYY
* 		globals in 00A_master_conditions_FI.do, mirroring
* 		00C_generate_time_series_factor_FI.do's own approach for
* 		time_series_factor.xlsx, so the provenance of every value is
* 		traceable.
*
* 		SOURCE: input/FI/align_popProjections.xlsx, sheet Population_projections
* 		(Tilastokeskus StatFin 11re and 14wx; see that file's Info sheet).
* 		Until 2026-11-27: tfr_YYYY (StatFin 12du, total fertility rate).
*
* 		FI adaptation (2026-11-27, tiinasav): the value written for each year
* 		is no longer the TFR but 1000 times the age-0 population (both sexes)
* 		over women aged $fertrate_age_min-$fertrate_age_max, whole country,
* 		from input/FI/align_popProjections.xlsx (StatFin 11re actual
* 		population, 14wx projection) - the same formula and data Java uses
* 		for the F1 regressor FertilityRate
* 		(Parameters.calculateFertilityRatesFromProjections; Java uses it by
* 		region). Reason: F1 had been estimated on the TFR (about 1.8) while
* 		Java gives about 56; with its coefficient (2.149, PL 0.015) every
* 		fertile woman gave birth from 2012 on, and population alignment
* 		removed the surplus newborns with their families. The years now run
* 		from $first_sim_year to the last year of align_popProjections.xlsx.
* 		04_reg_fertility_FI.do must be re-run after this file. The
* 		FertilityByYear sheet is added with "modify", so the Info sheet
* 		written first is kept (a workbook-level "replace" had deleted it).
* 		The tfr_YYYY globals are no longer used here.
*
* 		SHEET FORMAT: matches the existing (UK-sourced placeholder, never
* 		replaced with real Polish data) input/PL/projections_fertility.xlsx
* 		exactly: row 1 = "Fertility", then one column per year (plain
* 		numbers); row 2 = "Value", then that year's rate in the matching
* 		column. Columns run from $first_sim_year to the last year of
* 		align_popProjections.xlsx; 04 merges only the years of its panel,
* 		and Java's decision-model dummies use the later years.
* 		FI adaptation (2026-12-22, tiinasav): 04_reg_fertility_FI.do now
* 		reads this sheet without firstrow and takes each year from row 1
* 		(it used to count the years from column B = 2011), and it stops if
* 		the sheet is not in this shape.
* 		FI adaptation (2026-12-22, tiinasav): on Linux this script had left
* 		A1 empty, so 04 stopped. The sheet is now written without the
* 		sheet's own replace, A1 is written a second time after the years,
* 		and the sheet is read back and checked; the run stops here if it
* 		differs from what was written (see the notes at the sheet).
*
* 		OUTPUT LOCATION: written directly to input/FI/projections_fertility.xlsx
* 		(the canonical path Parameters.java's resolveCountryFile() reads) -
* 		04_reg_fertility_FI.do's own "import excel" line was updated to read
* 		from this same canonical copy instead of a separate
* 		regression_estimates/FI/data/ working copy, avoiding the exact
* 		drift risk already identified and fixed for time_series_factor.xlsx
* 		(see 00C's own header note).
*******************************************************************************/


/* ============================================================
   CONFIGURATION
   ============================================================ */
local missing_globals ""
if "${dir_work}"        == "" local missing_globals "`missing_globals' dir_work"
if "${country}"         == "" local missing_globals "`missing_globals' country"
if "${first_sim_year}"  == "" local missing_globals "`missing_globals' first_sim_year"
if "${fertrate_age_min}" == "" local missing_globals "`missing_globals' fertrate_age_min"
if "${fertrate_age_max}" == "" local missing_globals "`missing_globals' fertrate_age_max"
// FI adaptation (2026-12-23, tiinasav): path_repo_FI (simpathsfi_paths_FI.do, read by 00A)
if "${path_repo_FI}"    == "" local missing_globals "`missing_globals' path_repo_FI"

if `"`missing_globals'"' != "" {
    display as error "ERROR: required global(s) not set:`missing_globals'"
    display as error "Run 00_master_data_set_construction_FI.do (or at least 00A_master_conditions_FI.do) first, then re-run this file."
    exit 198
}

* Output directory: input/${country}/, a sibling of input_processing/ (this
* file's own directory) at the project root - not under $dir_work, which
* points inside input_processing/. FI adaptation (2026-08-02, tiinasav):
* 00_master_regression_estimates_FI.do and 00C both define this identical
* global too (04_reg_fertility_FI.do and 08_reg_wages_FI.do each read their
* own xlsx via that copy) - keep all definitions in sync if this path ever
* changes.
* FI adaptation (2026-09-10, tiinasav): switched from "$dir_work/../input/..."
* to a direct absolute path - see 00A_master_conditions_FI.do's own copy of
* this global for the full rationale (a mount-specific fileexists() issue
* with ".." traversal, not a logic bug).
* FI adaptation (2026-12-23, tiinasav): the repository folder comes from
* path_repo_FI (simpathsfi_paths_FI.do), as in 00A.
global dir_input_cc "${path_repo_FI}/input/${country}"
cap mkdir "$dir_input_cc"


/* ============================================================
   COMPUTE THE FERTILITY RATE FROM align_popProjections.xlsx
   ============================================================ */
* FI adaptation (2026-11-27, tiinasav): 1000 times the age-0 population over
* women aged fertrate_age_min-fertrate_age_max, whole country, by year - the
* formula of Parameters.calculateFertilityRatesFromProjections.
local popfile "$dir_input_cc/align_popProjections.xlsx"
capture confirm file "`popfile'"
if _rc != 0 {
    display as error "ERROR: `popfile' not found - it is in the repository under input/FI/."
    exit 601
}

preserve
import excel using "`popfile'", sheet("Population_projections") allstring clear

* Row 1 holds the headers: Gender, Region, Age, then one column per year.
foreach v of varlist _all {
    local h = strtrim(`v'[1])
    if "`h'" == "Gender" {
        rename `v' gender
    }
    else if "`h'" == "Region" {
        rename `v' region
    }
    else if "`h'" == "Age" {
        rename `v' age
    }
    else if real("`h'") < . {
        rename `v' pop`h'
    }
    else {
        drop `v'
    }
}
confirm variable gender region age
drop in 1
drop if gender == ""
destring age pop*, replace
reshape long pop, i(gender region age) j(year)

gen double births = pop if age == 0
gen double women  = pop if gender == "Female" & inrange(age, $fertrate_age_min, $fertrate_age_max)
collapse (sum) births women, by(year)
gen double rate = 1000 * births / women
keep if year >= $first_sim_year
sort year

if _N == 0 | year[1] != $first_sim_year {
    display as error "ERROR: align_popProjections.xlsx has no year $first_sim_year - 04_reg_fertility_FI.do expects the first column to be that year."
    exit 198
}
quietly count if missing(rate) | women == 0
if r(N) > 0 {
    display as error "ERROR: the fertility rate could not be computed for every year - check align_popProjections.xlsx."
    exit 198
}

local yr_list ""
local val_list ""
forvalues i = 1/`=_N' {
    local yr_list  "`yr_list' `=year[`i']'"
    local val_list "`val_list' `=rate[`i']'"
}
local last_yr = year[_N]
list year births women rate, noobs clean
restore


/* ============================================================
   WRITE projections_fertility.xlsx
   ============================================================ */
local outfile "$dir_input_cc/projections_fertility.xlsx"
local ts = c(current_date) + " " + c(current_time)

* --- Info sheet ---
putexcel set "`outfile'", sheet("Info") replace
putexcel A1 = "Purpose:", bold
putexcel B1 = "Fertility rate by year (births per 1000 women aged ${fertrate_age_min}-${fertrate_age_max}), used by SimPaths to project the fertility process (F1). Read at runtime by Parameters.java (resolveCountryFile, see FertilityAlignment.java) and by regression_estimates/FI/04_reg_fertility_FI.do."

putexcel A2 = "Country:", bold
putexcel B2 = "Finland (FI)"

putexcel A3 = "Generated:", bold
putexcel B3 = "`ts' by 00D_generate_projections_fertility_FI.do"

putexcel A5 = "Sheet used by model:", bold
putexcel B5 = "FertilityByYear."

putexcel A7 = "Source:", bold
putexcel B7 = "input/FI/align_popProjections.xlsx (Tilastokeskus StatFin 11re actual population and 14wx population projection), whole country."

putexcel A8 = "Units / interpretation:", bold
putexcel B8 = "Births per 1000 women aged ${fertrate_age_min}-${fertrate_age_max} per year: 1000 times the age-0 population (both sexes) over women aged ${fertrate_age_min}-${fertrate_age_max} - the formula of Parameters.calculateFertilityRatesFromProjections, which Java uses (by region) for the F1 regressor FertilityRate."

putexcel A9 = "Coverage:", bold
putexcel B9 = "$first_sim_year-`last_yr'."


* --- FertilityByYear sheet ---
* FI adaptation (2026-08-02, tiinasav): written directly with putexcel in the
* exact wide shape 04_reg_fertility_FI.do's own import/xpose logic expects
* (see this file's header note) - not the long Year/Value shape 00C uses for
* time_series_factor.xlsx, since that sheet's own consumer expects rows, not
* columns, per year.
// FI adaptation (2026-12-22, tiinasav): sheet("FertilityByYear") without
// the sheet's own replace. A real run on 2026-12-22 left A1 of this sheet
// empty (A2 "Value", the years and the rates were all there), and
// 04_reg_fertility_FI.do stopped on it. The cause is not known; the suspect
// is the sheet's replace on a sheet that does not exist yet, so the first
// cell written after it may be lost. The replace is not needed: the Info
// write above already replaced the whole workbook, so this sheet is always
// new here. A1 is written again after the year loop, and the sheet is read
// back and checked below. Java needs A1: ExcelAssistant.loadCoefficientMap
// reads it as the header of the key column and fails on an empty cell.
putexcel set "`outfile'", sheet("FertilityByYear") modify
putexcel A1 = "Fertility"
putexcel A2 = "Value"

local col_num = 1
foreach yr of local yr_list {
    local col_num = `col_num' + 1

    * Convert col_num to an Excel column letter (A=1, B=2, ...) - same
    * base-26 conversion already used in 01_reg_education_FI.do's own
    * horizontal-label putexcel loop.
    local n = `col_num'
    local col ""
    while `n' > 0 {
        local rem = mod(`n' - 1, 26)
        local col = char(65 + `rem') + "`col'"
        local n = floor((`n' - 1)/26)
    }

    local val_idx = `col_num' - 1
    local val : word `val_idx' of `val_list'
    putexcel `col'1 = `yr'
    putexcel `col'2 = `val'
}
// FI adaptation (2026-12-22, tiinasav): A1 written a second time, see the
// note above the putexcel set of this sheet.
putexcel A1 = "Fertility"

// FI adaptation (2026-12-22, tiinasav): read the sheet back and stop if it
// is not what was written: A1 "Fertility", A2 "Value", one column per year
// in yr_list order with that year in row 1 and its rate in row 2, and no
// other columns. A missing year or rate fails the check (a missing value
// compares unequal to any year and gives a missing difference, which is
// larger than the tolerance). The tolerance is relative, 1e-6, in case
// import excel stores a rate as float.
preserve
import excel "`outfile'", sheet("FertilityByYear") clear
local n_yrs : word count `yr_list'
local first_yr : word 1 of `yr_list'
local fbk_ok = (_N == 2 & c(k) == `n_yrs' + 1)
if `fbk_ok' {
    capture confirm string variable A
    if _rc != 0 local fbk_ok = 0
}
if `fbk_ok' {
    if strtrim(A[1]) != "Fertility" | strtrim(A[2]) != "Value" local fbk_ok = 0
}
if `fbk_ok' {
    local j = 0
    foreach v of varlist _all {
        if "`v'" == "A" continue
        local ++j
        capture confirm numeric variable `v'
        if _rc != 0 {
            local fbk_ok = 0
            continue, break
        }
        local yr_j : word `j' of `yr_list'
        local val_j : word `j' of `val_list'
        if `v'[1] != `yr_j' | abs(`v'[2] - `val_j') > 1e-6 * abs(`val_j') {
            local fbk_ok = 0
        }
    }
}
if !`fbk_ok' {
    display as error "00D_generate_projections_fertility_FI.do: the FertilityByYear sheet of `outfile' does not hold what was written (A1 Fertility and the years `first_yr'-`last_yr' in row 1, A2 Value and the rates in row 2, `n_yrs' year columns). What it holds:"
    describe, short
    if _N > 0 list in 1/`=min(5, _N)', noobs
    exit 459
}
restore
display as text "00D_generate_projections_fertility_FI.do: FertilityByYear read back and checked (A1 Fertility, A2 Value, `n_yrs' years)."

display "projections_fertility.xlsx saved to:"
display "`outfile'"
