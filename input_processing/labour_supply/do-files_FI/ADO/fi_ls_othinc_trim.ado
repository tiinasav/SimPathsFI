*! fi_ls_othinc_trim - drop the cases with outlying other market income
* FI adaptation (2026-11-20, tiinasav): no PL counterpart (user decision
* 2026-11-20). 4a-4d call this after their other sample drops. Other market
* income = ils_origy - ils_earns of EUROMOD's output: capital and property
* income, private pensions and transfers - the market income that is not
* earnings and does not depend on the hours. It is the same in every hours
* alternative, so it cancels out of the income term of the utility model,
* but not out of income squared and leisure x income, where a few very
* large amounts can carry the coefficients (11B's income by type graph:
* L1 women with two children, mean other market income about 10,000 EUR a
* month; ls_sim_benefits_by_model_FI.do, run 2026-11-20).
*
* For each case (temp_idorigperson2) the amount is taken in the observed
* alternative (temp_choicehh == 1 of script 1's temp_file), summed over the
* EUROMOD household of that alternative - the household whose income is the
* model's hhcon: in a couple both partners, in L4/L5 the partner who is not
* flexible too, with the flexible person's children. Option own: the
* person's own amount only (4d, whose income is the adult child's own
* ils_dispy). The adult children's copies of their parents (temp_ac_copy)
* never count.
*
* Cut points: 00A's ls_othinc_pctile_low and ls_othinc_pctile_high,
* percentiles weighted by dwt over the cases in memory (one row per case:
* temp_choicehh == 1 and sim_flag 0), within sex with option bysex. A case
* below the low or above the high cut point is dropped with all its rows.
* An empty global = no cut on that side.
*
* The counts and cut points also go to diag_11_ls_drops_FI.dta
* (fi_ls_drop_log.ado, 2026-11-23); label() must then be the script name.
*
* Usage (in $local_data, the 4a-4d estimation data in memory):
*   fi_ls_othinc_trim, output(<EUROMOD output .dta>) tempfile(<temp_file .dta>)
*       label(<4a ...>) [bysex own]
program define fi_ls_othinc_trim
    version 14
    syntax, OUTput(string) TEMPfile(string) LABel(string) [BYSEX OWN]
    local lo "${ls_othinc_pctile_low}"
    local hi "${ls_othinc_pctile_high}"
    if "`lo'`hi'" == "" {
        display as text "`label': other market income not trimmed (ls_othinc_pctile_low and ls_othinc_pctile_high empty)."
        exit
    }
    foreach v in temp_idorigperson2 temp_choicehh dwt dgn {
        capture confirm variable `v'
        if _rc != 0 {
            display as error "fi_ls_othinc_trim (`label'): `v' not in the data in memory."
            exit 111
        }
    }
    foreach f in "`output'" "`tempfile'" {
        capture confirm file "`f'"
        if _rc != 0 {
            display as error "fi_ls_othinc_trim (`label'): `f' not found in `c(pwd)'."
            exit 601
        }
    }
    tempfile oth
    preserve
        quietly use "`output'", clear
        foreach v in idperson idhh ils_origy ils_earns {
            capture confirm variable `v'
            if _rc != 0 {
                display as error "fi_ls_othinc_trim (`label'): `v' not in `output'."
                exit 111
            }
        }
        keep idperson idhh ils_origy ils_earns
        local cpy ""
        quietly describe using "`tempfile'", varlist
        if strpos(" `r(varlist)' ", " temp_ac_copy ") local cpy "temp_ac_copy"
        quietly merge 1:1 idperson using "`tempfile'", keepusing(temp_idorigperson2 temp_choicehh `cpy') keep(match) nogenerate
        quietly gen double fi_oth = cond(missing(ils_origy), 0, ils_origy) - cond(missing(ils_earns), 0, ils_earns)
        if "`cpy'" != "" quietly replace fi_oth = 0 if temp_ac_copy == 1
        if "`own'" == "" {
            quietly bysort idhh: egen double fi_oth_case = total(fi_oth)
        }
        else {
            quietly gen double fi_oth_case = fi_oth
        }
        quietly keep if temp_choicehh == 1
        quietly collapse (max) fi_oth_case, by(temp_idorigperson2)
        quietly save `oth'
    restore
    capture drop fi_oth_case
    quietly merge m:1 temp_idorigperson2 using `oth', keep(master match) nogenerate
    tempvar one grp keep
    local base "temp_choicehh == 1"
    capture confirm variable sim_flag
    if _rc == 0 local base "`base' & sim_flag == 0"
    quietly gen byte `one' = (`base')
    quietly count if `one' & missing(fi_oth_case)
    if r(N) > 0 display as text "`label': other market income not found for " r(N) " cases - kept."
    if "`bysex'" != "" quietly gen byte `grp' = dgn
    else quietly gen byte `grp' = 0
    quietly gen byte `keep' = 1
    quietly levelsof `grp' if `one', local(groups)
    foreach g of local groups {
        local glab = cond("`bysex'" == "", "couples", cond(`g' == 0, "women", "men"))
        local cl .
        local ch .
        if "`lo'" != "" {
            quietly _pctile fi_oth_case [pw = dwt] if `one' & `grp' == `g' & !missing(fi_oth_case), percentiles(`lo')
            local cl = r(r1)
        }
        if "`hi'" != "" {
            quietly _pctile fi_oth_case [pw = dwt] if `one' & `grp' == `g' & !missing(fi_oth_case), percentiles(`hi')
            local ch = r(r1)
        }
        quietly count if `one' & `grp' == `g' & !missing(fi_oth_case)
        local n = r(N)
        quietly count if `one' & `grp' == `g' & !missing(fi_oth_case) & fi_oth_case < `cl' & "`lo'" != ""
        local nl = r(N)
        quietly count if `one' & `grp' == `g' & !missing(fi_oth_case) & fi_oth_case > `ch' & "`hi'" != ""
        local nh = r(N)
        display as text "`label', `glab': other market income (EUR a month) cut points p`lo' " %9.1f `cl' " and p`hi' " %9.1f `ch' "; of `n' cases " `nl' " below and " `nh' " above dropped"
        * FI adaptation (2026-11-23, tiinasav): the counts and cut points to
        * diag_11_ls_drops_FI.dta for the 11B report (fi_ls_drop_log.ado;
        * label() is the script, 4a-4d)
        if "`lo'" != "" fi_ls_drop_log, script("`label'") step("Other market income below p`lo'") order(4) group("`glab'") n(`nl') cut(`cl')
        if "`hi'" != "" fi_ls_drop_log, script("`label'") step("Other market income above p`hi'") order(5) group("`glab'") n(`nh') cut(`ch')
        if "`lo'" != "" quietly replace `keep' = 0 if `grp' == `g' & !missing(fi_oth_case) & fi_oth_case < `cl'
        if "`hi'" != "" quietly replace `keep' = 0 if `grp' == `g' & !missing(fi_oth_case) & fi_oth_case > `ch'
    }
    * the case's whole rows (sim_flag 0); the group of a case is read from
    * its observed row
    tempvar kc
    quietly bysort temp_idorigperson2: egen byte `kc' = min(cond(`one', `keep', .))
    quietly drop if `kc' == 0
    drop fi_oth_case
end
