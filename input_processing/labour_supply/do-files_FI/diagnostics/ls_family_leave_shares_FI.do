**************************************************************************
*           Labour supply: family leave and work of the parents of
*           children under 3, by the youngest child's age
* AUTHORS:     Tiina Sävilammi
* LAST UPDATE: December 2026
************************************************************************
// FI adaptation (2026-11-30, tiinasav): no PL counterpart (user request
// 2026-11-30). Diagnostic only: changes nothing in the pipeline.
//
// Why: with the FI utility models (input/FI/reg_labourSupplyUtility.xlsx,
// 2026-11-30) the simulated employment of women whose benefit unit has a
// child under 3 rose from 34 % (starting population 2011) to 83 % in the
// first simulated year. The estimation sample had no person whose leave
// took the whole income year (00A's ls_fam_drop_leave, fi_ls_family_alt.ado)
// and the utility models had no child terms, while the simulation lets
// every such mother choose her hours. The figures below helped to choose
// how the leave is treated:
//   sh_full    share on leave the whole year (L = 12);
//   mean_l12   mean of L / 12, the share of the year on leave, partial
//              leaves included;
//   emp_nofull share working at the interview among those not on leave
//              the whole year;
//   emp_all    share working at the interview, everyone in the cell;
//   sh_rec     share with any leave months (L > 0).
// L = own parental allowance months (bmamy, if bma > 0) + own child home
// care allowance months (bccmy, if bcc > 0), at most 12. EUROMOD's data
// description: bmamy is imputed, not observed (mothers 1-9 months by the
// youngest child's month of birth, fathers 1 month); bccmy is from the
// register.
// Working = observed weekly hours lhw above 0 at the interview (2022), as
// the choice of the utility models.
// FI adaptation (2026-12-01, tiinasav): with 00A's ls_lhw_selfrep = 1 the
// hours EUROMOD imputed (lhw_f 4) of a person who reported not being
// employed in the panel wave (temp_sr_emp 0) are 0, as script 1 sets them
// for the estimation; the status comes from script 1's temp_dhe.dta
// (${dir_reg_data}/labour_supply), so script 1 must have been run. Before
// this, the mothers on leave at the interview counted as working with
// hours EUROMOD imputed from the income year's earnings (run of
// 2026-11-30: 82.7 % of the mothers of a youngest child aged 0).
//
// Persons: the flexible ones as in script 1 (age age_seek_employment to
// age_force_retire, not a pensioner, student or disabled: les not 4, 6 or
// 8) whose youngest child (own or the partner's, by the children's
// idmother / idfather, as fi_ls_family_alt.ado's fi_ls_fam_kids) is aged
// 0-2. Cells: sex x youngest child's age 0, 1, 2 and 0-2. Shares weighted
// by dwt; n = persons (unweighted), w = sum of dwt.
//
// Usage (Stata on the Linux server, after 00A_master_conditions_FI.do):
//   do ".../diagnostics/ls_family_leave_shares_FI.do"
//   do ".../diagnostics/ls_family_leave_shares_FI.do" "<input file>"
// The input file is the EUROMOD FI input data (default:
// ${em_original}/${file_input}.txt, or ${em_models}/Input/${file_input}.txt
// when FI master-elast.do has not been run in the session). Output:
//   ${dir_reg_data}/diag_11_ls_famleave_FI.dta              for the 11B report
//   ${dir_reg_out}/labour_supply/ls_family_leave_shares_FI.csv  (separator ";")
//   ${dir_reg_out}/labour_supply/ls_family_leave_shares_FI.log
// FI adaptation (2026-12-08, tiinasav): the family leave is the whole year
// or none since the user decision of 2026-12-08 (CHANGES 943): nobody is
// dropped for the leave, and 00A's ls_fam_drop_leave was removed. "The whole
// year" is now L = 12 (the global's value until then); the output's
// drop_leave column, which the 11B report no longer reads, is left out.

version 16
local fl_in `"`1'"'

local missing_globals ""
foreach g in dir_work dir_reg_data dir_reg_out file_input age_seek_employment age_force_retire {
    if "${`g'}" == "" local missing_globals "`missing_globals' `g'"
}
if "`missing_globals'" != "" {
    display as error "ls_family_leave_shares_FI.do: required global(s) not set:`missing_globals' - run 00A_master_conditions_FI.do first."
    exit 198
}
if `"`fl_in'"' == "" {
    if "${em_original}" != "" local fl_in "${em_original}/${file_input}.txt"
    else if "${em_models}" != "" local fl_in "${em_models}/Input/${file_input}.txt"
    else {
        display as error "ls_family_leave_shares_FI.do: neither em_original (FI master-elast.do) nor em_models (00A) is set - give the input file as the argument."
        exit 198
    }
}
capture confirm file `"`fl_in'"'
if _rc != 0 {
    display as error `"ls_family_leave_shares_FI.do: input file not found: `fl_in'"'
    exit 601
}
local fl_out "${dir_reg_out}/labour_supply"
capture mkdir "`fl_out'"
adopath ++ "${dir_work}/labour_supply/do-files_FI/ADO"

capture log close flv
fi_log_using "`fl_out'/ls_family_leave_shares_FI.log", replace text name(flv)
display as text `"ls_family_leave_shares_FI.do: input `fl_in', ages ${age_seek_employment}-${age_force_retire}"'

import delimited `"`fl_in'"', clear delim(tab)
local fl_miss ""
// FI adaptation (2026-12-01, tiinasav): lhw_f too with ls_lhw_selfrep 1 (see the header)
local fl_sr = ("${ls_lhw_selfrep}" == "1")
local fl_lf ""
if `fl_sr' local fl_lf "lhw_f"
foreach v in idperson idpartner idmother idfather dag dgn les lhw bma bmamy bcc bccmy dwt `fl_lf' {
    capture confirm variable `v'
    if _rc != 0 local fl_miss "`fl_miss' `v'"
}
if "`fl_miss'" != "" {
    display as error "ls_family_leave_shares_FI.do: variable(s) not in the input data:`fl_miss'."
    log close flv
    exit 111
}
keep idperson idpartner idmother idfather dag dgn les lhw bma bmamy bcc bccmy dwt `fl_lf'
// FI adaptation (2026-12-01, tiinasav): ls_lhw_selfrep's rule (see the header)
if `fl_sr' {
    local fl_sf "${dir_reg_data}/labour_supply/temp_dhe.dta"
    capture confirm file "`fl_sf'"
    if _rc != 0 {
        display as error "ls_family_leave_shares_FI.do: `fl_sf' not found - with ls_lhw_selfrep 1 the self-reported activity status comes from labour supply script 1 (add_original_SILC_vars.do); run FI master-elast.do first."
        log close flv
        exit 601
    }
    capture describe temp_sr_emp using "`fl_sf'"
    if _rc != 0 {
        display as error "ls_family_leave_shares_FI.do: temp_sr_emp not in `fl_sf' - rerun labour supply script 1 (add_original_SILC_vars.do of 2026-11-30 or later)."
        log close flv
        exit 111
    }
    quietly merge 1:1 idperson using "`fl_sf'", keepusing(temp_sr_emp) keep(master match) nogenerate
    quietly count if lhw_f == 4 & temp_sr_emp == 0 & lhw > 0 & !missing(lhw)
    display as text "ls_lhw_selfrep 1: imputed hours set to 0 for " r(N) " persons who reported not being employed in the panel wave."
    quietly replace lhw = 0 if lhw_f == 4 & temp_sr_emp == 0 & lhw > 0 & !missing(lhw)
    drop temp_sr_emp lhw_f
}

*-------------------------------------------------------------------------------
* 1. The youngest child of each person: own (the children's idmother /
*    idfather) or the partner's - the same rule as fi_ls_fam_kids in
*    fi_ls_family_alt.ado
*-------------------------------------------------------------------------------
tempfile base own prt
save `base'
keep idmother idfather dag
gen long fl_k = _n
rename (idmother idfather) (fl_id1 fl_id2)
quietly reshape long fl_id, i(fl_k) j(fl_par)
quietly drop if fl_id == 0 | missing(fl_id)
collapse (min) fl_ycho = dag, by(fl_id)
rename fl_id idperson
save `own'
use `base', clear
quietly merge 1:1 idperson using `own', keep(master match) nogenerate
save `base', replace
keep idperson fl_ycho
rename (idperson fl_ycho) (idpartner fl_ychp)
save `prt'
use `base', clear
quietly merge m:1 idpartner using `prt', keep(master match) nogenerate
* min() skips a missing argument: the younger of the own and the partner's
gen double ych = min(fl_ycho, fl_ychp)
drop fl_ycho fl_ychp

*-------------------------------------------------------------------------------
* 2. Flexible parents of a youngest child aged 0-2, their leave and work
*-------------------------------------------------------------------------------
keep if inrange(ych, 0, 2)
quietly count
display as text "Persons whose youngest child (own or the partner's) is aged 0-2: " r(N)
keep if inrange(dag, ${age_seek_employment}, ${age_force_retire}) & !inlist(les, 4, 6, 8)
quietly count
display as text "  of them flexible (age ${age_seek_employment}-${age_force_retire}, les not 4, 6 or 8): " r(N)
if r(N) == 0 {
    display as error "ls_family_leave_shares_FI.do: no flexible parents of children aged 0-2 in the input data."
    log close flv
    exit 2000
}
gen double fl_l = cond(bma > 0 & bmamy > 0 & !missing(bma, bmamy), bmamy, 0) + cond(bcc > 0 & bccmy > 0 & !missing(bcc, bccmy), bccmy, 0)
replace fl_l = min(fl_l, 12)
gen byte fl_rec = (fl_l > 0)
gen byte fl_full = (fl_l >= 12)
gen double fl_l12 = fl_l / 12
gen byte fl_emp = (lhw > 0 & !missing(lhw))
gen byte fl_emp_nf = fl_emp if fl_full == 0
gen byte fl_nf = (fl_full == 0)
gen byte fl_one = 1
* a copy of the weight for its sum (the weight variable itself is not collapsed)
gen double fl_w = dwt
display as text _n "Leave months L by sex (dgn: 0 women, 1 men) and the youngest child's age (unweighted):"
tabstat fl_l if dgn == 0, by(ych) statistics(n mean p50 max) format(%5.2f)
tabstat fl_l if dgn == 1, by(ych) statistics(n mean p50 max) format(%5.2f)

*-------------------------------------------------------------------------------
* 3. The cells: sex x youngest child's age (0, 1, 2) and sex x 0-2
*-------------------------------------------------------------------------------
tempfile cells
preserve
collapse (mean) sh_rec = fl_rec sh_full = fl_full mean_l12 = fl_l12 emp_all = fl_emp emp_nofull = fl_emp_nf ///
    (rawsum) n = fl_one n_nofull = fl_nf w = fl_w [aw = dwt], by(dgn ych)
gen str3 ych_lbl = string(ych)
save `cells'
restore
collapse (mean) sh_rec = fl_rec sh_full = fl_full mean_l12 = fl_l12 emp_all = fl_emp emp_nofull = fl_emp_nf ///
    (rawsum) n = fl_one n_nofull = fl_nf w = fl_w [aw = dwt], by(dgn)
gen double ych = 3
gen str3 ych_lbl = "0-2"
append using `cells'
gen str5 sex = cond(dgn == 0, "women", "men")
sort dgn ych
gen str60 input_file = "${file_input}"
gen str11 run_date = "`c(current_date)'"
gen byte lhw_selfrep = `fl_sr'
label variable lhw_selfrep "1 = the imputed hours of the self-reported not employed are 0 (00A's ls_lhw_selfrep)"
order sex dgn ych ych_lbl n w sh_rec sh_full mean_l12 emp_all emp_nofull n_nofull input_file run_date lhw_selfrep
label variable ych "youngest child's age (3 = all of 0-2)"
label variable sh_rec "share with leave months (L > 0)"
label variable sh_full "share on leave the whole year (L = 12)"
label variable mean_l12 "mean L / 12"
label variable emp_all "share working at the interview (lhw > 0)"
label variable emp_nofull "share working at the interview, not on leave the whole year"
label variable n_nofull "persons not on leave the whole year"

display as text _n "Flexible parents of a youngest child aged 0-2 (shares weighted by dwt):"
format sh_rec sh_full mean_l12 emp_all emp_nofull %5.3f
format w %12.0fc
list sex ych_lbl n w sh_rec sh_full mean_l12 emp_all emp_nofull n_nofull, noobs sepby(dgn) abbreviate(12)

fi_save "${dir_reg_data}/diag_11_ls_famleave_FI.dta", replace
fi_export_delimited "`fl_out'/ls_family_leave_shares_FI.csv", replace delimiter(";")
display as text "Saved: ${dir_reg_data}/diag_11_ls_famleave_FI.dta and `fl_out'/ls_family_leave_shares_FI.csv"
log close flv
