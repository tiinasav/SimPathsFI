/*******************************************************************************
* PROJECT:          SimPathsFI
* SECTION:          Health and wellbeing
* OBJECT:           Financial distress (FD)
* AUTHORS:          Andy Baxter, Erik Igelström (UK original), Tiina Sävilammi
* LAST UPDATE:      December 2026 TS
* COUNTRY:          Finland
********************************************************************************
* NOTES:
*       FI adaptation (2026-10-20, tiinasav): new, no PL equivalent. Ported
*       from UK SimPaths 11_reg_financial_distress.do (simpaths/SimPaths,
*       input/InitialPopulations/compile/RegressionEstimates). Numbered 12
*       here because 11 is SimPathsEU's labour supply (CLAUDE.md).
*
*       Model: logit of financial_distress (household makes ends meet with
*       great difficulty or difficulty, HS120 1-2, copied to every member) on
*       employment and poverty transitions, hours band, income change, lagged
*       capital and pension income, lagged benefit receipt, home ownership,
*       partnership, children, health, region, income quintile, disability,
*       lagged distress, sex, age, education and a time trend. Weighted
*       (dwt), standard errors clustered by person, as in UK.
*
*       Deviations from the UK specification:
*        - UK's SF-12 physical and mental scores (L.dhe_pcs, L.dhe_mcs) are
*          not in EU-SILC: replaced by lagged self-rated health
*          Dhe_Fair_L1 ... Dhe_Excellent_L1 (user decision 2026-10-15).
*        - Ethnicity (dot) dropped: not in the FI panel.
*        - Regions FI1B/FI1C/FI1D (lagged, as UK's L.drgn1).
*        - UK measures distress per person (finnow), FI per household (HS120).
*        - Employment transitions exclude the long-term disabled and the
*          income change uses log(y + 1), as in FI Java (see
*          variable_update_wellbeing_FI.do).
*        - Weekly hours: dummies for the FI labour supply categories (00A
*          fi_hrs_cat_cutoffs "34 40": Lhw_1_34, Lhw_35_40, Lhw_41plus,
*          reference 0 hours) instead of UK's Lhw_10 ... Lhw_40 (6-15, 16-25,
*          26-35, 36+), so the model fits the hours simulated by FI's labour
*          supply module (user decision 2026-10-28).
*        - D_Econ_benefits = household received social assistance or housing
*          allowance (HY060G/HY070G > 0) in t-1. FI Java's own definition is
*          any benefit (CHANGES_TO_CODE.md entry 890, decision still open).
*
*       Output: reg_financial_distress.xlsx (sheets Info, Gof, FI) in
*       $dir_reg_out, raw r(table) in raw_results/financial_distress, the
*       report financial_distress_summary_FI.html (12B).
*******************************************************************************/

clear all

// FI adaptation (2026-10-20, tiinasav): stop with a clear message if
// 00A_master_conditions_FI.do (current version) has not been run in this
// session - an empty if-condition global otherwise fails later with a
// misleading "pw=dwt invalid name" r(198).
local missing_globals ""
// FI adaptation (2026-10-28, tiinasav): fi_hrs_cat_cutoffs added (hours
// dummies, see variable_update_wellbeing_FI.do).
foreach g in dir_input_data dir_reg_out dir_reg_data dir_reg_log dir_raw_results ///
    dir_scripts country drgn1_lvl2_name drgn1_lvl3_name drgn1_lvl4_name fd_if_condition ///
    fi_hrs_cat_cutoffs {
    if "${`g'}" == "" local missing_globals "`missing_globals' `g'"
}
if "`missing_globals'" != "" {
    display as error "Required global(s) not set:`missing_globals'. Run the current 00A_master_conditions_FI.do first, in this Stata session."
    exit 198
}
global rt_start_re12 = clock("`c(current_date)' `c(current_time)'", "DMYhms")
set more off
set type double
set maxvar 30000

cap log close
capture log using "$dir_reg_log/reg_financial_distress.log", replace
if _rc != 0 {
    shell rm "$dir_reg_log/reg_financial_distress.log"
    log using "$dir_reg_log/reg_financial_distress.log", replace
}

cap mkdir "$dir_raw_results/financial_distress"
cap mkdir "$dir_reg_out/graphs"

do "$dir_scripts/wb_export_FI.do"

* Model summary rows for 12B (same frame pattern as 05)
cap frame drop diagreg
frame create diagreg
frame diagreg {
    gen str16 process = ""
    gen double n = .
    gen double n_persons = .
    gen str32 fit_stat_name = ""
    gen double fit_stat_value = .
    gen double chi2 = .
    gen double loglik = .
    gen double rmse = .
    gen strL if_condition = ""
    gen strL spec_cmdline = ""
    gen double stability_max_eig = .
    gen double stability_min_ratio = .
    gen str64 check_status = ""
}


/********************************* SET EXCEL FILE *****************************/

putexcel set "$dir_reg_out/reg_financial_distress", sheet("Info") replace
putexcel A1 = "Description:", bold
putexcel B1 = "Model parameters governing projection of financial distress"
putexcel A2 = "Authors:", bold
putexcel B2 = "Andy Baxter, Erik Igelström (UK); FI estimation Tiina Sävilammi"
putexcel A3 = "Last edit:", bold
putexcel B3 = "`c(current_date)'"
putexcel A5 = "Process:", bold
putexcel B5 = "Description:", bold
putexcel A6 = "FI"
putexcel B6 = "Logit of financial distress (household makes ends meet with great difficulty or difficulty, HS120 1-2) - individuals aged 16+"
putexcel A8 = "Notes:", bold
putexcel B8 = "Regions: FI1B Helsinki-Uusimaa, FI1C Etela-Suomi, FI1D Pohjois- ja Ita-Suomi; reference FI19 Lansi-Suomi. Health: lagged self-rated health (reference Poor) replaces the UK SF-12 scores. Weekly hours: FI labour supply categories (cut-offs ${fi_hrs_cat_cutoffs}), reference 0 hours."

putexcel set "$dir_reg_out/reg_financial_distress", sheet("Gof") modify
putexcel A1 = "Goodness of fit", bold


/********************************* PREPARE DATA *******************************/

use "$dir_input_data/${country}_pooled_ipop", clear
// FI adaptation (2026-12-21, tiinasav): estimation years only, survey years
// first_sim_year - 1 to last_sim_year (00A, program re_estimation_years).
re_estimation_years
xtset idperson swv
do "$dir_scripts/variable_update_wellbeing_FI.do"

drop if dag < 16

* UK's sheet calls the LAGGED distress indicator "FinancialDistress"
* (L.financial_distress); the helper's FinancialDistress is the current one.
replace FinancialDistress = FinancialDistress_L1


/********************************** ESTIMATION ********************************/

// FI adaptation (2026-10-28, tiinasav): the hours dummies are the FI labour
// supply categories built in variable_update_wellbeing_FI.do (Lhw_1_34,
// Lhw_35_40, Lhw_41plus with fi_hrs_cat_cutoffs "34 40"), not UK's
// Lhw_10 ... Lhw_40.
unab lhw_regs : Lhw_*
local fd_regs EmployedToUnemployed UnemployedToEmployed PersistentUnemployed ///
    `lhw_regs' RealIncomeChange RealIncomeDecrease_D ///
    NonPovertyToPoverty PovertyToNonPoverty PersistentPoverty Ypncp_L1 Ypnoab_L1 ///
    D_Econ_benefits D_Home_owner_L1 Dcpst_Single_L1 Dnc_L1 ///
    Dhe_Fair_L1 Dhe_Good_L1 Dhe_VeryGood_L1 Dhe_Excellent_L1 ///
    ${drgn1_lvl2_name} ${drgn1_lvl3_name} ${drgn1_lvl4_name} ///
    Ydses_c5_Q2_L1 Ydses_c5_Q3_L1 Ydses_c5_Q4_L1 Ydses_c5_Q5_L1 ///
    Dlltsd_L1 FinancialDistress Dgn Dag_L1 Dag_sq_L1 Deh_c3_Medium Deh_c3_Low ///
    Year_transformed

logit financial_distress `fd_regs' if ${fd_if_condition} [pw=dwt], vce(cluster idperson)

* Raw results
matrix results = r(table)
matrix results = results[1..6,1...]'
putexcel set "$dir_raw_results/financial_distress/financial_distress", sheet("FI") replace
putexcel A3 = matrix(results), names nformat(number_d2)
putexcel J4 = matrix(e(V))

gen in_sample = e(sample)
predict p if in_sample

local diagreg_n      = e(N)
local diagreg_np     = e(N_clust)
local diagreg_fitval = e(r2_p)
local diagreg_chi2   = e(chi2)
local diagreg_ll     = e(ll)
local diagreg_spec   `"`e(cmdline)'"'

* Java-facing sheet
wb_export, file("$dir_reg_out/reg_financial_distress") sheet("FI")
local diagreg_maxeig = r(max_eig)
local diagreg_minrat = r(min_ratio)
* Stability check as in 01-09, but a failure is reported (WARN), not a hard
* stop, so an unattended run still produces its report.
local diagreg_status "PASS"
if `diagreg_maxeig' < 1e-12 | `diagreg_minrat' < 1e-12 {
    local diagreg_status `"WARN: near-singular or ill-conditioned VCV (max eig `=string(`diagreg_maxeig', "%9.2e")', min/max `=string(`diagreg_minrat', "%9.2e")')"'
}

putexcel set "$dir_reg_out/reg_financial_distress", sheet("Gof") modify
putexcel A3 = "FI - Financial distress", bold
putexcel A5 = "Pseudo R-squared"
putexcel B5 = `diagreg_fitval'
putexcel A6 = "N"
putexcel B6 = `diagreg_n'
putexcel E5 = "Chi^2"
putexcel F5 = `diagreg_chi2'
putexcel E6 = "Log likelihood"
putexcel F6 = `diagreg_ll'

frame diagreg {
    local r = _N + 1
    set obs `r'
    replace process = "FD" in `r'
    replace n = `diagreg_n' in `r'
    replace n_persons = `diagreg_np' in `r'
    replace fit_stat_name = "Pseudo R2" in `r'
    replace fit_stat_value = `diagreg_fitval' in `r'
    replace chi2 = `diagreg_chi2' in `r'
    replace loglik = `diagreg_ll' in `r'
    replace if_condition = "${fd_if_condition}" in `r'
    replace spec_cmdline = `"`diagreg_spec'"' in `r'
    replace stability_max_eig = `diagreg_maxeig' in `r'
    replace stability_min_ratio = `diagreg_minrat' in `r'
    replace check_status = `"`diagreg_status'"' in `r'
}


/********************************** DIAGNOSTICS *******************************/

* Weighted mean of each regressor in the estimation sample (12B table)
cap frame drop regmeans
frame create regmeans str40 name double(mean)
foreach v of local fd_regs {
    quietly summarize `v' if in_sample [aw=dwt]
    frame post regmeans ("`v'") (r(mean))
}
capture frame regmeans: quietly save "$dir_reg_data/diag_12_regressor_means_FI.dta", replace
if _rc != 0 {
    shell rm "$dir_reg_data/diag_12_regressor_means_FI.dta"
    frame regmeans: quietly save "$dir_reg_data/diag_12_regressor_means_FI.dta", replace
}

* Estimation sample by year: N, weighted observed share, mean prediction
preserve
    keep if in_sample
    gen byte one = 1
    collapse (rawsum) n = one (mean) obs = financial_distress pred = p [aw=dwt], by(stm)
    capture quietly save "$dir_reg_data/diag_12_fd_by_year_FI.dta", replace
    if _rc != 0 {
        shell rm "$dir_reg_data/diag_12_fd_by_year_FI.dta"
        quietly save "$dir_reg_data/diag_12_fd_by_year_FI.dta", replace
    }
restore

* Sample file for diag_year_fit_FI.do
preserve
    keep idperson swv stm dwt in_sample p financial_distress
    capture quietly save "$dir_reg_data/FD_sample", replace
    if _rc != 0 {
        shell rm "$dir_reg_data/FD_sample.dta"
        quietly save "$dir_reg_data/FD_sample", replace
    }
restore

* FI adaptation (2026-12-10, tiinasav): the histogram of the predicted values is
* drawn by 12B from the saved sample file (pred_hist_FI.do), so a report run
* on its own shows a current figure.

capture frame diagreg: quietly save "$dir_reg_data/diag_12_regression_summary_FI.dta", replace
if _rc != 0 {
    shell rm "$dir_reg_data/diag_12_regression_summary_FI.dta"
    frame diagreg: quietly save "$dir_reg_data/diag_12_regression_summary_FI.dta", replace
}

global rt_secs_re12 ""
if "${rt_start_re12}" != "" global rt_secs_re12 = round((clock("`c(current_date)' `c(current_time)'", "DMYhms") - ${rt_start_re12}) / 1000)

capture log close

// FI adaptation (2026-12-10, tiinasav): the year-by-year fit diagnostic
// for FD is run by 12B itself (diag_year_fit_FI.do), so a
// summary run on its own shows a current result.
do "$dir_scripts/12B_reg_financial_distress_summary_FI.do"
