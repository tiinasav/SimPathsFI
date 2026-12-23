*! fi_graph_save - FUSE read-only-safe drop-in for `graph save'
* FI adaptation (2026-09-30, tiinasav): no PL counterpart - same two-step
* FUSE read-only pattern as fi_save.ado and fi_graph_export.ado (see
* fi_save.ado's own note and CLAUDE.md's "Read-Only-Save Workaround").
* Written after a real run of 4a stopped on "file .../his_hoursfit_0.gph
* is read-only; cannot be modified or erased" at PL's graph save line.
* Without an extension `graph save' writes .gph - the file removed on
* retry follows the same rule.
* Usage: exactly as `graph save' with the file name only (the form PL's
* 4a-4d use) - fi_graph_save "file.gph" [, replace asis]
program define fi_graph_save
    version 14
    syntax anything(name=fname id="filename") [, *]
    local fname `fname'
    capture graph save `"`fname'"', `options'
    if _rc != 0 {
        local target `"`fname'"'
        if !regexm(`"`target'"', "\.gph$") local target `"`target'.gph"'
        shell rm "`target'"
        graph save `"`fname'"', `options'
    }
end
