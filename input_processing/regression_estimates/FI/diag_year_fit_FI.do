/*******************************************************************************
* PROJECT:          SimPathsFI
* DO-FILE NAME:     diag_year_fit_FI.do
* DESCRIPTION:      Year-by-year fit diagnostic for the regression models.
*                    For each model given as argument, compares the weighted
*                    mean of the observed outcome with the weighted mean of
*                    the model's own prediction, year by year, in the
*                    estimation sample, and computes the difference
*                    (observed - predicted) with a 95% confidence interval.
*                    A year whose difference stands clearly apart from zero
*                    - especially a run of the last sample years drifting the
*                    same way - is the signal that the time trend does not
*                    capture that year and a year dummy (e.g. Y2022/Y2023)
*                    could be justified.
*
*                    Reads only the <model>_sample.dta files the regression
*                    scripts save to $dir_reg_data (in_sample and the
*                    prediction p / p1-pk); nothing is re-estimated. The
*                    data in memory is preserved and restored.
*
* USAGE:            do "$dir_scripts/diag_year_fit_FI.do" "U1 U2"
*                    Called by each 0XB summary report right before
*                    diag_year_fit_section_FI.do, which shows the result
*                    (since 2026-12-10; earlier the 0X_reg_*_FI.do scripts
*                    called it, so a summary run on its own showed an old
*                    result).
*
* OUTPUT:           $dir_reg_data/diag_year_fit_<model>_FI.dta (the figure is
*                    drawn from it by diag_year_fit_section_FI.do)
*
* AUTHORS:          Tiina Sävilammi
* LAST UPDATE:      December 2026 TS
********************************************************************************
* HOW TO READ
* -----------
* - A year that already has its own dummy in the model (e.g. Y2020/Y2021)
*   is fitted almost exactly by construction, so its difference is close
*   to zero and says nothing. The check is informative for years WITHOUT
*   a dummy - run it after removing the dummy being tested.
* - Many models x many years are tested; flags use a Holm correction within
*   each model (see SAVE ONE TABLE PER MODEL). Without it a few |z| > 1.96 flags are
*   expected by chance (about 1 in 20). Look for a systematic pattern
*   (several consecutive years, same sign, same model) rather than single
*   flags.
* - Ordinal models (E2a, H1) are shown per outcome category: the observed
*   share of the category vs the predicted probability of the category.
* - W1fa, W1ma, W1fb, W1mb (wages, added 2026-11-24) are linear models of the
*   log hourly wage of those with a wage: observed lwage_hour against the
*   heckman prediction conditional on a wage (ycond, lwage_hour_hat); the
*   difference is in log units (0.01 = about 1 %).
* - I1b is a linear model of log capital income: the difference is in log
*   units, not a share.
*
* HOW TO RUN STANDALONE
* ---------------------
* Run 00A_master_conditions_FI.do first in the same Stata session, then this
* file with a model list (no argument = all models). Missing sample files are
* skipped with a note.
*******************************************************************************/

// FI adaptation (2026-10-01, tiinasav): new diagnostic, requested by the user
// to check whether FI's data shows a deviation from the time trend in the
// last sample years (which would justify Y2022/Y2023-type dummies) after
// PL's Y2016/Y2018 (P1) and Y2022/Y2023 (R1b) were removed. Shown in each
// regression's own 0XB summary report.

args yf_models

local missing_globals ""
foreach g in dir_reg_data dir_reg_out country first_sim_year last_sim_year {
    if "${`g'}" == "" local missing_globals "`missing_globals' `g'"
}
if "`missing_globals'" != "" {
    display as error "diag_year_fit_FI.do: required globals not set:`missing_globals'. Run 00A_master_conditions_FI.do first."
    exit 198
}

capture mkdir "$dir_reg_out/graphs"
capture mkdir "$dir_reg_out/graphs/year_fit"

preserve


/* ============================================================
   MODEL LIST
   One entry per model: name, sample file, outcome variable, prediction
   variable stem, type (bin = binary, ord = ordinal, lin = linear).
   For ord, the prediction variables are <stem>1 ... <stem>K in the order
   of the outcome's sorted values.
   ============================================================ */
local models  "E1a E1b E2a P1 U1 U2 F1 H1 H2 HO1 R1a R1b W1fa W1ma W1fb W1mb I1a I1b FD DLS1"
if "`yf_models'" != "" local models "`yf_models'"
local f_E1a "E1a_sample"
local y_E1a "Dst"
local p_E1a "p"
local t_E1a "bin"
local f_E1b "E1b_sample"
local y_E1b "der"
local p_E1b "p"
local t_E1b "bin"
local f_E2a "E2a_sample"
local y_E2a "deh_c3_recoded"
local p_E2a "p"
local t_E2a "ord"
local f_P1  "P1_sample"
local y_P1  "dlftphm"
local p_P1  "p"
local t_P1  "bin"
local f_U1  "U1_sample"
local y_U1  "dcpen"
local p_U1  "p"
local t_U1  "bin"
local f_U2  "U2_sample"
local y_U2  "dcpex"
local p_U2  "p"
local t_U2  "bin"
local f_F1  "F1_sample"
local y_F1  "dchpd"
local p_F1  "p"
local t_F1  "bin"
local f_H1  "H1_sample"
local y_H1  "dhe"
local p_H1  "p"
local t_H1  "ord"
local f_H2  "H2_sample"
local y_H2  "dlltsd"
local p_H2  "p"
local t_H2  "bin"
local f_HO1 "HO1a_sample"
local y_HO1 "dhh_owned_ind"
local p_HO1 "p"
local t_HO1 "bin"
local f_R1a "R1a_sample"
local y_R1a "drtren"
local p_R1a "p"
local t_R1a "bin"
local f_R1b "R1b_sample"
local y_R1b "drtren"
local p_R1b "p"
local t_R1b "bin"
local f_I1a "I1_selection_sample"
local y_I1a "receives_ypncp"
local p_I1a "p"
local t_I1a "bin"
local f_I1b "I1_level_sample"
local y_I1b "ln_ypncp"
local p_I1b "p"
local t_I1b "lin"
// FI adaptation (2026-10-20, tiinasav): wellbeing models 12 (FD) and 13
// (DLS1, life satisfaction 0-10, linear); neither has year dummies.
local f_FD   "FD_sample"
local y_FD   "financial_distress"
local p_FD   "p"
local t_FD   "bin"
local f_DLS1 "DLS1_sample"
local y_DLS1 "dls"
local p_DLS1 "p"
local t_DLS1 "lin"
* FI adaptation (2026-11-24, tiinasav): the four wage equations of
* 08_reg_wages_FI.do (user request 2026-11-24: the wages had no year-by-year
* check). Their sample files keep the whole panel, so s_<model> picks each
* equation's own estimation sample (in_sample_<x>, heckman's e(sample),
* which includes the selection equation's persons without a wage); the
* prediction lwage_hour_hat exists only for the persons each equation
* predicts for (W1fa / W1ma: not working in the previous wave), and rows
* without an observed wage drop out with yfit_r missing.
local f_W1fa "Female_NPW_sample"
local y_W1fa "lwage_hour"
local p_W1fa "lwage_hour_hat"
local t_W1fa "lin"
local s_W1fa "in_sample_fnpw == 1 & dgn == 0 & previouslyWorking == 0"
local f_W1ma "Male_NPW_sample"
local y_W1ma "lwage_hour"
local p_W1ma "lwage_hour_hat"
local t_W1ma "lin"
local s_W1ma "in_sample_mnpw == 1 & dgn == 1 & previouslyWorking == 0"
local f_W1fb "Female_PW_sample"
local y_W1fb "lwage_hour"
local p_W1fb "lwage_hour_hat"
local t_W1fb "lin"
local s_W1fb "in_sample_fpw == 1 & dgn == 0"
local f_W1mb "Male_PW_sample"
local y_W1mb "lwage_hour"
local p_W1mb "lwage_hour_hat"
local t_W1mb "lin"
local s_W1mb "in_sample_mpw == 1 & dgn == 1"

* Years that have their OWN dummy in each model's current estimation command
* (0X_reg_*_FI.do). These years fit almost exactly by construction, so they
* are drawn in a different colour and never flagged. Keep in sync with the
* estimation commands when year dummies are added or removed.
local dy_E1a "2020 2021"
local dy_E1b "2020 2021"
local dy_E2a "2020 2021"
local dy_P1  "2020 2021"
local dy_U1  "2020 2021"
local dy_U2  "2020 2021"
local dy_F1  "2020 2021"
local dy_H1  "2020 2021"
local dy_H2  "2020 2021"
local dy_HO1 "2020 2021"
local dy_R1a "2020 2021"
local dy_R1b "2020 2021"
* I1a/I1b: Y2020/Y2021 are in the command but are all-zero (stm is not
* converted to two digits in 09_reg_income_FI.do, see TODO.md), so Stata
* drops them - no year actually has its own dummy yet.
local dy_W1fa "2020 2021"
local dy_W1ma "2020 2021"
local dy_W1fb "2020 2021"
local dy_W1mb "2020 2021"
local dy_I1a ""
local dy_I1b ""
local dy_FD ""
local dy_DLS1 ""


/* ============================================================
   YEAR-BY-YEAR MEANS
   Results are posted to a tempfile (Stata's own temp directory, local
   disk), so the FUSE read-only workaround is only needed for the final
   saves below.
   ============================================================ */
tempname post
tempfile results
postfile `post' str8 model str12 cat byte catk int year long n byte dummy ///
    double(obs pred diff se z se_pred) using "`results'", replace

local done_models ""
foreach m of local models {
    * FI adaptation (2026-12-10, tiinasav): remove this model's previous
    * table first, and the PNG figure of earlier versions. A model skipped
    * below then leaves no table, and the report says it is missing instead
    * of showing an old one (on 2026-12-10 05B showed a figure in the style
    * of 2026-10-01).
    capture confirm file "$dir_reg_out/graphs/year_fit/year_fit_`m'_FI.png"
    if _rc == 0 shell rm "$dir_reg_out/graphs/year_fit/year_fit_`m'_FI.png"
    capture confirm file "$dir_reg_data/diag_year_fit_`m'_FI.dta"
    if _rc == 0 shell rm "$dir_reg_data/diag_year_fit_`m'_FI.dta"
    capture confirm file "$dir_reg_data/`f_`m''.dta"
    if _rc != 0 {
        display as text "diag_year_fit_FI.do: `f_`m''.dta not found - `m' skipped."
        continue
    }
    use "$dir_reg_data/`f_`m''", clear
    capture confirm variable in_sample stm `y_`m''
    if _rc != 0 {
        display as text "diag_year_fit_FI.do: in_sample, stm or `y_`m'' missing in `f_`m'' - `m' skipped."
        continue
    }
    * FI adaptation (2026-11-24, tiinasav): a model's own sample condition
    * s_<model> where in_sample is not its estimation sample (the wages)
    local ssel "in_sample == 1"
    if `"`s_`m''"' != "" local ssel `"`s_`m''"'
    capture keep if `ssel'
    if _rc != 0 {
        display as text "diag_year_fit_FI.do: sample condition `ssel' failed in `f_`m'' - `m' skipped."
        continue
    }
    * stm is two-digit (years since 2000) in 01-07 and four-digit in 09.
    gen int yfit_year = cond(stm < 100, 2000 + stm, stm)
    capture confirm variable dwt
    if _rc == 0 local wexp "[pw=dwt]"
    else local wexp ""

    * Categories: one pass for bin/lin, one pass per outcome level for ord.
    if "`t_`m''" == "ord" {
        quietly levelsof `y_`m'', local(levs)
    }
    else local levs "all"

    local k = 0
    foreach lv of local levs {
        local ++k
        capture drop yfit_y yfit_p yfit_r
        if "`t_`m''" == "ord" {
            capture confirm variable `p_`m''`k'
            if _rc != 0 continue
            gen double yfit_y = (`y_`m'' == `lv') if !missing(`y_`m'')
            gen double yfit_p = `p_`m''`k'
            local catname : label (`y_`m'') `lv'
        }
        else {
            capture confirm variable `p_`m''
            if _rc != 0 continue
            gen double yfit_y = `y_`m''
            gen double yfit_p = `p_`m''
            local catname "all"
        }
        gen double yfit_r = yfit_y - yfit_p
        forvalues yr = $first_sim_year/$last_sim_year {
            quietly count if yfit_year == `yr' & !missing(yfit_r)
            if r(N) < 2 continue
            local nobs = r(N)
            capture quietly mean yfit_y yfit_p yfit_r `wexp' if yfit_year == `yr'
            if _rc != 0 continue
            matrix B = e(b)
            matrix V = e(V)
            local se = sqrt(V[3,3])
            local z = cond(`se' > 0, B[1,3] / `se', .)
            local isdum : list yr in dy_`m'
            post `post' ("`m'") ("`catname'") (`k') (`yr') (`nobs') (`isdum') ///
                (B[1,1]) (B[1,2]) (B[1,3]) (`se') (`z') (sqrt(V[2,2]))
        }
    }
    local done_models "`done_models' `m'"
}
postclose `post'


/* ============================================================
   SAVE ONE TABLE PER MODEL
   ============================================================ */
use "`results'", clear
* FI adaptation (2026-11-25, tiinasav): a run where no model gave a
* year-by-year mean (every model skipped - see the "skipped" lines above)
* used to stop further down with an egen error; stop here with a message,
* without an error, so the calling script (e.g. 08) goes on.
if _N == 0 {
    display as error "diag_year_fit_FI.do: no year-by-year means for `models' - see the skipped lines above; year-fit tables and figures not written."
    restore
    exit
}
gen double lo = diff - 1.96 * se
gen double hi = diff + 1.96 * se
* FI adaptation (2026-10-02, tiinasav): 95% CI of the predicted weighted
* mean (se_pred = its standard error from the same "mean" call), drawn as a
* band in the upper panel instead of the predicted point estimate, at the
* user's request.
gen double pred_lo = pred - 1.96 * se_pred
gen double pred_hi = pred + 1.96 * se_pred
label var se_pred "Standard error of the predicted weighted mean"
* FI adaptation (2026-10-01, tiinasav): multiple-testing correction, at the
* user's request. About 15 models x 13 years are tested, so with a plain
* |z| > 1.96 rule a few years are flagged by chance in every run. Holm's
* step-down method (controls the family-wise error rate at 5%, uniformly
* more powerful than Bonferroni) is applied within each model: the family
* is all of that model's years without their own dummy (and, for ordinal
* models, all categories x years). Years with their own dummy fit by
* construction, so they are not tested and never flagged.
*   p_raw  = two-sided normal p-value of z
*   p_holm = Holm-adjusted p: sort the family's p_raw ascending, multiply
*            the k-th smallest by (m - k + 1), cap at 1 and take the running
*            maximum so the adjusted values stay monotone.
gen double p_raw = 2 * normal(-abs(z)) if dummy == 0 & !missing(z)
* FI adaptation (2026-11-25, tiinasav): count with by/sum instead of
* egen total() - the user's 08 run of 2026-11-25 stopped on this line with
* "variable __000002 not found" (egen's own temporary variable).
gen byte fi_has_p = !missing(p_raw)
bysort model: gen int m_tests = sum(fi_has_p)
by model: replace m_tests = m_tests[_N]
drop fi_has_p
bysort model (p_raw): gen int p_rank = _n if !missing(p_raw)
gen double p_holm = min(1, (m_tests - p_rank + 1) * p_raw) if !missing(p_raw)
* Running maximum within model in ascending p_raw order (max() ignores
* missing, so the first row keeps its own value).
bysort model (p_raw): replace p_holm = max(p_holm, p_holm[_n-1]) if _n > 1 & !missing(p_raw)
gen byte flag = (p_holm < 0.05) if !missing(p_holm)
replace flag = 0 if missing(flag)
label var catk "Outcome category in model order (1 = lowest)"
label var dummy "Year has its own dummy in the model"
label var diff "Observed - predicted (weighted mean)"
label var p_raw "Two-sided p-value of z (unadjusted)"
label var p_holm "Holm-adjusted p-value within model"
label var m_tests "Number of tests in the model's Holm family"
label var flag "Significant after Holm correction (p_holm < 0.05)"
sort model catk year
tempfile allres
quietly save "`allres'"
foreach m of local done_models {
    use "`allres'", clear
    quietly keep if model == "`m'"
    capture quietly save "$dir_reg_data/diag_year_fit_`m'_FI.dta", replace
    if _rc != 0 {
        shell rm "$dir_reg_data/diag_year_fit_`m'_FI.dta"
        quietly save "$dir_reg_data/diag_year_fit_`m'_FI.dta", replace
    }
}
use "`allres'", clear


// FI adaptation (2026-12-10, tiinasav): the figures are no longer drawn
// here. diag_year_fit_section_FI.do draws them in the report as inline SVG
// from the tables saved above (the Stata PNG's panels were too small for the
// five categories of H1, and an old PNG could be left in the report).

restore
display as text "diag_year_fit_FI.do: done for`done_models'"
