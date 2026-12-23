*! fi_ls_unemp_adj - adjusted unemployment benefit (soviteltu) at part-time hours for EUROMOD FI
* FI adaptation (2026-10-15, tiinasav): no PL counterpart (00A's
* ls_unemp_alt = 2, user decisions 2026-10-15). EUROMOD FI_2021 does not
* adjust the earnings-related (bunct) or basic allowance (bunnc) to
* earnings, and none of its switched-off functions does
* (em_unemp_vars_FI.py, user run 2026-10-15). This program gives a
* part-time row (hours above 0 and below ls_sov_max_hours_YYYY) of a
* person with an unemployment benefit at 0 hours the same kind of benefit,
* adjusted to the row's earnings E (yem + yse, EUR a month):
*   earnings-related and basic allowance: for each month m, adjusted =
*     max(0, F - ls_sov_rate_YYYY x max(0, E - protected amount of month
*     m)), the earnings-related allowance also at most ls_sov_cap_YYYY x
*     wage basis W - E (W = yempv; no cap if W is 0); s = mean of the 12
*     months / F; months of receipt = the 0-hour months x s. EUROMOD then
*     pays F x months / 12, i.e. the mean adjusted amount over the 0-hour
*     months;
*   labour market subsidy (bunmt): the 0-hour months - EUROMOD's own means
*     test reduces it by the earnings (75 % above 311 EUR a month in
*     FI_2021; user decision 2026-10-15).
* F (full monthly allowance), the 0-hour months and W come from the file
* fi_ls_unemp_level.ado saved after script 1's first EUROMOD run (using).
* The rules are 00A's <name>_YYYY of policy_year's year (fi_ls_ub_year).
* A row that becomes a recipient without an amount gets ls_ub_flag_eur;
* bunmy = the row's months of receipt (at most 12); lunmy, liwmy and les
* are left as fi_ls_unemp_alt.ado set them (in work the whole year).
*
* Data in memory: one row per hours alternative person, with
* temp_idorigperson2 (scripts 1 and adult children 1 merge it from
* temp_file before the call; 3a, 3b and adult children 3 have it). Helper
* variables are temp_ub_*, dropped with temp* before the EUROMOD export.
* Usage: fi_ls_unemp_adj using filename
program define fi_ls_unemp_adj
    version 14
    syntax using/
    if trim("${ls_unemp_alt}") == "" {
        display as error "fi_ls_unemp_adj: global ls_unemp_alt not set - run 00A_master_conditions_FI.do first."
        exit 198
    }
    if ${ls_unemp_alt} != 2 {
        display as text "fi_ls_unemp_adj: ls_unemp_alt = ${ls_unemp_alt} - no adjusted benefit at part-time hours."
        exit
    }
    if trim("${ls_ub_flag_eur}") == "" {
        display as error "fi_ls_unemp_adj: global ls_ub_flag_eur not set - run 00A_master_conditions_FI.do first."
        exit 198
    }
    fi_ls_ub_year ls_sov_rate ls_sov_protect ls_sov_cap ls_sov_max_hours
    local yr "`r(year)'"
    local fi_rate = ${ls_sov_rate_`yr'}
    local fi_cap = ${ls_sov_cap_`yr'}
    local fi_maxh = ${ls_sov_max_hours_`yr'}
    local fi_prot "${ls_sov_protect_`yr'}"
    if `: word count `fi_prot'' != 12 {
        display as error "fi_ls_unemp_adj: ls_sov_protect_`yr' must hold 12 monthly amounts (January to December): `fi_prot'"
        exit 198
    }
    local fi_vars "temp_idorigperson2 lhw yem yse bunct bunnc bunmt bunctmy bunncmy bunmtmy bunmy"
    local fi_miss ""
    foreach v of local fi_vars {
        capture confirm variable `v'
        if _rc != 0 local fi_miss "`fi_miss' `v'"
    }
    if "`fi_miss'" != "" {
        display as error "fi_ls_unemp_adj: variable(s) not in the data:`fi_miss'."
        exit 111
    }
    local fi_file "`using'"
    if !regexm("`fi_file'", "\.dta$") local fi_file "`fi_file'.dta"
    capture confirm file "`fi_file'"
    if _rc != 0 {
        display as error "fi_ls_unemp_adj: `fi_file' not found - script 1 (or adult children 1) saves it after its first EUROMOD run with ls_unemp_alt = 2."
        exit 601
    }
    capture drop temp_ub_*
    foreach v in bunct bunnc bunmt bunctmy bunncmy bunmtmy bunmy {
        quietly recast double `v'
    }
    quietly merge m:1 temp_idorigperson2 using "`fi_file'", keep(master match) generate(temp_ub_m)

    * part-time rows of persons with an unemployment benefit at 0 hours
    quietly gen byte temp_ub_pt = (lhw > 0 & lhw < `fi_maxh' & temp_ub_m == 3)
    quietly gen double temp_ub_E = cond(missing(yem), 0, max(yem, 0)) + cond(missing(yse), 0, max(yse, 0))
    foreach c in bunct bunnc {
        quietly gen double temp_ub_S_`c' = 0 if temp_ub_pt
        forvalues m = 1/12 {
            local p : word `m' of `fi_prot'
            if "`c'" == "bunct" {
                quietly replace temp_ub_S_`c' = temp_ub_S_`c' + cond(temp_ub_W > 0 & !missing(temp_ub_W), ///
                    min(max(0, temp_ub_F_`c' - `fi_rate' * max(0, temp_ub_E - `p')), max(0, `fi_cap' * temp_ub_W - temp_ub_E)), ///
                    max(0, temp_ub_F_`c' - `fi_rate' * max(0, temp_ub_E - `p'))) / 12 if temp_ub_pt & temp_ub_F_`c' > 0
            }
            else {
                quietly replace temp_ub_S_`c' = temp_ub_S_`c' + max(0, temp_ub_F_`c' - `fi_rate' * max(0, temp_ub_E - `p')) / 12 if temp_ub_pt & temp_ub_F_`c' > 0
            }
        }
        quietly gen double temp_ub_s_`c' = temp_ub_S_`c' / temp_ub_F_`c' if temp_ub_pt & temp_ub_F_`c' > 0
        quietly replace `c'my = temp_ub_my0_`c' * temp_ub_s_`c' if temp_ub_pt & temp_ub_F_`c' > 0
        quietly replace `c'my = 0 if temp_ub_pt & !(temp_ub_F_`c' > 0)
    }
    quietly replace bunmtmy = temp_ub_my0_bunmt if temp_ub_pt
    foreach c in bunct bunnc bunmt {
        quietly replace `c' = ${ls_ub_flag_eur} if temp_ub_pt & `c'my > 0 & (`c' <= 0 | missing(`c'))
        quietly replace `c' = 0 if temp_ub_pt & `c'my == 0
    }
    quietly replace bunmy = min(12, bunctmy + bunncmy + bunmtmy) if temp_ub_pt

    * log and checks
    tempvar tag
    quietly egen byte `tag' = tag(temp_idorigperson2) if temp_ub_pt
    quietly count if `tag' == 1
    local n_p = r(N)
    quietly count if temp_ub_pt
    local n_r = r(N)
    display as text _n "fi_ls_unemp_adj: adjusted unemployment benefit at part-time hours (below `fi_maxh' h; rules of `yr': `fi_rate' of the earnings above the protected amount `fi_prot', cap `fi_cap' x wage basis)"
    display as text "`n_r' part-time rows of `n_p' persons with an unemployment benefit at 0 hours. Share s of the full allowance and months of receipt (rows):"
    if `n_r' > 0 {
        tabstat temp_ub_E temp_ub_s_bunct temp_ub_s_bunnc bunctmy bunncmy bunmtmy if temp_ub_pt, statistics(n mean p50 min max) format(%9.2f) columns(statistics)
    }
    foreach c in bunct bunnc {
        quietly count if temp_ub_pt & temp_ub_F_`c' > 0 & (`c'my > temp_ub_my0_`c' + 0.001 | `c'my < 0)
        if r(N) > 0 {
            display as error "fi_ls_unemp_adj: " r(N) " part-time rows with `c' months outside 0 to the 0-hour months."
            exit 459
        }
    }
end
