*! fi_export_delimited - FUSE read-only-safe drop-in for `export delimited'
* FI adaptation (2026-09-28, tiinasav): no PL counterpart - same two-step
* FUSE read-only pattern as fi_save.ado (see that file's own note and
* CLAUDE.md's "Read-Only-Save Workaround"). Covers the form PL's own
* labour supply do-files use for every EUROMOD input file: the whole
* dataset, file name first, no varlist:
*     export delimited "file.txt", replace nolabel delim(tab)
* becomes
*     fi_export_delimited "file.txt", replace nolabel delim(tab)
program define fi_export_delimited
    version 14
    syntax anything(name=fname id="filename") [, *]
    local fname `fname'
    capture quietly export delimited using `"`fname'"', `options'
    if _rc != 0 {
        shell rm "`fname'"
        quietly export delimited using `"`fname'"', `options'
    }
end
