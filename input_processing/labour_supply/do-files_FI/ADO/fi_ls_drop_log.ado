*! fi_ls_drop_log - record 4a-4d's sample drops for the 11B report
* FI adaptation (2026-11-23, tiinasav): no PL counterpart (user request
* 2026-11-23: the 11B report shows each model's drops - the self-employed,
* the adult children's les 7, the other market income cut points - with
* the cut points in euros). Writes one row per call to
* $dir_reg_data/diag_11_ls_drops_FI.dta: script (4a-4d), order, step,
* group (women / men / couples), persons (cases) and the cut point.
*
* Usage, with the estimation data in memory (it is not changed):
*   fi_ls_drop_log, script(4a) reset
*       removes the script's rows of an earlier run (call once, first);
*   fi_ls_drop_log [if], script(4a) step("...") order(#) [bysex]
*       counts the cases (temp_choicehh == 1, sim_flag not 1) meeting the
*       condition, by sex with bysex, else all together (4c: couples);
*   fi_ls_drop_log, script(4a) step("...") order(#) group(women) n(#) [cut(#)]
*       writes a count computed by the caller (fi_ls_othinc_trim.ado).
program define fi_ls_drop_log
    version 14
    syntax [if], SCRipt(string) [RESET STep(string) ORDer(integer 0) BYSEX GRoup(string) N(real -1) CUT(real -999999999)]
    if "${dir_reg_data}" == "" {
        display as error "fi_ls_drop_log: global dir_reg_data not set - run 00A_master_conditions_FI.do first."
        exit 198
    }
    local f "${dir_reg_data}/diag_11_ls_drops_FI.dta"
    local cutv = cond(`cut' == -999999999, ., `cut')
    * the counts, before the data in memory is set aside
    local rows 0
    if "`reset'" == "" {
        if `n' >= 0 {
            local rows 1
            local g1 "`group'"
            local n1 = `n'
        }
        else {
            marksample touse, novarlist
            local base "`touse' & temp_choicehh == 1"
            capture confirm variable sim_flag
            if _rc == 0 local base "`base' & sim_flag != 1"
            if "`bysex'" != "" {
                quietly count if `base' & dgn == 0
                local n1 = r(N)
                local g1 "women"
                quietly count if `base' & dgn == 1
                local n2 = r(N)
                local g2 "men"
                local rows 2
            }
            else {
                quietly count if `base'
                local n1 = r(N)
                local g1 "couples"
                local rows 1
            }
        }
    }
    preserve
        capture use "`f'", clear
        if _rc != 0 {
            clear
            gen str4 script = ""
            gen int order = .
            gen str60 step = ""
            gen str8 group = ""
            gen long n = .
            gen double cut = .
            gen str11 run_date = ""
        }
        if "`reset'" != "" {
            quietly drop if script == "`script'"
        }
        else {
            forvalues k = 1/`rows' {
                quietly set obs `=_N + 1'
                quietly replace script = "`script'" in l
                quietly replace order = `order' in l
                quietly replace step = `"`step'"' in l
                quietly replace group = "`g`k''" in l
                quietly replace n = `n`k'' in l
                quietly replace cut = `cutv' in l
                quietly replace run_date = "`c(current_date)'" in l
            }
        }
        fi_save "`f'", replace
    restore
end
