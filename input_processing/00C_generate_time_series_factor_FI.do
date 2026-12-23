/*******************************************************************************
* PROJECT:              SimPathsFI
* DO-FILE NAME:         00C_generate_time_series_factor_FI.do
* DESCRIPTION:          Builds input/FI/time_series_factor.xlsx - the macro
* 						uprating index workbook (gdp / inflation / wage_growth
* 						sheets, each rebased to BASE_PRICE_YEAR=2015) that the
* 						Java model reads at runtime (Parameters.java's
* 						loadTimeSeriesFactor* methods, resolveCountryFile) and
* 						that regression_estimates/FI/08_reg_wages_FI.do reads
* 						for its real_wage_growth regressor.
********************************************************************************
* COUNTRY:              Finland
* AUTHORS: 				Tiina Sävilammi
* LAST UPDATE:          December 2026 TS
********************************************************************************
* NOTES:
* 		FI adaptation (2026-08-01, tiinasav): new file - PL's own
* 		input/PL/time_series_factor.xlsx has no do-file anywhere in this repo
* 		that produces it (confirmed by search); it is a hand-maintained
* 		external artefact whose own Info sheet admits its upstream source is
* 		not fully documented. Rather than hand-author FI's own version the
* 		same undocumented way, this script builds it from sourced globals in
* 		00A_master_conditions_FI.do, so the provenance of every value is
* 		traceable.
*
* 		SOURCES:
* 		  - inflation sheet: reuses cpi_YYYY (Eurostat prc_hicp_aind, COICOP
* 		    CP00, geo=FI - see 00A_master_conditions_FI.do), already defined
* 		    on a base 2015=100 index (cpi_2015 = 100), so no rebasing is
* 		    mathematically needed here, but it is passed through the same
* 		    generic rebase routine as the other two sheets for consistency.
* 		  - wage_growth sheet: reuses avg_wage_YYYY (Tilastokeskus StatFin
* 		    tjt/11py.px - see 00A_master_conditions_FI.do), a EUR/month
* 		    level, not yet an index - rebased here to avg_wage_2015 = 100.
* 		  - gdp sheet: reuses gdp_YYYY (Tilastokeskus StatFin QNA table 132h,
* 		    B1GMH "Bruttokansantuote markkinahintaan", "Alkuperäinen sarja,
* 		    viitevuosi 2015, miljoonaa euroa" - real, not nominal, GDP level;
* 		    see 00A_master_conditions_FI.do), a EUR-million level, not yet an
* 		    index - rebased here to gdp_2015 = 100, same as avg_wage_YYYY.
* 		    TEMPORARY source (00A's own comment on gdp_YYYY has the details) -
* 		    a quarterly-table stand-in for StatFin's annual national-accounts
* 		    table, which currently errors for the user. PL's own "gdp" sheet
* 		    showed an implausible ~-16% drop in 2009 for an economy that
* 		    avoided recession that year (likely nominal GDP in EUR, distorted
* 		    by PLN depreciation, rather than a real volume index) - FI's own
* 		    gdp_YYYY was checked against known history instead (-8.1% in
* 		    2009, -2.5% in 2020, matching the financial crisis and Covid-19)
* 		    before being trusted.
*
* 		OUTPUT LOCATION: written directly to input/FI/time_series_factor.xlsx
* 		(the canonical path Parameters.java's resolveCountryFile() reads).
* 		PL's own copy of this file actually lives in
* 		regression_estimates/PL's own $dir_data (a Stata working-data copy
* 		manually kept in sync with input/PL/time_series_factor.xlsx by hand)
* 		- 08_reg_wages_PL.do's own header comment ("Make sure loaded into the
* 		external_data subfolder") doesn't even match that path, an
* 		inconsistency inherited from the PL original. FI avoids the drift
* 		risk entirely by having 08_reg_wages_FI.do read directly from the one
* 		canonical input/FI/ copy - see that file's own updated import line.
*
* 		YEARS - FI adaptation (2026-12-04, tiinasav): each sheet covers
* 		first_data_year to last_data_year (every year's global required) and
* 		then each later year up to ts_last_year (00A) while that year's
* 		global exists, so the sheets can end in different years. The
* 		inflation sheet reaches the donor set's last system year (2025);
* 		wage_growth ends where StatFin 11py ends. The Info sheet's Coverage
* 		row gives each sheet's years.
*
* 		BASE YEAR: all three sheets are rebased here so their year-2015 value
* 		equals exactly 100, matching this workbook's own documented
* 		convention (see the Info sheet written below) and the values already
* 		observed in PL's own workbook (its wage_growth sheet is exactly 100
* 		in 2015).
*******************************************************************************/


/* ============================================================
   CONFIGURATION
   ============================================================ */
local missing_globals ""
if "${dir_work}"         == "" local missing_globals "`missing_globals' dir_work"
if "${country}"          == "" local missing_globals "`missing_globals' country"
if "${first_data_year}"  == "" local missing_globals "`missing_globals' first_data_year"
if "${last_data_year}"   == "" local missing_globals "`missing_globals' last_data_year"
if "${base_price_year}"  == "" local missing_globals "`missing_globals' base_price_year"
// FI adaptation (2026-12-04, tiinasav): ts_last_year (00A), see the header
if "${ts_last_year}"     == "" local missing_globals "`missing_globals' ts_last_year"
// FI adaptation (2026-12-23, tiinasav): path_repo_FI (simpathsfi_paths_FI.do, read by 00A)
if "${path_repo_FI}"     == "" local missing_globals "`missing_globals' path_repo_FI"

if `"`missing_globals'"' != "" {
    display as error "ERROR: required global(s) not set:`missing_globals'"
    display as error "Run 00_master_data_set_construction_FI.do (or at least 00A_master_conditions_FI.do) first, then re-run this file."
    exit 198
}
if ${ts_last_year} < ${last_data_year} {
    display as error "ERROR: ts_last_year (${ts_last_year}) is before last_data_year (${last_data_year}) in 00A_master_conditions_FI.do."
    exit 198
}

* FI adaptation (2026-08-01, tiinasav): base_price_year is a Stata-side
* mirror of Parameters.BASE_PRICE_YEAR in the Java model, NOT the same
* variable - see the global's own definition/comment in
* 00A_master_conditions_FI.do for why these must be kept in sync manually.
local base_year ${base_price_year}

* Output directory: input/${country}/, a sibling of input_processing/ (this
* file's own directory) at the project root - not under $dir_work, which
* points inside input_processing/. FI adaptation (2026-08-01, tiinasav):
* 00_master_regression_estimates_FI.do defines this identical global too
* (08_reg_wages_FI.do reads time_series_factor.xlsx via that copy) - keep
* both definitions in sync if this path ever changes.
* FI adaptation (2026-09-10, tiinasav): switched from "$dir_work/../input/..."
* to a direct absolute path - see 00A_master_conditions_FI.do's own copy of
* this global for the full rationale (a mount-specific fileexists() issue
* with ".." traversal, not a logic bug).
* FI adaptation (2026-12-23, tiinasav): the repository folder comes from
* path_repo_FI (simpathsfi_paths_FI.do), as in 00A.
global dir_input_cc "${path_repo_FI}/input/${country}"
cap mkdir "$dir_input_cc"


/* ============================================================
   BUILD ONE SHEET'S Year/Value DATA (generic helper, called 3x below)
   ============================================================ */
* Each call: builds a Year/Value dataset in memory, rebased so year
* `base_year' has Value == 100, using per-year globals named `prefix'_YYYY
* (e.g. cpi_2015, avg_wage_2015, gdp_2015). Hard-stops naming the exact
* missing global if any year in [first_data_year, last_data_year] lacks one -
* same convention as fi_pop_YYYY's own loop in
* 05_drop_hholds_slice_and_refactoring_FI.do.
* FI adaptation (2026-08-01, tiinasav): base_year is passed in explicitly as
* a syntax option rather than read as a local or global from inside the
* program - Stata program blocks do NOT automatically see the caller's
* local macros, so a bare `base_year' reference here would silently
* resolve to an empty local, not the caller's value.
capture program drop build_index_series
// FI adaptation (2026-12-04, tiinasav): rclass - returns the series' last
// year in r(last_year) for the Info sheet's Coverage row.
program define build_index_series, rclass
    syntax, prefix(string) sourcefile(string) baseyear(integer)

    clear
    quietly set obs 0
    gen year = .
    gen value = .

    local i = 0
    forvalues yr = $first_data_year/$last_data_year {
        if "${`prefix'_`yr''}" == "" {
            display as error "ERROR: global `prefix'_`yr' is not defined in `sourcefile'."
            display as error "Add it (with a Source: comment, matching cpi_YYYY/avg_wage_YYYY's own style) before running 00C_generate_time_series_factor_FI.do."
            exit 198
        }
        local i = `i' + 1
        quietly set obs `i'
        quietly replace year  = `yr' in `i'
        quietly replace value = ${`prefix'_`yr''} in `i'
    }
    // FI adaptation (2026-12-04, tiinasav): the years after last_data_year
    // up to ts_last_year (00A) while `prefix'_YYYY exists; the first
    // missing year ends the series (see the header).
    local last_yr = $last_data_year
    local fi_more 1
    local fi_next = $last_data_year + 1
    forvalues yr = `fi_next'/$ts_last_year {
        if `fi_more' == 1 {
            if "${`prefix'_`yr''}" == "" {
                local fi_more 0
            }
            else {
                local i = `i' + 1
                quietly set obs `i'
                quietly replace year  = `yr' in `i'
                quietly replace value = ${`prefix'_`yr''} in `i'
                local last_yr = `yr'
            }
        }
    }
    display as text "`prefix': years $first_data_year-`last_yr' (ts_last_year ${ts_last_year})"

    quietly sum value if year == `baseyear'
    if r(N) == 0 {
        display as error "ERROR: `prefix'_`baseyear' is not defined - every sheet must be rebased to `baseyear' = 100."
        exit 198
    }
    local base_value = r(mean)
    quietly replace value = value / `base_value' * 100
    return local last_year `last_yr'
end


/* ============================================================
   GDP sheet
   ============================================================ */
* FI adaptation (2026-08-01, tiinasav): gdp_YYYY added to
* 00A_master_conditions_FI.do (TEMPORARY quarterly-table stand-in - see that
* global's own comment there for the full source note and the plan to
* switch to StatFin's annual table once it works again).
build_index_series, prefix(gdp) sourcefile(00A_master_conditions_FI.do) baseyear(`base_year')
local cov_gdp "${first_data_year}-`r(last_year)'"
tempfile gdp_data
save "`gdp_data'"


/* ============================================================
   Inflation sheet (from cpi_YYYY - already base 2015=100)
   ============================================================ */
build_index_series, prefix(cpi) sourcefile(00A_master_conditions_FI.do) baseyear(`base_year')
local cov_inflation "${first_data_year}-`r(last_year)'"
tempfile inflation_data
save "`inflation_data'"


/* ============================================================
   Wage growth sheet (from avg_wage_YYYY - EUR/month level, rebased here)
   ============================================================ */
build_index_series, prefix(avg_wage) sourcefile(00A_master_conditions_FI.do) baseyear(`base_year')
local cov_wage_growth "${first_data_year}-`r(last_year)'"
tempfile wage_growth_data
save "`wage_growth_data'"


/* ============================================================
   WRITE time_series_factor.xlsx
   ============================================================ */
local outfile "$dir_input_cc/time_series_factor.xlsx"
local ts = c(current_date) + " " + c(current_time)

* --- Info sheet ---
putexcel set "`outfile'", sheet("Info") replace
putexcel A1 = "Purpose:", bold
putexcel B1 = "Macroeconomic uprating index series used by SimPaths to revalue monetary amounts and wage-related inputs across years (gdp, inflation, wage_growth). Read at runtime by Parameters.java (resolveCountryFile) and by regression_estimates/FI/08_reg_wages_FI.do."

putexcel A2 = "Country:", bold
putexcel B2 = "Finland (FI)"

putexcel A3 = "Generated:", bold
putexcel B3 = "`ts' by 00C_generate_time_series_factor_FI.do"

putexcel A5 = "Sheets used by model:", bold
putexcel B5 = "gdp, inflation, wage_growth."

putexcel A7 = "Source - gdp:", bold
putexcel B7 = "Tilastokeskus StatFin QNA table 132h, B1GMH Bruttokansantuote markkinahintaan, Alkuperainen sarja/viitevuosi 2015/miljoonaa euroa - annual totals summed from quarters. TEMPORARY stand-in for StatFin's annual table (statfin_vtp_pxt_11sf.px) - see gdp_YYYY in 00A_master_conditions_FI.do."

putexcel A8 = "Source - inflation:", bold
putexcel B8 = "Eurostat prc_hicp_aind (HICP, all-items, COICOP CP00, geo=FI) - see cpi_YYYY in 00A_master_conditions_FI.do."

putexcel A9 = "Source - wage_growth:", bold
putexcel B9 = "Tilastokeskus StatFin tjt/11py.px (average monthly wage income, ages 18-64) - see avg_wage_YYYY in 00A_master_conditions_FI.do. Rebased here from a EUR/month level to an index (base year = 100)."

putexcel A11 = "Units / interpretation:", bold
putexcel B11 = "All three sheets store index values, not currency amounts, rebased so that year `base_year' = 100."

putexcel A12 = "Coverage:", bold
// FI adaptation (2026-12-04, tiinasav): each sheet's own years (see the header)
putexcel B12 = "gdp `cov_gdp', inflation `cov_inflation', wage_growth `cov_wage_growth'."


* --- gdp sheet ---
use "`gdp_data'", clear
export excel year value using "`outfile'", sheet("gdp", replace) ///
    cell(A1) firstrow(varlabels) nolabel
putexcel set "`outfile'", sheet("gdp") modify
putexcel A1 = "Year"
putexcel B1 = "Value"

* --- inflation sheet ---
use "`inflation_data'", clear
export excel year value using "`outfile'", sheet("inflation", replace) ///
    cell(A1) firstrow(varlabels) nolabel
putexcel set "`outfile'", sheet("inflation") modify
putexcel A1 = "Year"
putexcel B1 = "Value"

* --- wage_growth sheet ---
use "`wage_growth_data'", clear
export excel year value using "`outfile'", sheet("wage_growth", replace) ///
    cell(A1) firstrow(varlabels) nolabel
putexcel set "`outfile'", sheet("wage_growth") modify
putexcel A1 = "Year"
putexcel B1 = "Value"

display "time_series_factor.xlsx saved to:"
display "`outfile'"

cap program drop build_index_series
