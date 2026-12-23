*! fi_log_using - FUSE read-only-safe drop-in for `log using'
* FI adaptation (2026-09-28, tiinasav): no PL counterpart - same two-step
* FUSE read-only pattern as fi_save.ado (see that file's own note and
* CLAUDE.md's "Read-Only-Save Workaround", which names `log using'
* explicitly after a real r(608) on 01_reg_education_FI.do's own log).
* With no extension, `log using' writes .smcl, or .log with the `text'
* option - the file removed on retry follows the same rule.
* Usage: exactly as `log using' - fi_log_using filename [, replace text ...]
program define fi_log_using
    version 14
    syntax anything(name=fname id="filename") [, TEXT SMcl *]
    local fname `fname'
    capture log using `"`fname'"', `text' `smcl' `options'
    if _rc != 0 {
        local target `"`fname'"'
        if !regexm(`"`target'"', "\.(smcl|log)$") {
            if "`text'" != "" local target `"`target'.log"'
            else local target `"`target'.smcl"'
        }
        shell rm "`target'"
        log using `"`fname'"', `text' `smcl' `options'
    }
end
