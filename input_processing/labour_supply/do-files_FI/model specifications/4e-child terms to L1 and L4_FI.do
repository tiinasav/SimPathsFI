**************************************************************************
*           Labour supply: the woman's child terms of L3 copied onto the
*           sheets of L1 (Single_female) and L4 (SingleDep_Females)
* AUTHORS:     Tiina Sävilammi
* LAST UPDATE: December 2026
************************************************************************
// FI adaptation (2026-12-08, tiinasav): no PL counterpart (user decision
// 2026-12-08: "v1" of diagnostics/ls_child_terms_L1L4_FI.do). Run by FI
// master-elast.do after 4a-4d; switched by 00A's ls_child_copy.
//
// Why: the woman's child terms (leisure x 1[youngest child aged 0 / 1 / 2])
// are estimated in L3 only (script 4c, 00A's ls_child_terms). The samples
// of L1 (women without a partner, 4a) and L4 (couples whose woman only is
// flexible, 4b) have 1-7 mothers per child age, too few to estimate them,
// and without them L1 and L4 predicted 87 % and 47 % of the mothers of a
// youngest child aged 0 to work (observed 0 % and 3 %; the diagnostic's
// run of 2026-12-08). Estimating L1 and L4 again with L3's terms fixed
// ("v2") changed their other coefficients little, so the terms are copied
// as they are.
//
// With ls_child_copy 1:
// 1. reads the woman's three child terms of L3 (sp_lei_ych0-2: the
//    coefficient and its own variance), which 4c saved to
//    ls_l3_child_terms.dta, and checks them against this run's Couples
//    sheet;
// 2. appends them to the sheets Single_female (4a) and SingleDep_Females
//    (4b) of reg_labourSupplyUtility.xlsx as the rows
//    FemaleLeisure_YoungestChild0-2: L3's coefficient and variance, and
//    covariance 0 with the other rows. The other rows stay as 4a and 4b
//    wrote them. Java (BenefitUnit.java) computes these regressors for
//    every benefit unit with a woman, so Java needs no change. Run again on
//    the same workbook, the rows are overwritten, not added twice;
// 3. estimates the models of the L1 women (4a) and of L4 (4b) again,
//    exactly as 4a and 4b do, on their estimation samples
//    (ls_estsample_4a.dta, ls_estsample_4b.dta), stops if the
//    coefficients differ from the sheets, adds the copied terms to the
//    women's utility and redoes 4a's and 4b's fit records of the L1 and L4
//    women with them (fi_ls_childfit, fi_ls_groupfit:
//    diag_11_ls_childfit_FI.dta and diag_11_ls_groupfit_FI.dta, shown by
//    11B). The men of 4b's model (L5) have no child terms and keep 4b's
//    records.
// Not redone: the rows 4a and 4b wrote to summary_table.xlsx (elasticity,
// marginal utilities, log likelihood, mean hours) and their graphs, which
// stay those of the models without the copied terms (11B says so).
//
// With ls_child_copy 0: only checks that the two sheets have no copied rows
// left from an earlier run on the same workbook (4a and 4b write their
// sheets with modify, so they cannot remove them), and stops if they do.

// FI adaptation (2026-12-08, tiinasav): version 16, not 14. Under version
// 14 putexcel takes Stata 14's syntax, where a text cell must be written
// in parentheses (cell = ("text")); this script's putexcel lines use the
// syntax of Stata 15 and later. A real run stopped at the first text cell
// with "expression FemaleLeisure_YoungestChild0 must be enclosed in ()",
// r(198), before anything was written to the workbook.
version 16

local missing_globals ""
foreach g in local_data results log impmethod ls_child_terms ls_child_copy ls_lhw_selfrep dir_reg_data {
    if "${`g'}" == "" local missing_globals "`missing_globals' `g'"
}
if "`missing_globals'" != "" {
    display as error "4e: required global(s) not set:`missing_globals' - run 00A_master_conditions_FI.do and FI master-elast.do first."
    exit 198
}
if !inlist("${ls_child_copy}", "0", "1") {
    display as error "4e: ls_child_copy (00A) must be 0 or 1, not ${ls_child_copy}."
    exit 198
}

cd "$local_data"
local fi_wb "$results/reg_labourSupplyUtility.xlsx"
capture confirm file "`fi_wb'"
if _rc != 0 {
    display as error "4e: `fi_wb' not found - run 4a-4c first."
    exit 601
}

* fi_4e_sheet <workbook> <sheet>: reads a sheet of 4a or 4b (all cells as
* text), checks its layout and returns r(n), the number of regressor rows
* without the copied child rows, and r(nch), the number of copied child
* rows (0, or 3 from an earlier run of this script, then the last three
* rows in order). The data in memory is the sheet afterwards.
capture program drop fi_4e_sheet
program define fi_4e_sheet, rclass
    args wb sheet
    quietly import excel using `"`wb'"', sheet("`sheet'") allstring clear
    capture confirm variable A B
    if _rc != 0 {
        display as error "4e: sheet `sheet' has no columns A and B."
        exit 459
    }
    quietly replace A = strtrim(A)
    if A[1] != "REGRESSOR" | B[1] != "COEFFICIENT" {
        display as error "4e: sheet `sheet' does not have REGRESSOR / COEFFICIENT in A1 / B1."
        exit 459
    }
    quietly count if strpos(A, "FemaleLeisure_YoungestChild") == 1
    local nch = r(N)
    local n = _N - 1 - `nch'
    if `nch' != 0 & `nch' != 3 {
        display as error "4e: sheet `sheet' has `nch' FemaleLeisure_YoungestChild rows (0 or 3 expected)."
        exit 459
    }
    if `nch' == 3 {
        forvalues k = 0/2 {
            local i = `n' + 2 + `k'
            fi_excelcol `=`n' + 3 + `k''
            local c "`r(column)'"
            capture confirm variable `c'
            local ok = (_rc == 0)
            if `ok' local ok = (A[`i'] == "FemaleLeisure_YoungestChild`k'" & strtrim(`c'[1]) == "FemaleLeisure_YoungestChild`k'")
            if !`ok' {
                display as error "4e: sheet `sheet': the FemaleLeisure_YoungestChild rows and covariance columns are not the last three, in the order 0, 1, 2."
                exit 459
            }
        }
    }
    * the covariance header (row 1 from column C) = the regressor names
    forvalues i = 1/`n' {
        local reg = A[`i' + 1]
        if "`reg'" == "" {
            display as error "4e: sheet `sheet': empty regressor name in row `=`i' + 1'."
            exit 459
        }
        fi_excelcol `=`i' + 2'
        local c "`r(column)'"
        capture confirm variable `c'
        local ok = (_rc == 0)
        if `ok' local ok = (strtrim(`c'[1]) == "`reg'")
        if !`ok' {
            display as error "4e: sheet `sheet': the covariance header in column `c' is not `reg'."
            exit 459
        }
    }
    return scalar n = `n'
    return scalar nch = `nch'
end

*-------------------------------------------------------------------------------
* ls_child_copy 0: check only
*-------------------------------------------------------------------------------
if "${ls_child_copy}" == "0" {
    foreach s in Single_female SingleDep_Females {
        fi_4e_sheet "`fi_wb'" "`s'"
        if r(nch) > 0 {
            display as error "4e: ls_child_copy is 0, but sheet `s' of `fi_wb' has the copied FemaleLeisure_YoungestChild rows of an earlier run. 4a and 4b cannot remove them: run FI master-elast.do from the start (its Info sheet creates the workbook again)."
            exit 459
        }
    }
    display as text "4e: ls_child_copy is 0 - no child terms copied onto Single_female and SingleDep_Females (the sheets have none)."
    exit
}
if !inlist("${ls_child_terms}", "1", "2") {
    display as error "4e: ls_child_copy 1 needs the woman's child terms in L3 (00A's ls_child_terms 1 or 2, now ${ls_child_terms})."
    exit 198
}

global file_log="${log}/child_terms_L1L4"
capture log close
fi_log_using "$file_log", replace
display as text "4e: the woman's child terms of L3 copied onto Single_female (L1) and SingleDep_Females (L4) - workbook `fi_wb', impmethod ${impmethod}, ls_child_terms ${ls_child_terms}"

*-------------------------------------------------------------------------------
* 1. L3's terms (4c) and their check against the Couples sheet
*-------------------------------------------------------------------------------
capture confirm file "ls_l3_child_terms.dta"
if _rc != 0 {
    display as error "4e: ls_l3_child_terms.dta not found in $local_data - 4c of 2026-12-08 or later saves it (with ls_child_terms 1 or 2)."
    log close
    exit 601
}
use "ls_l3_child_terms.dta", clear
local fi_ok = (_N == 3)
if `fi_ok' {
    forvalues k = 0/2 {
        local i = `k' + 1
        if age[`i'] != `k' | missing(coef[`i']) | missing(var[`i']) | var[`i'] <= 0 local fi_ok 0
    }
}
if !`fi_ok' {
    display as error "4e: ls_l3_child_terms.dta must have three rows, age 0 / 1 / 2, each with a coefficient and a variance above 0 (an omitted term has variance 0):"
    list
    log close
    exit 459
}
tempname fi_b fi_v
mkmat coef, matrix(`fi_b')
mkmat var, matrix(`fi_v')

* this run's Couples sheet: a different value means that the file is from an
* earlier run of 4c
import excel using "`fi_wb'", sheet("Couples") firstrow clear
forvalues k = 0/2 {
    local i = `k' + 1
    local fi_nm "FemaleLeisure_YoungestChild`k'"
    quietly count if REGRESSOR == "`fi_nm'"
    if r(N) != 1 {
        display as error "4e: `fi_nm' is not on the Couples sheet - 4c was run with ls_child_terms 0?"
        log close
        exit 459
    }
    quietly summarize COEFFICIENT if REGRESSOR == "`fi_nm'", meanonly
    local fi_db = abs(r(mean) - `fi_b'[`i', 1]) / max(abs(`fi_b'[`i', 1]), 1e-12)
    capture confirm numeric variable `fi_nm'
    if _rc != 0 {
        display as error "4e: the Couples sheet has no covariance column `fi_nm'."
        log close
        exit 459
    }
    quietly summarize `fi_nm' if REGRESSOR == "`fi_nm'", meanonly
    local fi_dv = abs(r(mean) - `fi_v'[`i', 1]) / `fi_v'[`i', 1]
    if `fi_db' > 1e-6 | `fi_dv' > 1e-6 {
        display as error "4e: `fi_nm' in ls_l3_child_terms.dta differs from this run's Couples sheet (relative difference: coefficient " %9.2e `fi_db' ", variance " %9.2e `fi_dv' ") - the file is from an earlier run of 4c."
        log close
        exit 459
    }
}
display as text _n "L3's child terms of the woman (Couples sheet), copied:"
forvalues k = 0/2 {
    local i = `k' + 1
    display as text "  FemaleLeisure_YoungestChild`k': coefficient " %10.6f `fi_b'[`i', 1] ", se " %9.6f sqrt(`fi_v'[`i', 1])
}

*-------------------------------------------------------------------------------
* 2. The rows onto Single_female and SingleDep_Females
*-------------------------------------------------------------------------------
* sheet | regressor rows 4a / 4b write
foreach fi_pair in "Single_female|12" "SingleDep_Females|18" {
    gettoken s fi_nexp : fi_pair, parse("|")
    local fi_nexp = substr("`fi_nexp'", 2, .)
    fi_4e_sheet "`fi_wb'" "`s'"
    local fi_n = r(n)
    local fi_had = r(nch)
    if `fi_n' != `fi_nexp' {
        display as error "4e: sheet `s' has `fi_n' regressor rows, `fi_nexp' expected (4a / 4b) - the layout has changed."
        log close
        exit 459
    }
    tempname fi_z fi_bot
    matrix `fi_z' = J(`fi_n', 3, 0)
    matrix `fi_bot' = J(3, `fi_n', 0), diag(`fi_v')
    quietly putexcel set "`fi_wb'", sheet("`s'") modify
    forvalues k = 0/2 {
        local fi_r = `fi_n' + 2 + `k'
        quietly putexcel A`fi_r' = "FemaleLeisure_YoungestChild`k'"
        fi_excelcol `=`fi_n' + 3 + `k''
        quietly putexcel `r(column)'1 = "FemaleLeisure_YoungestChild`k'"
    }
    local fi_r = `fi_n' + 2
    quietly putexcel B`fi_r' = matrix(`fi_b')
    fi_excelcol `=`fi_n' + 3'
    quietly putexcel `r(column)'2 = matrix(`fi_z')
    quietly putexcel C`fi_r' = matrix(`fi_bot')

    * read back: the layout (as text), then the numbers: the copied values
    * and the covariance block, symmetric and positive definite
    fi_4e_sheet "`fi_wb'" "`s'"
    if r(n) != `fi_n' | r(nch) != 3 {
        display as error "4e: sheet `s' read back: " r(n) " regressor rows and " r(nch) " child rows, `fi_n' and 3 expected."
        log close
        exit 459
    }
    local fi_m = `fi_n' + 3
    quietly import excel using "`fi_wb'", sheet("`s'") firstrow clear
    unab fi_cols : _all
    gettoken fi_c1 fi_cols : fi_cols
    gettoken fi_c2 fi_cols : fi_cols
    local fi_nc : word count `fi_cols'
    capture confirm numeric variable COEFFICIENT `fi_cols'
    if _rc != 0 | "`fi_c2'" != "COEFFICIENT" | `fi_nc' != `fi_m' | _N != `fi_m' {
        display as error "4e: sheet `s' read back: `fi_m' numeric covariance columns and rows expected after REGRESSOR and COEFFICIENT."
        log close
        exit 459
    }
    tempname fi_V fi_Vt fi_ev fi_ec
    mkmat `fi_cols', matrix(`fi_V')
    local fi_bad 0
    forvalues k = 0/2 {
        local i = `fi_n' + 1 + `k'
        if reldif(COEFFICIENT[`i'], `fi_b'[`k' + 1, 1]) > 1e-6 | reldif(`fi_V'[`i', `i'], `fi_v'[`k' + 1, 1]) > 1e-6 local fi_bad 1
    }
    // FI adaptation (2026-12-08, tiinasav): the transpose goes into its own
    // matrix first. Inside an expression mreldif() takes matrix names only,
    // so mreldif(V, V') with the transpose operator stopped a real run with
    // "__000004' not found" (after the rows had been written). Empty cells
    // are checked with matmissing(): reldif() of two missing values is 0,
    // so a symmetric pair of empty cells would pass the symmetry check.
    matrix `fi_Vt' = `fi_V''
    if `fi_bad' | matmissing(`fi_V') | mreldif(`fi_V', `fi_Vt') > 1e-6 {
        display as error "4e: sheet `s' read back: the copied coefficients or variances differ from L3's, or the covariance block is not symmetric (or has empty cells)."
        log close
        exit 459
    }
    matrix symeigen `fi_ec' `fi_ev' = `fi_V'
    local fi_emin = `fi_ev'[1, `fi_m']
    if `fi_emin' <= 0 display as error "WARNING 4e: the covariance block of sheet `s' is not positive definite (smallest eigenvalue " %9.2e `fi_emin' ") - already so in the block 4a / 4b wrote; Java's bootstrap of the coefficients needs it positive definite."
    local fi_how = cond(`fi_had' == 3, "overwritten", "added")
    fi_excelcol `=`fi_n' + 3'
    display as text "4e: sheet `s': rows FemaleLeisure_YoungestChild0-2 `fi_how' (rows " `fi_n' + 2 "-" `fi_n' + 4 ", covariance columns from `r(column)'); covariance block symmetric, smallest eigenvalue " %9.2e `fi_emin'
    * the sheet's coefficients, for the check of step 3
    tempname fi_ws_`s'
    mkmat COEFFICIENT, matrix(`fi_ws_`s'')
}

*-------------------------------------------------------------------------------
* 3. The fit of the L1 and L4 women with the copied terms
*-------------------------------------------------------------------------------
foreach m in L1 L4 {
    if "`m'" == "L1" {
        local fi_file "singles_indep_wage${impmethod}"
        local fi_ids "ls_estsample_4a"
        local fi_x "hhcon_100 hhcon2_10000 leisure leisure2 lei_hhcon_100 hrs_40plus"
        local fi_if "dgn == 0"
        local fi_sheet "Single_female"
        local fi_nb 12
        local fi_scr "4a"
    }
    else {
        local fi_file "singles_dep_wage${impmethod}"
        local fi_ids "ls_estsample_4b"
        local fi_x "hhcon_100 hhcon2_10000 leisure leisure2 lei_hhcon_100 hrs_40plus_dgn hrs_40plus_fem"
        local fi_if "1"
        local fi_sheet "SingleDep_Females"
        local fi_nb 19
        local fi_scr "4b"
    }
    display as text _n "{hline 78}" _n "`m': the model of `fi_scr' again, then with the copied child terms" _n "{hline 78}"
    foreach f in "`fi_file'.dta" "`fi_ids'.dta" {
        capture confirm file "`f'"
        if _rc != 0 {
            display as error "4e: `f' not found in $local_data - run 4a and 4b first."
            log close
            exit 601
        }
    }
    use "`fi_file'.dta", clear
    quietly drop if sim_flag == 1
    quietly merge m:1 temp_idorigperson2 using "`fi_ids'.dta", keep(match) nogenerate
    quietly keep if `fi_if'
    capture confirm variable temp_ych_int
    if _rc != 0 {
        display as error "4e: temp_ych_int not in `fi_file' - script 1 of 2026-12-01 or later makes it."
        log close
        exit 111
    }
    * 4b's women's own 40+ hours term
    if "`m'" == "L4" {
        capture drop hrs_40plus_fem
        gen byte hrs_40plus_fem = hrs_40plus * (1 - dgn)
    }

    * the model as 4a (dgn 0) / 4b estimate it
    asclogit temp_choicehh `fi_x' [pweight = dwt], case(temp_idorigperson2) alt(temp_seq) casevars(liwwh liwwh2) basealternative(0) nocons vce(cluster temp_idorighh)
    if colsof(e(b)) != `fi_nb' {
        display as error "4e: asclogit returned " colsof(e(b)) " coefficients, `fi_nb' expected (as 4a / 4b)."
        log close
        exit 498
    }
    tempname fi_eb fi_eV
    matrix `fi_eb' = e(b)
    matrix `fi_eV' = e(V)
    * the sheet's rows in e(b): 4b's women's sheet leaves out the men's 40+
    * term hrs_40plus_dgn
    local fi_skip 0
    if "`m'" == "L4" {
        local fi_cn : colnames e(b)
        local fi_skip : list posof "hrs_40plus_dgn" in fi_cn
    }
    gen byte fi_es = e(sample)
    local fi_dmax 0
    local fi_i 0
    forvalues j = 1/`fi_nb' {
        if `j' == `fi_skip' continue
        local ++fi_i
        local fi_d = abs(`fi_ws_`fi_sheet''[`fi_i', 1] - `fi_eb'[1, `j']) / sqrt(`fi_eV'[`j', `j'])
        if `fi_d' > `fi_dmax' local fi_dmax = `fi_d'
    }
    if `fi_dmax' > 0.01 {
        display as error "4e `m': the model estimated again differs from sheet `fi_sheet' by up to " %6.3f `fi_dmax' " standard errors - the data in $local_data are not those 4a / 4b estimated on, so the fit records would describe another model."
        log close
        exit 459
    }
    display as text "4e `m': the model = sheet `fi_sheet' (every coefficient within 0.01 standard errors)."

    * utility without (xb0) and with (xb1) the copied terms; the women only
    quietly predict double fi_xb0 if fi_es, xb
    quietly predict double fi_pr0 if fi_es
    quietly gen double fi_xb1 = fi_xb0 if fi_es
    forvalues k = 0/2 {
        quietly replace fi_xb1 = fi_xb1 + `fi_b'[`k' + 1, 1] * leisure * (temp_ych_int == `k') * (dgn == 0) if fi_es
    }
    * choice probabilities by case (softmax); v0 must reproduce asclogit's
    foreach v in 0 1 {
        tempvar mx ex sx
        quietly bysort temp_idorigperson2: egen double `mx' = max(fi_xb`v') if fi_es
        quietly gen double `ex' = exp(fi_xb`v' - `mx') if fi_es
        quietly bysort temp_idorigperson2: egen double `sx' = total(`ex') if fi_es
        quietly gen double fi_p`v' = `ex' / `sx' if fi_es
        drop `mx' `ex' `sx'
        quietly gen double fi_lp`v' = dwt * log(fi_p`v') if fi_es & temp_choicehh == 1 & dgn == 0
        quietly summarize fi_lp`v', meanonly
        local fi_ll`v' = r(sum)
    }
    tempvar fi_dp
    quietly gen double `fi_dp' = abs(fi_p0 - fi_pr0) if fi_es
    quietly summarize `fi_dp', meanonly
    if r(max) > 1e-6 {
        display as error "4e `m': the probabilities from xb differ from asclogit's by up to " r(max) " - the softmax by temp_idorigperson2 does not reproduce the model."
        log close
        exit 459
    }
    display as text "4e `m' women: pseudo log-likelihood without the child terms " %12.2f `fi_ll0' ", with them " %12.2f `fi_ll1'

    * share working by the youngest child's age, without and with the terms
    preserve
    quietly keep if fi_es & dgn == 0
    quietly gen byte fi_wk = (lhw > 0 & !missing(lhw))
    quietly gen double fi_ow = (temp_choicehh == 1) * fi_wk
    quietly gen double fi_pw0 = fi_p0 * fi_wk
    quietly gen double fi_pw1 = fi_p1 * fi_wk
    quietly collapse (sum) obs = fi_ow pred0 = fi_pw0 pred1 = fi_pw1 (first) ych = temp_ych_int wt = dwt, by(temp_idorigperson2)
    quietly gen byte grp = 5
    quietly replace grp = ych if inrange(ych, 0, 2)
    quietly replace grp = 3 if inrange(ych, 3, 6)
    quietly replace grp = 4 if inrange(ych, 7, 17)
    quietly gen byte one = 1
    quietly collapse (mean) obs pred0 pred1 (rawsum) n = one [aw = wt], by(grp)
    label define fi_4e_grp 0 "0" 1 "1" 2 "2" 3 "3-6" 4 "7-17" 5 "none", replace
    label values grp fi_4e_grp
    foreach v in obs pred0 pred1 {
        quietly replace `v' = 100 * `v'
    }
    format obs pred0 pred1 %5.1f
    label variable pred0 "predicted, without the child terms (`fi_scr')"
    label variable pred1 "predicted, with L3's terms copied"
    display as text _n "4e `m' women: share working (%), observed and predicted, by the youngest child's age (weighted by dwt; n = cases):"
    list grp n obs pred0 pred1, noobs abbreviate(8)
    restore

    * 4a's / 4b's fit records of the women, now with the copied terms
    fi_ls_childfit if fi_es & dgn == 0, model(`m') prob(fi_p1) hours(lhw) sex(0)
    fi_ls_groupfit if fi_es & dgn == 0, model(`m') prob(fi_p1) hours(lhw) sex(0) age(dag) edu(temp_d_deh_) nch(temp_n_ch)
}

display as text _n "4e: done - FemaleLeisure_YoungestChild0-2 on Single_female and SingleDep_Females; the fit records of the L1 and L4 women redone with them."
log close
