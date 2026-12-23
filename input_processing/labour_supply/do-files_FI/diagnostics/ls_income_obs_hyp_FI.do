**************************************************************************
*           Labour supply: observed and hypothetical earnings at the
*           observed hours, employees and self-employed side by side
* AUTHORS:     Tiina Sävilammi
* LAST UPDATE: December 2026
************************************************************************
// FI adaptation (2026-11-23, tiinasav): no PL counterpart (user request
// 2026-11-23). Diagnostic only: changes nothing in the pipeline. Extends
// figure 1 of arkisto/do-files_FI/diagnostics/ls_yse_methods_FI.do (the
// self-employed only, 2026-10-13) to the employees, side by side.
//
// Question: does the earnings the hours alternatives get (b) rise with
// hours as the observed earnings (a) do? The income differences between
// the alternatives, which the utility models' income coefficients are
// estimated from, come from b.
//   a) OBSERVED monthly earnings in EUROMOD's input data: employees yem,
//      self-employed the parts of yse (00A's ls_yse_parts), annualised
//      with the months in work as script 1 does for the observed hourly
//      wage: x 12 / liwmy when liwmy is 1-11 (EUROMOD's incomes are annual
//      / 12, so part-year workers would look too low);
//   b) HYPOTHETICAL monthly earnings at the observed hours, as script 1
//      computes the earnings of an hours alternative: the wage of the
//      hours alternatives (yivwg, 08's wage) x the part-time factor
//      (ls_ptf under ls_java_min_hours_ft hours) x lhw x weeks_per_month
//      (00A, 4.348; FI adaptation (2026-12-04, tiinasav): was 4.3, as script 1).
// Persons: the labour supply sample (temp_not_flexible = 0) of script 1's
// afterheckman.dta (one row per person) with observed hours above 0.
// Self-employed = self-employment income above employment income (as
// script 1's temp_se); employees = employment income above 0 and at least
// the self-employment income. The self-employed are out of the estimation
// (4a-4d), so their panel is for comparison. Unweighted, EUR per month.
// The hours are the interview's (2022), the incomes the income year's
// (2021).
//
// Run by hand after FI master-elast.do (at least script 1) in the same
// Stata session, or let the master call it after 4d (seconds):
//   do "$do_files/diagnostics/ls_income_obs_hyp_FI.do"
// Output: $dir_reg_out/graphs/ls_income_obs_hyp_FI.png,
// $dir_reg_data/diag_11_ls_income_obs_hyp_FI.dta (slopes by worker type
// and sex), diag_11_ls_income_by_hcat_FI.dta (medians by hours class) and
// diag_11_ls_wage_lowtail_why_FI.dta (who has a very low observed hourly
// wage; 2026-11-23), all shown by 11B, and the log diag_income_obs_hyp.

local missing_globals ""
foreach g in dir_reg_out dir_reg_data local_data log ls_java_min_hours_ft ls_yse_parts fi_hrs_cat_cutoffs weeks_per_month {
    if "${`g'}" == "" local missing_globals "`missing_globals' `g'"
}
if "`missing_globals'" != "" {
    display as error "ls_income_obs_hyp_FI.do: required global(s) not set:`missing_globals'"
    display as error "Run 00A_master_conditions_FI.do and FI master-elast.do first (in this same Stata session)."
    exit 198
}

capture log close dioh
fi_log_using "${log}/diag_income_obs_hyp", replace text name(dioh)
cd "$local_data"
capture confirm file "afterheckman.dta"
if _rc != 0 {
    display as error "afterheckman.dta not found in $local_data - run script 1 of FI master-elast.do first."
    log close dioh
    exit 601
}
use afterheckman, clear
capture confirm variable lhw yem yse yivwg dgn temp_not_flexible liwmy
if _rc != 0 {
    display as error "afterheckman.dta: lhw, yem, yse, yivwg, dgn, temp_not_flexible or liwmy missing."
    log close dioh
    exit 111
}
capture confirm variable ls_ptf
if _rc != 0 gen double ls_ptf = 1
quietly keep if temp_not_flexible == 0 & lhw > 0 & !missing(lhw)
local fi_psum "0"
foreach p of global ls_yse_parts {
    capture confirm variable `p'
    if _rc != 0 {
        display as error "Part of yse `p' (ls_yse_parts, 00A) not in afterheckman.dta."
        log close dioh
        exit 111
    }
    local fi_psum "`fi_psum' + cond(missing(`p'), 0, `p')"
}
gen byte grp = .
quietly replace grp = 2 if yse > yem & !missing(yse, yem)
quietly replace grp = 1 if yem > 0 & yem >= yse & !missing(yem, yse)
label define fi_oh_grp 1 "Employees" 2 "Self-employed", replace
label values grp fi_oh_grp
quietly keep if !missing(grp)
gen double fi_mf = cond(inrange(liwmy, 1, 11), 12 / liwmy, 1)
gen double obs_a = cond(grp == 1, yem, `fi_psum') * fi_mf
gen double fi_pt = cond(lhw < ${ls_java_min_hours_ft}, ls_ptf, 1)
gen double obs_b = yivwg * fi_pt * lhw * ${weeks_per_month}
quietly keep if !missing(obs_a, obs_b)
quietly count if fi_mf > 1
display as text "Annualised with 12 / liwmy (months in work 1-11): " r(N) " persons."

* slopes by worker type and sex (and both sexes); sex 8 = both sexes, only
* those 12 months in work in the income year (liwmy 12): the interview's
* hours fit their income year better, so the gap between the slopes that
* comes from the timing of hours and incomes shrinks there
tempname ph
tempfile res
postfile `ph' byte grp byte sex long n double(slope_a se_a slope_b se_b mean_a mean_b p50_a p50_b) using `res', replace
forvalues g = 1/2 {
    foreach x in 0 1 9 8 {
        local cond "grp == `g'"
        if inlist(`x', 0, 1) local cond "`cond' & dgn == `x'"
        if `x' == 8 local cond "`cond' & liwmy == 12"
        quietly count if `cond'
        local n = r(N)
        if `n' < 3 {
            post `ph' (`g') (`x') (`n') (.) (.) (.) (.) (.) (.) (.) (.)
            continue
        }
        quietly regress obs_a lhw if `cond'
        local sa = _b[lhw]
        local ea = _se[lhw]
        quietly regress obs_b lhw if `cond'
        local sb = _b[lhw]
        local eb = _se[lhw]
        quietly summarize obs_a if `cond', detail
        local ma = r(mean)
        local pa = r(p50)
        quietly summarize obs_b if `cond', detail
        post `ph' (`g') (`x') (`n') (`sa') (`ea') (`sb') (`eb') (`ma') (r(mean)) (`pa') (r(p50))
    }
}
postclose `ph'

* FI adaptation (2026-11-23, tiinasav): medians by hours class (user
* request 2026-11-23: in place of the straight lines, are the earnings of
* the 17 / 37 / 50 hours alternatives at the level of the observed?). Hours
* classes of 00A's fi_hrs_cat_cutoffs (1-34, 35-40, 41+), weighted by dwt:
* monthly a and b, and hourly - the observed hourly wage a / (lhw x weeks_per_month)
* and the wage of the hours alternatives (yivwg x part-time factor). 11B
* adds Statistics Finland's hourly earnings of part-time and full-time
* employees (StatFin 15ax) for comparison.
capture confirm variable dwt
if _rc != 0 gen double dwt = 1
gen double ow = obs_a / (lhw * ${weeks_per_month})
gen double bw = yivwg * fi_pt
gen byte hcat = .
local fi_lo 0
local fi_k 1
foreach c of global fi_hrs_cat_cutoffs {
    quietly replace hcat = `fi_k' if lhw > `fi_lo' & lhw <= `c'
    local fi_lo `c'
    local ++fi_k
}
quietly replace hcat = `fi_k' if lhw > `fi_lo' & !missing(lhw)
local fi_ncat `fi_k'
tempname pm
tempfile med
postfile `pm' byte grp byte sex byte hcat str9 hlab long n double(med_a med_b med_ow med_bw p10_ow p10_bw) using `med', replace
local fi_lo 0
local fi_k 1
local fi_cuts "${fi_hrs_cat_cutoffs}"
forvalues h = 1/`fi_ncat' {
    local c : word `h' of `fi_cuts'
    local hl = cond("`c'" != "", "`=`fi_lo' + 1'-`c' h", "`=`fi_lo' + 1'+ h")
    if "`c'" != "" local fi_lo `c'
    forvalues g = 1/2 {
        foreach x in 0 1 9 {
            local cond "grp == `g' & hcat == `h'"
            if `x' != 9 local cond "`cond' & dgn == `x'"
            quietly count if `cond'
            local n = r(N)
            if `n' < 5 {
                post `pm' (`g') (`x') (`h') ("`hl'") (`n') (.) (.) (.) (.) (.) (.)
                continue
            }
            foreach v in obs_a obs_b ow bw {
                quietly _pctile `v' [pw = dwt] if `cond', percentiles(10 50)
                local p10_`v' = r(r1)
                local p50_`v' = r(r2)
            }
            post `pm' (`g') (`x') (`h') ("`hl'") (`n') (`p50_obs_a') (`p50_obs_b') (`p50_ow') (`p50_bw') (`p10_ow') (`p10_bw')
        }
    }
}
postclose `pm'

* FI adaptation (2026-11-23, tiinasav): who has a very low observed hourly
* wage (user's question 2026-11-23: nobody in Finland is really paid 3 EUR
* an hour). Employees only, weighted by dwt: among all and among those
* below 3 / 5 / 8 EUR an hour, the shares with fewer than 12 months in
* work, with an income-year benefit that replaces pay for part of the year
* (sickness allowance bhl00, parental allowance bma or child home care
* allowance bcc, unemployment benefits bun - layoffs included -, study
* grant bed00), with any of these, and with 35+ interview hours; and the
* low percentiles of the observed hourly wage among all employees and
* among the "clean" ones (12 months in work, none of these benefits).
local fi_bmiss ""
foreach b in bhl00 bma bcc bun bed00 {
    capture confirm variable `b'
    if _rc != 0 {
        gen double `b' = 0
        local fi_bmiss "`fi_bmiss' `b'"
    }
}
if "`fi_bmiss'" != "" display as text "NOTE: not in afterheckman.dta, counted as 0:`fi_bmiss'"
gen byte w_part = (liwmy < 12) if !missing(liwmy)
gen byte w_sick = (bhl00 > 0 & !missing(bhl00))
gen byte w_fam = ((bma > 0 & !missing(bma)) | (bcc > 0 & !missing(bcc)))
gen byte w_unemp = (bun > 0 & !missing(bun))
gen byte w_stud = (bed00 > 0 & !missing(bed00))
gen byte w_any = (w_part == 1 | w_sick | w_fam | w_unemp | w_stud)
gen byte w_ft = (lhw >= 35)
tempname pw
tempfile why
postfile `pw' str14 subset long n double(sh_part sh_sick sh_fam sh_unemp sh_stud sh_any sh_ft p1 p5 p10) using `why', replace
foreach sb in all lt3 lt5 lt8 clean {
    local cond "grp == 1 & !missing(ow)"
    if "`sb'" == "lt3" local cond "`cond' & ow < 3"
    if "`sb'" == "lt5" local cond "`cond' & ow < 5"
    if "`sb'" == "lt8" local cond "`cond' & ow < 8"
    if "`sb'" == "clean" local cond "`cond' & w_any == 0"
    quietly count if `cond'
    local n = r(N)
    if `n' == 0 {
        post `pw' ("`sb'") (0) (.) (.) (.) (.) (.) (.) (.) (.) (.) (.)
        continue
    }
    foreach w in part sick fam unemp stud any ft {
        quietly summarize w_`w' [aw = dwt] if `cond', meanonly
        local s_`w' = r(mean)
    }
    quietly _pctile ow [pw = dwt] if `cond', percentiles(1 5 10)
    post `pw' ("`sb'") (`n') (`s_part') (`s_sick') (`s_fam') (`s_unemp') (`s_stud') (`s_any') (`s_ft') (r(r1)) (r(r2)) (r(r3))
}
postclose `pw'
preserve
    use `med', clear
    gen str11 run_date = "`c(current_date)'"
    display as text _n "Medians by hours class, weighted (a, b EUR a month; ow, bw EUR an hour):"
    list grp sex hlab n med_a med_b med_ow med_bw, noobs sepby(hcat) abbreviate(8)
    fi_save "${dir_reg_data}/diag_11_ls_income_by_hcat_FI.dta", replace
    use `why', clear
    gen str11 run_date = "`c(current_date)'"
    display as text _n "Employees: who has a very low observed hourly wage (shares weighted by dwt):"
    list, noobs abbreviate(8)
    fi_save "${dir_reg_data}/diag_11_ls_wage_lowtail_why_FI.dta", replace
restore

* one panel per worker type, a common y range up to the 99th percentile
quietly _pctile obs_a, percentiles(99)
local cap = r(r1)
quietly _pctile obs_b, percentiles(99)
if r(r1) > `cap' local cap = r(r1)
local t_cap = string(`cap', "%12.0fc")
local gl ""
forvalues g = 1/2 {
    preserve
        use `res', clear
        quietly keep if grp == `g' & sex == 9
        local t_n = string(n[1], "%9.0fc")
        local t_sa = string(slope_a[1], "%9.1f")
        local t_ea = string(se_a[1], "%9.1f")
        local t_sb = string(slope_b[1], "%9.1f")
    restore
    quietly count if grp == `g' & (obs_a > `cap' | obs_b > `cap')
    local n_above = r(N)
    local gt = cond(`g' == 1, "Employees", "Self-employed (not in the estimation)")
    capture noisily twoway ///
        (scatter obs_a lhw if grp == `g' & obs_a <= `cap', msymbol(Oh) mcolor("42 120 214%60") msize(vsmall) jitter(1)) ///
        (scatter obs_b lhw if grp == `g' & obs_b <= `cap', msymbol(X) mcolor("235 104 52%60") msize(vsmall) jitter(1)) ///
        (lfit obs_a lhw if grp == `g', lcolor("42 120 214") lwidth(thick)) ///
        (lfit obs_b lhw if grp == `g', lcolor("235 104 52") lwidth(thick)), ///
        legend(order(1 "a) OBSERVED (annualised)" 2 "b) HYPOTHETICAL: 08 wage x hours" 3 "line a: `t_sa' EUR/h (SE `t_ea')" 4 "line b: `t_sb' EUR/h") cols(2) position(6) size(small)) ///
        xtitle("Observed weekly hours (lhw)") ytitle("EUR per month") ylabel(0(5000)`=ceil(`cap' / 5000) * 5000', format(%9.0fc) angle(0)) yscale(range(0 `cap')) ///
        title("`gt'", size(medium)) subtitle("n = `t_n'; `n_above' above `t_cap' EUR not drawn - the lines use all", size(small)) ///
        graphregion(color(white)) name(fi_oh_`g', replace) nodraw
    if _rc == 0 local gl "`gl' fi_oh_`g'"
}
if "`gl'" != "" {
    capture noisily graph combine `gl', cols(2) ycommon graphregion(color(white)) xsize(14) ysize(6.5) ///
        title("Observed (a) and hypothetical (b) monthly earnings at the observed hours", size(medium)) ///
        note("Labour supply sample (flexible), observed hours above 0, unweighted. a = yem (employees) or the parts of yse (self-employed) x 12 / liwmy; b = yivwg x part-time factor x lhw x 4.348. Lines: least squares; slope in EUR a month per weekly hour.", size(vsmall)) ///
        name(fi_oh, replace)
    if _rc == 0 fi_graph_export "$dir_reg_out/graphs/ls_income_obs_hyp_FI.png", width(2400) replace
}

use `res', clear
label values grp fi_oh_grp
gen str14 sexlab = cond(sex == 0, "women", cond(sex == 1, "men", cond(sex == 8, "all, 12 months", "all")))
gen double ratio = slope_a / slope_b
gen str11 run_date = "`c(current_date)'"
display as text _n "Slopes, EUR a month per weekly hour (a observed, b hypothetical), and means / medians, EUR a month:"
list grp sexlab n slope_a se_a slope_b ratio mean_a mean_b p50_a p50_b, noobs sepby(grp) abbreviate(10)
fi_save "${dir_reg_data}/diag_11_ls_income_obs_hyp_FI.dta", replace
log close dioh
