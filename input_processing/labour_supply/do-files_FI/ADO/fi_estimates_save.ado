*! fi_estimates_save - FUSE read-only-safe drop-in for `estimates save'
* FI adaptation (2026-09-28, tiinasav): no PL counterpart - same two-step
* FUSE read-only pattern as fi_save.ado (see that file's own note and
* CLAUDE.md's "Read-Only-Save Workaround"). With no extension,
* `estimates save' writes .ster - the file removed on retry follows that.
* Usage: exactly as `estimates save' - fi_estimates_save filename [, replace]
program define fi_estimates_save
    version 14
    syntax anything(name=fname id="filename") [, *]
    local fname `fname'
    capture estimates save `"`fname'"', `options'
    if _rc != 0 {
        local target `"`fname'"'
        if !regexm(`"`target'"', "\.ster$") local target `"`target'.ster"'
        shell rm "`target'"
        estimates save `"`fname'"', `options'
    }
end
