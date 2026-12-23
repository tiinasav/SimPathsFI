*! fi_heckman_diag - sample, category-cell and coefficient checks after heckman
* FI adaptation (2026-09-29, tiinasav): no PL counterpart. Written after a
* debug run's W1 heckman (low-wage women) warned "Convergence not
* achieved in first-step probit" and left the selection constant without
* a standard error. A standalone probit on the same 169 women showed why:
* the reference health category (dhe Poor) had 2 women, both not working
* (quasi-complete separation - the health dummies' and the constant's
* standard errors were about 205), and no woman had low education
* (deh 0-1), so the high-education dummy and its age interaction were
* dropped as collinear. The user asked for these checks in the 11B report
* instead of by hand. Called right after each heckman in script 1, this
* records for that estimation:
*   - the sample: persons meeting the if-condition, persons in e(sample),
*     selected (wage observed) and not selected;
*   - for each variable in cats(): persons per category in e(sample),
*     selected and not selected, flagging a category with nobody or with
*     only one outcome (separation);
*   - every coefficient of the wage, selection and mills equations with
*     its standard error, flagging omitted coefficients and standard
*     errors that are missing or above seflag().
* The rows collect in frames fi_hd_samples, fi_hd_cells and fi_hd_coefs
* (script 1 drops them before its first heckman) and are saved after every
* call into saveto() as diag_11_ls_heckman_samples_FI.dta,
* diag_11_ls_heckman_cells_FI.dta and diag_11_ls_heckman_coefs_FI.dta, so
* a run that stops later still leaves the blocks done so far for
* 11B_reg_labour_supply_summary_FI.do. e(), r() and the data are left as
* they were, so the call can sit between heckman and the lines that read
* its r(table) or run fi_heckman_cols.
* A failure inside the checks is reported but does not stop script 1:
* they only feed the report, and the estimation must go on regardless.
* Usage, right after heckman ..., twostep (one line):
*     fi_heckman_diag if <heckman's own condition>, block(<id>) label(<text>) saveto(<dir>) [cats(<vars>) seflag(#) debug(#)]
* debug() is only stored (the ls_debug_share of the run), for the report.
program define fi_heckman_diag
    version 16
    if "`e(cmd)'" != "heckman" {
        display as error "fi_heckman_diag: needs heckman as the last estimation command (found: `e(cmd)')."
        exit 301
    }
    tempname rhold
    _return hold `rhold'
    capture noisily fi_heckman_diag_run `0'
    local rc = _rc
    _return restore `rhold'
    if `rc' != 0 {
        display as error "fi_heckman_diag: the checks failed with r(`rc') - script 1 continues, but the 11B report misses this block."
    }
end

program define fi_heckman_diag_run
    version 16
    syntax [if], BLOCK(string) LABel(string) SAVEto(string) ///
        [CATs(varlist numeric) SEFlag(real 10) DEBUG(real 1)]
    * drop enclosing quotes, whether or not syntax kept them
    local saveto `saveto'
    local label `label'
    tempname b V
    marksample touse
    tempvar es
    quietly gen byte `es' = e(sample)
    * heckman without a selection depvar: not selected = depvar missing
    local y : word 1 of `e(depvar)'

    * ---- sample ----
    quietly count if `touse'
    local n_filter = r(N)
    quietly count if `es'
    local n_est = r(N)
    quietly count if `es' & !missing(`y')
    local n_sel = r(N)
    local n_nonsel = `n_est' - `n_sel'

    * ---- coefficients ----
    capture frame create fi_hd_coefs str12 block str10 eq str32 regressor double b double se str24 flag
    matrix `b' = e(b)
    matrix `V' = e(V)
    local names : colfullnames `b'
    local k 0
    local n_omit 0
    local n_seflag 0
    local lambda = .
    foreach c of local names {
        local ++k
        local p = strpos("`c'", ":")
        local eq = substr("`c'", 1, `p' - 1)
        local v = substr("`c'", `p' + 1, .)
        local om = (substr("`v'", 1, 2) == "o.")
        if `om' local v = substr("`v'", 3, .)
        local bk = `b'[1, `k']
        local vk = `V'[`k', `k']
        * same rule as fi_heckman_cols: a zero coefficient is an omitted one
        if `bk' == 0 local om 1
        local se = cond(missing(`vk') | `vk' <= 0, ., sqrt(`vk'))
        * 2026-09-29: the first heckman of script 1 (all_F) runs before PL's
        * "version 13" line, all later ones after it, and the report showed
        * no lambda for all_F only - so the mills term is recognised by its
        * name, lambda, whatever its equation is called (a leading "/" on
        * the equation or the name is dropped).
        local eq = subinstr("`eq'", "/", "", .)
        if substr("`v'", 1, 1) == "/" local v = substr("`v'", 2, .)
        local eqlab "wage"
        if strpos("`eq'", "select") local eqlab "selection"
        if strpos("`eq'", "mills") | "`v'" == "lambda" local eqlab "mills"
        local flag ""
        if `om' {
            local flag "omitted"
            local ++n_omit
        }
        else if missing(`se') {
            local flag "SE missing"
            local ++n_seflag
        }
        else if `se' > `seflag' {
            local flag "SE above `seflag'"
            local ++n_seflag
        }
        if "`v'" == "lambda" local lambda = `bk'
        frame post fi_hd_coefs ("`block'") ("`eqlab'") ("`v'") (`b'[1, `k']) (`se') ("`flag'")
    }
    * heckman twostep also keeps lambda as the scalar e(lambda) (missing if
    * not stored, so this only fills a gap)
    if missing(`lambda') local lambda = e(lambda)

    * ---- categories x selected ----
    capture frame create fi_hd_cells str12 block str12 catvar double level str80 level_label long n_sel long n_nonsel str40 flag
    foreach cv of local cats {
        * levels from the whole data, so a category nobody in the sample
        * has (e.g. deh 0-1 among working-age women) still gets a row
        quietly levelsof `cv', local(levs)
        foreach lv of local levs {
            quietly count if `es' & `cv' == `lv' & !missing(`y')
            local c1 = r(N)
            quietly count if `es' & `cv' == `lv' & missing(`y')
            local c0 = r(N)
            local lbl : label (`cv') `lv'
            local flag ""
            if `c1' + `c0' == 0 local flag "nobody in the sample"
            else if `c1' == 0 | `c0' == 0 local flag "one outcome only (separation)"
            frame post fi_hd_cells ("`block'") ("`cv'") (`lv') ("`lbl'") (`c1') (`c0') ("`flag'")
        }
        quietly count if `es' & missing(`cv') & !missing(`y')
        local c1 = r(N)
        quietly count if `es' & missing(`cv') & missing(`y')
        local c0 = r(N)
        if `c1' + `c0' > 0 {
            frame post fi_hd_cells ("`block'") ("`cv'") (.) ("missing") (`c1') (`c0') ("")
        }
    }

    * ---- sample row (after the coefficients, which count n_omit) ----
    capture frame create fi_hd_samples str12 block str120 block_label long n_filter long n_est long n_sel long n_nonsel int n_omit int n_seflag double lambda double seflag double debug_share str11 run_date
    frame post fi_hd_samples ("`block'") (`"`label'"') (`n_filter') (`n_est') (`n_sel') (`n_nonsel') (`n_omit') (`n_seflag') (`lambda') (`seflag') (`debug') ("`c(current_date)'")

    foreach t in samples cells coefs {
        frame fi_hd_`t': fi_save "`saveto'/diag_11_ls_heckman_`t'_FI.dta", replace
    }
end
