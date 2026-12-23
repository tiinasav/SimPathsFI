*! fi_ls_unemp_level - each person's full monthly unemployment allowance at 0 hours (first EUROMOD run)
* FI adaptation (2026-10-15, tiinasav): no PL counterpart (00A's
* ls_unemp_alt = 2, user decisions 2026-10-15). EUROMOD FI_2021 does not
* adjust the earnings-related (bunct) or basic allowance (bunnc) to
* earnings, so fi_ls_unemp_adj.ado does it at part-time hours from each
* person's full monthly allowance F. F does not depend on the hours: the
* earnings-related allowance comes from the wage basis yempv (00A
* ls_ub_* note: EUROMOD's ImputedWage = 0), both from the children. So F is
* read from the person's 0-hour rows of a first EUROMOD run, in which
* fi_ls_unemp_alt.ado has given them their months of receipt (rules 2-6):
* F = simulated amount x 12 / months of receipt. The elasticity runs
* reuse it (yempv is not raised with the wage).
*
* Data in memory: that first run's EUROMOD output (idperson, bunct_s,
* bunnc_s). wagefile: the EUROMOD input of that run (lhw, months of
* receipt, yempv by idperson); tempfile: script 1's temp_file
* (temp_idorigperson2, temp_ub_rule by idperson). Saves one row per
* person with an unemployment benefit at 0 hours: temp_idorigperson2,
* temp_ub_F_bunct, temp_ub_F_bunnc (EUR a month, 0 if none), the 0-hour
* months temp_ub_my0_bunct / _bunnc / _bunmt and the wage basis
* temp_ub_W (yempv). The data in memory are left as they are.
* Usage: fi_ls_unemp_level, wagefile(name) tempfile(name) saving(name)
program define fi_ls_unemp_level
    version 14
    syntax , WAGEfile(string) TEMPfile(string) SAVing(string)
    foreach v in idperson bunct_s bunnc_s {
        capture confirm variable `v'
        if _rc != 0 {
            display as error "fi_ls_unemp_level: `v' not in the EUROMOD output in memory."
            exit 111
        }
    }
    preserve
    quietly keep idperson bunct_s bunnc_s
    quietly merge 1:1 idperson using "`wagefile'", keepusing(lhw bunctmy bunncmy bunmtmy yempv) keep(match) nogenerate
    quietly merge 1:1 idperson using "`tempfile'", keepusing(temp_idorigperson2 temp_ub_rule) keep(match) nogenerate
    * FI adaptation (2026-10-16, tiinasav): also rules 5 and 6 (00A's
    * ls_ub_elig_lag = 1)
    * FI adaptation (2026-11-17, tiinasav): + rule 9 (basic allowance of a
    * non-member, fi_ls_unemp_alt's ls_ub_member)
    quietly keep if lhw == 0 & inlist(temp_ub_rule, 2, 3, 4, 5, 6, 9)
    quietly count
    if r(N) == 0 {
        display as error "fi_ls_unemp_level: no 0-hour rows with an unemployment benefit (temp_ub_rule 2-6, 9) - was script 1 run with ls_unemp_alt = 2?"
        exit 459
    }
    foreach c in bunct bunnc {
        quietly gen double temp_ub_F_`c' = `c'_s * 12 / `c'my if `c'my > 0 & !missing(`c'my, `c'_s)
    }
    collapse (mean) temp_ub_F_bunct temp_ub_F_bunnc (max) temp_ub_my0_bunct = bunctmy ///
        temp_ub_my0_bunnc = bunncmy temp_ub_my0_bunmt = bunmtmy temp_ub_W = yempv, by(temp_idorigperson2)
    foreach v in temp_ub_F_bunct temp_ub_F_bunnc temp_ub_my0_bunct temp_ub_my0_bunnc temp_ub_my0_bunmt {
        quietly replace `v' = 0 if missing(`v')
    }
    quietly count
    local n_p = r(N)
    quietly count if temp_ub_F_bunct > 0
    local n_ct = r(N)
    quietly count if temp_ub_F_bunnc > 0
    local n_nc = r(N)
    quietly count if temp_ub_my0_bunct > 0 & temp_ub_F_bunct <= 0
    local n_zero = r(N)
    display as text "fi_ls_unemp_level: `n_p' persons with an unemployment benefit at 0 hours; full monthly earnings-related allowance for `n_ct', basic allowance for `n_nc'."
    if `n_zero' > 0 display as text "`n_zero' persons with months of the earnings-related allowance but none simulated (e.g. age outside 17-64) - no adjusted benefit."
    tabstat temp_ub_F_bunct temp_ub_F_bunnc if temp_ub_F_bunct > 0 | temp_ub_F_bunnc > 0, statistics(n mean p50) format(%9.0fc)
    fi_save "`saving'", replace
    restore
end
