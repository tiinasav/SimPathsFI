*! fi_heckman_cols - Excel columns and REGRESSOR labels for script 1's
*! reg_wages / reg_employment_selection export
* FI adaptation (2026-09-28, tiinasav): no PL counterpart. Script 1's four
* export blocks (W1, M1, W2, M2) write the last heckman twostep's e(b) and
* trimmed e(V) to a raw sheet (coefficient in column B, covariance matrix
* from column C, both without the zero entries of omitted regressors), read
* it back with import excel and cut it with Excel column letters that PL
* hardcodes for its own 15 wage + 18 selection covariates:
*     drop if C == 0 & D==0 / drop S-AK        (second stage)
*     drop if S== 0 / drop C-R / drop AL        (first stage)
* and then labels the rows from a hardcoded name list. FI has fewer region
* dummies (3 vs PL's 4), and any regressor Stata omits (no variation in a
* small or debug sample) shifts every later column and row. This program
* computes the same columns from e(b) itself and builds the label lists
* the same way, dropping omitted regressors, so each PL line changes by
* one letter pair instead of by a hand recount.
* Layout, from e(b)'s order (the order the raw sheet has): wage equation
* (covariates, _cons) = columns C .. ; selection equation ("select:")
* next; the inverse Mills ratio ("mills:lambda") last.
* Usage, right after heckman ..., twostep:
*     fi_heckman_cols, wagelabels(<one label per wage covariate>) ///
*                      sellabels(<one label per selection covariate>)
* The label lists exclude _cons (Constant, and InverseMillsRatio for the
* wage equation, are appended here). Returns r(wfirst) r(wsecond) r(wlast)
* r(sfirst) r(slast) r(lcol) (Excel letters) and r(wvarlist) r(svarlist).
program define fi_heckman_cols, rclass
    version 14
    syntax , WAGElabels(string) SELlabels(string)
    * Stata stores e(method) as "two-step" for heckman ..., twostep (the
    * option is spelled without the hyphen, the stored value with it).
    if "`e(cmd)'" != "heckman" | "`e(method)'" != "two-step" {
        display as error "fi_heckman_cols: needs heckman ..., twostep as the last estimation command (found: `e(cmd)' `e(method)')."
        exit 301
    }
    tempname b
    matrix `b' = e(b)
    local names : colfullnames `b'
    local nw 0
    local ns 0
    local nl 0
    local iw 0
    local is 0
    local k 0
    local wlist ""
    local slist ""
    foreach c of local names {
        local ++k
        local p = strpos("`c'", ":")
        local eq = substr("`c'", 1, `p' - 1)
        local v = substr("`c'", `p' + 1, .)
        * FI adaptation (2026-11-24, tiinasav): Stata 15+ names the Mills
        * equation "/mills" (a leading slash); script 1 runs its export
        * heckmans under PL's "version 13", which still gives "mills". Strip
        * the slash so the lambda column is found under either version and
        * is never counted as a wage covariate (the 08 wage sheets lost
        * their InverseMillsRatio row this way, CHANGES_TO_CODE.md 814).
        if substr("`eq'", 1, 1) == "/" local eq = substr("`eq'", 2, .)
        local nz = (`b'[1, `k'] != 0)
        if "`eq'" == "mills" {
            local nl = `nl' + `nz'
        }
        else if "`eq'" == "select" {
            if "`v'" != "_cons" local ++is
            if `nz' {
                local ++ns
                if "`v'" == "_cons" local slist "`slist' Constant"
                else local slist "`slist' `: word `is' of `sellabels''"
            }
        }
        else {
            if "`v'" != "_cons" local ++iw
            if `nz' {
                local ++nw
                if "`v'" == "_cons" local wlist "`wlist' Constant"
                else local wlist "`wlist' `: word `iw' of `wagelabels''"
            }
        }
    }
    * 2026-09-29: PL's export writes e(V) to the raw sheet, drops the
    * covariance rows and columns that sum to zero (a missing value counts
    * as zero), and writes the non-zero coefficients next to what is left.
    * The two only line up when every non-zero coefficient has a covariance
    * row that does not sum to zero. A full-data run broke this at W1 (29
    * coefficients, 28 covariance rows: a coefficient with no standard
    * error) and stopped two steps later on "variable AE not found"; with
    * matching columns the sheet would instead have paired coefficients
    * with the wrong covariances. Stop here, naming the coefficients.
    tempname V
    matrix `V' = e(V)
    local nv = colsof(`V')
    local novar ""
    local k 0
    foreach c of local names {
        local ++k
        if `b'[1, `k'] != 0 {
            local rs 0
            forvalues j = 1/`nv' {
                if !missing(`V'[`k', `j']) local rs = `rs' + `V'[`k', `j']
            }
            if `rs' == 0 local novar "`novar' `c'"
        }
    }
    if "`novar'" != "" {
        display as error "fi_heckman_cols: no standard error (covariance row missing or zero) for:`novar'."
        display as error "PL's export would drop that covariance row but keep the coefficient, so the reg_wages sheet would pair coefficients with the wrong covariances."
        display as error "Usually separation in the selection probit (a category with only one outcome): see the Heckman tables of labour_supply_summary_FI.html, or diag_11_ls_heckman_cells_FI.dta and diag_11_ls_heckman_coefs_FI.dta."
        exit 504
    }
    local nwl : word count `wagelabels'
    local nsl : word count `sellabels'
    if `iw' != `nwl' | `is' != `nsl' {
        display as error "fi_heckman_cols: e(b) has `iw' wage and `is' selection covariates, but `nwl' wage and `nsl' selection labels were given - the label lists must follow the heckman covariate lists one to one."
        exit 198
    }
    if `nl' != 1 | `nw' < 2 | `ns' < 1 {
        display as error "fi_heckman_cols: unexpected e(b) layout (non-zero wage `nw', selection `ns', mills `nl')."
        exit 498
    }
    local wlist "`wlist' InverseMillsRatio"
    * fi_excelcol is r-class itself: all letters first, all returns after
    * (2026-09-29: fi_excelcol.ado replaces SSC excelcol - see that file)
    fi_excelcol 3
    local c_wfirst "`r(column)'"
    fi_excelcol 4
    local c_wsecond "`r(column)'"
    fi_excelcol `=2 + `nw''
    local c_wlast "`r(column)'"
    fi_excelcol `=3 + `nw''
    local c_sfirst "`r(column)'"
    fi_excelcol `=2 + `nw' + `ns''
    local c_slast "`r(column)'"
    fi_excelcol `=3 + `nw' + `ns''
    local c_lcol "`r(column)'"
    return local wfirst "`c_wfirst'"
    return local wsecond "`c_wsecond'"
    return local wlast "`c_wlast'"
    return local sfirst "`c_sfirst'"
    return local slast "`c_slast'"
    return local lcol "`c_lcol'"
    return local wvarlist = strtrim("`wlist'")
    return local svarlist = strtrim("`slist'")
end
