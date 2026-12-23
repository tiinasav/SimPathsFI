*! fi_esttab - FUSE read-only-safe drop-in for `esttab ... using'
* FI adaptation (2026-09-28, tiinasav): no PL counterpart - same two-step
* FUSE read-only pattern as fi_save.ado (see that file's own note and
* CLAUDE.md's "Read-Only-Save Workaround"). Unlike outreg2 (which CLAUDE.md
* routes through /tmp because it writes its own companion file twice per
* call), esttab writes its output file once, so the ordinary capture +
* shell rm + retry applies. Requires the estout package (ssc install
* estout), as PL's own scripts do.
* Usage: exactly as `esttab' with `using' - fi_esttab [models] using "file" [, options]
program define fi_esttab
    version 14
    syntax [anything] using/ [, *]
    capture esttab `anything' using `"`using'"', `options'
    if _rc != 0 {
        shell rm "`using'"
        esttab `anything' using `"`using'"', `options'
    }
end
