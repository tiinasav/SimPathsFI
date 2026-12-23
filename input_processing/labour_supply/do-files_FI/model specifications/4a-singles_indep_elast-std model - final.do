**************************************************************************
* 			EU SILC (PL_2019_b3)
*			Labour supply estimation for independent singles 
* AUTHORS:     PL original (SimPathsEU), Tiina Sävilammi (FI adaptation)
* LAST UPDATE: December 2026
************************************************************************
/*
// @@@ SPECIFICATION @@@
Consumption-leisure preferences using a quadratic utility function with fixed costs. 
Separate models for men and women, using predicted wages for everyone 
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
// - n_choices from FI master-elast.do.
// FI adaptation (2026-11-20, tiinasav): the model chosen in the L1-L7
// work of 2026-11 (user decision 2026-11-20; the L1-L7 scripts are in
// labour_supply/arkisto/). Changes, each marked below:
// - asclogit with the weight dwt and standard errors clustered by
//   household (temp_idorighh) - PL: unweighted, not clustered;
// - the self-employed out (temp_se, script 1: self-employment income
//   above wage income in the income year; user decision 2026-11-09);
// - the income regressors of the rows with the wage x 1.1 recomputed from
//   their own income, and the elasticity of the summary table from
//   expected hours (fi_ls_elast.ado) - PL: from random draws, with the
//   observed income's regressors on those rows;
// - the shares, means and the elasticity of the summary table weighted by
//   dwt.

global file_log="${log}/singles_indep_elast-std-simple"
// FI adaptation (2026-09-29, tiinasav): n_choices comes from FI master-elast.do (00A's fi_hrs_cat_cutoffs), as in the other FI copies - PL: set to 4 here
*global n_choices = 4           // 4 choices: no work, plus 3 hours brackets. 
// FI adaptation (2026-10-05, tiinasav): n_draws (PL: 100 here) is set in 00A under PL's name.
*PL original: global n_draws=100 //modify when computing elasticity 100 

cd "$local_data"

*Housekeeping
capture log close
*office PC

fi_log_using "$file_log", replace // FI adaptation (2026-09-29, tiinasav): FUSE read-only-safe log using (fi_log_using.ado)
pwd
clear all
// FI adaptation (2026-10-05, tiinasav): seed from 00A (ls_seed) - PL: 1
set seed ${ls_seed}		

*version 15


*=======================================================================
*           estimate hours of work for female and male, respectively
*=======================================================================
//drop monthly hhcon<10
*capture drop min_hhcon
*bysort temp_idorigperson2: egen min_hhcon=min(hhcon)
*drop if min_hhcon<=10 


                 
*use singles_indep_wage1,clear //use predicted wages for everyone 
use singles_indep_wage$impmethod, clear //use observed wage for workers      
// FI adaptation (2026-11-23, tiinasav): the sample drops below are counted
// for the 11B report (fi_ls_drop_log.ado, diag_11_ls_drops_FI.dta; user
// request 2026-11-23). PL: no such record.
fi_ls_drop_log, script(4a) reset
fi_ls_drop_log, script(4a) step("Cases in the sample file (2a)") order(1) bysex

// FI adaptation (2026-11-20, tiinasav): the self-employed out of the
// estimation (user decision 2026-11-09, kept 2026-11-20): persons whose
// self-employment income exceeded their wage income in the income year
// (script 1's temp_se). Script 1 builds all their alternatives' earnings
// as self-employment income, and the unemployment benefit rules take the
// wage basis from wage income, which is 0 for them. SimPaths still
// applies the coefficients to them. PL: no such drop.
capture confirm variable temp_se
if _rc != 0 {
    display as error "4a: temp_se (self-employed, script 1) not in singles_indep_wage$impmethod - run script 1 and 2a again."
    exit 111
}
tempvar fi_se
bysort temp_idorigperson2: egen byte `fi_se' = max(temp_se == 1)
count if `fi_se' == 1 & temp_choicehh == 1 & sim_flag != 1
display as text "4a: self-employed out: " r(N) " persons"
fi_ls_drop_log if `fi_se' == 1, script(4a) step("Self-employed (temp_se)") order(2) bysex
drop if `fi_se' == 1
drop `fi_se'
// FI adaptation (2026-11-20, tiinasav): persons whose household's other
// market income (capital and property income, private pensions and
// transfers) is outside the p1-p99 cut points of 00A, within sex, out
// (user decision 2026-11-20; fi_ls_othinc_trim.ado). PL: no such drop.
fi_ls_othinc_trim, output("individuals_output_wage$impmethod.dta") tempfile("temp_file.dta") label("4a") bysex
// FI adaptation (2026-11-23, tiinasav): the cases left for the estimation,
// counted for the 11B report, and their ids saved, so that 11B's income
// tables and graphs show the estimation sample (user request 2026-11-23).
fi_ls_drop_log, script(4a) step("Cases left for the estimation") order(9) bysex
preserve
    quietly keep if temp_choicehh == 1 & sim_flag != 1
    keep temp_idorigperson2
    quietly duplicates drop
    fi_save "ls_estsample_4a.dta", replace
restore

foreach gender in 0 1{ //loop begin for gender
capture drop temp_pred_lhw1_`gender'
capture drop pred_prob_`gender'
capture drop pred_utility_`gender'
capture drop pred_utility2_`gender'
capture drop max_utility2_`gender'
capture drop pred_choice2_`gender'
capture drop pred_lhw2_`gender'
capture drop temp_pred_lhw2_`gender'
capture drop epsilon2

capture drop pred_choice1_`gender'
capture drop pred_utility1_`gender'
capture drop max_utility1_`gender'
capture drop pred_choice1_`gender'
capture drop pred_lhw1_`gender'
capture drop temp_pred_lhw1_`gender'


// FI adaptation (2026-12-03, tiinasav): the model is written out with its
// variable names in the asclogit command below (user decision 2026-12-03).
// PL lists them in the globals vars_0 (women) and vars_1 (men), both
// "hhcon_100 hhcon2_10000 leisure leisure2 lei_hhcon_100 hrs_40plus", and
// estimates with ${vars_`gender'}. The loop over gender stays: dgn == 0 is
// L1 (women), dgn == 1 is L2 (men). No child terms (user decision
// 2026-12-03: leisure x youngest child's age only in L3, script 4c).

**************************************************************************************************************************************
drop if sim_flag==1  //make sure the data is actual at this point
//clogit temp_choicehh ${vars_`gender'}  if dgn==`gender'  , group (temp_idorigperson2) //estimate only on actual data (sim_flag==0)
// FI adaptation (2026-09-29, tiinasav): basealternative(0) - see the header note (PL: asclogit's default, the most frequent alternative)
// FI adaptation (2026-11-20, tiinasav): [pweight = dwt] and
// vce(cluster temp_idorighh) - see the header note (PL: unweighted)
asclogit temp_choicehh hhcon_100 hhcon2_10000 leisure leisure2 lei_hhcon_100 hrs_40plus if dgn==`gender' [pweight = dwt], case(temp_idorigperson2) alt(temp_seq) casevar(liwwh liwwh2) basealternative(0) nocons vce(cluster temp_idorighh)
// FI adaptation (2026-09-29, tiinasav): one coefficient per REGRESSOR row written to the Single_female / Single_male sheets below, in e(b)'s order
if colsof(e(b)) != 12 {
    display as error "asclogit returned " colsof(e(b)) " coefficients, but 12 REGRESSOR rows are written for Single_female / Single_male - the sheet would pair names with the wrong coefficients. Coefficients:"
    matrix list e(b)
    exit 498
}
**************************************************************************************************************************************

gen ll_`gender' = (e(ll))


eststo singles_`gender'_wage$impmethod
gen sample_`gender'=(e(sample))

//version 13

//////////////////////////////////////
//output estimated results to Excel //
//////////////////////////////////////
* output labels 
if (`gender' == 0){
putexcel set "$results/reg_labourSupplyUtility", sheet("Single_female") modify // FI adaptation (2026-09-29, tiinasav): FI workbook - PL: reg_labourSupplyUtility_PL

putexcel A1 = "REGRESSOR"
putexcel A2 = "IncomeDiv100"
putexcel A3 = "IncomeSqDiv10000"
putexcel A4 = "FemaleLeisure"
putexcel A5 = "FemaleLeisureSq"
putexcel A6 = "FemaleLeisure_IncomeDiv100"
putexcel A7 = "Hrs_40plus_Female"
putexcel A8 = "Liwwh_1"
putexcel A9 = "LiwwhSq_1"
putexcel A10 = "Liwwh_2"
putexcel A11 = "LiwwhSq_2"
putexcel A12 = "Liwwh_3"
putexcel A13 = "LiwwhSq_3"

putexcel B1 = "COEFFICIENT"
putexcel C1 = "IncomeDiv100"
putexcel D1 = "IncomeSqDiv10000"
putexcel E1 = "FemaleLeisure"
putexcel F1 = "FemaleLeisureSq"
putexcel G1 = "FemaleLeisure_IncomeDiv100"
putexcel H1 = "Hrs_40plus_Female"
putexcel I1 = "Liwwh_1"
putexcel J1 = "LiwwhSq_1"
putexcel K1 = "Liwwh_2"
putexcel L1 = "LiwwhSq_2"
putexcel M1 = "Liwwh_3"
putexcel N1 = "LiwwhSq_3"
}

else{
putexcel set "$results/reg_labourSupplyUtility", sheet("Single_male") modify // FI adaptation (2026-09-29, tiinasav): FI workbook - PL: reg_labourSupplyUtility_PL

putexcel A1 = "REGRESSOR"
putexcel A2 = "IncomeDiv100"
putexcel A3 = "IncomeSqDiv10000"
putexcel A4 = "MaleLeisure"
putexcel A5 = "MaleLeisureSq"
putexcel A6 = "MaleLeisure_IncomeDiv100"
putexcel A7 = "Hrs_40plus_Male"
putexcel A8 = "Liwwh_10"
putexcel A9 = "LiwwhSq_10"
putexcel A10 = "Liwwh_20"
putexcel A11 = "LiwwhSq_20"
putexcel A12 = "Liwwh_30"
putexcel A13 = "LiwwhSq_30"

putexcel B1 = "COEFFICIENT"
putexcel C1 = "IncomeDiv100"
putexcel D1 = "IncomeSqDiv10000"
putexcel E1 = "MaleLeisure"
putexcel F1 = "MaleLeisureSq"
putexcel G1 = "MaleLeisure_IncomeDiv100"
putexcel H1 = "Hrs_40plus_Male"
putexcel I1 = "Liwwh_10"
putexcel J1 = "LiwwhSq_10"
putexcel K1 = "Liwwh_20"
putexcel L1 = "LiwwhSq_20"
putexcel M1 = "Liwwh_30"
putexcel N1 = "LiwwhSq_30"

}

* output coefficients 
matrix results = r(table)
matrix results = results[1..6,1...]'   //extract the first six rows of results, and then transpose results
putexcel B2 = matrix(results /*, names*/) //names nformat(number_d2)  //write estimates in Excel from cell B2


* output variance-covariance matrix 
matrix results=e(V)
putexcel C2 = matrix(results /*, names*/ ) //names nformat(number_d2)  //write e(V) in Excel from cell C2 


******************
*Predict choices *
******************
predict double de_pred_utility_`gender' if dgn==`gender' , xb		//deterministic component of utility

// FI adaptation (2026-10-05, tiinasav): seed from 00A (ls_seed) - PL: 1
set seed ${ls_seed}																//same seed gives same results	
gen double epsilon_`gender'= -log(-log(runiform()))	 						//random draw from an extreme value distribution (required for counterfactual)
gen double pred_utility_`gender'= de_pred_utility_`gender'+epsilon_`gender' if dgn==`gender'					//utility=deterministic utility+stochastic utility

bys temp_idorigperson2: egen double max_utility_`gender'=max(pred_utility_`gender') if dgn==`gender'	//for each agent highest utility 
//gen pred_choice2_`gender'=(max_utility2_`gender'==pred_utility2_`gender') if dgn==`gender'						//dummy for predicted choices
//gen pred_lhw2_`gender'=lhw if pred_choice2_`gender'==1& dgn==`gender'							//predicted hours of work
gen pred_lhw_`gender'=lhw if max_utility_`gender'==pred_utility_`gender' & dgn==`gender'							//predicted hours of work (only present in the chosen row)
replace pred_lhw_`gender'=0 if pred_lhw_`gender'==.
bys temp_idorigperson2: egen temp_pred_lhw_`gender'=total(pred_lhw_`gender') if dgn==`gender', missing				//expand pred_lhw2 to all alternatives (missing as 0)

   
*********************
*Marginal utilities *
*********************

*this is inside the gender loop
capture drop dU_c_`gender'
capture drop dU_lei_`gender'
capture drop dU2_c_`gender'
capture drop dU2_lei_`gender'

			*-----------------------------------------------------------------
			* First differential of utility w.r.t. disposable income
			*-----------------------------------------------------------------
			gen dU_c_`gender'=_b[hhcon_100]+2*hhcon_100*_b[hhcon2_10000] +leisure*_b[lei_hhcon_100]
            su dU_c_`gender' if temp_choicehh==1 &dgn==`gender' //& sim_flag==0
			
			
			*-----------------------------------------------------------------
			* Second differential of utility w.r.t. disposable income
			*-----------------------------------------------------------------
            gen dU2_c_`gender'=2*_b[hhcon2_10000]
			su dU2_c_`gender' if temp_choicehh==1 &dgn==`gender' //& sim_flag==0

			
			*-----------------------------------------------------------------
			* First differential of utility w.r.t. leisure
			*-----------------------------------------------------------------
			gen double dU_lei_`gender'=_b[leisure]+2*leisure*_b[leisure2]+hhcon_100*_b[lei_hhcon_100] 
            su dU_lei_`gender' if temp_choicehh==1 &dgn==`gender' //& sim_flag==0
			
			
			*-----------------------------------------------------------------
			* Second differential of utility w.r.t. leisure
			*-----------------------------------------------------------------
		    gen dU2_lei_`gender'=2*_b[leisure2]
			su dU2_lei_`gender' if temp_choicehh==1 &dgn==`gender' //& sim_flag==0
			
			
***************************************************
* Predict prob for both actual and simulated data *
***************************************************
capture drop choice_prob_`gender'
capture drop hrs_hat_`gender'
capture drop E_hrs_hat_`gender'
capture drop prob_work_`gender'

predict choice_prob_`gender' if dgn==`gender'   //probability of a positive outcome
// FI adaptation (2026-12-01, tiinasav): observed and predicted (expected) share working by the youngest child's age, for the 11B report (fi_ls_childfit.ado; user decision 2026-12-01)
fi_ls_childfit if dgn == `gender' & sim_flag == 0, model(`=cond(`gender' == 0, "L1", "L2")') prob(choice_prob_`gender') hours(lhw) sex(`gender')
// FI adaptation (2026-12-03, tiinasav): observed and predicted work by age, education and number of children, with 95% CI, for 11B's fit check of the utility models (fi_ls_groupfit.ado; user request 2026-12-03)
fi_ls_groupfit if dgn == `gender' & e(sample), model(`=cond(`gender' == 0, "L1", "L2")') prob(choice_prob_`gender') hours(lhw) sex(`gender') age(dag) edu(temp_d_deh_) nch(temp_n_ch)


*the highest utility=deterministic+stochastic is chosen

append using "sim_singles_indep_110_individuals_output_wage$impmethod"   //for "singles" sample, get simulated ils_dispy resulting from 10% increase of gross wage
// FI adaptation (2026-11-20, tiinasav): the income regressors of the
// appended rows from their own income (the wage x 1.1). Script 3a merges
// the singles file, which already has these regressors from the observed
// income, and replaces hhcon only (CHANGES_TO_CODE.md, 703). PL: not
// recomputed, so the prediction below used the observed income.
replace hhcon2 = hhcon^2 if sim_flag == 1
replace hhcon_100 = hhcon / 100 if sim_flag == 1
replace hhcon2_10000 = hhcon^2 / 10000 if sim_flag == 1
replace lei_hhcon_100 = leisure * hhcon_100 if sim_flag == 1
//predict double pred_prob_`gender' if dgn==`gender'& sim_flag==0										//predicted probabilities (deterministic)
//predict double de_pred_utility_`gender' if dgn==`gender' & sim_flag==0, xb										//deterministic component of utility
sum de_pred_utility_`gender' if dgn==`gender' & sim_flag==0
//v15 update
predict double sim_pred_prob_`gender' if dgn==`gender'& sim_flag==1										//predicted probabilities (deterministic)

predict double sim_de_pred_utility_`gender' if dgn==`gender' & sim_flag==1, xb										//for simulated hhcon, deterministic component of utility
su sim_de_pred_utility_`gender' if dgn==`gender' & sim_flag==1

// FI adaptation (2026-11-20, tiinasav): the elasticity of the summary
// table from expected hours, weighted by dwt (fi_ls_elast.ado) - see the
// header note. The draws below still make the graphs.
tempvar fi_xb
gen double `fi_xb' = cond(sim_flag == 1, sim_de_pred_utility_`gender', de_pred_utility_`gender') if dgn == `gender'
fi_ls_elast, xb(`fi_xb') case(temp_idorigperson2) base(sim_flag == 0 & sample_`gender' == 1) sim(sim_flag == 1 & dgn == `gender') hours(lhw) weight(dwt) factor(${ls_elast_wage_factor})
local fi_el_`gender' = r(el)
drop `fi_xb'


capture drop hrs_elas_`gender'_*
// FI adaptation (2026-10-05, tiinasav): seed from 00A (ls_seed_draws) - PL: 339487731
set seed ${ls_seed_draws}
//v15 update: loop for random draw
//add loop beginning
forvalues i = 1/$n_draws {
capture drop epsilon 
capture drop pred_utility_`gender'
capture drop max_utility_`gender'
capture drop pred_lhw_`gender'
capture drop temp_pred_lhw_`gender'

capture drop sim_pred_utility_`gender'
capture drop sim_max_utility_`gender'
capture drop sim_pred_lhw_`gender'
capture drop sim_temp_pred_lhw_`gender'


gen double epsilon= -log(-log(runiform()))	 						//random draw from an extreme value distribution (required for counterfactual)
gen double pred_utility_`gender'= de_pred_utility_`gender'+epsilon if dgn==`gender'	& sim_flag==0				//utility=deterministic utility+stochastic utility

bys temp_idorigperson2: egen double max_utility_`gender'=max(pred_utility_`gender') if dgn==`gender'	& sim_flag==0	//for each agent highest utility 
//gen pred_choice2_`gender'=(max_utility2_`gender'==pred_utility2_`gender') if dgn==`gender'						//dummy for predicted choices
//gen pred_lhw2_`gender'=lhw if pred_choice2_`gender'==1& dgn==`gender'							//predicted hours of work
gen pred_lhw_`gender'=lhw if max_utility_`gender'==pred_utility_`gender' & dgn==`gender'	& sim_flag==0						//predicted hours of work (only present in the chosen row)
replace pred_lhw_`gender'=0 if pred_lhw_`gender'==.
bys temp_idorigperson2: egen temp_pred_lhw_`gender'=total(pred_lhw_`gender') if dgn==`gender', missing				//expand pred_lhw2 to all alternatives (missing as 0)

*replace pred_lhw_0=temp_pred_lhw_0 if dgn==`gender'	& pred_lhw_0==.								//expand pred_lhw2 to all alternatives


//v15 update: predict optimal hours for sim_hhcon
gen double sim_pred_utility_`gender'= sim_de_pred_utility_`gender'+epsilon if dgn==`gender'	& sim_flag==1				//utility=deterministic utility+stochastic utility
bys temp_idorigperson2: egen double sim_max_utility_`gender'=max(sim_pred_utility_`gender') if dgn==`gender'	& sim_flag==1	//for each agent highest utility 
//gen pred_choice2_`gender'=(max_utility2_`gender'==pred_utility2_`gender') if dgn==`gender'						//dummy for predicted choices
//gen pred_lhw2_`gender'=lhw if pred_choice2_`gender'==1& dgn==`gender'							//predicted hours of work
gen sim_pred_lhw_`gender'=lhw if sim_max_utility_`gender'==sim_pred_utility_`gender' & dgn==`gender' & sim_flag==1							//predicted hours of work (only present in the chosen row)
bys temp_idorigperson2: egen sim_temp_pred_lhw_`gender'=total(sim_pred_lhw_`gender') if dgn==`gender', missing				//expand pred_lhw2 to all alternatives (missing as 0)

*replace sim_pred_lhw_`gender'=sim_temp_pred_lhw_`gender' if dgn==`gender'	& sim_pred_lhw_`gender'==.								//expand pred_lhw2 to all alternatives


****************
*Elasticities  *
****************
// FI adaptation (2026-10-05, tiinasav): elasticity = change in hours / hours / wage change; the wage change is ls_elast_wage_factor - 1 (00A) - PL: 10 * (...), i.e. 1 / 0.1.
gen hrs_elas_`gender'_`i'=(1/(${ls_elast_wage_factor}-1))*(sim_temp_pred_lhw_`gender'-temp_pred_lhw_`gender')/temp_pred_lhw_`gender' if dgn==`gender' & temp_choicehh==1

} //end of draws loop??? 

order hrs_elas_`gender'_*, last
egen mean_hrs_elas_`gender'=rmean(hrs_elas_`gender'_1-hrs_elas_`gender'_$n_draws) if  temp_choicehh==1 & sample_`gender'==1  // single female's/male's hours elasticity (for each obs)
su mean_hrs_elas_`gender' if  temp_choicehh==1 & sample_`gender'==1,d  //summary of single females's hours elasticity across observations


*version 14 
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
//hours fit graph (histograms for two genders)(with the last random draw as previous draws are all overwritten)//////
/////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
if (`gender'==0) {
twoway     (histogram lhw                    if temp_choice==1 & sample_`gender'==1,  discrete percent color(green)) ///
		   (histogram temp_pred_lhw_`gender' if temp_choice==1  & sample_`gender'==1,  discrete percent color(none) lcolor(black)), ///
		   legend(order(1 "observed" 2 "predicted" )) ///
		   subtitle("Independent singles, Women") xtitle("weekly hours worked") ///
		   xlabel(0 ${lhw_rep_1_0} ${lhw_rep_2_0} ${lhw_rep_3_0}, valuelabel ) // FI adaptation (2026-09-29, tiinasav): FI representative hours (lhw_rep_k_g, FI master-elast.do: 17 / 37 / 50) - PL: 0 20 40 50
}	   
else {
twoway     (histogram lhw                    if temp_choice==1 & sample_`gender'==1,   discrete percent color(green)) ///
		   (histogram temp_pred_lhw_`gender' if temp_choice==1  & sample_`gender'==1,  discrete percent fcolor(none) lcolor(black)), ///
		   legend(order(1 "observed" 2 "predicted" )) ///
		   subtitle("Independent singles, Men") xtitle("weekly hours worked") ///
		   xlabel(0 ${lhw_rep_1_1} ${lhw_rep_2_1} ${lhw_rep_3_1}, valuelabel ) // FI adaptation (2026-09-29, tiinasav): FI representative hours (lhw_rep_k_g, FI master-elast.do: 17 / 37 / 50) - PL: 0 20 40 50
}	
fi_graph_save "$results_ls/singles-ind/his_hoursfit_`gender'.gph", replace // FI adaptation (2026-09-30, tiinasav): FUSE-safe fi_graph_save (a real run stopped here on a read-only .gph)
   
}  //end of loop end for gender


graph combine  "$results_ls/singles-ind/his_hoursfit_0" "$results_ls/singles-ind/his_hoursfit_1" 
fi_graph_export "$results_ls/singles-ind/his_hoursfit_bothgenders_indep.png", as(png) replace // FI adaptation (2026-09-29, tiinasav): FUSE-safe fi_graph_export


/////////////////////////////////////////
//graph of elasticity for both genders //
/////////////////////////////////////////
twoway (histogram mean_hrs_elas_0 if temp_choicehh==1 & sample_0==1 ,  color(green) ) ///
		   (histogram mean_hrs_elas_1 if temp_choicehh==1 & sample_1==1, ///
		    fcolor(none) lcolor(black)), legend(order(1 "female single" 2 "male single" )) ///
		   subtitle("Hours elasticity")
fi_graph_export "$results_ls/singles-ind/hrs_elas_single_indep.png", as(png) replace // FI adaptation (2026-09-29, tiinasav): FUSE-safe fi_graph_export


sum ils_dispy
//save singles_wage$impmethod.dta, replace  //try not to save too many data files to save disc space



///////////////////////////////
//histogram of du/dc, du/dlei//
///////////////////////////////
twoway (histogram dU_c_0 if sample_0==1 &temp_choicehh==1 ,  color(green) ) ///
		   (histogram dU_c_1 if sample_1==1 &temp_choicehh==1, ///
		    fcolor(none) lcolor(black)), legend(order(1 "female single" 2 "male single" )) ///
		   subtitle("MU wrt income")

		   fi_graph_export "$results_ls/singles-ind/dUdc_single_indep.png", as(png) replace // FI adaptation (2026-09-29, tiinasav): FUSE-safe fi_graph_export

		   
twoway (histogram dU_lei_0 if sample_0==1& temp_choicehh==1,  color(green) ) ///
		   (histogram dU_lei_1 if sample_1==1 &temp_choicehh==1, ///
		    fcolor(none) lcolor(black)), legend(order(1 "female single" 2 "male single" )) ///
		   subtitle("MU wrt leisure")

		   fi_graph_export "$results_ls/singles-ind/dUdlei_single_indep.png", as(png) replace // FI adaptation (2026-09-29, tiinasav): FUSE-safe fi_graph_export

su dU_c_0 dU_lei_0  dU2_c_0 dU2_lei_0  if sample_0==1& temp_choicehh==1  //female single
su dU_c_1 dU_lei_1 dU2_c_1 dU2_lei_1 if sample_1==1 & temp_choicehh==1  //male single


/////////////////////////////////////
//export estimation results to tex //
/////////////////////////////////////
// FI adaptation (2026-10-05, tiinasav): income note in EUR - PL (copied from HU/UK): "hundreds of HUF" / "hundreds of British Pounds".
fi_esttab  singles_0_wage$impmethod  singles_1_wage$impmethod using "$results_ls/singles-ind/ls_single_indep_10.tex", replace label cells(b(star fmt(3))) stats(ll r2_p N ) nonumbers mtitles("Men" "Women") ///
collabels(none) ///
title(Labour supply (utility function) estimation: Independent singles. ///
		Notes: Income in hundreds of EUR. ///
\label{tab:hours-singles}) ///
varlabels(r2_p pseudo-R^2) ///
addnote("*** Results significant at 0.1\%, ** 1\%, * 5\%.") //for writing tex including female and male(including at least three non-zero digits)

// FI adaptation (2026-10-05, tiinasav): income note in EUR - PL (copied from HU/UK): "hundreds of HUF" / "hundreds of British Pounds".
fi_esttab  singles_0_wage$impmethod  singles_1_wage$impmethod using "$results_ls/singles-ind/ls_single_indep_10.csv", replace label cells(b(star fmt(3))) stats(ll r2_p N ) nonumbers mtitles("Men" "Women") ///
collabels(none) ///
title(Labour supply (utility function) estimation: Independent singles. ///
		Notes: Income in hundreds of EUR. ///
\label{tab:hours-singles}) ///
varlabels(r2_p pseudo-R^2) ///
addnote("*** Results significant at 0.1\%, ** 1\%, * 5\%.") //for writing csv including female and male(including at least three non-zero digits)



/////////////////////////
////Income deciles  /////
/////////////////////////
xtile dec_hhcon0 = hhcon if sample_0==1 &temp_choicehh==1, nq(10)  //create decile variable for single female
xtile dec_hhcon1 = hhcon if sample_1==1 &temp_choicehh==1, nq(10)  //create decile variable for single male
bysort dec_hhcon0:su mean_hrs_elas_0 if sample_0==1 &temp_choicehh==1

bysort dec_hhcon1:su mean_hrs_elas_1 if sample_1==1 &temp_choicehh==1
//box plot
label var dec_hhcon0 "income decile"
graph box mean_hrs_elas_0 if temp_choicehh==1, ytitle(wage elasticity) over(dec_hhcon0)  subtitle("Independent singles, Women") note("Income decile" ///
"Lines indicate upper adjacent value, 75th percentile, median, 25th percentile, lower adjacent value.") 

		   fi_graph_export "$results_ls/singles-ind/wage_elas0_indep.png", as(png) replace // FI adaptation (2026-09-29, tiinasav): FUSE-safe fi_graph_export
		   
graph box mean_hrs_elas_1 if temp_choicehh==1, ytitle(wage elasticity) over(dec_hhcon1) subtitle("Independent singles, Men") note("Income decile" ///
"Lines indicate upper adjacent value, 75th percentile, median, 25th percentile, lower adjacent value.") 

		   fi_graph_export "$results_ls/singles-ind/wage_elas1_indep.png", as(png) replace // FI adaptation (2026-09-29, tiinasav): FUSE-safe fi_graph_export

		   
///////////////////
///summary stats //
///////////////////
*percent of obs with positive marginal utilities 
foreach i in dU_c dU_lei{
foreach gender in 0 1{
gen `i'_`gender'positive=(`i'_`gender'>0)
su `i'_`gender'positive if sample_`gender'==1 & temp_choicehh==1
}
}

*percent of obs with negative marginal utilities
foreach i in dU_c dU_lei{
foreach gender in 0 1{
cap drop `i'_`gender'negative
gen `i'_`gender'negative=(`i'_`gender'<0)
sum `i'_`gender'negative if sample_`gender'==1 & temp_choicehh==1
}
} 

/////////////////////////////////////////////
//output to Excel file with summary stats ///
/////////////////////////////////////////////
// FI adaptation (2026-09-30, tiinasav): 4a runs first and keeps PL's sheet(, replace), so each run starts the shared summary table afresh; 4b-4d add their own rows to it (without replace)
putexcel set "${summary_table}", sheet(${sheet}, replace) modify	   

putexcel A2=("Wage elasticities of hours of work")
putexcel A3=("Independent singles, women")
putexcel A4=("Independent singles, men")
// FI adaptation (2026-11-20, tiinasav): the elasticity from expected
// hours, weighted (fi_ls_elast above) - PL: mean of mean_hrs_elas_0/1
// (random draws, unweighted)
putexcel B3=(`fi_el_0')
putexcel B4=(`fi_el_1')

putexcel A9=("% obs with negative marginal utility wrt income")
putexcel A10=("Independent singles, women")
putexcel A11=("Independent singles, men")
// FI adaptation (2026-11-20, tiinasav): the shares and means below
// weighted by dwt ([pw = dwt]) - PL: unweighted
mean dU_c_0negative [pw = dwt] if sample_0==1 &temp_choicehh==1
putexcel B10=matrix(e(b)')
mean dU_c_1negative [pw = dwt] if sample_1==1 &temp_choicehh==1
putexcel B11=matrix(e(b)')

putexcel A15=("% obs with negative marginal utility wrt leisure")
putexcel A16=("Independent singles, women")
putexcel A17=("Independent singles, men")
mean dU_lei_0negative [pw = dwt] if sample_0==1 &temp_choicehh==1
putexcel B16=matrix(e(b)')
mean dU_lei_1negative [pw = dwt] if sample_1==1 &temp_choicehh==1
putexcel B17=matrix(e(b)')


//log likelihood 	
putexcel A22=("Log likelihood")
putexcel A23=("Independent singles, women")
putexcel A24=("Independent singles, men")

qui mean ll_0 if sample_0==1 
putexcel B23=matrix(e(b)')
qui mean ll_1 if sample_1==1 
putexcel B24=matrix(e(b)')


//obs vs predicted wages fit 
putexcel A28=("Mean hours")
putexcel A29=("Independent singles, women")
putexcel A30=("observed")
putexcel A31=("predicted")
putexcel A32=("Independent singles, men")
putexcel A33=("observed")
putexcel A34=("predicted")

	
qui mean lhw [pw = dwt] if temp_choice==1 & sample_0==1 
putexcel B30=matrix(e(b)')
qui mean temp_pred_lhw_0 [pw = dwt] if temp_choice==1 & sample_0==1 
putexcel B31=matrix(e(b)')

qui mean lhw [pw = dwt] if temp_choice==1 & sample_1==1 
putexcel B33=matrix(e(b)')
qui mean temp_pred_lhw_1 [pw = dwt] if temp_choice==1 & sample_1==1 
putexcel B34=matrix(e(b)')


log close
