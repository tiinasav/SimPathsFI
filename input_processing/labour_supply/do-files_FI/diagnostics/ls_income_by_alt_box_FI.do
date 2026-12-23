**************************************************************************
*           Labour supply: income by hours alternative, worker type and
*           income type (box plots)
* AUTHORS:     Tiina Sävilammi
* LAST UPDATE: October 2026
************************************************************************
// FI adaptation (2026-10-06, tiinasav): no PL counterpart. Diagnostic only:
// changes nothing in the production pipeline.
//
// Why: ls_flat_income_diag_FI.do found that the persons whose household
// income does not rise with hours are all self-employed (temp_se = 1). This
// script checks that the problem is limited to them: for each estimation
// sample of the utility models L1-L7 it draws box plots of monthly income
// (EUR) by hours alternative (0 / 17 / 37 / 50 h, x axis), one row of
// panels per worker type in the observed state (employee = temp_em,
// self-employed = temp_se, not working = temp_nonworker, as script 1 assigns
// the alternatives' earnings) and one panel per income type:
//   Gross     own gross earnings in EUROMOD's output, yem + yse
//   Earnings  own earnings as EUROMOD counts them, ils_earns
//   Tax+SIC   own taxes and social insurance contributions, ils_tax + ils_sicee
//   Benefits  own benefits, ils_ben
//   Own disp. own disposable income, ils_dispy
//   HH disp.  household disposable income, hhcon (the variable L1-L7 use)
// For an employee the first five rise with hours; for the self-employed
// they stay flat if the self-employment income does not reach EUROMOD.
//
// One figure per utility model L1-L7, so women and men are separate
// (impmethod of 00A): singles_indep_wage (L1 women, L2 men), couples_wage
// (L3, men, with the woman at zero hours: the file has no worker type or
// income components for the women), singles_dep_wage (L4 women, L5 men)
// and singles_indep_wage-dropped_sample (L6 women, L7 men). Outside values are left out of
// the plots (nooutsides) so the boxes stay readable.
//
// Run by hand in the same Stata session after FI master-elast.do (it reads
// only the samples 2a, 2b and adult children 2 saved in local_data - seconds,
// no EUROMOD run), or let the master call it after 4d:
//   do "$do_files/diagnostics/ls_income_by_alt_box_FI.do"
// Output: $dir_reg_out/graphs/ls_income_box_<L1-L7>_FI.png (shown by 11B,
// section 3d) and the log diag_income_box in the labour supply log folder,
// with the medians behind the plots.

local missing_globals ""
foreach g in dir_reg_out local_data log impmethod {
    if "${`g'}" == "" local missing_globals "`missing_globals' `g'"
}
if "`missing_globals'" != "" {
    display as error "ls_income_by_alt_box_FI.do: required global(s) not set:`missing_globals'"
    display as error "Run 00A_master_conditions_FI.do and FI master-elast.do first (in this same Stata session)."
    exit 198
}

capture log close
fi_log_using "${log}/diag_income_box", replace
clear all
cd "$local_data"

capture program drop fi_box_one
program define fi_box_one
    * One utility model's persons: file, short name for the graph file,
    * title, partner's hours variable ("" for singles), condition selecting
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
    capture confirm variable temp_idorigperson2 lhw hhcon temp_em temp_se
    if _rc != 0 {
        display as error "`file': temp_idorigperson2, lhw, hhcon, temp_em or temp_se missing - `tag' skipped."
        exit
    }
    if "`other'" != "" {
        quietly bysort temp_idorigperson2: egen double fi_omin = min(`other')
        quietly keep if `other' == fi_omin
    }
    gen byte wtype = cond(temp_em == 1, 1, cond(temp_se == 1, 2, 3))
    * income types; a missing component leaves its type empty
    foreach v in yem yse ils_earns ils_tax ils_sicee ils_ben ils_dispy {
        capture confirm variable `v'
        if _rc != 0 quietly gen double `v' = .
    }
    gen double inc1 = yem + yse
    gen double inc2 = ils_earns
    gen double inc3 = ils_tax + ils_sicee
    gen double inc4 = ils_ben
    gen double inc5 = ils_dispy
    gen double inc6 = hhcon
    keep temp_idorigperson2 lhw wtype inc1-inc6
    * worker type labels with the number of persons
    foreach w in 1 2 3 {
        quietly count if wtype == `w'
        local nrow = r(N)
        quietly levelsof lhw, local(fi_h)
        local nh : word count `fi_h'
        local np`w' = round(`nrow' / max(`nh', 1))
    }
    label define fi_lab_wt 1 "Employees (n = `np1')" 2 "Self-employed (n = `np2')" 3 "Not working (n = `np3')", replace
    label values wtype fi_lab_wt
    quietly reshape long inc, i(temp_idorigperson2 lhw) j(itype)
    label define fi_lab_it 1 "Gross" 2 "Earnings" 3 "Tax+SIC" 4 "Benefits" 5 "Own disp." 6 "HH disp.", replace
    label values itype fi_lab_it
    gen int hours = round(lhw)
    display as text _n "`title': median monthly income (EUR) by worker type, income type and hours"
    preserve
    quietly collapse (median) inc, by(wtype itype hours)
    quietly reshape wide inc, i(wtype itype) j(hours)
    format inc* %9.0fc
    list, noobs sepby(wtype) abbreviate(12)
    restore
    * one row of panels per worker type (income types side by side, hours
    * on the x axis), the rows combined with a common y axis
    local fi_rows ""
    foreach wt in 1 2 3 {
        quietly count if wtype == `wt'
        if r(N) == 0 continue
        local wl : label fi_lab_wt `wt'
        graph box inc if wtype == `wt', over(hours, label(labsize(medsmall))) nooutsides ///
            by(itype, rows(1) note("") title("`wl'", size(medium) position(11) ring(1))) ///
            subtitle(, size(medsmall) fcolor(gs14) lcolor(gs14)) ///
            box(1, fcolor("219 234 254") lcolor("42 120 214")) marker(1, msize(vsmall)) ///
            ytitle("EUR per month", size(medsmall)) ylabel(, labsize(medsmall) angle(0) format(%9.0gc)) ///
            graphregion(color(white)) plotregion(color(white)) note("") ///
            name(fi_row`wt', replace) nodraw
        local fi_rows "`fi_rows' fi_row`wt'"
    }
    graph combine `fi_rows', cols(1) ycommon imargin(small) ///
        title("`title'", size(medium)) ///
        note("Monthly EUR in EUROMOD's output; x axis = weekly hours of the alternative. Gross = yem + yse, Earnings = ils_earns, Tax+SIC = ils_tax + ils_sicee," ///
             "Benefits = ils_ben, Own disp. = ils_dispy, HH disp. = hhcon. Outside values not shown. Source: `file'.", size(vsmall)) ///
        graphregion(color(white)) xsize(16) ysize(10) name(fi_box_`tag', replace)
    local gf "$dir_reg_out/graphs/ls_income_box_`tag'_FI.png"
    capture graph export "`gf'", width(2400) replace
    if _rc != 0 {
        shell rm "`gf'"
        graph export "`gf'", width(2400) replace
    }
end

local w "${impmethod}"
* one figure per utility model L1-L7 (L4-L5 and L6-L7 are one model per
* pair for women and men, but each sex has its own sheet, so its own figure)
fi_box_one "singles_indep_wage`w'.dta" "L1" "L1 single women (4a)" "" "dgn == 0"
fi_box_one "singles_indep_wage`w'.dta" "L2" "L2 single men (4a)" "" "dgn == 1"
fi_box_one "couples_wage`w'.dta" "L3" "L3 couples, men, woman at zero hours (4c)" sp_lhw ""
fi_box_one "singles_dep_wage`w'.dta" "L4" "L4 women, partner not flexible (4b)" "" "dgn == 0"
fi_box_one "singles_dep_wage`w'.dta" "L5" "L5 men, partner not flexible (4b)" "" "dgn == 1"
fi_box_one "singles_indep_wage`w'-dropped_sample.dta" "L6" "L6 adult children, women (4d)" "" "dgn == 0"
fi_box_one "singles_indep_wage`w'-dropped_sample.dta" "L7" "L7 adult children, men (4d)" "" "dgn == 1"

log close
