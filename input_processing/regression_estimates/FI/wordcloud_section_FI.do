/*******************************************************************************
* PROJECT:          SimPathsFI
* DO-FILE NAME:     wordcloud_section_FI.do
* DESCRIPTION:      Writes a word cloud of one equation's explanatory
*                    variables into an already open summary-report HTML
*                    file. Word size = |z|, colour = sign and significance.
*                    For an ordered model (gologit2), one cloud per
*                    threshold, side by side.
* COUNTRY:          Finland
* AUTHORS:          Tiina Sävilammi
* LAST UPDATE:      December 2026 TS
********************************************************************************
* NOTES:
*       FI adaptation (2026-12-10, tiinasav): new, at the user's request
*       (word clouds of all models in the summary reports). Called by
*       01B-09B and 12B-14B. Replaces nothing: the slide versions are made
*       by tools/figures/build_sanapilvi.py.
*
*       USAGE:
*           do "$dir_scripts/wordcloud_section_FI.do" `h' "<xlsx>" "<sheet>" ///
*               "<thresholds>" "<title>" "<intro>"
*       <xlsx>        this run's own reg_*.xlsx (full path, with .xlsx)
*       <sheet>       the point-estimate + VCV sheet (e.g. E1a)
*       <thresholds>  "" for a model with one coefficient vector; for a
*                     GeneralisedOrderedRegression the outcome categories
*                     with a threshold, e.g. "Low Medium" (E2a) or
*                     "Poor Fair Good VeryGood" (H1, H1b). One cloud per
*                     category: its own <name>_<category> rows plus the
*                     rows shared by all thresholds (<name>_, in italics).
*       <title>       shown above the cloud
*       <intro>       "intro" writes the section heading and the
*                     explanation first (first call of a report), "" not.
*       No argument may contain a comma (see wb_coef_section_FI.do).
*
*       z = coefficient / sqrt(own variance), both from the same sheet, as
*       in the FI-vs-PL charts. Constants are left out. Size runs from 11 px
*       (z = 0) to 36 px (|z| >= 50) on the log10(1 + |z|) scale of the
*       FI-vs-PL charts, fixed across clouds so that clouds can be compared.
*       Words are ordered by |z| from the middle outwards, so the strongest
*       sit in the centre. The layout is plain HTML (flex-wrap), not packed:
*       no fonts are measured and no browser is needed on the server.
*
*       The data in memory is saved to a tempfile and read back at the end
*       (not preserve/restore), so this file can also be called while the
*       caller has data preserved.
*******************************************************************************/

args h xlsx sheet thresholds title intro

* --- keep the caller's data ---
local wc_hadvars = 0
quietly describe, short
if r(k) > 0 {
    local wc_hadvars = 1
    tempfile wc_keep
    quietly save `wc_keep', emptyok
}

if "`intro'" == "intro" {
    file write `h' "<h2>Word clouds of the explanatory variables</h2>" _n
    file write `h' `"<p style="font-size:13px;color:#4b5563">Word size = |z| (coefficient / standard error, log scale: smallest at z = 0, largest at |z| &ge; 50, the same scale in every cloud). Blue = significant positive, red = significant negative, grey = not significant (|z| &le; 1.96); significant words in bold. Hover over a word for its coefficient, standard error and z. The constant is left out. Ordered models: one cloud per threshold (&quot;above X&quot; = the outcome is better or higher than X); regressors in <i>italics</i> have one coefficient for all thresholds. Source: this run's reg_*.xlsx, the same sheets Java reads.</p>"' _n
}

local xname = substr("`xlsx'", strrpos("`xlsx'", "/") + 1, .)
capture import excel "`xlsx'", sheet("`sheet'") clear
if _rc != 0 {
    file write `h' `"<p class=missing-note>Word cloud `title': sheet "`sheet'" not found in `xname' - run the estimation script first.</p>"' _n
    if `wc_hadvars' == 1 use `wc_keep', clear
    else clear
    exit
}

* --- b, SE, z from the point-estimate + VCV sheet (as wb_coef_section_FI.do) ---
capture tostring A, replace force
quietly ds
local wc_allvars `r(varlist)'
local wc_numvars ""
foreach v of local wc_allvars {
    if "`v'" != "A" local wc_numvars "`wc_numvars' `v'"
}
quietly destring `wc_numvars', replace force
gen str80 wc_name = strtrim(A)
gen double wc_b = B
gen double wc_se = .
forvalues i = 2/`=_N' {
    local didx = `i' + 1
    if `didx' <= 26 local dcol = char(64 + `didx')
    else local dcol = char(64 + int((`didx' - 1) / 26)) + char(65 + mod(`didx' - 1, 26))
    local vv = .
    capture local vv = `dcol'[`i']
    if _rc == 0 & !missing(`vv') & `vv' > 0 quietly replace wc_se = sqrt(`vv') in `i'
}
drop in 1
keep wc_name wc_b wc_se
quietly drop if missing(wc_name) | wc_name == ""
quietly drop if substr(wc_name, 1, 8) == "Constant"
gen double wc_z = wc_b / wc_se
quietly drop if missing(wc_z)
tempfile wc_all
quietly save `wc_all'

* One cloud per threshold, or one cloud with "" as the only "threshold".
local wc_groups `"`thresholds'"'
if `"`thresholds'"' == "" local wc_groups "_all_"
local wc_ngroups : word count `wc_groups'

file write `h' `"<div style="display:flex;flex-wrap:wrap;gap:12px;margin:10px 0 18px">"' _n

foreach g of local wc_groups {
    use `wc_all', clear
    gen byte wc_shared = 0
    gen str80 wc_show = wc_name
    if "`g'" == "_all_" {
        local wc_head "`title'"
    }
    else {
        local wc_head "`title': above `g'"
        local wc_suf "_`g'"
        local wc_len = strlen("`wc_suf'")
        quietly replace wc_shared = 1 if substr(wc_name, -1, 1) == "_"
        gen byte wc_own = substr(wc_name, -`wc_len', `wc_len') == "`wc_suf'"
        quietly keep if wc_own == 1 | wc_shared == 1
        quietly replace wc_show = substr(wc_name, 1, strlen(wc_name) - `wc_len') if wc_own == 1
        quietly replace wc_show = substr(wc_name, 1, strlen(wc_name) - 1) if wc_shared == 1
        drop wc_own
    }

    if _N == 0 {
        file write `h' `"<div style="min-width:260px;border:1px solid #e5e7eb;border-radius:8px;padding:10px 12px;background:#fafafa"><div style="font-size:13px;font-weight:600;color:#374151;margin-bottom:6px">`wc_head'</div><p class=missing-note>No coefficients with a standard error.</p></div>"' _n
        continue
    }

    * Size on the log10(1 + |z|) scale, 11 px at z = 0, 36 px at |z| >= 50.
    gen double wc_absz = abs(wc_z)
    gen double wc_size = 11 + 25 * min(log10(1 + wc_absz) / log10(51), 1)

    * FI adaptation (2026-12-10, tiinasav): the cloud's width follows the
    * size of its words, at the user's request - in a full-width box the
    * words ran in one long line. Estimated text area (width about 0.55 x
    * font size per character plus the gap, height 1.25 x font size), and a
    * width that makes the cloud about twice as wide as it is high (factor
    * 3.2 on the estimated area, checked on E1a, U1, H1 and W1fa),
    * between 260 and 760 px. The box shrinks to the cloud, so the clouds of
    * an ordered model sit side by side when they fit.
    gen double wc_area = (0.55 * wc_size * strlen(wc_show) + 10) * (1.25 * wc_size)
    quietly summarize wc_area
    local wc_W = round(sqrt(r(sum) * 3.2))
    if `wc_W' < 260 local wc_W = 260
    if `wc_W' > 760 local wc_W = 760
    file write `h' `"<div style="flex:0 1 auto;width:`=`wc_W' + 26'px;max-width:100%;box-sizing:border-box;border:1px solid #e5e7eb;border-radius:8px;padding:10px 12px;background:#fafafa">"' _n
    file write `h' `"<div style="font-size:13px;font-weight:600;color:#374151;margin-bottom:6px">`wc_head'</div>"' _n

    * Centre-out order: largest |z| in the middle of the word list.
    gsort -wc_absz
    gen long wc_rank = _n
    gen double wc_pos = cond(mod(wc_rank, 2) == 1, (wc_rank - 1) / 2, -wc_rank / 2)
    sort wc_pos

    file write `h' `"<div style="display:flex;flex-wrap:wrap;justify-content:center;align-items:center;gap:0 10px;line-height:1.15;max-width:`wc_W'px;margin:0 auto">"' _n
    forvalues i = 1/`=_N' {
        local nm = wc_show[`i']
        local fs = string(wc_size[`i'], "%4.1f")
        local bs = strtrim(string(wc_b[`i'], "%10.4g"))
        local ses = strtrim(string(wc_se[`i'], "%10.4g"))
        local zs = strtrim(string(wc_z[`i'], "%9.2f"))
        if wc_absz[`i'] > 1.96 & wc_b[`i'] > 0 {
            local col "#2a78d6"
            local fw "700"
        }
        else if wc_absz[`i'] > 1.96 & wc_b[`i'] < 0 {
            local col "#dc2626"
            local fw "700"
        }
        else {
            local col "#9ca3af"
            local fw "400"
        }
        local fst ""
        if wc_shared[`i'] == 1 local fst "font-style:italic;"
        local tip "`nm': b = `bs', SE = `ses', z = `zs'"
        if wc_shared[`i'] == 1 local tip "`tip' (same at all thresholds)"
        file write `h' `"<span title="`tip'" style="font-size:`fs'px;color:`col';font-weight:`fw';`fst'white-space:nowrap;cursor:default">`nm'</span>"' _n
    }
    file write `h' "</div></div>" _n
}

file write `h' "</div>" _n

if `wc_hadvars' == 1 use `wc_keep', clear
else clear
