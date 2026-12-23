/*******************************************************************************
* PROJECT:          SimPathsFI
* SECTION:          Health and wellbeing
* OBJECT:           Extended health module: H1b, self-rated health with this
*                    year's wellbeing exposures by sex
* AUTHORS:          Tiina Sävilammi
* LAST UPDATE:      December 2026 TS
* COUNTRY:          Finland
********************************************************************************
* NOTES:
*       FI adaptation (2026-10-20, tiinasav): new, no PL equivalent. Adds the
*       wellbeing exposures of UK SimPaths to the health models.
*
*       FI adaptation (2026-11-04, tiinasav): rewritten at the user's request
*       (decisions 2026-11-04). The UK-style stage-2 models with person fixed
*       effects (H1b, H1b_all, reghdfe by sex) and their heterogeneity
*       analysis are replaced by a one-stage model: the deployed H1 of
*       05_reg_health_FI.do, same regressors, pl() list and sample, with
*       this year's exposures added. Earlier analyses (stand-alone runs,
*       2026-11-02 ... 11-04) showed that this year's exposures carry the
*       information and last year's add nothing (Wald p = 0.47), so only
*       exposures t-1 -> t and financial distress in t are used.
*
*       FI adaptation (2026-11-04, tiinasav): H1b is the interaction model
*       and H2b is dropped (user decisions 2026-11-04, after the stand-alone
*       runs of the same day):
*        - H1b: generalised ordered logit (gologit2) of dhe (all five
*          categories) on H1's regressors and three exposures, each split by
*          sex: <name>_F = exposure x woman, <name>_M = exposure x man.
*          Exposures: FinancialDistress, UnemployedToEmployed,
*          EmployedToUnemployed - the three with a consistent effect in the
*          stand-alone runs. PersistentUnemployed (never significant; the
*          lagged not-employed control Les_c3_NotEmployed_L1 already carries
*          it), the poverty transitions and the income change and decrease
*          (significant only in scattered cells, partly with the unexpected
*          sign) are left out (user decision 2026-11-04); policy still
*          reaches health through financial distress, whose model (12) has
*          income and poverty. One model, women and men pooled: every other
*          regressor (and the thresholds) common to both sexes, as in H1.
*          Every exposure is free across the four health thresholds (not in
*          pl()); each exposure's equality across thresholds is tested, by
*          sex. Sex differences are not tested (well documented in the
*          literature, user 2026-11-04).
*        - H1b_u: the same with the exposures common to both sexes, for
*          comparison only (not exported).
*        - H2b (H2 with the exposures) is no longer estimated: none of its
*          exposures had an interpretable effect (the significant ones,
*          income change and decrease, most likely reflect income falling
*          when a person becomes long-term sick).
*       Employment transitions: broad definition (unemployed = not employed,
*       les_c4 3), as Java's Les_c4, and Java semantics (Person.java
*       getDoubleValue): 0, not missing, for students and retirees when both
*       years' status is known, as Java returns 0 for them and H1b predicts
*       health for everyone 16+. The narrow definition (self-reported
*       unemployed) fitted slightly worse in the stand-alone run.
*       The exposures come from variable_update_wellbeing_FI.do (the same
*       definitions as 12 and 13); the H1 regressors are built as in 05
*       (lags after dropping children). H1 is also estimated without the
*       exposures on the same sample (H1_base), so the fit gain can be read.
*
*       SimPaths input: reg_health_extended.xlsx, sheet H1b, every
*       coefficient and the covariance matrix in the layout Parameters.java
*       reads, gologit2 names by RegressionUtils' rules (pl() regressors
*       <name>_, the others <name>_<category>; the exposures thus
*       <name>_F_<category> and <name>_M_<category>). FI Java does not read
*       the file yet: Person.DoublesVariables has no FinancialDistress and no
*       sex-split exposures, and health (H1, H2) runs before the labour
*       market and the tax-benefit step in the annual loop
*       (SimPathsModel.java), so H1b would have to run after them and after
*       financial distress.
*
*       Output: reg_health_extended.xlsx in $dir_reg_out; raw r(table) of
*       every model in raw_results/health/h1_exposures.xlsx; diag_14_fit_FI.dta,
*       diag_14_coef_FI.dta and the chart graphs/h1b_exposures_by_sex_FI.png
*       for the report h1_exposures_summary_FI.html (14B).
*******************************************************************************/

clear all

// FI adaptation (2026-10-20, tiinasav): stop with a clear message if
// 00A_master_conditions_FI.do (current version) has not been run in this
// session - an empty if-condition global otherwise fails later with a
// misleading "pw=dwt invalid name" r(198).
// FI adaptation (2026-11-04, tiinasav): h1_if_condition and h1_pl_list
// (05's) instead of the removed stage-2 globals; h2_if_condition no longer
// needed (H2b dropped).
local missing_globals ""
foreach g in dir_input_data dir_reg_out dir_reg_data dir_reg_log dir_raw_results ///
    dir_scripts country h1_if_condition h1_pl_list ///
    h1x_debug_mode h1x_debug_sample_frac fi_hrs_cat_cutoffs ///
    drgn1_lvl2 drgn1_lvl2_name drgn1_lvl3 drgn1_lvl3_name drgn1_lvl4 drgn1_lvl4_name {
    if "${`g'}" == "" local missing_globals "`missing_globals' `g'"
}
if "`missing_globals'" != "" {
    display as error "Required global(s) not set:`missing_globals'. Run the current 00A_master_conditions_FI.do first, in this Stata session."
    exit 198
}
global rt_start_re14 = clock("`c(current_date)' `c(current_time)'", "DMYhms")
set more off
set type double
set maxvar 30000

cap log close
capture log using "$dir_reg_log/reg_health_h1_exposures.log", replace
if _rc != 0 {
    shell rm "$dir_reg_log/reg_health_h1_exposures.log"
    log using "$dir_reg_log/reg_health_h1_exposures.log", replace
}
cap mkdir "$dir_raw_results/health"

capture which gologit2
if _rc != 0 capture ssc install gologit2, replace
* wb_export_fv writes the H1b sheet in the Java layout
do "$dir_scripts/wb_export_FI.do"


/********************************* PREPARE DATA *******************************/

use "$dir_input_data/${country}_pooled_ipop", clear
// FI adaptation (2026-12-21, tiinasav): estimation years only, survey years
// first_sim_year - 1 to last_sim_year (00A, program re_estimation_years).
re_estimation_years

* As 05_reg_health_FI.do: missing is missing
recode dhe deh_c3 les_c3 les_c4 ydses_c5 dhhtp_c4 drgn1 stm (0 = .) (-9 = .)
recode dgn dag dagsq deh_c4 (-9 = .)
replace dlltsd = . if dlltsd == -9

* Exposures, as in 12 and 13 (built before children are dropped, so the
* lags can use the earlier waves)
xtset idperson swv
do "$dir_scripts/variable_update_wellbeing_FI.do"

* Java semantics for the employment transitions (see the header)
foreach v in EmployedToUnemployed UnemployedToEmployed PersistentUnemployed {
    quietly replace `v' = 0 if missing(`v') & les_c4 < . & L.les_c4 < .
}

* The helper's controls are not used here: H1's are built as in 05 below
* (some under the same names, with lags after dropping children)
// FI adaptation (2026-11-04, tiinasav): the list is built in a local first -
// with the region globals written in the foreach line itself, Stata read the
// brace of ${...} as the loop's opening brace and stopped ("code follows on
// the same line as open brace").
local helper_ctl D_Home_owner_L1 Dcpst_Single_L1 Dnc_L1 Dlltsd_L1 Dls_L1 Dag_L1 ///
    Dag_sq_L1 Dgn Deh_c3_Medium Deh_c3_Low Ydses_c5_Q2_L1 Ydses_c5_Q3_L1 ///
    Ydses_c5_Q4_L1 Ydses_c5_Q5_L1 Dhe_Fair_L1 Dhe_Good_L1 Dhe_VeryGood_L1 ///
    Dhe_Excellent_L1 ${drgn1_lvl2_name} ${drgn1_lvl3_name} ${drgn1_lvl4_name} ///
    Ypncp_L1 Ypnoab_L1 D_Econ_benefits Year_transformed Y2020 Y2021 FinancialDistress_L1
foreach v of local helper_ctl {
    capture drop `v'
}
capture drop Lhw_*

* Drop children (05: before its lags)
drop if dag < 16

* H1 regressors, as in 05_reg_health_FI.do
replace stm = stm - 2000
sort idperson swv
gen l_ydses_c5 = ydses_c5[_n-1] if idperson == idperson[_n-1] & swv == swv[_n-1] + 1
gen l_dhe = dhe[_n-1] if idperson == idperson[_n-1] & swv == swv[_n-1] + 1
gen l_les_c3 = les_c3[_n-1] if idperson == idperson[_n-1] & swv == swv[_n-1] + 1
gen l_dhhtp_c4 = dhhtp_c4[_n-1] if idperson == idperson[_n-1] & swv == swv[_n-1] + 1

* Outcome categories named as Java's Dhe enum (the gologit2 equations)
label def dhe 1 "Poor" 2 "Fair" 3 "Good" 4 "VeryGood" 5 "Excellent", modify
label val dhe dhe

gen Dgn = dgn
gen Dag = dag
gen Dag_sq = dagsq
gen Ded = ded
gen Ded_Dgn = Ded * Dgn
gen Dlltsd = dlltsd
gen Year_transformed = stm
gen Year_transformed_sq = stm * stm
gen byte Y2020 = (stm == 20)
gen byte Y2021 = (stm == 21)

tab deh_c4, gen(Deh_c4_)
rename Deh_c4_1 Deh_c4_Na
rename Deh_c4_2 Deh_c4_High
rename Deh_c4_3 Deh_c4_Medium
rename Deh_c4_4 Deh_c4_Low

tab l_les_c3, gen(L_Les_c3_)
rename L_Les_c3_1 Les_c3_Employed_L1
rename L_Les_c3_2 Les_c3_Student_L1
rename L_Les_c3_3 Les_c3_NotEmployed_L1

tab ydses_c5, gen(Ydses_c5_Q)
tab l_ydses_c5, gen(L_Ydses_c5_Q)
gen Ydses_c5_Q2_L1 = L_Ydses_c5_Q2
gen Ydses_c5_Q3_L1 = L_Ydses_c5_Q3
gen Ydses_c5_Q4_L1 = L_Ydses_c5_Q4
gen Ydses_c5_Q5_L1 = L_Ydses_c5_Q5

tab dhe, gen(Dhe_)
rename Dhe_1 Dhe_Poor
rename Dhe_2 Dhe_Fair
rename Dhe_3 Dhe_Good
rename Dhe_4 Dhe_VeryGood
rename Dhe_5 Dhe_Excellent

tab l_dhe, gen(L_Dhe_c5_)
rename L_Dhe_c5_1 Dhe_Poor_L1
rename L_Dhe_c5_2 Dhe_Fair_L1
rename L_Dhe_c5_3 Dhe_Good_L1
rename L_Dhe_c5_4 Dhe_VeryGood_L1
rename L_Dhe_c5_5 Dhe_Excellent_L1

tab dhhtp_c4, gen(Dhhtp_c4_)
rename Dhhtp_c4_1 Dhhtp_c4_CoupleNoChildren
rename Dhhtp_c4_2 Dhhtp_c4_CoupleChildren
rename Dhhtp_c4_3 Dhhtp_c4_SingleNoChildren
rename Dhhtp_c4_4 Dhhtp_c4_SingleChildren

tab l_dhhtp_c4, gen(L_Dhhtp_c4_)
rename L_Dhhtp_c4_1 Dhhtp_c4_CoupleNoChildren_L1
rename L_Dhhtp_c4_2 Dhhtp_c4_CoupleChildren_L1
rename L_Dhhtp_c4_3 Dhhtp_c4_SingleNoChildren_L1
rename L_Dhhtp_c4_4 Dhhtp_c4_SingleChildren_L1

* Model lists. Regressors exactly as 05's H1 command; regions as 05's
* $regions (a local here, the global is 05's).
local regions i.drgn1
local h1_regs i.Dgn c.Dag c.Dag_sq Ded Ded_Dgn Dhe_Fair_L1 ///
    Dhe_Good_L1 Dhe_VeryGood_L1 Dhe_Excellent_L1 Deh_c4_High ///
    Deh_c4_Low i.Les_c3_Student_L1 i.Les_c3_NotEmployed_L1 i.Ydses_c5_Q2_L1 ///
    i.Ydses_c5_Q3_L1 i.Ydses_c5_Q4_L1 i.Ydses_c5_Q5_L1 ///
    i.Dhhtp_c4_CoupleChildren_L1 i.Dhhtp_c4_SingleNoChildren_L1 ///
    i.Dhhtp_c4_SingleChildren_L1 `regions' Year_transformed ///
    Year_transformed_sq Y2020 Y2021
// FI adaptation (2026-11-04, tiinasav): three exposures (see the header).
local expo FinancialDistress UnemployedToEmployed EmployedToUnemployed
local eqs Poor Fair Good VeryGood

* Exposures by sex (dgn: 0 woman, 1 man): <name>_F and <name>_M, 0 for the
* other sex, missing where the exposure is
local expo_sx ""
foreach v of local expo {
    gen double `v'_F = `v' * (dgn == 0)
    gen double `v'_M = `v' * (dgn == 1)
    local expo_sx `expo_sx' `v'_F `v'_M
}

* Sample: every exposure of the model known (the regressors' own missing
* values are dropped by gologit2, as in 05); the same for all three models
gen byte smp_H1b = 1
foreach v of local expo {
    quietly replace smp_H1b = 0 if missing(`v')
}
if ${h1x_debug_mode} == 1 {
    set seed 918274
    gen double h1x_u = runiform()
    replace smp_H1b = 0 if h1x_u >= ${h1x_debug_sample_frac}
    local itopt "iterate(50)"
}
else {
    local itopt "iterate(200)"
}


/********************************** ESTIMATION ********************************/

putexcel set "$dir_reg_out/reg_health_extended", sheet("Info") replace
putexcel A1 = "Extended health module, FI: H1 with this year's wellbeing exposures by sex", bold
putexcel A3 = "Sheet", bold
putexcel B3 = "Description", bold
putexcel A4 = "H1b"
putexcel B4 = "Generalised ordered logit of self-rated health (dhe: Poor, Fair, Good, VeryGood, Excellent): H1's regressors and pl() list plus three exposures - financial distress in t and the employment transitions unemployed -> employed and employed -> unemployed (t-1 -> t) - each split by sex (<name>_F women, <name>_M men; other regressors common to both sexes). Every exposure free across thresholds (<name>_F_<category>, <name>_M_<category>)."
putexcel A6 = "Notes:", bold
putexcel B6 = "Estimated by 14_reg_health_h1_exposures_FI.do. Employment transitions: broad definition (not employed = les_c4 3), Java semantics. Not read by FI Java yet (no FinancialDistress or sex-split exposures in Person.DoublesVariables; health runs before the labour market in the annual loop)."
putexcel set "$dir_reg_out/reg_health_extended", sheet("Gof") modify
putexcel A1 = "Goodness of fit", bold
putexcel A2 = "Model", bold
putexcel B2 = "N", bold
putexcel C2 = "Pseudo R2", bold
local gofrow 2

cap frame drop h1xfit
frame create h1xfit str10 model double(rc n r2_p ll aic bic df_m wald_chi2 wald_df wald_p max_eig min_ratio secs)
cap frame drop h1xcoef
frame create h1xcoef str10 model str10 eq str6 sex str32 term double(b se z p mean n_one par_chi2 par_p)

local first_sheet 1
xtset idperson swv
foreach mdl in H1_base H1b_u H1b {
    local add ""
    if "`mdl'" == "H1b_u" local add "`expo'"
    if "`mdl'" == "H1b"   local add "`expo_sx'"

    local t0 = clock("`c(current_date)' `c(current_time)'", "DMYhms")
    capture noisily gologit2 dhe `h1_regs' `add' ///
        if ${h1_if_condition} & smp_H1b == 1 [pw=dwt], ///
        `itopt' pl(${h1_pl_list})
    local rc = _rc
    local secs = round((clock("`c(current_date)' `c(current_time)'", "DMYhms") - `t0') / 1000)
    if `rc' != 0 {
        frame post h1xfit ("`mdl'") (`rc') (.) (.) (.) (.) (.) (.) (.) (.) (.) (.) (.) (`secs')
        continue
    }
    estimates store `mdl'

    * Raw r(table)
    matrix results = r(table)
    matrix results = results[1..6,1...]'
    if `first_sheet' == 1 putexcel set "$dir_raw_results/health/h1_exposures", sheet("`mdl'_rtable") replace
    else putexcel set "$dir_raw_results/health/h1_exposures", sheet("`mdl'_rtable") modify
    local first_sheet 0
    putexcel A1 = "`mdl' (14_reg_health_h1_exposures_FI.do), N = `e(N)'"
    putexcel A3 = matrix(results), names nformat(number_d2)

    * Fit
    local n = e(N)
    local r2 = e(r2_p)
    local ll = e(ll)
    local aic = .
    local bic = .
    local dfm = .
    capture estat ic
    if _rc == 0 {
        matrix S = r(S)
        local dfm = S[1,4]
        local aic = S[1,5]
        local bic = S[1,6]
    }

    * SimPaths input sheet: the interaction model only
    local mxe = .
    local mnr = .
    if "`mdl'" == "H1b" {
        wb_export_fv, file("$dir_reg_out/reg_health_extended") sheet("H1b") multi
        local mxe = r(max_eig)
        local mnr = r(min_ratio)
    }
    local ++gofrow
    putexcel set "$dir_reg_out/reg_health_extended", sheet("Gof") modify
    putexcel A`gofrow' = "`mdl'"
    putexcel B`gofrow' = `n'
    putexcel C`gofrow' = `r2'

    * Exposures: joint Wald test (all four equations), coefficients and the
    * test of one coefficient for all thresholds
    local wchi = .
    local wdf = .
    local wp = .
    if "`add'" != "" {
        local acc ""
        foreach e of local eqs {
            quietly test [`e']: `add', `acc'
            local acc accumulate
        }
        local wchi = r(chi2)
        local wdf = r(df)
        local wp = r(p)

        tempvar s2
        gen byte `s2' = e(sample)
        foreach v of local expo {
            if "`mdl'" == "H1b_u" local grps "All"
            else local grps "Women Men"
            foreach g of local grps {
                if "`g'" == "All" {
                    local nm "`v'"
                    local cnd "1"
                }
                if "`g'" == "Women" {
                    local nm "`v'_F"
                    local cnd "dgn == 0"
                }
                if "`g'" == "Men" {
                    local nm "`v'_M"
                    local cnd "dgn == 1"
                }
                * Weighted mean and number of observations with the exposure,
                * among the group in the model's sample
                quietly summarize `v' if `s2' & `cnd' [aw=dwt]
                local mv = r(mean)
                quietly count if `s2' & `cnd' & `v' == 1
                local n1 = r(N)
                quietly test [Poor]`nm' = [Fair]`nm' = [Good]`nm' = [VeryGood]`nm'
                local pchi = r(chi2)
                local ppar = r(p)
                foreach e of local eqs {
                    local cb = [`e']_b[`nm']
                    local cse = [`e']_se[`nm']
                    frame post h1xcoef ("`mdl'") ("`e'") ("`g'") ("`v'") (`cb') (`cse') (`cb' / `cse') ///
                        (2 * normal(-abs(`cb' / `cse'))) (`mv') (`n1') (`pchi') (`ppar')
                }
            }
        }
        drop `s2'
    }
    frame post h1xfit ("`mdl'") (0) (`n') (`r2') (`ll') (`aic') (`bic') (`dfm') ///
        (`wchi') (`wdf') (`wp') (`mxe') (`mnr') (`secs')
}

foreach fr in fit coef {
    local fn "$dir_reg_data/diag_14_`fr'_FI.dta"
    capture frame h1x`fr': quietly save "`fn'", replace
    if _rc != 0 {
        shell rm "`fn'"
        frame h1x`fr': quietly save "`fn'", replace
    }
}

/************************************ CHART ***********************************/
* FI adaptation (2026-11-04, tiinasav): the user's chart of the stand-alone
* runs, for the report (14B): the three exposures' coefficients with 95% CI
* by health threshold - unisex (H1b_u) square, women circle, men downward
* triangle (H1b); blue / red = CI above / below 0, grey = CI covers 0.
* Built from the coefficient frame, so the data in memory are not touched.
local png "$dir_reg_out/graphs/h1b_exposures_by_sex_${country}.png"
capture frame drop h1xplot
frame copy h1xcoef h1xplot
frame change h1xplot
quietly count
if r(N) > 0 {
    gen double lo = b - invnormal(0.975) * se
    gen double hi = b + invnormal(0.975) * se
    gen byte ser = cond(sex == "All", 1, cond(sex == "Women", 2, 3))
    gen byte thr = cond(eq == "Poor", 1, cond(eq == "Fair", 2, cond(eq == "Good", 3, 4)))
    * Series side by side within a threshold
    gen double x = thr + (ser - 2) * 0.22
    * 1 = CI above 0 (blue), 2 = CI below 0 (red), 3 = CI covers 0 (grey)
    gen byte sig = cond(lo > 0, 1, cond(hi < 0, 2, 3))
    * Men's marker: a downward triangle drawn as a text glyph (Stata has no
    * filled downward-triangle symbol)
    gen str4 mk = uchar(9660)
    * Common y range of the three panels, in steps of 0.5
    quietly summarize lo
    local ymin = floor(r(min) * 2) / 2
    quietly summarize hi
    local ymax = ceil(r(max) * 2) / 2
    local c1 "42 120 214"
    local c2 "220 38 38"
    local c3 "156 163 175"
    local p = 0
    foreach v in FinancialDistress UnemployedToEmployed EmployedToUnemployed {
        local ++p
        if "`v'" == "FinancialDistress"    local ttl "Financial distress"
        if "`v'" == "UnemployedToEmployed" local ttl "Unemployed → employed"
        if "`v'" == "EmployedToUnemployed" local ttl "Employed → unemployed"
        if `p' == 1 local ytl "Coefficient (log-odds)"
        else local ytl " "
        twoway ///
            (rcap hi lo x if term == "`v'" & sig == 1, lcolor("`c1'") lwidth(medthick) msize(small)) ///
            (rcap hi lo x if term == "`v'" & sig == 2, lcolor("`c2'") lwidth(medthick) msize(small)) ///
            (rcap hi lo x if term == "`v'" & sig == 3, lcolor("`c3'") lwidth(medthick) msize(small)) ///
            (scatter b x if term == "`v'" & ser == 1 & sig == 1, msymbol(S) msize(medlarge) mcolor("`c1'") mlcolor(white)) ///
            (scatter b x if term == "`v'" & ser == 1 & sig == 2, msymbol(S) msize(medlarge) mcolor("`c2'") mlcolor(white)) ///
            (scatter b x if term == "`v'" & ser == 1 & sig == 3, msymbol(S) msize(medlarge) mcolor("`c3'") mlcolor(white)) ///
            (scatter b x if term == "`v'" & ser == 2 & sig == 1, msymbol(O) msize(medlarge) mcolor("`c1'") mlcolor(white)) ///
            (scatter b x if term == "`v'" & ser == 2 & sig == 2, msymbol(O) msize(medlarge) mcolor("`c2'") mlcolor(white)) ///
            (scatter b x if term == "`v'" & ser == 2 & sig == 3, msymbol(O) msize(medlarge) mcolor("`c3'") mlcolor(white)) ///
            (scatter b x if term == "`v'" & ser == 3 & sig == 1, msymbol(none) mlabel(mk) mlabposition(0) mlabsize(medlarge) mlabcolor("`c1'")) ///
            (scatter b x if term == "`v'" & ser == 3 & sig == 2, msymbol(none) mlabel(mk) mlabposition(0) mlabsize(medlarge) mlabcolor("`c2'")) ///
            (scatter b x if term == "`v'" & ser == 3 & sig == 3, msymbol(none) mlabel(mk) mlabposition(0) mlabsize(medlarge) mlabcolor("`c3'")), ///
            title("`ttl'", position(11) size(medium) color(black)) ///
            xlabel(1 "> Poor" 2 "> Fair" 3 "> Good" 4 "> Very good", noticks labsize(small)) ///
            xscale(range(0.5 4.5)) xtitle("") ///
            ylabel(`ymin'(0.5)`ymax', angle(0) format(%3.1f) labsize(small) glcolor(gs15) glwidth(thin)) ///
            yscale(range(`ymin' `ymax')) ytitle("`ytl'", size(small)) ///
            yline(0, lcolor(gs8) lwidth(thin)) legend(off) ///
            graphregion(color(white)) plotregion(color(white) lcolor(white)) ///
            name(h1x_p`p', replace) nodraw
    }
    graph combine h1x_p1 h1x_p2 h1x_p3, rows(1) ycommon ///
        note("Point = estimate, whiskers = 95% CI. Health better than the threshold; gologit2, weights dwt." ///
        "■ Unisex (H1b_u)   ● Women   ▼ Men (H1b: exposures by sex, other regressors common)." ///
        "Blue = significant positive, red = significant negative, grey = not significant.", size(vsmall)) ///
        graphregion(color(white)) xsize(14) ysize(5.5) name(h1x_chart, replace)
    * Read-only-save workaround (CLAUDE.md): try first, remove and retry only
    * if the first export fails
    capture graph export "`png'", replace width(2800)
    if _rc != 0 {
        shell rm "`png'"
        graph export "`png'", replace width(2800)
    }
    graph drop h1x_p1 h1x_p2 h1x_p3
}
frame change default
frame drop h1xplot

global rt_secs_re14 ""
if "${rt_start_re14}" != "" global rt_secs_re14 = round((clock("`c(current_date)' `c(current_time)'", "DMYhms") - ${rt_start_re14}) / 1000)

capture log close

do "$dir_scripts/14B_reg_health_h1_exposures_summary_FI.do"
