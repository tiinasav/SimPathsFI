*! fi_excelcol - Excel column letters for a column number (drop-in for excelcol)
* FI adaptation (2026-09-29, tiinasav): no PL counterpart. PL's scripts use
* the community command excelcol (SSC) to turn a column number into Excel
* column letters for putexcel (3 -> C, 27 -> AA). On the FI Linux server
* the SSC-installed excelcol stopped a real run with "ExcelColumn() not
* found" (a Mata function it relies on was not available), so the FI tree
* uses this pure-Stata version instead - no Mata, no SSC package. Same
* interface as excelcol: the letters are returned in r(column).
* Usage: fi_excelcol #   (# = column number, 1 or more)
program define fi_excelcol, rclass
    version 14
    args n
    confirm integer number `n'
    if `n' < 1 {
        display as error "fi_excelcol: column number must be 1 or more (got `n')"
        exit 198
    }
    local letters ""
    local k = `n'
    while `k' > 0 {
        local rem = mod(`k' - 1, 26)
        local letters = char(65 + `rem') + "`letters'"
        local k = floor((`k' - 1) / 26)
    }
    return local column "`letters'"
end
