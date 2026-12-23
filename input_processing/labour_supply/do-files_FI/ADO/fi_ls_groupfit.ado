*! fi_ls_groupfit - observed and predicted work by group in a utility model
* FI adaptation (2026-12-03, tiinasav): no PL counterpart (user request
* 2026-12-03: the utility models L1-L7 get an observed-predicted check like
* the other models' year-by-year fit, diag_year_fit_FI.do). The models are
* estimated on one EUROMOD year, so the groups are age, education and the
* number of children instead of years. Run by 4a-4d right after the
* model's choice probabilities are predicted, on its estimation sample.
* Per case (temp_idorigperson2), from the person's own hours (couples: lhw
* for the man, sp_lhw for the woman):
*   observed  = the value at the chosen alternative (temp_choicehh 1);
*   predicted = the value expected over the choice probabilities (no draws);
* for working (hours > 0) and weekly hours by group, and for the share of
* each hours category for the whole sample (cat0-cat3: the rank of the
* alternative's hours among the case's own, 0 = zero hours).
* Per group, as in diag_year_fit_FI.do: the weighted (dwt) means of
* observed, predicted and their difference, the standard error clustered
* by household (temp_idorighh, as in the estimation), z, and a
* Holm-adjusted p within the model, sex and statistic.
* The rows of this model and sex replace their earlier rows in
* ${dir_reg_data}/diag_11_ls_groupfit_FI.dta (11B reads it). A failure here
* is reported and skipped: the estimation script goes on, with its own
* estimation results restored.
* Usage: fi_ls_groupfit [if], model(L1) prob(<probability>) hours(<hours>)
*          sex(<0 or 1>) [age(<age>) edu(<stub>) nch(<children>)]
*   edu: the stub of the dummies <stub>L <stub>M <stub>H (temp_d_deh_ or,
*   for the woman of a couple, sp_temp_d_deh_).
program define fi_ls_groupfit
    version 14
    syntax [if], Model(string) Prob(varname) Hours(varname) Sex(integer) [Age(varname) Edu(string) Nch(varname)]
    marksample touse, novarlist
    foreach v in temp_choicehh temp_idorigperson2 dwt {
        capture confirm variable `v'
        if _rc != 0 {
            display as error "fi_ls_groupfit: `v' not in the data - `model' skipped."
            exit
        }
    }
    local fi_dims "all"
    if "`age'" != "" local fi_dims "`fi_dims' age"
    if "`edu'" != "" {
        local fi_eok 1
        foreach s in L M H {
            capture confirm variable `edu'`s'
            if _rc != 0 local fi_eok 0
        }
        if `fi_eok' local fi_dims "`fi_dims' edu"
        else display as text "fi_ls_groupfit: `edu'L / M / H not all in the data - `model' without the education groups."
    }
    if "`nch'" != "" local fi_dims "`fi_dims' nch"
    local fi_vce ""
    capture confirm variable temp_idorighh
    if _rc == 0 local fi_vce "vce(cluster temp_idorighh)"
    quietly count if `touse'
    if r(N) == 0 {
        display as text "fi_ls_groupfit: no rows for `model' - skipped."
        exit
    }

    * The caller goes on with its asclogit results (predict, e(sample), _b),
    * and -mean- below replaces e(): hold them here, unhold at the end.
    tempname fi_eh
    _estimates hold `fi_eh', copy nullok
    preserve
    capture noisily {
        quietly keep if `touse'
        * The alternative's hours category: its rank among the case's own
        * distinct hours (0 = zero hours).
        quietly bysort temp_idorigperson2 `hours': gen byte fi_first = (_n == 1)
        quietly by temp_idorigperson2: gen byte fi_k = sum(fi_first) - 1
        quietly gen byte fi_ch = (temp_choicehh == 1)
        quietly gen byte fi_wk = (`hours' > 0 & !missing(`hours'))
        quietly gen double fi_oemp = fi_ch * fi_wk
        quietly gen double fi_pemp = `prob' * fi_wk
        quietly gen double fi_ohrs = fi_ch * `hours'
        quietly gen double fi_phrs = `prob' * `hours'
        forvalues k = 0/3 {
            quietly gen double fi_ocat`k' = fi_ch * (fi_k == `k')
            quietly gen double fi_pcat`k' = `prob' * (fi_k == `k')
        }
        local fi_fv "dwt"
        if "`fi_vce'" != "" local fi_fv "`fi_fv' temp_idorighh"
        if "`age'" != "" {
            quietly gen double fi_age = `age'
            local fi_fv "`fi_fv' fi_age"
        }
        if strpos("`fi_dims'", "edu") {
            quietly gen byte fi_edu = cond(`edu'L == 1, 1, cond(`edu'M == 1, 2, cond(`edu'H == 1, 3, .)))
            local fi_fv "`fi_fv' fi_edu"
        }
        if "`nch'" != "" {
            quietly gen double fi_nch = `nch'
            local fi_fv "`fi_fv' fi_nch"
        }
        quietly collapse (sum) fi_oemp fi_pemp fi_ohrs fi_phrs fi_ocat0 fi_ocat1 fi_ocat2 fi_ocat3 fi_pcat0 fi_pcat1 fi_pcat2 fi_pcat3 (first) `fi_fv', by(temp_idorigperson2)
        quietly gen byte g_all = 0
        label define fi_lgf_all 0 "all", replace
        label values g_all fi_lgf_all
        if "`age'" != "" {
            quietly gen byte g_age = cond(fi_age < 25, 1, cond(fi_age < 30, 2, cond(fi_age < 40, 3, cond(fi_age < 50, 4, cond(fi_age < 60, 5, 6))))) if !missing(fi_age)
            label define fi_lgf_age 1 "under 25" 2 "25-29" 3 "30-39" 4 "40-49" 5 "50-59" 6 "60 and over", replace
            label values g_age fi_lgf_age
        }
        if strpos("`fi_dims'", "edu") {
            quietly gen byte g_edu = fi_edu
            label define fi_lgf_edu 1 "low (deh 0-2)" 2 "medium (deh 3-4)" 3 "high (deh 5)", replace
            label values g_edu fi_lgf_edu
        }
        if "`nch'" != "" {
            quietly gen byte g_nch = min(fi_nch, 3) if !missing(fi_nch)
            label define fi_lgf_nch 0 "no children" 1 "1 child" 2 "2 children" 3 "3 or more", replace
            label values g_nch fi_lgf_nch
        }
        tempname post
        tempfile res
        postfile `post' str3 model byte sx str3 dim byte grp str16 glab str4 stat long n double(obs pred diff se z se_pred) using "`res'", replace
        foreach d of local fi_dims {
            local stats "emp hrs"
            if "`d'" == "all" local stats "emp hrs cat0 cat1 cat2 cat3"
            quietly levelsof g_`d', local(gs)
            foreach g of local gs {
                local gl : label (g_`d') `g'
                foreach st of local stats {
                    capture drop fi_r
                    quietly gen double fi_r = fi_o`st' - fi_p`st'
                    quietly count if g_`d' == `g'
                    local nn = r(N)
                    if `nn' < 2 continue
                    capture quietly mean fi_o`st' fi_p`st' fi_r [pw = dwt] if g_`d' == `g', `fi_vce'
                    if _rc != 0 continue
                    matrix fi_B = e(b)
                    matrix fi_V = e(V)
                    local se = sqrt(fi_V[3,3])
                    local z = cond(`se' > 0, fi_B[1,3] / `se', .)
                    post `post' ("`model'") (`sex') ("`d'") (`g') ("`gl'") ("`st'") (`nn') ///
                        (fi_B[1,1]) (fi_B[1,2]) (fi_B[1,3]) (`se') (`z') (sqrt(fi_V[2,2]))
                }
            }
        }
        postclose `post'
        use "`res'", clear
        if _N == 0 display as text "fi_ls_groupfit: no group means for `model' - skipped."
    }
    local fi_rc = _rc
    if `fi_rc' == 0 & _N > 0 {
    capture noisily {
        * Holm within the model, sex and statistic (diag_year_fit_FI.do's
        * method): sort the unadjusted p-values, multiply the k-th smallest
        * by (m - k + 1), cap at 1, take the running maximum.
        quietly gen double p_raw = 2 * normal(-abs(z)) if !missing(z)
        quietly gen byte fi_has = !missing(p_raw)
        quietly bysort stat: gen int m_tests = sum(fi_has)
        quietly by stat: replace m_tests = m_tests[_N]
        drop fi_has
        quietly bysort stat (p_raw): gen int p_rank = _n if !missing(p_raw)
        quietly gen double p_holm = min(1, (m_tests - p_rank + 1) * p_raw) if !missing(p_raw)
        quietly bysort stat (p_raw): replace p_holm = max(p_holm, p_holm[_n-1]) if _n > 1 & !missing(p_raw)
        quietly gen byte flag = (p_holm < 0.05) if !missing(p_holm)
        quietly replace flag = 0 if missing(flag)
        quietly gen byte dimk = cond(dim == "all", 0, cond(dim == "age", 1, cond(dim == "edu", 2, 3)))
        quietly gen str11 run_date = "`c(current_date)'"
        label var diff "Observed - predicted (weighted mean)"
        label var p_holm "Holm-adjusted p within model, sex and statistic"
        label var flag "Significant after Holm correction (p_holm < 0.05)"
        sort stat dimk grp
        display as text _n "fi_ls_groupfit `model' (sex `sex'): working and weekly hours, observed and predicted (expected), weighted by dwt:"
        format obs pred diff %7.3f
        format p_holm %5.3f
        list dim glab n obs pred diff p_holm if inlist(stat, "emp", "hrs"), noobs sepby(stat dim) abbreviate(8)
        tempfile new
        quietly save `new'
        local fi_f "${dir_reg_data}/diag_11_ls_groupfit_FI.dta"
        capture confirm file "`fi_f'"
        if _rc == 0 {
            use "`fi_f'", clear
            quietly drop if model == "`model'" & sx == `sex'
            quietly append using `new'
        }
        else use `new', clear
        sort model sx stat dimk grp
        fi_save "`fi_f'", replace
    }
    local fi_rc = _rc
    }
    restore
    _estimates unhold `fi_eh'
    if `fi_rc' != 0 display as error "fi_ls_groupfit: `model' (sex `sex') stopped with error `fi_rc' - its rows in diag_11_ls_groupfit_FI.dta were not updated; the estimation goes on."
end
