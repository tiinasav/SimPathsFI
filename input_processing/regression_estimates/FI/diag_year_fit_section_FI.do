/*******************************************************************************
* PROJECT:          SimPathsFI
* DO-FILE NAME:     diag_year_fit_section_FI.do
* DESCRIPTION:      Writes the "Year-by-year fit (time-trend check)" section
*                    into an already open summary-report HTML file, for the
*                    models given as argument. Reads the results
*                    diag_year_fit_FI.do saved (diag_year_fit_<model>_FI.dta)
*                    and draws the figure from them as inline SVG.
*
* USAGE:            do "$dir_scripts/diag_year_fit_section_FI.do" `handle' "U1 U2"
*                    where `handle' is the summary script's own open file
*                    handle. Called by each 0XB summary right before its
*                    closing body tag. Works in its own frame, so the data in
*                    the caller's memory is untouched.
*
* AUTHORS:          Tiina Sävilammi
* LAST UPDATE:      December 2026 TS
*******************************************************************************/

// FI adaptation (2026-10-01, tiinasav): new, at the user's request - moves the
// year-fit diagnostic into each regression's own summary report.

args h yf_models

// FI adaptation (2026-12-10, tiinasav): the figure is drawn here as inline
// SVG from diag_year_fit_<model>_FI.dta, at the user's request, instead of
// the Stata PNG of diag_year_fit_FI.do: the PNG's by-category panels were
// too small to read (H1, five categories), and a PNG left from an earlier
// run could be shown. One row per outcome category (one row for a binary or
// linear model): left = observed vs predicted with the predicted 95% CI as a
// band, right = observed - predicted with its 95% CI. The colour keys are
// below the figure. Hovering a point shows its values.
* yf_svg_ticks lo hi: about four round axis values between lo and hi, in
* r(ticks).
capture program drop yf_svg_ticks
program define yf_svg_ticks, rclass
    args lo hi
    local span = `hi' - `lo'
    if `span' <= 0 | missing(`span') {
        return local ticks ""
        exit
    }
    local raw = `span' / 4
    local mag = 10^floor(log10(`raw'))
    local rr = `raw' / `mag'
    local st = 10
    if `rr' <= 5 local st = 5
    if `rr' <= 2.5 local st = 2.5
    if `rr' <= 2 local st = 2
    if `rr' <= 1 local st = 1
    local st = `st' * `mag'
    local k0 = ceil(`lo' / `st')
    local k1 = floor(`hi' / `st')
    local out ""
    forvalues k = `k0'/`k1' {
        local tv = round(`k' * `st', `st' / 1000)
        local out "`out' `tv'"
    }
    return local ticks "`out'"
end

// FI adaptation (2026-10-01, tiinasav): a "Validation" heading listing the
// validation steps, at the user's request; this file writes step 1.
// FI adaptation (2026-10-01, tiinasav): the whole section sits in one div
// with its own font size - plain p/ul text otherwise used the browser's
// 16px default, larger than the rest of the report (12px .meta text).
file write `h' `"<div style="font-size:13px;max-width:1100px">"' _n
file write `h' `"<h2 id="validation">Validation</h2>"' _n
file write `h' `"<p>The regression models are validated in three steps. Steps 2 and 3 are planned (validation plan, validation/) and will be added to this report when implemented.</p><ol>"' _n
file write `h' `"<li><b>Year dummies: year-by-year fit (time-trend check)</b> - SimPathsFI's own addition. Checks, year by year, whether the time trend describes the outcome or a year dummy is needed. Shown below.</li>"' _n
file write `h' `"<li><b>Predicted vs observed outcomes (PL validation)</b> - SimPathsEU's internal validation, adapted from PL: outcomes are drawn repeatedly at random from each person's predicted probability and compared with the observed outcomes, overall and by subgroup (year, age, income quintile ...). <i>Planned.</i></li>"' _n
file write `h' `"<li><b>Alignment scenarios (simulation validation)</b> - the full simulation is run with different combinations of alignments switched on and compared with EU-SILC, to see what each alignment corrects. <i>Planned.</i></li></ol>"' _n
file write `h' `"<h3 id="year-fit">1. Year dummies: year-by-year fit (time-trend check)</h3>"' _n
file write `h' `"<p><b>Why this section is here.</b> The models describe change over time with a time trend and, for some years, a separate year dummy (e.g. Y2020/Y2021). This check shows whether the trend is enough: for every year it compares the weighted mean of the observed outcome with the weighted mean of the model's own prediction in the estimation sample. If one or more years - in particular the last sample years - differ clearly and in the same direction, the trend does not capture them, and a year dummy for those years could be justified. PL's estimation had Y2016/Y2018 in P1 and Y2022/Y2023 in R1b without a documented reason; they were removed from FI on 2026-10-01, and this check is how FI's own data decides whether such dummies are needed.</p>"' _n
file write `h' `"<h4>How to read the figures</h4><ul>"' _n
file write `h' `"<li><b>Left panel - observed vs predicted.</b> Black line = observed: the weighted share (or mean) of the outcome in the estimation sample that year. Grey band = predicted: the 95% confidence interval of the weighted mean of the model's own predicted probability for the same people. (Ordinal models: one row per outcome category.) An observed point inside or close to the band means the model reproduces that year.</li>"' _n
file write `h' `"<li><b>Right panel - difference (observed minus predicted)</b> with a 95% confidence interval (vertical bar). Above zero = more observed than the model predicts; below zero = fewer. A bar that crosses zero means the difference is not statistically significant: it is within what sampling variation alone produces.</li>"' _n
file write `h' `"<li><b>Point colours in the right panel:</b> grey = year without its own dummy, difference not significant after the multiple-testing correction - fine; blue = significant after the correction (Holm-adjusted p &lt; 0.05), observed above predicted (the model under-predicts that year); red = significant, observed below predicted (the model over-predicts) - the same blue/red as the tables; <span style="color:#ca8a04"><b>yellow diamond</b></span> = year with its own dummy in the model (e.g. Y2020/Y2021). A year dummy gives that year its own level, so observed and predicted coincide by construction: a yellow point near zero says nothing about fit, only that the dummy is there. Ordinal models show both panels once per outcome category. Hover over a point for its values.</li>"' _n
file write `h' `"<li><b>Dotted vertical line</b> marks the start of the last two sample years.</li>"' _n
file write `h' `"<li><b>Multiple-testing correction:</b> each model is tested in up to 13 years (and per category in ordinal models). With an uncorrected 5% rule about 1 test in 20 would be flagged by chance. The flags therefore use Holm's method within each model: the unadjusted p-values of the model's years without their own dummy are sorted, the k-th smallest is multiplied by (number of tests - k + 1), and a year is flagged when its adjusted p (p Holm) is below 0.05. This keeps the probability of even one false flag per model at 5%. The confidence bars in the figure are uncorrected 95% intervals, so a bar can miss zero without the point being flagged.</li>"' _n
file write `h' `"<li><b>What to look for:</b> a dummy is worth considering when several consecutive years (in particular the last ones) deviate in the same direction, or when one year deviates very strongly and there is a known reason (e.g. a data or policy change).</li></ul>"' _n
file write `h' `"<h4>How to read the tables</h4><ul>"' _n
file write `h' `"<li><b>Columns:</b> N = estimation-sample observations that year; Observed and Predicted = weighted means as in the upper panel; Difference = observed minus predicted; 95% CI = its confidence interval; z = difference divided by its standard error; p Holm = p-value adjusted for multiple testing within the model (see above) - a year is significant when p Holm &lt; 0.05. Ordinal models show difference (z; p Holm) per outcome category. Years with their own dummy show &quot;not tested&quot; in the p Holm column: they fit by construction, so they are left out of the test family.</li>"' _n
file write `h' `"<li><b>(year dummy)</b> after the year = the model has its own dummy for that year, so the difference is close to zero by construction (see above).</li>"' _n
file write `h' `"<li><b>Row colours:</b> <span style="background:#dbeafe;padding:0 .3rem">blue</span> = significant, observed above predicted (the model under-predicts that year); <span style="background:#fee2e2;padding:0 .3rem">red</span> = significant, observed below predicted (the model over-predicts); <span style="background:#fef9c3;padding:0 .3rem">yellow</span> = year with its own dummy (never flagged); no colour = not significant.</li>"' _n
file write `h' `"<li><b>Missing years</b> (a year absent from the table) have no estimation-sample observations at all; a year dummy for such a year cannot be estimated.</li>"' _n
file write `h' `"<li>Produced by diag_year_fit_FI.do from the saved estimation sample; nothing is re-estimated.</li></ul>"' _n

foreach m of local yf_models {
    file write `h' `"<h4>`m'</h4>"' _n
    capture confirm file "$dir_reg_data/diag_year_fit_`m'_FI.dta"
    if _rc != 0 {
        file write `h' `"<p class=missing-note>diag_year_fit_`m'_FI.dta not found.</p>"' _n
        continue
    }

    capture frame drop yfit_sec
    frame create yfit_sec
    frame yfit_sec {
        use "$dir_reg_data/diag_year_fit_`m'_FI.dta", clear
        * Categories in the model's own order (catk, lowest first); older
        * result files without catk fall back to alphabetical order.
        capture confirm variable catk
        if _rc != 0 {
            encode cat, gen(catk)
        }
        sort catk year
        quietly levelsof catk, local(ks)
        local cats ""
        foreach kk of local ks {
            quietly levelsof cat if catk == `kk', local(c) clean
            local cats `"`cats' `c'"'
        }
        local nc : word count `cats'
        quietly levelsof year, local(years)

        * --- figure: inline SVG, one row per category ---
        capture confirm variable obs pred pred_lo pred_hi diff lo hi flag dummy z p_holm
        if _rc != 0 {
            file write `h' `"<p class=missing-note>diag_year_fit_`m'_FI.dta lacks the variables of the figure - run diag_year_fit_FI.do for `m'.</p>"' _n
        }
        else {
            * Geometry in SVG viewBox units: two panels per row.
            local ml = 62
            local mr0 = 612
            local pw = 430
            local mt = 32
            local ph = 130
            local hh = 196
            quietly summarize year
            local x0 = r(min)
            local nyr = r(max) - r(min) + 1
            * Dotted line as in the earlier figure: last_sim_year - 0.5.
            local xl = ${last_sim_year} - 0.5
            local xlok = (`xl' > `x0' - 0.5 & `xl' < `x0' + `nyr' - 0.5)
            * Right panel: one symmetric scale for the whole model.
            quietly summarize lo
            local da = abs(r(min))
            quietly summarize hi
            local da = max(`da', abs(r(max)))
            if missing(`da') | `da' <= 0 local da = 0.01
            local da = `da' * 1.12
            yf_svg_ticks -`da' `da'
            local rt `r(ticks)'
            foreach kk of local ks {
                quietly levelsof cat if catk == `kk', local(cn) clean
                local lab "`cn'"
                if `nc' == 1 local lab "`m'"
                * Left panel: own scale per category.
                quietly summarize obs if catk == `kk'
                local a0 = r(min)
                local a1 = r(max)
                quietly summarize pred_lo if catk == `kk'
                local a0 = min(`a0', r(min))
                quietly summarize pred_hi if catk == `kk'
                local a1 = max(`a1', r(max))
                if missing(`a0') | missing(`a1') continue
                local pad = (`a1' - `a0') * 0.12
                if `pad' <= 0 local pad = max(abs(`a1') * 0.12, 0.005)
                local a0 = `a0' - `pad'
                local a1 = `a1' + `pad'
                yf_svg_ticks `a0' `a1'
                local lt `r(ticks)'
                file write `h' `"<svg viewBox="0 0 1060 `hh'" style="width:100%;max-width:1060px;height:auto;display:block" font-family="system-ui,-apple-system,Segoe UI,sans-serif">"' _n
                file write `h' `"<text x="4" y="15" font-size="13" font-weight="700" fill="#111827">`lab'</text>"' _n
                file write `h' `"<text x="`ml'" y="28" font-size="11" fill="#4b5563">Observed vs predicted</text>"' _n
                file write `h' `"<text x="`mr0'" y="28" font-size="11" fill="#4b5563">Observed &#8722; predicted, 95% CI</text>"' _n
                * Axes, grid lines and tick labels of both panels.
                foreach side in L R {
                    if "`side'" == "L" {
                        local px = `ml'
                        local tl `lt'
                        local v0 = `a0'
                        local v1 = `a1'
                    }
                    else {
                        local px = `mr0'
                        local tl `rt'
                        local v0 = -`da'
                        local v1 = `da'
                    }
                    file write `h' `"<rect x="`px'" y="`mt'" width="`pw'" height="`ph'" fill="#ffffff" stroke="#d1d5db"/>"' _n
                    foreach tv of local tl {
                        local yy = string(`mt' + `ph' - (`tv' - `v0') / (`v1' - `v0') * `ph', "%9.1f")
                        local tx = `px' - 5
                        local gc "#eef0f2"
                        if "`side'" == "R" & abs(`tv') < 1e-12 local gc "#111827"
                        file write `h' `"<line x1="`px'" y1="`yy'" x2="`=`px'+`pw''" y2="`yy'" stroke="`gc'"/>"' _n
                        local tlab = strtrim(string(`tv', "%9.3g"))
                        file write `h' `"<text x="`tx'" y="`yy'" dy="3.5" font-size="10" fill="#6b7280" text-anchor="end">`tlab'</text>"' _n
                    }
                    forvalues yr = `x0'/`=`x0' + `nyr' - 1' {
                        if mod(`yr' - `x0', 2) != 0 continue
                        local xx = string(`px' + (`yr' - `x0' + 0.5) / `nyr' * `pw', "%9.1f")
                        file write `h' `"<text x="`xx'" y="`=`mt' + `ph' + 14'" font-size="10" fill="#6b7280" text-anchor="middle">`yr'</text>"' _n
                    }
                    if `xlok' {
                        local xx = string(`px' + (`xl' - `x0' + 0.5) / `nyr' * `pw', "%9.1f")
                        file write `h' `"<line x1="`xx'" y1="`mt'" x2="`xx'" y2="`=`mt' + `ph''" stroke="#9ca3af" stroke-dasharray="2 3"/>"' _n
                    }
                }
                * Left panel: predicted band (polygon) and observed line.
                local up ""
                local dn ""
                local ol ""
                forvalues i = 1/`=_N' {
                    if catk[`i'] != `kk' continue
                    local xx = string(`ml' + (year[`i'] - `x0' + 0.5) / `nyr' * `pw', "%9.1f")
                    if !missing(pred_lo[`i']) & !missing(pred_hi[`i']) {
                        local yh = string(`mt' + `ph' - (pred_hi[`i'] - `a0') / (`a1' - `a0') * `ph', "%9.1f")
                        local yo = string(`mt' + `ph' - (pred_lo[`i'] - `a0') / (`a1' - `a0') * `ph', "%9.1f")
                        local up "`up' `xx',`yh'"
                        local dn "`xx',`yo' `dn'"
                    }
                    if !missing(obs[`i']) {
                        local yy = string(`mt' + `ph' - (obs[`i'] - `a0') / (`a1' - `a0') * `ph', "%9.1f")
                        local ol "`ol' `xx',`yy'"
                    }
                }
                if "`up'" != "" file write `h' `"<polygon points="`up' `dn'" fill="#d1d5db" stroke="none"/>"' _n
                if "`ol'" != "" file write `h' `"<polyline points="`ol'" fill="none" stroke="#111827" stroke-width="1.8"/>"' _n
                forvalues i = 1/`=_N' {
                    if catk[`i'] != `kk' | missing(obs[`i']) continue
                    local xx = string(`ml' + (year[`i'] - `x0' + 0.5) / `nyr' * `pw', "%9.1f")
                    local yy = string(`mt' + `ph' - (obs[`i'] - `a0') / (`a1' - `a0') * `ph', "%9.1f")
                    local tip = string(year[`i']) + ": observed " + strtrim(string(obs[`i'], "%9.4f")) + ", predicted " + strtrim(string(pred[`i'], "%9.4f")) + " (95% CI " + strtrim(string(pred_lo[`i'], "%9.4f")) + " to " + strtrim(string(pred_hi[`i'], "%9.4f")) + "), N " + string(n[`i'], "%12.0fc")
                    file write `h' `"<circle cx="`xx'" cy="`yy'" r="3" fill="#111827"><title>`tip'</title></circle>"' _n
                }
                * Right panel: difference with its 95% CI.
                forvalues i = 1/`=_N' {
                    if catk[`i'] != `kk' | missing(diff[`i']) continue
                    local xx = string(`mr0' + (year[`i'] - `x0' + 0.5) / `nyr' * `pw', "%9.1f")
                    local yy = string(`mt' + `ph' - (diff[`i'] + `da') / (2 * `da') * `ph', "%9.1f")
                    local col "#9ca3af"
                    if flag[`i'] == 1 & diff[`i'] > 0 local col "#2a78d6"
                    if flag[`i'] == 1 & diff[`i'] < 0 local col "#dc2626"
                    if dummy[`i'] == 1 local col "#eab308"
                    if !missing(lo[`i']) & !missing(hi[`i']) {
                        local yl = string(`mt' + `ph' - (lo[`i'] + `da') / (2 * `da') * `ph', "%9.1f")
                        local yu = string(`mt' + `ph' - (hi[`i'] + `da') / (2 * `da') * `ph', "%9.1f")
                        file write `h' `"<line x1="`xx'" y1="`yl'" x2="`xx'" y2="`yu'" stroke="`col'" stroke-width="1.6"/>"' _n
                    }
                    local ph2 = cond(missing(p_holm[`i']), "not tested (own year dummy)", "p Holm " + strtrim(string(p_holm[`i'], "%5.3f")))
                    local tip = string(year[`i']) + ": difference " + strtrim(string(diff[`i'], "%9.4f")) + " (95% CI " + strtrim(string(lo[`i'], "%9.4f")) + " to " + strtrim(string(hi[`i'], "%9.4f")) + "), z " + strtrim(string(z[`i'], "%6.2f")) + ", `ph2'"
                    if dummy[`i'] == 1 {
                        local d1 = string(`xx' - 5, "%9.1f")
                        local d2 = string(`xx' + 5, "%9.1f")
                        local d3 = string(`yy' - 5, "%9.1f")
                        local d4 = string(`yy' + 5, "%9.1f")
                        file write `h' `"<polygon points="`xx',`d3' `d2',`yy' `xx',`d4' `d1',`yy'" fill="`col'"><title>`tip'</title></polygon>"' _n
                    }
                    else {
                        file write `h' `"<circle cx="`xx'" cy="`yy'" r="3.6" fill="`col'"><title>`tip'</title></circle>"' _n
                    }
                }
                file write `h' "</svg>" _n
            }
            * Colour keys below the figure.
            file write `h' `"<div style="display:flex;flex-wrap:wrap;gap:6px 18px;font-size:12px;color:#374151;margin:4px 0 6px 6px;align-items:center">"' _n
            file write `h' `"<span><svg width="24" height="10"><line x1="0" y1="5" x2="24" y2="5" stroke="#111827" stroke-width="2"/><circle cx="12" cy="5" r="3" fill="#111827"/></svg> Observed</span>"' _n
            file write `h' `"<span><svg width="24" height="10"><rect width="24" height="10" fill="#d1d5db"/></svg> Predicted, 95% CI</span>"' _n
            file write `h' `"<span><svg width="10" height="10"><circle cx="5" cy="5" r="4" fill="#9ca3af"/></svg> Not significant</span>"' _n
            file write `h' `"<span><svg width="10" height="10"><circle cx="5" cy="5" r="4" fill="#2a78d6"/></svg> Significant, observed above predicted</span>"' _n
            file write `h' `"<span><svg width="10" height="10"><circle cx="5" cy="5" r="4" fill="#dc2626"/></svg> Significant, observed below predicted</span>"' _n
            file write `h' `"<span><svg width="12" height="12"><polygon points="6,1 11,6 6,11 1,6" fill="#eab308"/></svg> Own year dummy (fits by construction)</span>"' _n
            file write `h' `"<span><svg width="12" height="12"><line x1="6" y1="0" x2="6" y2="12" stroke="#9ca3af" stroke-dasharray="2 2"/></svg> Start of the last two sample years</span>"' _n
            file write `h' "</div>" _n
            file write `h' `"<p style="font-size:12px;color:#6b7280;margin:0 0 10px 6px">Significance: Holm-adjusted p &lt; 0.05 within the model. Left panels have their own scale per category; the right panels share one scale.</p>"' _n
        }

        if `nc' == 1 {
            * Binary or linear model: full table, one row per year.
            file write `h' "<table><tr><th>Year</th><th>N</th><th>Observed</th><th>Predicted</th><th>Difference</th><th>95% CI</th><th>z</th><th>p Holm</th></tr>" _n
            forvalues i = 1/`=_N' {
                local st ""
                local dm ""
                if dummy[`i'] == 1 {
                    local st `" style="background:#fef9c3""'
                    local dm " (year dummy)"
                }
                if flag[`i'] == 1 & diff[`i'] > 0 local st `" style="background:#dbeafe""'
                if flag[`i'] == 1 & diff[`i'] < 0 local st `" style="background:#fee2e2""'
                file write `h' `"<tr`st'><td>`=year[`i']'`dm'</td><td>`=n[`i']'</td>"'
                file write `h' "<td>" %7.4f (obs[`i']) "</td><td>" %7.4f (pred[`i']) "</td><td>" %7.4f (diff[`i']) "</td>"
                * Years with their own dummy are not tested, so p_holm is missing:
                * show "not tested" instead of Stata's missing-value dot.
                local ph = cond(missing(p_holm[`i']), "not tested", string(p_holm[`i'], "%5.3f"))
                file write `h' "<td>" %7.4f (lo[`i']) " ... " %7.4f (hi[`i']) "</td><td>" %5.2f (z[`i']) "</td><td>`ph'</td></tr>" _n
            }
            file write `h' "</table>" _n
        }
        else {
            * Ordinal model: one row per year, difference (z) per category.
            file write `h' "<table><tr><th>Year</th>"
            foreach c of local cats {
                file write `h' `"<th>`c': diff (z; p Holm)</th>"'
            }
            file write `h' "</tr>" _n
            foreach y of local years {
                quietly count if year == `y' & dummy == 1
                local dm = cond(r(N) > 0, " (year dummy)", "")
                file write `h' `"<tr><td>`y'`dm'</td>"'
                foreach c of local cats {
                    local cell "-"
                    local st ""
                    forvalues i = 1/`=_N' {
                        if year[`i'] == `y' & cat[`i'] == "`c'" {
                            local cell = string(diff[`i'], "%7.4f") + " (" + string(z[`i'], "%5.2f") + "; " + cond(missing(p_holm[`i']), "not tested", string(p_holm[`i'], "%5.3f")) + ")"
                            if dummy[`i'] == 1 local st `" style="background:#fef9c3""'
                            if flag[`i'] == 1 & diff[`i'] > 0 local st `" style="background:#dbeafe""'
                            if flag[`i'] == 1 & diff[`i'] < 0 local st `" style="background:#fee2e2""'
                        }
                    }
                    file write `h' `"<td`st'>`cell'</td>"'
                }
                file write `h' "</tr>" _n
            }
            file write `h' "</table>" _n
        }
    }
    frame drop yfit_sec
}

file write `h' "</div>" _n
