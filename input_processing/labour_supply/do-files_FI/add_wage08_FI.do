**************************************************************************
*           Labour supply: hourly wage from SimPaths' own wage equations
*           (08_reg_wages_FI.do) for the hours alternatives
* AUTHORS:     Tiina Sävilammi
* LAST UPDATE: November 2026
************************************************************************
// FI adaptation (2026-10-07, tiinasav): no PL counterpart. Called by script
// 1 (std singles and couples) when ls_wage_source = "08" (00A), with the
// persons in memory right after script 1's own Heckman wage imputation.
// User decision 2026-10-07, after arkisto/do-files_FI/diagnostics/ls_4a_wage08_test_FI.do: the
// Heckman wage yivwg was about the same for everyone (non-workers included),
// which left the utility models' income coefficients at zero; with 08's wage
// they turned positive.
//
// The wage is computed as Java computes the full-time potential wage
// (Person.updateFullTimeHourlyEarnings), so that the utility models are
// estimated with the wage the simulation gives them:
//   - the linear score of 08's wage equation from ls_wage08_wb (the
//     workbook Java reads): W1fb / W1mb for those with a wage in the
//     previous panel wave (Java: employed last year), else W1fa / W1ma;
//   - Pt = 0 (full-time) and no random term;
//   - exp(score), converted from base_price_year prices to the price level
//     of the EUROMOD system year (policy_year) with the CPI globals of 00A.
// The regressors come from 08's own data (${country}-_pooled_ipop2.dta in
// dir_reg_data: lagged log wage, real wage growth), panel wave
// ls_health_panel_year, linked by id as in add_original_SILC_vars.do.
//
// Changes the data in memory:
//   yivwg       = 08's full-time wage where it can be computed (else the
//                 Heckman wage is kept); EUROMOD and the earnings of every
//                 hours alternative are built from it. The script stops if
//                 anyone in the labour supply sample keeps the Heckman wage
//                 (2026-10-12); outside the sample it has no effect
//   yivwg_heck  = script 1's Heckman wage, kept for comparison
//   ls_ptf      = exp(b_Pt) of the person's equation (1 when the Heckman
//                 wage is kept): script 1 and adult children 1 multiply the
//                 earnings of alternatives under ls_java_min_hours_ft hours by
//                 it, as Person.getHourlyWageRate
//   ls_wage08   = 1 when the wage comes from 08
//   ls_w08_why  = why not (0 = 08 wage; 1 = not in 08's data of the panel
//                 wave; 2 = in it, but education not 1-3, i.e. in
//                 education, which 08 excludes; 3 = in it, another
//                 regressor missing)
// Coverage by sex goes to the log and to
// ${dir_reg_data}/diag_11_ls_wage_source_FI.dta (11B, section 3g).
// FI adaptation (2026-10-07, tiinasav): the coverage file also counts the
// reasons above and, among those with the 08 wage, how the previous wave's
// wage behind W1fb/W1mb was obtained (02_create_variables_FI.do's
// flag_wage_imp_panel / flag_wage_hotdeck) and how many have the panel's
// imputed health (flag_dhe_imp: not the selected respondent, the only one
// who answers PH010), so the share still resting on imputation can be
// judged (user request 2026-10-07).

local missing_globals ""
foreach g in ls_wage08_wb dir_reg_data country policy_year base_price_year ls_health_panel_year drgn1_lvl2 drgn1_lvl2_name {
    if "${`g'}" == "" local missing_globals "`missing_globals' `g'"
}
if "`missing_globals'" != "" {
    display as error "add_wage08_FI.do: required global(s) not set:`missing_globals' - run 00A_master_conditions_FI.do first."
    exit 198
}
local fi_py = real(substr("${policy_year}", 4, 4))
if "${cpi_`fi_py'}" == "" | "${cpi_${base_price_year}}" == "" {
    display as error "add_wage08_FI.do: cpi_`fi_py' or cpi_${base_price_year} not set in 00A_master_conditions_FI.do."
    exit 198
}
local fi_px = ${cpi_`fi_py'} / ${cpi_${base_price_year}}
local fi_p08 "${dir_reg_data}/${country}-_pooled_ipop2.dta"
capture confirm file "`fi_p08'"
if _rc != 0 {
    display as error "add_wage08_FI.do: `fi_p08' not found - run regression_estimates/FI/08_reg_wages_FI.do first."
    exit 601
}
capture confirm variable idperson yivwg dgn
if _rc != 0 {
    display as error "add_wage08_FI.do: idperson, yivwg or dgn missing from the data in memory."
    exit 111
}

preserve

* ---- 08's coefficients, as Java reads them ----
foreach eq in W1fa W1ma W1fb W1mb {
    capture import excel "${ls_wage08_wb}", sheet("`eq'") clear
    if _rc != 0 {
        display as error "add_wage08_FI.do: sheet `eq' of ${ls_wage08_wb} could not be read (rc = " _rc ")."
        exit 601
    }
    keep A B
    quietly drop in 1
    quietly destring B, replace force
    local regs_`eq' ""
    forvalues i = 1/`=_N' {
        local nm = A[`i']
        local regs_`eq' "`regs_`eq'' `nm'"
        local c_`eq'_`nm' = B[`i']
    }
    display as text "add_wage08_FI.do: `eq' regressors:`regs_`eq''"
}
* FI adaptation (2026-11-24, tiinasav): the inverse Mills ratio, as Java
* computes it (Person.getInverseMillsRatio): pdf / cdf of the score of the
* selection equation of the same group (reg_employmentSelection.xlsx,
* sheets W1fa-sel ... W1mb-sel, in the folder of ls_wage08_wb). Read only
* when a wage sheet has the InverseMillsRatio row (08_reg_wages_FI.do
* exports it since 2026-11-24; before that the row was missing).
local fi_need_imr 0
foreach eq in W1fa W1ma W1fb W1mb {
    if strpos(" `regs_`eq'' ", " InverseMillsRatio ") > 0 local fi_need_imr 1
}
if `fi_need_imr' {
    local fi_selwb = subinstr("${ls_wage08_wb}", "reg_wages.xlsx", "reg_employmentSelection.xlsx", .)
    foreach eq in W1fa W1ma W1fb W1mb {
        capture import excel "`fi_selwb'", sheet("`eq'-sel") clear
        if _rc != 0 {
            display as error "add_wage08_FI.do: sheet `eq'-sel of `fi_selwb' could not be read (rc = " _rc ") - needed for the inverse Mills ratio of `eq'."
            exit 601
        }
        keep A B
        quietly drop in 1
        quietly destring B, replace force
        local regs_`eq's ""
        forvalues i = 1/`=_N' {
            local nm = A[`i']
            local regs_`eq's "`regs_`eq's' `nm'"
            * local name: c_ + equation + s_ + regressor, at most 29 characters
            local c_`eq's_`nm' = B[`i']
        }
        display as text "add_wage08_FI.do: `eq'-sel regressors:`regs_`eq's'"
    }
}

* ---- regressors in the panel wave and the score ----
use "`fi_p08'", clear
* 08 centres swv on 2010; lagged log wage from the previous wave
xtset idperson swv
gen double fi_l1lw = L.lwage_hour
* source of the previous wave's wage: 1 observed (same-year earnings over
* hours), 2 filled from the panel (02's rules), 3 hot deck; 0 = none, -1 =
* flags not in the data
gen byte fi_l1src = 0
capture confirm variable flag_wage_imp_panel flag_wage_hotdeck
if _rc == 0 {
    quietly replace fi_l1src = 1 if fi_l1lw < .
    quietly replace fi_l1src = 2 if fi_l1lw < . & L.flag_wage_imp_panel == 1
    quietly replace fi_l1src = 3 if fi_l1lw < . & L.flag_wage_hotdeck == 1
}
else quietly replace fi_l1src = -1 if fi_l1lw < .
* health from the panel's imputation (missing = flag not in the data)
gen byte fi_dheimp = .
capture confirm variable flag_dhe_imp
if _rc == 0 quietly replace fi_dheimp = (flag_dhe_imp == 1)
* FI adaptation (2026-11-24, tiinasav): the selection equations' lagged
* regressors (08's L1les_c3, li.mar, li.child). A person not in the
* previous wave (new rotation group) gets the current wave's value, as the
* lag is missing; counted below.
capture confirm variable L1les_c3 les_c3 mar child
if _rc != 0 {
    display as error "add_wage08_FI.do: L1les_c3, les_c3, mar or child not in `fi_p08' - run the current 08_reg_wages_FI.do first."
    exit 111
}
gen byte fi_l1les = L1les_c3
gen byte fi_l1mar = L.mar
gen byte fi_l1ch = L.child
gen byte fi_lagfill = missing(fi_l1les) | missing(fi_l1mar) | missing(fi_l1ch)
quietly replace fi_l1les = les_c3 if missing(fi_l1les)
quietly replace fi_l1mar = mar if missing(fi_l1mar)
quietly replace fi_l1ch = child if missing(fi_l1ch)
quietly keep if swv == ${ls_health_panel_year} - 2010
gen double x_Dag = dag
gen double x_Dag_sq = dag^2
gen byte x_Deh_c4_Medium = (deh_c4 == 2)
gen byte x_Deh_c4_Low = (deh_c4 == 3)
gen double x_Deh_c4_Medium_Dag = x_Deh_c4_Medium * dag
gen double x_Deh_c4_Low_Dag = x_Deh_c4_Low * dag
gen byte x_Dhe_Fair = (dhe == 2)
gen byte x_Dhe_Good = (dhe == 3)
gen byte x_Dhe_VeryGood = (dhe == 4)
gen byte x_Dhe_Excellent = (dhe == 5)
local k 2
while "${drgn1_lvl`k'}" != "" {
    gen byte x_${drgn1_lvl`k'_name} = (drgn1 == ${drgn1_lvl`k'})
    local ++k
}
gen byte x_Pt = 0
gen double x_RealWageGrowth = real_wage_growth
gen byte x_Y2020 = 0
gen byte x_Y2021 = 0
gen byte x_Constant = 1
gen double x_L1_log_hourly_wage = fi_l1lw
gen str4 fi_eq = cond(dgn == 0, "W1f", "W1m") + cond(fi_l1lw < ., "b", "a")
* FI adaptation (2026-11-24, tiinasav): inverse Mills ratio of the person's
* own group (0 when the wage sheets have no InverseMillsRatio row)
gen byte x_Les_c3_Student_L1 = (fi_l1les == 2) if !missing(fi_l1les)
gen byte x_Les_c3_NotEmployed_L1 = (fi_l1les == 3) if !missing(fi_l1les)
gen byte x_Dcpst_Partnered_L1 = (fi_l1mar == 1) if !missing(fi_l1mar)
gen byte x_D_Children_L1 = (fi_l1ch == 1) if !missing(fi_l1ch)
gen double x_InverseMillsRatio = 0
if `fi_need_imr' {
    quietly replace x_InverseMillsRatio = .
    foreach eq in W1fa W1ma W1fb W1mb {
        tempvar z
        quietly gen double `z' = 0
        foreach r of local regs_`eq's {
            capture confirm variable x_`r'
            if _rc != 0 {
                display as error "add_wage08_FI.do: no variable for regressor `r' of `eq'-sel - add it to this script."
                exit 111
            }
            quietly replace `z' = `z' + `c_`eq's_`r'' * x_`r'
        }
        quietly replace x_InverseMillsRatio = normalden(`z') / normal(`z') if fi_eq == "`eq'"
        drop `z'
    }
    quietly count if fi_lagfill == 1
    display as text "add_wage08_FI.do: inverse Mills ratio included; " r(N) " persons of the wave without the previous wave's status get the current wave's values for the lagged selection regressors."
    tabstat x_InverseMillsRatio, by(fi_eq) statistics(n mean p50 max) nototal
}
gen double fi_xb = .
foreach eq in W1fa W1ma W1fb W1mb {
    tempvar s
    quietly gen double `s' = 0
    foreach r of local regs_`eq' {
        capture confirm variable x_`r'
        if _rc != 0 {
            display as error "add_wage08_FI.do: no variable for regressor `r' of `eq' - add it to this script."
            exit 111
        }
        quietly replace `s' = `s' + `c_`eq'_`r'' * x_`r'
    }
    quietly replace fi_xb = `s' if fi_eq == "`eq'"
    drop `s'
}
* a score needs the person's own characteristics (08 excludes deh_c4 0)
quietly replace fi_xb = . if missing(dag, dhe, drgn1, real_wage_growth) | !inlist(deh_c4, 1, 2, 3)
gen byte fi_rsn = 0
quietly replace fi_rsn = 2 if !inlist(deh_c4, 1, 2, 3)
quietly replace fi_rsn = 3 if fi_rsn == 0 & missing(fi_xb)
gen double fi_ptf = .
foreach eq in W1fa W1ma W1fb W1mb {
    local bpt 0
    if "`c_`eq'_Pt'" != "" local bpt = `c_`eq'_Pt'
    quietly replace fi_ptf = exp(`bpt') if fi_eq == "`eq'"
}
gen double fi_w08 = exp(fi_xb) * `fi_px'
* EUROMOD's idperson (rb030) from the panel's idperson, as in
* add_original_SILC_vars.do
gen str20 fi_idp_str = string(idperson, "%20.0f")
drop idperson
gen double idperson = real(substr(fi_idp_str, 6, .))
capture isid idperson
if _rc != 0 {
    display as error "add_wage08_FI.do: the recovered rb030 is not unique in wave ${ls_health_panel_year}."
    exit 459
}
keep idperson fi_w08 fi_ptf fi_eq fi_rsn fi_l1src fi_dheimp
tempfile fi_w
save `fi_w'

restore

* ---- replace the wage ----
capture drop yivwg_heck ls_ptf ls_wage08
gen double yivwg_heck = yivwg
merge m:1 idperson using `fi_w', keep(1 3) gen(fi_w8_m)
gen byte ls_wage08 = (fi_w8_m == 3 & fi_w08 < . & fi_w08 > 0)
replace yivwg = fi_w08 if ls_wage08 == 1
gen double ls_ptf = cond(ls_wage08 == 1, fi_ptf, 1)
gen byte ls_w08_why = cond(ls_wage08 == 1, 0, cond(fi_w8_m == 1, 1, cond(fi_rsn == 2, 2, 3)))
label define ls_w08_why 0 "08 wage" 1 "not in 08's data of the wave" 2 "in it, in education" 3 "in it, regressor missing", replace
label values ls_w08_why ls_w08_why
label var ls_w08_why "why the Heckman wage is kept (0 = 08 wage)"
label var yivwg "hourly wage of the hours alternatives (08's full-time wage where ls_wage08)"
label var yivwg_heck "script 1's Heckman wage (PL's imputation)"
label var ls_wage08 "yivwg from 08_reg_wages_FI.do's equations"
label var ls_ptf "part-time wage factor exp(b_Pt), under ls_java_min_hours_ft hours"

display as text _n "add_wage08_FI.do: wage from 08 (1) or Heckman kept (0), labour supply sample by sex:"
capture noisily tab dgn ls_wage08 if temp_not_flexible == 0
display as text _n "Why the Heckman wage is kept, labour supply sample:"
capture noisily tab ls_w08_why dgn if temp_not_flexible == 0
display as text _n "Equations used:"
capture noisily tab fi_eq dgn if temp_not_flexible == 0 & ls_wage08 == 1
display as text _n "Full-time wage, EUR per hour (${policy_year} prices): 08 (yivwg) and Heckman (yivwg_heck), labour supply sample:"
capture noisily tabstat yivwg yivwg_heck if temp_not_flexible == 0 & ls_wage08 == 1, by(dgn) stat(n p10 p25 p50 p75 p90) nototal

* coverage for the 11B report
tempname fi_cv
tempfile fi_cv_f
// FI adaptation (2026-10-12, tiinasav): also p10, p25, p75 and p90 of the
// 08 wage, for the wage distribution table of 11B (3g), which no longer
// shows the Heckman wage (user request 2026-10-12: FI results only).
postfile `fi_cv' byte dgn long(n n08) double(p50_08 p50_heck p10_08 p25_08 p75_08 p90_08) long(n_nopan n_edu n_oth n_eqb n_l1obs n_l1pan n_l1hd n_dheimp) using `fi_cv_f', replace
foreach g in 0 1 {
    capture confirm variable temp_not_flexible
    local fi_if "dgn == `g'"
    if _rc == 0 local fi_if "`fi_if' & temp_not_flexible == 0"
    quietly count if `fi_if'
    local n = r(N)
    quietly count if `fi_if' & ls_wage08 == 1
    local n08 = r(N)
    local m08 .
    local mh .
    foreach p in 10 25 75 90 {
        local q`p' .
    }
    if `n08' > 0 {
        quietly summarize yivwg if `fi_if' & ls_wage08 == 1, detail
        local m08 = r(p50)
        foreach p in 10 25 75 90 {
            local q`p' = r(p`p')
        }
        quietly summarize yivwg_heck if `fi_if' & ls_wage08 == 1, detail
        local mh = r(p50)
    }
    * reasons for the Heckman wage, and the sources behind the 08 wage
    forvalues r = 1/3 {
        quietly count if `fi_if' & ls_w08_why == `r'
        local nr`r' = r(N)
    }
    quietly count if `fi_if' & ls_wage08 == 1 & fi_l1src != 0
    local neqb = r(N)
    forvalues s = 1/3 {
        quietly count if `fi_if' & ls_wage08 == 1 & fi_l1src == `s'
        local nl`s' = r(N)
    }
    quietly count if `fi_if' & ls_wage08 == 1 & fi_dheimp == 1
    local ndi = r(N)
    post `fi_cv' (`g') (`n') (`n08') (`m08') (`mh') (`q10') (`q25') (`q75') (`q90') (`nr1') (`nr2') (`nr3') (`neqb') (`nl1') (`nl2') (`nl3') (`ndi')
}
postclose `fi_cv'
preserve
    use `fi_cv_f', clear
    gen str10 wage_source = "08"
    gen str11 run_date = "`c(current_date)'"
    fi_save "${dir_reg_data}/diag_11_ls_wage_source_FI.dta", replace
restore

// FI adaptation (2026-10-12, tiinasav): stop if 08's wage is missing for
// anyone in the labour supply sample. The Heckman wage kept for them would
// mix two wage models in one estimation sample (user decision 2026-10-12).
// Checked after the coverage file is saved, so 11B (3g) still shows the
// counts by reason. Outside the sample (temp_not_flexible = 1, hours always
// 0) the wage has no effect and the Heckman wage may stay.
capture confirm variable temp_not_flexible
if _rc != 0 {
    display as error "add_wage08_FI.do: temp_not_flexible missing - the 08 wage coverage of the labour supply sample cannot be checked."
    exit 111
}
quietly count if temp_not_flexible == 0 & ls_wage08 != 1
if r(N) > 0 {
    display as error "add_wage08_FI.do: 08's wage could not be computed for " r(N) " persons in the labour supply sample (temp_not_flexible == 0); they would keep script 1's Heckman wage. Reasons (ls_w08_why: 1 not in 08's data of wave ${ls_health_panel_year}, 2 in education, 3 regressor missing):"
    tab ls_w08_why dgn if temp_not_flexible == 0 & ls_wage08 != 1, missing
    exit 459
}
display as text "add_wage08_FI.do: 08's wage computed for everyone in the labour supply sample."
drop fi_w8_m fi_w08 fi_ptf fi_eq fi_rsn fi_l1src fi_dheimp
