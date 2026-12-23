/*******************************************************************************
* PROJECT:          SimPathsFI
* DO-FILE NAME:     12B_reg_financial_distress_summary_FI.do
* DESCRIPTION:      Builds financial_distress_summary_FI.html - the summary
*                    report of 12_reg_financial_distress_FI.do: overview and
*                    deviations from the UK model, model summary, estimation
*                    sample by year, regressor means, effect sizes with the
*                    FI-vs-UK comparison, predicted-probability histogram and
*                    the year-by-year fit.
* COUNTRY:          Finland
* AUTHORS:          Tiina Sävilammi
* LAST UPDATE:      December 2026 TS
********************************************************************************
* NOTES:
*       FI adaptation (2026-10-20, tiinasav): new. Called at the end of
*       12_reg_financial_distress_FI.do; can also be run on its own after
*       00A_master_conditions_FI.do. Sections whose input file is missing
*       show a note instead of failing.
*******************************************************************************/

local missing_globals ""
foreach g in dir_reg_out dir_reg_data country dir_scripts {
    if "${`g'}" == "" local missing_globals "`missing_globals' `g'"
}
if `"`missing_globals'"' != "" {
    display as error "ERROR: required global(s) not set:`missing_globals'. Run 00A_master_conditions_FI.do first."
    exit 198
}

local cc "${country}"
local ts = c(current_date) + " " + c(current_time)
local outfile "$dir_reg_out/financial_distress_summary_FI.html"
cap file close fdsum
if fileexists("`outfile'") shell rm "`outfile'"
tempname fdsum
file open `fdsum' using "`outfile'", write replace

file write `fdsum' `"<!DOCTYPE html><html lang=en><head><meta charset=utf-8>"' _n
file write `fdsum' `"<title>SimPathsFI 12: Financial Distress Summary</title>"' _n
file write `fdsum' "<style>" _n
file write `fdsum' "body{font-family:system-ui,-apple-system,Segoe UI,Roboto,sans-serif;margin:0;padding:1.2rem 1.5rem;color:#212529;background:#fff}" _n
file write `fdsum' "h1{font-size:1.3rem;margin:0 0 1rem}h2{font-size:1.05rem;margin:1.2rem 0 .5rem}h3{font-size:.95rem;margin:1rem 0 .4rem}" _n
file write `fdsum' ".meta{font-size:12px;color:#555;max-width:900px}.wbhint{font-size:11px;color:#555;margin:.3rem 0 .8rem}" _n
file write `fdsum' "table{border-collapse:collapse;font-size:12px;width:100%;table-layout:fixed}" _n
file write `fdsum' "th,td{padding:5px 8px;border:1px solid #dee2e6;text-align:left;vertical-align:top;word-wrap:break-word}" _n
file write `fdsum' "th{background:#2c3e50;color:#fff;font-weight:500}td.r,th.r{text-align:right;font-variant-numeric:tabular-nums}" _n
file write `fdsum' "td.mono{font-family:ui-monospace,Consolas,monospace;font-size:11px}col.narrow{width:60px}col.num{width:88px}col.wide{width:auto}" _n
file write `fdsum' ".missing-note{color:#c0392b;font-size:13px}" _n
file write `fdsum' ".badge{display:inline-block;padding:.15rem .5rem;border-radius:4px;font-size:11px;font-weight:600;white-space:nowrap}.badge-pass{background:#dcfce7;color:#166534}.badge-fail{background:#fee2e2;color:#991b1b}.badge-warn{background:#fef3c7;color:#92400e}" _n
file write `fdsum' "tr.sig-pos td{background:#dbeafe}tr.sig-neg td{background:#fee2e2}" _n
file write `fdsum' "details{margin:.4rem 0 1rem}summary{cursor:pointer;font-weight:600;color:#1d4ed8;font-size:12px}details ul{margin:.4rem 0 0;padding-left:1.1rem;font-size:12px;color:#333}" _n
file write `fdsum' ".banner{border-radius:10px;margin:-1.2rem -1.5rem 1.5rem;padding:1.1rem 1.5rem;background:linear-gradient(115deg,#fff7ed 0%,#f9e6eb 20%,#f6e4f0 40%,#efe7f4 60%,#e9eaf8 80%,#dfe9f8 100%);color:#1e293b;border:1px solid #f0e4d3}.banner h1{margin:0}" _n
file write `fdsum' "figure{display:inline-block;margin:.5rem 1rem 1rem 0;max-width:420px;vertical-align:top}figure img{max-width:100%;border:1px solid #dee2e6;border-radius:4px}figcaption{font-size:11px;color:#555;margin-top:.2rem}" _n
file write `fdsum' "</style></head><body>" _n
file write `fdsum' `"<div class=banner><h1>12: Financial distress (FD)</h1></div>"' _n
file write `fdsum' `"<p class=meta>Generated: `ts'</p>"' _n
if "${rt_secs_re12}" != "" {
    local rt_s = ${rt_secs_re12}
    local rt_txt "`rt_s' s"
    if `rt_s' >= 60 local rt_txt = trim(string(`rt_s' / 60, "%9.1f")) + " min (`rt_s' s)"
    file write `fdsum' `"<p class=meta>Run time of 12_reg_financial_distress_FI.do: <b>`rt_txt'</b>.</p>"' _n
}

* FI adaptation (2026-12-11, tiinasav): list of the sections with links at
* the top of the page (user request 2026-12-11), as in 11B. toc_section_FI.do
* fills it from this page's own headings.
do "$dir_scripts/toc_section_FI.do" `fdsum'

* --- Overview ---
file write `fdsum' "<h2>Overview</h2>" _n
file write `fdsum' `"<p class=meta>12_reg_financial_distress_FI.do ports UK SimPaths' financial distress model (11_reg_financial_distress.do in simpaths/SimPaths) to Finland. <b>FD</b> is a logit of <code>financial_distress</code> = the household makes ends meet with great difficulty or with difficulty (EU-SILC HS120 = 1-2, copied to every household member), estimated on persons aged 16+ in the pooled EU-SILC panel (${cc}_pooled_ipop.dta), weighted with dwt, standard errors clustered by person. In the UK model, financial distress is an exposure in life satisfaction (DLS2, script 13) and in the mental-health models.</p>"' _n
file write `fdsum' `"<p class=meta><b>Deviations from the UK specification</b></p><ul class=meta>"' _n
file write `fdsum' `"<li>UK's SF-12 physical and mental component scores (Dhe_pcs_L1, Dhe_mcs_L1) are not in EU-SILC; lagged self-rated health (Dhe_Fair_L1 ... Dhe_Excellent_L1, reference Poor) is used instead.</li>"' _n
file write `fdsum' `"<li>Ethnicity (UK EthnicityAsian/Black/Other) is not in the FI panel and is dropped.</li>"' _n
file write `fdsum' `"<li>Regions are FI1B, FI1C and FI1D (lagged, as UK's L.drgn1), reference FI19.</li>"' _n
file write `fdsum' `"<li>UK measures distress per person (finnow); FI per household (HS120).</li>"' _n
file write `fdsum' `"<li>Employment transitions exclude the long-term disabled, and RealIncomeChange is ln(y + 1) - ln(y<sub>t-1</sub> + 1), as in FI Java (Person.java, BenefitUnit.java); UK Stata uses neither.</li>"' _n
file write `fdsum' `"<li>D_Econ_benefits = the household received social assistance or housing allowance (HY060G/HY070G &gt; 0) in t-1. FI Java currently counts any benefit; this definition is still open (CHANGES_TO_CODE.md entry 890).</li>"' _n
file write `fdsum' `"<li>Dlltsd_L1 replaces UK's Dlltsd01_L1 (FI Java's existing name for the same lagged disability flag).</li>"' _n
// FI adaptation (2026-10-28, tiinasav): hours dummies of the FI labour supply categories.
file write `fdsum' `"<li>Weekly hours are the categories of the FI labour supply model (00A fi_hrs_cat_cutoffs = ${fi_hrs_cat_cutoffs}: Lhw_1_34, Lhw_35_40, Lhw_41plus), reference 0 hours, instead of UK's Lhw_10 ... Lhw_40 (6-15, 16-25, 26-35, 36+), so the model fits the hours FI's labour supply module simulates.</li></ul>"' _n
file write `fdsum' `"<p class=meta>Output: reg_financial_distress.xlsx (sheets Info, Gof, FI) in $dir_reg_out; raw r(table) in raw_results/financial_distress/. Java does not read this file yet (financial distress is not in FI Java).</p>"' _n

* --- Model summary ---
file write `fdsum' "<h2>Model summary</h2>" _n
capture use "$dir_reg_data/diag_12_regression_summary_FI.dta", clear
if _rc != 0 | _N == 0 {
    file write `fdsum' `"<p class=missing-note>diag_12_regression_summary_FI.dta not found or empty in $dir_reg_data - run 12_reg_financial_distress_FI.do first.</p>"' _n
}
else {
    file write `fdsum' `"<table><colgroup><col class=narrow><col class=narrow><col class=num><col class=num><col class=num><col class=num><col class=num><col class=num><col class=num><col class=wide><col class=wide></colgroup>"' _n
    file write `fdsum' `"<thead><tr><th>Process</th><th>Status</th><th class=r>N</th><th class=r>Persons</th><th class=r>Pseudo R2</th><th class=r>Chi2</th><th class=r>Log-lik</th><th class=r>Max eig.</th><th class=r>Min/Max</th><th>Sample if-condition</th><th>Full spec</th></tr></thead><tbody>"' _n
    forvalues i = 1/`=_N' {
        local st = check_status[`i']
        if regexm(`"`st'"', "^PASS") local stb `"<span class="badge badge-pass">PASS</span>"'
        else if regexm(`"`st'"', "^WARN") local stb `"<span class="badge badge-warn" title="`st'">WARN</span>"'
        else local stb `"<span class="badge badge-fail" title="`st'">FAIL</span>"'
        local c1 = cond(missing(n[`i']), "—", string(n[`i'], "%12.0fc"))
        local c2 = cond(missing(n_persons[`i']), "—", string(n_persons[`i'], "%12.0fc"))
        local c3 = cond(missing(fit_stat_value[`i']), "—", string(fit_stat_value[`i'], "%9.4f"))
        local c4 = cond(missing(chi2[`i']), "—", string(chi2[`i'], "%9.1f"))
        local c5 = cond(missing(loglik[`i']), "—", string(loglik[`i'], "%12.1f"))
        local c6 = cond(missing(stability_max_eig[`i']), "—", string(stability_max_eig[`i'], "%9.2e"))
        local c7 = cond(missing(stability_min_ratio[`i']), "—", string(stability_min_ratio[`i'], "%9.2e"))
        local ifc = if_condition[`i']
        local ifc = subinstr(subinstr(subinstr("`ifc'", "&", "&amp;", .), "<", "&lt;", .), ">", "&gt;", .)
        local spc = spec_cmdline[`i']
        local spc = subinstr(subinstr(subinstr(`"`spc'"', "&", "&amp;", .), "<", "&lt;", .), ">", "&gt;", .)
        file write `fdsum' `"<tr><td>`=process[`i']'</td><td>`stb'</td><td class=r>`c1'</td><td class=r>`c2'</td><td class=r>`c3'</td><td class=r>`c4'</td><td class=r>`c5'</td><td class=r>`c6'</td><td class=r>`c7'</td><td class=mono>`ifc'</td><td class=mono>`spc'</td></tr>"' _n
    }
    file write `fdsum' "</tbody></table>" _n
    file write `fdsum' `"<p class=wbhint>Status: PASS = the exported covariance matrix is not near-singular (largest eigenvalue and smallest/largest ratio both at least 1e-12); WARN = it is, and the run continued (this script never halts on the check).</p>"' _n
}

* --- Sample by year ---
file write `fdsum' "<h2>Estimation sample by year</h2>" _n
capture use "$dir_reg_data/diag_12_fd_by_year_FI.dta", clear
if _rc != 0 {
    file write `fdsum' `"<p class=missing-note>diag_12_fd_by_year_FI.dta not found - run 12_reg_financial_distress_FI.do first.</p>"' _n
}
else {
    sort stm
    file write `fdsum' `"<p class=meta>Persons in FD's estimation sample (the transitions need t-1, so a person's first wave drops out). Observed and predicted shares are dwt-weighted.</p>"' _n
    file write `fdsum' `"<table style="max-width:560px"><thead><tr><th>Year</th><th class=r>N</th><th class=r>Observed, %</th><th class=r>Predicted, %</th></tr></thead><tbody>"' _n
    forvalues i = 1/`=_N' {
        file write `fdsum' `"<tr><td>`=stm[`i']'</td><td class=r>`=string(n[`i'], "%12.0fc")'</td><td class=r>`=string(100 * obs[`i'], "%5.1f")'</td><td class=r>`=string(100 * pred[`i'], "%5.1f")'</td></tr>"' _n
    }
    file write `fdsum' "</tbody></table>" _n
}

* --- Variables and regressor means ---
file write `fdsum' "<h2>Explanatory variables and outcome (effect sizes)</h2>" _n
file write `fdsum' "<details><summary>Variables (FD)</summary><ul>" _n
file write `fdsum' `"<li><b>financial_distress</b> (outcome) - household makes ends meet with great difficulty or difficulty (HS120 1-2).</li>"' _n
file write `fdsum' `"<li><b>EmployedToUnemployed / UnemployedToEmployed / PersistentUnemployed</b> - employment status t-1 to t (les_c4 employed / not employed), long-term disabled excluded; reference employed both years. Students and retirees in either year are not in the sample (UK).</li>"' _n
// FI adaptation (2026-10-28, tiinasav): FI labour supply hours categories.
file write `fdsum' `"<li><b>Lhw_1_34 / Lhw_35_40 / Lhw_41plus</b> - weekly hours category of the FI labour supply model (lhw; cut-offs ${fi_hrs_cat_cutoffs} from 00A), reference 0 hours.</li>"' _n
file write `fdsum' `"<li><b>RealIncomeChange</b> - ln(y + 1) - ln(y<sub>t-1</sub> + 1), y = real equivalised household disposable income (econ_realequivinc). <b>RealIncomeDecrease_D</b> - y fell.</li>"' _n
file write `fdsum' `"<li><b>NonPovertyToPoverty / PovertyToNonPoverty / PersistentPoverty</b> - poverty status (y below 60 % of the dwt-weighted wave median) t-1 to t; reference not poor both years.</li>"' _n
file write `fdsum' `"<li><b>Ypncp_L1 / Ypnoab_L1</b> - lagged capital and pension income (asinh scale, as in the other FI models). <b>D_Econ_benefits</b> - lagged social assistance or housing allowance.</li>"' _n
file write `fdsum' `"<li><b>D_Home_owner_L1, Dcpst_Single_L1, Dnc_L1, Dlltsd_L1</b> - lagged home ownership, single, number of children, long-term disabled. <b>FinancialDistress</b> - lagged financial distress.</li>"' _n
file write `fdsum' `"<li><b>Dhe_Fair_L1 ... Dhe_Excellent_L1</b> - lagged self-rated health, reference Poor. <b>Ydses_c5_Q2_L1 ... Q5_L1</b> - lagged household income quintile, reference Q1. <b>FI1B, FI1C, FI1D</b> - lagged region, reference FI19.</li>"' _n
file write `fdsum' `"<li><b>Dgn</b> male, <b>Dag_L1 / Dag_sq_L1</b> lagged age and its square, <b>Deh_c3_Medium / Deh_c3_Low</b> education (reference High), <b>Year_transformed</b> survey year minus 2000.</li>"' _n
file write `fdsum' "</ul></details>" _n

capture use "$dir_reg_data/diag_12_regressor_means_FI.dta", clear
if _rc == 0 {
    file write `fdsum' `"<details><summary>Regressor means in the estimation sample (dwt-weighted)</summary><table style="max-width:520px"><thead><tr><th>Regressor</th><th class=r>Mean</th></tr></thead><tbody>"' _n
    forvalues i = 1/`=_N' {
        file write `fdsum' `"<tr><td class=mono>`=name[`i']'</td><td class=r>`=string(mean[`i'], "%9.3f")'</td></tr>"' _n
    }
    file write `fdsum' "</tbody></table></details>" _n
}

do "$dir_scripts/wb_coef_section_FI.do" `fdsum' "$dir_reg_out/reg_financial_distress.xlsx" "FI" ///
    "FD - outcome: financial_distress" "fd" "$dir_scripts/reference_GB/reg_financial_distress_UK.xlsx" "UK"

* FI adaptation (2026-12-10, tiinasav): the histograms of the predicted values
* are drawn here from the saved sample files (before: in 12_reg_financial_distress_FI.do, so a
* standalone run of this report showed old figures).
do "$dir_scripts/pred_hist_FI.do" "FD_sample" "p" "in_sample == 1" "FD: predicted probability of financial distress" "Predicted probability" "0.01" "fd_predicted_prob_`cc'.png"
local img "graphs/fd_predicted_prob_`cc'.png"
if fileexists("$dir_reg_out/`img'") {
    file write `fdsum' `"<figure><img src="`img'" alt="FD predicted probability"><figcaption>FD: predicted probability of financial distress, estimation sample (source: `img')</figcaption></figure>"' _n
}
else {
    file write `fdsum' `"<p class=missing-note>`img' not found - run 12_reg_financial_distress_FI.do to generate it.</p>"' _n
}

// FI adaptation (2026-12-10, tiinasav): word clouds of the explanatory
// variables, one per equation (word size = |z|), written by
// wordcloud_section_FI.do from this run's point-estimate + VCV sheets.
do "$dir_scripts/wordcloud_section_FI.do" `fdsum' "$dir_reg_out/reg_financial_distress.xlsx" "FI" "" "FD - financial distress" "intro"

// FI adaptation (2026-12-10, tiinasav): the year-by-year fit diagnostic
// is computed here, right before its section, from the saved estimation
// samples (before: in 12_reg_financial_distress_FI.do, so a standalone run of this report showed
// an old result).
do "$dir_scripts/diag_year_fit_${country}.do" "FD"

do "$dir_scripts/diag_year_fit_section_${country}.do" `fdsum' "FD"

file write `fdsum' "</body></html>" _n
file close `fdsum'
display "Financial distress summary saved to: `outfile'"

capture noisily do "$dir_scripts/index_FI.do"
if _rc != 0 {
    display as error "WARNING: index_FI.do refresh failed (rc=" _rc ") - the summary report above was saved."
}
