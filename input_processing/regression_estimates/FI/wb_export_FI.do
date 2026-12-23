/*******************************************************************************
* PROJECT:          SimPathsFI
* DO-FILE NAME:     wb_export_FI.do
* DESCRIPTION:      Defines the program wb_export, which writes the last
*                    estimation's coefficients and covariance matrix to one
*                    sheet of a reg_*.xlsx file in the layout Parameters.java
*                    reads (REGRESSOR, COEFFICIENT, then one covariance column
*                    per regressor with the same names as the rows), and
*                    wb_export_fv for models with factor variables, lags and
*                    several gologit2 equations (end of this file).
* COUNTRY:          Finland
* AUTHORS:          Tiina Sävilammi
* LAST UPDATE:      November 2026 TS
********************************************************************************
* NOTES:
*       FI adaptation (2026-10-20, tiinasav): new, for the wellbeing models
*       (12, 13). Same output layout as the Mata label blocks of 01-09 (e.g.
*       05_reg_health_FI.do, H2), but the regressors of 12 and 13 are plain
*       variables already named with their Java names, so no label cleanup
*       is needed beyond _cons -> Constant.
*
*       USAGE (right after the estimation command):
*           wb_export, file("$dir_reg_out/reg_financial_distress") sheet("FI")
*           wb_export, file(...) sheet("DLS2_Males") names(EmployedToUnemployed ...)
*       names() keeps only the listed regressors, in that order (UK's DLS2
*       sheets hold only the exposure coefficients). Regressors with a zero
*       coefficient or zero variance (omitted by Stata) are left out.
*
*       Returns r(n_coef), r(labels), r(max_eig) and r(min_ratio): the
*       largest eigenvalue of the exported covariance matrix and the ratio of
*       the smallest to the largest, the same stability check as 01-09.
*******************************************************************************/

capture program drop wb_export
program define wb_export, rclass
    syntax , FILE(string) SHEET(string) [NAMES(string)]

    tempname b V
    matrix `b' = e(b)
    matrix `V' = e(V)
    local cn : colnames `b'
    local k = colsof(`b')

    local sel ""
    local lbls ""
    if `"`names'"' == "" {
        forvalues i = 1/`k' {
            local nm : word `i' of `cn'
            if `b'[1, `i'] != 0 & `V'[`i', `i'] > 0 & !missing(`V'[`i', `i']) {
                local sel "`sel' `i'"
                if "`nm'" == "_cons" local nm "Constant"
                local lbls "`lbls' `nm'"
            }
        }
    }
    else {
        foreach want of local names {
            forvalues i = 1/`k' {
                local nm : word `i' of `cn'
                if "`nm'" == "`want'" & `b'[1, `i'] != 0 & `V'[`i', `i'] > 0 & !missing(`V'[`i', `i']) {
                    local sel "`sel' `i'"
                    local lbls "`lbls' `nm'"
                }
            }
        }
    }
    local nsel : word count `sel'
    if `nsel' == 0 {
        display as error "wb_export: no non-zero coefficients to export to sheet `sheet'."
        exit 498
    }

    mata: wb_sel = strtoreal(tokens(st_local("sel")))
    mata: st_matrix("wb_bt", st_matrix("e(b)")[1, wb_sel]')
    mata: st_matrix("wb_Vt", st_matrix("e(V)")[wb_sel, wb_sel])
    mata: wb_ev = symeigenvalues(st_matrix("wb_Vt"))
    mata: st_numscalar("wb_maxeig", max(wb_ev))
    mata: st_numscalar("wb_minratio", min(wb_ev) / max(wb_ev))

    putexcel set "`file'", sheet("`sheet'") modify
    putexcel A1 = "REGRESSOR"
    putexcel B1 = "COEFFICIENT"
    putexcel B2 = matrix(wb_bt)
    putexcel C2 = matrix(wb_Vt)
    local r = 1
    foreach nm of local lbls {
        local ++r
        putexcel A`r' = "`nm'"
        * Covariance header: regressor j sits in column j + 2 (C, D, ...)
        local n = `r' + 1
        local col ""
        while `n' > 0 {
            local rem = mod(`n' - 1, 26)
            local col = char(65 + `rem') + "`col'"
            local n = floor((`n' - 1) / 26)
        }
        putexcel `col'1 = "`nm'"
    }

    return scalar n_coef = `nsel'
    return scalar max_eig = wb_maxeig
    return scalar min_ratio = wb_minratio
    return local labels = trim("`lbls'")
    matrix drop wb_bt wb_Vt
    scalar drop wb_maxeig wb_minratio
    mata: mata drop wb_sel wb_ev
end


/*******************************************************************************
* wb_export_fv: as wb_export, for models with factor variables, lag
* operators and (option multi) several equations of a generalised ordered
* logit.
*       FI adaptation (2026-11-04, tiinasav): new, for H1b and H2b of
*       14_reg_health_h1_exposures_FI.do, which use the factor-variable and
*       lag notation of 05_reg_health_FI.do. Writes every non-zero
*       coefficient (base levels and omitted terms left out) under its Java
*       name, with the same clean-up as 05's Mata label blocks:
*        - _cons -> Constant; c.X -> X; 1.X -> X
*        - lag of a variable or indicator (L.X, 1L.X) -> X_L1
*        - levels 2-4 of drgn1 -> the region names of 00A
*          (drgn1_lvl2_name ...)
*       With multi (gologit2): a regressor whose coefficient is the same in
*       every equation (pl()) is written once as <name>_ (trailing
*       underscore); any other as <name>_<equation>, the equation names
*       being the outcome categories (Poor, Fair, Good, VeryGood) - the two
*       rules RegressionUtils.populateMultinomialCoefficientMap reads (see
*       CLAUDE.md, "Regressor Naming Conventions for JAS-mine"). Rows: the
*       first equation in e(b) order, then the free coefficients of the
*       other equations.
*       USAGE (right after the estimation command):
*           wb_export_fv, file("$dir_reg_out/reg_health_extended") sheet("H1b") multi
*******************************************************************************/

capture program drop wb_export_fv
program define wb_export_fv, rclass
    syntax , FILE(string) SHEET(string) [MULTI]

    local reg2 "${drgn1_lvl2}"
    local reg3 "${drgn1_lvl3}"
    local reg4 "${drgn1_lvl4}"
    local nam2 "${drgn1_lvl2_name}"
    local nam3 "${drgn1_lvl3_name}"
    local nam4 "${drgn1_lvl4_name}"
    if "`reg2'" == "" | "`nam2'" == "" {
        display as error "wb_export_fv: region globals (drgn1_lvl2 ... drgn1_lvl4_name) not set - run 00A_master_conditions_FI.do first."
        exit 198
    }
    local is_multi = ("`multi'" != "")

    mata: wb_fv_select(`is_multi')
    local nsel : word count `sel'
    if `nsel' == 0 {
        display as error "wb_export_fv: no non-zero coefficients to export to sheet `sheet'."
        exit 498
    }

    mata: wb_sel = strtoreal(tokens(st_local("sel")))
    mata: st_matrix("wb_bt", st_matrix("e(b)")[1, wb_sel]')
    mata: st_matrix("wb_Vt", st_matrix("e(V)")[wb_sel, wb_sel])
    mata: wb_ev = symeigenvalues(st_matrix("wb_Vt"))
    mata: st_numscalar("wb_maxeig", max(wb_ev))
    mata: st_numscalar("wb_minratio", min(wb_ev) / max(wb_ev))

    putexcel set "`file'", sheet("`sheet'") modify
    putexcel A1 = "REGRESSOR"
    putexcel B1 = "COEFFICIENT"
    putexcel B2 = matrix(wb_bt)
    putexcel C2 = matrix(wb_Vt)
    local r = 1
    foreach nm of local lbls {
        local ++r
        putexcel A`r' = "`nm'"
        * Covariance header: regressor j sits in column j + 2 (C, D, ...)
        local n = `r' + 1
        local col ""
        while `n' > 0 {
            local rem = mod(`n' - 1, 26)
            local col = char(65 + `rem') + "`col'"
            local n = floor((`n' - 1) / 26)
        }
        putexcel `col'1 = "`nm'"
    }

    return scalar n_coef = `nsel'
    return scalar max_eig = wb_maxeig
    return scalar min_ratio = wb_minratio
    return local labels = trim("`lbls'")
    matrix drop wb_bt wb_Vt
    scalar drop wb_maxeig wb_minratio
    mata: mata drop wb_sel wb_ev
end

capture mata: mata drop wb_fv_select()
capture mata: mata drop wb_fv_clean()
mata:
string scalar wb_fv_clean(string scalar s)
{
    string scalar out
    out = s
    if (out == "_cons") return("Constant")
    if (out == st_local("reg2") + ".drgn1") return(st_local("nam2"))
    if (out == st_local("reg3") + ".drgn1") return(st_local("nam3"))
    if (out == st_local("reg4") + ".drgn1") return(st_local("nam4"))
    out = regexr(out, "^c\.", "")
    if (regexm(out, "^[0-9]*L[0-9]*\.(.+)$")) return(regexs(1) + "_L1")
    if (regexm(out, "^1\.(.+)$")) return(regexs(1))
    return(out)
}

void wb_fv_select(real scalar multi)
{
    string matrix stripe
    string colvector eq, nm, cl, eqs
    real rowvector b
    real matrix V
    real colvector keep, shared
    real scalar k, i, j, e, ok, found, tol
    string scalar sel, lbls

    stripe = st_matrixcolstripe("e(b)")
    b = st_matrix("e(b)")
    V = st_matrix("e(V)")
    k = cols(b)
    eq = stripe[., 1]
    nm = stripe[., 2]
    cl = J(k, 1, "")
    keep = J(k, 1, 0)
    for (i = 1; i <= k; i++) {
        if (b[i] != 0 & V[i, i] > 0 & V[i, i] < .) keep[i] = 1
        cl[i] = wb_fv_clean(nm[i])
    }
    sel = ""
    lbls = ""
    if (!multi) {
        for (i = 1; i <= k; i++) {
            if (keep[i]) {
                sel = sel + " " + strofreal(i)
                lbls = lbls + " " + cl[i]
            }
        }
    }
    else {
        // equations in their e(b) order
        eqs = J(0, 1, "")
        for (i = 1; i <= k; i++) {
            found = 0
            for (e = 1; e <= rows(eqs); e++) if (eqs[e] == eq[i]) found = 1
            if (!found) eqs = eqs \ eq[i]
        }
        shared = J(k, 1, 0)
        tol = 1e-7
        for (i = 1; i <= k; i++) {
            if (!keep[i] | eq[i] != eqs[1] | cl[i] == "Constant") continue
            ok = 1
            for (e = 2; e <= rows(eqs); e++) {
                found = 0
                for (j = 1; j <= k; j++) {
                    if (eq[j] == eqs[e] & cl[j] == cl[i] & keep[j]) {
                        if (abs(b[j] - b[i]) <= tol * max((1, abs(b[i])))) found = 1
                    }
                }
                if (!found) ok = 0
            }
            shared[i] = ok
        }
        for (i = 1; i <= k; i++) {
            if (!keep[i] | eq[i] != eqs[1]) continue
            sel = sel + " " + strofreal(i)
            if (shared[i]) lbls = lbls + " " + cl[i] + "_"
            else lbls = lbls + " " + cl[i] + "_" + eq[i]
        }
        for (e = 2; e <= rows(eqs); e++) {
            for (i = 1; i <= k; i++) {
                if (!keep[i] | eq[i] != eqs[e]) continue
                found = 0
                for (j = 1; j <= k; j++) {
                    if (eq[j] == eqs[1] & cl[j] == cl[i] & shared[j]) found = 1
                }
                if (found) continue
                sel = sel + " " + strofreal(i)
                lbls = lbls + " " + cl[i] + "_" + eq[i]
            }
        }
    }
    st_local("sel", strtrim(sel))
    st_local("lbls", strtrim(lbls))
}
end
