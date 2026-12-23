********************************************************************************************
* 			EU SILC (PL_2019_b3)
*			Labour supply estimation for single adult children   
* AUTHORS:     PL original (SimPathsEU), Tiina Sävilammi (FI adaptation)
* LAST UPDATE: December 2026
********************************************************************************************
/*
// @@@ SPECIFICATION @@@
Consumption-leisure preferences using a quadratic utility function with fixed costs. 
Combined model for men and women, using predicted wages for everyone 
*/
// FI adaptation (2026-09-29, tiinasav): FI copy of PL's script, run by FI
// master-elast.do. Changes, each marked below:
// - coefficients go to reg_labourSupplyUtility.xlsx (the workbook FI
//   master-elast.do starts with its Info sheet) - PL: _PL;
// - asclogit gets basealternative(0), the zero-hours alternative. Without
//   it asclogit normalises on the most frequently chosen alternative, and
//   the REGRESSOR rows written below (Liwwh_1 ... for the working
//   alternatives, as Java's BenefitUnit.Regressors read them, with no term
//   for zero hours) would then label the coefficients of the wrong
//   alternatives. In PL zero hours was presumably the most frequent choice;
//   in FI a full-time category may well be. The number of coefficients is
//   then checked against the number of REGRESSOR rows before writing;
// - FUSE-safe fi_log_using / fi_graph_export / fi_graph_save / fi_esttab;
// - n_choices from FI master-elast.do;
// - women's own 40+ hours term hrs_40plus_fem (option c, 2026-09-29), each
//   sheet with its own sex's 40+ coefficient - see hrs_40plus_fem below.
// FI adaptation (2026-11-20, tiinasav): the model chosen in the L1-L7
// work of 2026-11 (user decision 2026-11-20; the L1-L7 scripts are in
// labour_supply/arkisto/). Changes, each marked below:
// - asclogit with the weight dwt and standard errors clustered by
//   household (temp_idorighh) - PL: unweighted, not clustered;
// - the self-employed out (temp_se, script 1: self-employment income
//   above wage income in the income year; user decision 2026-11-09);
// - the inactive (EUROMOD les 7, mostly in military service) out, and
//   the income is the adult child's own disposable income (ils_dispy),
//   as Java's (the benefit unit's) - user decisions 2026-11-16 and 2026-11-18;
// - the income regressors of the rows with the wage x 1.1 recomputed from
//   their own income, and the elasticity of the summary table from
//   expected hours (fi_ls_elast.ado) - PL: from random draws, with the
//   observed income's regressors on those rows;
// - the shares, means and the elasticity of the summary table weighted by
//   dwt.

global file_log="${log}/singles_elast_indep-adult_ch-simple"
// FI adaptation (2026-09-29, tiinasav): n_choices comes from FI master-elast.do (00A's fi_hrs_cat_cutoffs), as in the other FI copies - PL: set to 4 here
*global n_choices = 4          // 4 choices: no work, plus 4 hours brackets. 
// FI adaptation (2026-10-05, tiinasav): n_draws (PL: 100 here) is set in 00A under PL's name.
*PL original: global n_draws=100  //modify when computing elasticity

cd "$local_data"

*Housekeeping
capture log close
*office PC

fi_log_using "$file_log", replace // FI adaptation (2026-09-29, tiinasav): FUSE read-only-safe log using (fi_log_using.ado)
pwd
clear all
// FI adaptation (2026-10-05, tiinasav): seed from 00A (ls_seed) - PL: 1
set seed ${ls_seed}																//same seed gives same results	

*version 15

*=======================================================================
*           estimate hours of work for female and male, respectively
*=======================================================================
                  
use "singles_indep_wage$impmethod-dropped_sample",clear
// FI adaptation (2026-11-23, tiinasav): the sample drops below are counted
// for the 11B report (fi_ls_drop_log.ado, diag_11_ls_drops_FI.dta; user
// request 2026-11-23). PL: no such record.
fi_ls_drop_log, script(4d) reset
fi_ls_drop_log, script(4d) step("Cases in the sample file (adult children 2)") order(1) bysex

// FI adaptation (2026-11-20, tiinasav): the self-employed out of the
// estimation (user decision 2026-11-09, kept 2026-11-20): persons whose
// self-employment income exceeded their wage income in the income year
// (script 1's temp_se). Script 1 builds all their alternatives' earnings
// as self-employment income, and the unemployment benefit rules take the
// wage basis from wage income, which is 0 for them. SimPaths still
// applies the coefficients to them. PL: no such drop.
capture confirm variable temp_se
if _rc != 0 {
    display as error "4d: temp_se (self-employed, script 1) not in singles_indep_wage$impmethod-dropped_sample - run the preparation again."
    exit 111
}
tempvar fi_se
bysort temp_idorigperson2: egen byte `fi_se' = max(temp_se == 1)
count if `fi_se' == 1 & temp_choicehh == 1 & sim_flag != 1
display as text "4d: self-employed out: " r(N) " persons"
fi_ls_drop_log if `fi_se' == 1, script(4d) step("Self-employed (temp_se)") order(2) bysex
drop if `fi_se' == 1
drop `fi_se'

// FI adaptation (2026-11-20, tiinasav): the inactive (EUROMOD les 7) out
// (user decision 2026-11-18): 103 of the 450 adult children of 2026-11,
// 88 of them men, very probably mostly in military service; their 0 hours
// is not a choice of hours. Java keeps them flexible. PL: kept.
count if les == 7 & temp_choicehh == 1 & sim_flag != 1
display as text "4d: inactive (les 7) out: " r(N) " persons"
fi_ls_drop_log if les == 7, script(4d) step("Inactive (les 7)") order(3) bysex
drop if les == 7
// FI adaptation (2026-11-20, tiinasav): the income of the model is the
// adult child's own disposable income (ils_dispy), as Java's income is
// the benefit unit's (BenefitUnit.java, IncomeDiv100) and an adult child
// is a benefit unit of their own (user choice 2026-11-16). Adult children
// 2's hhcon is the child's EUROMOD household without the copies of the
// parents (00A's ls_ac_hh_copy), i.e. with the child's own children. PL:
// hhcon.
replace hhcon = ils_dispy
replace hhcon2 = hhcon^2
replace hhcon_100 = hhcon / 100
replace hhcon2_10000 = hhcon^2 / 10000
replace lei_hhcon_100 = leisure * hhcon_100
// FI adaptation (2026-11-20, tiinasav): adult children whose own other
// market income (capital and property income, private pensions and
// transfers; the model's income is their own) is outside the p1-p99 cut
// points of 00A, within sex, out (user decision 2026-11-20;
// fi_ls_othinc_trim.ado). PL: no such drop.
fi_ls_othinc_trim, output("individuals_output_wage$impmethod-dropped_sample.dta") tempfile("temp_file-dropped_sample.dta") label("4d") bysex own
// FI adaptation (2026-11-23, tiinasav): the cases left for the estimation,
// counted for the 11B report, and their ids saved, so that 11B's income
// tables and graphs show the estimation sample (user request 2026-11-23).
fi_ls_drop_log, script(4d) step("Cases left for the estimation") order(9) bysex
preserve
    quietly keep if temp_choicehh == 1 & sim_flag != 1
    keep temp_idorigperson2
    quietly duplicates drop
    fi_save "ls_estsample_4d.dta", replace
restore
capture drop temp_pred_lhw1
capture drop pred_prob
capture drop pred_utility
capture drop pred_utility2
capture drop max_utility2
capture drop pred_choice2
capture drop pred_lhw2
capture drop temp_pred_lhw2
capture drop epsilon2

capture drop pred_choice1
capture drop pred_utility1
capture drop max_utility1
capture drop pred_choice1
capture drop pred_lhw1
capture drop temp_pred_lhw1


drop if sim_flag==1  //make sure the data is actual at this point

// FI adaptation (2026-09-29, tiinasav): women's own 40+ hours term
// (user decision 2026-09-29, option c). This model pools women and men,
// and PL's only 40+ term is hrs_40plus_dgn = 40+ hours x male, while the
// same coefficient vector goes to both sheets - so the women's sheet row
// Hrs_40plus_Female got the men's coefficient, which Java then applies to
// women's hours (and activity alignment adjusts). hrs_40plus_fem = 40+
// hours x female gives women their own coefficient; each sheet below gets
// only its own sex's 40+ term, so the 18 REGRESSOR rows stay PL's.
capture drop hrs_40plus_fem
gen byte hrs_40plus_fem = hrs_40plus * (1 - dgn)
label variable hrs_40plus_fem "1(hours categories 2-3)$\times$1(female)"
// FI adaptation (2026-12-03, tiinasav): the model is written out with its
// variable names in the asclogit command below (user decision 2026-12-03).
// PL lists them in the global vars ("hhcon_100 hhcon2_10000 leisure
// leisure2 lei_hhcon_100 hrs_40plus_dgn", with the comment "fixc_dgn adding
// fixed_cost#gender dummy") and estimates with ${vars}; FI adds
// hrs_40plus_fem (2026-09-29, above). One model for women (L6) and men
// (L7).
************************************************************************************************************************************
//clogit temp_choicehh `vars_simple', group (temp_idorigperson2) //estimate only on actual data (sim_flag==0),only for adult children
// FI adaptation (2026-09-29, tiinasav): basealternative(0) - see the header note (PL: asclogit's default, the most frequent alternative)
// FI adaptation (2026-11-20, tiinasav): [pweight = dwt] and
// vce(cluster temp_idorighh) - see the header note (PL: unweighted)
asclogit temp_choicehh hhcon_100 hhcon2_10000 leisure leisure2 lei_hhcon_100 hrs_40plus_dgn hrs_40plus_fem [pweight = dwt], case(temp_idorigperson2) alt(temp_seq) casevars(liwwh liwwh2) basealternative(0) nocons vce(cluster temp_idorighh)
// FI adaptation (2026-09-29, tiinasav): one coefficient per REGRESSOR row written to the SingleAC_Females / SingleAC_Males sheets below, plus the other sex's 40+ term (hrs_40plus_fem above), in e(b)'s order
if colsof(e(b)) != 19 {
    display as error "asclogit returned " colsof(e(b)) " coefficients, 19 expected: 18 REGRESSOR rows are written for SingleAC_Females / SingleAC_Males, each sheet with its own sex's 40+ term - the sheets would pair names with the wrong coefficients. Coefficients:"
    matrix list e(b)
    exit 498
}
// FI adaptation (2026-09-29, tiinasav): the 19 coefficients (18 REGRESSOR
// rows per sheet plus the other sex's 40+ term, see hrs_40plus_fem above)
// and e(V) kept here, before the loop writes each sheet with its own sex's
// 40+ term only: hrs_40plus_dgn (men) on the men's sheet as Hrs_40plus_Male,
// hrs_40plus_fem (women) on the women's sheet as Hrs_40plus_Female.
matrix fi_rtab = r(table)
matrix fi_V = e(V)
local fi_names : colnames e(b)
local fi_pos_m : list posof "hrs_40plus_dgn" in fi_names
local fi_pos_f : list posof "hrs_40plus_fem" in fi_names
if `fi_pos_m' == 0 | `fi_pos_f' != `fi_pos_m' + 1 {
    display as error "hrs_40plus_dgn and hrs_40plus_fem not found next to each other in e(b) - the REGRESSOR rows below would not match. Coefficients:"
    matrix list e(b)
    exit 498
}
************************************************************************************************************************************

gen ll=(e(ll)) //predict log likelihood 

eststo singles_wage$impmethod
gen sample=(e(sample))

//version 13

foreach gender in 0 1{ //loop begin for gender
//////////////////////////////////////
//output estimated results to Excel //
//////////////////////////////////////
* output labels 
if (`gender' == 0){
putexcel set "$results/reg_labourSupplyUtility", sheet("SingleAC_Females") modify // FI adaptation (2026-09-29, tiinasav): FI workbook - PL: reg_labourSupplyUtility_PL

putexcel A1 = "REGRESSOR"
putexcel A2 = "IncomeDiv100"
putexcel A3 = "IncomeSqDiv10000"
putexcel A4 = "FemaleLeisure"
putexcel A5 = "FemaleLeisureSq"
putexcel A6 = "FemaleLeisure_IncomeDiv100"
putexcel A7 = "Hrs_40plus_Female"
putexcel A8 = "Liwwh_Female_1"
putexcel A9 = "LiwwhSq_Female_1"
putexcel A10 = "Liwwh_Female_2"
putexcel A11 = "LiwwhSq_Female_2"
putexcel A12 = "Liwwh_Female_3"
putexcel A13 = "LiwwhSq_Female_3"
putexcel A14 = "Liwwh_Female_10"
putexcel A15 = "LiwwhSq_Female_10"
putexcel A16 = "Liwwh_Female_20"
putexcel A17 = "LiwwhSq_Female_20"
putexcel A18 = "Liwwh_Female_30"
putexcel A19 = "LiwwhSq_Female_30"

putexcel B1 = "COEFFICIENT"
putexcel C1 = "IncomeDiv100"
putexcel D1 = "IncomeSqDiv10000"
putexcel E1 = "FemaleLeisure"
putexcel F1 = "FemaleLeisureSq"
putexcel G1 = "FemaleLeisure_IncomeDiv100"
putexcel H1 = "Hrs_40plus_Female"
putexcel I1 = "Liwwh_Female_1"
putexcel J1 = "LiwwhSq_Female_1"
putexcel K1 = "Liwwh_Female_2"
putexcel L1 = "LiwwhSq_Female_2"
putexcel M1 = "Liwwh_Female_3"
putexcel N1 = "LiwwhSq_Female_3"
putexcel O1 = "Liwwh_Female_10"
putexcel P1 = "LiwwhSq_Female_10"
putexcel Q1 = "Liwwh_Female_20"
putexcel R1 = "LiwwhSq_Female_20"
putexcel S1 = "Liwwh_Female_30"
putexcel T1 = "LiwwhSq_Female_30"
}

else{
putexcel set "$results/reg_labourSupplyUtility", sheet("SingleAC_Males") modify // FI adaptation (2026-09-29, tiinasav): FI workbook - PL: reg_labourSupplyUtility_PL

putexcel A1 = "REGRESSOR"
putexcel A2 = "IncomeDiv100"
putexcel A3 = "IncomeSqDiv10000"
putexcel A4 = "MaleLeisure"
putexcel A5 = "MaleLeisureSq"
putexcel A6 = "MaleLeisure_IncomeDiv100"
putexcel A7 = "Hrs_40plus_Male"
putexcel A8 = "Liwwh_Male_1"
putexcel A9 = "LiwwhSq_Male_1"
putexcel A10 = "Liwwh_Male_2"
putexcel A11 = "LiwwhSq_Male_2"
putexcel A12 = "Liwwh_Male_3"
putexcel A13 = "LiwwhSq_Male_3"
putexcel A14 = "Liwwh_Male_10"
putexcel A15 = "LiwwhSq_Male_10"
putexcel A16 = "Liwwh_Male_20"
putexcel A17 = "LiwwhSq_Male_20"
putexcel A18 = "Liwwh_Male_30"
putexcel A19 = "LiwwhSq_Male_30"

putexcel B1 = "COEFFICIENT"
putexcel C1 = "IncomeDiv100"
putexcel D1 = "IncomeSqDiv10000"
putexcel E1 = "MaleLeisure"
putexcel F1 = "MaleLeisureSq"
putexcel G1 = "MaleLeisure_IncomeDiv100"
putexcel H1 = "Hrs_40plus_Male"
putexcel I1 = "Liwwh_Male_1"
putexcel J1 = "LiwwhSq_Male_1"
putexcel K1 = "Liwwh_Male_2"
putexcel L1 = "LiwwhSq_Male_2"
putexcel M1 = "Liwwh_Male_3"
putexcel N1 = "LiwwhSq_Male_3"
putexcel O1 = "Liwwh_Male_10"
putexcel P1 = "LiwwhSq_Male_10"
putexcel Q1 = "Liwwh_Male_20"
putexcel R1 = "LiwwhSq_Male_20"
putexcel S1 = "Liwwh_Male_30"
putexcel T1 = "LiwwhSq_Male_30"
}

* output coefficients 
// FI adaptation (2026-09-29, tiinasav): the coefficients and e(V) without
// the other sex's 40+ term (women's sheet: without hrs_40plus_dgn; men's
// sheet: without hrs_40plus_fem), in e(b)'s order - see hrs_40plus_fem and
// fi_rtab above. PL writes the whole r(table) and e(V) to both sheets:
// matrix results = r(table) - results[1..6,1...]' - putexcel B2 / C2
local fi_drop = cond(`gender' == 0, `fi_pos_m', `fi_pos_f')
capture matrix drop fi_res
capture matrix drop fi_Vc
capture matrix drop fi_Vs
local fi_k = colsof(fi_rtab)
forvalues j = 1/`fi_k' {
    if `j' != `fi_drop' {
        matrix fi_res = nullmat(fi_res), fi_rtab[1..6, `j']
        matrix fi_Vc = nullmat(fi_Vc), fi_V[1..., `j']
    }
}
forvalues j = 1/`fi_k' {
    if `j' != `fi_drop' matrix fi_Vs = nullmat(fi_Vs) \ fi_Vc[`j', 1...]
}
matrix results = fi_res'   //the first six rows of r(table), transposed
putexcel B2= matrix(results /*, names*/ ) //names nformat(number_d2)  //write estimates in Excel from cell B2

* output variance-covariance matrix 
putexcel C2 = matrix(fi_Vs /*, names*/ ) //names nformat(number_d2)  //write e(V) in Excel from cell C2 

} //end of loop for gender 

*********************
*Marginal utilities *
*********************
capture drop dU_c
capture drop dU_lei
capture drop dU2_c
capture drop dU2_lei

			*-----------------------------------------------------------------
			* First differential of utility w.r.t. disposable income
			*-----------------------------------------------------------------
			gen dU_c=_b[hhcon_100]+2*hhcon_100*_b[hhcon2_10000] +leisure*_b[lei_hhcon_100] 
            su dU_c if temp_choicehh==1  //& sim_flag==0
			
			*-----------------------------------------------------------------
			* Second differential of utility w.r.t. disposable income
			*-----------------------------------------------------------------
            gen dU2_c=2*_b[hhcon2_10000]
			su dU2_c if temp_choicehh==1  //& sim_flag==0

			*-----------------------------------------------------------------
			* First differential of utility w.r.t. leisure
			*-----------------------------------------------------------------
			gen double dU_lei=_b[leisure]+2*leisure*_b[leisure2]+hhcon_100*_b[lei_hhcon_100] 
            su dU_lei if temp_choicehh==1  //& sim_flag==0
			
			*-----------------------------------------------------------------
			* Second differential of utility w.r.t. leisure
			*-----------------------------------------------------------------
		    gen dU2_lei=2*_b[leisure2]
			su dU2_lei if temp_choicehh==1  //& sim_flag==0
			
*-----------------------------------------------------------------
* Predict prob for both actual and simulated data
*-----------------------------------------------------------------
capture drop choice_prob
capture drop hrs_hat
capture drop E_hrs_hat
capture drop prob_work

predict choice_prob    //probability of a positive outcome
// FI adaptation (2026-12-03, tiinasav): observed and predicted work by age and education, with 95% CI, for 11B's fit check of the utility models (fi_ls_groupfit.ado; user request 2026-12-03; no grouping by children for adult children)
fi_ls_groupfit if dgn == 0 & e(sample), model(L6) prob(choice_prob) hours(lhw) sex(0) age(dag) edu(temp_d_deh_)
fi_ls_groupfit if dgn == 1 & e(sample), model(L7) prob(choice_prob) hours(lhw) sex(1) age(dag) edu(temp_d_deh_)


*the highest utility=deterministic+stochastic is chosen

append using "sim_singles_indep_110_individuals_output_wage$impmethod-dropped_sample"   //for "singles" sample, get simulated ils_dispy resulting from 10% increase of gross wage
// FI adaptation (2026-11-20, tiinasav): the income regressors of the
// appended rows from their own income (the wage x 1.1). Script adult children 3
// merges the singles file, which already has these regressors from the
// observed income, and replaces hhcon only (CHANGES_TO_CODE.md, 703). PL:
// not recomputed, so the prediction below used the observed income. The
// income is the child's own (ils_dispy, adult children 3 puts the one with
// the wage x 1.1 there), as in the estimation above.
replace hhcon = ils_dispy if sim_flag == 1
replace hhcon2 = hhcon^2 if sim_flag == 1
replace hhcon_100 = hhcon / 100 if sim_flag == 1
replace hhcon2_10000 = hhcon^2 / 10000 if sim_flag == 1
replace lei_hhcon_100 = leisure * hhcon_100 if sim_flag == 1
// FI adaptation (2026-09-29, tiinasav): hrs_40plus_fem also for the appended simulated sample (+10 % wage), which predict needs
replace hrs_40plus_fem = hrs_40plus * (1 - dgn) if sim_flag==1
predict double pred_prob if  sim_flag==0										//predicted probabilities (deterministic)
predict double de_pred_utility if  sim_flag==0, xb										//deterministic component of utility
sum de_pred_utility if  sim_flag==0
//v15 update
predict double sim_pred_prob if  sim_flag==1										//predicted probabilities (deterministic)

predict double sim_de_pred_utility if  sim_flag==1, xb										//for simulated hhcon, deterministic component of utility
su sim_de_pred_utility if  sim_flag==1

// FI adaptation (2026-11-20, tiinasav): the elasticity of the summary
// table from expected hours, weighted by dwt (fi_ls_elast.ado) - see the
// header note. The draws below still make the graphs.
tempvar fi_xb
gen double `fi_xb' = cond(sim_flag == 1, sim_de_pred_utility, de_pred_utility)
fi_ls_elast, xb(`fi_xb') case(temp_idorigperson2) base(sim_flag == 0 & sample == 1) sim(sim_flag == 1) hours(lhw) weight(dwt) factor(${ls_elast_wage_factor})
local fi_el = r(el)
drop `fi_xb'


capture drop hrs_elas_*
// FI adaptation (2026-10-05, tiinasav): seed from 00A (ls_seed_draws) - PL: 339487731
set seed ${ls_seed_draws}
//v15 update: loop for random draw
//add loop beginning
forvalues i = 1/$n_draws {
capture drop epsilon 
capture drop pred_utility
capture drop max_utility
capture drop pred_lhw
capture drop temp_pred_lhw

capture drop sim_pred_utility
capture drop sim_max_utility
capture drop sim_pred_lhw
capture drop sim_temp_pred_lhw


gen double epsilon= -log(-log(runiform()))	 						//random draw from an extreme value distribution (required for counterfactual)
gen double pred_utility= de_pred_utility+epsilon if  sim_flag==0				//utility=deterministic utility+stochastic utility

bys temp_idorigperson2: egen double max_utility=max(pred_utility) if  sim_flag==0	//for each agent highest utility 
gen pred_lhw=lhw if max_utility==pred_utility 	& sim_flag==0						//predicted hours of work (only present in the chosen row)
replace pred_lhw=0 if pred_lhw==.
bys temp_idorigperson2: egen temp_pred_lhw=total(pred_lhw) , missing				//expand pred_lhw2 to all alternatives (missing as 0)



//v15 update: predict optimal hours for sim_hhcon
gen double sim_pred_utility= sim_de_pred_utility+epsilon if  sim_flag==1				//utility=deterministic utility+stochastic utility
bys temp_idorigperson2: egen double sim_max_utility=max(sim_pred_utility) if  sim_flag==1	//for each agent highest utility 
gen sim_pred_lhw=lhw if sim_max_utility==sim_pred_utility &  sim_flag==1							//predicted hours of work (only present in the chosen row)
bys temp_idorigperson2: egen sim_temp_pred_lhw=total(sim_pred_lhw) , missing				//expand pred_lhw2 to all alternatives (missing as 0)

*replace sim_pred_lhw=sim_temp_pred_lhw if dgn==`gender'	& sim_pred_lhw==.								//expand pred_lhw2 to all alternatives


*elasticity
// FI adaptation (2026-10-05, tiinasav): elasticity = change in hours / hours / wage change; the wage change is ls_elast_wage_factor - 1 (00A) - PL: 10 * (...), i.e. 1 / 0.1.
gen hrs_elas_`i'=(1/(${ls_elast_wage_factor}-1))*(sim_temp_pred_lhw-temp_pred_lhw)/temp_pred_lhw if  temp_choicehh==1
}

order hrs_elas_*, last 
egen mean_hrs_elas=rmean(hrs_elas_1-hrs_elas_$n_draws) if  temp_choicehh==1 & sample==1  // single female's/male's hours elasticity (for each obs)
su mean_hrs_elas if  temp_choicehh==1 & sample==1,d  //summary of single females's hours elasticity across observations


/////////////////////////////////////////////////////////////////////////////////////////////////////////////////
//hours fit graph (histograms for two genders)(with the last random draw as previous draws are all overwritten)
/////////////////////////////////////////////////////////////////////////////////////////////////////////////////
twoway (histogram lhw if temp_choice==1 & sample==1, discrete percent color(green) ) ///
		   (histogram temp_pred_lhw if temp_choice==1  & sample==1, discrete percent fcolor(none) lcolor(black)), ///
		   legend(order(1 "observed" 2 "predicted" )) ///
		   subtitle("Adult children, Men and Women") xtitle("weekly hours worked") xlabel(0 ${lhw_rep_1_0} ${lhw_rep_2_0} ${lhw_rep_3_0}, valuelabel ) // FI adaptation (2026-09-29, tiinasav): FI representative hours (lhw_rep_k_g, FI master-elast.do: 17 / 37 / 50) - PL: 0 20 40 50
fi_graph_save "$results_ls/singles-adch/his_hoursfit_indep_adult_ch.gph", replace // FI adaptation (2026-09-30, tiinasav): FUSE-safe fi_graph_save (a real run stopped here on a read-only .gph)

fi_graph_export "$results_ls/singles-adch/his_hoursfit_indep_adult_ch.png", as(png) replace // FI adaptation (2026-09-29, tiinasav): FUSE-safe fi_graph_export


/////////////////////////
//graph of elasticity  //
/////////////////////////
twoway (histogram mean_hrs_elas if temp_choicehh==1 & sample==1 ,  fcolor(none) lcolor(black)), ///
		      subtitle("Hours elasticity")
fi_graph_export "$results_ls/singles-adch/hrs_elas_indep_adult_ch.png", as(png) replace // FI adaptation (2026-09-29, tiinasav): FUSE-safe fi_graph_export


///////////////////////////////
//histogram of du/dc, du/dlei//
///////////////////////////////
twoway (histogram dU_c if sample==1 &temp_choicehh==1 ,  fcolor(none) lcolor(black)), ///
		   subtitle("MU wrt income")
		   fi_graph_export "$results_ls/singles-adch/dUdc_indep_adult_ch.png", as(png) replace // FI adaptation (2026-09-29, tiinasav): FUSE-safe fi_graph_export
		   
twoway (histogram dU_lei if sample==1& temp_choicehh==1,  fcolor(none) lcolor(black)), ///
		   subtitle("MU wrt leisure")
		   fi_graph_export "$results_ls/singles-adch/dUdlei_indep_adult_ch.png", as(png) replace // FI adaptation (2026-09-29, tiinasav): FUSE-safe fi_graph_export

   
		   
*export estimation results to Latex 
// FI adaptation (2026-10-05, tiinasav): income note in EUR - PL (copied from HU/UK): "hundreds of HUF" / "hundreds of British Pounds".
fi_esttab  singles_wage$impmethod using "$results_ls/singles-adch/ls_single_indep_10-adult_ch.tex", replace label cells(b(star fmt(3))) stats(ll r2_p N ) nonumbers  ///
collabels(none) ///
title(Labour supply (utility function) estimation: Adult children. ///
		Notes: Income in hundreds of EUR. ///
\label{tab:hours-singles-adult_ch}) ///
varlabels(r2_p pseudo-R^2) ///
addnote("*** Results significant at 0.1\%, ** 1\%, * 5\%.") //for writing tex including female and male(including at least three non-zero digits)

// FI adaptation (2026-10-05, tiinasav): income note in EUR - PL (copied from HU/UK): "hundreds of HUF" / "hundreds of British Pounds".
fi_esttab  singles_wage$impmethod using "$results_ls/singles-adch/ls_single_indep_10-adult_ch.csv", replace label cells(b(star fmt(3))) stats(ll r2_p N ) nonumbers  ///
collabels(none) ///
title(Labour supply (utility function) estimation: Adult children. ///
		Notes: Income in hundreds of EUR. ///
\label{tab:hours-singles-adult_ch}) ///
varlabels(r2_p pseudo-R^2) ///
addnote("*** Results significant at 0.1\%, ** 1\%, * 5\%.") //for writing csv including female and male(including at least three non-zero digits)


///////////////////////
////Income deciles ////
///////////////////////
xtile dec_hhcon = hhcon if sample==1 &temp_choicehh==1, nq(10)  //create decile variable for single female and male
bysort dec_hhcon:su mean_hrs_elas if sample==1 &temp_choicehh==1

//box plot
graph box mean_hrs_elas if temp_choicehh==1, ytitle(wage elasticity) over(dec_hhcon) note("Income decile" ///
"Lines indicate upper adjacent value, 75th percentile, median, 25th percentile, lower adjacent value.") ///
 subtitle("Adult children, Men and Women")
		   fi_graph_export "$results_ls/singles-adch/wage_elas_indep_adult_ch.png", as(png) replace // FI adaptation (2026-09-29, tiinasav): FUSE-safe fi_graph_export


		
///////////////////
///summary stats //
///////////////////
*percent of obs with positive marginal utilities
foreach i in dU_c dU_lei{
gen `i'positive=(`i'>0)
su `i'positive if sample==1 & temp_choicehh==1
}
*percent of obs with negative marginal utilities  
foreach i in dU_c dU_lei{
cap drop `i'_negative
gen `i'_negative=(`i'<0)
sum `i'_negative if sample==1 & temp_choicehh==1 
} 

//////////////////////////////////////////////		
//output to Excel file with summary stats////
/////////////////////////////////////////////
// FI adaptation (2026-09-30, tiinasav): sheet() without replace - 4a-4d write different rows of one shared summary table (4a rows 3-4, 4d row 5, 4c rows 6-7, 4b row 8 and so on), and PL's sheet(, replace) in every script cleared the rows of the scripts run before it, leaving only 4d's after a full run. 4a, run first, still starts the sheet afresh. PL: sheet(${sheet}, replace)
putexcel set "${summary_table}", sheet(${sheet}) modify	   

putexcel A2=("Wage elasticities of hours of work")
putexcel A5=("Adult children")
// FI adaptation (2026-11-20, tiinasav): the elasticity from expected
// hours, weighted (fi_ls_elast above); the shares and means below weighted
// by dwt ([pw = dwt]) - PL: unweighted, the elasticity from random draws
putexcel B5=(`fi_el')


putexcel A9=("% obs with negative marginal utility wrt income")
putexcel A12=("Adult children")
qui mean dU_c_negative [pw = dwt] if temp_choicehh==1 & sample==1
putexcel B12=matrix(e(b)')

putexcel A15=("% obs with negative marginal utility wrt leisure")
putexcel A18=("Adult children")
qui mean dU_lei_negative [pw = dwt] if temp_choicehh==1 & sample==1
putexcel B18=matrix(e(b)')
		
*log likelihood 		
putexcel A22=("Log likelihood")
putexcel A25=("Adult children")
qui mean ll if sample==1 
putexcel B25=matrix(e(b)')
		
	
//obs vs predicted wages fit 
putexcel A35=("Adult children")
putexcel A36=("observed")
putexcel A37=("predicted")

qui mean lhw [pw = dwt] if temp_choice==1 & sample==1 
putexcel B36=matrix(e(b)')
qui mean temp_pred_lhw [pw = dwt] if temp_choice==1  & sample==1
putexcel B37=matrix(e(b)')

		   
log close
