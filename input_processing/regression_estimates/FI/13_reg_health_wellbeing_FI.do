/*******************************************************************************
* PROJECT:          SimPathsFI
* SECTION:          Health and wellbeing
* OBJECT:           Life satisfaction (DLS1, DLS2_Females, DLS2_Males)
* AUTHORS:          Andy Baxter (UK original), Tiina Sävilammi
* LAST UPDATE:      December 2026 TS
* COUNTRY:          Finland
********************************************************************************
* NOTES:
*       FI adaptation (2026-10-20, tiinasav): new, no PL equivalent. Ported
*       from the life satisfaction part of UK SimPaths
*       13_reg_health_wellbeing.do (simpaths/SimPaths, lines 966-1431); the
*       UK SF-12 models (DHE_MCS, DHE_PCS) of the same file are not ported,
*       SF-12 is not in EU-SILC.
*
*       DLS1 (baseline): OLS of life satisfaction dls (EU-SILC PW010, 0-10,
*       selected respondent only, 2021-) on lagged home ownership,
*       partnership, children, health, region, income quintile, disability,
*       lagged life satisfaction, lagged age, education, sex and a time
*       trend. Weighted (dwt), SEs clustered by person.
*
*       DLS2 (exposure effects, by sex, ages 25-64): person fixed effects
*       (reghdfe, absorb(idperson)) with the employment and poverty
*       transitions, income change, income decrease and current financial
*       distress added to DLS1's controls (user decision 2026-10-15: UK's
*       fixed-effects model as such; report N and persons, and tell the user
*       before changing anything if it does not work). As in UK, only the
*       exposure coefficients go to the DLS2 sheets; in the simulation they
*       are added to DLS1's prediction.
*
*       Deviations from the UK specification:
*        - dls is PW010 on its own 0-10 scale; UK rescales sclfsato 1-7.
*          Non-selected respondents have no PW010 and are not imputed.
*        - L.dhe_pcs replaced by Dhe_Fair_L1 ... Dhe_Excellent_L1, ethnicity
*          dropped, regions FI1B/FI1C/FI1D, Dlltsd_L1 for UK Dlltsd01_L1
*          (as in 12_reg_financial_distress_FI.do).
*        - UK's DLS2 COVID dummies y2020/y2021 are left out: with PW010
*          from 2021 and a lag needed, the sample starts in 2022.
*        - Employment transitions exclude the long-term disabled and income
*          change uses log(y + 1), as in FI Java.
*        - Narrow unemployment (2026-10-24, user's request): in DLS2's
*          employment transitions, unemployed = les_c4 3 and self-reported
*          unemployed (unemp 1), as in 14's filtered_unemp; other
*          non-employed years drop out. FI Java codes the broad definition
*          (les_c4 3), so Java needs the narrow one before using DLS2.
*
*       Output: reg_health_wellbeing.xlsx (sheets Info, Gof, DLS1,
*       DLS2_Females, DLS2_Males) and the DLS rows of reg_RMSE.xlsx in
*       $dir_reg_out; the report health_wellbeing_summary_FI.html (13B).
*       Run after 08/09, whose own runs recreate reg_RMSE.xlsx.
*******************************************************************************/

clear all

// FI adaptation (2026-10-20, tiinasav): stop with a clear message if
// 00A_master_conditions_FI.do (current version) has not been run in this
// session - an empty if-condition global otherwise fails later with a
// misleading "pw=dwt invalid name" r(198).
local missing_globals ""
foreach g in dir_input_data dir_reg_out dir_reg_data dir_reg_log dir_raw_results ///
    dir_scripts country drgn1_lvl2_name drgn1_lvl3_name drgn1_lvl4_name dls1_if_condition dls2_if_condition dls2_age_min dls2_age_max {
    if "${`g'}" == "" local missing_globals "`missing_globals' `g'"
}
if "`missing_globals'" != "" {
    display as error "Required global(s) not set:`missing_globals'. Run the current 00A_master_conditions_FI.do first, in this Stata session."
    exit 198
}
global rt_start_re13 = clock("`c(current_date)' `c(current_time)'", "DMYhms")
set more off
set type double
set maxvar 30000

cap log close
capture log using "$dir_reg_log/reg_health_wellbeing.log", replace
if _rc != 0 {
    shell rm "$dir_reg_log/reg_health_wellbeing.log"
    log using "$dir_reg_log/reg_health_wellbeing.log", replace
}

cap mkdir "$dir_raw_results/health_wellbeing"
cap mkdir "$dir_reg_out/graphs"

* reghdfe (UK DLS2) needs ftools and, from version 6, the require package
// FI adaptation (2026-10-20, tiinasav): the first real run had reghdfe but
// not require, and reghdfe stopped with r(9) ("reghdfe requires ... the
// require package"). Each package is now checked and installed on its own.
foreach pkg in require ftools reghdfe {
    capture which `pkg'
    if _rc != 0 capture ssc install `pkg', replace
}

do "$dir_scripts/wb_export_FI.do"

cap frame drop diagreg
frame create diagreg
frame diagreg {
    gen str16 process = ""
    gen double n = .
    gen double n_persons = .
    gen double n_singletons = .
    gen str32 fit_stat_name = ""
    gen double fit_stat_value = .
    gen double rmse = .
    gen strL if_condition = ""
    gen strL spec_cmdline = ""
    gen double stability_max_eig = .
    gen double stability_min_ratio = .
    gen strL check_status = ""
}


/********************************* SET EXCEL FILE *****************************/

putexcel set "$dir_reg_out/reg_health_wellbeing", sheet("Info") replace
putexcel A1 = "Description:", bold
putexcel B1 = "Model parameters governing projection of life satisfaction"
putexcel A2 = "Authors:", bold
putexcel B2 = "Andy Baxter, Ashley Burdett (UK); FI estimation Tiina Sävilammi"
putexcel A3 = "Last edit:", bold
putexcel B3 = "`c(current_date)'"
putexcel A5 = "Process:", bold
putexcel B5 = "Description:", bold
putexcel A6 = "DLS1"
putexcel B6 = "OLS of life satisfaction (PW010, 0-10) - individuals aged 16+, baseline effects"
putexcel A7 = "DLS2_Females"
putexcel B7 = "Person fixed effects, women aged 25-64 - exposure effects added to DLS1"
putexcel A8 = "DLS2_Males"
putexcel B8 = "Person fixed effects, men aged 25-64 - exposure effects added to DLS1"
putexcel A10 = "Notes:", bold
putexcel B10 = "Regions: FI1B, FI1C, FI1D; reference FI19. Health: lagged self-rated health (reference Poor) replaces the UK SF-12 physical score. No COVID dummies (PW010 from 2021, lag needed)."

putexcel set "$dir_reg_out/reg_health_wellbeing", sheet("Gof") modify
putexcel A1 = "Goodness of fit", bold


/********************************* PREPARE DATA *******************************/

use "$dir_input_data/${country}_pooled_ipop", clear
// FI adaptation (2026-12-21, tiinasav): estimation years only, survey years
// first_sim_year - 1 to last_sim_year (00A, program re_estimation_years).
re_estimation_years
xtset idperson swv
do "$dir_scripts/variable_update_wellbeing_FI.do"

// FI adaptation (2026-10-24, tiinasav): DLS2's employment transitions use the
// narrow unemployment definition, at the user's request (as in 14's
// filtered_unemp). In les_c4, not employed (3) also covers the disabled,
// those in domestic tasks, conscripts and other inactive persons; here only
// those who report being unemployed (unemp = 1: pl030 3, pl031 5 or pl032 2,
// built in 02_create_variables_FI.do) count as unemployed. filtered_unemp:
// 1 employed, 2 unemployed, 3 other not employed, 4 student or retired. The
// transitions are defined when both years are employed or unemployed, as
// UK's exp_emp, so a year in another non-employed status drops the
// observation from DLS2; the long-term disabled rule (dlltsd) is unchanged.
// The broad versions from variable_update_wellbeing_FI.do are replaced under
// the same Java names. FI Java still codes the broad definition, so the DLS2
// employment coefficients need a narrow definition in Java before use.
capture confirm variable unemp
if _rc != 0 {
    display as error "unemp not found in ${country}_pooled_ipop - rerun the data construction (02_create_variables_FI.do keeps it)."
    exit 111
}
replace unemp = . if unemp < 0
gen byte filtered_unemp = .
replace filtered_unemp = 1 if les_c4 == 1
replace filtered_unemp = 2 if les_c4 == 3 & unemp == 1
replace filtered_unemp = 3 if les_c4 == 3 & unemp == 0
replace filtered_unemp = 4 if inlist(les_c4, 2, 4)
lab var filtered_unemp "Narrow status: 1 employed, 2 unemployed, 3 other not employed, 4 student/retired"
gen byte filtered_unemp_ok = inlist(filtered_unemp, 1, 2) & inlist(L.filtered_unemp, 1, 2)
drop EmployedToUnemployed UnemployedToEmployed PersistentUnemployed
gen byte EmployedToUnemployed = (L.filtered_unemp == 1 & filtered_unemp == 2 & dlltsd != 1) if filtered_unemp_ok
gen byte UnemployedToEmployed = (L.filtered_unemp == 2 & filtered_unemp == 1 & L.dlltsd != 1) if filtered_unemp_ok
gen byte PersistentUnemployed = (L.filtered_unemp == 2 & filtered_unemp == 2 & dlltsd != 1 & L.dlltsd != 1) if filtered_unemp_ok

drop if dag < 16

local ctrl D_Home_owner_L1 Dcpst_Single_L1 Dnc_L1 ///
    Dhe_Fair_L1 Dhe_Good_L1 Dhe_VeryGood_L1 Dhe_Excellent_L1 ///
    ${drgn1_lvl2_name} ${drgn1_lvl3_name} ${drgn1_lvl4_name} ///
    Ydses_c5_Q2_L1 Ydses_c5_Q3_L1 Ydses_c5_Q4_L1 Ydses_c5_Q5_L1 ///
    Dlltsd_L1 Dls_L1 Dag_L1 Dag_sq_L1 Deh_c3_Medium Deh_c3_Low

local expo EmployedToUnemployed UnemployedToEmployed PersistentUnemployed ///
    NonPovertyToPoverty PovertyToNonPoverty PersistentPoverty ///
    RealIncomeChange RealIncomeDecrease_D FinancialDistress

local gofrow = 3
local rmse_rows ""


/********************************** DLS1 **************************************/

reg dls `ctrl' Dgn Year_transformed if ${dls1_if_condition} [pw=dwt], vce(cluster idperson)

matrix results = r(table)
matrix results = results[1..6,1...]'
putexcel set "$dir_raw_results/health_wellbeing/health_wellbeing", sheet("DLS1") replace
putexcel A3 = matrix(results), names nformat(number_d2)
putexcel J4 = matrix(e(V))

gen byte in_dls1 = e(sample)
predict p_dls1 if in_dls1, xb

local m_n = e(N)
local m_np = e(N_clust)
local m_fit = e(r2)
local m_rmse = e(rmse)
local m_spec `"`e(cmdline)'"'
wb_export, file("$dir_reg_out/reg_health_wellbeing") sheet("DLS1")
local m_maxeig = r(max_eig)
local m_minrat = r(min_ratio)
local m_status "PASS"
if `m_maxeig' < 1e-12 | `m_minrat' < 1e-12 local m_status "WARN: near-singular or ill-conditioned VCV"

frame diagreg {
    local r = _N + 1
    set obs `r'
    replace process = "DLS1" in `r'
    replace n = `m_n' in `r'
    replace n_persons = `m_np' in `r'
    replace fit_stat_name = "R2" in `r'
    replace fit_stat_value = `m_fit' in `r'
    replace rmse = `m_rmse' in `r'
    replace if_condition = "${dls1_if_condition}" in `r'
    replace spec_cmdline = `"`m_spec'"' in `r'
    replace stability_max_eig = `m_maxeig' in `r'
    replace stability_min_ratio = `m_minrat' in `r'
    replace check_status = "`m_status'" in `r'
}
putexcel set "$dir_reg_out/reg_health_wellbeing", sheet("Gof") modify
putexcel A`gofrow' = "DLS1 - Life satisfaction, baseline", bold
putexcel A`=`gofrow'+2' = "R-squared"
putexcel B`=`gofrow'+2' = `m_fit'
putexcel A`=`gofrow'+3' = "N"
putexcel B`=`gofrow'+3' = `m_n'
putexcel E`=`gofrow'+2' = "RMSE"
putexcel F`=`gofrow'+2' = `m_rmse'
local gofrow = `gofrow' + 6
local rmse_rows `"`rmse_rows' "DLS1 `m_rmse'""'


/********************************** DLS2 **************************************/

foreach sex in Females Males {
    local g = cond("`sex'" == "Females", 0, 1)
    capture noisily reghdfe dls `expo' `ctrl' Year_transformed ///
        if ${dls2_if_condition} & dgn == `g' [pw=dwt], ///
        absorb(idperson) vce(cluster idperson)
    local rc = _rc
    gen byte in_dls2_`sex' = 0
    // FI adaptation (2026-10-22, tiinasav): the areg fallback (used if
    // reghdfe failed) was removed at the user's request - reghdfe only, as
    // in UK. The require package that reghdfe 6 needs is installed above.
    if `rc' != 0 {
        frame diagreg {
            local r = _N + 1
            set obs `r'
            replace process = "DLS2_`sex'" in `r'
            replace if_condition = "${dls2_if_condition} & dgn == `g'" in `r'
            replace check_status = "FAIL: reghdfe stopped with r(`rc') - no sheet written" in `r'
        }
        continue
    }
    replace in_dls2_`sex' = e(sample)

    matrix results = r(table)
    matrix results = results[1..6,1...]'
    putexcel set "$dir_raw_results/health_wellbeing/health_wellbeing", sheet("DLS2_`sex'") modify
    putexcel A3 = matrix(results), names nformat(number_d2)

    local m_n = e(N)
    local m_np = e(N_clust)
    local m_ns = e(num_singletons)
    local m_fit = e(r2_within)
    local m_fitname "Within R2"
    local m_rmse = e(rmse)
    local m_spec `"`e(cmdline)'"'
    capture noisily wb_export, file("$dir_reg_out/reg_health_wellbeing") sheet("DLS2_`sex'") names(`expo')
    if _rc == 0 {
        local m_maxeig = r(max_eig)
        local m_minrat = r(min_ratio)
        local m_nexp = r(n_coef)
        local m_status "PASS"
        if `m_maxeig' < 1e-12 | `m_minrat' < 1e-12 local m_status "WARN: near-singular or ill-conditioned VCV"
        local n_expo : word count `expo'
        if `m_nexp' < `n_expo' local m_status "WARN: `=`n_expo'-`m_nexp'' exposure(s) omitted (no variation in the FE sample)"
    }
    else {
        local m_maxeig = .
        local m_minrat = .
        local m_status "FAIL: no exposure coefficient could be exported"
    }

    frame diagreg {
        local r = _N + 1
        set obs `r'
        replace process = "DLS2_`sex'" in `r'
        replace n = `m_n' in `r'
        replace n_persons = `m_np' in `r'
        replace n_singletons = `m_ns' in `r'
        replace fit_stat_name = "`m_fitname'" in `r'
        replace fit_stat_value = `m_fit' in `r'
        replace rmse = `m_rmse' in `r'
        replace if_condition = "${dls2_if_condition} & dgn == `g'" in `r'
        replace spec_cmdline = `"`m_spec'"' in `r'
        replace stability_max_eig = `m_maxeig' in `r'
        replace stability_min_ratio = `m_minrat' in `r'
        replace check_status = "`m_status'" in `r'
    }
    putexcel set "$dir_reg_out/reg_health_wellbeing", sheet("Gof") modify
    putexcel A`gofrow' = "DLS2_`sex' - Life satisfaction, exposure effects", bold
    putexcel A`=`gofrow'+2' = "`m_fitname'"
    putexcel B`=`gofrow'+2' = `m_fit'
    putexcel A`=`gofrow'+3' = "N"
    putexcel B`=`gofrow'+3' = `m_n'
    putexcel E`=`gofrow'+2' = "RMSE"
    putexcel F`=`gofrow'+2' = `m_rmse'
    putexcel E`=`gofrow'+3' = "Persons"
    putexcel F`=`gofrow'+3' = `m_np'
    local gofrow = `gofrow' + 6
    local rmse_rows `"`rmse_rows' "DLS2_`sex' `m_rmse'""'
}


/********************************** DIAGNOSTICS *******************************/

* Life satisfaction sample by year
preserve
    gen byte one = 1
    gen byte has_dls = (dls < .)
    gen byte has_dls_lag = (dls < . & Dls_L1 < .)
    collapse (rawsum) n16 = one n_dls = has_dls n_dls_lag = has_dls_lag ///
        n_dls1 = in_dls1 n_dls2f = in_dls2_Females n_dls2m = in_dls2_Males ///
        (mean) mean_dls = dls [aw=dwt], by(stm)
    keep if n_dls > 0
    capture quietly save "$dir_reg_data/diag_13_dls_by_year_FI.dta", replace
    if _rc != 0 {
        shell rm "$dir_reg_data/diag_13_dls_by_year_FI.dta"
        quietly save "$dir_reg_data/diag_13_dls_by_year_FI.dta", replace
    }
restore

* Exposure frequencies in the DLS2 samples (persons with variation matter)
cap frame drop expofreq
frame create expofreq str40 name str8 sample double(mean n_one)
foreach sex in Females Males {
    foreach v of local expo {
        quietly summarize `v' if in_dls2_`sex' [aw=dwt]
        local mv = r(mean)
        quietly count if in_dls2_`sex' & `v' == 1
        frame post expofreq ("`v'") ("`sex'") (`mv') (r(N))
    }
}
capture frame expofreq: quietly save "$dir_reg_data/diag_13_exposure_freq_FI.dta", replace
if _rc != 0 {
    shell rm "$dir_reg_data/diag_13_exposure_freq_FI.dta"
    frame expofreq: quietly save "$dir_reg_data/diag_13_exposure_freq_FI.dta", replace
}

* Sample file for diag_year_fit_FI.do (DLS1, linear)
preserve
    gen byte in_sample = in_dls1
    gen double p = p_dls1
    keep idperson swv stm dwt in_sample p dls
    capture quietly save "$dir_reg_data/DLS1_sample", replace
    if _rc != 0 {
        shell rm "$dir_reg_data/DLS1_sample.dta"
        quietly save "$dir_reg_data/DLS1_sample", replace
    }
restore

* FI adaptation (2026-12-10, tiinasav): the histogram of the predicted values is
* drawn by 13B from the saved sample file (pred_hist_FI.do), so a report run
* on its own shows a current figure.

capture frame diagreg: quietly save "$dir_reg_data/diag_13_regression_summary_FI.dta", replace
if _rc != 0 {
    shell rm "$dir_reg_data/diag_13_regression_summary_FI.dta"
    frame diagreg: quietly save "$dir_reg_data/diag_13_regression_summary_FI.dta", replace
}


/********************************** RMSE **************************************/

* DLS rows of reg_RMSE.xlsx (sheet RMSE, read by Parameters.java). Rows of
* other models (08, 09) are kept; old DLS rows are replaced.
preserve
    clear
    capture import excel "$dir_reg_out/reg_RMSE.xlsx", sheet("RMSE") firstrow clear
    if _rc != 0 {
        clear
        gen str20 REGRESSOR = ""
        gen double COEFFICIENT = .
    }
    capture tostring REGRESSOR, replace
    drop if inlist(REGRESSOR, "DLS1", "DLS2_Females", "DLS2_Males")
    foreach pair of local rmse_rows {
        local rn : word 1 of `pair'
        local rv : word 2 of `pair'
        local k = _N + 1
        set obs `k'
        replace REGRESSOR = "`rn'" in `k'
        replace COEFFICIENT = `rv' in `k'
    }
    capture export excel REGRESSOR COEFFICIENT using "$dir_reg_out/reg_RMSE.xlsx", sheet("RMSE", replace) firstrow(variables)
    if _rc != 0 {
        shell rm "$dir_reg_out/reg_RMSE.xlsx"
        export excel REGRESSOR COEFFICIENT using "$dir_reg_out/reg_RMSE.xlsx", sheet("RMSE", replace) firstrow(variables)
    }
restore

global rt_secs_re13 ""
if "${rt_start_re13}" != "" global rt_secs_re13 = round((clock("`c(current_date)' `c(current_time)'", "DMYhms") - ${rt_start_re13}) / 1000)

capture log close

// FI adaptation (2026-12-10, tiinasav): the year-by-year fit diagnostic
// for DLS1 is run by 13B itself (diag_year_fit_FI.do), so a
// summary run on its own shows a current result.
do "$dir_scripts/13B_reg_health_wellbeing_summary_FI.do"
