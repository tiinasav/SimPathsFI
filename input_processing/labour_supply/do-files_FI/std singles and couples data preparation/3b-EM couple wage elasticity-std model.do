**************************************************************************
* 			Poland EM data (PL_2019_b3.txt data)
*run EM to get the ils_dispy for sample of couples resulting from a 10% increase in gross wage 
* AUTHORS:     PL original (SimPathsEU), Tiina Sävilammi (FI adaptation)
* LAST UPDATE: November 2026
************************************************************************
// FI adaptation (2026-09-29, tiinasav): FI copy of PL's script, run by FI
// master-elast.do after 2a, 2b and 3a. Changes, each marked below:
// - the +10 % gross wage goes on EUROMOD FI's own yem / yse (PL's
//   commented-out generic lines); PL's lines raise its PL-only earnings
//   components yempj yemtj yseag ysebs, which FI's data does not have
//   (script 1 uses yem / yse throughout, see its header); since 2026-10-13
//   also on EUROMOD FI's parts of yse (00A's ls_yse_parts), which EUROMOD
//   FI takes the self-employment income from;
// - EUROMOD run through fi_run_euromod.ado (FI system policy_year on the
//   exported file, via run_euromod_fi.py) instead of PL's Windows
//   executable with system PL_2018 and dataset PL_2019_b3;
// - forward slashes in the EUROMOD file paths (PL's backslash in front of
//   a macro stops it from expanding); FUSE-safe fi_log_using /
//   fi_export_delimited / fi_save;
// - n_choices / n_workchoices come from FI master-elast.do (not used here).

global file_log="${log}/EM_couples_elast"

cd "$local_data"

capture log close
fi_log_using "$file_log", replace // FI adaptation (2026-09-29, tiinasav): FUSE read-only-safe log using (fi_log_using.ado)
pwd

// FI adaptation (2026-09-29, tiinasav): n_choices and n_workchoices come from FI master-elast.do (00A's fi_hrs_cat_cutoffs), as in the other FI copies - PL: set to 4 and 3 here
*global n_choices = 4           // 4 choices: no work, plus 3 hours brackets. 						   
*global n_workchoices = $n_choices - 1     // 3 choices with positive supply of hours, 1 choice with 0 hours. 	

// FI adaptation (2026-10-07, tiinasav): only the wage imputation method in
// use ($impmethod, 00A) - PL builds both (foreach i in 1 2) although its
// master uses method 1 only; the second pass doubled this script's run time.
*PL original: foreach i in 1 2{
foreach i in $impmethod {   //loop begin for wage imputation method 
//local i=1  //only for wage1
foreach gender in 0 1{
use individuals_wage`i',clear
merge 1:1 idperson using temp_file.dta												//add additional information
drop _merge
// FI adaptation (2026-10-15, tiinasav): drop the tempvars (__000000 etc.)
// that script 1 saved into individuals_wage before its fix of 2026-10-15
// (fi_pt). Programs run below (fi_ls_unemp_adj's recast and merge) create
// tempvars of the same names (adult children 3, 2026-10-15: r(110)
// "variable __000000 already defined").
capture drop __0*
keep if temp_alt_nsq==1  //reduce EUROMOD burden
// FI adaptation (2026-10-05, tiinasav): the wage increase factor (PL: 1.1, +10 %) is 00A's ls_elast_wage_factor; 4a-4d scale the elasticities by the same factor.
replace yivwg=${ls_elast_wage_factor}*yivwg  if dgn==`gender' & temp_couples==1  //to be safe (new)
// FI adaptation (2026-09-29, tiinasav): +10 % on EUROMOD FI's own yem / yse (PL's commented-out lines, now active); PL raises its PL-only components yempj yemtj yseag ysebs instead (kept below, commented out)
replace yem=${ls_elast_wage_factor}*yem if dgn==`gender' & temp_couples==1 //increase gross wage by 10%
replace yse=${ls_elast_wage_factor}*yse if dgn==`gender' & temp_couples==1   //increase gross wage by 10%
// FI adaptation (2026-10-13, tiinasav): EUROMOD FI's parts of yse
// (00A's ls_yse_parts) raised by the same factor - EUROMOD FI takes the
// self-employment income from them, not from yse (script 1, fi_yse_parts),
// as PL raises its own parts yseag / ysebs (below, commented out).
foreach fi_p of global ls_yse_parts {
    replace `fi_p'=${ls_elast_wage_factor}*`fi_p' if dgn==`gender' & temp_couples==1
}
*replace yempj=1.1*yempj if dgn==`gender' & temp_couples==1
*replace yemtj=1.1*yemtj if dgn==`gender' & temp_couples==1
*replace yseag=1.1*yseag if dgn==`gender' & temp_couples==1
*replace ysebs=1.1*ysebs if dgn==`gender' & temp_couples==1

/*//for self-employed income, change yse, yseev, ysenr to be on the safe side, and then EM decides which vbls use (either yseev+ysenr or yse) depending on the switch of the TCA
replace yse=1.1*yseev if dgn==`gender' & temp_couples==1   //increase gross wage by 10%
replace yse=1.1*ysenr if dgn==`gender' & temp_couples==1   //increase gross wage by 10%
*/

// FI adaptation (2026-10-15, tiinasav): no PL counterpart. 00A's
// ls_unemp_alt = 2: the adjusted unemployment benefit at part-time hours
// with this run's raised earnings, from the full monthly allowances that
// script 1's (adult children 1's) first EUROMOD run saved in ub_level_wage`i'
// (fi_ls_unemp_adj.ado; F does not change with the wage, as yempv is not
// raised).
if ${ls_unemp_alt} == 2 fi_ls_unemp_adj using ub_level_wage`i'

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
fi_em_import "${em_output}/${file_output}.txt"                                                            //import data from txt file in output folder 
gen sim_flag=1  //to indicate that these are simulated observations
rename ils_dispy sim_ils_dispy
rename yem sim_yem
rename yse sim_yse
bysort idhh: egen sim_hhcon=sum(sim_ils_dispy) //hh income, should be done before keeping only the target sample
keep if dgn==`gender'  //important for couples' data

keep idperson idpartner sim_ils_dispy sim_hhcon sim_yem sim_yse
if (`gender' == 0){
fi_save "sim_110female_individuals_output_wage`i'",replace // FI adaptation (2026-09-29, tiinasav): FUSE-safe fi_save
}
else{
fi_save "sim_110male_individuals_output_wage`i'",replace // FI adaptation (2026-09-29, tiinasav): FUSE-safe fi_save
}

} //loop end for gender
}  //loop end for wage imputation method

*=======================================================================
*           Extract the sample of couples and define variables (with simulated female wage) 
*=======================================================================
// FI adaptation (2026-10-07, tiinasav): only the wage imputation method in
// use ($impmethod, 00A) - PL builds both (foreach i in 1 2) although its
// master uses method 1 only; the second pass doubled this script's run time.
*PL original: foreach i in 1 2{
foreach i in $impmethod {   //loop begin for wage imputation method 
//local i=1  //only for wage1
use "sim_110female_individuals_output_wage`i'",clear
drop idperson
rename idpartner idperson //for the puropose of merging with their partners
merge m:1 idperson using "couples_wage`i'.dta"
keep if _merge==3  //only keep the target sample of couples
drop _merge
su hhcon sim_hhcon
replace hhcon=sim_hhcon  //make hhcon=simulated hhcon
assert sim_hhcon==hhcon
drop sim_yem sim_yse  //there is no such vbls for female partners in IT_couples.dta
*replace sp_yem=sim_yem
*replace sp_yse=sim_yse
replace sp_ils_dispy=sim_ils_dispy //new

drop sim_*
gen sim_flag=10  //indicate that this is with simulated female partners wage
duplicates report idperson  //no duplicates
fi_save "sim_couples_110female_output_wage`i'",replace // FI adaptation (2026-09-29, tiinasav): FUSE-safe fi_save
}  //loop end for wage imputation method

*=======================================================================
*           Extract the sample of couples and define variables (with simulated male wage) 
*=======================================================================
// FI adaptation (2026-10-07, tiinasav): only the wage imputation method in
// use ($impmethod, 00A) - PL builds both (foreach i in 1 2) although its
// master uses method 1 only; the second pass doubled this script's run time.
*PL original: foreach i in 1 2{
foreach i in $impmethod {   //loop begin for wage imputation method 
//local i=1  //only for wage1
use "sim_110male_individuals_output_wage`i'",clear
merge 1:1 idperson using "couples_wage`i'.dta"
keep if _merge==3  //only keep the target sample of couples
drop _merge
su hhcon sim_hhcon
replace hhcon=sim_hhcon  //make hhcon=simulated hhcon
assert sim_hhcon==hhcon
replace yem=sim_yem
replace yse=sim_yse
replace ils_dispy=sim_ils_dispy //new

drop sim_*
gen sim_flag=11   //indicate that this is with simulated male partners wage
fi_save "sim_couples_110male_output_wage`i'",replace // FI adaptation (2026-09-29, tiinasav): FUSE-safe fi_save
}  //loop end for wage imputation method

log close
