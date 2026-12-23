**************************************************************************
*           Labour supply: imputed and observed wage by chosen hours
*           (box plots)
* AUTHORS:     Tiina Sävilammi
* LAST UPDATE: October 2026
************************************************************************
// FI adaptation (2026-10-06, tiinasav): no PL counterpart. Diagnostic only:
// changes nothing in the production pipeline.
//
// Does the imputed wage separate those who work from those who do not?
// The utility models L1-L7 learn the value of income by comparing persons
// whose income gain from working (wage x hours, after taxes and benefits)
// differs. If the persons who do not work get a higher imputed wage
// yivwg (script 1, Heckman wage imputation) than the working have, the
// models see that those with the most to gain from work do not work, which
// pushes the income coefficients to zero or below. Among the working, wage
// and hours need not rise together (a higher wage can also mean fewer
// hours); there the imputed wage should simply look like the observed one.
//
// One figure per utility model L1-L7 (L3: the men of the couples, at the
// couple's chosen alternative), one panel: at each chosen weekly hours
// level (0 / 17 / 37 / 50) the imputed wage yivwg and the observed hourly
// wage temp_obs_wage of the working side by side (no observed wage at 0). The title gives the correlation of chosen
// hours with each wage among the working. Persons as in the estimation
// samples (2a, 2b, adult children 2), self-employed included.
//
// Run by hand in the same Stata session after FI master-elast.do (seconds,
// no EUROMOD run), or let the master call it after 4d:
//   do "$do_files/diagnostics/ls_wage_by_hours_box_FI.do"
// Output: $dir_reg_out/graphs/ls_wage_hours_box_<L1-L7>_FI.png (shown by
// 11B, section 3e) and the log diag_wage_hours_box.

local missing_globals ""
foreach g in dir_reg_out local_data log impmethod {
    if "${`g'}" == "" local missing_globals "`missing_globals' `g'"
}
if "`missing_globals'" != "" {
    display as error "ls_wage_by_hours_box_FI.do: required global(s) not set:`missing_globals'"
    display as error "Run 00A_master_conditions_FI.do and FI master-elast.do first (in this same Stata session)."
    exit 198
}

capture log close
fi_log_using "${log}/diag_wage_hours_box", replace
clear all
cd "$local_data"

capture program drop fi_wh_one
program define fi_wh_one
    * One utility model: file, short name for the graph file, title,
    * partner's hours variable to hold at its minimum ("" = none; the
    * chosen alternative needs none, also for couples), condition selecting
    * the model's sex ("" = all).
    args file tag title other sexcond
    capture use `"`file'"', clear
    if _rc != 0 {
        display as text "`file' not found - `tag' skipped."
        exit
    }
    capture confirm variable sim_flag
    if _rc == 0 quietly keep if sim_flag == 0
    if `"`sexcond'"' != "" quietly keep if `sexcond'
    capture confirm variable temp_idorigperson2 lhw temp_choicehh yivwg temp_obs_wage
    if _rc != 0 {
        display as error "`file': temp_idorigperson2, lhw, temp_choicehh, yivwg or temp_obs_wage missing - `tag' skipped."
        exit
    }
    if "`other'" != "" {
        quietly bysort temp_idorigperson2: egen double fi_omin = min(`other')
        quietly keep if `other' == fi_omin
    }
    * the chosen alternative: one row per person
    quietly keep if temp_choicehh == 1
    gen int hours = round(lhw)
    quietly count
    local n = r(N)
    quietly corr hours yivwg if hours > 0
    local r1 = string(r(rho), "%4.2f")
    quietly corr hours temp_obs_wage if hours > 0
    local r2 = string(r(rho), "%4.2f")
    display as text _n "`title': N = `n'; corr(chosen hours, imputed wage) = `r1', corr(chosen hours, observed wage) = `r2' (working only)"
    tabstat yivwg temp_obs_wage, by(hours) stat(n p25 p50 p75) nototal
    * FI adaptation (2026-10-07, tiinasav): one panel, the imputed and the
    * observed wage side by side at each chosen hours level (user request;
    * earlier two separate panels). At 0 hours there is no observed wage.
    quietly replace temp_obs_wage = . if hours == 0
    graph box yivwg temp_obs_wage, over(hours) nooutsides ///
        box(1, fcolor("219 234 254") lcolor("42 120 214")) ///
        box(2, fcolor("229 231 235") lcolor("107 114 128")) ///
        legend(order(1 "Imputed wage yivwg" 2 "Observed wage (working)") rows(1) position(6)) ///
        ytitle("EUR per hour") b1title("Chosen weekly hours") ///
        title("`title' (N = `n')", size(medium)) ///
        subtitle("Correlation of chosen hours with the wage, working: imputed `r1', observed `r2'", size(small)) ///
        note("Outside values not shown. Wage imputation method ${impmethod} (2 = the working get their observed wage). Source: `file'.", size(vsmall)) ///
        graphregion(color(white)) xsize(10) ysize(6) name(fi_wh_`tag', replace)
    local gf "$dir_reg_out/graphs/ls_wage_hours_box_`tag'_FI.png"
    capture graph export "`gf'", width(2000) replace
    if _rc != 0 {
        shell rm "`gf'"
        graph export "`gf'", width(2000) replace
    }
end

local w "${impmethod}"
fi_wh_one "singles_indep_wage`w'.dta" "L1" "L1 single women (4a)" "" "dgn == 0"
fi_wh_one "singles_indep_wage`w'.dta" "L2" "L2 single men (4a)" "" "dgn == 1"
fi_wh_one "couples_wage`w'.dta" "L3" "L3 couples, men (4c)" "" ""
fi_wh_one "singles_dep_wage`w'.dta" "L4" "L4 women, partner not flexible (4b)" "" "dgn == 0"
fi_wh_one "singles_dep_wage`w'.dta" "L5" "L5 men, partner not flexible (4b)" "" "dgn == 1"
fi_wh_one "singles_indep_wage`w'-dropped_sample.dta" "L6" "L6 adult children, women (4d)" "" "dgn == 0"
fi_wh_one "singles_indep_wage`w'-dropped_sample.dta" "L7" "L7 adult children, men (4d)" "" "dgn == 1"

log close
