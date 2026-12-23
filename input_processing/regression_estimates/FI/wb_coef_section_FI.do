/*******************************************************************************
* PROJECT:          SimPathsFI
* DO-FILE NAME:     wb_coef_section_FI.do
* DESCRIPTION:      Writes one equation's effect-size block into an already
*                    open summary-report HTML file: the coefficient table
*                    (b, SE, z), the coefficient bar chart, and the FI-vs-UK
*                    z-value comparison chart, following CLAUDE.md's
*                    "Regression Summary Report Design System".
* COUNTRY:          Finland
* AUTHORS:          Tiina Sävilammi
* LAST UPDATE:      December 2026 TS
********************************************************************************
* NOTES:
*       FI adaptation (2026-10-20, tiinasav): new, shared by the wellbeing
*       reports 12B and 13B, so the same block is not copied once per
*       equation. Table, bar chart and comparison chart are the ones of
*       06B_reg_home_ownership_summary_FI.do, in a reusable form.
*
*       USAGE:
*           do "$dir_scripts/wb_coef_section_FI.do" `h' "<xlsx>" "<sheet>" ///
*               "<title>" "<stem>" "<reference xlsx>" "<reference sheet>"
*       <xlsx> is this run's own reg_*.xlsx (full path, with .xlsx), <stem>
*       names the bar-chart PNG (graphs/<stem>_effects_FI.png). No argument
*       may contain a comma: "do" reads a comma as the start of options,
*       even inside quotes (r(198) "option ... not allowed"). The
*       comparison uses UK SimPaths' deployed file (reference_GB/, see its
*       README.md) instead of PL's, because PL has no such models - an
*       exception to the design system's FI-vs-PL rule, recorded in
*       CHANGES_TO_CODE.md. Pass "" as the reference to skip the chart.
*       The public repository leaves reference_GB out (kept in the private
*       archive, user decision 2026-12-23): there the chart is skipped, with
*       a note in the report.
*
*       Both sides' z = coefficient / sqrt(own variance) from the same
*       point-estimate + VCV sheet. Matching is by exact name. One alias:
*       UK's Dlltsd01_L1 is the same lagged disability indicator as FI's
*       Dlltsd_L1 (FI Java's existing name), so UK's is renamed before
*       matching. The data in memory is preserved and restored.
*******************************************************************************/

args h xlsx sheet title stem refxlsx refsheet

preserve

file write `h' `"<h3>`title'</h3>"' _n

local xname = substr("`xlsx'", strrpos("`xlsx'", "/") + 1, .)
capture import excel "`xlsx'", sheet("`sheet'") clear
if _rc != 0 {
    file write `h' `"<p class=missing-note>Sheet "`sheet'" not found in `xname' - run the estimation script first.</p>"' _n
    restore
    exit
}

* --- read b, SE, z from the point-estimate + VCV sheet ---
capture tostring A, replace force
quietly ds
local allvars `r(varlist)'
local numvars ""
foreach v of local allvars {
    if "`v'" != "A" local numvars "`numvars' `v'"
}
quietly destring `numvars', replace force
gen str80 name = A
gen double b = B
gen double se = .
forvalues i = 2/`=_N' {
    local didx = `i' + 1
    if `didx' <= 26 local dcol = char(64 + `didx')
    else local dcol = char(64 + int((`didx' - 1) / 26)) + char(65 + mod(`didx' - 1, 26))
    local vv = .
    capture local vv = `dcol'[`i']
    if _rc == 0 & !missing(`vv') & `vv' > 0 quietly replace se = sqrt(`vv') in `i'
}
drop in 1
keep name b se
drop if missing(name) | name == ""
gen double z = b / se
gen order = _n
tempfile fi
quietly save `fi'

* --- table ---
file write `h' `"<p class=wbhint>Source: `xname', sheet "`sheet'". SE = square root of the regressor's own variance (diagonal of the covariance block); blue rows = significant positive (|z| &gt; 1.96), red = significant negative.</p>"' _n
file write `h' `"<table style="max-width:720px"><colgroup><col class=wide><col class=num><col class=num><col class=num></colgroup>"' _n
file write `h' `"<thead><tr><th>Explanatory variable</th><th class=r>Coef. (b)</th><th class=r>SE</th><th class=r>z</th></tr></thead><tbody>"' _n
forvalues i = 1/`=_N' {
    local v_reg = name[`i']
    local v_b = cond(missing(b[`i']), "—", string(b[`i'], "%9.4f"))
    local v_se = cond(missing(se[`i']), "—", string(se[`i'], "%9.4f"))
    local v_z = cond(missing(z[`i']), "—", string(z[`i'], "%9.2f"))
    local cls ""
    if !missing(z[`i']) & abs(z[`i']) > 1.96 {
        if b[`i'] > 0 local cls " class=sig-pos"
        else local cls " class=sig-neg"
    }
    file write `h' `"<tr`cls'><td class=mono>`v_reg'</td><td class=r>`v_b'</td><td class=r>`v_se'</td><td class=r>`v_z'</td></tr>"' _n
}
file write `h' "</tbody></table>" _n

* --- bar chart (as 06B) ---
gen double bar_possig = b if !missing(z) & abs(z) > 1.96 & b > 0
gen double bar_negsig = b if !missing(z) & abs(z) > 1.96 & b < 0
gen double bar_ns     = b if missing(z) | abs(z) <= 1.96
gen str60 hbar_lbl = name
drop if name == "Constant"
if _N > 0 {
    local n_bars = _N
    local hbar_lblsize = cond(`n_bars' > 20, "tiny", "vsmall")
    local gh = min(30, max(3.8, `n_bars' * 0.45 + 0.3))
    capture graph hbar bar_possig bar_negsig bar_ns, over(hbar_lbl, sort(order) label(labsize(`hbar_lblsize'))) scale(1.5) ///
        bar(1, color("219 234 254") lcolor("42 120 214")) ///
        bar(2, color("254 226 226") lcolor("220 38 38")) ///
        bar(3, color("229 231 235") lcolor("156 163 175")) ///
        legend(order(1 "Significant, positive" 2 "Significant, negative" 3 "Not significant (|z|<=1.96)") position(6) size(vsmall)) ///
        ytitle("Coefficient (b)") ///
        title("`title'", color("29 78 216") size(medium)) ///
        graphregion(color(white)) plotregion(margin(zero)) ///
        ysize(`gh') xsize(10)
    capture graph export "$dir_reg_out/graphs/`stem'_effects_FI.png", width(2200) replace
}
if fileexists("$dir_reg_out/graphs/`stem'_effects_FI.png") {
    file write `h' `"<figure><img src="graphs/`stem'_effects_FI.png" alt="Effect sizes, `title'"><figcaption>Coefficients (blue = significant positive (|z|&gt;1.96), red = significant negative, grey = not significant; constant not shown; source: graphs/`stem'_effects_FI.png)</figcaption></figure>"' _n
}

* --- FI vs UK z-value comparison (inline SVG, as 06B) ---
if `"`refxlsx'"' != "" {
    local rname = substr("`refxlsx'", strrpos("`refxlsx'", "/") + 1, .)
    capture import excel "`refxlsx'", sheet("`refsheet'") clear
    if _rc != 0 {
        file write `h' `"<p class=missing-note>Reference sheet "`refsheet'" not found in `rname' - comparison chart skipped.</p>"' _n
    }
    else {
        capture tostring A, replace force
        quietly ds
        local rallvars `r(varlist)'
        local rnumvars ""
        foreach v of local rallvars {
            if "`v'" != "A" local rnumvars "`rnumvars' `v'"
        }
        quietly destring `rnumvars', replace force
        gen str80 name = A
        gen double z_ref = .
        forvalues i = 2/`=_N' {
            local rb = B[`i']
            local didx = `i' + 1
            if `didx' <= 26 local dcol = char(64 + `didx')
            else local dcol = char(64 + int((`didx' - 1) / 26)) + char(65 + mod(`didx' - 1, 26))
            local vv = .
            capture local vv = `dcol'[`i']
            if _rc == 0 & !missing(`vv') & `vv' > 0 & !missing(`rb') quietly replace z_ref = `rb' / sqrt(`vv') in `i'
        }
        drop in 1
        keep name z_ref
        drop if missing(name) | name == ""
        * Alias: UK Dlltsd01_L1 = FI Dlltsd_L1 (same lagged disability flag)
        quietly replace name = "Dlltsd_L1" if name == "Dlltsd01_L1"
        merge 1:1 name using `fi', keepusing(z)
        rename z z_fi
        levelsof name if _merge == 2, local(un_fi) clean
        levelsof name if _merge == 1, local(un_ref) clean
        keep if _merge == 3
        quietly drop if missing(z_fi) | missing(z_ref)
        if _N > 0 {
            gen double t_fi = sign(z_fi) * log10(1 + abs(z_fi))
            gen double t_rf = sign(z_ref) * log10(1 + abs(z_ref))
            summarize t_fi, meanonly
            local amax = max(abs(r(min)), abs(r(max)))
            summarize t_rf, meanonly
            local amax = max(`amax', abs(r(min)), abs(r(max))) + 0.15
            local sig = log10(1 + 1.96)
            local W 380
            local H 380
            local ml 46
            local mr 14
            local mt 20
            local mb 34
            local pw = `W' - `ml' - `mr'
            local ph = `H' - `mt' - `mb'
            file write `h' `"<p class=wbhint>Source: `xname' (FI) vs. reference_GB/`rname' (UK SimPaths), sheet "`refsheet'"</p>"' _n
            file write `h' `"<figure><svg viewBox="0 0 `W' `H'" style="max-width:420px" font-family="system-ui,-apple-system,Segoe UI,sans-serif">"' _n
            file write `h' `"<style>.cz-ax{stroke:#c3c2b7;stroke-width:1}.cz-sig{stroke:#c3c2b7;stroke-width:1;stroke-dasharray:2 3}.cz-ref{stroke:#989691;stroke-width:1.5;stroke-dasharray:5 4}.cz-tick{fill:#898781;font-size:9px}.cz-lab{fill:#52514e;font-size:10.5px}.cz-pt-pos{fill:#2a78d6;stroke:#ffffff;stroke-width:1.5;cursor:pointer}.cz-pt-neg{fill:#dc2626;stroke:#ffffff;stroke-width:1.5;cursor:pointer}.cz-pt-ns{fill:#9ca3af;stroke:#ffffff;stroke-width:1.5;cursor:pointer}.cz-title{fill:#1d4ed8;font-size:12px;font-weight:600}</style>"' _n
            file write `h' `"<text class="cz-title" x="`ml'" y="12" text-anchor="start">`sheet': FI vs. UK z-values</text>"' _n
            foreach tt in 0 `sig' -`sig' {
                local frac = (`tt' + `amax') / (2 * `amax')
                local px = string(`ml' + `frac' * `pw', "%9.1f")
                local py = string(`mt' + `ph' - `frac' * `ph', "%9.1f")
                local y1 = string(`mt', "%9.1f")
                local y2 = string(`mt' + `ph', "%9.1f")
                local x1 = string(`ml', "%9.1f")
                local x2 = string(`ml' + `pw', "%9.1f")
                local lc "cz-sig"
                if `tt' == 0 local lc "cz-ax"
                file write `h' `"<line class="`lc'" x1="`px'" y1="`y1'" x2="`px'" y2="`y2'"/>"' _n
                file write `h' `"<line class="`lc'" x1="`x1'" y1="`py'" x2="`x2'" y2="`py'"/>"' _n
            }
            local dx1 = string(`ml', "%9.1f")
            local dy1 = string(`mt' + `ph', "%9.1f")
            local dx2 = string(`ml' + `pw', "%9.1f")
            local dy2 = string(`mt', "%9.1f")
            file write `h' `"<line class="cz-ref" x1="`dx1'" y1="`dy1'" x2="`dx2'" y2="`dy2'"/>"' _n
            foreach zt in 0 1 2 5 10 20 50 100 200 {
                local ttt = log10(1 + `zt')
                if `ttt' > `amax' continue
                local signs "1"
                if `zt' > 0 local signs "1 -1"
                foreach sg of local signs {
                    local tv = `sg' * `ttt'
                    local lbl "`zt'"
                    if `sg' < 0 local lbl "-`zt'"
                    local frac = (`tv' + `amax') / (2 * `amax')
                    local px = string(`ml' + `frac' * `pw', "%9.1f")
                    local py = `mt' + `ph' - `frac' * `ph'
                    local ty1 = string(`mt' + `ph', "%9.1f")
                    local ty2 = string(`mt' + `ph' + 3, "%9.1f")
                    local tyl = string(`mt' + `ph' + 11, "%9.1f")
                    file write `h' `"<line class="cz-ax" x1="`px'" y1="`ty1'" x2="`px'" y2="`ty2'"/>"' _n
                    file write `h' `"<text class="cz-tick" x="`px'" y="`tyl'" text-anchor="middle">`lbl'</text>"' _n
                    local pys = string(`py', "%9.1f")
                    local tx1 = string(`ml' - 3, "%9.1f")
                    local tx2 = string(`ml', "%9.1f")
                    local txl = string(`ml' - 6, "%9.1f")
                    local pyl = string(`py' + 3, "%9.1f")
                    file write `h' `"<line class="cz-ax" x1="`tx1'" y1="`pys'" x2="`tx2'" y2="`pys'"/>"' _n
                    file write `h' `"<text class="cz-tick" x="`txl'" y="`pyl'" text-anchor="end">`lbl'</text>"' _n
                }
            }
            local xt_x = string(`ml' + `pw' / 2, "%9.1f")
            local xt_y = string(`H' - 4, "%9.1f")
            file write `h' `"<text class="cz-lab" x="`xt_x'" y="`xt_y'" text-anchor="middle">UK z-value</text>"' _n
            local yt_y = string(`mt' + `ph' / 2, "%9.1f")
            file write `h' `"<text class="cz-lab" x="10" y="`yt_y'" text-anchor="middle" transform="rotate(-90 10 `yt_y')">FI z-value</text>"' _n
            forvalues i = 1/`=_N' {
                local lbl = name[`i']
                local fx = (t_rf[`i'] + `amax') / (2 * `amax')
                local px = string(`ml' + `fx' * `pw', "%9.1f")
                local fy = (t_fi[`i'] + `amax') / (2 * `amax')
                local py = string(`mt' + `ph' - `fy' * `ph', "%9.1f")
                local zf = string(z_fi[`i'], "%9.2f")
                local zr = string(z_ref[`i'], "%9.2f")
                local pc "cz-pt-ns"
                if abs(z_fi[`i']) > 1.96 {
                    if z_fi[`i'] > 0 local pc "cz-pt-pos"
                    else local pc "cz-pt-neg"
                }
                file write `h' `"<circle class="`pc'" cx="`px'" cy="`py'" r="5"><title>`lbl': FI z=`zf', UK z=`zr'</title></circle>"' _n
            }
            file write `h' "</svg>" _n
            local d_fi = trim("`un_fi'")
            if `"`d_fi'"' == "" local d_fi "(none)"
            local d_rf = trim("`un_ref'")
            if `"`d_rf'"' == "" local d_rf "(none)"
            file write `h' `"<figcaption>Hover a point for its variable name and exact z-values. Colour follows FI's own coefficient: blue = significant (|z|&gt;1.96) positive, red = significant negative, grey = not significant. Dashed line = 1:1; dotted lines = 0 and +/-1.96 on each axis. Matched by exact name (alias: UK Dlltsd01_L1 = FI Dlltsd_L1). Not compared - FI only: `d_fi'; UK only: `d_rf'.</figcaption></figure>"' _n
        }
        else {
            file write `h' `"<p class=missing-note>No regressor name matches between FI and UK sheet "`refsheet'" - comparison chart skipped.</p>"' _n
        }
    }
}

restore
