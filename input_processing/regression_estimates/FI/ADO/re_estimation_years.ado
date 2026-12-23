*! re_estimation_years - keep the estimation years of the regression scripts
* FI adaptation (2026-12-21, tiinasav): no PL counterpart. Keeps the rows of
* the estimation years, survey years (swv) first_sim_year - 1 to
* last_sim_year (00A_master_conditions_FI.do, see the note below
* last_data_year). Every regression script calls it right after loading the
* pooled data, so all models are estimated on the same years:
*     use "$dir_input_data/${country}_pooled_ipop", clear
*     re_estimation_years
* 10 uses 08's saved data, which is already restricted, and only checks it.
* Dropping the years after last_sim_year changes no lag, because lags look
* back.
* An .ado file, not a program defined in 00A (as it was at first): every
* regression script starts with "clear all", which drops the programs in
* memory, and a real run of 01_reg_education_FI.do stopped on 2026-12-21
* with "command re_estimation_years is unrecognized". 00A puts this folder
* on the adopath, which "clear all" does not clear, and Stata loads the
* program from here on its next call.
program define re_estimation_years
    version 14
    if "${first_sim_year}" == "" | "${last_sim_year}" == "" {
        display as error "re_estimation_years: first_sim_year or last_sim_year not set. Run 00A_master_conditions_FI.do first, in this Stata session."
        exit 198
    }
    capture confirm numeric variable swv
    if _rc != 0 {
        display as error "re_estimation_years: numeric variable swv (survey year) not found in the data."
        exit 111
    }
    local ref = ${first_sim_year} - 1
    local rel = ${last_sim_year}
    quietly count if !inrange(swv, `ref', `rel')
    if r(N) > 0 {
        display as text "re_estimation_years: dropping " r(N) " rows outside the estimation years `ref'-`rel', by survey year:"
        tab swv if !inrange(swv, `ref', `rel'), missing
    }
    quietly keep if inrange(swv, `ref', `rel')
    if _N == 0 {
        display as error "re_estimation_years: no rows in the estimation years `ref'-`rel'."
        exit 2000
    }
    display as text "re_estimation_years: " as result _N as text " rows in the estimation years `ref'-`rel'."
end
