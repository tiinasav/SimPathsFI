*! fi_ls_childfit - observed and predicted employment by the youngest child's age
* FI adaptation (2026-12-01, tiinasav): no PL counterpart (user decision
* 2026-12-01: estimate the child terms of 00A's ls_child_terms in Stata
* first and judge them before Java gets them). Run by 4a-4c right after
* the model's choice probabilities are predicted, on the estimation data
* (sim_flag 0). For each case (temp_idorigperson2):
*   observed  = 1 if the chosen alternative (temp_choicehh 1) has hours > 0;
*   predicted = the sum of the choice probabilities of the alternatives
*               with hours > 0 (the expected share working, no draws).
* Cells: sex x the youngest child's age at the interview (script 1's
* temp_ych_int: 0, 1, 2, 3-6, 7-17, no child under 18) and all; means
* weighted by dwt, n = cases. The rows of this model and sex replace their
* earlier rows in ${dir_reg_data}/diag_11_ls_childfit_FI.dta (11B reads it).
* Usage: fi_ls_childfit [if], model(L1) prob(<probability>) hours(<hours>) sex(<0, 1 or dgn>)
*   hours: the hours of the person the row is about (couples: lhw for the
*   man, sp_lhw for the woman); sex: a number or an expression.
program define fi_ls_childfit
    version 14
    syntax [if], Model(string) Prob(varname) Hours(varname) Sex(string)
    marksample touse, novarlist
    capture confirm variable temp_ych_int
    if _rc != 0 {
        display as text "fi_ls_childfit: temp_ych_int not in the data - skipped (script 1 of 2026-12-01 or later makes it)."
        exit
    }
    foreach v in temp_choicehh temp_idorigperson2 dwt {
        capture confirm variable `v'
        if _rc != 0 {
            display as error "fi_ls_childfit: `v' not in the data."
            exit 111
        }
    }
    preserve
    quietly keep if `touse'
    if _N == 0 {
        display as text "fi_ls_childfit: no rows for `model' - skipped."
        restore
        exit
    }
    quietly gen byte fi_wk = (`hours' > 0 & !missing(`hours'))
    quietly gen double fi_pw = `prob' * fi_wk
    quietly gen byte fi_ow = (temp_choicehh == 1) * fi_wk
    quietly gen double fi_sx = `sex'
    quietly collapse (sum) pred = fi_pw obs = fi_ow (first) ych = temp_ych_int wt = dwt sx = fi_sx, by(temp_idorigperson2)
    quietly gen byte grp = 5
    quietly replace grp = ych if inrange(ych, 0, 2)
    quietly replace grp = 3 if inrange(ych, 3, 6)
    quietly replace grp = 4 if inrange(ych, 7, 17)
    quietly gen byte one = 1
    tempfile cells
    quietly save `cells'
    quietly collapse (mean) obs pred (rawsum) n = one [aw = wt], by(sx grp)
    tempfile bygrp
    quietly save `bygrp'
    use `cells', clear
    quietly collapse (mean) obs pred (rawsum) n = one [aw = wt], by(sx)
    quietly gen byte grp = 9
    quietly append using `bygrp'
    quietly gen str3 model = "`model'"
    quietly gen byte child_terms = ${ls_child_terms}
    quietly gen byte lhw_selfrep = ${ls_lhw_selfrep}
    quietly gen str11 run_date = "`c(current_date)'"
    label define fi_lcf_grp 0 "0" 1 "1" 2 "2" 3 "3-6" 4 "7-17" 5 "none" 9 "all", replace
    label values grp fi_lcf_grp
    display as text _n "fi_ls_childfit `model': share working, observed and predicted (expected), by the youngest child's age at the interview (weighted by dwt):"
    format obs pred %5.3f
    list sx grp n obs pred, noobs sepby(sx) abbreviate(12)
    quietly levelsof sx, local(fi_sxs)
    tempfile new
    quietly save `new'
    local fi_f "${dir_reg_data}/diag_11_ls_childfit_FI.dta"
    capture confirm file "`fi_f'"
    if _rc == 0 {
        use "`fi_f'", clear
        foreach s of local fi_sxs {
            quietly drop if model == "`model'" & sx == `s'
        }
        quietly append using `new'
    }
    else use `new', clear
    sort model sx grp
    fi_save "`fi_f'", replace
    restore
end
