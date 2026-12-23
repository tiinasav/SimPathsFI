**************************************************************************
*           Labour supply: persons whose income does not rise with hours
* AUTHORS:     Tiina Sävilammi
* LAST UPDATE: October 2026
************************************************************************
// FI adaptation (2026-10-06, tiinasav): no PL counterpart. Diagnostic only:
// changes nothing in the production pipeline and writes no coefficients to
// reg_labourSupplyUtility.xlsx.
//
// Why: 11B's table (3) shows that in every estimation sample a nearly
// constant share of persons (single men about 16 %, men with a non-flexible
// partner about 22 %) has a household disposable income (hhcon) that is not
// above their income at zero hours in ANY working alternative - 17, 37 and
// 50 hours alike. The share hardly changed between impmethod 1 and 2. If
// these persons gain no income from work, the income coefficients of 4a-4d
// have little to be estimated from. This script finds them and shows where
// the gain is lost, by comparing each person's top-hours alternative with
// their zero-hours alternative (partner at zero hours in couples):
//   d_yem_yse   own gross earnings in EUROMOD's input (yem + yse): zero
//               means the earnings construction in script 1 gave them no
//               wage (yivwg zero or missing)
//   d_ils_earns own earnings as EUROMOD counts them: zero while d_yem_yse
//               is positive means EUROMOD does not read the earnings
//   d_ils_dispy own disposable income: zero while d_ils_earns is positive
//               means taxes and withdrawn benefits take the whole gain
//   d_ils_ben, d_ils_tax, d_ils_sicee (when in the output) show which
//   d_hhcon     household disposable income, the variable 4a-4d use
// A person is "flat" when hhcon is not above the zero-hours income in every
// working alternative, "partly flat" in some of them, "gains" otherwise.
//
// Samples (impmethod of 00A): singles_indep_wage (4a), singles_dep_wage
// (4b), singles_indep_wage-dropped_sample (4d) and couples_wage (4c: the man
// with the woman at zero hours and the woman with the man at zero hours).
//
// Run after FI master-elast.do (the master calls it after 4d), or by hand
// in the same Stata session after the master has run:
//   do "$do_files/diagnostics/ls_flat_income_diag_FI.do"
// Output: $dir_reg_data/diag_11_ls_flat_income_FI.dta (one row per sample,
// sex and group, shown by 11B), the person-level file
// diag_flat_income_persons.dta in local_data (stays on the server with the
// other local_data files) and the log diag_flat_income in the labour supply
// log folder, with a listing of the first flat persons.

local missing_globals ""
foreach g in dir_reg_data local_data log impmethod {
    if "${`g'}" == "" local missing_globals "`missing_globals' `g'"
}
if "`missing_globals'" != "" {
    display as error "ls_flat_income_diag_FI.do: required global(s) not set:`missing_globals'"
    display as error "Run 00A_master_conditions_FI.do and FI master-elast.do first (in this same Stata session)."
    exit 198
}

capture log close
fi_log_using "${log}/diag_flat_income", replace
clear all
cd "$local_data"

* own components compared between the top-hours and the zero-hours
* alternative; each is used when the sample file has it
local fi_comp "yem yse ils_earns ils_dispy ils_ben ils_tax ils_sicee"
* person-level variables carried along when the file has them
local fi_info "yivwg temp_obs_wage temp_em temp_se temp_nonworker les dag d_se liwmy"

capture program drop fi_flat_pass
program define fi_flat_pass
    * One sample and one role. own = own hours variable, other = partner's
    * hours variable or "" (singles), pre = "" or "sp_" (prefix of the
    * person's own variables), comps / info = the lists above, acc = the
    * tempfile the passes append their persons to.
    args file sample role own other pre comps info acc
    capture use `"`file'"', clear
    if _rc != 0 {
        display as text "`file' not found - `sample' skipped."
        exit
    }
    capture confirm variable sim_flag
    if _rc == 0 quietly keep if sim_flag == 0
    capture confirm variable temp_idorigperson2 hhcon `own' temp_choicehh
    if _rc != 0 {
        display as error "`file': temp_idorigperson2, hhcon, `own' or temp_choicehh missing - `sample' skipped."
        exit
    }
    * the chosen own hours before keeping the partner-at-zero rows only
    quietly gen double fi_ch = `own' if temp_choicehh == 1
    quietly bysort temp_idorigperson2: egen double chosen_hours = max(fi_ch)
    if "`other'" != "" {
        quietly bysort temp_idorigperson2: egen double fi_omin = min(`other')
        quietly keep if `other' == fi_omin
    }
    * own components and information, without the prefix (the woman's
    * sp_ variables replace the man's of the same name)
    local keepv ""
    foreach v of local comps {
        capture confirm variable `pre'`v'
        if _rc == 0 {
            if "`pre'" != "" {
                capture drop `v'
                rename `pre'`v' `v'
            }
            local keepv "`keepv' `v'"
        }
    }
    local keepi ""
    foreach v of local info {
        capture confirm variable `pre'`v'
        if _rc == 0 {
            if "`pre'" != "" {
                capture drop `v'
                rename `pre'`v' `v'
            }
            local keepi "`keepi' `v'"
        }
    }
    local dgnv "dgn"
    if "`pre'" != "" {
        capture confirm variable sp_dgn
        if _rc == 0 local dgnv "sp_dgn"
        else {
            quietly gen byte fi_dgn0 = 0
            local dgnv "fi_dgn0"
        }
    }
    keep temp_idorigperson2 hhcon `own' chosen_hours `dgnv' `keepv' `keepi'
    rename `dgnv' sex
    rename `own' own_hours
    sort temp_idorigperson2 own_hours
    by temp_idorigperson2: gen int alt = _n
    by temp_idorigperson2: gen int n_alt = _N
    by temp_idorigperson2: gen double inc0 = hhcon[1]
    quietly gen byte fi_nog = (hhcon <= inc0) if alt > 1
    quietly by temp_idorigperson2: egen int n_nogain = total(fi_nog)
    quietly gen byte group = cond(n_nogain == n_alt - 1, 1, cond(n_nogain > 0, 2, 3))
    label define fi_lab_flat 1 "flat" 2 "partly flat" 3 "gains", replace
    label values group fi_lab_flat
    * top-hours alternative minus zero-hours alternative (sorted again:
    * egen does not keep the order within a person)
    sort temp_idorigperson2 own_hours
    quietly by temp_idorigperson2: gen double d_hhcon = hhcon[_N] - hhcon[1]
    quietly by temp_idorigperson2: gen double top_hours = own_hours[_N]
    foreach v of local keepv {
        quietly by temp_idorigperson2: gen double d_`v' = `v'[_N] - `v'[1]
    }
    capture confirm variable d_yem d_yse
    if _rc == 0 gen double d_yem_yse = d_yem + d_yse
    quietly keep if alt == 1
    drop alt fi_nog hhcon `keepv'
    rename inc0 hhcon0
    gen str12 sample = "`sample'"
    gen str6 role = "`role'"
    * whether the person's own yivwg is in the file (the couples' file has
    * no sp_yivwg, so the women's share with no wage is not known)
    capture confirm variable yivwg
    gen byte has_yivwg = (_rc == 0)
    append using `"`acc'"'
    quietly save `"`acc'"', replace
end

* the passes collect their persons in a tempfile (local disk, not the
* FUSE-mounted local_data), which starts empty
tempfile fi_acc
clear
quietly set obs 0
quietly gen byte fi_init = .
quietly save `fi_acc', emptyok

local w "${impmethod}"
fi_flat_pass "singles_indep_wage`w'.dta" "4a" "self" lhw "" "" "`fi_comp'" "`fi_info'" "`fi_acc'"
fi_flat_pass "singles_dep_wage`w'.dta" "4b" "self" lhw "" "" "`fi_comp'" "`fi_info'" "`fi_acc'"
fi_flat_pass "singles_indep_wage`w'-dropped_sample.dta" "4d" "self" lhw "" "" "`fi_comp'" "`fi_info'" "`fi_acc'"
fi_flat_pass "couples_wage`w'.dta" "4c" "man" lhw sp_lhw "" "`fi_comp'" "`fi_info'" "`fi_acc'"
fi_flat_pass "couples_wage`w'.dta" "4c" "woman" sp_lhw lhw "sp_" "`fi_comp'" "`fi_info'" "`fi_acc'"

use `fi_acc', clear
drop fi_init
if _N == 0 {
    display as error "ls_flat_income_diag_FI.do: none of the estimation samples was found in ${local_data}."
    log close
    exit 601
}
label var group "hhcon above the zero-hours income in no / some / every working alternative"
label var chosen_hours "own hours of the chosen alternative"
label var d_hhcon "household disposable income: top-hours minus zero-hours alternative (EUR per month)"
fi_save "${local_data}/diag_flat_income_persons.dta", replace

* ---- shown in the log ----
display as text _n "Persons by sample, role, sex and group (flat = no income gain in any working alternative):"
tab sample group if role == "self", row
tab group sex if sample == "4c", row
foreach v in d_hhcon d_yem_yse d_ils_earns d_ils_dispy d_ils_ben d_ils_tax d_ils_sicee yivwg temp_obs_wage chosen_hours {
    capture confirm variable `v'
    if _rc == 0 {
        display as text _n "`v' by group (all samples and roles; per sample in the saved summary):"
        tabstat `v', by(group) stat(n mean p10 p50 p90) nototal
    }
}
foreach v in les temp_em temp_se temp_nonworker {
    capture confirm variable `v'
    if _rc == 0 tab `v' group, column
}
display as text _n "First 30 flat persons:"
local fi_list ""
foreach v in sample role sex chosen_hours top_hours hhcon0 d_hhcon d_yem_yse d_ils_earns d_ils_dispy d_ils_ben d_ils_tax yivwg temp_obs_wage les dag {
    capture confirm variable `v'
    if _rc == 0 local fi_list "`fi_list' `v'"
}
sort sample role group temp_idorigperson2
quietly gen long fi_k = sum(group == 1)
list `fi_list' if group == 1 & fi_k <= 30, noobs abbreviate(10) sepby(sample)
drop fi_k

* ---- summary for 11B: one row per sample, role, sex and group ----
gen byte one = 1
gen byte works = (chosen_hours > 0) if !missing(chosen_hours)
foreach v in yivwg {
    capture confirm variable `v'
    if _rc == 0 gen byte nowage = (missing(`v') | `v' <= 0) if has_yivwg == 1
}
foreach v in d_yem_yse d_ils_earns d_ils_dispy {
    capture confirm variable `v'
    if _rc == 0 gen byte z_`v' = (abs(`v') < 1) if !missing(`v')
}
capture confirm variable les
if _rc == 0 gen byte selfemp = (les == 2) if !missing(les)
local fi_mean ""
foreach v in d_hhcon d_yem_yse d_ils_earns d_ils_dispy d_ils_ben d_ils_tax d_ils_sicee yivwg works nowage z_d_yem_yse z_d_ils_earns z_d_ils_dispy selfemp temp_em temp_se temp_nonworker top_hours {
    capture confirm variable `v'
    if _rc == 0 local fi_mean "`fi_mean' `v'"
}
collapse (sum) n = one (mean) `fi_mean', by(sample role sex group)
quietly bysort sample role sex: egen long n_all = total(n)
gen str10 run_date = "`c(current_date)'"
gen byte impmethod = ${impmethod}
label var n "persons in the group"
label var n_all "persons in the sample, role and sex"
capture label var nowage "share with yivwg missing or zero"
capture label var z_d_yem_yse "share with no gain in own yem + yse"
capture label var z_d_ils_earns "share with no gain in own ils_earns"
capture label var z_d_ils_dispy "share with no gain in own ils_dispy"
capture label var selfemp "share self-employed (les 2)"
capture label var works "share working in the chosen alternative"
sort sample role sex group
list, noobs abbreviate(10) sepby(sample role sex)
fi_save "${dir_reg_data}/diag_11_ls_flat_income_FI.dta", replace

log close
