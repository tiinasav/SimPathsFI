/*******************************************************************************
* PROJECT:          SimPathsFI
* DO-FILE NAME:     14B_reg_health_h1_exposures_summary_FI.do
* DESCRIPTION:      Builds h1_exposures_summary_FI.html - the report of the
*                    extended health module (14_reg_health_h1_exposures_FI.do):
*                    H1b (self-rated health) with this year's wellbeing
*                    exposures by sex, against H1 without them and with the
*                    exposures common to both sexes, on the same sample.
* COUNTRY:          Finland
* AUTHORS:          Tiina Sävilammi
* LAST UPDATE:      December 2026 TS
********************************************************************************
* NOTES:
*       FI adaptation (2026-10-20, tiinasav): new, report of 14.
*       FI adaptation (2026-10-27, tiinasav): rewritten when 14 was reduced
*       to H1b and H1b_all (stage 2, person fixed effects).
*       FI adaptation (2026-11-04, tiinasav): rewritten for the one-stage
*       H1b (gologit2) and H2b (probit) of 14. Reads diag_14_fit_FI.dta and
*       diag_14_coef_FI.dta. The stage-2 tables (H1b_all, heterogeneity by
*       education and household type) are gone with those models.
*       FI adaptation (2026-11-04, tiinasav): H2b dropped and H1b is the
*       interaction model with three exposures, by sex - fit of H1_base,
*       H1b_u and H1b, and the exposure coefficients by sex and threshold.
*******************************************************************************/

local missing_globals ""
foreach g in dir_reg_out dir_reg_data country dir_scripts h1_if_condition {
    if "${`g'}" == "" local missing_globals "`missing_globals' `g'"
}
if `"`missing_globals'"' != "" {
    display as error "ERROR: required global(s) not set:`missing_globals'. Run 00A_master_conditions_FI.do first."
    exit 198
}

local ts = c(current_date) + " " + c(current_time)
local outfile "$dir_reg_out/h1_exposures_summary_FI.html"
cap file close h1xsum
if fileexists("`outfile'") shell rm "`outfile'"
tempname h1xsum
file open `h1xsum' using "`outfile'", write replace

file write `h1xsum' `"<!DOCTYPE html><html lang=en><head><meta charset=utf-8>"' _n
file write `h1xsum' `"<title>SimPathsFI 14: Extended Health</title>"' _n
file write `h1xsum' "<style>" _n
file write `h1xsum' "body{font-family:system-ui,-apple-system,Segoe UI,Roboto,sans-serif;margin:0;padding:1.2rem 1.5rem;color:#212529;background:#fff}" _n
file write `h1xsum' "h1{font-size:1.3rem;margin:0 0 1rem}h2{font-size:1.05rem;margin:1.2rem 0 .5rem}" _n
file write `h1xsum' ".meta{font-size:12px;color:#555;max-width:900px}.wbhint{font-size:11px;color:#555;margin:.3rem 0 .8rem;max-width:900px}" _n
file write `h1xsum' "table{border-collapse:collapse;font-size:12px;width:100%;max-width:980px}" _n
file write `h1xsum' "th,td{padding:5px 8px;border:1px solid #dee2e6;text-align:left;vertical-align:top}" _n
file write `h1xsum' "th{background:#2c3e50;color:#fff;font-weight:500}td.r,th.r{text-align:right;font-variant-numeric:tabular-nums}td.mono{font-family:ui-monospace,Consolas,monospace;font-size:11px}" _n
file write `h1xsum' ".missing-note{color:#c0392b;font-size:13px}td.sig-pos{background:#dbeafe;text-align:right}td.sig-neg{background:#fee2e2;text-align:right}" _n
file write `h1xsum' "figure{margin:.5rem 0 1rem;max-width:1100px}figure img{max-width:100%;border:1px solid #dee2e6;border-radius:4px}figcaption{font-size:11px;color:#555;margin-top:.2rem}" _n
file write `h1xsum' ".banner{border-radius:10px;margin:-1.2rem -1.5rem 1.5rem;padding:1.1rem 1.5rem;background:linear-gradient(115deg,#fff7ed 0%,#f9e6eb 20%,#f6e4f0 40%,#efe7f4 60%,#e9eaf8 80%,#dfe9f8 100%);color:#1e293b;border:1px solid #f0e4d3}.banner h1{margin:0}" _n
file write `h1xsum' "</style></head><body>" _n
file write `h1xsum' `"<div class=banner><h1>14: Extended health module (H1b)</h1></div>"' _n
file write `h1xsum' `"<p class=meta>Generated: `ts'</p>"' _n
if "${rt_secs_re14}" != "" {
    local rt_s = ${rt_secs_re14}
    local rt_txt "`rt_s' s"
    if `rt_s' >= 60 local rt_txt = trim(string(`rt_s' / 60, "%9.1f")) + " min (`rt_s' s)"
    file write `h1xsum' `"<p class=meta>Run time of 14_reg_health_h1_exposures_FI.do: <b>`rt_txt'</b>.</p>"' _n
}

* FI adaptation (2026-12-11, tiinasav): list of the sections with links at
* the top of the page (user request 2026-12-11), as in 11B. toc_section_FI.do
* fills it from this page's own headings.
do "$dir_scripts/toc_section_FI.do" `h1xsum'

* --- Overview ---
file write `h1xsum' "<h2>Overview</h2>" _n
file write `h1xsum' `"<p class=meta>The deployed self-rated health model H1 of 05_reg_health_FI.do with this year's wellbeing exposures added (same regressors, pl() list and sample condition; weights dwt, robust standard errors). Exposures: financial distress in t (HS120 1-2) and the employment transitions unemployed to employed and employed to unemployed, t-1 to t (broad definition: unemployed = not employed, les_c4 3; Java semantics: 0 for students and retirees). Persistent unemployment, the poverty transitions and the income change and decrease were left out (no consistent effect in the stand-alone runs, decision 2026-11-04). Sample ${h1_if_condition} with every exposure known; the same for all three models.</p><ul class=meta>"' _n
file write `h1xsum' `"<li><b>H1b</b> (SimPaths input) - generalised ordered logit of self-rated health (Poor ... Excellent, all five categories), one model for women and men: every exposure split by sex (exposure x woman, exposure x man), all other regressors and the thresholds common to both sexes. Every exposure free across the four thresholds; each exposure's equality across thresholds is tested, by sex.</li>"' _n
file write `h1xsum' `"<li><b>H1b_u</b> - the same with the exposures common to both sexes (comparison only).</li>"' _n
file write `h1xsum' `"<li><b>H1_base</b> - H1 without the exposures on the same sample.</li></ul>"' _n
file write `h1xsum' `"<p class=meta><b>SimPaths input:</b> reg_health_extended.xlsx, sheet H1b (every coefficient and the covariance matrix, Java names: &lt;name&gt;_F_&lt;category&gt;, &lt;name&gt;_M_&lt;category&gt; for the exposures). FI Java does not read the file yet: Person.DoublesVariables has no FinancialDistress or sex-split exposures, and H1 runs before the labour market and the tax-benefit step in the annual loop, so H1b would have to run after them and after financial distress. Raw r(table) of every model: raw_results/health/h1_exposures.xlsx. H2 with the exposures (H2b) is not estimated: none of its exposures had an interpretable effect (decision 2026-11-04).</p>"' _n
file write `h1xsum' `"<p class=meta>These are associations within a model that also compares persons with each other: a person who falls into financial distress may already be in poorer health, and poor health can cause distress in the same year. Within the same person (person fixed effects, the earlier stage-2 H1b) the effect of financial distress was about -0.09 health points.</p>"' _n

* --- Fit ---
file write `h1xsum' "<h2>Model summary</h2>" _n
capture use "$dir_reg_data/diag_14_fit_FI.dta", clear
if _rc != 0 | _N == 0 {
    file write `h1xsum' `"<p class=missing-note>diag_14_fit_FI.dta not found or empty - run 14_reg_health_h1_exposures_FI.do (current version) first.</p>"' _n
}
else {
    file write `h1xsum' `"<table><thead><tr><th>Model</th><th>Status</th><th class=r>N</th><th class=r>Pseudo R2</th><th class=r>Log pseudo-likelihood</th><th class=r>Parameters</th><th class=r>AIC</th><th class=r>BIC</th><th class=r>Wald (exposures)</th><th class=r>p</th><th class=r>VCV min/max eigenvalue</th></tr></thead><tbody>"' _n
    foreach md in H1_base H1b_u H1b {
        forvalues i = 1/`=_N' {
            if model[`i'] != "`md'" continue
            local stt = cond(rc[`i'] != 0, "FAIL r(" + string(rc[`i']) + ")", "OK")
            local c `"<td class=r>`=cond(missing(n[`i']), "—", string(n[`i'], "%12.0fc"))'</td>"'
            local c `"`c'<td class=r>`=cond(missing(r2_p[`i']), "—", string(r2_p[`i'], "%9.4f"))'</td>"'
            local c `"`c'<td class=r>`=cond(missing(ll[`i']), "—", string(ll[`i'], "%12.1f"))'</td>"'
            local c `"`c'<td class=r>`=cond(missing(df_m[`i']), "—", string(df_m[`i'], "%5.0f"))'</td>"'
            foreach v in aic bic {
                local c `"`c'<td class=r>`=cond(missing(`v'[`i']), "—", string(`v'[`i'], "%12.1f"))'</td>"'
            }
            local wtxt "—"
            if !missing(wald_chi2[`i']) local wtxt = "chi2(" + string(wald_df[`i'], "%3.0f") + ") = " + string(wald_chi2[`i'], "%9.2f")
            local c `"`c'<td class=r>`wtxt'</td><td class=r>`=cond(missing(wald_p[`i']), "—", string(wald_p[`i'], "%6.4f"))'</td>"'
            local c `"`c'<td class=r>`=cond(missing(min_ratio[`i']), "—", string(min_ratio[`i'], "%9.2e"))'</td>"'
            file write `h1xsum' `"<tr><td>`md'</td><td>`stt'</td>`c'</tr>"' _n
        }
    }
    file write `h1xsum' "</tbody></table>" _n
    file write `h1xsum' `"<p class=wbhint>All three models on the same sample. Weighted estimation: the log-likelihood is a pseudo-likelihood, so AIC and BIC are indicative only; lower = better. Wald: the model's exposures jointly zero in all four equations. VCV min/max eigenvalue: stability of the exported covariance matrix (H1b only; the other scripts stop below 1e-12).</p>"' _n
}

* --- Exposure coefficients ---
capture use "$dir_reg_data/diag_14_coef_FI.dta", clear
if _rc != 0 | _N == 0 {
    file write `h1xsum' "<h2>Exposure coefficients</h2>" _n
    file write `h1xsum' `"<p class=missing-note>diag_14_coef_FI.dta not found or empty - run 14_reg_health_h1_exposures_FI.do (current version) first.</p>"' _n
}
else {
    * Chart drawn by 14 (relative path: the report and graphs/ are in $dir_reg_out)
    local img "graphs/h1b_exposures_by_sex_${country}.png"
    file write `h1xsum' "<h2>H1b: exposure coefficients by sex and threshold (chart)</h2>" _n
    if fileexists("$dir_reg_out/`img'") {
        file write `h1xsum' `"<figure><img src="`img'" alt="H1b exposure coefficients by sex and health threshold"><figcaption>Coefficients with 95% CI by health threshold: square = unisex (H1b_u), circle = women, downward triangle = men (H1b). Blue / red = significant positive / negative, grey = not significant (source: `img')</figcaption></figure>"' _n
    }
    else {
        file write `h1xsum' `"<p class=missing-note>`img' not found - run 14_reg_health_h1_exposures_FI.do to generate it.</p>"' _n
    }
    local order "FinancialDistress UnemployedToEmployed EmployedToUnemployed"
    foreach md in H1b H1b_u {
        if "`md'" == "H1b" {
            file write `h1xsum' "<h2>H1b: exposure coefficients by sex and health threshold</h2>" _n
            local grps "Women Men"
        }
        else {
            file write `h1xsum' "<h2>H1b_u (comparison): exposure coefficients by health threshold, exposures common to both sexes</h2>" _n
            local grps "All"
        }
        file write `h1xsum' `"<table><thead><tr><th>Exposure</th><th>Sex</th><th class=r>Mean</th><th class=r>n = 1</th>"' _n
        foreach e in Poor Fair Good VeryGood {
            file write `h1xsum' `"<th class=r>&gt; `e': b</th><th class=r>z</th>"' _n
        }
        file write `h1xsum' `"<th class=r>Equal across thresholds: chi2(3)</th><th class=r>p</th>"' _n
        file write `h1xsum' "</tr></thead><tbody>" _n
        foreach x of local order {
            foreach g of local grps {
                local mv "—"
                local nv "—"
                local pc "—"
                local pp "—"
                local cells ""
                foreach e in Poor Fair Good VeryGood {
                    local vb "—"
                    local vz "—"
                    local cls " class=r"
                    forvalues i = 1/`=_N' {
                        if model[`i'] == "`md'" & sex[`i'] == "`g'" & eq[`i'] == "`e'" & term[`i'] == "`x'" {
                            if !missing(b[`i']) local vb = string(b[`i'], "%9.3f")
                            if !missing(z[`i']) local vz = string(z[`i'], "%6.2f")
                            if !missing(p[`i']) & p[`i'] < 0.05 local cls = cond(b[`i'] > 0, " class=sig-pos", " class=sig-neg")
                            if !missing(mean[`i']) local mv = string(mean[`i'], "%9.3f")
                            if !missing(n_one[`i']) local nv = string(n_one[`i'], "%12.0fc")
                            if !missing(par_chi2[`i']) local pc = string(par_chi2[`i'], "%9.2f")
                            if !missing(par_p[`i']) local pp = string(par_p[`i'], "%6.4f")
                        }
                    }
                    local cells `"`cells'<td`cls'>`vb'</td><td class=r>`vz'</td>"'
                }
                file write `h1xsum' `"<tr><td class=mono>`x'</td><td>`g'</td><td class=r>`mv'</td><td class=r>`nv'</td>`cells'<td class=r>`pc'</td><td class=r>`pp'</td></tr>"' _n
            }
        }
        file write `h1xsum' "</tbody></table>" _n
    }
    file write `h1xsum' `"<p class=wbhint>b = log-odds of being in better health than the threshold (&gt; Poor ... &gt; VeryGood); positive = better health. H1b: each exposure has its own coefficient for women and for men at each threshold, all other regressors are common. The last two columns test whether an exposure's coefficients are equal across the four thresholds (Wald; a small p = the effect differs by threshold). Blue = significant positive, red = significant negative (p &lt; 0.05). Mean: dwt-weighted mean of the exposure among the sex group in the model's sample; n = 1: observations with the exposure.</p>"' _n
}

// FI adaptation (2026-12-10, tiinasav): word clouds of the explanatory
// variables, one per equation (word size = |z|), written by
// wordcloud_section_FI.do from this run's point-estimate + VCV sheets.
do "$dir_scripts/wordcloud_section_FI.do" `h1xsum' "$dir_reg_out/reg_health_extended.xlsx" "H1b" "Poor Fair Good VeryGood" "H1b - self-rated health with exposures" "intro"

file write `h1xsum' "</body></html>" _n
file close `h1xsum'
display "Extended health summary saved to: `outfile'"

capture noisily do "$dir_scripts/index_FI.do"
if _rc != 0 {
    display as error "WARNING: index_FI.do refresh failed (rc=" _rc ") - the summary report above was saved."
}
