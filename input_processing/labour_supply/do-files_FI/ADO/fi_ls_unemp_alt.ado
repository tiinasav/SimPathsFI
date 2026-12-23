*! fi_ls_unemp_alt - unemployment benefits of each hours alternative for EUROMOD FI
* FI adaptation (2026-10-14, tiinasav): no PL counterpart (user decisions
* 2026-10-14). PL gives EUROMOD the observed benefits in every hours
* alternative; its UK-inherited les = 5 / bunct = 0 block is commented out
* (script 1, "ASSUMPTION #2(A)"). Scripts 1 and adult children 1 copy the
* input data's unemployment benefits and their months of receipt into every
* hours alternative (merge with full_info). EUROMOD FI_2021 pays the
* earnings-related allowance (bunct), the basic allowance (bunnc) and the
* labour market subsidy (bunmt) only to a person with the input data's
* amount above 0 - for the input data's months of receipt (bunctmy,
* bunncmy, bunmtmy) and with no adjustment to the hours or earnings - or to
* a new unemployed person flagged by its LMA add-on (lnu); it does not read
* les (input_processing/labour_supply/em_unemp_vars_FI.py, run 2026-10-14).
* So an observed recipient had the same benefit at 50 hours as at 0 hours,
* and an observed employee had none at 0 hours.
*
* Rules (00A's ls_unemp_alt = 1 or 2), flexible persons only (temp_singles
* or temp_couples), every row including the observed hours alternative:
*   hours > 0 (temp_ub_rule 1): in work the whole year - bunct, bunnc,
*     bunmt and their months 0, lunmy and bunmy 0, liwmy 12;
*   0 hours, observed recipient of a benefit (temp_ub_rule 2; amount and
*     months above 0 in the input data): unemployed the whole year, 12
*     months of the observed kind(s) - with the labour market subsidy as
*     well, the earnings-related or basic allowance is taken to have ended
*     at its maximum duration: its observed months, the subsidy the rest of
*     the 12; otherwise the observed months scaled to 12 in proportion;
*   0 hours, observed employee (temp_em) without a benefit: unemployed the
*     whole year - the earnings-related allowance if EUROMOD's own work
*     condition holds (temp_ub_rule 3), else the labour market subsidy
*     (temp_ub_rule 4), for 12 months less EUROMOD's waiting period of a
*     new unemployed person (ls_ub_wait_days_YYYY / ls_ub_days_in_m_YYYY;
*     user decision 2026-10-15) and less the karenssi of resigning without
*     a valid reason (ls_ub_karenssi_days_YYYY calendar days; user decision
*     2026-10-16): 8.81 months in 2021. EUROMOD does not check the work condition
*     of a recipient in the input data (its Comp_LowLim lifts the condition
*     months to UB_QperMin), so it is checked here, on the observed liwmy
*     and liwwh: min(liwmy x ls_ub_qpertot_YYYY / 12, liwwh months) >=
*     ls_ub_qpermin_YYYY. The allowance's earnings basis yempv = the
*     person's yem in the observed hours alternative, on every row of the
*     person (2026-10-15). Rules 3 and 4 only with 00A's ls_ub_employed = 1;
*     with 0 these employees keep rule 0 (no benefit). 0 is the default
*     since 2026-10-16 (user decision; see 00A): the rules read the work
*     condition from the observed choice;
*   everyone else, and the self-employed (temp_se) at 0 hours without a
*     benefit: unchanged (temp_ub_rule 0).
* FI adaptation (2026-10-16, tiinasav): with 00A's ls_ub_elig_lag = 1 (user
* decision 2026-10-16) rules 2-4 are replaced at 0 hours by one rule for
* every flexible person, read from the previous panel wave instead of the
* observed year: rules 2-4 take who gets a benefit from the same year's
* observations (benefit receipt, earnings), so the benefit at 0 hours goes
* to persons by their observed choice (endogenous eligibility). The
* previous wave's activity status is temp_l1_emp (1 = employed, from the
* SimPaths panel's l1_les_c4, add_original_SILC_vars.do):
*   0 hours, employed in the previous wave (temp_ub_rule 5): the
*     earnings-related allowance, for 12 months less the waiting period and
*     the karenssi (the choice of 0 hours is taken as resigning), wage
*     basis yempv = the person's own earnings in the full-time alternative
*     (hours bracket 2), on every row of the person;
*   0 hours, not employed in the previous wave (temp_ub_rule 6): the
*     labour market subsidy for 12 months (EUROMOD's means test);
*   a person not in the previous wave (new rotation group, attrition) is
*     drawn employed or not with the probability of a logit on education
*     (deh 0-2 / 3-4 / 5), region (ls_em_region_var) and sex among the
*     flexible persons with a known status (seed ls_seed; the random number
*     state is restored afterwards). temp_ub_prev_imp = 1 marks them.
* FI adaptation (2026-11-06, tiinasav): 00A's ls_ub_lag_kind changes what
* ls_ub_elig_lag = 1 gives at 0 hours (user decision 2026-11-06, variants
* V2 and V3 of the L1-L7 task; only with ls_unemp_alt = 1):
*   full (default): rules 5 and 6 as above;
*   basic: the labour market subsidy for everyone - rule 7 (employed in the
*     previous wave: the subsidy for the months of rule 5, with the
*     waiting period and the karenssi) and rule 6;
*   none: no unemployment benefit at 0 hours (rule 8).
* The observed benefit kinds and months are then not used; ls_ub_employed
* has no effect. ls_ub_elig_lag = 0 gives rules 2-4 as before.
* FI adaptation (2026-11-10, tiinasav): 00A's ls_ub_lag_wc = 1 (user
* decision 2026-11-10; with ls_ub_lag_kind full): rule 5 only if EUROMOD's
* work condition holds on the observed liwmy and liwwh (temp_ub_wc_ok, as
* rules 3 and 4); a person employed in the previous wave who fails it gets
* rule 7 (the labour market subsidy for the months of rule 5) - the act of
* 2021 applies the karenssi and a waiting period to the labour market
* subsidy too (see 00A). Fund membership is not checked (not in the data;
* since 2026-11-17 see ls_ub_member below).
* FI adaptation (2026-11-11, tiinasav): 00A's ls_ub_lag_wage (user decision
* 2026-11-11, the L1-L7 work; with ls_ub_lag_kind full): ft = rule 5's wage
* basis as above; prev = the wage before the income year - the previous
* panel wave's monthly wage temp_l1_wage (add_original_SILC_vars.do; the
* income of 2020 for the income year 2021), where missing the earnings in
* the full-time alternative x ati_<year - 1> / ati_<year> (00A's earnings
* level index; year = the legislation year of policy_year).
* FI adaptation (2026-11-17, tiinasav): 00A's ls_ub_member 1 (user decision
* 2026-11-17; with ls_ub_elig_lag 1 and ls_ub_lag_kind full): fund
* membership in rule 5. A rule 5 person observed with the earnings-related
* allowance in the income year is a member, one observed with the basic
* allowance is not (both need the work condition, so the difference is the
* fund); for the others membership is drawn with the probability of a
* logit among the flexible persons observed with either (age group,
* education, the previous wave's wage quartile where temp_l1_wage is in
* the data). A non-member gets the basic allowance for the months of rule 5
* (rule 9), which EUROMOD computes as it does the earnings-related one
* (bunnc > 0 in its input).
* FI adaptation (2026-11-17, tiinasav): the adult children chain's
* membership model is estimated on the observed recipients of both chains
* (user decision 2026-11-17): script 1 of the standard chain saves its
* estimation data with memsave(), adult children 1 adds them with
* memadd(); the wage quartile cut points then come from both. Tested with
* arkisto/do-files_FI/diagnostics/ls_ub_member_test_FI.do on the preparation of 2026-11-16:
* pseudo R2 0.19, AUC 0.80 (0.78 out of sample), Hosmer-Lemeshow p 0.42;
* sex, sex x education, work history, occupation's skill level, children
* and region add little. Against the register (Kauhanen 2021, Labore
* Raportteja 44, 2011-2017): 85.5 % members among the wage earners who
* meet the work condition, the model's prediction for the employees of
* these data (aged 17-67, more than 6 months in work) 86.3 %.
* The rules' constants are 00A's <name>_YYYY of the legislation year of
* policy_year (fi_ls_ub_year.ado). With ls_unemp_alt = 2 the part-time
* rows get the adjusted benefit after the first EUROMOD run
* (fi_ls_unemp_level.ado, fi_ls_unemp_adj.ado); this program is the same
* for 1 and 2.
* A person who becomes a recipient without an observed amount gets
* ls_ub_flag_eur: EUROMOD reads the amount only as the condition > 0.
* Kept as it is: les, which 2a and 2b read for the self-employment dummy
* d_se and EUROMOD FI's unemployment benefits do not read. The maximum
* duration of the allowances across years is ignored (user decision
* 2026-10-14); within 12 months it never binds for a spell that starts at
* the beginning of the year (about 258 days of payment).
* The person-level indicators and the rule of each row stay as temp_ub_*
* variables (individuals.dta; dropped with temp* before EUROMOD).
* Usage: fi_ls_unemp_alt [, memsave(filename) memadd(filename)]
program define fi_ls_unemp_alt
    version 14
    * FI adaptation (2026-11-17, tiinasav): memsave() / memadd() - the
    * estimation data of the fund membership model (ls_ub_member 1, see the
    * header)
    syntax [, MEMSave(string) MEMAdd(string)]
    if trim("${ls_unemp_alt}") == "" {
        display as error "fi_ls_unemp_alt: global ls_unemp_alt not set - run 00A_master_conditions_FI.do first."
        exit 198
    }
    if ${ls_unemp_alt} == 0 {
        display as text "fi_ls_unemp_alt: ls_unemp_alt = 0 - the input data's unemployment benefits are kept in every hours alternative."
        exit
    }
    if !inlist(${ls_unemp_alt}, 1, 2) {
        display as error "fi_ls_unemp_alt: ls_unemp_alt = ${ls_unemp_alt} - only 0, 1 and 2 are defined."
        exit 198
    }
    if trim("${ls_ub_flag_eur}") == "" {
        display as error "fi_ls_unemp_alt: global ls_ub_flag_eur not set - run 00A_master_conditions_FI.do first."
        exit 198
    }
    * FI adaptation (2026-10-15, tiinasav): 00A's ls_ub_employed - 0 turns
    * rules 3 and 4 off (observed employees get no unemployment benefit)
    if !inlist(trim("${ls_ub_employed}"), "0", "1") {
        display as error "fi_ls_unemp_alt: global ls_ub_employed must be 0 or 1 (00A_master_conditions_FI.do): ${ls_ub_employed}"
        exit 198
    }
    local fi_emp = ${ls_ub_employed}
    * FI adaptation (2026-10-16, tiinasav): 00A's ls_ub_elig_lag - 1 gives
    * the benefit at 0 hours by the previous wave's status (rules 5 and 6)
    if !inlist(trim("${ls_ub_elig_lag}"), "0", "1") {
        display as error "fi_ls_unemp_alt: global ls_ub_elig_lag must be 0 or 1 (00A_master_conditions_FI.do): ${ls_ub_elig_lag}"
        exit 198
    }
    local fi_lag = ${ls_ub_elig_lag}
    if `fi_lag' == 1 {
        foreach g in ls_seed ls_em_region_var lhw_rep_2_0 lhw_rep_2_1 {
            if trim("${`g'}") == "" {
                display as error "fi_ls_unemp_alt: global `g' not set (00A_master_conditions_FI.do / FI master-elast.do)."
                exit 198
            }
        }
    }
    * FI adaptation (2026-11-06, tiinasav): 00A's ls_ub_lag_kind - what the
    * rules of ls_ub_elig_lag 1 give at 0 hours (user decision 2026-11-06,
    * variants V1-V3 of the L1-L7 task): full = rules 5 and 6; basic = the
    * labour market subsidy for everyone (rule 7 for the employed last
    * wave, rule 6 for the others); none = no unemployment benefit (rule 8)
    local fi_kind = lower(trim("${ls_ub_lag_kind}"))
    if "`fi_kind'" == "" local fi_kind "full"
    if !inlist("`fi_kind'", "full", "basic", "none") {
        display as error "fi_ls_unemp_alt: global ls_ub_lag_kind must be full, basic or none (00A_master_conditions_FI.do): ${ls_ub_lag_kind}"
        exit 198
    }
    if "`fi_kind'" != "full" & (`fi_lag' != 1 | ${ls_unemp_alt} != 1) {
        display as error "fi_ls_unemp_alt: ls_ub_lag_kind = `fi_kind' needs ls_ub_elig_lag = 1 and ls_unemp_alt = 1 (no adjusted benefit); now ls_ub_elig_lag = `fi_lag', ls_unemp_alt = ${ls_unemp_alt}."
        exit 198
    }
    * FI adaptation (2026-11-10, tiinasav): 00A's ls_ub_lag_wc - the work
    * condition of rule 5 (see the header)
    local fi_wc 0
    if `fi_lag' == 1 & "`fi_kind'" == "full" {
        if !inlist(trim("${ls_ub_lag_wc}"), "0", "1") {
            display as error "fi_ls_unemp_alt: global ls_ub_lag_wc must be 0 or 1 (00A_master_conditions_FI.do): ${ls_ub_lag_wc}"
            exit 198
        }
        local fi_wc = ${ls_ub_lag_wc}
    }
    * FI adaptation (2026-11-11, tiinasav): 00A's ls_ub_lag_wage - rule 5's
    * wage basis (see the header)
    local fi_wage "ft"
    if `fi_lag' == 1 & "`fi_kind'" == "full" {
        local fi_wage = lower(trim("${ls_ub_lag_wage}"))
        if "`fi_wage'" == "" local fi_wage "ft"
        if !inlist("`fi_wage'", "ft", "prev") {
            display as error "fi_ls_unemp_alt: global ls_ub_lag_wage must be ft or prev (00A_master_conditions_FI.do): ${ls_ub_lag_wage}"
            exit 198
        }
    }
    * FI adaptation (2026-11-17, tiinasav): 00A's ls_ub_member (see the
    * header)
    local fi_mem 0
    if `fi_lag' == 1 & "`fi_kind'" == "full" {
        if !inlist(trim("${ls_ub_member}"), "0", "1") {
            display as error "fi_ls_unemp_alt: global ls_ub_member must be 0 or 1 (00A_master_conditions_FI.do): ${ls_ub_member}"
            exit 198
        }
        local fi_mem = ${ls_ub_member}
    }
    * the year's rules (00A: <name>_YYYY of policy_year's year)
    fi_ls_ub_year ls_ub_qpermin ls_ub_qpertot ls_ub_wait_days ls_ub_days_in_m ls_ub_karenssi_days
    local yr "`r(year)'"
    local fi_vars "lhw liwmy lunmy bunmy liwwh yem yempv bunct bunnc bunmt bunctmy bunncmy bunmtmy temp_idorigperson2 temp_singles temp_couples temp_choice temp_em temp_se"
    if `fi_lag' == 1 local fi_vars "`fi_vars' temp_l1_emp deh dgn ${ls_em_region_var}"
    if "`fi_wage'" == "prev" local fi_vars "`fi_vars' temp_l1_wage"
    if `fi_mem' == 1 local fi_vars "`fi_vars' dag"
    local fi_miss ""
    foreach v of local fi_vars {
        capture confirm variable `v'
        if _rc != 0 local fi_miss "`fi_miss' `v'"
    }
    if "`fi_miss'" != "" {
        display as error "fi_ls_unemp_alt: variable(s) not in the data:`fi_miss'."
        if `fi_lag' == 1 display as error "(temp_l1_emp comes from add_original_SILC_vars.do through temp_dhe.dta: rerun FI master-elast.do from the start.)"
        exit 111
    }
    capture drop temp_ub_*
    * months of receipt of a new unemployed person (rules 3 and 4)
    * FI adaptation (2026-10-16, tiinasav): less the karenssi too (user
    * decision 2026-10-16) - the choice of 0 hours is taken as resigning
    * without a valid reason; calendar days, so x 12 / 365
    local fi_newmy = 12 - ${ls_ub_wait_days_`yr'} / ${ls_ub_days_in_m_`yr'} - ${ls_ub_karenssi_days_`yr'} * 12 / 365
    * double storage: the months can become fractions (scaled to 12)
    foreach v in bunct bunnc bunmt bunctmy bunncmy bunmtmy lunmy bunmy liwmy yempv {
        quietly recast double `v'
    }

    * person-level indicators from the input data (the same in every row)
    quietly gen byte temp_ub_flex = (temp_singles == 1 | temp_couples == 1)
    foreach c in bunct bunnc bunmt {
        quietly egen byte temp_ub_obs_`c' = max(`c' > 0 & !missing(`c') & `c'my > 0 & !missing(`c'my)), by(temp_idorigperson2)
        quietly egen double temp_ub_my_`c' = max(cond(`c' > 0 & !missing(`c') & `c'my > 0 & !missing(`c'my), `c'my, 0)), by(temp_idorigperson2)
    }
    quietly gen byte temp_ub_obs_rec = (temp_ub_obs_bunct | temp_ub_obs_bunnc | temp_ub_obs_bunmt)
    quietly egen byte temp_ub_obs_em = max(temp_em == 1), by(temp_idorigperson2)
    quietly egen double temp_ub_yem_obs = max(cond(temp_choice == 1, yem, .)), by(temp_idorigperson2)
    * work condition, EUROMOD FI's own formula (bunct_fi function 8), on the
    * observed liwmy; liwwh is in years since script 1's "liwwh / 12"
    quietly gen double temp_ub_wc = min(liwmy * ${ls_ub_qpertot_`yr'} / 12, liwwh * 12) if !missing(liwmy, liwwh)
    quietly gen byte temp_ub_wc_ok = (temp_ub_wc >= ${ls_ub_qpermin_`yr'} & !missing(temp_ub_wc))

    * the rule of each row
    quietly gen byte temp_ub_rule = 0
    quietly replace temp_ub_rule = 1 if temp_ub_flex & lhw > 0 & !missing(lhw)
    quietly replace temp_ub_rule = 2 if temp_ub_flex & lhw == 0 & temp_ub_obs_rec & `fi_lag' == 0
    quietly replace temp_ub_rule = 3 if temp_ub_flex & lhw == 0 & !temp_ub_obs_rec & temp_ub_obs_em & temp_ub_wc_ok & `fi_emp' == 1 & `fi_lag' == 0
    quietly replace temp_ub_rule = 4 if temp_ub_flex & lhw == 0 & !temp_ub_obs_rec & temp_ub_obs_em & !temp_ub_wc_ok & `fi_emp' == 1 & `fi_lag' == 0
    * FI adaptation (2026-10-16, tiinasav): rules 5 and 6 (ls_ub_elig_lag 1),
    * the previous wave's status, drawn where it is missing (see the header)
    quietly gen byte temp_ub_prev = .
    quietly gen byte temp_ub_prev_imp = 0
    local n_known 0
    local n_imp 0
    if `fi_lag' == 1 {
        tempvar ptag p u ord pv pi
        quietly egen byte `ptag' = tag(temp_idorigperson2) if temp_ub_flex
        quietly replace `ptag' = 0 if missing(`ptag')
        quietly replace temp_ub_prev = temp_l1_emp if inlist(temp_l1_emp, 0, 1)
        quietly gen byte temp_ub_edu = cond(deh <= 2, 1, cond(deh <= 4, 2, 3)) if !missing(deh)
        quietly count if `ptag' == 1 & !missing(temp_ub_prev)
        local n_known = r(N)
        quietly count if `ptag' == 1 & missing(temp_ub_prev)
        local n_imp = r(N)
        if `n_known' == 0 {
            display as error "fi_ls_unemp_alt: no flexible person has the previous wave's status (temp_l1_emp) - check add_original_SILC_vars.do."
            exit 459
        }
        if `n_imp' > 0 {
            display as text _n "fi_ls_unemp_alt: previous wave's status missing for `n_imp' of `=`n_known' + `n_imp'' flexible persons - drawn from this logit (persons with a known status):"
            capture noisily logit temp_ub_prev i.temp_ub_edu i.${ls_em_region_var} i.dgn if `ptag' == 1
            if _rc != 0 {
                display as error "fi_ls_unemp_alt: the logit for the previous wave's status failed (rc " _rc ")."
                exit 459
            }
            quietly predict double `p' if `ptag' == 1 & missing(temp_ub_prev), pr
            quietly summarize temp_ub_prev if `ptag' == 1, meanonly
            quietly replace `p' = r(mean) if `ptag' == 1 & missing(temp_ub_prev) & missing(`p')
            * the draw in person-id order, whatever the order of the data;
            * the random number state is restored so later draws are as
            * without this block
            quietly gen long `ord' = _n
            gsort -`ptag' temp_idorigperson2
            local fi_rng = c(rngstate)
            set seed ${ls_seed}
            quietly gen double `u' = runiform() if `ptag' == 1 & missing(temp_ub_prev)
            set rngstate `fi_rng'
            sort `ord'
            quietly replace temp_ub_prev_imp = 1 if `ptag' == 1 & missing(temp_ub_prev)
            quietly replace temp_ub_prev = (`u' < `p') if `ptag' == 1 & missing(temp_ub_prev)
        }
        quietly egen byte `pv' = max(cond(`ptag' == 1, temp_ub_prev, .)), by(temp_idorigperson2)
        quietly egen byte `pi' = max(cond(`ptag' == 1, temp_ub_prev_imp, .)), by(temp_idorigperson2)
        quietly replace temp_ub_prev = `pv'
        quietly replace temp_ub_prev_imp = `pi' if !missing(`pi')
        quietly replace temp_ub_rule = 5 if temp_ub_flex & lhw == 0 & temp_ub_prev == 1
        quietly replace temp_ub_rule = 6 if temp_ub_flex & lhw == 0 & temp_ub_prev == 0
        * FI adaptation (2026-11-10, tiinasav): ls_ub_lag_wc 1 - rule 5
        * only with the work condition, else rule 7
        local n_wcfail 0
        if `fi_wc' == 1 {
            quietly count if `ptag' == 1 & temp_ub_prev == 1 & !temp_ub_wc_ok
            local n_wcfail = r(N)
            quietly replace temp_ub_rule = 7 if temp_ub_rule == 5 & !temp_ub_wc_ok
        }
        * FI adaptation (2026-11-06, tiinasav): ls_ub_lag_kind (see above)
        if "`fi_kind'" == "basic" quietly replace temp_ub_rule = 7 if temp_ub_rule == 5
        if "`fi_kind'" == "none" quietly replace temp_ub_rule = 8 if inlist(temp_ub_rule, 5, 6)
    }
    * FI adaptation (2026-11-17, tiinasav): fund membership in rule 5
    * (ls_ub_member 1, see the header); the draw as the previous wave's
    * status above, with seed ls_seed + 1 so that the two draws are not the
    * same numbers, and the random number state restored
    quietly gen byte temp_ub_member = .
    quietly gen byte temp_ub_mem_obs = .
    if `fi_mem' == 1 {
        tempvar mt mp mu mord mm mmx
        quietly egen byte `mt' = tag(temp_idorigperson2) if temp_ub_flex
        quietly replace `mt' = 0 if missing(`mt')
        quietly replace temp_ub_mem_obs = cond(temp_ub_obs_bunct, 1, cond(temp_ub_obs_bunnc, 0, .))
        * the regressors, person level: age group, education (temp_ub_edu,
        * above) and the previous wave's monthly wage
        quietly gen byte temp_ub_m_age = cond(dag < 25, 1, cond(dag < 35, 2, cond(dag < 45, 3, cond(dag < 55, 4, 5)))) if !missing(dag)
        capture confirm variable temp_l1_wage
        if _rc == 0 quietly egen double temp_ub_m_wl = max(temp_l1_wage), by(temp_idorigperson2)
        else quietly gen double temp_ub_m_wl = .
        quietly summarize temp_ub_mem_obs if `mt' == 1, meanonly
        local mbar = r(mean)
        local n_own = r(N)
        if `n_own' == 0 & `"`memadd'"' == "" {
            display as error "fi_ls_unemp_alt: ls_ub_member 1, but no flexible person in this data is observed with the earnings-related or basic allowance - nothing to estimate membership from. Set ls_ub_member 0 in 00A_master_conditions_FI.do or check bunct, bunnc and their months."
            exit 459
        }
        * FI adaptation (2026-11-17, tiinasav): the estimation data - this
        * data's observed recipients with age and education known; memsave()
        * saves them (script 1, standard chain) and memadd() adds the saved
        * ones (adult children 1), so that the adult children's model is
        * estimated on the recipients of both chains (user decision
        * 2026-11-17: alone it had 110 recipients, and logit dropped 35 of
        * them for perfect prediction - arkisto/do-files_FI/diagnostics/ls_ub_member_test_FI.do).
        * The wage quartile cut points come from the estimation data.
        preserve
        quietly keep if `mt' == 1 & !missing(temp_ub_mem_obs, temp_ub_m_age, temp_ub_edu)
        keep temp_ub_mem_obs temp_ub_m_age temp_ub_edu temp_ub_m_wl
        local n_this = _N
        if `"`memsave'"' != "" {
            fi_save `"`memsave'"', replace
            display as text "fi_ls_unemp_alt: the `n_this' observed recipients of the membership model saved for the adult children chain: `memsave'"
        }
        local n_add 0
        if `"`memadd'"' != "" {
            capture confirm file `"`memadd'"'
            if _rc != 0 {
                display as error "fi_ls_unemp_alt: memadd() file not found: `memadd' - script 1 of the standard chain saves it (memsave) with ls_ub_member 1; run it first for this variant."
                exit 601
            }
            quietly append using `"`memadd'"'
            local n_add = _N - `n_this'
        }
        local n_mem_est = _N
        local mx "i.temp_ub_m_age i.temp_ub_edu"
        local mxd "age group (under 25, 25-34, 35-44, 45-54, 55+), education (deh 0-2, 3-4, 5+)"
        local mwq 0
        quietly count if temp_ub_m_wl > 0 & !missing(temp_ub_m_wl)
        if r(N) >= 20 {
            quietly _pctile temp_ub_m_wl if temp_ub_m_wl > 0 & !missing(temp_ub_m_wl), percentiles(25 50 75)
            local q1 = r(r1)
            local q2 = r(r2)
            local q3 = r(r3)
            local mwq 1
            quietly gen byte temp_ub_m_wq = cond(missing(temp_ub_m_wl) | temp_ub_m_wl <= 0, 0, cond(temp_ub_m_wl <= `q1', 1, cond(temp_ub_m_wl <= `q2', 2, cond(temp_ub_m_wl <= `q3', 3, 4))))
            local mx "`mx' i.temp_ub_m_wq"
            local mxd = "`mxd', previous wave's wage quartile (0 = none; cut points " + strtrim(string(`q1', "%9.0f")) + " / " + strtrim(string(`q2', "%9.0f")) + " / " + strtrim(string(`q3', "%9.0f")) + " EUR a month)"
        }
        quietly summarize temp_ub_mem_obs, meanonly
        display as text _n "fi_ls_unemp_alt: fund membership (ls_ub_member 1) - logit among `n_mem_est' observed recipients (this data `n_this', added `n_add'): the earnings-related allowance = member (share " %5.3f r(mean) "), the basic allowance = not a member; regressors: `mxd'."
        * a failed logit (e.g. a small sample in which everyone is a
        * member) falls back to the share of members for everyone drawn
        capture noisily logit temp_ub_mem_obs `mx'
        local mrc = _rc
        if `mrc' == 0 estimates store fi_ub_mem
        restore
        if `mwq' == 1 quietly gen byte temp_ub_m_wq = cond(missing(temp_ub_m_wl) | temp_ub_m_wl <= 0, 0, cond(temp_ub_m_wl <= `q1', 1, cond(temp_ub_m_wl <= `q2', 2, cond(temp_ub_m_wl <= `q3', 3, 4))))
        if `mrc' == 0 {
            quietly estimates restore fi_ub_mem
            quietly predict double `mp' if `mt' == 1, pr
            estimates drop fi_ub_mem
        }
        else {
            display as text "fi_ls_unemp_alt: the logit of fund membership failed (rc `mrc') - the drawn get this data's observed share of members, " %5.3f `mbar' "."
            quietly gen double `mp' = .
        }
        * a missing prediction (age or education missing, or a cell the
        * logit dropped): this data's observed share
        if `n_own' == 0 {
            quietly summarize `mp' if `mt' == 1, meanonly
            local mbar = r(mean)
        }
        quietly replace `mp' = `mbar' if `mt' == 1 & missing(`mp')
        quietly gen long `mord' = _n
        gsort -`mt' temp_idorigperson2
        local fi_rng = c(rngstate)
        set seed `=${ls_seed} + 1'
        quietly gen double `mu' = runiform() if `mt' == 1
        set rngstate `fi_rng'
        sort `mord'
        quietly gen byte `mm' = cond(!missing(temp_ub_mem_obs), temp_ub_mem_obs, (`mu' < `mp')) if `mt' == 1
        quietly egen byte `mmx' = max(`mm'), by(temp_idorigperson2)
        quietly replace temp_ub_member = `mmx'
        quietly replace temp_ub_rule = 9 if temp_ub_rule == 5 & temp_ub_member == 0
        * the persons of rule 5 (or 9) by the source of their membership
        tempvar r59
        quietly egen byte `r59' = max(inlist(temp_ub_rule, 5, 9)), by(temp_idorigperson2)
        display as text "Persons employed last wave with the work condition (rules 5 and 9) by membership (temp_ub_member) and its source (temp_ub_mem_obs: 1 / 0 observed, . drawn):"
        tab temp_ub_member temp_ub_mem_obs if `mt' == 1 & `r59' == 1, missing
        quietly summarize `mp' if `mt' == 1 & `r59' == 1 & missing(temp_ub_mem_obs)
        display as text "Mean predicted membership of the drawn: " %5.3f r(mean) " (" r(N) " persons)."
    }
    label define fi_ub_rule 0 "0 unchanged" 1 "1 hours > 0: no benefit" 2 "2 0 h: observed recipient, 12 months" ///
        3 "3 0 h: employee, earnings-related allowance" 4 "4 0 h: employee, labour market subsidy" ///
        5 "5 0 h: employed last wave, earnings-related allowance" 6 "6 0 h: not employed last wave, labour market subsidy" ///
        7 "7 0 h: employed last wave, labour market subsidy" 8 "8 0 h: no unemployment benefit" ///
        9 "9 0 h: employed last wave, basic allowance (not a fund member)", replace
    label values temp_ub_rule fi_ub_rule

    * months at 0 hours of the observed recipients (rule 2): a = observed
    * months of the earnings-related and basic allowance
    quietly gen double temp_ub_a = temp_ub_my_bunct + temp_ub_my_bunnc
    quietly gen double temp_ub_new_bunct = 0
    quietly gen double temp_ub_new_bunnc = 0
    quietly gen double temp_ub_new_bunmt = 0
    * only the labour market subsidy
    quietly replace temp_ub_new_bunmt = 12 if temp_ub_a == 0 & temp_ub_obs_bunmt
    * allowance and subsidy, allowance months under 12: the allowance ended
    * at its maximum duration - its observed months, the subsidy the rest
    quietly replace temp_ub_new_bunct = temp_ub_my_bunct if temp_ub_a > 0 & temp_ub_a < 12 & temp_ub_obs_bunmt
    quietly replace temp_ub_new_bunnc = temp_ub_my_bunnc if temp_ub_a > 0 & temp_ub_a < 12 & temp_ub_obs_bunmt
    quietly replace temp_ub_new_bunmt = 12 - temp_ub_a if temp_ub_a > 0 & temp_ub_a < 12 & temp_ub_obs_bunmt
    * otherwise the allowance months scaled to 12 in proportion
    quietly replace temp_ub_new_bunct = temp_ub_my_bunct * 12 / temp_ub_a if temp_ub_a > 0 & (temp_ub_a >= 12 | !temp_ub_obs_bunmt)
    quietly replace temp_ub_new_bunnc = temp_ub_my_bunnc * 12 / temp_ub_a if temp_ub_a > 0 & (temp_ub_a >= 12 | !temp_ub_obs_bunmt)

    * log before the changes
    tempvar tag
    quietly egen byte `tag' = tag(temp_idorigperson2)
    display as text _n "fi_ls_unemp_alt: unemployment benefits by hours alternative (ls_unemp_alt = ${ls_unemp_alt}, ls_ub_employed = `fi_emp', rules of `yr')"
    display as text "Rows (hours alternatives) by rule:"
    tab temp_ub_rule, missing
    quietly count if `tag' & temp_ub_flex
    local n_flex = r(N)
    quietly count if `tag' & temp_ub_flex & temp_ub_obs_rec
    local n_rec = r(N)
    quietly count if `tag' & temp_ub_flex & !temp_ub_obs_rec & temp_ub_obs_em & temp_ub_wc_ok
    local n_ct = r(N)
    quietly count if `tag' & temp_ub_flex & !temp_ub_obs_rec & temp_ub_obs_em & !temp_ub_wc_ok
    local n_mt = r(N)
    if `fi_lag' == 0 display as text "Flexible persons: `n_flex'; at 0 hours: observed recipients `n_rec', employees with the earnings-related allowance `n_ct', with the labour market subsidy `n_mt' (" %5.2f `fi_newmy' " months of receipt)."
    if `fi_lag' == 1 {
        quietly count if `tag' & temp_ub_flex & temp_ub_prev == 1
        local n_p5 = r(N)
        quietly count if `tag' & temp_ub_flex & temp_ub_prev == 0
        local n_p6 = r(N)
        * FI adaptation (2026-11-09, tiinasav): the line follows
        * ls_ub_lag_kind (with basic / none it showed the rules of full)
        * FI adaptation (2026-11-17, tiinasav): with ls_ub_member 1 the
        * employed last wave who are not fund members (rule 9) named too
        local n_r9 0
        if `fi_mem' == 1 {
            tempvar r9p
            quietly egen byte `r9p' = max(temp_ub_rule == 9), by(temp_idorigperson2)
            quietly count if `tag' & temp_ub_flex & `r9p' == 1
            local n_r9 = r(N)
        }
        if "`fi_kind'" == "full" & `fi_mem' == 0 display as text "ls_ub_elig_lag = 1, ls_ub_lag_kind = full - flexible persons: `n_flex'; previous wave known `n_known', drawn `n_imp'. At 0 hours: the earnings-related allowance (employed last wave, " %5.2f `fi_newmy' " months) `n_p5', the labour market subsidy (12 months) `n_p6'."
        if "`fi_kind'" == "full" & `fi_mem' == 1 display as text "ls_ub_elig_lag = 1, ls_ub_lag_kind = full - flexible persons: `n_flex'; previous wave known `n_known', drawn `n_imp'. At 0 hours: employed last wave `n_p5' (" %5.2f `fi_newmy' " months; the earnings-related allowance as fund members, the basic allowance as `n_r9' non-members, rule 9), the labour market subsidy (12 months) `n_p6'."
        * FI adaptation (2026-11-10, tiinasav): ls_ub_lag_wc
        if "`fi_kind'" == "full" & `fi_wc' == 1 display as text "ls_ub_lag_wc = 1: of the `n_p5' employed last wave, `n_wcfail' fail the work condition (observed liwmy, liwwh) and get the labour market subsidy for " %5.2f `fi_newmy' " months (rule 7) instead."
        if "`fi_kind'" == "full" & `fi_wc' == 0 & `fi_mem' == 0 display as text "ls_ub_lag_wc = 0: employment in the previous wave counts as the work condition - every person employed last wave gets the earnings-related allowance."
        if "`fi_kind'" == "full" & `fi_wc' == 0 & `fi_mem' == 1 display as text "ls_ub_lag_wc = 0: employment in the previous wave counts as the work condition - every person employed last wave gets the earnings-related allowance if a fund member, else the basic allowance (ls_ub_member 1)."
        if "`fi_kind'" == "basic" display as text "ls_ub_elig_lag = 1, ls_ub_lag_kind = basic - flexible persons: `n_flex'; previous wave known `n_known', drawn `n_imp'. At 0 hours the labour market subsidy for everyone: employed last wave `n_p5' (" %5.2f `fi_newmy' " months), the others `n_p6' (12 months)."
        if "`fi_kind'" == "none" display as text "ls_ub_elig_lag = 1, ls_ub_lag_kind = none - flexible persons: `n_flex'; previous wave known `n_known', drawn `n_imp'. No unemployment benefit at 0 hours (employed last wave `n_p5', the others `n_p6')."
        display as text "Previous wave's status by source (persons; temp_ub_prev_imp 1 = drawn) and by the observed situation (observed recipient, observed employee):"
        tab temp_ub_prev temp_ub_prev_imp if `tag' & temp_ub_flex, missing
        tab temp_ub_prev temp_ub_obs_rec if `tag' & temp_ub_flex, missing
        tab temp_ub_prev temp_ub_obs_em if `tag' & temp_ub_flex, missing
    }
    quietly count if `tag' & temp_ub_flex & temp_ub_obs_rec & temp_ub_a > 0 & temp_ub_a < 12 & temp_ub_obs_bunmt
    display as text "Observed recipients with an allowance and the labour market subsidy (allowance months kept, subsidy for the rest): " r(N)
    quietly count if `tag' & temp_ub_flex & temp_ub_obs_rec & temp_ub_a >= 12
    display as text "Observed recipients with 12 or more months of the earnings-related or basic allowance (maximum duration across years ignored): " r(N)
    quietly count if `tag' & temp_ub_flex & !temp_ub_obs_rec & temp_ub_obs_em & missing(temp_ub_wc)
    if r(N) > 0 display as text "Employees without liwmy or liwwh (work condition not met, labour market subsidy): " r(N)
    quietly count if `tag' & temp_ub_flex & !temp_ub_obs_rec & temp_ub_obs_em & temp_ub_wc_ok & (temp_ub_yem_obs <= 0 | missing(temp_ub_yem_obs))
    if r(N) > 0 display as text "Employees with the earnings-related allowance but no earnings in the observed hours alternative (basis 0): " r(N)
    foreach c in bunct bunnc bunmt {
        quietly count if `tag' & temp_ub_flex & `c' > 0 & !missing(`c') & !temp_ub_obs_`c'
        if r(N) > 0 display as text "`c' above 0 without months of receipt (not counted as a recipient): " r(N) " persons"
    }

    * rule 1: hours > 0, in work the whole year
    foreach c in bunct bunnc bunmt {
        quietly replace `c' = 0 if temp_ub_rule == 1
        quietly replace `c'my = 0 if temp_ub_rule == 1
    }
    quietly replace lunmy = 0 if temp_ub_rule == 1
    quietly replace bunmy = 0 if temp_ub_rule == 1
    quietly replace liwmy = 12 if temp_ub_rule == 1
    * rule 2: 0 hours, observed recipient
    foreach c in bunct bunnc bunmt {
        quietly replace `c'my = temp_ub_new_`c' if temp_ub_rule == 2
        quietly replace `c' = ${ls_ub_flag_eur} if temp_ub_rule == 2 & `c'my > 0 & (`c' <= 0 | missing(`c'))
        quietly replace `c' = 0 if temp_ub_rule == 2 & `c'my == 0
    }
    * rules 3 and 4: 0 hours, employee without a benefit
    foreach c in bunct bunnc bunmt {
        quietly replace `c' = 0 if inlist(temp_ub_rule, 3, 4)
        quietly replace `c'my = 0 if inlist(temp_ub_rule, 3, 4)
    }
    quietly replace bunct = ${ls_ub_flag_eur} if temp_ub_rule == 3
    quietly replace bunctmy = `fi_newmy' if temp_ub_rule == 3
    * FI adaptation (2026-10-15, tiinasav): the wage basis on every row of
    * the person, not only the 0-hour rows - EUROMOD computes the
    * earnings-related allowance of the part-time rows (ls_unemp_alt 2,
    * fi_ls_unemp_adj.ado) from the row's own yempv. With it on the 0-hour
    * rows only, the part-time rows of these employees got the allowance
    * from the input data's yempv (the basic amount), about 500 instead of
    * about 1,300 EUR a month (ls_unemp_ben_by_alt_FI.do, 2026-10-15:
    * group 1 at 17 h, ratio 0.27 instead of about 0.68).
    tempvar p3
    quietly egen byte `p3' = max(temp_ub_rule == 3), by(temp_idorigperson2)
    quietly replace yempv = max(temp_ub_yem_obs, 0) if `p3' & !missing(temp_ub_yem_obs)
    quietly replace bunmt = ${ls_ub_flag_eur} if temp_ub_rule == 4
    quietly replace bunmtmy = `fi_newmy' if temp_ub_rule == 4
    * FI adaptation (2026-10-16, tiinasav): rules 5 and 6 (ls_ub_elig_lag 1)
    * FI adaptation (2026-11-17, tiinasav): + rule 9, the basic allowance
    * for the months of rule 5 (ls_ub_member 1)
    foreach c in bunct bunnc bunmt {
        quietly replace `c' = 0 if inlist(temp_ub_rule, 5, 6, 9)
        quietly replace `c'my = 0 if inlist(temp_ub_rule, 5, 6, 9)
    }
    quietly replace bunct = ${ls_ub_flag_eur} if temp_ub_rule == 5
    quietly replace bunctmy = `fi_newmy' if temp_ub_rule == 5
    quietly replace bunnc = ${ls_ub_flag_eur} if temp_ub_rule == 9
    quietly replace bunncmy = `fi_newmy' if temp_ub_rule == 9
    quietly replace bunmt = ${ls_ub_flag_eur} if temp_ub_rule == 6
    quietly replace bunmtmy = 12 if temp_ub_rule == 6
    if `fi_lag' == 1 {
        * wage basis: own earnings in the full-time alternative (bracket 2),
        * on every row of the person (the part-time rows' adjusted allowance
        * uses it too, as for rule 3 above)
        tempvar p5 yft
        quietly egen byte `p5' = max(temp_ub_rule == 5), by(temp_idorigperson2)
        quietly egen double `yft' = max(cond(lhw == cond(dgn == 0, ${lhw_rep_2_0}, ${lhw_rep_2_1}), yem, .)), by(temp_idorigperson2)
        if "`fi_wage'" == "ft" {
            quietly replace yempv = max(`yft', 0) if `p5' & !missing(`yft')
            quietly count if `p5' & `tag' & (missing(`yft') | `yft' <= 0)
            if r(N) > 0 display as text "Rule 5 persons without earnings in the full-time alternative (wage basis 0): " r(N)
        }
        * FI adaptation (2026-11-11, tiinasav): ls_ub_lag_wage prev - the
        * previous wave's monthly wage, else the full-time earnings scaled to
        * the previous year by the earnings level index (user decision
        * 2026-11-11)
        else {
            local yp = `yr' - 1
            if "${ati_`yp'}" == "" | "${ati_`yr'}" == "" {
                display as error "fi_ls_unemp_alt: ls_ub_lag_wage prev needs 00A's earnings level index ati_`yp' and ati_`yr' (StatFin 14uu)."
                exit 198
            }
            local fi_atif = ${ati_`yp'} / ${ati_`yr'}
            tempvar wl
            quietly egen double `wl' = max(temp_l1_wage), by(temp_idorigperson2)
            quietly replace yempv = `wl' if `p5' & !missing(`wl') & `wl' > 0
            quietly replace yempv = max(`yft', 0) * `fi_atif' if `p5' & (missing(`wl') | `wl' <= 0) & !missing(`yft')
            quietly count if `p5' & `tag' & !missing(`wl') & `wl' > 0
            local n_wprev = r(N)
            quietly count if `p5' & `tag' & (missing(`wl') | `wl' <= 0)
            local n_wft = r(N)
            display as text "ls_ub_lag_wage = prev: rule 5 wage basis from the previous wave's monthly wage for `n_wprev' persons, from the full-time earnings x ati_`yp'/ati_`yr' (" %6.4f `fi_atif' ") for `n_wft'."
            quietly count if `p5' & `tag' & (missing(`wl') | `wl' <= 0) & (missing(`yft') | `yft' <= 0)
            if r(N) > 0 display as text "Rule 5 persons with neither (wage basis left as in the input data): " r(N)
        }
    }
    * FI adaptation (2026-11-06, tiinasav): rules 7 and 8 (ls_ub_lag_kind
    * basic / none): rule 7 the labour market subsidy for the months of rule
    * 5 (waiting period and karenssi: 0 hours taken as resigning); rule 8 no
    * unemployment benefit, out of work the whole year
    foreach c in bunct bunnc bunmt {
        quietly replace `c' = 0 if inlist(temp_ub_rule, 7, 8)
        quietly replace `c'my = 0 if inlist(temp_ub_rule, 7, 8)
    }
    quietly replace bunmt = ${ls_ub_flag_eur} if temp_ub_rule == 7
    quietly replace bunmtmy = `fi_newmy' if temp_ub_rule == 7
    quietly replace bunmy = 0 if temp_ub_rule == 8
    quietly replace lunmy = 12 if temp_ub_rule == 8
    quietly replace liwmy = 0 if temp_ub_rule == 8
    foreach r in 2 3 4 5 6 7 9 {
        quietly replace lunmy = 12 if temp_ub_rule == `r'
        quietly replace bunmy = 12 if temp_ub_rule == `r'
        quietly replace liwmy = 0 if temp_ub_rule == `r'
    }

    * checks
    quietly count if temp_ub_rule == 1 & (bunct != 0 | bunnc != 0 | bunmt != 0)
    if r(N) > 0 {
        display as error "fi_ls_unemp_alt: " r(N) " rows with hours > 0 still have an unemployment benefit."
        exit 459
    }
    tempvar mysum
    quietly gen double `mysum' = bunctmy + bunncmy + bunmtmy if inlist(temp_ub_rule, 2, 3, 4, 5, 6, 7, 8, 9)
    quietly count if (inlist(temp_ub_rule, 2, 6) & abs(`mysum' - 12) > 0.001) | (inlist(temp_ub_rule, 3, 4, 5, 7, 9) & abs(`mysum' - `fi_newmy') > 0.001) | (temp_ub_rule == 8 & abs(`mysum') > 0.001)
    if r(N) > 0 {
        display as error "fi_ls_unemp_alt: " r(N) " rows at 0 hours whose months of receipt do not add up to 12 (rules 2 and 6), to `fi_newmy' (rules 3-5, 7 and 9) or to 0 (rule 8)."
        exit 459
    }
    quietly count if temp_ub_rule == 8 & (bunct != 0 | bunnc != 0 | bunmt != 0)
    if r(N) > 0 {
        display as error "fi_ls_unemp_alt: " r(N) " rows of rule 8 still have an unemployment benefit."
        exit 459
    }
    quietly count if inlist(temp_ub_rule, 2, 3, 4, 5, 6, 7, 8, 9)
    if r(N) > 0 {
        display as text "Months of receipt at 0 hours, rows of rules 2-9 (mean; ls_ub_lag_kind = `fi_kind'):"
        tabstat bunctmy bunncmy bunmtmy if inlist(temp_ub_rule, 2, 3, 4, 5, 6, 7, 8, 9), by(temp_ub_rule) statistics(n mean) format(%5.2f) nototal
    }
    drop temp_ub_a temp_ub_new_bunct temp_ub_new_bunnc temp_ub_new_bunmt
end
