*! fi_save - FUSE read-only-safe drop-in for `save'
* FI adaptation (2026-09-28, tiinasav): no PL counterpart. The FI copies of
* PL's labour supply do-files run from the FUSE-mounted network folder,
* where a file can end up read-only after certain prior operations and a
* perfectly normal `save ..., replace' then fails with r(608). CLAUDE.md's
* "Read-Only-Save Workaround" rule: try the normal command first; only if
* that fails, `shell rm' the file and retry once. This program is exactly
* that two-step pattern, factored out so each PL line changes by one word
* (`save' -> `fi_save') instead of growing into a five-line block - which
* keeps the FI copies comparable with PL line by line, the whole point of
* adapting PL's scripts file by file. Lives in do-files_FI/ADO/ (put on
* the adopath by FI master-elast.do) rather than being defined in the
* master, because PL's own scripts start with `clear all', which drops
* programs defined in memory; an .ado file is simply re-loaded on the next
* call.
* Usage: exactly as `save' - fi_save filename [, replace ...]
program define fi_save
    version 14
    syntax anything(name=fname id="filename") [, *]
    local fname `fname'
    capture quietly save `"`fname'"', `options'
    if _rc != 0 {
        local target `"`fname'"'
        if !regexm(`"`target'"', "\.dta$") local target `"`target'.dta"'
        shell rm "`target'"
        quietly save `"`fname'"', `options'
    }
end
