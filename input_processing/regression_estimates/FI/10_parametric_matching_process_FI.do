********************************************************************************
* PROJECT:  		SimPaths EU
* SECTION:			Partnership formation
* OBJECT: 			Estimates for the parametric couple matching process
* AUTHORS:			Daria Popova, Justin van de Ven, Ashley Burdett, Tiina Sävilammi
* LAST UPDATE:		December 2026 (TS)
* COUNTRY: 			Finland
********************************************************************************
* FI adaptation (2026-08-01, tiinasav): ported from
* input_processing/regression_estimates/PL/10_parametric_matching_process_PL.do.
* Structural port only - no changes to the matching-process logic (variables
* merged/renamed/kept are unchanged from the PL original). Save calls updated
* to follow the read-only-save capture/retry workaround (see CLAUDE.md), and
* the putexcel output filename now uses ${country} instead of a hardcoded
* "PL" suffix.
********************************************************************************

clear all
* FI adaptation (2026-09-25, tiinasav): start time of this script, for the run time
* shown in 10B_parametric_matching_process_summary_FI.do's report (computed right before that call).
global rt_start_re10 = clock("`c(current_date)' `c(current_time)'", "DMYhms")
set more off
set mem 200m
set type double
//set maxvar 120000
set maxvar 30000

* FI adaptation (2026-08-03, tiinasav): this script has no e(b)/e(V)
* regression command at all - it only computes sample moments (mean/
* variance/covariance) and a correlation of the age/wage differentials
* between newly matched partners, then writes them via putexcel. So there
* is no "model" to loop over the way 01/02 do (one row per probit/logit
* spec) - instead this frame holds one row per computed summary statistic,
* reusing the same generic column schema as 01/02's own diagreg frame (see
* those files' own frame setup near their top) so
* 10B_parametric_matching_process_summary_FI.do can read it with the same
* table-building code. chi2/loglik/stability_max_eig/stability_min_ratio
* don't apply here (no VCV eigenvalue check is possible without an e(V))
* and are left missing throughout; if_condition holds a description of the
* actual analysis sample (there is no single ${..._if_condition} global for
* this script); spec_cmdline holds the literal Stata command that produced
* that row's own value.
cap frame drop diagreg
frame create diagreg
frame diagreg {
    gen str16 process = ""
    gen double n = .
    gen str32 fit_stat_name = ""
    gen double fit_stat_value = .
    gen double chi2 = .
    gen double loglik = .
    gen strL if_condition = ""
    gen strL spec_cmdline = ""
    gen double stability_max_eig = .
    gen double stability_min_ratio = .
}


* Call dataset with Heckman estimates
* NOTE: this loads 08_reg_wages_${country}.do's own final save output
* (produced earlier in the same pipeline run - do-call order is enforced by
* 00_master_regression_estimates_FI.do), not the $dir_input_data blocker file
* that 01-09 depend on, so no $dir_input_data guard is needed here.
use "$dir_reg_data/${country}-_pooled_ipop2.dta", clear
// FI adaptation (2026-12-21, tiinasav): 08 keeps only the estimation years
// first_sim_year - 1 to last_sim_year (00A, program re_estimation_years) before it
// saves this file, so 10 uses the same years. Checked here; in this file 08
// has centred stm on 2000 and swv on 2010, so stm + 2000 is the year.
quietly count if stm + 2000 > ${last_sim_year} & !missing(stm)
if r(N) > 0 {
    display as error "10_parametric_matching_process_FI.do: " r(N) " rows after last_sim_year (${last_sim_year}) in 08's data. Rerun 08_reg_wages_FI.do."
    exit 459
}

sort idperson stm
xtset idperson stm
gen newMarriage = (idpartner > 0 & idpartner<.) & ///
	(l.idpartner <= 0 | l.idpartner >= .)
* FI adaptation (2026-12-11, tiinasav): newMarriage is also 1 when the
* person has no row in the previous wave (the first wave of the rotating
* panel, or a gap), because l.idpartner is then missing (no partner is -9
* in this data, 02_create_variables_FI.do). A couple that has lived
* together for years therefore counts as newly matched in its first panel
* wave. The line is inherited unchanged from PL and the computation below
* is not changed here; newm_prevobs only records whether the previous wave
* was observed, so that 10B can show the parameters of the two groups
* separately.
gen byte newm_rowobs = 1
gen byte newm_prevobs = (L.newm_rowobs == 1)
drop newm_rowobs

* FI adaptation (2026-08-01, tiinasav): applied the read-only-save
* capture/retry workaround (CLAUDE.md) in place of a plain `save ..., replace`.
capture quietly save "$dir_reg_data/parametricUnionDataset", replace
if _rc != 0 {
	shell rm "$dir_reg_data/parametricUnionDataset.dta"
	quietly save "$dir_reg_data/parametricUnionDataset", replace
}


* 2. Use wages predicted using wage equation:

sum pred_hourly_wage if dgn == 0
sum pred_hourly_wage if dgn == 1

gen predictedWage = pred_hourly_wage

*3. Keep only those above 18 as that's the minimum age to get married in the
* simulation

keep if dag >= ${age_form_partnership}

*4. Look at newly matched couples in the initial population
* (this requires the longitudinal component).
*This has been added to the input data file as newMarriage variable

* FI adaptation (2026-08-01, tiinasav): `partners' is a genuine Stata
* tempfile (session-scoped, not a persistent path on the FUSE mount), so the
* read-only-save workaround does not apply to the `save `partners', replace'
* call below - left unchanged from the PL original.
tempfile partners

preserve

keep if dgn == 0 //All partners female
keep stm idperson idhh dgn dag predictedWage
rename idperson idpartner
rename dag dagPartner
rename predictedWage predictedWagePartner
rename dgn dgnPartner
save `partners', replace

restore

//Keep only newly matched people
drop if idpartner < 0 | missing(idpartner)
keep if newMarriage
keep if dgn == 1

merge 1:1 stm idpartner using `partners', keep(matched)


* 4. Look at the difference in wage and age of the newly matched couples
*The first partner should probably always have the same gender, so calculate
* the difference between male - female

gen dagDifference = dag - dagPartner
gen predictedWageDifference = predictedWage - predictedWagePartner
drop if missing(dagDifference) | missing(predictedWageDifference)

* FI adaptation (2026-08-03, tiinasav): capture the final analysis-sample
* size for 10B_parametric_matching_process_summary_FI.do's own diagreg
* frame (see the frame setup near the top of this file) - this is the same
* sample every statistic below is computed on, so one capture here covers
* every row appended at the end of this file.
local diagreg_n = _N

* FI adaptation (2026-12-11, tiinasav): the couple-level analysis sample for
* 10B's distribution tables, normality checks, year-by-year moments and the
* comparison with Statistics Finland's marriage ages (user request
* 2026-12-11). EU-SILC-based, so it stays in $dir_reg_data on the server,
* like parametricUnionDataset above.
preserve
keep stm idperson idpartner newm_prevobs dag dagPartner predictedWage ///
    predictedWagePartner dagDifference predictedWageDifference
capture quietly save "$dir_reg_data/diag_10_couples_FI.dta", replace
if _rc != 0 {
    shell rm "$dir_reg_data/diag_10_couples_FI.dta"
    quietly save "$dir_reg_data/diag_10_couples_FI.dta", replace
}
restore

* 5. Plot the distribution of wage and age differentials against a normal
* distribution

* FI adaptation (2026-08-03, tiinasav): these two hist calls were commented
* out in the PL original. Turned into real, capture-wrapped diagnostics for
* 10B_parametric_matching_process_summary_FI.do - these are the two
* differentials the whole matching process is built on, so a look at their
* distributions is a natural diagnostic. Always capture-wrapped so a
* missing display driver in a headless/batch Stata session never blocks
* the actual parameter computation below.
capture quietly histogram dagDifference, frequency normal ///
    title("Age difference of newly matched partners") ///
    xtitle("Age difference (dag - dagPartner)") name(matching_daghist, replace)
capture graph export "$dir_reg_out/graphs/matching_age_diff_${country}.png", ///
    replace width(900)
capture quietly histogram predictedWageDifference, frequency normal ///
    title("Predicted wage difference of newly matched partners") ///
    xtitle("Predicted wage difference") name(matching_wagehist, replace)
capture graph export "$dir_reg_out/graphs/matching_wage_diff_${country}.png", ///
    replace width(900)

*6. Obtain the parameters for the bivariate normal distribution
*Sample moments are a good enough approximation to the true parameters?

sum dagDifference predictedWageDifference //Get sample mean and std dev

* FI adaptation (2026-08-17, tiinasav): PL original hardcoded the "PL" suffix
* in this output filename. The 2026-08-01 fix replaced it with ${country},
* but that still leaves a country suffix in the filename - unlike 01-09's
* own reg_*.xlsx writers, which were already adapted to drop it, and unlike
* what Java's Parameters.java actually reads (plain scenario_parametricMatching.xlsx,
* no suffix). Drop the suffix here too for consistency.
putexcel set "$dir_reg_out/scenario_parametricMatching", sheet("Parameters") replace
putexcel A1 = ("Parameter")
putexcel A2 = ("mean_dag_diff")
putexcel A3 = ("mean_wage_diff")
putexcel A4 = ("var_dag_diff")
putexcel A5 = ("var_wage_diff")
putexcel A6 = ("cov_dag_wage_diff")
putexcel B1 = ("Value")

qui sum dagDifference
putexcel B2 = matrix(r(mean)')
putexcel B4 = matrix(r(Var)')
* FI adaptation (2026-08-03, tiinasav): capture into locals immediately,
* before the next r-class command (the following "qui sum") overwrites
* r(mean)/r(Var) - for the diagreg frame append at the end of this file.
local diagreg_mean_dag = r(mean)
local diagreg_var_dag  = r(Var)

qui sum predictedWageDifference
putexcel B3 = matrix(r(mean)')
putexcel B5 = matrix(r(Var)')
* FI adaptation (2026-08-03, tiinasav): same as above, for this second sum.
local diagreg_mean_wage = r(mean)
local diagreg_var_wage  = r(Var)

corr dagDifference predictedWageDifference, cov
return list
matrix list r(C) //Get variance-covariance matrix

putexcel B6 = matrix(r(cov_12)')
* FI adaptation (2026-08-03, tiinasav): capture the covariance for the
* diagreg frame append at the end of this file, before the next corr call
* (below) overwrites r(cov_12).
local diagreg_cov_dag_wage = r(cov_12)


*rho x,y = cov x,y / (sigma x * sigma y), which is equivalent to corr
* dagDifference predictedWageDifference

corr dagDifference predictedWageDifference
* FI adaptation (2026-08-03, tiinasav): capture the raw (uncorrected)
* correlation for the diagreg frame append at the end of this file, before
* the Bessel-corrected recomputation below overwrites r(rho).
local diagreg_corr_raw = r(rho)


scalar BesselCorrection = _N / (_N - 1)
di BesselCorrection

*Corrected rho:
qui corr dagDifference predictedWageDifference
di "Small sample corrected rho:"
di r(rho) * BesselCorrection
* FI adaptation (2026-08-03, tiinasav): capture the small-sample
* Bessel-corrected correlation (di'd above but never otherwise saved) for
* the diagreg frame append below.
local diagreg_corr_corrected = r(rho) * BesselCorrection

* FI adaptation (2026-08-03, tiinasav): append one diagreg row per summary
* statistic computed above - see the frame setup note near the top of this
* file for why this script's frame holds one row per statistic rather than
* one row per model (there is no e(b)/e(V) regression command here at
* all). if_condition documents the actual analysis sample in prose (no
* single ${..._if_condition} global exists for this script, unlike 01-09);
* spec_cmdline is the literal Stata command that produced each row's own
* value. chi2/loglik/stability_max_eig/stability_min_ratio don't apply
* (no e(V)) and are left missing.
local diagreg_sample_desc "dag >= ${age_form_partnership} & dgn == 1 & newMarriage == 1 & idpartner > 0 & !missing(idpartner), merged 1:1 on stm+idpartner to female (dgn==0) partners, keep(matched); dagDifference & predictedWageDifference non-missing"

frame diagreg {
    local r = _N + 1
    set obs `r'
    replace process = "ParametricMatching" in `r'
    replace n = `diagreg_n' in `r'
    replace fit_stat_name = "mean_dag_diff" in `r'
    replace fit_stat_value = `diagreg_mean_dag' in `r'
    replace if_condition = `"`diagreg_sample_desc'"' in `r'
    replace spec_cmdline = "sum dagDifference" in `r'
}
frame diagreg {
    local r = _N + 1
    set obs `r'
    replace process = "ParametricMatching" in `r'
    replace n = `diagreg_n' in `r'
    replace fit_stat_name = "var_dag_diff" in `r'
    replace fit_stat_value = `diagreg_var_dag' in `r'
    replace if_condition = `"`diagreg_sample_desc'"' in `r'
    replace spec_cmdline = "sum dagDifference" in `r'
}
frame diagreg {
    local r = _N + 1
    set obs `r'
    replace process = "ParametricMatching" in `r'
    replace n = `diagreg_n' in `r'
    replace fit_stat_name = "mean_wage_diff" in `r'
    replace fit_stat_value = `diagreg_mean_wage' in `r'
    replace if_condition = `"`diagreg_sample_desc'"' in `r'
    replace spec_cmdline = "sum predictedWageDifference" in `r'
}
frame diagreg {
    local r = _N + 1
    set obs `r'
    replace process = "ParametricMatching" in `r'
    replace n = `diagreg_n' in `r'
    replace fit_stat_name = "var_wage_diff" in `r'
    replace fit_stat_value = `diagreg_var_wage' in `r'
    replace if_condition = `"`diagreg_sample_desc'"' in `r'
    replace spec_cmdline = "sum predictedWageDifference" in `r'
}
frame diagreg {
    local r = _N + 1
    set obs `r'
    replace process = "ParametricMatching" in `r'
    replace n = `diagreg_n' in `r'
    replace fit_stat_name = "cov_dag_wage_diff" in `r'
    replace fit_stat_value = `diagreg_cov_dag_wage' in `r'
    replace if_condition = `"`diagreg_sample_desc'"' in `r'
    replace spec_cmdline = "corr dagDifference predictedWageDifference, cov" in `r'
}
frame diagreg {
    local r = _N + 1
    set obs `r'
    replace process = "ParametricMatching" in `r'
    replace n = `diagreg_n' in `r'
    replace fit_stat_name = "corr_raw_rho" in `r'
    replace fit_stat_value = `diagreg_corr_raw' in `r'
    replace if_condition = `"`diagreg_sample_desc'"' in `r'
    replace spec_cmdline = "corr dagDifference predictedWageDifference" in `r'
}
frame diagreg {
    local r = _N + 1
    set obs `r'
    replace process = "ParametricMatching" in `r'
    replace n = `diagreg_n' in `r'
    replace fit_stat_name = "corr_bessel_corrected_rho" in `r'
    replace fit_stat_value = `diagreg_corr_corrected' in `r'
    replace if_condition = `"`diagreg_sample_desc'"' in `r'
    replace spec_cmdline = "corr dagDifference predictedWageDifference (rho * _N/(_N-1))" in `r'
}

* FI adaptation (2026-08-03, tiinasav): save the accumulated
* diagreg frame (see above) for
* 10B_parametric_matching_process_summary_FI.do to read - ordinary
* capture+shell rm+retry save (see CLAUDE.md's Read-Only-Save Workaround),
* not postfile/postclose.
capture frame diagreg: quietly save "$dir_reg_data/diag_10_regression_summary_FI.dta", replace
if _rc != 0 {
    shell rm "$dir_reg_data/diag_10_regression_summary_FI.dta"
    frame diagreg: quietly save "$dir_reg_data/diag_10_regression_summary_FI.dta", replace
}

* FI adaptation (2026-08-03, tiinasav): auto-generate this script's own
* summary report at the end of every run, same invocation pattern as
* 01_reg_education_FI.do calling 01B_reg_education_summary_FI.do at its
* own end. 10B is also standalone-runnable on its own (see its own
* CONFIGURATION section).
* FI adaptation (2026-09-25, tiinasav): run time of this script so far, shown
* in 10B_parametric_matching_process_summary_FI.do's report.
global rt_secs_re10 ""
if "${rt_start_re10}" != "" global rt_secs_re10 = round((clock("`c(current_date)' `c(current_time)'", "DMYhms") - ${rt_start_re10}) / 1000)
do "$dir_scripts/10B_parametric_matching_process_summary_FI.do"
