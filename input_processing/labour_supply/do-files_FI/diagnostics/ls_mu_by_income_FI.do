**************************************************************************
*           Labour supply: marginal utility of income by income level
*           and hours (one figure per utility model L1-L7)
* AUTHORS:     Tiina Sävilammi
* LAST UPDATE: November 2026
************************************************************************
// FI adaptation (2026-10-07, tiinasav): no PL counterpart. Diagnostic only:
// changes nothing in the production pipeline.
//
// The marginal utility of income (MU) is computed from the income terms of
// the estimated utility function only:
//   MU = b(IncomeDiv100) + 2 b(IncomeSqDiv10000) x income/100
//        + b(<Sex>Leisure_IncomeDiv100) x leisure,   leisure = 168 - hours
// Couples (L3) add both partners' leisure x income terms. MU is per 100 EUR
// of monthly household disposable income. Leisure enters only through the
// leisure x income interaction; the other leisure terms, Hrs_40plus and the
// work-history casevars do not depend on income and drop out of MU.
//
// For each model L1-L7: MU at the 5th, 25th, 50th, 75th and 96th percentile
// of household disposable income (hhcon) at the chosen alternative of the
// model's estimation sample, one line per working hours level (part-time,
// full-time, extra hours = FI's representative hours lhw_rep_1/2/3_g, 17 /
// 37 / 50). Couples: both partners at the same hours level. A sensible
// model has MU roughly positive at least at full-time hours over the
// usual income range: more income is worth something.
// FI adaptation (2026-10-16, tiinasav): x axis = income in EUR, the five
// percentiles marked by dotted lines (user request: the usual way to draw
// MU; equally spaced percentiles made the straight MU lines look bent).
// FI adaptation (2026-10-07, tiinasav): the y axis always includes 0 (the
// dashed line), so a curve's distance from zero is visible in every model;
// legend on the right, one row per line (the couples' labels overlapped).
//
// FI adaptation (2026-10-12, tiinasav): also the marginal utility of
// leisure (user request), as 4a-4d compute dU_lei: MU(leisure) =
// b(<Sex>Leisure) + 2 b(<Sex>LeisureSq) x leisure + b(<Sex>Leisure_IncomeDiv100)
// x income/100, per hour of weekly leisure; couples (L3) add
// b(MaleLeisure_FemaleLeisure) x the partner's leisure (4c since 2026-10-06)
// and get two figures, the man's and the woman's leisure (L3m, L3f). Same
// grid as the income figures; it should be positive: one more hour of
// leisure is worth something. The drawing is shared (fi_mu_draw).
//
// Run by hand in the same Stata session after FI master-elast.do (seconds,
// no EUROMOD run, no estimation), or let the master call it after 4d:
//   do "$do_files/diagnostics/ls_mu_by_income_FI.do"
// Reads $dir_reg_out/labour_supply/reg_labourSupplyUtility.xlsx and the
// estimation samples in $local_data. Output:
// $dir_reg_out/graphs/ls_mu_income_<L1-L7>_FI.png and
// ls_mu_leisure_<L1, L2, L3m, L3f, L4-L7>_FI.png (shown by 11B, section 3f)
// and the log diag_mu_income (the MU values).

local missing_globals ""
foreach g in dir_reg_out local_data log impmethod lhw_rep_1_0 lhw_rep_2_0 lhw_rep_3_0 lhw_rep_1_1 lhw_rep_2_1 lhw_rep_3_1 {
    if "${`g'}" == "" local missing_globals "`missing_globals' `g'"
}
if "`missing_globals'" != "" {
    display as error "ls_mu_by_income_FI.do: required global(s) not set:`missing_globals'"
    display as error "Run 00A_master_conditions_FI.do and FI master-elast.do first (in this same Stata session)."
    exit 198
}

capture log close
fi_log_using "${log}/diag_mu_income", replace
clear all
cd "$local_data"

capture program drop fi_mu_coef
program define fi_mu_coef, rclass
    * Coefficient of one regressor on the sheet in memory (A = name,
    * B = coefficient); missing if the regressor is not on the sheet.
    args name
    local b .
    forvalues i = 2/`=_N' {
        if A[`i'] == "`name'" local b = B[`i']
    }
    return scalar b = `b'
end

capture program drop fi_mu_draw
program define fi_mu_draw
    * FI adaptation (2026-10-12, tiinasav): the drawing and export of one MU
    * figure (3 hours lines over 5 income percentiles), shared by the income
    * and the leisure figures; was inline in fi_mu_one.
    * FI adaptation (2026-10-16, tiinasav): x axis = income in EUR (user
    * request: the usual way to draw a marginal utility; MU is linear in
    * income, which equally spaced percentiles bent), the percentiles marked
    * by dotted vertical lines labelled at the top (pctl = their incomes).
    syntax varname, file(string) title(string) subtitle(string) ytitle(string) note(string) yformat(string) l1(string) l2(string) l3(string) pctl(string) gname(string)
    quietly summarize `varlist', meanonly
    local ytop = max(r(max), 0)
    local ybot = min(r(min), 0)
    local ytxt = `ytop' + 0.06 * (`ytop' - `ybot')
    local xt ""
    local pp "5 25 50 75 96"
    forvalues k = 1/5 {
        local p : word `k' of `pp'
        local x : word `k' of `pctl'
        local xt `"`xt' text(`ytxt' `x' "p`p'", place(c) size(vsmall) color(gs7))"'
    }
    twoway (connected `varlist' inc if lev == 1, lcolor("245 158 11") mcolor("245 158 11") msymbol(O)) ///
        (connected `varlist' inc if lev == 2, lcolor("42 120 214") mcolor("42 120 214") msymbol(D)) ///
        (connected `varlist' inc if lev == 3, lcolor("220 38 38") mcolor("220 38 38") msymbol(T)), ///
        yline(0, lcolor(black) lpattern(dash)) yscale(range(`ybot' `ytxt')) ylabel(#6, angle(0) format(`yformat')) ///
        xline(`pctl', lcolor(gs12) lpattern(dot)) `xt' ///
        xlabel(#6, labsize(small) format(%9.0fc)) ///
        xtitle("Household disposable income, EUR per month (dotted lines: percentiles of the sample)") ///
        ytitle("`ytitle'") ///
        legend(order(1 "Part-time `l1'" 2 "Full-time `l2'" 3 "Extra hours `l3'") cols(1) position(3) size(small)) ///
        title("`title'", size(medium)) ///
        subtitle("`subtitle'", size(small)) ///
        note("`note'", size(vsmall)) ///
        graphregion(color(white)) xsize(10) ysize(6) name(`gname', replace)
    local gf "$dir_reg_out/graphs/`file'"
    capture graph export "`gf'", width(1800) replace
    if _rc != 0 {
        shell rm "`gf'"
        graph export "`gf'", width(1800) replace
    }
end

capture program drop fi_mu_one
program define fi_mu_one
    * One utility model: sheet, sample file, short name for the graph file,
    * title, condition selecting the model's sex ("" = all), sex of the
    * sheet's own leisure terms (Female / Male; "Couples" = both partners).
    args sheet file tag title sexcond sexw
    local wb "$dir_reg_out/labour_supply/reg_labourSupplyUtility.xlsx"
    * FI adaptation (2026-10-07, tiinasav): the same import as 11B's
    * write_ls_sheet_section; a first version with cellrange(A1:B200) failed
    * on every sheet of the real file (log diag_mu_income, 2026-10-07).
    capture import excel `"`wb'"', sheet("`sheet'") clear
    if _rc != 0 {
        display as error "`wb': sheet `sheet' could not be read (import excel rc = " _rc ") - `tag' skipped."
        exit
    }
    quietly destring B, replace force
    fi_mu_coef IncomeDiv100
    local b1 = r(b)
    fi_mu_coef IncomeSqDiv10000
    local b2 = r(b)
    * FI adaptation (2026-10-12, tiinasav): also the leisure terms, for the
    * marginal utility of leisure (user request): <Sex>Leisure and
    * <Sex>LeisureSq; couples also MaleLeisure_FemaleLeisure
    if "`sexw'" == "Couples" {
        fi_mu_coef MaleLeisure_IncomeDiv100
        local bm = r(b)
        fi_mu_coef FemaleLeisure_IncomeDiv100
        local bf = r(b)
        local b3 = 0
        fi_mu_coef MaleLeisure
        local bmL = r(b)
        fi_mu_coef MaleLeisureSq
        local bmLL = r(b)
        fi_mu_coef FemaleLeisure
        local bfL = r(b)
        fi_mu_coef FemaleLeisureSq
        local bfLL = r(b)
        fi_mu_coef MaleLeisure_FemaleLeisure
        local bmf = r(b)
        local bL = 0
        local bLL = 0
    }
    else {
        fi_mu_coef `sexw'Leisure_IncomeDiv100
        local b3 = r(b)
        local bm = 0
        local bf = 0
        fi_mu_coef `sexw'Leisure
        local bL = r(b)
        fi_mu_coef `sexw'LeisureSq
        local bLL = r(b)
        local bmL = 0
        local bmLL = 0
        local bfL = 0
        local bfLL = 0
        local bmf = 0
    }
    if missing(`b1') | missing(`b2') | missing(`b3') | missing(`bm') | missing(`bf') {
        display as error "`sheet': an income term is missing from the sheet - `tag' skipped."
        exit
    }
    local lei_ok = !missing(`bL') & !missing(`bLL') & !missing(`bmL') & !missing(`bmLL') & !missing(`bfL') & !missing(`bfLL') & !missing(`bmf')
    if !`lei_ok' display as error "`sheet': a leisure term is missing from the sheet - no leisure figure for `tag'."

    * income percentiles: chosen alternative of the estimation sample
    capture use `"`file'"', clear
    if _rc != 0 {
        display as text "`file' not found - `tag' skipped."
        exit
    }
    capture confirm variable sim_flag
    if _rc == 0 quietly keep if sim_flag == 0
    if `"`sexcond'"' != "" quietly keep if `sexcond'
    capture confirm variable temp_choicehh hhcon
    if _rc != 0 {
        display as error "`file': temp_choicehh or hhcon missing - `tag' skipped."
        exit
    }
    quietly keep if temp_choicehh == 1
    * FI adaptation (2026-11-20, tiinasav): the estimation samples and
    * income of 4a-4d since 2026-11-20 - the self-employed out (temp_se),
    * and in the adult children's file the inactive (les 7) out and the
    * child's own disposable income (ils_dispy) as the income
    capture confirm variable temp_se
    if _rc == 0 quietly drop if temp_se == 1
    if strpos(`"`file'"', "dropped_sample") > 0 {
        quietly drop if les == 7
        quietly replace hhcon = ils_dispy
    }
    quietly count
    local n = r(N)
    _pctile hhcon, percentiles(5 25 50 75 96)
    forvalues k = 1/5 {
        local inc`k' = r(r`k')
    }

    * MU grid: 3 hours levels x 5 income percentiles
    clear
    quietly set obs 15
    gen byte lev = ceil(_n / 5)
    gen byte pos = _n - 5 * (lev - 1)
    gen double inc = .
    forvalues k = 1/5 {
        quietly replace inc = `inc`k'' if pos == `k'
    }
    local g = cond("`sexw'" == "Male", 1, 0)
    gen double mu = .
    * FI adaptation (2026-10-12, tiinasav): marginal utility of one more hour
    * of weekly leisure, as 4a-4d's dU_lei: b(leisure) + 2 b(leisure sq) x
    * leisure + b(leisure x income) x income/100; couples (4c's dU_lei_male /
    * dU_lei_female) + b(MaleLeisure_FemaleLeisure) x the partner's leisure
    gen double mul = .
    gen double mul_m = .
    gen double mul_f = .
    forvalues h = 1/3 {
        if "`sexw'" == "Couples" {
            local Lm = 168 - ${lhw_rep_`h'_1}
            local Lf = 168 - ${lhw_rep_`h'_0}
            quietly replace mu = `b1' + 2 * `b2' * inc / 100 + `bm' * `Lm' + `bf' * `Lf' if lev == `h'
            quietly replace mul_m = `bmL' + 2 * `bmLL' * `Lm' + `bm' * inc / 100 + `bmf' * `Lf' if lev == `h'
            quietly replace mul_f = `bfL' + 2 * `bfLL' * `Lf' + `bf' * inc / 100 + `bmf' * `Lm' if lev == `h'
            local hl`h' "${lhw_rep_`h'_1} h / ${lhw_rep_`h'_0} h (man / woman)"
        }
        else {
            local L = 168 - ${lhw_rep_`h'_`g'}
            quietly replace mu = `b1' + 2 * `b2' * inc / 100 + `b3' * `L' if lev == `h'
            quietly replace mul = `bL' + 2 * `bLL' * `L' + `b3' * inc / 100 if lev == `h'
            local hl`h' "${lhw_rep_`h'_`g'} h"
        }
    }
    display as text _n "`title': N = `n' (chosen alternative); b(income) = `b1', b(income sq) = `b2', b(leisure x income) = `b3' (couples: men `bm', women `bf')"
    display as text "Leisure terms: b(leisure) = `bL', b(leisure sq) = `bLL' (couples: men `bmL' / `bmLL', women `bfL' / `bfLL', man x woman leisure `bmf')"
    list lev pos inc mu mul mul_m mul_f, noobs sep(5)

    local xl ""
    forvalues k = 1/5 {
        local v = string(`inc`k'', "%12.2f")
        local xl "`xl' `v'"
    }
    fi_mu_draw mu, file("ls_mu_income_`tag'_FI.png") gname("fi_mu_`tag'") ///
        title("`title' (N = `n')") subtitle("Should be roughly positive at full-time hours: above the dashed line") ///
        ytitle("Marginal utility of 100 EUR") yformat("%6.3f") ///
        note("MU = b(income) + 2 b(income sq) x income/100 + b(leisure x income) x (168 - hours). Source: reg_labourSupplyUtility.xlsx, sheet `sheet'; `file'.") ///
        l1("`hl1'") l2("`hl2'") l3("`hl3'") pctl("`xl'")
    if !`lei_ok' exit
    local lsub "Should be positive: one more hour of leisure a week is worth something"
    if "`sexw'" == "Couples" {
        fi_mu_draw mul_m, file("ls_mu_leisure_`tag'm_FI.png") gname("fi_mul_`tag'm") ///
            title("`title', man's leisure (N = `n')") subtitle("`lsub'") ///
            ytitle("Marginal utility of 1 hour of leisure a week") yformat("%7.4f") ///
            note("MU = b(MaleLeisure) + 2 b(MaleLeisureSq) x leisure + b(MaleLeisure x income) x income/100 + b(MaleLeisure x FemaleLeisure) x woman's leisure; leisure = 168 - hours. Sheet `sheet'; `file'.") ///
            l1("`hl1'") l2("`hl2'") l3("`hl3'") pctl("`xl'")
        fi_mu_draw mul_f, file("ls_mu_leisure_`tag'f_FI.png") gname("fi_mul_`tag'f") ///
            title("`title', woman's leisure (N = `n')") subtitle("`lsub'") ///
            ytitle("Marginal utility of 1 hour of leisure a week") yformat("%7.4f") ///
            note("MU = b(FemaleLeisure) + 2 b(FemaleLeisureSq) x leisure + b(FemaleLeisure x income) x income/100 + b(MaleLeisure x FemaleLeisure) x man's leisure; leisure = 168 - hours. Sheet `sheet'; `file'.") ///
            l1("`hl1'") l2("`hl2'") l3("`hl3'") pctl("`xl'")
    }
    else {
        fi_mu_draw mul, file("ls_mu_leisure_`tag'_FI.png") gname("fi_mul_`tag'") ///
            title("`title', leisure (N = `n')") subtitle("`lsub'") ///
            ytitle("Marginal utility of 1 hour of leisure a week") yformat("%7.4f") ///
            note("MU = b(leisure) + 2 b(leisure sq) x leisure + b(leisure x income) x income/100; leisure = 168 - hours. Source: reg_labourSupplyUtility.xlsx, sheet `sheet'; `file'.") ///
            l1("`hl1'") l2("`hl2'") l3("`hl3'") pctl("`xl'")
    }
end

local w "${impmethod}"
fi_mu_one Single_female     "singles_indep_wage`w'.dta"                "L1" "L1 single women (4a)"                 "dgn == 0" Female
fi_mu_one Single_male       "singles_indep_wage`w'.dta"                "L2" "L2 single men (4a)"                   "dgn == 1" Male
fi_mu_one Couples           "couples_wage`w'.dta"                      "L3" "L3 couples (4c)"                      ""         Couples
fi_mu_one SingleDep_Females "singles_dep_wage`w'.dta"                  "L4" "L4 women, partner not flexible (4b)"  "dgn == 0" Female
fi_mu_one SingleDep_Males   "singles_dep_wage`w'.dta"                  "L5" "L5 men, partner not flexible (4b)"    "dgn == 1" Male
fi_mu_one SingleAC_Females  "singles_indep_wage`w'-dropped_sample.dta" "L6" "L6 adult children, women (4d)"        "dgn == 0" Female
fi_mu_one SingleAC_Males    "singles_indep_wage`w'-dropped_sample.dta" "L7" "L7 adult children, men (4d)"          "dgn == 1" Male

log close
