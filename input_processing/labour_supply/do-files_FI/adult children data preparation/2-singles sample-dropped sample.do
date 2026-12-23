***************************************************************************************************
* 		Poland EM data (PL_2019_b3.txt data)
*       Labour supply estimation-get sample for adult children and generate the vbls needed for ls 
* AUTHORS:     PL original (SimPathsEU), Tiina Sävilammi (FI adaptation)
* LAST UPDATE: November 2026
**************************************************************************************************

global file_log="singles_sample-dropped sample"

// FI adaptation (2026-09-29, tiinasav): n_choices and n_workchoices come from FI master-elast.do (00A's fi_hrs_cat_cutoffs: 4 = no work + 3 hours categories), as in the other FI copies - PL: set to 4 and 3 here
*global n_choices = 4         // 4 choices: no work, plus 3 hours brackets. 						   
*global n_workchoices = $n_choices - 1     // 3 choices with positive supply of hours, 1 choice with 0 hours. 	

cd "$local_data"

capture log close
fi_log_using "$file_log", replace // FI adaptation (2026-09-29, tiinasav): FUSE read-only-safe log using (fi_log_using.ado)
pwd
clear all

// FI adaptation (2026-09-29, tiinasav): globals from FI master-elast.do
// this script needs (the hours categories), checked here rather than
// assumed, so a run started from this script alone stops with their names.
local missing_globals ""
foreach g in n_choices min_hours_2_0 min_hours_3_0 {
    if "${`g'}" == "" local missing_globals "`missing_globals' `g'"
}
if "`missing_globals'" != "" {
    display as error "Globals not set:`missing_globals' - run this script from FI master-elast.do."
    exit 198
}
// FI adaptation (2026-10-05, tiinasav): seed from 00A (ls_seed) - PL: 1
set seed ${ls_seed}																//same seed gives same results	

*version 15

//update 1/2/2021: at the end of the do file, divide this sample into two subsamples: singles_indep_wage`i'-dropped_sample and singles_dep_wage`i'-dropped_sample

*loop through wage1, wage2: hours of work estimation for each gender (triple loop)

//loop over wage1, wage2
// FI adaptation (2026-10-07, tiinasav): only the wage imputation method in
// use ($impmethod, 00A) - PL builds both (foreach i in 1 2) although its
// master uses method 1 only; the second pass doubled this script's run time.
*PL original: foreach i in 1 2{
foreach i in $impmethod {   //loop begin for wage imputation method 
use "individuals_output_wage`i'-dropped_sample",clear
//assert bunct_s==0 //N/A for IT: making sure unemployment benefit (JSA): bunct_s=0 for every alternatives for everyone
gen sim_flag=0  //needed because this should contain the same variables as in dataset to be appended

merge m:1 idperson using "temp_file-dropped_sample.dta"												//add additional information
assert _merge==3
drop _merge

// FI adaptation (2026-09-29, tiinasav): FI's region dummies instead of
// PL's temp_region1-temp_region7 (the fixedcostx and lx lists below).
// Script 1 of the std chain makes one dummy per region of 00A's drgn1_lvlK
// list - FI's four NUTS2 regions, temp_region1-temp_region4 (see its
// Regions block) - and they reach temp_file-dropped_sample.dta through
// adult children script 1. The list is read from the data, so it is right
// also when script 1 did not run in the same Stata session. As in PL,
// every region enters the interactions; the final specification 4d uses
// none of them.
capture unab fi_regions : temp_region*
if _rc != 0 | "`fi_regions'" == "" {
    display as error "No temp_region* dummies in temp_file-dropped_sample.dta - run script 1 of the std chain and adult children script 1 first."
    exit 111
}
display "FI region dummies: `fi_regions'"

duplicates report temp_idorigperson2  //count how many unique individuals there are
di r(unique_value)

gen d40=(dag>=40)

gen d45=(dag>=45)

//dummy of living with elderly (aged>=50), including themselves
gen d50=(dag>=50)
bysort temp_idorighh:egen d_with_elderly50=total(d50)  //up to here d_with_elderly60=the no. of elderly in hh* $n_choices
replace d_with_elderly50=(d_with_elderly50>0)
label variable d_with_elderly50 "1(living with people aged 50+)"

//dummy of living with elderly (aged>=55), including themselves
gen d55=(dag>=55)
bysort temp_idorighh:egen d_with_elderly55=total(d55)  //up to here d_with_elderly60=the no. of elderly in hh* $n_choices
replace d_with_elderly55=(d_with_elderly55>0)
label variable d_with_elderly55 "1(living with people aged 55+)"

//dummy of living with elderly (aged>=60), including themselves
gen d60=(dag>=60)
bysort temp_idorighh:egen d_with_elderly60=total(d60)  //up to here d_with_elderly60=the no. of elderly in hh* $n_choices
replace d_with_elderly60=(d_with_elderly60>0)
label variable d_with_elderly60 "1(living with people aged 60+)"

//dummy of living with elderly (aged>=65), including themselves
gen d65=(dag>=65)
bysort temp_idorighh:egen d_with_elderly65=total(d65)  //up to here d_with_elderly60=the no. of elderly in hh* $n_choices
replace d_with_elderly65=(d_with_elderly65>0)
label variable d_with_elderly65 "1(living with people aged 65+)"

//dummy of living with elderly (aged>=70), including themselves
gen d70=(dag>=70)
bysort temp_idorighh:egen d_with_elderly70=total(d70)  //up to here d_with_elderly60=the no. of elderly in hh* $n_choices
replace d_with_elderly70=(d_with_elderly70>0)
label variable d_with_elderly70 "1(living with people aged 70+)"

//dummy of living with elderly (aged>=75), including themselves
gen d75=(dag>=75)
bysort temp_idorighh:egen d_with_elderly75=total(d75)  //up to here d_with_elderly60=the no. of elderly in hh* $n_choices
replace d_with_elderly75=(d_with_elderly75>0)
label variable d_with_elderly75 "1(living with people aged 75+)"

label variable les "economic status"   //les=4: pensioner
gen d_se=(les==2)  //dummy of being self-employed
label variable d_se "1(self-employed)"   

********


// FI adaptation (2026-11-16, tiinasav): the household copies of adult
// children 1 (00A's ls_ac_hh_copy) are left out, so the income stays the
// adult child's own with his or her own children, as with PL's split
// alone; temp_ac_copy is 0 for everyone in a preparation made before it.
capture confirm variable temp_ac_copy
if _rc != 0 gen byte temp_ac_copy = 0
bysort idhh: egen hhcon=total(ils_dispy * (temp_ac_copy != 1)) //hh income, should be done before keeping only the target sample
//assert hhcon==. if sim_flag==1
label variable hhcon "income"
keep if temp_singles==1 &temp_choicehh!=. //target sample: "singles", and keep only $n_choices rows for each individual
duplicates report temp_idorigperson2  //count how many unique individuals there are
di r(unique_value)

//check data structure
bysort temp_idorigperson2: egen double mean_choicehh=mean(temp_choicehh)  //compute the mean of flag of hh choice for the same individual
assert mean_choicehh==1/($n_choices) if temp_singles==1  //for an individual in "singles", 1 option is chosen from $n_choices options
assert lhw!=. & yem!=. & yse!=. if temp_singles==1 //make sure lhw, yse, yse are not missing for sample to be included in labour supply estimation

//generation of vbls
//house ownership
// FI adaptation (2026-09-29, tiinasav): note only, code unchanged - the
// amrtn codes below (1 mortgage, 2 outright, 5 social rent) are PL's and
// have not been checked against FI EUROMOD's amrtn. The dummies only feed
// interactions (incomex, fixedcostx, lx) that the final specification 4d
// does not use; check the codes before any specification does.
gen d_owner=(amrtn==1|amrtn==2)  
label variable d_owner "house owner (on mortgage or outright)"

gen d_owner_out=(amrtn==2)  //own outright
label variable d_owner_out "house owner (outright)"

gen d_owner_mort=(amrtn==1)  //own on mortgage
label variable d_owner_mort "house owner (on mortgage)" // FI adaptation (2026-09-29, tiinasav): label on d_owner_mort - PL labels d_owner_out here, overwriting its "outright" label (the std chain's 2a has it right)

gen d_renter_social=(amrtn==5)  //own on mortgage
label variable d_renter_social "house renter (social rented)"

***********************
gen leisure=24*7-lhw																//define leisure for utility function		
label variable leisure "leisure"

//participation dummy	
gen fixed_cost=(lhw>0)																//define a fixed-cost of work (dummy)
label variable fixed_cost "fixed cost for labour"

//gen part-time fixed cost
// FI adaptation (2026-09-29, tiinasav): the hours dummies below use FI's
// category bounds from FI master-elast.do (min_hours_2_0 = 35, start of
// the 35-40 category; min_hours_3_0 = 41) instead of PL's 40. PL's
// categories are 1-39 / 40 / 41+ and its alternatives' hours 20 / 40 / 50,
// so there lhw == 40 is category 2 and lhw >= 40 categories 2-3. FI's are
// 1-34 / 35-40 / 41+ with hours 17 / 37 / 50, where PL's 40 would make
// hrs_40 always 0 and hrs_40plus category 3 only - not Java's FI
// Hrs_40plus (categories 2-3, BenefitUnit.java; decision 2026-09-28).
// (the globals are checked at the top of this script)
gen part_fixed_cost=(lhw<${min_hours_2_0} &lhw>0)   //in HU full-time work is 40 hours per week // FI adaptation (2026-09-29, tiinasav): FI category 1 - PL: lhw<40
label variable part_fixed_cost "fixed cost for part-time work"

//gen full-time fixed cost
gen full_fixed_cost=(lhw>=${min_hours_2_0}) // FI adaptation (2026-09-29, tiinasav): FI categories 2-3 - PL: lhw>=40
label variable full_fixed_cost "fixed cost for full-time work"

//gen interaction of fixed cost with gender 
gen fixc_dgn=fixed_cost*dgn
lab var fixc_dgn "fixed cost for labour$\times$1(male)"

//social norm?
gen hrs_40=(lhw>=${min_hours_2_0} & lhw<${min_hours_3_0}) // FI adaptation (2026-09-29, tiinasav): FI category 2 (35-40 h) - PL: lhw==40, its category 2
label var hrs_40 "1(hours category 2: ${min_hours_2_0}-`=${min_hours_3_0}-1' hours)"

gen hrs_40plus=(lhw>=${min_hours_2_0}) // FI adaptation (2026-09-29, tiinasav): FI categories 2-3 = Java's FI Hrs_40plus - PL: lhw>=40
label var hrs_40plus "1(hours categories 2-3: ${min_hours_2_0}+ hours)"

//gen interaction of 40 hours dummy with gender  
gen hrs_40_dgn=hrs_40*dgn
lab var hrs_40_dgn "1(hours category 2)\times$1(male)"

gen hrs_40plus_dgn=hrs_40plus*dgn
lab var hrs_40plus_dgn "1(hours categories 2-3)\times$1(male)"

//experience variable 
//gen liwwh_0 = (liwwh==0) //zero experience 
gen liwwh_1 = (liwwh>=0 & liwwh<1) //less than a year experience  
gen liwwh_2 = (liwwh>=1 & liwwh<5) //1 to 5 years experience 
gen liwwh_3 = (liwwh>=5) //5+ years experience 
//lab var liwwh_0 "no experience"
lab var liwwh_1 "0-1 years (new entrants)"
lab var liwwh_2 "1-5 years (some experience)"
lab var liwwh_3 "5+ years (highly experienced)"

gen ln_liwwh = ln(liwwh + 1)

foreach var in liwwh  {
			gen `var'2=(`var'^2) 
			label variable `var'2 "`var'^2"
		}
		
* Generation of variables squared
		foreach var in leisure  hhcon {
			gen `var'2=(`var'^2) 
			label variable `var'2 "`var'^2"
		}

//rescale age and age^2
gen age_100=dag/100
label variable age_100 "age/100"

gen age2_10000= temp_age2/10000
label variable age2_10000 "age^2/10000"

//rescale hhcon and hhcon^2
gen hhcon_100=hhcon/100
label variable hhcon_100 "income/100"

gen hhcon2_10000= hhcon2/10000
label variable hhcon2_10000 "income^2/10000"

*generation of interactions with household income
global incomex "age_100 age2_10000 temp_n_ch temp_d_ch2 d_owner_out d_owner_mort d_renter_social temp_hhsize temp_dhe_1  temp_dhe_2 temp_dhe_3 temp_dhe_4 temp_dhe_5"
foreach x of varlist $incomex{
gen hhcon_100_`x'=hhcon_100*`x'
local varlabel : var label `x'
label variable hhcon_100_`x' "income/100#`varlabel'"
}

/*combining regions
//North West + North East= North
gen temp_north=temp_region1+temp_region2
lab var temp_north "North"
//South + Islands= South
gen temp_south_islands=temp_region4+temp_region5
lab var temp_south_islands "South and Islands"
*/

*generation of interactions with fixed cost for labour
global fixedcostx "temp_n_ch temp_d_ch2 temp_p_sick_dis temp_p_student d_owner_out d_owner_mort d_renter_social temp_p_pensioner temp_d_deh_L temp_d_deh_M temp_d_deh_H d60 d65 d70 `fi_regions' temp_dhe_1  temp_dhe_2 temp_dhe_3 temp_dhe_4 temp_dhe_5" // FI adaptation (2026-09-29, tiinasav): FI's regions (fi_regions, see the merge above) - PL: temp_region1-temp_region7
foreach x of varlist $fixedcostx{
gen fixc_`x'=fixed_cost*`x'
local varlabel : var label `x'
label variable fixc_`x' "fixed cost for labour#`varlabel'"
}

*generation of interactions with leisure
global lx "hhcon_100 age_100 age2_10000 temp_n_ch temp_d_ch* temp_d_deh_L temp_d_deh_M temp_d_deh_H `fi_regions' d_owner_out d_owner_mort d_renter_social temp_hhsize temp_dhe_1  temp_dhe_2 temp_dhe_3 temp_dhe_4 temp_dhe_5" // FI adaptation (2026-09-29, tiinasav): FI's regions (fi_regions, see the merge above) - PL: temp_region1-temp_region7
foreach x of varlist $lx{
gen lei_`x'=leisure*`x'
local varlabel : var label `x'
label variable lei_`x' "leisure#`varlabel'"
}

*estimate labour supply model and compute predicted choices
// LS model of choices (0,20,40,50). By default assumes quadratic utility. verbose shows more detail

bysort temp_idorigperson2: egen min_hhcon=min(hhcon)
drop if min_hhcon<=0                        //consumption is not allowed to be 0 or negative for lslogit
duplicates report temp_idorigperson2  //count how many unique individuals there are
di r(unique_value)

//divide this sample into two subsamples:

/*DP: Added filter for adult children for consistency with simulations , 15 Nob 2025 */
//singles_indep_wage`i'-dropped_sample
preserve
keep if temp_singles_indep==1 & temp_adultchildflag==1 
duplicates report temp_idorigperson2  //count how many unique individuals there are
di r(unique_value)

fi_save singles_indep_wage`i'-dropped_sample,replace // FI adaptation (2026-09-29, tiinasav): FUSE-safe fi_save
restore

//singles_dep_wage`i'-dropped_sample
preserve
keep if temp_singles_dep==1
fi_save singles_dep_wage`i'-dropped_sample,replace // FI adaptation (2026-09-29, tiinasav): FUSE-safe fi_save
restore

fi_save singles_wage`i'-dropped_sample,replace //still save this as will be used in EM sample (1.1wage) // FI adaptation (2026-09-29, tiinasav): FUSE-safe fi_save

}  //loop end for wage imputation method
log close


