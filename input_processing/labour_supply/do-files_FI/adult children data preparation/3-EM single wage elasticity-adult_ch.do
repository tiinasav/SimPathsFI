**************************************************************************
* 			Poland EM data (PL_2019_b3.txt data)
*run EM to get the ils_dispy for sample of adult children resulting from a 10% increase in gross wage 
* AUTHORS:     PL original (SimPathsEU), Tiina Sävilammi (FI adaptation)
* LAST UPDATE: November 2026
************************************************************************
// FI adaptation (2026-09-29, tiinasav): FI copy of PL's script, the adult
// children's counterpart of 3a and adapted the same way, each change
// marked below: the +10 % goes on EUROMOD FI's own yem / yse (PL: its
// PL-only earnings components yempj yemtj yseag ysebs; since 2026-10-13
// also on EUROMOD FI's parts of yse, 00A's ls_yse_parts), EUROMOD runs
// through fi_run_euromod.ado, forward slashes in the EUROMOD file paths,
// FUSE-safe writes, n_choices / n_workchoices from FI master-elast.do, and
// a log file of its own (PL sets none, so it wrote over adult children 2's).

// FI adaptation (2026-09-29, tiinasav): n_choices and n_workchoices come from FI master-elast.do (00A's fi_hrs_cat_cutoffs), as in the other FI copies - PL: set to 4 and 3 here
*global n_choices = 4          // 4 choices: no work, plus 4 hours brackets. 						   
*global n_workchoices = $n_choices - 1     // 3 choices with positive supply of hours, 1 choice with 0 hours. 
	
//update 1/2/2021: when Extract the sample of "singles" and define variables, save separately as sim_singles_indep_110_IT_individuals_output_wage`i'-dropped_sample 
//& sim_singles_dep_110_IT_individuals_output_wage`i'-dropped_sample

global file_log="${log}/EM_singles_elast-adult_ch" // FI adaptation (2026-09-29, tiinasav): PL sets no file_log here, so its log using reused adult children 2's name and overwrote that log

cd "$local_data"

capture log close
fi_log_using "$file_log", replace // FI adaptation (2026-09-29, tiinasav): FUSE read-only-safe log using (fi_log_using.ado)
pwd

// FI adaptation (2026-10-07, tiinasav): only the wage imputation method in
// use ($impmethod, 00A) - PL builds both (foreach i in 1 2) although its
// master uses method 1 only; the second pass doubled this script's run time.
*PL original: foreach i in 1 2{
foreach i in $impmethod {   //loop begin for wage imputation method 
//local i=1  //only do for wage1
use individuals_wage`i'-dropped_sample,clear
merge 1:1 idperson using temp_file-dropped_sample.dta												//add additional information
drop _merge
// FI adaptation (2026-10-15, tiinasav): drop the tempvars (__000000 etc.)
// that adult children 1 saved into individuals_wage before its fix of
// 2026-10-15 (fi_pt). Programs run below (fi_ls_unemp_adj's recast and
// merge) create tempvars of the same names: r(110) "variable __000000
// already defined" on 2026-10-15.
capture drop __0*
keep if temp_alt_n==1  //reduce EUROMOD burden

// FI adaptation (2026-10-05, tiinasav): the wage increase factor (PL: 1.1, +10 %) is 00A's ls_elast_wage_factor; 4a-4d scale the elasticities by the same factor.
// FI adaptation (2026-11-16, tiinasav): the wage is raised for everyone
// but the household copies of adult children 1 (00A's ls_ac_hh_copy),
// whose earnings stay as observed; temp_ac_copy is 0 for everyone in a
// preparation made before it.
capture confirm variable temp_ac_copy
if _rc != 0 gen byte temp_ac_copy = 0
replace yivwg=${ls_elast_wage_factor}*yivwg if temp_ac_copy != 1 //to be safe (new)
// FI adaptation (2026-09-29, tiinasav): +10 % on EUROMOD FI's own yem / yse (PL's commented-out lines, now active); PL raises its PL-only components yempj yemtj yseag ysebs instead (kept below, commented out)
replace yem=${ls_elast_wage_factor}*yem if temp_ac_copy != 1    //increase gross wage by 10%
replace yse=${ls_elast_wage_factor}*yse if temp_ac_copy != 1    //increase gross wage by 10%
// FI adaptation (2026-10-13, tiinasav): EUROMOD FI's parts of yse
// (00A's ls_yse_parts) raised by the same factor - EUROMOD FI takes the
// self-employment income from them, not from yse (script 1, fi_yse_parts),
// as PL raises its own parts yseag / ysebs (below, commented out).
foreach fi_p of global ls_yse_parts {
    replace `fi_p'=${ls_elast_wage_factor}*`fi_p' if temp_ac_copy != 1
}
*replace yempj=1.1*yempj
*replace yemtj=1.1*yemtj
*replace yseag=1.1*yseag
*replace ysebs=1.1*ysebs

/*
//for self-employed income, change yse, yseev, ysenr to be on the safe side, and then EM decides which vbls use (either yseev+ysenr or yse) depending on the switch of the TCA
replace yseev=1.1*yseev //increase gross wage by 10%
replace ysenr=1.1*ysenr //increase gross wage by 10%
*/

// FI adaptation (2026-10-15, tiinasav): no PL counterpart. 00A's
// ls_unemp_alt = 2: the adjusted unemployment benefit at part-time hours
// with this run's raised earnings, from the full monthly allowances that
// script 1's (adult children 1's) first EUROMOD run saved in ub_level_wage`i'-dropped_sample
// (fi_ls_unemp_adj.ado; F does not change with the wage, as yempv is not
// raised).
if ${ls_unemp_alt} == 2 fi_ls_unemp_adj using ub_level_wage`i'-dropped_sample

drop temp*
sort idhh
// FI adaptation (2026-11-11, tiinasav): fi_em_export - the work history liwwh in months in the EUROMOD input (EUROMOD's unit), years stay in memory
fi_em_export "${em_input}/${file_input}.txt", replace nolabel delim(tab) //create input data for EUROMOD // FI adaptation (2026-09-29, tiinasav): forward slashes (PL's backslash stops the macro from expanding) and FUSE-safe fi_export_delimited
************************************************************
*						Run EUROMOD with Stata
************************************************************
version 13
* Call EUROMOD 

capture erase "${em_output}/${file_output}.txt"        //erase previous output file, this is done in case EUROMOD call from Stata fails, to be sure we are not opening an early run of the model // FI adaptation (2026-09-29, tiinasav): forward slashes (fi_run_euromod also removes the file with shell rm -f, which works on a read-only file)
                                                           
// FI adaptation (2026-09-29, tiinasav): FI's EUROMOD run - fi_run_euromod.ado
// runs system policy_year on the file exported above through
// run_euromod_fi.py and checks that the output exists, as in script 1.
// PL's own line:
// shell <em_exe> -emPath <em_models> -sys PL_2018 -data PL_2019_b3 -forceOutputInEuro
fi_run_euromod

*import EUROMOD RUN
// FI adaptation (2026-11-11, tiinasav): fi_em_import - EUROMOD's output with liwwh back in years (see fi_em_export.ado)
fi_em_import "${em_output}/${file_output}.txt"  //import data from txt file in output folder // FI adaptation (2026-09-29, tiinasav): forward slashes
gen sim_flag=1  //to indicate that these are simulated observations
rename ils_dispy sim_ils_dispy
rename yem sim_yem
rename yse sim_yse
// FI adaptation (2026-11-16, tiinasav): the household copies of adult
// children 1 (00A's ls_ac_hh_copy) left out of the income, as in adult
// children 2
capture quietly merge 1:1 idperson using temp_file-dropped_sample.dta, keepusing(temp_ac_copy) keep(master match) nogenerate
capture confirm variable temp_ac_copy
if _rc != 0 gen byte temp_ac_copy = 0
quietly replace temp_ac_copy = 0 if missing(temp_ac_copy)
bysort idhh: egen sim_hhcon=total(sim_ils_dispy * (temp_ac_copy != 1)) //hh income, should be done before keeping only the target sample
drop temp_ac_copy
keep idperson sim_ils_dispy sim_hhcon sim_yem sim_yse
fi_save sim_110_individuals_output_wage`i'-dropped_sample,replace // FI adaptation (2026-09-29, tiinasav): FUSE-safe fi_save
}  //loop end for wage imputation method

*=======================================================================
*           Extract the sample of "singles" and define variables
*=======================================================================
// FI adaptation (2026-10-07, tiinasav): only the wage imputation method in
// use ($impmethod, 00A) - PL builds both (foreach i in 1 2) although its
// master uses method 1 only; the second pass doubled this script's run time.
*PL original: foreach i in 1 2{
foreach i in $impmethod {   //loop begin for wage imputation method 
//local i=1
use "sim_110_individuals_output_wage`i'-dropped_sample",clear
merge 1:1 idperson using "singles_wage`i'-dropped_sample.dta"
keep if _merge==3
drop _merge
su hhcon sim_hhcon
replace hhcon=sim_hhcon  //make hhcon=simulated hhcon
assert sim_hhcon==hhcon
replace yem=sim_yem
replace yse=sim_yse
replace ils_dispy=sim_ils_dispy //new

drop sim_*
gen sim_flag=1
//sim_singles_indep_110_individuals_output_wage`i'-dropped_sample 
preserve
keep if temp_singles_indep==1 & temp_adultchildflag==1 
fi_save "sim_singles_indep_110_individuals_output_wage`i'-dropped_sample",replace // FI adaptation (2026-09-29, tiinasav): FUSE-safe fi_save
restore

//sim_singles_dep_110_individuals_output_wage`i'-dropped_sample
preserve
keep if temp_singles_dep==1
fi_save "sim_singles_dep_110_individuals_output_wage`i'-dropped_sample",replace // FI adaptation (2026-09-29, tiinasav): FUSE-safe fi_save
restore

//save sim_singles_110_individuals_output_wage`i'-dropped_sample,replace
}  //loop end for wage imputation method

log close
