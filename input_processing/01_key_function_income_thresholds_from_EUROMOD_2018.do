/*******************************************************************************
* PROJECT:        SimPaths EU
* DO-FILE NAME:   01_key_function_income_thresholds_from_EUROMOD_2018.do
* DESCRIPTION:    Calculate clean 2018 KEY_FUNCTION income thresholds directly
*                 from raw EUROMOD output for PL, EL, HU and IT, and for FI
*                 (FI adaptation (2026-12-04, tiinasav): FI added).
*
*                 Rule implemented:
*                   1. Import raw 2018 EUROMOD person-level file
*                   2. Aggregate ils_origy to benefit-unit level
*                   3. Keep benefit units with 1 or 2 adults only
*                   4. Keep positive original income only
*                   5. Calculate unweighted 33rd and 67th percentiles
*                   6. Convert monthly values to weekly values
*
*                 The script evaluates two grouping approaches per country:
*                   - model_bu:     the benefit-unit HeadID that SimPaths uses
*                                   in the simulation (matches the Java model)
*                   - alternate_bu: an alternative EUROMOD tax-unit HeadID that
*                                   groups individuals differently (e.g. nuclear
*                                   family vs. extended cohabiting family), used
*                                   here for comparison to assess how the choice
*                                   of benefit-unit definition affects thresholds
*
* AUTHORS:        (original author not recorded in this file), Tiina Sävilammi
* LAST UPDATE:    December 2026
*
* OUTPUTS:        input_processing/key_function_income_thresholds_2018.xlsx
*                 (sheets results and info)
*                 FI adaptation (2026-12-04, tiinasav): corrected; the code has always
*                 written this file, not documentation/..._clean2018.dta/.xlsx
*
* NOTES:          - Percentiles use linear interpolation on the sorted
*                   aggregated benefit-unit incomes.
*                 - Values are reported in local currency per week.
*                 - FI adaptation (2026-12-04, tiinasav): a country whose EUROMOD file
*                   is missing is skipped with a note, and its earlier rows in
*                   the output workbook are kept. Each country's donor files
*                   are licensed data that only some machines hold (the FI
*                   server is expected to hold FI only).
*                 - FI adaptation (2026-12-04, tiinasav): the FI values go to
*                   input/FI/parameters.xlsx, sheet Parameters:
*                   KEY_FUNCTION_HU2_LO_INCOME and KEY_FUNCTION_HU2_HI_INCOME
*                   (the model_bu row, rounded). Until then FI uses the PL
*                   values 140 and 287, which are in zloty.
*                 - Run from the repository root (the folder holding input/).
*******************************************************************************/

version 18
clear all
set more off
set type double


/*******************************************************************************
* LOCATE PROJECT ROOT
*******************************************************************************/

// FI adaptation (2026-12-04, tiinasav): the repository root is recognised by input/system_bu_names.xlsx,
// which every checkout has, instead of PL's EUROMOD file, which is licensed data
local dir_w "`c(pwd)'"
capture confirm file "`dir_w'/input/system_bu_names.xlsx"
if _rc {
    local dir_w "/Users/pineapple/IdeaProjects/SimPathsFI_APR"
}

capture confirm file "`dir_w'/input/system_bu_names.xlsx"
if _rc {
    di as error "Project root not found. Run this file from the repository root (the folder holding input/) or set local dir_w."
    exit 601
}

local dir_out "`dir_w'/input_processing"
local out_xlsx "`dir_out'/key_function_income_thresholds_2018.xlsx"

local ref_year 2018
local weeks_per_month = 365.25 / (7 * 12)

// FI adaptation (2026-12-04, tiinasav): FI added; the country loop below runs over this list
local countries "PL EL HU IT FI"


/*******************************************************************************
* HELPER: INTERPOLATED QUANTILE
*******************************************************************************/

capture program drop interp_quantile
program define interp_quantile, rclass
    syntax varname(numeric) , P(real)

    quietly count if !missing(`varlist')
    local N = r(N)
    if `N' == 0 {
        return scalar q = .
        return scalar n = 0
        exit
    }

    scalar __h = 1 + (`N' - 1) * `p'
    local lo = floor(scalar(__h))
    local hi = ceil(scalar(__h))

    quietly summarize `varlist' in `lo'/`lo', meanonly
    scalar __q_lo = r(mean)

    quietly summarize `varlist' in `hi'/`hi', meanonly
    scalar __q_hi = r(mean)

    return scalar q = scalar(__q_lo) + (scalar(__h) - `lo') * (scalar(__q_hi) - scalar(__q_lo))
    return scalar n = `N'

    scalar drop __h __q_lo __q_hi
end


/*******************************************************************************
* INITIALISE RESULTS STORAGE
*******************************************************************************/

tempfile results_tmp
tempname post_handle

postfile `post_handle' ///
    str2 country ///
    str3 currency ///
    str12 approach ///
    str32 bu_id ///
    int ref_year ///
    long n_bu ///
    double lo_monthly ///
    double hi_monthly ///
    double lo_weekly ///
    double hi_weekly ///
    int lo_weekly_rounded ///
    int hi_weekly_rounded ///
    using `results_tmp', replace


/*******************************************************************************
* LOOP OVER COUNTRIES
*******************************************************************************/

// FI adaptation (2026-12-04, tiinasav): the loop records which countries were processed
// and which were skipped for a missing EUROMOD file
local processed ""
local skipped ""

foreach country of local countries {

    if "`country'" == "PL" {
        local iso_code   "pl"
        local currency   "PLN"
        local model_bu   "tu_fambu_pl_HeadID"
        local alt_bu     "tu_fa_itjt_pl_HeadID"
    }
    else if "`country'" == "EL" {
        local iso_code   "el"
        local currency   "EUR"
        local model_bu   "tu_bu_el_HeadID"
        local alt_bu     "tu_it_fa_el_HeadID"
    }
    else if "`country'" == "HU" {
        local iso_code   "hu"
        local currency   "HUF"
        local model_bu   "tu_cbfam_hu_HeadID"
        local alt_bu     "tu_cpfam_hu_HeadID"
    }
    else if "`country'" == "IT" {
        local iso_code   "it"
        local currency   "EUR"
        local model_bu   "tu_bu_it_HeadID"
        local alt_bu     "tu_fa_family_it_HeadID"
    }
    else if "`country'" == "FI" {
        // FI adaptation (2026-12-04, tiinasav): FI's EUROMOD file and benefit units
        local iso_code   "fi"
        local currency   "EUR"
        local model_bu   "tu_family18_fi_HeadID"
        local alt_bu     "tu_family17_fi_HeadID"
    }

    local euromod_file "`dir_w'/input/`country'/EUROMODoutput/`iso_code'_`ref_year'_std.txt"
    capture confirm file "`euromod_file'"
    // FI adaptation (2026-12-04, tiinasav): a missing EUROMOD file skips the country
    // instead of stopping the run
    if _rc {
        di as txt "Skipped `country': no EUROMOD file `euromod_file'"
        local skipped "`skipped' `country'"
        continue
    }
    local processed "`processed' `country'"

    di as txt "Processing `country' from `euromod_file'"

    import delimited using "`euromod_file'", clear delim(tab) stringcols(_all) varnames(1) case(preserve)

    keep `model_bu' `alt_bu' dag ils_origy
    destring dag ils_origy, replace force

    foreach approach in model_bu alternate_bu {

        preserve

        if "`approach'" == "model_bu" {
            local active_bu "`model_bu'"
        }
        else {
            local active_bu "`alt_bu'"
        }

        keep `active_bu' dag ils_origy
        rename `active_bu' bu_head_id

        drop if missing(bu_head_id)
        drop if missing(dag)
        drop if missing(ils_origy)

        gen byte adult = dag >= 18

        collapse ///
            (sum) monthly_original_income = ils_origy ///
            (sum) adult_count = adult, ///
            by(bu_head_id)

        keep if inrange(adult_count, 1, 2)
        keep if monthly_original_income > 0

        sort monthly_original_income

        quietly interp_quantile monthly_original_income, p(0.33)
        scalar __lo_monthly = r(q)
        local n_bu = r(n)

        quietly interp_quantile monthly_original_income, p(0.67)
        scalar __hi_monthly = r(q)

        scalar __lo_weekly = __lo_monthly / `weeks_per_month'
        scalar __hi_weekly = __hi_monthly / `weeks_per_month'

        local lo_round = round(scalar(__lo_weekly))
        local hi_round = round(scalar(__hi_weekly))

        post `post_handle' ///
            ("`country'") ///
            ("`currency'") ///
            ("`approach'") ///
            ("`active_bu'") ///
            (`ref_year') ///
            (`n_bu') ///
            (scalar(__lo_monthly)) ///
            (scalar(__hi_monthly)) ///
            (scalar(__lo_weekly)) ///
            (scalar(__hi_weekly)) ///
            (`lo_round') ///
            (`hi_round')

        scalar drop __lo_monthly __hi_monthly __lo_weekly __hi_weekly

        restore
    }
}

postclose `post_handle'

// FI adaptation (2026-12-04, tiinasav): stop only if no country had a EUROMOD file
if "`processed'" == "" {
    di as error "No EUROMOD file found for any of: `countries'. Nothing to compute."
    exit 601
}


/*******************************************************************************
* SAVE AND EXPORT RESULTS
*******************************************************************************/

use `results_tmp', clear

gen str30 sample_rule = "1-2 adults, positive income"
gen str18 weighting = "unweighted"
gen str24 income_measure = "ils_origy aggregated"
gen str20 time_unit = "weekly"

gen str20 lo_hi_weekly_exact = string(lo_weekly, "%9.2f") + " / " + string(hi_weekly, "%9.2f")
gen str20 lo_hi_weekly_round = string(lo_weekly_rounded, "%9.0f") + " / " + string(hi_weekly_rounded, "%9.0f")

// FI adaptation (2026-12-04, tiinasav): keep the earlier rows of the skipped countries
// from the existing workbook
capture confirm file "`out_xlsx'"
if _rc == 0 & "`skipped'" != "" {
    tempfile new_rows
    save `new_rows'
    import excel using "`out_xlsx'", sheet("results") firstrow clear
    gen byte keep_old = 0
    foreach c of local skipped {
        replace keep_old = 1 if country == "`c'"
    }
    keep if keep_old == 1
    drop keep_old
    append using `new_rows'
}

order country currency approach bu_id ref_year n_bu sample_rule weighting income_measure time_unit ///
    lo_monthly hi_monthly lo_weekly hi_weekly lo_weekly_rounded hi_weekly_rounded ///
    lo_hi_weekly_exact lo_hi_weekly_round

sort country approach

format lo_monthly hi_monthly lo_weekly hi_weekly %12.2f
compress

// FI adaptation (2026-12-04, tiinasav): read-only-save workaround (CLAUDE.md)
capture export excel using "`out_xlsx'", sheet("results") firstrow(variables) sheetreplace
if _rc != 0 {
    shell rm "`out_xlsx'"
    export excel using "`out_xlsx'", sheet("results") firstrow(variables) sheetreplace
}

// FI adaptation (2026-12-04, tiinasav): the info sheet lists the countries actually in the file
levelsof country, local(cc_in_file) clean
local cc_in_file : subinstr local cc_in_file " " ", ", all

putexcel set "`out_xlsx'", sheet("info") modify
putexcel A1=("Field")            B1=("Value")
putexcel A2=("Reference year")   B2=("2018")
putexcel A3=("Income variable")  B3=("ils_origy from raw EUROMOD output")
putexcel A4=("Aggregation")      B4=("Benefit-unit level sum by HeadID")
putexcel A5=("Sample rule")      B5=("Keep only benefit units with 1 or 2 adults and positive original income")
putexcel A6=("Percentiles")      B6=("33rd and 67th")
putexcel A7=("Weighting")        B7=("Unweighted")
putexcel A8=("Time conversion")  B8=("Weekly = monthly / (365.25 / (7 * 12))")
putexcel A9=("Approaches")       B9=("model_bu = model benefit-unit ID; alternate_bu = plausible raw EUROMOD alternative")
putexcel A10=("Countries")       B10=("`cc_in_file'")
putexcel A11=("Output values")   B11=("Local currency per week, exact and rounded")
putexcel A12=("Do-file")         B12=("01_key_function_income_thresholds_from_EUROMOD_2018.do")

di as txt "Saved results to:"
di as txt "  `out_xlsx'"
list country approach bu_id lo_hi_weekly_exact lo_hi_weekly_round, noobs abbreviate(32)

// FI adaptation (2026-12-04, tiinasav): tell where the FI values go
if strpos(" `processed' ", " FI ") > 0 {
    di as txt ""
    di as txt "FI: copy lo_weekly_rounded and hi_weekly_rounded of the FI model_bu row (tu_family18_fi_HeadID)"
    di as txt "    to input/FI/parameters.xlsx, sheet Parameters:"
    di as txt "    KEY_FUNCTION_HU2_LO_INCOME (cell B38) and KEY_FUNCTION_HU2_HI_INCOME (cell B37)."
    di as txt "    KEY_FUNCTION_HU2_INCOME_REF_YEAR (B40) must stay `ref_year'."
}
