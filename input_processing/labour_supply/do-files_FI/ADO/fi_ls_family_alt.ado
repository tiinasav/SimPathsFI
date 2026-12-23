*! fi_ls_family_alt - parental allowance and child home care allowance of each hours alternative for EUROMOD FI
* FI adaptation (2026-11-10, tiinasav): no PL counterpart (user decision
* 2026-11-10: the recipients of the parental allowance and of the child
* home care allowance into the labour supply sample, in place of benefit
* assumption 2(B3)'s drop of them). Facts in arkisto/L1_L7_FI/00_inventaario.md,
* section O (user's runs of em_unemp_vars_FI.py and checks of the input
* data, 2026-11-09/10) and EUROMOD's data description
* DRD_FI_2022_b1_2015_03_e2.xls (user's upload 2026-11-10):
*   - bma (all parental allowances: maternity, paternity and parental
*     allowance; register, sava_aiprva / 12) - FI_2021 has no active bma
*     policy: EUROMOD takes the input amount as it is. bmamy is imputed
*     in the data, not observed: mothers 1-9 months by the youngest
*     child's month of birth, fathers always 1 month.
*   - bcc (child home care allowance; register) - EUROMOD's bcc_fi pays it
*     only if bcc > 0 in the input data (elig_cond), computes the amount
*     from its own rules (main amount for a child aged 1-2 at the end of
*     the income year, increases for siblings, income-tested care
*     supplement), gives it to the parent who is not the tax unit's head
*     (the one with the lower earnings) and pays it for the household's
*     months: bcc_s = amount x bccmy / 12, bccmy (register months) summed
*     over the household (#_level tu_household_fi).
*
* FI adaptation (2026-12-08, tiinasav): one rule only (user decision
* 2026-12-08, CHANGES 943) - the family leave is the whole year or none, as
* the hours choice in SimPaths is for the whole year (the user's test of
* 2026-12-07, then ls_fam_alt 1 with ls_fam_months "full"). Removed: 00A's
* ls_fam_alt 0 (the recipients dropped by the 2(B3) lists) and 2 (the
* observed leave months in every hours alternative, the hours for the other
* months, and the drop of the recipients with ls_fam_drop_leave months:
* program fi_ls_fam_fixed), and ls_fam_months "draw" and "mean" (the months
* at 0 hours from cells of the whole input data, with ls_fam_min_cell and
* ls_fam_seed). Commit 2f6d705 still has them.
*
* Scripts 1 and adult children 1 copy the input data's bma, bmamy, bcc and
* bccmy into every hours alternative (merge with full_info), so without
* this program a recipient would get the benefit at 37 and 50 hours too.
*
* Rules, flexible persons only (temp_singles or temp_couples), every row:
*   hours > 0 (temp_fam_rule 1): no parental allowance, no home care
*     allowance - bma, bmamy, bcc, bccmy 0;
*   0 hours (temp_fam_rule 2):
*     parental allowance - an observed recipient (bma and bmamy above 0)
*       gets the observed amount for the own observed months (bmamy, which
*       the data sets by the youngest child's month of birth; bma = the
*       observed monthly rate bma x 12 / bmamy x bmamy / 12); the others
*       none;
*     home care allowance for the rest of the year - a parent with a child
*       aged 1 or 2 gets the flag bcc = ls_fam_flag_eur (bcc_fi's condition
*       bcc > 0) and bccmy = 12 less the person's own bmamy; none if that
*       is 0. With 00A's ls_fam_bcc_base "all" every such parent (non-take-
*       up included, as among the donors Java's 0-hour incomes come from),
*       with "rec" only a family (the person or the partner) with the
*       allowance in the input data. One parent per household alternative:
*       none if another member of the household alternative already has bcc
*       above 0 (a partner who is not flexible); if both partners are at 0
*       hours, the one with fewer parental allowance months (bmamy above),
*       then the woman;
*   "Child" here is an own child of the person or of the partner
*   (idmother / idfather; a step-parent counts, as bcc_fi's tax unit
*   tu_bcc_fi holds the partner's children too).
*   Unemployment benefit and family benefit for the same month are not
*   paid together: at 0 hours the months of receipt set by
*   fi_ls_unemp_alt (bunctmy, bunncmy, bunmtmy) are scaled down so that
*   with bmamy + bccmy they add up to at most 12; a kind whose months
*   become 0 loses its amount flag; bunmy and lunmy are cut by the family
*   months (not below 0). With 00A's ls_unemp_alt = 2, a person whose
*   months all go gets no adjusted benefit at part-time hours either
*   (fi_ls_unemp_level.ado reads the level from the 0-hour rows).
*   Everyone else (not flexible): unchanged.
* The 2(B3) lists must not hold bma or bcc (checked here). Run after
* fi_ls_unemp_alt. The person-level indicators, the months m
* (temp_fam_m_bma, temp_fam_m_bcc) and the rule of each row stay as
* temp_fam_ variables (dropped with the other temp variables before
* EUROMOD).
* Usage: fi_ls_family_alt
program define fi_ls_family_alt
    version 14
    * the 2(B3) drop lists must not hold bma or bcc (00A)
    // FI adaptation (2026-12-08, tiinasav): ls_fam_alt removed (CHANGES 943)
    local fi_b3 "${fi_ls_ben_b3} ${fi_ls_ben_b3_cpl}"
    foreach v in bma bcc {
        local fi_in : list posof "`v'" in fi_b3
        if `fi_in' > 0 {
            display as error "fi_ls_family_alt: `v' is in fi_ls_ben_b3 / fi_ls_ben_b3_cpl (${fi_ls_ben_b3} / ${fi_ls_ben_b3_cpl}) - its recipients were dropped before this program. Rerun 00A_master_conditions_FI.do."
            exit 198
        }
    }
    if trim("${ls_fam_flag_eur}") == "" {
        display as error "fi_ls_family_alt: global ls_fam_flag_eur not set (00A_master_conditions_FI.do)."
        exit 198
    }
    local fi_base = lower(trim("${ls_fam_bcc_base}"))
    if !inlist("`fi_base'", "all", "rec") {
        display as error "fi_ls_family_alt: global ls_fam_bcc_base must be all or rec (00A_master_conditions_FI.do): ${ls_fam_bcc_base}"
        exit 198
    }
    local fi_vars "lhw dgn dag idhh bma bmamy bcc bccmy bunct bunnc bunmt bunctmy bunncmy bunmtmy bunmy lunmy temp_idorigperson2 temp_idorigpartner temp_idorigmother temp_idorigfather temp_singles temp_couples"
    local fi_miss ""
    foreach v of local fi_vars {
        capture confirm variable `v'
        if _rc != 0 local fi_miss "`fi_miss' `v'"
    }
    if "`fi_miss'" != "" {
        display as error "fi_ls_family_alt: variable(s) not in the data:`fi_miss'."
        exit 111
    }
    capture drop temp_fam_*
    capture drop fi_fam_*
    foreach v in bma bmamy bcc bccmy bunct bunnc bunmt bunctmy bunncmy bunmtmy bunmy lunmy {
        quietly recast double `v'
    }

    tempfile fi_pch fi_pbc

    *---------------------------------------------------------------------
    * person-level indicators of the labour supply data
    *---------------------------------------------------------------------
    * the rows' order, restored at the end (merge sorts the data)
    tempvar ord0
    quietly gen long `ord0' = _n
    quietly gen byte temp_fam_flex = (temp_singles == 1 | temp_couples == 1)
    tempvar ptag
    quietly egen byte `ptag' = tag(temp_idorigperson2)
    * youngest child and a child aged 1-2 (bcc_fi's main amount), own or
    * the partner's
    preserve
    quietly keep if `ptag'
    quietly keep temp_idorigperson2 temp_idorigpartner temp_idorigmother temp_idorigfather dag
    fi_ls_fam_kids temp_idorigperson2 temp_idorigmother temp_idorigfather temp_idorigpartner
    rename (fi_ych fi_c12) (temp_fam_ych temp_fam_c12)
    quietly keep temp_idorigperson2 temp_fam_ych temp_fam_c12
    quietly save `fi_pch'
    restore
    quietly merge m:1 temp_idorigperson2 using `fi_pch', keep(master match) nogenerate
    quietly replace temp_fam_c12 = 0 if missing(temp_fam_c12)

    * observed benefits (the same in every row of the person)
    quietly egen byte temp_fam_obs_bma = max(bma > 0 & !missing(bma) & bmamy > 0 & !missing(bmamy)), by(temp_idorigperson2)
    quietly egen double temp_fam_rate_bma = max(cond(bma > 0 & bmamy > 0 & !missing(bma, bmamy), bma * 12 / bmamy, .)), by(temp_idorigperson2)
    quietly egen double temp_fam_my_bma = max(cond(bma > 0 & bmamy > 0 & !missing(bma, bmamy), bmamy, .)), by(temp_idorigperson2)
    quietly egen byte temp_fam_obs_bcc = max(bcc > 0 & !missing(bcc) & bccmy > 0 & !missing(bccmy)), by(temp_idorigperson2)
    * the months m at 0 hours: the parental allowance for the own observed
    * months, the home care allowance for the whole year (12 less the own
    * parental allowance months, below) to a parent with a child aged 1-2;
    * with ls_fam_bcc_base rec only when the person or the partner had it in
    * the input data
    // FI adaptation (2026-12-08, tiinasav): the rule of ls_fam_months "full"
    // only; the cells' draw and mean removed (CHANGES 943)
    quietly gen double temp_fam_m_bma = temp_fam_my_bma if temp_fam_obs_bma
    quietly gen double temp_fam_m_bcc = .
    preserve
    quietly keep if `ptag'
    quietly keep temp_idorigperson2 temp_fam_obs_bcc
    rename (temp_idorigperson2 temp_fam_obs_bcc) (temp_idorigpartner fi_fam_pbcc)
    quietly save `fi_pbc'
    restore
    quietly merge m:1 temp_idorigpartner using `fi_pbc', keep(master match) nogenerate
    quietly replace fi_fam_pbcc = 0 if missing(fi_fam_pbcc)
    if "`fi_base'" == "all" quietly replace temp_fam_m_bcc = 12 if temp_fam_c12 == 1
    else quietly replace temp_fam_m_bcc = 12 if temp_fam_c12 == 1 & (temp_fam_obs_bcc == 1 | fi_fam_pbcc == 1)

    *---------------------------------------------------------------------
    * the rule of each row
    *---------------------------------------------------------------------
    quietly gen byte temp_fam_rule = 0
    quietly replace temp_fam_rule = 1 if temp_fam_flex & lhw > 0 & !missing(lhw)
    quietly replace temp_fam_rule = 2 if temp_fam_flex & lhw == 0
    label define fi_fam_rule 0 "0 unchanged (not flexible)" 1 "1 hours > 0: no family benefit" 2 "2 0 h: family benefit by the rules", replace
    label values temp_fam_rule fi_fam_rule

    display as text _n "fi_ls_family_alt: parental allowance and home care allowance by hours alternative (the whole year or none; ls_fam_bcc_base `fi_base')"
    display as text "Rows (hours alternatives) by rule:"
    tab temp_fam_rule, missing
    quietly count if `ptag' & temp_fam_flex
    local n_flex = r(N)
    quietly count if `ptag' & temp_fam_flex & temp_fam_obs_bma
    local n_obma = r(N)
    quietly count if `ptag' & temp_fam_flex & temp_fam_obs_bcc
    local n_obcc = r(N)
    quietly count if `ptag' & temp_fam_flex & temp_fam_c12
    local n_c12 = r(N)
    display as text "Flexible persons: `n_flex'; observed parental allowance `n_obma', observed home care allowance `n_obcc', with a child aged 1-2 `n_c12'."
    quietly count if `ptag' & temp_fam_flex & temp_fam_obs_bcc & !temp_fam_c12
    if r(N) > 0 display as text "Observed home care allowance recipients without a child aged 1-2 (no allowance at 0 hours, as bcc_fi's main amount): " r(N)
    quietly count if `ptag' & temp_fam_flex & temp_fam_obs_bma & !inrange(temp_fam_ych, 0, 2)
    if r(N) > 0 display as text "Observed parental allowance recipients whose youngest child is not aged 0-2 (observed bmamy kept): " r(N)
    display as text "Months m of the flexible persons (parental allowance: observed recipients; home care allowance: with a child aged 1-2), by sex (dgn):"
    quietly count if `ptag' & temp_fam_flex & temp_fam_obs_bma & !missing(temp_fam_m_bma)
    if r(N) > 0 tabstat temp_fam_m_bma if `ptag' & temp_fam_flex & temp_fam_obs_bma, by(dgn) statistics(n mean min max) format(%5.2f) nototal
    quietly count if `ptag' & temp_fam_flex & temp_fam_c12 & !missing(temp_fam_m_bcc)
    if r(N) > 0 tabstat temp_fam_m_bcc if `ptag' & temp_fam_flex & temp_fam_c12, by(dgn) statistics(n mean min max) format(%5.2f) nototal
    quietly count if `ptag' & temp_fam_flex & temp_fam_c12 & missing(temp_fam_m_bcc)
    display as text "Persons with a child aged 1-2 and no home care allowance at 0 hours (ls_fam_bcc_base rec: neither partner had it): " r(N)

    * every flexible row: no family benefit first
    foreach v in bma bmamy bcc bccmy {
        quietly replace `v' = 0 if inlist(temp_fam_rule, 1, 2)
    }
    * parental allowance at 0 hours
    quietly replace bmamy = temp_fam_m_bma if temp_fam_rule == 2 & temp_fam_obs_bma
    quietly replace bma = temp_fam_rate_bma * bmamy / 12 if temp_fam_rule == 2 & temp_fam_obs_bma
    * home care allowance at 0 hours: one parent per household alternative
    tempvar oth cand ncand ord keep
    quietly egen byte `oth' = max(bcc > 0 & !missing(bcc)), by(idhh)
    quietly gen byte `cand' = (temp_fam_rule == 2 & temp_fam_c12 == 1 & `oth' == 0 & temp_fam_m_bcc > 0 & !missing(temp_fam_m_bcc))
    quietly gen byte `ncand' = -`cand'
    quietly gen long `ord' = _n
    quietly bysort idhh (`ncand' bmamy dgn temp_idorigperson2): gen byte `keep' = (`cand' == 1 & _n == 1)
    sort `ord'
    quietly gen byte temp_fam_bcc = `keep'
    quietly replace bcc = ${ls_fam_flag_eur} if temp_fam_bcc == 1
    quietly count if temp_fam_bcc == 1 & temp_fam_m_bcc > 12 - bmamy
    local n_bcap = r(N)
    quietly replace bccmy = max(min(temp_fam_m_bcc, 12 - bmamy), 0) if temp_fam_bcc == 1
    * no months left (12 months of parental allowance): no flag either
    quietly replace bcc = 0 if temp_fam_bcc == 1 & bccmy <= 0
    quietly replace temp_fam_bcc = 0 if temp_fam_bcc == 1 & bccmy <= 0
    quietly count if `cand' == 1 & `keep' == 0
    local n_second = r(N)
    quietly count if temp_fam_rule == 2 & temp_fam_c12 == 1 & `oth' == 1
    local n_oth = r(N)

    * unemployment benefit months: with the family months at most 12
    tempvar fam ub s ubm
    quietly gen double `fam' = bmamy + bccmy if temp_fam_rule == 2
    * a missing month counts as 0
    quietly gen double `ub' = cond(missing(bunctmy), 0, bunctmy) + cond(missing(bunncmy), 0, bunncmy) + cond(missing(bunmtmy), 0, bunmtmy) if temp_fam_rule == 2
    quietly gen double `s' = cond(`ub' > 12 - `fam' & `ub' > 0, max(12 - `fam', 0) / `ub', 1) if temp_fam_rule == 2 & `fam' > 0
    quietly count if temp_fam_rule == 2 & `fam' > 0 & `s' < 1
    local n_cut = r(N)
    foreach c in bunct bunnc bunmt {
        quietly replace `c'my = `c'my * `s' if temp_fam_rule == 2 & `fam' > 0 & `s' < 1
        quietly replace `c' = 0 if temp_fam_rule == 2 & `fam' > 0 & `c'my <= 0
    }
    quietly replace bunmy = max(bunmy - `fam', 0) if temp_fam_rule == 2 & `fam' > 0
    quietly replace lunmy = max(lunmy - `fam', 0) if temp_fam_rule == 2 & `fam' > 0

    * log
    quietly count if temp_fam_rule == 2 & temp_fam_obs_bma
    local n_rbma = r(N)
    quietly count if temp_fam_bcc == 1
    display as text "0-hour rows with the parental allowance: `n_rbma'; with the home care allowance flag: " r(N) " (not given: the second parent at 0 hours `n_second', another member already has it `n_oth'; bccmy cut by own bmamy `n_bcap')."
    display as text "0-hour rows whose unemployment benefit months were cut by the family months: `n_cut'."
    quietly count if temp_fam_rule == 2 & (bmamy > 0 | bccmy > 0)
    if r(N) > 0 {
        display as text "Months at 0 hours, rows with a family benefit (mean), by sex (dgn):"
        tabstat bmamy bccmy bunctmy bunncmy bunmtmy if temp_fam_rule == 2 & (bmamy > 0 | bccmy > 0), by(dgn) statistics(n mean) format(%5.2f) nototal
    }

    * checks
    quietly count if temp_fam_rule == 1 & (bma != 0 | bmamy != 0 | bcc != 0 | bccmy != 0)
    if r(N) > 0 {
        display as error "fi_ls_family_alt: " r(N) " rows with hours > 0 still have a family benefit."
        exit 459
    }
    quietly gen double `ubm' = cond(missing(bunctmy), 0, bunctmy) + cond(missing(bunncmy), 0, bunncmy) + cond(missing(bunmtmy), 0, bunmtmy) if temp_fam_rule == 2
    quietly count if temp_fam_rule == 2 & bmamy + bccmy + `ubm' > 12.001
    if r(N) > 0 {
        display as error "fi_ls_family_alt: " r(N) " rows at 0 hours with more than 12 months of family and unemployment benefits."
        exit 459
    }
    tempvar nb
    quietly egen double `nb' = total(temp_fam_bcc == 1), by(idhh)
    quietly count if `nb' > 1
    if r(N) > 0 {
        display as error "fi_ls_family_alt: " r(N) " rows in household alternatives with more than one home care allowance flag."
        exit 459
    }
    quietly count if temp_fam_rule == 2 & (missing(bma) | missing(bmamy) | missing(bcc) | missing(bccmy))
    if r(N) > 0 {
        display as error "fi_ls_family_alt: " r(N) " rows at 0 hours with a missing family benefit or month."
        exit 459
    }
    drop fi_fam_pbcc
    sort `ord0'
end

* fi_ls_fam_kids id mother father partner - the youngest child (fi_ych,
* age) and a child aged 1-2 (fi_c12, 0 or 1) of each person, counting the
* own children (by the children's mother and father ids) and the
* partner's. Data in memory: one row per person, with dag; id 0 = none.
* No preserve here: the caller has preserved its own data already.
program define fi_ls_fam_kids
    version 14
    args id mo fa pa
    tempfile base own prt
    quietly save `base'
    quietly keep `mo' `fa' dag
    quietly gen long fi_k = _n
    rename (`mo' `fa') (fi_id1 fi_id2)
    quietly reshape long fi_id, i(fi_k) j(fi_w)
    quietly drop if fi_id == 0 | missing(fi_id)
    quietly gen byte fi_c = inlist(dag, 1, 2)
    if _N > 0 {
        quietly collapse (min) fi_ycho = dag (max) fi_c12o = fi_c, by(fi_id)
    }
    else {
        quietly gen double fi_ycho = .
        quietly gen byte fi_c12o = .
        quietly keep fi_id fi_ycho fi_c12o
    }
    rename fi_id `id'
    quietly save `own'
    use `base', clear
    quietly merge 1:1 `id' using `own', keep(master match) nogenerate
    quietly replace fi_c12o = 0 if missing(fi_c12o)
    quietly save `base', replace
    quietly keep `id' fi_ycho fi_c12o
    rename (`id' fi_ycho fi_c12o) (`pa' fi_ychp fi_c12p)
    quietly save `prt'
    use `base', clear
    quietly merge m:1 `pa' using `prt', keep(master match) nogenerate
    quietly gen double fi_ych = min(fi_ycho, fi_ychp)
    quietly gen byte fi_c12 = max(fi_c12o, fi_c12p)
    drop fi_ycho fi_ychp fi_c12o fi_c12p
end
