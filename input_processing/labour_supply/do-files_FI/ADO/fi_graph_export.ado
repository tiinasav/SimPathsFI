*! fi_graph_export - FUSE read-only-safe drop-in for `graph export'
* FI adaptation (2026-09-28, tiinasav): no PL counterpart - same two-step
* FUSE read-only pattern as fi_save.ado (see that file's own note and
* CLAUDE.md's "Read-Only-Save Workaround").
* Usage: exactly as `graph export' - fi_graph_export "file.png" [, as(png) replace ...]
program define fi_graph_export
    version 14
    syntax anything(name=fname id="filename") [, *]
    local fname `fname'
    capture graph export `"`fname'"', `options'
    if _rc != 0 {
        shell rm "`fname'"
        graph export `"`fname'"', `options'
    }
end
