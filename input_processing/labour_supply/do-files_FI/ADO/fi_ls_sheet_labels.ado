*! fi_ls_sheet_labels - the REGRESSOR rows and covariance headers of one sheet
* FI adaptation (2026-12-01, tiinasav): no PL counterpart. PL's scripts 4a-4d
* write each sheet's row names (column A) and covariance headers (row 1)
* cell by cell, for a fixed list of regressors. With 00A's ls_child_terms = 1
* the models get extra regressors in the middle of e(b) (after the 40+ hours
* terms), so the whole list is written again here, in e(b)'s order:
* A1 = REGRESSOR, A2... = the names; B1 = COEFFICIENT, C1... = the names.
* The sheet is the one of the active putexcel set; the cells PL's code wrote
* before are overwritten (the new list is longer, and the master creates the
* workbook anew each run).
* Usage: fi_ls_sheet_labels "<name1> <name2> ..."
program define fi_ls_sheet_labels
    version 14
    * 2026-12-02: the values in parentheses - under version 14 putexcel
    * stops with 'expression "REGRESSOR" must be enclosed in ()' (run B of
    * 2026-12-01, in 4c: the first run with ls_child_terms = 1). PL's master
    * writes its cells the same way (putexcel A1 = ("Description:")).
    args names
    if `"`names'"' == "" {
        display as error "fi_ls_sheet_labels: no names given."
        exit 198
    }
    * 2026-12-02: the caller's r() is kept. 4a and 4c read asclogit's
    * r(table) right after this program (matrix results = r(table)), but
    * fi_excelcol is r-class and replaced r() (run B of 2026-12-01 stopped
    * in 4c with a conformability error on results[1..6,1...]).
    tempname fi_rhold
    _return hold `fi_rhold'
    quietly putexcel A1 = ("REGRESSOR")
    quietly putexcel B1 = ("COEFFICIENT")
    local i 0
    foreach n of local names {
        local ++i
        local r = `i' + 1
        fi_excelcol `=`i' + 2'
        local c "`r(column)'"
        quietly putexcel A`r' = ("`n'")
        quietly putexcel `c'1 = ("`n'")
    }
    _return restore `fi_rhold'
    display as text "fi_ls_sheet_labels: `i' REGRESSOR rows and covariance headers written."
end
