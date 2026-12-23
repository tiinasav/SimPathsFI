*! fi_yse_parts - each hours alternative's self-employment income into EUROMOD FI's parts of yse
* FI adaptation (2026-10-13, tiinasav): FI version of PL's split of yse into
* its components (PL: yseag / ysebs in scripts 1 and adult children 1, the
* block "VERY IMPORTANT: PL model does not use yem and yse as other models
* do ... otherwise there will be no differences in earnings by
* alternatives"). The FI adaptation of 2026-09-28 removed that split on the
* assumption that EUROMOD FI reads yse itself. It does not: in EUROMOD FI's
* output yse equals the sum of its parts (00A's ls_yse_parts, yse00 yse01),
* whatever yse the input had, so the self-employed had the same earnings in
* every hours alternative (user decision 2026-10-13: restore PL's split).
*
* Data in memory: one row per hours alternative; yse = that alternative's
* self-employment income (script 1's yivwg x hours, or 0), the parts = the
* person's observed values. The parts' observed values are kept once as
* temp_<part> (PL: temp_yseag / temp_ysebs), so a second call - script 1's
* wage2 block, which reloads individuals.dta - splits by the observed
* shares again. Each alternative's yse goes into the parts in the person's
* observed proportions. PL's rule moves yse into the one part the person
* had and sets both to 0 when the person had both; the proportional split
* gives the same result for one part and keeps the self-employment income
* of those with both (in EUROMOD FI's data common, e.g. yse00 1,606 and
* yse01 1,112). A row with self-employment income but no observed parts
* gets it all in the first part listed in ls_yse_parts. yse itself is left
* as it is (the sum of the parts after the split). Lives in do-files_FI/ADO/
* like the other fi_ programs, because PL's scripts start with `clear all'.
* Usage: fi_yse_parts
program define fi_yse_parts
    version 14
    local parts "${ls_yse_parts}"
    if "`parts'" == "" {
        display as error "fi_yse_parts: global ls_yse_parts not set - run 00A_master_conditions_FI.do first."
        exit 198
    }
    capture confirm variable yse `parts'
    if _rc != 0 {
        display as error "fi_yse_parts: yse or a part listed in ls_yse_parts (`parts') is not in the data."
        exit 111
    }
    local p1 : word 1 of `parts'
    tempvar den psum
    quietly gen double `den' = 0
    foreach p of local parts {
        capture confirm variable temp_`p'
        if _rc != 0 quietly gen double temp_`p' = `p'
        quietly replace `den' = `den' + temp_`p' if !missing(temp_`p')
    }
    foreach p of local parts {
        quietly replace `p' = cond(`den' != 0, yse * temp_`p' / `den', 0) if !missing(yse)
    }
    quietly count if !missing(yse) & yse != 0 & `den' == 0
    local n_nopart = r(N)
    if `n_nopart' > 0 {
        quietly replace `p1' = yse if !missing(yse) & yse != 0 & `den' == 0
        display as text "fi_yse_parts: `n_nopart' rows with self-employment income but no observed parts - all of it in `p1'."
    }
    quietly gen double `psum' = 0
    foreach p of local parts {
        quietly replace `psum' = `psum' + `p' if !missing(`p')
    }
    quietly count if !missing(yse) & abs(yse - `psum') > 0.01
    if r(N) > 0 {
        display as error "fi_yse_parts: in " r(N) " rows the parts (`parts') do not add up to yse after the split."
        exit 459
    }
    quietly count if !missing(yse) & yse != 0
    local n_se = r(N)
    local n_mix 0
    if `: word count `parts'' > 1 {
        tempvar npos
        quietly gen byte `npos' = 0
        foreach p of local parts {
            quietly replace `npos' = `npos' + (temp_`p' != 0 & !missing(temp_`p'))
        }
        quietly count if !missing(yse) & yse != 0 & `npos' > 1
        local n_mix = r(N)
    }
    display as text "fi_yse_parts: yse split into `parts' in `n_se' rows with self-employment income (`n_mix' of them split over more than one part)."
end
