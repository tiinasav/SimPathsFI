/*******************************************************************************
* PROJECT:          SimPathsFI
* DO-FILE NAME:     13B_reg_health_wellbeing_summary_FI.do
* DESCRIPTION:      Builds health_wellbeing_summary_FI.html - the summary
*                    report of 13_reg_health_wellbeing_FI.do (life
*                    satisfaction DLS1, DLS2_Females, DLS2_Males): overview
*                    and deviations from the UK model, model summary, PW010
*                    sample by year, exposure frequencies in the fixed-effects
*                    samples, effect sizes with the FI-vs-UK comparison per
*                    equation, predicted-value distribution and the
*                    year-by-year fit.
* COUNTRY:          Finland
* AUTHORS:          Tiina Sävilammi
* LAST UPDATE:      December 2026 TS
********************************************************************************
* NOTES:
*       FI adaptation (2026-10-20, tiinasav): new. Called at the end of
*       13_reg_health_wellbeing_FI.do; can also be run on its own after
*       00A_master_conditions_FI.do.
*       FI adaptation (2026-10-24, tiinasav): texts on the narrow
*       unemployment definition of DLS2's employment transitions.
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
local outfile "$dir_reg_out/health_wellbeing_summary_FI.html"
cap file close wbsum
if fileexists("`outfile'") shell rm "`outfile'"
tempname wbsum
file open `wbsum' using "`outfile'", write replace

file write `wbsum' `"<!DOCTYPE html><html lang=en><head><meta charset=utf-8>"' _n
file write `wbsum' `"<title>SimPathsFI 13: Life Satisfaction Summary</title>"' _n
file write `wbsum' "<style>" _n
file write `wbsum' "body{font-family:system-ui,-apple-system,Segoe UI,Roboto,sans-serif;margin:0;padding:1.2rem 1.5rem;color:#212529;background:#fff}" _n
file write `wbsum' "h1{font-size:1.3rem;margin:0 0 1rem}h2{font-size:1.05rem;margin:1.2rem 0 .5rem}h3{font-size:.95rem;margin:1rem 0 .4rem}" _n
file write `wbsum' ".meta{font-size:12px;color:#555;max-width:900px}.wbhint{font-size:11px;color:#555;margin:.3rem 0 .8rem}" _n
file write `wbsum' "table{border-collapse:collapse;font-size:12px;width:100%;table-layout:fixed}" _n
file write `wbsum' "th,td{padding:5px 8px;border:1px solid #dee2e6;text-align:left;vertical-align:top;word-wrap:break-word}" _n
file write `wbsum' "th{background:#2c3e50;color:#fff;font-weight:500}td.r,th.r{text-align:right;font-variant-numeric:tabular-nums}" _n
file write `wbsum' "td.mono{font-family:ui-monospace,Consolas,monospace;font-size:11px}col.narrow{width:60px}col.num{width:88px}col.wide{width:auto}" _n
file write `wbsum' ".missing-note{color:#c0392b;font-size:13px}" _n
file write `wbsum' ".badge{display:inline-block;padding:.15rem .5rem;border-radius:4px;font-size:11px;font-weight:600;white-space:nowrap}.badge-pass{background:#dcfce7;color:#166534}.badge-fail{background:#fee2e2;color:#991b1b}.badge-warn{background:#fef3c7;color:#92400e}" _n
file write `wbsum' "tr.sig-pos td{background:#dbeafe}tr.sig-neg td{background:#fee2e2}" _n
file write `wbsum' "details{margin:.4rem 0 1rem}summary{cursor:pointer;font-weight:600;color:#1d4ed8;font-size:12px}details ul{margin:.4rem 0 0;padding-left:1.1rem;font-size:12px;color:#333}" _n
file write `wbsum' ".banner{border-radius:10px;margin:-1.2rem -1.5rem 1.5rem;padding:1.1rem 1.5rem;background:linear-gradient(115deg,#fff7ed 0%,#f9e6eb 20%,#f6e4f0 40%,#efe7f4 60%,#e9eaf8 80%,#dfe9f8 100%);color:#1e293b;border:1px solid #f0e4d3}.banner h1{margin:0}" _n
file write `wbsum' "figure{display:inline-block;margin:.5rem 1rem 1rem 0;max-width:420px;vertical-align:top}figure img{max-width:100%;border:1px solid #dee2e6;border-radius:4px}figcaption{font-size:11px;color:#555;margin-top:.2rem}" _n
file write `wbsum' "</style></head><body>" _n
file write `wbsum' `"<div class=banner><h1>13: Life satisfaction (DLS1, DLS2)</h1></div>"' _n
file write `wbsum' `"<p class=meta>Generated: `ts'</p>"' _n
if "${rt_secs_re13}" != "" {
    local rt_s = ${rt_secs_re13}
    local rt_txt "`rt_s' s"
    if `rt_s' >= 60 local rt_txt = trim(string(`rt_s' / 60, "%9.1f")) + " min (`rt_s' s)"
    file write `wbsum' `"<p class=meta>Run time of 13_reg_health_wellbeing_FI.do: <b>`rt_txt'</b>.</p>"' _n
}

* FI adaptation (2026-12-11, tiinasav): list of the sections with links at
* the top of the page (user request 2026-12-11), as in 11B. toc_section_FI.do
* fills it from this page's own headings.
do "$dir_scripts/toc_section_FI.do" `wbsum'

* --- Overview ---
file write `wbsum' "<h2>Overview</h2>" _n
file write `wbsum' `"<p class=meta>13_reg_health_wellbeing_FI.do ports the life satisfaction models of UK SimPaths (13_reg_health_wellbeing.do in simpaths/SimPaths). The outcome <code>dls</code> is EU-SILC PW010 (overall life satisfaction, 0-10), asked from the selected respondent only and available from 2021. Weighted with dwt, standard errors clustered by person.</p><ul class=meta>"' _n
file write `wbsum' `"<li><b>DLS1</b> - OLS, persons aged 16+: lagged home ownership, single, children, self-rated health, region, income quintile, disability and life satisfaction, lagged age and its square, education, sex and a time trend. The simulation predicts life satisfaction from DLS1 every year.</li>"' _n
file write `wbsum' `"<li><b>DLS2_Females / DLS2_Males</b> - person fixed effects (reghdfe), ages 25-64, by sex: the employment and poverty transitions, income change and decrease, and current financial distress, with DLS1's controls. Only the exposure coefficients are written to the sheets; the simulation adds them to DLS1's prediction (UK two-stage design).</li></ul>"' _n
file write `wbsum' `"<p class=meta><b>Deviations from the UK specification</b></p><ul class=meta>"' _n
file write `wbsum' `"<li>PW010 is on its own 0-10 scale (UK rescales a 1-7 item). Non-selected respondents have no PW010 and are not imputed.</li>"' _n
file write `wbsum' `"<li>UK's SF-12 physical score (Dhe_pcs_L1) is replaced by lagged self-rated health (Dhe_Fair_L1 ... Dhe_Excellent_L1, reference Poor); ethnicity is dropped; regions FI1B/FI1C/FI1D; Dlltsd_L1 for UK Dlltsd01_L1.</li>"' _n
file write `wbsum' `"<li>UK's COVID dummies in DLS2 (Covid_2020_D, Covid_2021_D) are left out: with PW010 from 2021 and a lag needed, the sample starts in 2022.</li>"' _n
file write `wbsum' `"<li>Employment transitions exclude the long-term disabled and RealIncomeChange is ln(y + 1) - ln(y<sub>t-1</sub> + 1), as in FI Java.</li>"' _n
file write `wbsum' `"<li><b>Narrow unemployment</b> (2026-10-24): in DLS2's employment transitions only the self-reported unemployed (les_c4 3 and unemp 1: pl030 3, pl031 5 or pl032 2) count as unemployed; a year in another non-employed status (disabled, domestic tasks, conscripts, other inactive) drops the observation from DLS2. FI Java still codes the broad definition (les_c4 3), so Java needs the narrow one before these coefficients are used.</li>"' _n
file write `wbsum' `"<li><b>Fixed effects with few waves:</b> a person enters DLS2 only with PW010 in at least three consecutive years (two observations with a lag), and the exposures are identified only from persons whose exposure changes. With a lagged outcome and few waves, the fixed-effects estimate of Dls_L1 is biased downwards (Nickell bias); UK uses the same model. Check N, persons and the exposure frequencies below before using the DLS2 sheets.</li></ul>"' _n
file write `wbsum' `"<p class=meta>Output: reg_health_wellbeing.xlsx (sheets Info, Gof, DLS1, DLS2_Females, DLS2_Males) and rows DLS1/DLS2_Females/DLS2_Males of reg_RMSE.xlsx in $dir_reg_out; raw r(table) in raw_results/health_wellbeing/. Java does not read these yet.</p>"' _n

* --- Model summary ---
file write `wbsum' "<h2>Model summary</h2>" _n
capture use "$dir_reg_data/diag_13_regression_summary_FI.dta", clear
if _rc != 0 | _N == 0 {
    file write `wbsum' `"<p class=missing-note>diag_13_regression_summary_FI.dta not found or empty in $dir_reg_data - run 13_reg_health_wellbeing_FI.do first.</p>"' _n
}
else {
    file write `wbsum' `"<table><colgroup><col class=num><col class=narrow><col class=num><col class=num><col class=num><col class=num><col class=num><col class=num><col class=num><col class=num><col class=wide><col class=wide></colgroup>"' _n
    file write `wbsum' `"<thead><tr><th>Process</th><th>Status</th><th class=r>N</th><th class=r>Persons</th><th class=r>Singletons</th><th>Fit stat</th><th class=r>Value</th><th class=r>RMSE</th><th class=r>Max eig.</th><th class=r>Min/Max</th><th>Sample if-condition</th><th>Full spec</th></tr></thead><tbody>"' _n
    forvalues i = 1/`=_N' {
        local st = check_status[`i']
        if regexm(`"`st'"', "^PASS") local stb `"<span class="badge badge-pass">PASS</span>"'
        else if regexm(`"`st'"', "^WARN") local stb `"<span class="badge badge-warn" title="`st'">WARN</span>"'
        else local stb `"<span class="badge badge-fail" title="`st'">FAIL</span>"'
        local c1 = cond(missing(n[`i']), "—", string(n[`i'], "%12.0fc"))
        local c2 = cond(missing(n_persons[`i']), "—", string(n_persons[`i'], "%12.0fc"))
        local c3 = cond(missing(n_singletons[`i']), "—", string(n_singletons[`i'], "%12.0fc"))
        local c4 = fit_stat_name[`i']
        local c5 = cond(missing(fit_stat_value[`i']), "—", string(fit_stat_value[`i'], "%9.4f"))
        local c6 = cond(missing(rmse[`i']), "—", string(rmse[`i'], "%9.3f"))
        local c7 = cond(missing(stability_max_eig[`i']), "—", string(stability_max_eig[`i'], "%9.2e"))
        local c8 = cond(missing(stability_min_ratio[`i']), "—", string(stability_min_ratio[`i'], "%9.2e"))
        local ifc = if_condition[`i']
        local ifc = subinstr(subinstr(subinstr("`ifc'", "&", "&amp;", .), "<", "&lt;", .), ">", "&gt;", .)
        local spc = spec_cmdline[`i']
        local spc = subinstr(subinstr(subinstr(`"`spc'"', "&", "&amp;", .), "<", "&lt;", .), ">", "&gt;", .)
        file write `wbsum' `"<tr><td>`=process[`i']'</td><td>`stb'</td><td class=r>`c1'</td><td class=r>`c2'</td><td class=r>`c3'</td><td>`c4'</td><td class=r>`c5'</td><td class=r>`c6'</td><td class=r>`c7'</td><td class=r>`c8'</td><td class=mono>`ifc'</td><td class=mono>`spc'</td></tr>"' _n
        if regexm(`"`st'"', "^WARN|^FAIL") file write `wbsum' `"<tr><td colspan=12 class=missing-note>`=process[`i']': `st'</td></tr>"' _n
    }
    file write `wbsum' "</tbody></table>" _n
    file write `wbsum' `"<p class=wbhint>Persons = clusters in the estimation sample. Singletons = persons with a single observation, dropped by reghdfe. Status: PASS = exported covariance matrix not near-singular; WARN = near-singular, or an exposure was omitted (no change in the fixed-effects sample); FAIL = the model did not run or nothing could be exported. The script never halts on these checks.</p>"' _n
}

* --- PW010 sample by year ---
file write `wbsum' "<h2>Life satisfaction sample by year</h2>" _n
capture use "$dir_reg_data/diag_13_dls_by_year_FI.dta", clear
if _rc != 0 {
    file write `wbsum' `"<p class=missing-note>diag_13_dls_by_year_FI.dta not found - run 13_reg_health_wellbeing_FI.do first.</p>"' _n
}
else {
    sort stm
    file write `wbsum' `"<table style="max-width:820px"><thead><tr><th>Year</th><th class=r>Persons 16+</th><th class=r>PW010 observed</th><th class=r>PW010 in t and t-1</th><th class=r>DLS1 sample</th><th class=r>DLS2 women</th><th class=r>DLS2 men</th><th class=r>Mean dls (dwt)</th></tr></thead><tbody>"' _n
    forvalues i = 1/`=_N' {
        file write `wbsum' `"<tr><td>`=stm[`i']'</td><td class=r>`=string(n16[`i'], "%12.0fc")'</td><td class=r>`=string(n_dls[`i'], "%12.0fc")'</td><td class=r>`=string(n_dls_lag[`i'], "%12.0fc")'</td><td class=r>`=string(n_dls1[`i'], "%12.0fc")'</td><td class=r>`=string(n_dls2f[`i'], "%12.0fc")'</td><td class=r>`=string(n_dls2m[`i'], "%12.0fc")'</td><td class=r>`=string(mean_dls[`i'], "%5.2f")'</td></tr>"' _n
    }
    file write `wbsum' "</tbody></table>" _n
}

* --- Exposure frequencies ---
file write `wbsum' "<h2>Exposures in the DLS2 samples</h2>" _n
capture use "$dir_reg_data/diag_13_exposure_freq_FI.dta", clear
if _rc != 0 {
    file write `wbsum' `"<p class=missing-note>diag_13_exposure_freq_FI.dta not found - run 13_reg_health_wellbeing_FI.do first.</p>"' _n
}
else {
    file write `wbsum' `"<p class=meta>dwt-weighted mean and number of observations with the exposure = 1 in each DLS2 estimation sample. In a fixed-effects model an exposure is identified only from persons whose exposure changes, so a count of a few dozen gives a very imprecise coefficient. RealIncomeChange is continuous: its mean, and the count of observations equal to 1, which is not meaningful.</p>"' _n
    file write `wbsum' `"<table style="max-width:720px"><thead><tr><th>Exposure</th><th class=r>Women: mean</th><th class=r>Women: n = 1</th><th class=r>Men: mean</th><th class=r>Men: n = 1</th></tr></thead><tbody>"' _n
    * Rows were posted women first, then men, in the same exposure order
    local half = _N / 2
    forvalues i = 1/`half' {
        local j = `i' + `half'
        local nm = name[`i']
        local mf = string(mean[`i'], "%9.3f")
        local nf = string(n_one[`i'], "%12.0fc")
        local mm = string(mean[`j'], "%9.3f")
        local nm1 = string(n_one[`j'], "%12.0fc")
        file write `wbsum' `"<tr><td class=mono>`nm'</td><td class=r>`mf'</td><td class=r>`nf'</td><td class=r>`mm'</td><td class=r>`nm1'</td></tr>"' _n
    }
    file write `wbsum' "</tbody></table>" _n
}

* --- Effect sizes ---
file write `wbsum' "<h2>Explanatory variables and outcome (effect sizes)</h2>" _n
file write `wbsum' "<details><summary>Variables (DLS1, DLS2)</summary><ul>" _n
file write `wbsum' `"<li><b>dls</b> (outcome) - overall life satisfaction, PW010, 0-10. <b>Dls_L1</b> - its lag.</li>"' _n
file write `wbsum' `"<li><b>D_Home_owner_L1, Dcpst_Single_L1, Dnc_L1, Dlltsd_L1</b> - lagged home ownership, single, number of children, long-term disabled.</li>"' _n
file write `wbsum' `"<li><b>Dhe_Fair_L1 ... Dhe_Excellent_L1</b> - lagged self-rated health, reference Poor. <b>Ydses_c5_Q2_L1 ... Q5_L1</b> - lagged household income quintile, reference Q1. <b>FI1B, FI1C, FI1D</b> - lagged region, reference FI19.</li>"' _n
file write `wbsum' `"<li><b>Dag_L1 / Dag_sq_L1</b> lagged age and its square, <b>Deh_c3_Medium / Deh_c3_Low</b> education (reference High), <b>Dgn</b> male, <b>Year_transformed</b> survey year minus 2000 (DLS2: absorbed with age by the person effect).</li>"' _n
file write `wbsum' `"<li>DLS2 exposures: <b>EmployedToUnemployed / UnemployedToEmployed / PersistentUnemployed</b> (narrow definition: employed or self-reported unemployed in t-1 and t, long-term disabled excluded, reference employed both years), <b>NonPovertyToPoverty / PovertyToNonPoverty / PersistentPoverty</b> (reference not poor both years), <b>RealIncomeChange</b> (log change of real equivalised income), <b>RealIncomeDecrease_D</b> (income fell), <b>FinancialDistress</b> (current, HS120 1-2).</li>"' _n
file write `wbsum' "</ul></details>" _n

local ref "$dir_scripts/reference_GB/reg_health_wellbeing_UK.xlsx"
do "$dir_scripts/wb_coef_section_FI.do" `wbsum' "$dir_reg_out/reg_health_wellbeing.xlsx" "DLS1" ///
    "DLS1 - outcome: dls (baseline)" "dls1" "`ref'" "DLS1"

* FI adaptation (2026-12-10, tiinasav): the histograms of the predicted values
* are drawn here from the saved sample files (before: in 13_reg_health_wellbeing_FI.do, so a
* standalone run of this report showed old figures).
do "$dir_scripts/pred_hist_FI.do" "DLS1_sample" "p" "in_sample == 1" "" "Life satisfaction" "0.25" "dls1_predicted_`cc'.png" "dls"
local img "graphs/dls1_predicted_`cc'.png"
if fileexists("$dir_reg_out/`img'") {
    file write `wbsum' `"<figure><img src="`img'" alt="DLS1 observed and predicted"><figcaption>DLS1: observed life satisfaction (blue bars) and DLS1's prediction (red outline), estimation sample (source: `img')</figcaption></figure>"' _n
}

do "$dir_scripts/wb_coef_section_FI.do" `wbsum' "$dir_reg_out/reg_health_wellbeing.xlsx" "DLS2_Females" ///
    "DLS2_Females - exposure effects (women 25-64)" "dls2f" "`ref'" "DLS2_Females"
do "$dir_scripts/wb_coef_section_FI.do" `wbsum' "$dir_reg_out/reg_health_wellbeing.xlsx" "DLS2_Males" ///
    "DLS2_Males - exposure effects (men 25-64)" "dls2m" "`ref'" "DLS2_Males"
file write `wbsum' `"<p class=wbhint>DLS2 has no prediction of its own: its exposure effects are added to DLS1's prediction, so DLS1's chart above also serves DLS2 (as the wage equation's chart serves both heckman equations in 08B).</p>"' _n

// FI adaptation (2026-12-10, tiinasav): word clouds of the explanatory
// variables, one per equation (word size = |z|), written by
// wordcloud_section_FI.do from this run's point-estimate + VCV sheets.
do "$dir_scripts/wordcloud_section_FI.do" `wbsum' "$dir_reg_out/reg_health_wellbeing.xlsx" "DLS1" "" "DLS1 - life satisfaction" "intro"
do "$dir_scripts/wordcloud_section_FI.do" `wbsum' "$dir_reg_out/reg_health_wellbeing.xlsx" "DLS2_Females" "" "DLS2_Females - exposure effects (women)" ""
do "$dir_scripts/wordcloud_section_FI.do" `wbsum' "$dir_reg_out/reg_health_wellbeing.xlsx" "DLS2_Males" "" "DLS2_Males - exposure effects (men)" ""

// FI adaptation (2026-12-10, tiinasav): the year-by-year fit diagnostic
// is computed here, right before its section, from the saved estimation
// samples (before: in 13_reg_health_wellbeing_FI.do, so a standalone run of this report showed
// an old result).
do "$dir_scripts/diag_year_fit_${country}.do" "DLS1"

do "$dir_scripts/diag_year_fit_section_${country}.do" `wbsum' "DLS1"

file write `wbsum' "</body></html>" _n
file close `wbsum'
display "Life satisfaction summary saved to: `outfile'"

capture noisily do "$dir_scripts/index_FI.do"
if _rc != 0 {
    display as error "WARNING: index_FI.do refresh failed (rc=" _rc ") - the summary report above was saved."
}
