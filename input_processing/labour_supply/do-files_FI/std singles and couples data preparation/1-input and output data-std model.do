/**************************************************************************************************
* PROJECT:         Poland EM Data (PL_2019_b3.txt)
* DO-FILE:         Labour supply EUROMOD input and output data generation
* AUTHORS:         Zhechun He, Daria Popova (PL original), Tiina Sävilammi
* LAST UPDATE:     December 2026
*
* PURPOSE:
*   - Prepare EUROMOD input/output data for labour supply estimation.
**************************************************************************************************/
// FI adaptation (2026-09-28, tiinasav): FI copy of SimPathsEU's own PL
// script (input_processing/labour_supply/do-files/std singles and couples
// data preparation/1-input and output data-std model.do, develop, PR #198),
// run by FI master-elast.do on EUROMOD FI's input data. Every deviation
// from PL is marked with an "FI adaptation" comment. The main ones:
// - region: EUROMOD's drgn2 (NUTS2) instead of drgn1 - EUROMOD FI's drgn1
//   has no regional variation (EUROMOD_FI.md) - with the region codes and
//   names of 00A_master_conditions_FI.do (drgn1_lvlK, now FI19 FI1B FI1C
//   FI1D); households in any other region (Aland) are dropped;
// - health: merged by id as in PL, but from the SimPaths panel wave of the
//   dataset's collection year instead of PL's EU-SILC P-file
//   (add_original_SILC_vars.do); PL's fill-in model is fitted on
//   interviewed respondents only;
// - earnings: EUROMOD FI's own yem / yse (PL rebuilds them from PL-only
//   components yempj yemtj yseag ysebs, and splits them back for EUROMOD);
//   since 2026-10-13 each alternative's yse is split back into EUROMOD
//   FI's parts of yse (00A's ls_yse_parts, fi_yse_parts.ado), as PL does
//   with yseag / ysebs, because EUROMOD FI takes yse from its parts;
// - hours: FI brackets and representative hours from FI master-elast.do;
// - education dummies: low = deh 0-2, medium = deh 3-4 (PL: 0-1, 2-4), the
//   ISCED split of SimPaths' own deh_c3 / deh_c4;
// - statutory retirement age: pension_age_table (00A), row of ls_health_panel_year;
// - low-wage group threshold: ls_lowwage_threshold, else the
//   ls_lowwage_pctile-th percentile of the observed hourly wage (00A);
// - weight of the low-wage wage equation in the predicted wage: P(low wage
//   | working) from the two selection probits' odds (PL: P1 / (P1 + P2));
// - Excel columns and REGRESSOR labels of the W1/M1/W2/M2 export computed
//   by fi_heckman_cols.ado instead of PL's hardcoded letters and names;
// - lists of benefits taken from the input data (not computed by
//   EUROMOD): fi_ls_ben_b1/b2/b3 (00A); since 2026-10-16 b3 also drops the
//   parental allowance and child home care allowance recipients and the
//   partner of a b3 recipient in a flexible couple; since 2026-11-10 the
//   parental allowance and home care allowance recipients stay, and
//   fi_ls_family_alt.ado sets both by hours alternative (since 2026-12-08
//   one rule: the family leave is the whole year or none);
// - unemployment benefits by hours alternative (since 2026-10-14,
//   fi_ls_unemp_alt.ado, 00A's ls_unemp_alt): none at hours above 0; at 0
//   hours 12 months for the observed recipients (PL keeps the input data's
//   benefits in every alternative); since 2026-10-15 (ls_unemp_alt 2) also
//   the adjusted benefit at part-time hours, with a second EUROMOD run
//   (fi_ls_unemp_level.ado, fi_ls_unemp_adj.ado); the observed employees'
//   benefit at 0 hours only with 00A's ls_ub_employed = 1 (default 0 since
//   2026-10-16); with ls_ub_elig_lag = 1 (since 2026-10-16) everyone's
//   benefit at 0 hours by the previous panel wave's activity status;
// - EUROMOD run through fi_run_euromod.ado; FUSE-safe fi_* file writes;
//   forward slashes in paths.

/**************************************************************************************************
* FILE DESCRIPTION
**************************************************************************************************

This .do file prepares data for labour supply estimation and generates EUROMOD input & output data.

(1) Household composition adjustment
(2) Definition of temp_singles, temp_couples, temp_not_flexible
(3) Wage estimation using Heckman selectivity model; predicted wages assigned in two ways:
        • wage1 – to everyone
        • wage2 – only to non-workers
(4) Expansion to labour supply alternatives
(5) Benefit counterfactual allocation adjustments
(6) Run EUROMOD for disposable income
(7) Split sample for estimation: singles vs couples

==========================
DATA FILTER – "SINGLES"
==========================
Singles are individuals who:
1. Have no partner (idpartner == 0), OR have a partner who is:
      - a student, OR
      - sick/disabled, OR
      - outside working age (<16 or >75), OR
      - a pensioner.
AND who themselves satisfy:
2. Working age (16 ≤ dag ≤ 75)
3. Not student (les != 6), not disabled/sick (les != 8), not pensioner (les != 4).

==========================
DATA FILTER – "COUPLES"
==========================
Both partners satisfy the flexible worker conditions above.

==========================
DATA FILTER – "NOT FLEXIBLE"
==========================
All individuals who are neither singles nor couples according to above definitions.

---------------------------
BENEFITS COUNTERFACTUALS
---------------------------
ASSUMPTION #1:
For singles with student/disabled partners: partner’s benefits are held constant across choices.

ASSUMPTION #2(A):
Simulated benefits – EUROMOD calculates correctly.

ASSUMPTION #2(B1):
Not simulated, compatible with work, depend on YEM/LHW → set to zero.

ASSUMPTION #2(B2):
Not simulated, NOT compatible with work, do not depend on YEM/LHW → set to observed amount.

ASSUMPTION #2(B3):
Not simulated, NOT work-compatible, received in observed state → individual excluded from sample.

---------------------------
INCOME COUNTERFACTUALS
---------------------------
Workers: assume income equals major source (yem or yse).
If yem == yse: use yem.
Non-workers: assume income = employed income.

---------------------------
WAGE IMPUTATION METHODS
---------------------------
wage1 – predicted wages for everyone  
wage2 – predicted wages only for non-workers
*/

global file_log      "Input_output_data"

/**************************************************************************************************
* IMPORT DATA
**************************************************************************************************/

cd "$local_data"
pwd

capture log close
fi_log_using "$file_log", replace // FI adaptation (2026-09-28, tiinasav): FUSE read-only-safe log using (fi_log_using.ado)

clear all
// FI adaptation (2026-10-05, tiinasav): seed from 00A (ls_seed) - PL: 1
set seed ${ls_seed}                                             // ensure replicability across runs
// FI adaptation (2026-12-04, tiinasav): weeks_per_month (00A, 365.25 /
// (7 * 12) as Java's WEEKS_PER_MONTH) replaces PL's 4.3 in every
// hours-to-month conversion of this script.
if "${weeks_per_month}" == "" {
    display as error "Script 1: global weeks_per_month not set - run 00A_master_conditions_FI.do first (in this same Stata session)."
    exit 198
}

// FI adaptation (2026-09-28, tiinasav): as in PL, run before the import;
// the FI version reads dhe from the SimPaths panel instead of PL's P-file
// (see that file's own note and the Health status section below).
run "${do_files}/add_original_SILC_vars.do"

// capture confirm file "$em_original/$file_input.txt"     // original confirmation step (kept)
import delimited "$em_original/$file_input.txt", clear delim(tab)   // import raw SILC-based file

// FI adaptation (2026-11-30, tiinasav): EUROMOD's hours flag lhw_f (4 =
// imputed from the income year's earnings, no hours at the interview) is
// kept as temp_lhw_imp for 00A's ls_lhw_selfrep before the flags go.
capture confirm variable lhw_f
if _rc == 0 {
    gen byte temp_lhw_imp = (lhw_f == 4) if !missing(lhw_f)
}
else {
    if ${ls_lhw_selfrep} == 1 {
        display as error "Script 1: ls_lhw_selfrep = 1 in 00A_master_conditions_FI.do needs EUROMOD's hours flag lhw_f, which ${file_input} does not have - set ls_lhw_selfrep 0."
        exit 111
    }
    gen byte temp_lhw_imp = .
}
capture drop *_f                          // important! They will mess up the ls alternatives if not dropped here
// FI adaptation (2026-09-28, tiinasav): `capture' added above - PL's data
// has EUROMOD's *_f flag variables; FI's may not, and a plain drop of a
// wildcard that matches nothing stops the script.

// FI adaptation (2026-09-30, tiinasav): the input data's own benefit and
// pension variables (b*, p*), listed now - before the script makes
// variables of its own - for the benefit table of the 11B report (see the
// benefit and pension table before beforeheckman below).
capture ds b* p*
global fi_ls_benvars_in "`r(varlist)'"

// FI adaptation (2026-09-28, tiinasav): variables this script reads from
// the EUROMOD input data, checked here so every missing one is named at
// once instead of failing deep in the script. The region variable
// (ls_em_region_var, 00A: drgn2) replaces PL's drgn1 - see the Regions
// section.
// FI adaptation (2026-09-29, tiinasav): the region variable goes through
// a local - a real run stopped on this foreach line when it named the
// global in its brace form, dollar sign plus the name in curly brackets
// ("code follows on the same line as open brace", r(198)). A brace-form
// global on a loop's opening line (foreach, forvalues, while) is avoided
// throughout the FI tree; use a local, "of global" or the plain dollar
// form instead.
local fi_missing ""
local fi_rgnvar "${ls_em_region_var}"
foreach v in idhh idperson idpartner idmother idfather dag dgn les deh dms `fi_rgnvar' liwwh lhw yem yse loc dwt {
    capture confirm variable `v'
    if _rc != 0 local fi_missing "`fi_missing' `v'"
}
if "`fi_missing'" != "" {
    display as error "Script 1: the EUROMOD input data lacks variable(s):`fi_missing'"
    exit 111
}
// FI adaptation (2026-09-28, tiinasav): yivwg (EUROMOD's predicted hourly
// wage) is overwritten with the Heckman prediction below; PL's data has
// it, FI's may not.
capture confirm variable yivwg
if _rc != 0 gen double yivwg = .

// FI adaptation (2026-09-28, tiinasav): the regions the model uses come
// from 00A_master_conditions_FI.do - drgn1_lvl1, drgn1_lvl2, ... (codes)
// and drgn1_lvlK_name (names), read in order until the first undefined
// one; level 1 is the reference. The codes are EUROMOD FI's
// ls_em_region_var (drgn2) codes. Households in any region not on the
// list are dropped here, whole: Aland is not modelled (user decision
// 2026-09-28), and nothing else is expected - the tab shows what went.
local fi_rg_codes ""
local k 1
while "${drgn1_lvl`k'}" != "" {
    local fi_rg_codes "`fi_rg_codes' ${drgn1_lvl`k'}"
    local ++k
}
local fi_nrg : word count `fi_rg_codes'
if `fi_nrg' < 2 {
    display as error "Script 1: fewer than two regions defined by drgn1_lvl1, drgn1_lvl2, ... in 00A_master_conditions_FI.do."
    exit 198
}
gen byte fi_rg_ok = 0
foreach c of local fi_rg_codes {
    replace fi_rg_ok = 1 if ${ls_em_region_var} == `c'
}
bysort idhh: egen byte fi_rg_hh_ok = min(fi_rg_ok)
qui count if fi_rg_hh_ok == 0
if r(N) > 0 {
    display as text "Dropping " r(N) " persons in households outside the 00A regions (${ls_em_region_var} codes:`fi_rg_codes'):"
    tab ${ls_em_region_var} if fi_rg_hh_ok == 0, missing
    drop if fi_rg_hh_ok == 0
}
drop fi_rg_ok fi_rg_hh_ok

// FI adaptation (2026-09-28, tiinasav): optional debug subset - whole
// households, so partner and parent links stay intact.
// FI adaptation (2026-09-29, tiinasav): a share of the households
// (ls_debug_share, 00A; 1 = full data) instead of the first N (the former
// ls_debug_max_hh), at the user's request (half the data). Household k in
// idhh order is kept when floor(k * share) steps up at k, which spreads the
// kept households evenly over idhh order (0.5: every second one) with no
// random draw, so the subset is the same on every run.
if ${ls_debug_share} < 1 {
    egen long fi_hh_seq = group(idhh)
    quietly summarize fi_hh_seq
    local fi_hh_all = r(max)
    keep if floor(fi_hh_seq * ${ls_debug_share}) > floor((fi_hh_seq - 1) * ${ls_debug_share})
    quietly summarize fi_hh_seq
    display as text "DEBUG SUBSET: " r(N) " persons in " floor(`fi_hh_all' * ${ls_debug_share}) " of `fi_hh_all' households kept (ls_debug_share = ${ls_debug_share} in 00A_master_conditions_FI.do; 1 = full data)."
    drop fi_hh_seq
}

*=======================================================================
*                           CORRECT ANOMALIES
*=======================================================================

// individuals aged < 18 in couples
// FI adaptation (2026-09-29, tiinasav): PL's 18 is 00A's age_form_partnership.
tab dag if dag < ${age_form_partnership} & idpartner > 0
replace dag = ${age_form_partnership} if dag < ${age_form_partnership} & idpartner > 0    /* (3 real changes made) */
                                                // Ensures no minor is recorded as part of a couple
                                                // (required for microsim consistency)


*----------------------------------------------------------------------------------------------------------------
*   NUMBER OF CHILDREN IN HOUSEHOLD & DUMMIES FOR CHILDREN BY AGE GROUP
*----------------------------------------------------------------------------------------------------------------

// RMK: these flag names do not follow convention but variables are then dropped
gen byte ch    = (dag <= ${age_max_dep_child})  // child indicator, 0–17 inclusive // FI adaptation (2026-09-29, tiinasav): PL's dag < 18 = 00A's age_max_dep_child (17)
// FI adaptation (2026-10-05, tiinasav): the child age groups 0-2, 3-6, 7-12 are kept as in PL: based on Java (the regressor D_Children2 and the child age groups of BenefitUnit.java), not 00A parameters.
gen byte ch2   = (dag <= 2)                      // children aged 0–2 // based on Java
gen byte ch6   = (dag >= 3 & dag <= 6)           // children aged 3–6 // based on Java
gen byte ch12  = (dag >= 7 & dag <= 12)          // children aged 7–12 // based on Java
gen byte ch17  = (dag >= 13 & dag <= ${age_max_dep_child}) // children aged 13–17 // FI adaptation (2026-10-05, tiinasav): upper bound = 00A's age_max_dep_child - PL: 17

sum ch*                                          // check plausibility of distribution of flags

sort idhh idperson
tempfile input                                   // create temporary storage of current dataset
save `input'


foreach childgr of varlist ch* {

    noi di "Children age group: `childgr'", _newline

    keep if `childgr' == 1                       // keep only children in this age group
    keep idhh idmother idfather dag              // keep identifiers and age for checks

    gen long temp_parent = idmother              // assign idmother as primary parent
    replace temp_parent = idfather if temp_parent==0  
                                                  // if mother missing, fallback to father
                                                  // !!! ISSUE: if both are 0 → temp_parent remains 0
                                                  //            This creates a pseudo-parent with id=0
                                                  //            Later dropped, but confirm intended behaviour.

    rename temp_parent idperson                  // parent becomes the “person” to whom child is assigned

    bysort idperson: gen int temp_n_`childgr' = _N   // count children in this age group per parent
    bysort idperson: gen int temp_d_`childgr' = (temp_n_`childgr' > 0)
                                                      // dummy: parent has ≥1 children in this group

    duplicates drop idperson, force                 // !!! FORCE deletes information without inspection  
                                                     //     Should check number dropped to avoid data loss

    drop dag idmother idfather                      // clean temporary dataset
    sort idhh idperson

    merge m:1 idhh idperson using `input'           // attach parent back to full dataset

    drop if _merge == 1                             // drop rows created artificially (idperson==0)
                                                     // but check counts in case of unintended loss
    drop _merge

    recode temp_n_`childgr' (. = 0)                 // set missing counts to zero
    recode temp_d_`childgr' (. = 0)                 // set missing dummies to zero

    save `input', replace                           // update working dataset for next iteration

}   // foreach childgr


drop ch*                                            // drop temporary raw child flags

label variable temp_d_ch    "1(children aged 0-17)"
label variable temp_d_ch2   "1(children aged 0-2)"
label variable temp_d_ch6   "1(children aged 3-6)"
label variable temp_d_ch12  "1(children aged 7-12)"
label variable temp_d_ch17  "1(children aged 13-17)"

label variable temp_n_ch    "number of children aged 0-17"
label variable temp_n_ch2   "number of children aged 0-2"
label variable temp_n_ch6   "number of children aged 3-6"
label variable temp_n_ch12  "number of children aged 7-12"
label variable temp_n_ch17  "number of children aged 13-17"

sum temp_d_ch* temp_n_ch*                          // quick sanity check of result


*----------------------------------------------------------------------------------
*     ASSIGN TO EACH PARTNER THE SUM OF HIS/HER CHILDREN & PARTNER'S CHILDREN
*     CREATE CHILDREN DUMMIES BY AGE GROUP
*----------------------------------------------------------------------------------

// Problem 1: children variables are attributed only to one parent
// Problem 2: partners might have different children variables

// Attribute the same values of children variables to the partner
foreach var of varlist temp_n_ch* temp_d_ch* {
    rename `var' partner_`var'                     // rename own child variables to partner_* to prepare for merge
}

keep idhh idpartner partner_temp_n_ch* partner_temp_d_ch*
rename idpartner idperson                         // !!! Replaces idperson with partner’s id
                                                  //     OK if idpartner=0 already dropped later
sort idhh idperson

// Merge the new dataset with the old one. Now each person has values for own kids and partner's kids
merge m:1 idhh idperson using `input'

drop if _merge == 1                                // individuals without partner (idpartner==0)
drop _merge


foreach var of varlist temp_n_ch* temp_d_ch* {

    assert `var' != .                              // ensures own child vars have no missing
                                                   // !!! may break if a parent genuinely has missing parent link

    recode partner_`var' (. = 0)                   // partners without children get a zero

    replace `var' = `var' + partner_`var'          // combine counts: own + partner's
                                                   // !!! POTENTIAL DOUBLE-COUNTING:
                                                   //     if the dataset incorrectly lists a child twice,
                                                   //     both parents might already have counted them
}

drop partner_temp_n_ch* partner_temp_d_ch*

egen test = rowtotal(temp_n_ch?*)                  // compute total children across age groups
noi di in y "Check number of children: these variables should be equal"
noi compare test temp_n_ch
assert test == temp_n_ch                           // ensures that age-specific counts sum to total
drop test

assert temp_d_ch != .                              // ensures no missing in dummies
                                                   // !!! If dataset contains no children at all,
                                                   //     this will still pass, but good to double check


*--------------------------------------------------------------------------------------------------------------------------
* Economic status
* 
*--------------------------------------------------------------------------------------------------------------------------
label var les "economic status"
label define temp_lab_les 0 " 0 - Pre-school" 1 " 1 - Farmer" 2 "2 - Employer or self-employed" 3 "3 - Employee" ///
4 "4 - Pensioner" 5 "5 - Unemployed" 6 "6 - Student" 7 "7 - Inactive" 8 "8 - Sick or disabled" 9 "9 - Other"
label values les temp_lab_les

*------------------------------------------------------------
*   Education
*------------------------------------------------------------

label define temp_lab_deh 0 "Not completed Primary" 1 "Primary" 2 "Lower Secondary" 3 "Upper Secondary" 4 "Post Secondary" 5 "Tertiary"
label values deh temp_lab_deh

// FI adaptation (2026-09-29, tiinasav): low = deh 0-2 and medium = deh 3-4
// (PL: 0-1 and 2-4), user decision 2026-09-29. This is the ISCED 0-2 /
// 3-4 / 5+ split of SimPaths' own deh_c3 / deh_c4 (02_create_variables_FI.do),
// which Java's Education enum reads, and what PL's own label says ("up to
// lower secondary"). With PL's split the low group - the reference of the
// education dummies - was empty in FI: nobody aged 18-64 in the EUROMOD FI
// data has deh 0-1 (basic school, peruskoulu, is lower secondary, deh 2),
// so the high-education dummy and its age interaction were dropped as
// collinear in the W1-M2 heckmans. The age interactions below follow.
gen byte temp_d_deh_L = (deh == 0 | deh == 1 | deh == 2)
label variable temp_d_deh_L "1(low education (up to lower secondary school; deh = 0-2))"
gen byte temp_d_deh_M = (deh == 3 | deh == 4)
label variable temp_d_deh_M "1(middle education (upper and post secondary school; deh = 3-4))"
gen byte temp_d_deh_H = (deh == 5)
label variable temp_d_deh_H "1(high education (tertiary school; deh = 5))"

*--------------------------------------------------------------------------------------------------------------------------
* Marital status
* 
*--------------------------------------------------------------------------------------------------------------------------
//DP: dms is useful to distinguish singles and previously partnered, otherwise living with a partner should prevail over civil status  
label var dms "marital status"
label def lab_dms 1 "single" 2 "married" 3 "separated" 4 "divorced" 5 "widowed"
label val dms lab_dms
*marital status dummies
tab dms   
gen partnered=(idpartner>0)
tab2 dms partnered

//Single never married 
gen temp_single=((dms==1) & idpartner==0) //define dummy of single
//gen temp_married=(dms==2)             //define dummy of married (this is not useful when the target is singles)
//gen temp_separated=(dms==3)                //define dummy of separated
//gen temp_divorced=(dms==4)             //define dummy of divorced
//gen temp_widowed=(dms==5)                //define dummy of widowed

//labels
label variable temp_single "single"
//label variable temp_married "married"
//label variable temp_separated "separated"
//label variable temp_divorced "divorced"
//label variable temp_widowed "widowed"


//Cohabiting/married
gen temp_partnered=( idpartner>0)     //(include all those who have a partner in hh)
label variable temp_partnered "partnered (married & partner in hh)"


//Separated / Divorced / Widowed to Previously partnered 
gen temp_pre_partnered=((dms==2|dms==3|dms==4|dms==5) & idpartner==0) //define dummy of previously partnered (this is not useful when the target is singles)
label variable temp_pre_partnered "previously partnered"

tab2 temp_single temp_partnered
tab2 temp_single temp_pre_partnered
tab2 temp_partnered temp_pre_partnered

*--------------------------------------------------------------------------------------------------------------------------
* Regions
* 
*--------------------------------------------------------------------------------------------------------------------------
/*
drgn1 = 2 if db040 == ""PL2""   
drgn1 = 4 if db040 == ""PL4""
drgn1 = 5 if db040 == ""PL5""
drgn1 = 6 if db040 == ""PL6""
drgn1 = 7 if db040 == ""PL7""
drgn1 = 8 if db040 == ""PL8""
drgn1 = 9 if db040 == ""PL9""

fre drgn1
					
		Freq.	Percent	Valid	Cum.
					
Valid	2	7479	14.79	14.79	14.79
	    4	8661	17.12	17.12	31.91
	    5	5131	10.14	10.14	42.05
	    6	8766	17.33	17.33	59.38
	    7	5285	10.45	10.45	69.83
	    8	9424	18.63	18.63	88.46
	    9	5835	11.54	11.54	100.00
	Total	50581	100.00	100.00	          
*/	


// FI adaptation (2026-09-28, tiinasav): region = ls_em_region_var (00A:
// drgn2), not drgn1. EUROMOD FI's drgn1 (NUTS1) is 1 for all of mainland
// Finland; the NUTS2 regions SimPaths FI uses are in drgn2, with the codes
// of 00A's drgn1_lvlK list (Region.java: FI19=1, FI1B=2, FI1C=3, FI1D=4).
// One dummy per listed region, in 00A's order - temp_regionK is the K-th
// region of that list (not tab, gen(), so the numbering holds even if a
// region is absent from a small sample). The lists downstream scripts use
// are set as globals: fi_ls_regions_all (all dummies; PL's 2a/2b use
// temp_region1-temp_region7) and fi_ls_regions_heck (all but the last, as
// PL's Heckman equations below omit their last region). PL's own block:
// labels for its drgn1 codes 2, 4-9 and tab drgn1, gen(temp_region).
cap label drop temp_lab_region
global fi_ls_regions_all ""
global fi_ls_regions_heck ""
forvalues k = 1/`fi_nrg' {
    local c : word `k' of `fi_rg_codes'
    label define temp_lab_region `c' "${drgn1_lvl`k'_name}", add
    gen byte temp_region`k' = (${ls_em_region_var} == `c')
    label variable temp_region`k' "${drgn1_lvl`k'_name}"
    global fi_ls_regions_all "${fi_ls_regions_all} temp_region`k'"
    if `k' < `fi_nrg' global fi_ls_regions_heck "${fi_ls_regions_heck} temp_region`k'"
}
label values ${ls_em_region_var} temp_lab_region
tab ${ls_em_region_var}

//fre drgn1
/*
ISSUE: The number of NUTS1 regions changes in Poland. 
	2005 - 2014: 6 NUTS1 regions 
	(5 - Polnocno-Zachodni, 6 - Polnocny, 1- Centralny, 3 - Wschodni, 
	2 - Poludniowy, 4 - Poludniowo-Zachodni)
	
	2015 - 2018: 9 NUTS 1 regions (unofficial)
	
	2018 - 2020: 7 NUTS1 regions 
	(4 - Polnocno-Zachodni, 6 - Polnocny, 7 - Centralny,  8 - Wschodni, 
	2 - Poludniowy, 5 - Poludniowo-Zachodni, 
	9 - Wojewodztwo Mazowieckie - parts of centralny and wschodni became 
	Wojewodztwo Mazowieckie)
	
https://stat.gov.pl/en/regional-statistics/classification-of-territorial-...
units/classification-of-territorial-units-for-statistics-nuts/...
the-nuts-classification-in-poland/

To address this, we agreed to merge the 3 regions that changed form in 2018 into 
one constant aggregate region to permit the inclusion of the remaining 
hetereogenity in the data. 	
*/
// FI adaptation (2026-09-28, tiinasav): PL merges the regions that
// changed in 2018 (comment above) into one; FI's NUTS2 regions have been
// stable since 2013, so temp_drgn1 is the region variable as it is. The
// name is kept so the output sections below stay PL's own; the reference
// level (00A's drgn1_lvl1, FI19) is omitted there, as in SimPaths FI's own
// regressions (PL omits its South, temp_drgn1_1, the same way). Globals
// for the output sections: fi_ls_regions_out (dummies 2..N) and
// fi_ls_region_names_out (their 00A names, the Excel REGRESSOR names).
gen temp_drgn1 = ${ls_em_region_var}

lab var temp_drgn1 "Region"
lab values temp_drgn1 temp_lab_region

fre temp_drgn1

*dummies 
global fi_ls_regions_out ""
global fi_ls_region_names_out ""
forvalues k = 1/`fi_nrg' {
    local c : word `k' of `fi_rg_codes'
    gen byte temp_drgn1_`k' = (temp_drgn1 == `c')
    lab var temp_drgn1_`k' "${drgn1_lvl`k'_name}"
    if `k' > 1 {
        global fi_ls_regions_out "${fi_ls_regions_out} temp_drgn1_`k'"
        global fi_ls_region_names_out "${fi_ls_region_names_out} ${drgn1_lvl`k'_name}"
    }
}


*--------------------------------------------------------------------------------------------------------------------------
* Health status 
* 
*-------------------------------------------------------------------------------------------------------------------------
// FI adaptation (2026-09-28, tiinasav): as in PL, dhe is merged by id from
// temp_dhe.dta (add_original_SILC_vars.do); FI's comes from the SimPaths
// panel wave of the dataset's own collection year instead of PL's EU-SILC
// P-file (see that file's note). FI merges on idperson alone (unique, and
// it contains idhh; the panel's idhh is reassigned for some children) and
// keeps only the EUROMOD persons, keep(master match): PL's merge would also
// add a person found only in the panel as an empty row. The match is shown
// for persons 16+; the unmatched are mainly households data_construction/FI
// dropped from the panel, and PL's own imputation step below fills them. A
// dhe already in the EUROMOD data (not expected) is replaced, its
// distribution shown first.
capture confirm variable dhe
if _rc == 0 {
    display as text "NOTE: the EUROMOD input data has its own dhe - replaced by the SimPaths panel's; its distribution:"
    tab dhe, missing
    drop dhe
}
// FI adaptation (2026-10-16, tiinasav): temp_dhe.dta also brings
// temp_l1_emp, the previous panel wave's activity status, which
// fi_ls_unemp_alt.ado uses with 00A's ls_ub_elig_lag = 1 (missing for
// persons not in the panel or not in its previous wave).
merge 1:1 idperson using "${local_data}/temp_dhe.dta", keep(master match)
display as text "SimPaths panel dhe merged by id, persons ${age_becomes_semi_responsible}+ (3 = found in panel wave ${ls_health_panel_year}):"
tab _merge if dag >= ${age_becomes_semi_responsible} & dag < .
label define fi_lab_dhe 1 "Poor" 2 "Fair" 3 "Good" 4 "Very good" 5 "Excellent", replace
label values dhe fi_lab_dhe
lab var dhe "Health status - imputed"
fre dhe
gen byte fi_in_panel = (_merge == 3) // FI adaptation (2026-09-28, tiinasav): kept for the dhe-by-source summary below
drop _merge

// FI adaptation (2026-09-29, tiinasav): no PL counterpart. Households
// found in only one of the two data sets are dropped (user decision
// 2026-09-29), switch ls_drop_unmatched_hh in 00A: a EUROMOD household
// none of whose members is in panel wave ls_health_panel_year goes
// (the id-link test's "In EUROMOD only" households - removed by the
// SimPaths data construction or never in the panel files). Whole
// households, so partner and parent links stay intact. The other
// direction needs nothing here: every panel household of the wave is in
// the EUROMOD data (id-link test), and panel-only persons never enter this
// file. After this, only children and any EUROMOD person missing from a
// household that is in the panel still get the fill-in below.
bysort idhh: egen byte fi_hh_in_panel = max(fi_in_panel)
quietly count if fi_hh_in_panel == 0
local fi_nomatch_p = r(N)
quietly egen byte fi_hh_tag = tag(idhh) if fi_hh_in_panel == 0
quietly count if fi_hh_tag == 1
local fi_nomatch_hh = r(N)
drop fi_hh_tag
if ${ls_drop_unmatched_hh} == 1 {
    display as text "Dropping `fi_nomatch_hh' EUROMOD households (`fi_nomatch_p' persons) with no member in panel wave ${ls_health_panel_year} (ls_drop_unmatched_hh = 1 in 00A)."
    drop if fi_hh_in_panel == 0
}
else {
    display as text "Keeping `fi_nomatch_hh' EUROMOD households (`fi_nomatch_p' persons) with no member in panel wave ${ls_health_panel_year} (ls_drop_unmatched_hh = 0 in 00A); their health is filled in below."
}
drop fi_hh_in_panel

// FI adaptation (2026-11-30, tiinasav): no PL counterpart (user decision
// 2026-11-30), switch ls_lhw_selfrep in 00A. EU-SILC asks the hours pl060
// only of persons who report being employed at the interview (pl032 1;
// GESIS: PL060_F -2 "Not applic. (PL032 not equal to 1)"), so EUROMOD
// imputes the hours of the others from the income year's earnings (lhw_f
// 4, temp_lhw_imp above): a mother at home at the interview who worked
// before her leave gets about full-time hours. The starting population
// sets the hours of the self-reported not employed to 0
// (02_create_variables_FI.do), so with ls_lhw_selfrep = 1 the observed
// choice of the utility models follows the same definition: imputed hours
// and self-reported not employed at the same interview (temp_sr_emp 0, the
// panel wave's les_c4 2-4, add_original_SILC_vars.do) -> lhw 0. Persons
// whose status is not known (not in the panel wave) keep their hours.
// Earnings and EUROMOD's les are not changed: the hours alternatives get
// their earnings from the wage of the alternatives, not the observed ones.
capture confirm variable temp_sr_emp
if _rc != 0 {
    display as error "Script 1: temp_sr_emp not in temp_dhe.dta - add_original_SILC_vars.do of 2026-11-30 or later writes it."
    exit 111
}
gen byte temp_lhw_sr0 = (temp_lhw_imp == 1 & temp_sr_emp == 0 & lhw > 0 & lhw < .)
display as text "Observed hours above 0, ages ${age_seek_employment}-${age_force_retire}: EUROMOD's imputation (temp_lhw_imp 1 = imputed from the income year's earnings) by the self-reported status at the interview (temp_sr_emp 1 = employed, 0 = not, . = not known):"
tab temp_lhw_imp temp_sr_emp if lhw > 0 & lhw < . & inrange(dag, ${age_seek_employment}, ${age_force_retire}), missing
// for the 11B report, before the hours are changed
preserve
    quietly keep if lhw > 0 & lhw < . & inrange(dag, ${age_seek_employment}, ${age_force_retire})
    gen byte n_pos = 1
    gen byte n_imp = (temp_lhw_imp == 1)
    gen byte n_imp_emp = (temp_lhw_imp == 1 & temp_sr_emp == 1)
    gen byte n_imp_not = (temp_lhw_imp == 1 & temp_sr_emp == 0)
    gen byte n_imp_unk = (temp_lhw_imp == 1 & missing(temp_sr_emp))
    collapse (sum) n_pos n_imp n_imp_emp n_imp_not n_imp_unk, by(dgn)
    gen byte lhw_selfrep = ${ls_lhw_selfrep}
    gen str40 em_dataset = "${file_input}"
    gen int panel_wave = ${ls_health_panel_year}
    gen str11 run_date = "`c(current_date)'"
    fi_save "${dir_reg_data}/diag_11_ls_lhw_selfrep_FI.dta", replace
restore
quietly count if temp_lhw_sr0 == 1
local fi_sr0_n = r(N)
if ${ls_lhw_selfrep} == 1 {
    display as text "ls_lhw_selfrep = 1 (00A): lhw set to 0 for `fi_sr0_n' persons with imputed hours who reported not being employed at the interview; by sex (dgn 0 women, 1 men):"
    tab dgn if temp_lhw_sr0 == 1
    replace lhw = 0 if temp_lhw_sr0 == 1
}
else {
    display as text "ls_lhw_selfrep = 0 (00A): EUROMOD's lhw kept; `fi_sr0_n' persons have imputed hours and reported not being employed at the interview."
}

// FI adaptation (2026-12-01, tiinasav): no PL counterpart (user decision
// 2026-12-01), for 00A's ls_child_terms. The age of each person's youngest
// child at the interview: own (the children's idmother / idfather) or the
// partner's, as in Java's benefit unit. The child's age is the panel
// wave's dag (temp_pan_dag, add_original_SILC_vars.do): the age at the
// interview, which the starting population has and Java adds one to each
// year. EUROMOD's dag is the age at the end of the income year, up to a
// year less; a child not in the panel wave gets it instead (counted
// below). temp_ych0-temp_ych2 = 1 if the youngest child is aged 0 / 1 / 2;
// 2a and 2b interact them with leisure, and 4a-4c use them with
// ls_child_terms = 1. Made whatever the switch is, for 4a-4c's table of
// employment by the youngest child's age (fi_ls_childfit.ado).
capture confirm variable temp_pan_dag
if _rc != 0 {
    display as error "Script 1: temp_pan_dag not in temp_dhe.dta - add_original_SILC_vars.do of 2026-12-01 or later writes it."
    exit 111
}
gen double temp_ch_age = cond(!missing(temp_pan_dag), temp_pan_dag, max(dag, 0))
quietly count if missing(temp_pan_dag) & dag <= ${age_max_dep_child}
display as text "Children aged 0-${age_max_dep_child} without an age from the panel wave (EUROMOD's dag used): " r(N)
tempfile fi_ych_base fi_ych_own fi_ych_prt
save `fi_ych_base'
keep idmother idfather temp_ch_age dag
quietly keep if dag <= ${age_max_dep_child}
gen long fi_ych_k = _n
rename (idmother idfather) (fi_ych_id1 fi_ych_id2)
quietly reshape long fi_ych_id, i(fi_ych_k) j(fi_ych_par)
quietly drop if fi_ych_id == 0 | missing(fi_ych_id)
collapse (min) fi_ycho = temp_ch_age, by(fi_ych_id)
rename fi_ych_id idperson
save `fi_ych_own'
use `fi_ych_base', clear
quietly merge 1:1 idperson using `fi_ych_own', keep(master match) nogenerate
save `fi_ych_base', replace
keep idperson fi_ycho
rename (idperson fi_ycho) (idpartner fi_ychp)
save `fi_ych_prt'
use `fi_ych_base', clear
quietly merge m:1 idpartner using `fi_ych_prt', keep(master match) nogenerate
* min() skips a missing argument: the younger of the own and the partner's
gen double temp_ych_int = min(fi_ycho, fi_ychp)
lab var temp_ych_int "Age at the interview of the youngest own or partner's child (panel)"
drop fi_ycho fi_ychp temp_ch_age
forvalues fi_a = 0/2 {
    gen byte temp_ych`fi_a' = (temp_ych_int == `fi_a')
    lab var temp_ych`fi_a' "1(youngest child aged `fi_a' at the interview)"
}
sort idhh idperson
display as text "Youngest child's age at the interview (0-3) by sex (dgn 0 women, 1 men), ages ${age_seek_employment}-${age_force_retire}:"
tab temp_ych_int dgn if inrange(temp_ych_int, 0, 3) & inrange(dag, ${age_seek_employment}, ${age_force_retire})

*impute missing values
gen dagsq = dag^2
fre dag if missing(dhe) 

*ordered probit model
recode dgn dag dagsq ${ls_em_region_var} (-9=.) , gen (dgn2 dag2 dagsq2 drgn12) // FI adaptation (2026-09-28, tiinasav): region variable of 00A (drgn2, see Regions)
fre dgn2 dag2 dagsq2 drgn12
// FI adaptation (2026-09-28, tiinasav): fitted on interviewed respondents
// only (fi_dhe_imp == 0): about half of the merged adults carry the
// panel's own imputation (FI's selected-respondent design), and a model
// fitted on another model's output is not wanted (user decision
// 2026-09-28). PL fits on every non-missing dhe - all PL values are
// observed PH010 answers. Base region = 00A's reference region (FI19);
// PL's ib3 is a PL region code.
xi: oprobit dhe i.dgn2 dag2 dagsq ib${drgn1_lvl1}.drgn12 if dhe < . & fi_dhe_imp == 0, vce(robust)
local fi_dhe_fill_N = e(N) // FI adaptation (2026-09-28, tiinasav): estimation sample size, for the report
predict pred_probs1 pred_probs2 pred_probs3 pred_probs4 pred_probs5, pr

*Identify the category with the highest predicted probability
egen max_prob = rowmax(pred_probs1 pred_probs2 pred_probs3 pred_probs4 pred_probs5)
*Impute missing values of dhe based on predicted probabilities
gen imp_dhe = .
replace imp_dhe = 1 if max_prob == pred_probs1
replace imp_dhe = 2 if max_prob == pred_probs2
replace imp_dhe = 3 if max_prob == pred_probs3
replace imp_dhe = 4 if max_prob == pred_probs4
replace imp_dhe = 5 if max_prob == pred_probs5

// FI adaptation (2026-09-29, tiinasav): PL's 16 here and below = 00A's
// age_becomes_semi_responsible (the age PH010 is asked from).
sum imp_dhe if missing(dhe) & dag>0 & dag<${age_becomes_semi_responsible}
sum imp_dhe if !missing(dhe) & dag>0 & dag<${age_becomes_semi_responsible}
sum imp_dhe if missing(dhe) & dag>=${age_becomes_semi_responsible}
sum imp_dhe if !missing(dhe) & dag>=${age_becomes_semi_responsible}

gen dhe_flag = missing(dhe)
lab var dhe_flag "=1 if dhe is imputed"
replace dhe = round(imp_dhe) if missing(dhe)

bys dhe_flag: fre dhe if dag<=${age_becomes_semi_responsible}
bys dhe_flag: fre dhe if dag>${age_becomes_semi_responsible}

drop dgn2 dag2 dagsq2 drgn12 _Idgn2_1 pred_probs* max_prob imp_dhe

// FI adaptation (2026-09-28, tiinasav): dhe by source - kept from the
// panel (interviewed, or the panel's own imputation) or filled by the step
// above (adults whose household is not in the panel wave, adults in it
// without dhe, children). Shown here and saved for
// 11B_reg_labour_supply_summary_FI.do (labour_supply_summary_FI.html),
// with the fill-in model's estimation sample size and the debug-subset
// setting (a debug run counts only its subset).
gen byte fi_dhe_src = .
replace fi_dhe_src = 1 if dag >= ${age_becomes_semi_responsible} & dag < . & dhe_flag == 0 & fi_dhe_imp == 0
replace fi_dhe_src = 2 if dag >= ${age_becomes_semi_responsible} & dag < . & dhe_flag == 0 & fi_dhe_imp == 1
replace fi_dhe_src = 3 if dag >= ${age_becomes_semi_responsible} & dag < . & dhe_flag == 1 & fi_in_panel == 1
replace fi_dhe_src = 4 if dag >= ${age_becomes_semi_responsible} & dag < . & dhe_flag == 1 & fi_in_panel == 0
replace fi_dhe_src = 5 if dag < ${age_becomes_semi_responsible}
replace fi_dhe_src = 6 if missing(fi_dhe_src)
local fi_a ${age_becomes_semi_responsible}
label define fi_lab_dhe_src 1 "`fi_a'+: interviewed in the panel" 2 "`fi_a'+: the panel's own imputation" ///
    3 "`fi_a'+: in the panel wave, dhe missing" 4 "`fi_a'+: not in the panel wave" /// FI adaptation (2026-09-29, tiinasav): person-level - after dropping the unmatched households, only persons missing from a household that is in the panel
    5 "Under `fi_a'" 6 "Age missing", replace
label values fi_dhe_src fi_lab_dhe_src
tab fi_dhe_src
tab dhe fi_dhe_src, col
preserve
    contract fi_dhe_src, freq(n)
    quietly summarize n
    gen long n_total = r(sum)
    gen double pct = 100 * n / n_total
    decode fi_dhe_src, gen(src_label)
    // FI adaptation (2026-09-29, tiinasav): wording made explicit (user's question what "Filled here" meant)
    gen str160 action = "Imputed in script 1 (PL's step): the most likely category of an ordered probit of dhe on sex, age, age squared and region"
    replace action = "Kept: observed PH010 answer (panel)" if fi_dhe_src == 1
    replace action = "Kept: the panel's own imputation (gologit2, random draw)" if fi_dhe_src == 2
    rename fi_dhe_src src
    gen long fill_model_N = `fi_dhe_fill_N'
    gen double debug_share = ${ls_debug_share} // FI adaptation (2026-09-29, tiinasav): was debug_max_hh
    gen byte drop_unmatched = ${ls_drop_unmatched_hh} // FI adaptation (2026-09-29, tiinasav): unmatched households, for the report
    gen long unmatched_hh = `fi_nomatch_hh'
    gen long unmatched_p = `fi_nomatch_p'
    gen str40 em_dataset = "${file_input}"
    gen int panel_wave = ${ls_health_panel_year}
    gen str11 run_date = "`c(current_date)'"
    fi_save "${dir_reg_data}/diag_11_ls_dhe_source_FI.dta", replace
restore
// FI adaptation (2026-09-29, tiinasav): no PL counterpart. Health category
// by source - observed answer, the panel's own imputation, filled in here -
// for the 11B report (user: the outputs belong in the summary HTML, not in
// the Stata log), so the most-likely-category fill-in can be compared with
// the observed distribution.
preserve
    keep if !missing(dhe)
    contract fi_dhe_src dhe, freq(n) zero
    decode fi_dhe_src, gen(src_label)
    capture decode dhe, gen(dhe_label)
    if _rc != 0 gen dhe_label = string(dhe)
    gen double debug_share = ${ls_debug_share}
    gen str11 run_date = "`c(current_date)'"
    fi_save "${dir_reg_data}/diag_11_ls_dhe_by_source_FI.dta", replace
restore
drop fi_dhe_src fi_dhe_imp fi_in_panel

/***************************** ADULT CHILD FLAG *******************************/
/*
Decision 24/10/25: Agreed that to be an adult child the following conditions 
have to hold: 
    - 18+ years old
    - Not in a partnership 
    - Lives with at least one parent
    - Is at least 15 years younger than both of their parents
    - At least one parent in the hh is working age and not retired. 
*/

/* Retirement status */
gen retired = (les == 4)
fre retired

/* Statutory retirement age (PL: women 60, men 65) */
// FI adaptation (2026-10-02, tiinasav): FI ages from the
// pension_age_table row (00A_master_conditions_FI.do, "<year> <age men>
// <age women>") of ls_health_panel_year, the collection year of the
// EUROMOD dataset and so the year its ages refer to - the same table
// 02_create_variables_FI.do uses, instead of PL's 65 / 60 (and of the flat
// 65 / 65 used here from 2026-09-28).
local pa_n : word count ${pension_age_table}
local pa_m ""
local pa_f ""
forvalues i = 1(3)`pa_n' {
    local pa_yr : word `i' of ${pension_age_table}
    if "`pa_yr'" == "${ls_health_panel_year}" {
        local pa_m : word `=`i'+1' of ${pension_age_table}
        local pa_f : word `=`i'+2' of ${pension_age_table}
    }
}
if "`pa_m'" == "" | "`pa_f'" == "" {
    display as error "pension_age_table (00A) has no row for ls_health_panel_year = ${ls_health_panel_year}."
    exit 198
}
display as text "Statutory retirement age in ${ls_health_panel_year}: men `pa_m', women `pa_f' (pension_age_table, 00A)."
gen dagpns = 0
replace dagpns = 1 if dgn == 1 & dag >= `pa_m'
replace dagpns = 1 if dgn == 0 & dag >= `pa_f'
fre dagpns

/* Merge in mother/father information */
add_mother_variables "retired dagpns dag"
add_father_variables "retired dagpns dag"

/* NEW variable name */
gen temp_adultchildflag = 0

/* Adult child basic definition */
// FI adaptation (2026-09-29, tiinasav): PL's 17 (minimum age) and 15
// (parent age gap, below) are 00A's ls_adult_child_min_age /
// ls_adult_child_parent_gap.
replace temp_adultchildflag = 1 if (idmother > 0 | idfather > 0) ///
    & dag >= ${ls_adult_child_min_age} & idpartner <= 0    

/* Exclude if both parents retired or at statutory retirement age */
replace temp_adultchildflag = 0 if mother_dagpns == 1 & father_dagpns == .
replace temp_adultchildflag = 0 if mother_dagpns == . & father_dagpns == 1
replace temp_adultchildflag = 0 if mother_dagpns == 1 & father_dagpns == 1

replace temp_adultchildflag = 0 if mother_retired == 1 & father_retired == .
replace temp_adultchildflag = 0 if mother_retired == . & father_retired == 1
replace temp_adultchildflag = 0 if mother_retired == 1 & father_retired == 1

replace temp_adultchildflag = 0 if mother_retired == 1 & father_dagpns == 1
replace temp_adultchildflag = 0 if father_retired == 1 & mother_dagpns == 1

/* Exclude if both parents < 15 years older than child */
replace temp_adultchildflag = 0 if father_dag - dag <= ${ls_adult_child_parent_gap} & mother_dag == .
replace temp_adultchildflag = 0 if father_dag == . & mother_dag - dag <= ${ls_adult_child_parent_gap}
replace temp_adultchildflag = 0 if father_dag - dag <= ${ls_adult_child_parent_gap} & mother_dag - dag <= ${ls_adult_child_parent_gap}

//fre temp_adultchildflag

*--------------------------------------------------------------------------------------------------------------------------
* work history
* 
*--------------------------------------------------------------------------------------------------------------------------
/* liwwh： LABOUR MARKET : In work : Work history (length of time in months) Number of months spent in employment*/
replace liwwh =liwwh /12 
label variable liwwh "work history (length of time in years)"
// FI adaptation (2026-11-11, tiinasav): years for the Stata side only -
// the EUROMOD input gets months (its own unit, data requirement document:
// liwwh = pl200 * 12) through fi_em_export.ado, and fi_em_import.ado turns
// EUROMOD's output back into years. Before 2026-11-11 EUROMOD got years.


*------------------------------------------------------------
* Hours worked
*------------------------------------------------------------
label variable lhw "labour market : hours worked per week"
fre lhw 
// FI adaptation (2026-12-21, tiinasav): "& !missing(lhw)" added. A missing
// lhw is larger than every number in Stata, so it would have become max_lhw
// hours and passed the later "lhw != ." checks. The count shows whether the
// EUROMOD input has any.
count if missing(lhw)
replace lhw = $max_lhw if lhw > $max_lhw & !missing(lhw) //ensure lhw doesn't go above weekly max 168 minus 42=(6*7) hours of sleep.
//(0 real changes made)
fre lhw 

histogram lhw, percent bin(20)
histogram lhw if dgn==1, percent bin(20)
histogram lhw if dgn==0, percent bin(20)


*lhw discretisation
// FI adaptation (2026-09-28, tiinasav): like PL, this script writes out
// exactly three work brackets per gender (bracket lines below and the
// representative hours); stop if FI master-elast.do's fi_hrs_cat_cutoffs
// ever gives another number, instead of silently ignoring a bracket.
if $n_workchoices != 3 {
    display as error "Script 1: n_workchoices = $n_workchoices, but this script (like PL's) is written for 3 work brackets."
    exit 198
}

* chosen hrs bracket
*female hrs bracket
gen byte temp_bracket_0 = 0
replace temp_bracket_0 = 1 if lhw >= $min_hours_1_0 &dgn==0
replace temp_bracket_0 = 2 if lhw >= $min_hours_2_0 &dgn==0
replace temp_bracket_0 = 3 if lhw >= $min_hours_3_0 &dgn==0
//replace temp_bracket_0 = 4 if lhw >= $min_hours_4_0 &dgn==0

*male hrs bracket
gen byte temp_bracket_1 = 0
replace temp_bracket_1 = 1 if lhw >= $min_hours_1_1 &dgn==1
replace temp_bracket_1 = 2 if lhw >= $min_hours_2_1 &dgn==1
replace temp_bracket_1 = 3 if lhw >= $min_hours_3_1 &dgn==1
//replace temp_bracket_1 = 4 if lhw >= $min_hours_4_1 &dgn==1

*female discretised hrs 
// FI adaptation (2026-09-28, tiinasav): FI representative hours per
// bracket (lhw_rep_k_g, FI master-elast.do: the Java discrete-mode
// midpoints 17 / 37 / 50) instead of PL's 20 / 40 / 50.
gen temp_lhw_dobs_0=0
replace temp_lhw_dobs_0=${lhw_rep_1_0} if temp_bracket_0 == 1
replace temp_lhw_dobs_0=${lhw_rep_2_0} if temp_bracket_0 == 2
replace temp_lhw_dobs_0=${lhw_rep_3_0} if temp_bracket_0 == 3
//replace temp_lhw_dobs_0=50 if temp_bracket_0 == 4

//male discretised hrs 
// FI adaptation (2026-09-28, tiinasav): FI representative hours per
// bracket (lhw_rep_k_g, FI master-elast.do: the Java discrete-mode
// midpoints 17 / 37 / 50) instead of PL's 20 / 40 / 50.
gen temp_lhw_dobs_1=0
replace temp_lhw_dobs_1=${lhw_rep_1_1} if temp_bracket_1 == 1
replace temp_lhw_dobs_1=${lhw_rep_2_1} if temp_bracket_1 == 2
replace temp_lhw_dobs_1=${lhw_rep_3_1} if temp_bracket_1 == 3
//replace temp_lhw_dobs_1=50 if temp_bracket_1 == 4

fre temp_lhw_dobs_0 if dgn==0
fre temp_lhw_dobs_1 if dgn==1

// FI adaptation (2026-09-29, tiinasav): part-time = FI hours category 1
// (1-34 h), full-time or more = categories 2-3 (35 h or more), from
// min_hours_2_0 (FI master-elast.do). PL: < 40 / >= 40, its categories
// being 1-39 / 40 / 41+; FI's 40 lies inside its 35-40 category.
*part-time hours 
gen pt = (lhw> 0 & lhw<.) * (lhw<${min_hours_2_0})
lab var pt "part-time employed (hours category 1: under ${min_hours_2_0} hours per week)"

*full-time or more hours  
gen ft = (lhw>0 & lhw<.) * (lhw>=${min_hours_2_0})
lab var ft "full-time employed (hours categories 2-3: ${min_hours_2_0}+ hours per week)"

 
*------------------------------------------------------------
* ln(hourly wage)
*------------------------------------------------------------
//v6: define discritized hours of work as median hours in the choice category 
//update in v7: define discritized hours of work as a particular no. (close to mid-point)
*Update in v6: discritize lhw before generating hourly wages, in order to reduce the "division bias"
* wages	

/*
fre yempj //employment income, permanent job (employment contract)
fre yemtj //employment income, temporary job (different than employment contract)
fre yseag //self-employment income from agriculture
fre ysebs //self-employment income from business (non-agricultural)

. fre yemmy ysemy

yemmy
-----------------------------------------------------------
              |      Freq.    Percent      Valid       Cum.
--------------+--------------------------------------------
Valid   0     |      32870      64.98      64.98      64.98
        1     |        296       0.59       0.59      65.57
        2     |        255       0.50       0.50      66.07
        3     |        258       0.51       0.51      66.58
        4     |        278       0.55       0.55      67.13
        5     |        232       0.46       0.46      67.59
        6     |        313       0.62       0.62      68.21
        7     |        425       0.84       0.84      69.05
        8     |        438       0.87       0.87      69.92
        9     |        394       0.78       0.78      70.70
        10    |        389       0.77       0.77      71.47
        11    |        393       0.78       0.78      72.24
        12    |      14040      27.76      27.76     100.00
        Total |      50581     100.00     100.00           
-----------------------------------------------------------

ysemy
-----------------------------------------------------------
              |      Freq.    Percent      Valid       Cum.
--------------+--------------------------------------------
Valid   0     |      46447      91.83      91.83      91.83
        1     |        793       1.57       1.57      93.39
        2     |        167       0.33       0.33      93.72
        3     |        101       0.20       0.20      93.92
        4     |         87       0.17       0.17      94.10
        5     |         91       0.18       0.18      94.28
        6     |        102       0.20       0.20      94.48
        7     |         52       0.10       0.10      94.58
        8     |         68       0.13       0.13      94.72
        9     |         44       0.09       0.09      94.80
        10    |         67       0.13       0.13      94.93
        11    |        106       0.21       0.21      95.14
        12    |       2456       4.86       4.86     100.00
        Total |      50581     100.00     100.00           
-----------------------------------------------------------
*/

/*update 2/2/2021: Note: we do not know the divide of lhw between employment income and self-employed income
//gen temp_obs_wage=temp_y/(lhw*4.3)    //observed wages
replace temp_y=temp_y*12/yemmy if yem>0  //this adjustment magnifies the original total monthly income if yemmy<12 & yem>0
gen temp_obs_wage=temp_y/(lhw*4.3)    //observed wages
*/ 
/* Employment income in PL model 
yempj	INCOME : Employment: permanent
yemtj	INCOME : Employment temporary
yseag	INCOME : Self Employment : Agriculture
ysebs	INCOME : Self Employment : Business
*/

*------------------------------------------------------------
* Separate employment and self-employment income
*------------------------------------------------------------
// FI adaptation (2026-09-28, tiinasav): EUROMOD FI's own yem / yse. PL
// sums PL-only components (yempj + yemtj employment, yseag + ysebs
// self-employment) because PL's EUROMOD model taxes them separately.
gen temp_yem = yem    // monthly employment income
gen temp_yse = yse    // monthly self-employment income
// FI adaptation (2026-10-13, tiinasav): no PL counterpart. EUROMOD FI's
// parts of yse (00A's ls_yse_parts) must be in the data - the hours
// alternatives' self-employment income goes into them further down
// (fi_yse_parts, as PL puts it into yseag / ysebs) - and in the data yse
// should equal their sum; persons where it does not are counted here.
local fi_ysp_sum ""
foreach fi_p of global ls_yse_parts {
    capture confirm variable `fi_p'
    if _rc != 0 {
        display as error "Part of yse `fi_p' (ls_yse_parts, 00A) is not in EUROMOD FI's data."
        exit 111
    }
    local fi_ysp_sum "`fi_ysp_sum' + `fi_p'"
}
quietly count if abs(yse - (0 `fi_ysp_sum')) > 1 & !missing(yse)
display as text "yse differs from the sum of its parts (${ls_yse_parts}) by more than 1 EUR for " r(N) " persons."

sum temp_yem if temp_yem < 0    
sum temp_yse if temp_yse < 0    

*------------------------------------------------------------
* Adjust income to an annual-equivalent based on months worked
*------------------------------------------------------------
* not that in EUROMOD annual wages are divided by 12 so we need to multiply by 12 to get back to annual wages 
* This adjustment magnifies the income if yemmy < 12
// FI adaptation (2026-09-28, tiinasav): PL's months-worked variables
// yemmy / ysemy may not exist in EUROMOD FI's data. Used in this order:
// yemmy and ysemy (PL); else liwmy (EUROMOD's months in work, one figure
// for both income types); else no adjustment, with a warning (hourly
// wages of part-year workers are then understated).
capture confirm variable yemmy ysemy
if _rc == 0 {
replace temp_yem = temp_yem * 12 / yemmy if temp_yem > 0

* Same for self-employment income
replace temp_yse = temp_yse * 12 / ysemy if temp_yse > 0
}
else {
    capture confirm variable liwmy
    if _rc == 0 {
        display as text "NOTE: yemmy/ysemy not in the data - annualising with liwmy (months in work)."
        replace temp_yem = temp_yem * 12 / liwmy if temp_yem > 0
        replace temp_yse = temp_yse * 12 / liwmy if temp_yse > 0
    }
    else display as text "WARNING: none of yemmy, ysemy, liwmy in the data - income not adjusted for months worked."
}

* Combine adjusted income
gen temp_y = temp_yem + temp_yse

sum temp_y if temp_y < 0

* Calculate observed hourly wage 
// FI adaptation (2026-12-04, tiinasav): PL's 4.3 -> weeks_per_month (00A)
gen temp_obs_wage=temp_y/(lhw*${weeks_per_month})   

drop temp_yem temp_yse
*------------------------------------------------------------
* remove outliers of wages (1% and 99% percentiles)
*------------------------------------------------------------	
count if temp_obs_wage==0 &lhw>0
//drop if temp_y==0 & lhw>0  //drop obs who have lhw>0 but temp_y=0
//If wage is zero but hours > 0, treat them as non-workers (lhw = 0). Then remove wage (set to missing).
replace lhw=0 if temp_obs_wage==0 //DP: this allows to keep these obs in the sample  
replace temp_obs_wage=. if lhw==0 //(1,015 real changes made, 1,015 to missing)

duplicates report idperson  //count how many unique individuals there are
// still 50581 obs
su temp_obs_wage if lhw>0
su temp_obs_wage if lhw==0 

***Trim wages instead of chopping????
/*
gen keepwage=(inrange(temp_obs_wage, r(p1), r(p99)))   //dummy of temp_obs_wage within 1st-99th percentiles
keep if keepwage==1 |lhw==0   //keep workers with wage within 1st-99th percentiles and non-workers
drop keepwage
*/
centile temp_obs_wage if lhw>0,  centile(1 2 3 4 5 95 96 97 98 99)  
return list
// FI adaptation (2026-09-29, tiinasav): cut points and method from 00A.
// The cut points are percentiles ls_wage_pctile_low / ls_wage_pctile_high
// (PL's 1 and 99, read there as r(c_1) and r(c_10) of the list above,
// which is kept as a view of both tails). ls_wage_trim = 0 winsorises
// (PL's active code); 1 trims - PL's commented-out block above, made
// runnable (it used r(p1) / r(p99), which the preceding summarize, without
// the detail option, never sets, so the same centile cut points are used)
// and applied to whole households (user decision 2026-09-29): PL's rule
// picks the workers outside the cut points, and each of them is dropped
// with everyone in their household, so no partner or child is left behind.
// FI adaptation (2026-10-02, tiinasav): no PL counterpart. Low tail of the
// observed hourly wage before the cut points below are applied, by sex, for
// all workers and for employees only (no self-employment income):
// percentiles 1, 2, 5 and 10 and the share below each ls_wage_lowtail_eur
// limit (00A), weighted with dwt (N unweighted), for the 11B report - to
// compare the lowest wages with Statistics Finland's hourly earnings and
// decide whether a floor is needed (user's question). Changes no data.
local fi_lt_lims "${ls_wage_lowtail_eur}"
local fi_lt_vars ""
foreach fi_l of local fi_lt_lims {
    capture confirm integer number `fi_l'
    if _rc != 0 {
        display as error "ls_wage_lowtail_eur (00A) must list whole euros; got `fi_l'."
        exit 198
    }
    local fi_lt_vars "`fi_lt_vars' sh_lt`fi_l'"
}
tempname fi_lt
tempfile fi_lt_f
postfile `fi_lt' byte dgn str8 grp long n double(p1 p2 p5 p10 `fi_lt_vars') using `fi_lt_f', replace
foreach fi_g in 0 1 {
    foreach fi_grp in all employee {
        local fi_if "lhw > 0 & temp_obs_wage < . & dgn == `fi_g'"
        if "`fi_grp'" == "employee" local fi_if "`fi_if' & yem > 0 & yse == 0"
        quietly count if `fi_if'
        local fi_n = r(N)
        if `fi_n' == 0 continue
        quietly _pctile temp_obs_wage if `fi_if' [aw=dwt], percentiles(1 2 5 10)
        local fi_post `"(`fi_g') ("`fi_grp'") (`fi_n') (`r(r1)') (`r(r2)') (`r(r3)') (`r(r4)')"'
        quietly summarize dwt if `fi_if'
        local fi_wtot = r(sum)
        foreach fi_l of local fi_lt_lims {
            quietly summarize dwt if `fi_if' & temp_obs_wage < `fi_l'
            local fi_post `"`fi_post' (100 * `r(sum)' / `fi_wtot')"'
        }
        post `fi_lt' `fi_post'
    }
}
postclose `fi_lt'
preserve
    use `fi_lt_f', clear
    gen str40 lims = "`fi_lt_lims'"
    gen str11 run_date = "`c(current_date)'"
    fi_save "${dir_reg_data}/diag_11_ls_wage_lowtail_FI.dta", replace
restore

quietly centile temp_obs_wage if lhw>0, centile(${ls_wage_pctile_low} ${ls_wage_pctile_high})
local fi_wage_lo = r(c_1)
local fi_wage_hi = r(c_2)
// FI adaptation (2026-09-29, tiinasav): workers at or beyond each cut
// point by sex, before winsorising or trimming, for the 11B report (the
// user asked whether the observed wages are capped; the outputs belong in
// the report, not in the log). The cut points are common to women and men.
foreach fi_g in 0 1 {
    quietly count if lhw > 0 & temp_obs_wage < . & dgn == `fi_g'
    local fi_nw_`fi_g' = r(N)
    quietly count if lhw > 0 & temp_obs_wage <= `fi_wage_lo' & dgn == `fi_g'
    local fi_nlo_`fi_g' = r(N)
    quietly count if lhw > 0 & temp_obs_wage >= `fi_wage_hi' & temp_obs_wage < . & dgn == `fi_g'
    local fi_nhi_`fi_g' = r(N)
}
local fi_hhdrop 0
local fi_n_hhp 0
if "${ls_wage_trim}" == "1" {
    gen keepwage=(inrange(temp_obs_wage, `fi_wage_lo', `fi_wage_hi'))   //dummy of temp_obs_wage within the cut points
    gen byte fi_wage_out = !(keepwage==1 | lhw==0)                       // PL's rule: a worker outside the cut points
    bysort idhh: egen byte fi_hh_out = max(fi_wage_out)
    quietly count if fi_wage_out == 1
    local fi_n_out = r(N)
    quietly count if fi_hh_out == 1
    local fi_n_hhp = r(N)
    egen byte fi_hh_tag = tag(idhh) if fi_hh_out == 1
    quietly count if fi_hh_tag == 1
    local fi_hhdrop = r(N)
    display "Hourly wage TRIMMED (ls_wage_trim = 1): `fi_n_out' workers outside percentiles ${ls_wage_pctile_low} (" `fi_wage_lo' ") and ${ls_wage_pctile_high} (" `fi_wage_hi' "); their households dropped: " r(N) " households, `fi_n_hhp' persons"
    drop if fi_hh_out == 1
    drop keepwage fi_wage_out fi_hh_out fi_hh_tag
}
else {
    display "Hourly wage winsorised (ls_wage_trim = 0) at percentile ${ls_wage_pctile_low} (" `fi_wage_lo' ") and percentile ${ls_wage_pctile_high} (" `fi_wage_hi' ")"
    replace temp_obs_wage = `fi_wage_lo' if temp_obs_wage <= `fi_wage_lo' & lhw>0
    replace temp_obs_wage = `fi_wage_hi' if temp_obs_wage >= `fi_wage_hi' & temp_obs_wage != . & lhw>0
}
preserve
    clear
    quietly set obs 1
    gen str10 method = cond("${ls_wage_trim}" == "1", "trim", "winsorise")
    gen double pctile_low = ${ls_wage_pctile_low}
    gen double cut_lo = `fi_wage_lo'
    gen double pctile_high = ${ls_wage_pctile_high}
    gen double cut_hi = `fi_wage_hi'
    foreach fi_g in 0 1 {
        gen long n_work_`fi_g' = `fi_nw_`fi_g''
        gen long n_lo_`fi_g' = `fi_nlo_`fi_g''
        gen long n_hi_`fi_g' = `fi_nhi_`fi_g''
    }
    gen long hh_dropped = `fi_hhdrop'
    gen long p_dropped = `fi_n_hhp'
    gen double debug_share = ${ls_debug_share}
    gen str11 run_date = "`c(current_date)'"
    fi_save "${dir_reg_data}/diag_11_ls_wage_caps_FI.dta", replace
restore

duplicates report idperson  //count how many unique individuals 
//still  50581  obs 
su temp_obs_wage if lhw>0 
/* Variable	Obs	Mean	Std. Dev.	Min	Max
					
temp_obs_w~e	20,864	22.55925	15.3138	.7588967	94.7368
*/
/*the mean looks about right. In 2019, the average gross monthly wage in Poland was approximately 4,918.17 PLN. Given that full-time employees typically work around 160 hours per month, 
this translates to an average gross hourly wage of about 30.74 PLN. The minimum gross monthly wage in 2019 was 2,250 PLN, equating to a minimum gross hourly rate of 14.70 PLN */

//Now restore temp_y using trimmed version of hourly wage 
// FI adaptation (2026-12-04, tiinasav): PL's 4.3 -> weeks_per_month (00A),
// here and in the two ln(wage) lines below.
replace temp_y = temp_obs_wage * lhw * ${weeks_per_month}
sum temp_y if temp_y>0
/*
Variable	Obs	Mean	Std. Dev.	Min	Max
					
temp_y	20,864	3930.793	2720.384	16.99983	30552.62
*/

//female ln(wage)
gen temp_lnwage=log(temp_y/(temp_lhw_dobs_0*${weeks_per_month}))	if temp_y>0	&dgn==0	//logarithm of hourly wage (yem: monthly employment income; temp_lhw_dobs: discritized Hours worked per week) weeks_per_month = 365.25/(7*12) 
//male ln(wage)
replace temp_lnwage=log(temp_y/(temp_lhw_dobs_1*${weeks_per_month}))	if temp_y>0	&dgn==1	//logarithm of hourly wage (yem: monthly employment income; temp_lhw_dobs: discritized Hours worked per week) weeks_per_month = 365.25/(7*12) 
label variable temp_lnwage "log(hourly wage)"
sum temp_obs_wage
sum temp_lnwage

//CHECK
assert lhw>0 if temp_y<.
su lhw if lhw<=0 &temp_y>0 //no obs 
//drop if lhw<=0 &temp_y>0 //to eliminate the above outliers
duplicates report idperson  //count how many unique individuals there are
//50581 obs 

*------------------------------------------------------------
* participation (binary: work and not work)
*------------------------------------------------------------	

gen temp_work=1 if temp_y<. //worker, either employed or self-employed
replace temp_work=0 if temp_y==.   //non-worder
fre temp_work 
*------------------------------------------------------------
* age squared
*------------------------------------------------------------
label variable dag "age"
	
gen temp_age2=dag^2 
label variable temp_age2 "age^2"
*------------------------------------------------------------
* household size
*------------------------------------------------------------
gen sizecount=1
bysort idhh:egen temp_hhsize=total(sizecount)
label variable temp_hhsize "household size"
drop sizecount


*=======================================================================
*           Target samples classification
*           
*=======================================================================
*keep working age people only (aged ${age_seek_employment}-${age_force_retire})
gen temp_workage=(dag>=${age_seek_employment} & dag <=${age_force_retire})   		//dummy of working age (aged 16 to 75) // FI adaptation (2026-09-29, tiinasav): PL's 16/75 = 00A's age_seek_employment / age_force_retire
count if temp_workage==1

//@@@ DATA FILTER -"singles" @@@
add_partner_variables "les temp_workage dag" 
sum partner_*

gen temp_p_student=(partner_les==6) //dummy of having a student partner
label variable temp_p_student "1(with a student partner)"

gen temp_p_sick_dis=(partner_les==8) //dummy of having a sick or disabled partner
label variable temp_p_sick_dis "1(with a sick or disabled partner)"

gen temp_p_pensioner=(partner_les==4) //dummy of having partner being a pensioner (updated 3 July 2020)
label variable temp_p_sick_dis "1(with a pensioner partner)"

gen temp_p_workage=(partner_temp_workage==1) //dummy of having a partner with working age (aged ${age_seek_employment}-${age_force_retire})

gen temp_p_elderly=(partner_dag>=${ls_elderly_partner_age}) //dummy of having a partner aged 70 or above // FI adaptation (2026-09-29, tiinasav): PL's 70 = 00A's ls_elderly_partner_age
label variable temp_p_elderly "1(with partner aged 70+)"

drop partner_les partner_temp_workage partner_dag

*--------------------------------------------------------------------------------------------------------------------------
* Inclusion in the "singles" sample: single member in the household, working age, not student (les!=6),  not sick or disabled (les!=8), not pensioner (les!=4)
* Note: temp_singles includes two mutually exclulsive groups: temp_singles_indep and temp_singles_dep
*--------------------------------------------------------------------------------------------------------------------------
//(updated 3 July 2020):les!=4 (not pensioner)
//update 16/2/2021 (idpartner>0&(temp_p_student==1|temp_p_sick_dis==1|temp_p_workage==0|temp_p_pensioner==1))
gen byte temp_singles = ((idpartner==0|(idpartner>0&(temp_p_student==1|temp_p_sick_dis==1|temp_p_workage==0|temp_p_pensioner==1))) & temp_workage == 1  & les != 6 & les != 8 & les != 4)  //dummy of target sample
//gen byte temp_singles = ((idpartner==0|temp_p_student==1|temp_p_sick_dis==1|temp_p_workage==0|temp_p_pensioner==1) & temp_workage == 1  & les != 6 & les != 8 & les != 4)  //dummy of target sample

label variable temp_singles "flag: Heckman sample (singles, working age, not student, not sick or disabled, not pensioner )"

tab les temp_singles
qui count if temp_singles==1
noi di in y "Target sample singles: number of observations, i.e  singles at working age, not student (les!=6), not sick or disabled (les!=8), not pensioner (les!=4): " r(N)  //Notice they can be of any marital status
// 10277 obs 
*Note that here the definition of "singles" is either those with no partners (not the same as marital status), or with a student partner or sick or disabled partner or out-of-working-age partner
tab les if temp_singles==1

*--------------------------------------------------------------------------------------------------------------------------
* Inclusion in the "singles_indep" sample: single member in the household, working age, not student (les!=6),  not sick or disabled (les!=8), not pensioner (les!=4)
* 
*--------------------------------------------------------------------------------------------------------------------------
gen temp_singles_indep=(idpartner==0 & temp_workage == 1  & les != 6 & les != 8 & les != 4)
label variable temp_singles "flag: Heckman sample (singles, working age, not student, not sick or disabled, not pensioner )"
duplicates report idperson  //count how many unique individuals there are
//50581 obs 

*--------------------------------------------------------------------------------------------------------------------------
* Inclusion in the "singles_dep" sample: within work age, not student (les!=6),  not sick or disabled (les!=8), not pensioner (les!=4),
*                                      with a partner who is student, sick or disabled, or out of working age 
* 
*--------------------------------------------------------------------------------------------------------------------------
//gen temp_singles_dep=(idpartner>0&(temp_p_student==1|temp_p_sick_dis==1|temp_p_workage==0) & temp_workage == 1  & les != 6 & les != 8 & les != 4)
gen temp_singles_dep=(idpartner>0&(temp_p_student==1|temp_p_sick_dis==1|temp_p_workage==0|temp_p_pensioner==1) & temp_workage == 1  & les != 6 & les != 8 & les != 4)  //update 16/2/2021
label variable temp_singles "flag: Heckman sample (with non-flexible partner, working age, not student, not sick or disabled, not pensioner )"
tab les if temp_singles_dep==1
//double check temp_singles includes two mutually exclulsive groups: temp_singles_indep and temp_singles_dep
assert temp_singles==temp_singles_indep+temp_singles_dep


//@@@ DATA FILTER -"couples" @@@
*--------------------------------------------------------------------------------------------------------------------------
* Inclusion in the sample: individuals in couples with both partners at working age, not student (les!=6),  not sick or disabled (les!=8)
* (Both partners are flexible in labour supply)
*--------------------------------------------------------------------------------------------------------------------------
//(updated 3 July 2020):les!=4 (not pensioner)
gen byte temp_couples = (idpartner>0 & temp_p_student==0 & temp_p_sick_dis==0 & temp_p_workage==1 &temp_p_pensioner==0 & temp_workage == 1  & les != 6 & les != 8& les != 4)  //dummy of target sample for "couples"
label variable temp_couples "flag: Heckman sample (couples, working age, not student, sick or disabled, not pensioner)"
tab les temp_couples
qui count if temp_couples==1
noi di in y "Target sample couples: number of observations, i.e  couples at working age, not student (les!=6), not sick or disabled (les!=8), not pensioner (les!=4): " r(N)  //Notice they can be of any marital status
tab les if temp_couples==1
tab dms	if temp_couples==1


//@@@ DATA FILTER -"not_flexible" @@@
gen temp_not_flexible=(temp_singles==0 &temp_couples==0)

tab lhw if temp_not_flexible==1
assert temp_singles+temp_couples+temp_not_flexible==1  //check the 3 categories are exclusive

// FI adaptation (2026-09-29, tiinasav): no PL counterpart. Weekly hours at
// one-hour resolution by sex and education (the dummies above: low = deh
// 0-2, medium = deh 3-4, high = deh 5) for the 11B report, at the user's
// request after the hours-category table showed heaping at 40 hours. The
// labour supply sample (temp_not_flexible == 0) with lhw > 0, i.e. the
// workers whose hours the utility models describe (lhw is capped at
// max_lhw above and set to 0 without an observed wage). Hours are
// rounded down to whole hours; nonint counts the non-integer values.
preserve
    keep if temp_not_flexible == 0 & lhw > 0 & lhw < .
    quietly count if lhw != floor(lhw)
    local fi_nonint = r(N)
    gen int hours = floor(lhw)
    gen byte edu = temp_d_deh_L + 2 * temp_d_deh_M + 3 * temp_d_deh_H
    replace edu = 9 if edu == 0
    contract hours dgn edu, freq(n)
    gen long nonint = `fi_nonint'
    gen double debug_share = ${ls_debug_share}
    gen str11 run_date = "`c(current_date)'"
    fi_save "${dir_reg_data}/diag_11_ls_hours_by_edu_FI.dta", replace
restore
su temp_singles_indep temp_singles_dep temp_couples temp_not_flexible
duplicates report idperson  //count how many unique individuals there are
// 50581  obs 

//check hours of work 
fre temp_lhw_dobs_0 if dgn==0 & temp_couples ==1 //24.3% with zero hours 
fre temp_lhw_dobs_1 if dgn==1 & temp_couples ==1 //8.6% with zero hours

fre temp_lhw_dobs_0 if dgn==0 & temp_singles_indep==1 //33.9% with zero hours 
fre temp_lhw_dobs_1 if dgn==1 & temp_singles_indep==1 //24.3% with zero hours

fre temp_lhw_dobs_0 if dgn==0 & temp_singles_dep==1 //48.2% with zero hours 
fre temp_lhw_dobs_1 if dgn==1 & temp_singles_dep==1 //26.5% with zero hours
/*In 2019, Poland's economic inactivity rates among individuals aged 15 to 64 were as follows:
Women: 37%
Men: 26%
This is higher than EU average but the data looks about right*/

// FI adaptation (2026-09-30, tiinasav): no PL counterpart. The input
// data's benefit and pension variables for the 11B report (user: the
// variables and their classification belong in the summary HTML, so the
// ones taken from the input data can be classified for
// fi_ls_ben_b1/b2/b3): persons with a positive amount in the labour supply
// sample (temp_not_flexible = 0), working (lhw > 0) and not working, their mean monthly amount, and the
// 00A list (b1/b2/b3) each variable is in - empty = not classified, i.e.
// its observed amount is kept in every hours alternative. Whether EUROMOD
// computes it or takes it from the input data comes from the EUROMOD output
// further below
// (diag_11_ls_benefit_sim_FI.dta).
preserve
    quietly keep if temp_not_flexible == 0
    quietly count
    local fi_bn_nls = r(N)
    quietly count if lhw > 0 & lhw < .
    local fi_bn_nwork = r(N)
    local fi_b1 "${fi_ls_ben_b1}"
    local fi_b2 "${fi_ls_ben_b2}"
    local fi_b3 "${fi_ls_ben_b3}"
    tempname fi_bn
    tempfile fi_bn_f
    postfile `fi_bn' str32 var long(n_all n_work n_nowork) double(mean_all mean_work mean_nowork) str4 cls using `fi_bn_f', replace
    foreach fi_v of global fi_ls_benvars_in {
        capture confirm numeric variable `fi_v'
        if _rc != 0 continue
        quietly summarize `fi_v' if `fi_v' > 0 & `fi_v' < ., meanonly
        local fi_na = r(N)
        local fi_ma = cond(r(N) > 0, r(mean), .)
        quietly summarize `fi_v' if `fi_v' > 0 & `fi_v' < . & lhw > 0 & lhw < ., meanonly
        local fi_nw = r(N)
        local fi_mw = cond(r(N) > 0, r(mean), .)
        quietly summarize `fi_v' if `fi_v' > 0 & `fi_v' < . & !(lhw > 0 & lhw < .), meanonly
        local fi_nn = r(N)
        local fi_mn = cond(r(N) > 0, r(mean), .)
        local fi_vv "`fi_v'"
        local fi_c ""
        if `: list fi_vv in fi_b1' local fi_c "b1"
        if `: list fi_vv in fi_b2' local fi_c "b2"
        if `: list fi_vv in fi_b3' local fi_c "b3"
        post `fi_bn' ("`fi_v'") (`fi_na') (`fi_nw') (`fi_nn') (`fi_ma') (`fi_mw') (`fi_mn') ("`fi_c'")
    }
    postclose `fi_bn'
    use `fi_bn_f', clear
    gen long n_ls = `fi_bn_nls'
    gen long n_ls_work = `fi_bn_nwork'
    gen double debug_share = ${ls_debug_share}
    gen str11 run_date = "`c(current_date)'"
    fi_save "${dir_reg_data}/diag_11_ls_benefits_FI.dta", replace
restore

fi_save beforeheckman,replace // FI adaptation (2026-09-28, tiinasav): FUSE-safe fi_save

*------------------------------------------------------------
* Heckman wage equations for male and female, respectively
*------------------------------------------------------------	
use beforeheckman,clear
//drop if temp_obs_wage<14 & lhw>0  

duplicates report idperson  //count how many unique individuals there are

* dgn: female 0, male 1
*Assumption: people don't distinguish being employed and self-employed when making both participation choices and hours of work choices
	label variable temp_d_ch "1(children aged 0-17)"
	label variable temp_d_ch2 "1(children aged 0-2)"
	label variable temp_d_ch6 "1(children aged 3-6)"
	label variable temp_d_ch12 "1(children aged 7-12)"
	label variable temp_d_ch17 "1(children aged 13-17)"

	
	label variable temp_n_ch "number of children aged 0-17"
	label variable temp_n_ch2 "number of children aged 0-2"
	label variable temp_n_ch6 "number of children aged 3-6"
	label variable temp_n_ch12 "number of children aged 7-12"
	label variable temp_n_ch17 "number of children aged 13-17"
		
//add interactions of education with age 
gen temp_int_dehH_dag = temp_d_deh_H*dag 
gen temp_int_dehM_dag = temp_d_deh_M*dag 
gen temp_int_dehL_dag = temp_d_deh_L*dag 
lab var temp_int_dehH_dag "high education*age"
lab var temp_int_dehM_dag "medium education*age"
lab var temp_int_dehL_dag "low education*age"
	
//Add occupational class dummies =A collapsed versin of ISCO = skill level 
/*LABOUR MARKET : Occupation (ISCO 1-Digit)
 0 Armed forces
 1 Senior officials and managers
 2 Professionals
 3 Technicians and associate professionals
 4 Clerks
 5 Service and sales workers
 6 Skilled agricultural
 7 Craft and trades workers
 8 Plant and machine operators
 9 Elementary  occupations
 -1 Not Applicable*/
recode loc (1/2 = 4) (3=3) (4/8=2) (9=1) (0=0) (10=0) (-1=0), gen(loc2)
lab var loc2 "Occupation (skill level) - 4 categories + never worked" 
cap label define loc2  4 "level 4" 3 "level 3" 2 "level 2" 1 "level 1" 0 "never worked"
label values loc2 loc2 
fre loc2
gen temp_loc2_0 =(loc2==0)	
gen temp_loc2_1 =(loc2==1)
gen temp_loc2_2 =(loc2==2)	
gen temp_loc2_3 =(loc2==3)	
gen temp_loc2_4 =(loc2==4)
replace temp_lnwage=. if loc2==0	
lab var temp_loc2_1 "skill level 1 (ISCO 9)"
lab var temp_loc2_2 "skill level 2 (ISCO 4-8)"
lab var temp_loc2_3 "skill level 3 (ISCO 3)"
lab var temp_loc2_4 "skill level 4 (ISCO 1-2)"

bysort deh: sum temp_obs_wage
bysort loc2: sum temp_obs_wage

*health status dummies
tab dhe, gen (temp_dhe_)
// FI adaptation (2026-09-29, tiinasav): the Heckman equations below leave
// out temp_dhe_2 (Fair), so Poor and Fair together are the health reference
// (PL: Poor alone), user decision 2026-09-29. Poor is small in every block
// (full data: 16 of 5,290 women and 21 of 5,544 men in the labour supply
// sample) and in the low-wage women's samples (second gender loop, W1) its
// 2 women were both not working: the selection probit did not converge
// (quasi-complete separation, constant without a standard error, which
// stops fi_heckman_cols) and the wage equation dropped temp_dhe_5 as
// collinear. The same reference in all ten equations keeps them alike.

// FI adaptation (2026-09-29, tiinasav): no PL counterpart. fi_heckman_diag.ado,
// called after every heckman below, records the sample sizes, the persons
// selected (wage observed) and not selected by health (dhe) and education
// (deh) category, and omitted or implausible coefficients, in frames saved
// after each call as diag_11_ls_heckman_samples/cells/coefs_FI.dta for the
// 11B report - the user's request after a debug run's W1 heckman did not
// converge (reference health category Poor with 2 women, both not working;
// no woman with deh 0-1). Start from empty frames; the options are the same
// for every call (seflag: ls_heck_se_flag, 00A).
foreach fi_fr in fi_hd_samples fi_hd_cells fi_hd_coefs {
    capture frame drop `fi_fr'
}
// FI adaptation (2026-09-29, tiinasav): education in the checks as the
// model's own groups (the dummies above: low = deh 0-2, medium = 3-4, high
// = 5) instead of raw deh, whose empty 0-1 rows only added noise.
capture drop fi_edu3
gen byte fi_edu3 = temp_d_deh_L + 2 * temp_d_deh_M + 3 * temp_d_deh_H
replace fi_edu3 = . if fi_edu3 == 0
label define fi_lab_edu3 1 "Low (deh 0-2)" 2 "Medium (deh 3-4)" 3 "High (deh 5)", replace
label values fi_edu3 fi_lab_edu3
local fi_hd_opts `"saveto("${dir_reg_data}") cats(dhe fi_edu3) seflag(${ls_heck_se_flag}) debug(${ls_debug_share})"'


//////////////////////////////////////////// 
/*Run wage regression for the whole sample*/
////////////////////////////////////////////

foreach gender in 0 1{ //beginning of gender loop 
//local gender=0 //for debugging
capture drop temp_lnw_`gender' 
capture drop temp_heckman_`gender'
capture drop temp_u_`gender'
capture drop temp_wage_`gender'
*note: region 6 is Warsaw 
*****************************************************************************************************************************************************
	// FI adaptation (2026-09-28, tiinasav): 00A's regions with the last omitted (fi_ls_regions_heck, see Regions), as PL omits its last (temp_region7) - PL: temp_region1-temp_region6
	// FI adaptation (2026-09-29, tiinasav): health dummies without temp_dhe_2 (Fair): Poor and Fair together are the reference (see the health status dummies above) - PL: temp_dhe_2-temp_dhe_5
	local covariates "dag temp_age2  temp_loc2_2 temp_loc2_3 temp_loc2_4  liwwh temp_dhe_3 temp_dhe_4 temp_dhe_5 ${fi_ls_regions_heck}"
	local selection "temp_single temp_pre_partnered temp_n_ch temp_d_ch2 dag temp_age2  temp_loc2_2 temp_loc2_3 temp_loc2_4 liwwh temp_dhe_3 temp_dhe_4 temp_dhe_5 ${fi_ls_regions_heck}"
	//DP: part-time dummy had a positive effect on wages

heckman temp_lnwage `covariates' if dgn==`gender' & temp_not_flexible==0,	///
select(`selection')  twostep
// FI adaptation (2026-09-29, tiinasav): sample, category-cell and coefficient checks for the 11B report (fi_heckman_diag.ado; leaves e(), r() and the data as they were)
fi_heckman_diag if dgn==`gender' & temp_not_flexible==0, block(all_`=cond(`gender'==0,"F","M")') label("`=cond(`gender'==0,"Women","Men")', all wage levels - wage prediction (1st gender loop)") `fi_hd_opts'
*******************************************************************************************************************************************************

****************
*output tables *
****************
version 13																

matrix results = r(table)
matrix results = results[1..6,1...]'   //extract the first six rows of results, and then transpose results
if (`gender' == 0){
putexcel set "$results_wi/all/wage", sheet("female wage") replace
}
else{
putexcel set "$results_wi/all/wage", sheet("male wage") modify
}
*putexcel set gender`gender'_wages, replace
putexcel A3 = matrix(results, names) //names nformat(number_d2)  //write estimates in Excel from cell A3 (Stata 13)
//putexcel A3 = matrix(results), names nformat(number_d2)  //write in Excel from cell A3 (Stata 15)
putexcel A45=("sigma")
putexcel B45=(e(sigma))

putexcel A46=("rho")
putexcel B46=(e(rho))

//predicted log wage
predict temp_lnw_`gender', ycon                //predict logwage (ycon option: expected value of the dependent variable conditional on the dependent variable being observed)
gen temp_heckman_`gender'=( e(sample)==1)
			                    
sum temp_lnwage temp_lnw_`gender' if e(sample) & temp_lnwage != . // RMK: average predicted on observed only 
sum temp_lnwage temp_lnw_`gender' if e(sample) // RMK: average predicted on all 
			                    
sum temp_lnwage temp_lnw_`gender' if e(sample) & temp_lnwage != . // RMK: average predicted on observed only 
sum temp_lnwage temp_lnw_`gender' if e(sample) // RMK: average predicted on all 

//R^2
predict temp_lnw2_`gender' if e(sample), ycon
corr temp_lnwage temp_lnw2_`gender' if e(sample)
putexcel A48=("R^2")  
putexcel B48=(r(rho)^2)  //R^2 of wage eqn
gen temp_R2_lnwage_`gender'=r(rho)^2  //store this variable for writing to tex later
 
//RMSE of wage eqn
gen double temp_u_`gender' = temp_lnwage - temp_lnw_`gender' if e(sample)
sum temp_u_`gender'

putexcel A47=("RMSE of wage eqn")  
putexcel B47=(r(sd))  //sd of the residuals of wage eqn

global heckmanwage "`covariates'"
global heckmanselection "`covariates' temp_single temp_pre_partnered  temp_n_ch temp_d_ch2"

macro list heckmanwage
//display labels for covariates of wage eqn & label for the dependent variable temp_lnwage (log(hourly wage))
global n_wagevars: word count $heckmanwage   //count the number of vars in list $heckmanwage

local row = 4
foreach x of varlist $heckmanwage{
describe `x'
local varlabel : var label `x'
putexcel B`row' = ("`varlabel'")
describe temp_lnwage
local ylabel: var label temp_lnwage
putexcel A`row' = ("`ylabel'")
local row = `row'+1
}
//for _cons
describe temp_lnwage
local ylabel: var label temp_lnwage
local n_wagevars=4+$n_wagevars
putexcel A`n_wagevars'= ("`ylabel'")


//display labels for covariates of selection eqn
macro list heckmanselection
local row = 4+$n_wagevars+1  //"+1" because need to leave a cell for _cons for the wage eqn
foreach x of varlist $heckmanselection {
describe `x'
local varlabel : var label `x'
putexcel B`row' = ("`varlabel'")

local row = `row'+1
}

//put in variance-covariance matrix of heckman
matrix results=e(V)
if (`gender' == 0){
putexcel set "$results_wi/all/wage_eV", sheet("female wage e(V)") replace
}
else{
putexcel set "$results_wi/all/wage_eV", sheet("male wage e(V)") modify
}
putexcel A3 = matrix(results, names) //names nformat(number_d2)  //write e(V) in Excel from cell A3 (Stata 13)

//display labels for e(V) matrix 
//Labels on the Excel rows (for e(V))
//-labels of covariates for wage eqn
local row = 5
foreach x of varlist $heckmanwage {
describe `x'
local varlabel : var label `x'
putexcel B`row' = ("`varlabel'")
local ylabel: var label temp_lnwage
putexcel A`row' = ("`ylabel'")
local row = `row'+1
}
//-(put the label of "temp_lnwage" for _cons in wage eqn)
local ylabel: var label temp_lnwage
local row=5+$n_wagevars
putexcel A`row'= ("`ylabel'")

//-labels of covariates for selection eqn
local row = 5+$n_wagevars+1  //"+1" because need to leave a cell for _cons for the wage eqn
foreach x of varlist $heckmanselection {
describe `x'
local varlabel : var label `x'
putexcel B`row' = ("`varlabel'")
local row = `row'+1
}

//Labels on the Excel columns (for e(V))
//-labels of covariates for wage eqn

local col=3
foreach x of varlist $heckmanwage {
describe `x'
local varlabel : var label `x'
fi_excelcol `col'   //Convert a column index into a name of an Excel column (e.g. 3->C) // FI adaptation (2026-09-29, tiinasav): fi_excelcol.ado (ADO/) instead of SSC excelcol
local colname `r(column)'    //`colname'is now the name of Excel column
putexcel B`row' = ("`varlabel'")
local ylabel: var label temp_lnwage
putexcel `colname'3 = ("`ylabel'")
putexcel `colname'4 = ("`varlabel'")
local col = `col'+1
}
//-(put the label of "temp_lnwage" for _cons in wage eqn)
local ylabel: var label temp_lnwage
local col=3+$n_wagevars
fi_excelcol `col'   //Convert a column index into a name of an Excel column (e.g. 3->C) // FI adaptation (2026-09-29, tiinasav): fi_excelcol.ado (ADO/) instead of SSC excelcol
local colname `r(column)'    //`colname'is now the name of Excel column
putexcel `colname'3= ("`ylabel'")
//-labels of covariates for selection eqn

local col=3+$n_wagevars+1  //"+1" because need to leave a cell for _cons for the wage eqn
foreach x of varlist $heckmanselection {
describe `x'
local varlabel : var label `x'
fi_excelcol `col'   //Convert a column index into a name of an Excel column (e.g. 3->C) // FI adaptation (2026-09-29, tiinasav): fi_excelcol.ado (ADO/) instead of SSC excelcol
local colname `r(column)'    //`colname'is now the name of Excel column
putexcel `colname'4 = ("`varlabel'")
local col = `col'+1
}
//for e(v) matrix row, put "_cons" as the last covariate for selection eqn (strangely, without this, the last covariate label will be the last covariate of the wage eqn, in this case "Northern Ireland". this does not happen in column labels)
//Also strangely, the following commands do not work if I put them before displaying labels for e(V) columns
if (`gender' == 0){
putexcel set "$results_wi/all/wage_eV", sheet("female wage e(V)") modify
}
else{
putexcel set "$results_wi/all/wage_eV", sheet("male wage e(V)") modify
}
global n_selectionvars: word count $heckmanselection   //count the number of vars in list $heckmanselection
local n_selectionvars=5+$n_wagevars+1+$n_selectionvars
putexcel B`n_selectionvars'= ("_cons")
fi_estimates_save heckman_`gender',replace  //to save .ster files // FI adaptation (2026-09-28, tiinasav): FUSE-safe fi_estimates_save
eststo heckman_`gender'
estadd scalar R2=temp_R2_lnwage_`gender'
//esttab heckman_`gender' using s_heckman_`gender'.csv, replace  label cells(b(fmt(20)) t(par fmt(2))) plain   //for simulation (plain, including all digits)
fi_esttab heckman_`gender' using heckman_`gender'.csv, replace label cells(b(star fmt(3)) t(par fmt(2))) stats(R2 N) //for writing csv (including at least three non-zero digits) // FI adaptation (2026-09-28, tiinasav): FUSE-safe fi_esttab
if (`gender' == 0){
fi_esttab heckman_`gender' using heckman_women.tex, replace label cells(b(star fmt(3)) t(par fmt(2))) stats(R2 N) /// FI adaptation (2026-09-28, tiinasav): FUSE-safe fi_esttab
title(Determinants of hourly wages, women aged ${age_seek_employment}-${age_force_retire}. Source: Our elaboration on EUROMOD input data for Finland\label{tab:wage-F}) //for writing tex(including at least three non-zero digits) // FI adaptation (2026-09-28, tiinasav): title text
}
else{
fi_esttab heckman_`gender' using heckman_men.tex, replace label cells(b(star fmt(3)) t(par fmt(2))) stats(R2 N) /// FI adaptation (2026-09-28, tiinasav): FUSE-safe fi_esttab
title(Determinants of hourly wages, men aged ${age_seek_employment}-${age_force_retire}. Source: Our elaboration on EUROMOD input data for Finland\label{tab:wage-M}) //for writing tex(including at least three non-zero digits) // FI adaptation (2026-09-28, tiinasav): title text
}

//capture drop R2
*anti-log transformation
//	gen double temp_u_`gender' = temp_lnwage - temp_lnw_`gender' if e(sample)  //this line was moved forward when entering Excel of RMSE
sum temp_u_`gender'

gen temp_wage_`gender' = exp(temp_lnw_`gender' + rnormal(0,r(sd)))  // to avoid retransformation bias


} //end of gender loop


fi_esttab  heckman_1 heckman_0 using "$results_wi/all/heckman_10.tex", replace label cells(b(star fmt(3))) stats(R2 N) nonumbers mtitles("Men" "Women") /// FI adaptation (2026-09-28, tiinasav): FUSE-safe fi_esttab
collabels(none) ///
title(Determinants of hourly wages, men and women aged ${age_seek_employment}-${age_force_retire}. Source: Our elaboration on EUROMOD input data for Finland /// FI adaptation (2026-09-28, tiinasav): title text
\label{tab:wage-MF}) ///
addnote("*** Results significant at 0.1\%, ** 1\%, * 5\%.") //for writing tex including female and male(including at least three non-zero digits)

fi_esttab  heckman_1 heckman_0 using "$results_wi/all/heckman_10.csv", replace label cells(b(star fmt(3))) stats(R2 N) nonumbers mtitles("Men" "Women") /// FI adaptation (2026-09-28, tiinasav): FUSE-safe fi_esttab
title(Determinants of hourly wages, men and women aged ${age_seek_employment}-${age_force_retire}. Source: Our elaboration on EUROMOD input data for Finland /// FI adaptation (2026-09-28, tiinasav): title text
\label{tab:wage-MF}) ///
collabels(none) ///
addnote("*** Results significant at 0.1\%, ** 1\%, * 5\%.") //for writing csv including female and male(including at least three non-zero digits)

gen temp_heckman=temp_heckman_0  //dummy of being included in the Heckman sample for female
replace temp_heckman=temp_heckman_1 if dgn==1  //dummy of being included in the Heckman sample for male

*=======================================================================
*           wage imputations
*=======================================================================

*------------------------------------------------------------
* // @@@ WAGE IMPUTATION METHOD #wage1 @@@
* make predicted wage=yivwg for everyone
*------------------------------------------------------------	

replace yivwg=temp_wage_0 if dgn==0   	     //For female, make predicted wage=yivwg (yivwg: name for predicted hourly wage in Euromod)
replace yivwg=temp_wage_1 if dgn==1   	     //For male, make predicted wage=yivwg (yivwg: name for predicted hourly wage in Euromod)

recode yivwg (.=-1)												//not-wages as -1

su temp_obs_wage yivwg if temp_work==1 & temp_heckman==1& yivwg!=-1
bysort dgn:su temp_obs_wage yivwg if temp_work==1 & temp_heckman==1 & yivwg!=-1

// FI adaptation (2026-10-05, tiinasav): PL's display-only summary of wages under 14 (PLN) removed.
*PL original: bysort dgn:su temp_obs_wage yivwg if temp_work==1 & temp_heckman==1 & yivwg!=-1 & temp_obs_wage<14



*********************************************
* Graph of predicted wage vs. observed wage *
*********************************************
**************
*scatterplot *
**************
foreach gender in 0 1 { //beginning of gender loop 
    twoway (scatter yivwg temp_obs_wage if dgn==`gender' & temp_heckman_`gender'==1 & yivwg!=.) (line temp_obs_wage temp_obs_wage if dgn==`gender') 
    fi_graph_export "$results_wi/all/wages_scatter_`gender'.png", as(png) replace // FI adaptation (2026-09-28, tiinasav): FUSE-safe fi_graph_export
	
************    
*histogram *
************    
/*DP: In 2019, the average gross monthly wage in Poland was approximately 4,918.17 PLN. Given that full-time employees typically work around 160 hours per month,
this translates to an average gross hourly wage of about 30.74 PLN. The minimum gross monthly wage in 2019 was 2,250 PLN, equating to a minimum gross hourly rate of 14.70 PLN */
 
if (`gender' == 0) {
    twoway ///
    (histogram temp_obs_wage if dgn==`gender' & temp_heckman_`gender'==1 & temp_obs_wage != . & temp_obs_wage<100, ///
        percent color(green) start(0) width(1)) ///
    (histogram yivwg if dgn==`gender' & temp_heckman_`gender'==1 & temp_obs_wage != .& yivwg<100, ///
        percent fcolor(none) lcolor(black) start(0) width(1)) ///
    , legend(order(1 "observed" 2 "predicted")) ///
      subtitle("Women") ///
      ytitle("percent") ///
      xtitle("hourly wage, EUR") /// FI adaptation (2026-09-28, tiinasav): EUR (PL: PLN)
      xscale(range(0 100))
}
else {
    twoway ///
    (histogram temp_obs_wage if dgn==`gender' & temp_heckman_`gender'==1 & temp_obs_wage != .& temp_obs_wage<100, ///
        percent color(green) start(0) width(1)) ///
    (histogram yivwg if dgn==`gender' & temp_heckman_`gender'==1 & temp_obs_wage != .& yivwg<100, ///
        percent fcolor(none) lcolor(black) start(0) width(1)) ///
    , legend(order(1 "observed" 2 "predicted")) ///
      subtitle("Men") ///
      ytitle("percent") ///
      xtitle("hourly wage, EUR") /// FI adaptation (2026-09-28, tiinasav): EUR (PL: PLN)
      xscale(range(0 100))
}
fi_graph_export "$results_wi/all/obs_wage_`gender'.png", as(png) replace // FI adaptation (2026-09-28, tiinasav): FUSE-safe fi_graph_export
 } //end of gender loop

 
duplicates report 

fi_save afterheckman,replace // FI adaptation (2026-09-28, tiinasav): FUSE-safe fi_save

////////////////////////////////////////////////////////////////////// 
/*Decision: run wage regression separately for low and high earners */
//////////////////////////////////////////////////////////////////////
/*DP: In 2019, the average gross monthly wage in Poland was approximately 4,918.17 PLN. Given that full-time employees typically work around 160 hours per month, 
this translates to an average gross hourly wage of about 30.74 PLN. The minimum gross monthly wage in 2019 was 2,250 PLN, equating to a minimum gross hourly rate of 14.70 PLN 
*/

histogram temp_obs_wage if deh<3, percent
histogram temp_obs_wage if deh>=3, percent

histogram temp_obs_wage if loc2==1, percent
histogram temp_obs_wage if loc2==2, percent
histogram temp_obs_wage if loc2==3, percent
histogram temp_obs_wage if loc2==4, percent

histogram temp_obs_wage , percent
// FI adaptation (2026-09-28, tiinasav): PL splits at 10 PLN/hour. FI uses
// ls_lowwage_threshold (EUR/hour, 00A) if set.
// FI adaptation (2026-09-30, tiinasav): otherwise the ls_lowwage_pctile-th
// percentile (00A: 10) of the observed hourly wage of the workers in the
// labour supply sample (temp_not_flexible = 0), women and men together as
// PL's single split (user decision 2026-09-30). This replaces PL's ratio
// 10 / 22.55925 x FI's mean trimmed hourly wage, which gave 10.65 EUR/hour
// in the 2026-09-29 run. The value used is printed and saved for 11B.
if "${ls_lowwage_threshold}" != "" {
    local fi_lowwage = ${ls_lowwage_threshold}
    local fi_lowwage_src "ls_lowwage_threshold"
}
else {
    if "${ls_lowwage_pctile}" == "" {
        display as error "Neither ls_lowwage_threshold nor ls_lowwage_pctile is set - set one of them in 00A_master_conditions_FI.do."
        exit 198
    }
    quietly _pctile temp_obs_wage if temp_not_flexible == 0 & temp_obs_wage > 0 & temp_obs_wage < ., percentiles(${ls_lowwage_pctile})
    local fi_lowwage = r(r1)
    local fi_lowwage_src "percentile ${ls_lowwage_pctile} of the observed hourly wage (ls_lowwage_pctile)"
}
display as text "Low-wage group threshold: `fi_lowwage' EUR/hour (`fi_lowwage_src')"
histogram temp_obs_wage if temp_obs_wage<`fi_lowwage', percent
histogram temp_obs_wage if temp_obs_wage>=`fi_lowwage', percent

//low wages group
gen group1 = .
replace group1 = 1 if temp_obs_wage>0 & temp_obs_wage<`fi_lowwage' // FI adaptation (2026-09-28, tiinasav): PL: <10
replace group1 = 0 if temp_obs_wage==.
fre group1

//high wages group 
gen group2 = . 
replace group2 = 1 if temp_obs_wage>=`fi_lowwage' & temp_obs_wage<. // FI adaptation (2026-09-28, tiinasav): PL: >=10
replace group2 = 0 if temp_obs_wage==.
fre group2  

gen nonworking = temp_obs_wage==.  
fre group1 group2 nonworking 

// FI adaptation (2026-09-29, tiinasav): no PL counterpart. Health (dhe),
// education (the dummies above: low = deh 0-2, medium = 3-4, high = 5) and
// region (temp_drgn1) by sex and wage group - not working, low wage
// (group1), normal wage (group2) - in the labour supply sample, for the 11B
// report: the user's request to see the small categories of the Heckman
// covariates by wage group (the full-data run's W1: dhe Poor with 2 women,
// both not working). The Heckman samples are these groups before listwise
// deletion. contract's zero option keeps the empty cells.
preserve
    keep if temp_not_flexible == 0
    gen byte wgrp = 0 if nonworking == 1
    replace wgrp = 1 if group1 == 1
    replace wgrp = 2 if group2 == 1
    replace wgrp = 9 if missing(wgrp)
    gen byte edu = temp_d_deh_L + 2 * temp_d_deh_M + 3 * temp_d_deh_H
    replace edu = 9 if edu == 0
    label define fi_lab_edu 1 "Low (deh 0-2)" 2 "Medium (deh 3-4)" 3 "High (deh 5)" 9 "Missing", replace
    label values edu fi_lab_edu
    keep dgn wgrp dhe edu temp_drgn1
    tempfile fi_wg_src fi_wg_out
    quietly save `fi_wg_src'
    local fi_first 1
    foreach v in dhe edu temp_drgn1 {
        use `fi_wg_src', clear
        contract dgn wgrp `v', freq(n) zero
        capture decode `v', gen(level_label)
        if _rc != 0 gen level_label = string(`v')
        replace level_label = "Missing" if missing(`v')
        rename `v' level
        gen str12 catvar = "`v'"
        if `fi_first' == 0 append using `fi_wg_out'
        quietly save `fi_wg_out', replace
        local fi_first 0
    }
    use `fi_wg_out', clear
    gen double lowwage = `fi_lowwage'
    gen double debug_share = ${ls_debug_share}
    gen str11 run_date = "`c(current_date)'"
    fi_save "${dir_reg_data}/diag_11_ls_wagegroup_cells_FI.dta", replace
restore

histogram temp_obs_wage if group1<., percent
histogram temp_obs_wage if group2<., percent
 
****************************************************************************************************************
*** 1) Heckman estimated on the sub-sample of individuals with low wages   
****************************************************************************************************************

foreach gender in 0 1{ //loop for women and men 
*local gender=0 //for debugging
capture drop temp_lnw_`gender'_group1 
capture drop temp_heckman_`gender'_group1
capture drop temp_u_`gender'_group1
capture drop temp_wage_`gender'_group1

************************************************************************************************************************************************************
    // FI adaptation (2026-09-28, tiinasav): 00A's regions with the last omitted (fi_ls_regions_heck, see Regions), as PL omits its last (temp_region7) - PL: temp_region1-temp_region6
    // FI adaptation (2026-09-29, tiinasav): health dummies without temp_dhe_2 (Fair): Poor and Fair together are the reference (see the health status dummies above) - PL: temp_dhe_2-temp_dhe_5
    local covariates "dag temp_age2  temp_loc2_2 temp_loc2_3 temp_loc2_4  liwwh temp_dhe_3 temp_dhe_4 temp_dhe_5 ${fi_ls_regions_heck}" //temp_d_deh_M temp_d_deh_H temp_int_dehM_dag temp_int_dehH_dag
	local selection "temp_single temp_pre_partnered temp_n_ch temp_d_ch2 dag temp_age2  temp_loc2_2 temp_loc2_3 temp_loc2_4 liwwh temp_dhe_3 temp_dhe_4 temp_dhe_5 ${fi_ls_regions_heck}" //temp_d_deh_M temp_d_deh_H temp_int_dehM_dag temp_int_dehH_dag

	heckman temp_lnwage `covariates' if dgn==`gender' & temp_not_flexible==0 & group1<.,	///
select(`selection')  twostep
	// FI adaptation (2026-09-29, tiinasav): sample, category-cell and coefficient checks for the 11B report (fi_heckman_diag.ado; leaves e(), r() and the data as they were)
	fi_heckman_diag if dgn==`gender' & temp_not_flexible==0 & group1<., block(g1_`=cond(`gender'==0,"F","M")') label("`=cond(`gender'==0,"Women","Men")', low wages (group1) - wage prediction (2nd gender loop)") `fi_hd_opts'
************************************************************************************************************************************************************

****************
*output tables *
****************
version 13																

matrix results = r(table)
matrix results = results[1..6,1...]'   //extract the first six rows of results, and then transpose results
if (`gender' == 0){
putexcel set "$results_wi/wage", sheet("female wage_group1") replace
}
else{
putexcel set "$results_wi/wage", sheet("male wage_group1") modify
}
*putexcel set hu_gender`gender'_wages, replace
putexcel A3 = matrix(results, names) //names nformat(number_d2)  //write estimates in Excel from cell A3 (Stata 13)
//putexcel A3 = matrix(results), names nformat(number_d2)  //write in Excel from cell A3 (Stata 15)
putexcel A45=("sigma")
putexcel B45=(e(sigma))

putexcel A46=("rho")
putexcel B46=(e(rho))

////////////////////////////////////////predicted log wage////////////////////////////////////////////////////////////////////////////////////////////////////////////////
predict temp_lnw_`gender'_group1, ycon     //predict logwage (ycon option: expected value of the dependent variable conditional on the dependent variable being observed)
gen temp_heckman_`gender'_group1=( e(sample)==1)
			                    
sum temp_lnwage temp_lnw_`gender'_group1 if e(sample) & temp_lnwage != . // RMK: average predicted on observed only 
sum temp_lnwage temp_lnw_`gender'_group1 if e(sample) // RMK: average predicted on all 
			                    
gen double temp_u_`gender'_group1 = temp_lnwage - temp_lnw_`gender'_group1 if e(sample)
sum temp_u_`gender'_group1

//////////////////////////////////////predicted probability of being employed////////////////////////////////////////////////////////////////////////////////////////////// 
* Predict the linear prediction (xbsel) from the selection equation
predict xbsel_`gender'_group1, xbsel
*Convert the linear prediction into a probability of being employed using the normal CDF
gen temp_pr_`gender'_group1 = normal(xbsel_`gender'_group1)
sum temp_pr_`gender'_group1 if e(sample)
///////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////

putexcel A47=("RMSE of wage eqn")  
putexcel B47=(r(sd))  //sd of the residuals of wage eqn

global heckmanwage "`covariates'"
global heckmanselection "`selection'"

macro list heckmanwage
//display labels for covariates of wage eqn & label for the dependent variable temp_lnwage (log(hourly wage))
global n_wagevars: word count $heckmanwage   //count the number of vars in list $heckmanwage

local row = 4
foreach x of varlist $heckmanwage{
describe `x'
local varlabel : var label `x'
putexcel B`row' = ("`varlabel'")
describe temp_lnwage
local ylabel: var label temp_lnwage
putexcel A`row' = ("`ylabel'")
local row = `row'+1
}
//for _cons
describe temp_lnwage
local ylabel: var label temp_lnwage
local n_wagevars=4+$n_wagevars
putexcel A`n_wagevars'= ("`ylabel'")


//display labels for covariates of selection eqn
macro list heckmanselection
local row = 4+$n_wagevars+1  //"+1" because need to leave a cell for _cons for the wage eqn
foreach x of varlist $heckmanselection {
describe `x'
local varlabel : var label `x'
putexcel B`row' = ("`varlabel'")

local row = `row'+1
}


//put in variance-covariance matrix of heckman
matrix results=e(V)
if (`gender' == 0){
putexcel set "$results_wi/wage_eV", sheet("female wage e(V)_group1") replace
}
else{
putexcel set "$results_wi/wage_eV", sheet("male wage e(V)_group1") modify
}
putexcel A3 = matrix(results, names) //names nformat(number_d2)  //write e(V) in Excel from cell A3 (Stata 13)

//display labels for e(V) matrix 
//Labels on the Excel rows (for e(V))
//-labels of covariates for wage eqn
local row = 5
foreach x of varlist $heckmanwage {
describe `x'
local varlabel : var label `x'
putexcel B`row' = ("`varlabel'")
local ylabel: var label temp_lnwage
putexcel A`row' = ("`ylabel'")
local row = `row'+1
}
//-(put the label of "temp_lnwage" for _cons in wage eqn)
local ylabel: var label temp_lnwage
local row=5+$n_wagevars
putexcel A`row'= ("`ylabel'")

//-labels of covariates for selection eqn
local row = 5+$n_wagevars+1  //"+1" because need to leave a cell for _cons for the wage eqn
foreach x of varlist $heckmanselection {
describe `x'
local varlabel : var label `x'
putexcel B`row' = ("`varlabel'")
local row = `row'+1
}

//Labels on the Excel columns (for e(V))
//-labels of covariates for wage eqn

local col=3
foreach x of varlist $heckmanwage {
describe `x'
local varlabel : var label `x'
fi_excelcol `col'   //Convert a column index into a name of an Excel column (e.g. 3->C) // FI adaptation (2026-09-29, tiinasav): fi_excelcol.ado (ADO/) instead of SSC excelcol
local colname `r(column)'    //`colname'is now the name of Excel column
putexcel B`row' = ("`varlabel'")
local ylabel: var label temp_lnwage
putexcel `colname'3 = ("`ylabel'")
putexcel `colname'4 = ("`varlabel'")
local col = `col'+1
}
//-(put the label of "temp_lnwage" for _cons in wage eqn)
local ylabel: var label temp_lnwage
local col=3+$n_wagevars
fi_excelcol `col'   //Convert a column index into a name of an Excel column (e.g. 3->C) // FI adaptation (2026-09-29, tiinasav): fi_excelcol.ado (ADO/) instead of SSC excelcol
local colname `r(column)'    //`colname'is now the name of Excel column
putexcel `colname'3= ("`ylabel'")
//-labels of covariates for selection eqn

local col=3+$n_wagevars+1  //"+1" because need to leave a cell for _cons for the wage eqn
foreach x of varlist $heckmanselection {
describe `x'
local varlabel : var label `x'
fi_excelcol `col'   //Convert a column index into a name of an Excel column (e.g. 3->C) // FI adaptation (2026-09-29, tiinasav): fi_excelcol.ado (ADO/) instead of SSC excelcol
local colname `r(column)'    //`colname'is now the name of Excel column
putexcel `colname'4 = ("`varlabel'")
local col = `col'+1
}
//for e(v) matrix row, put "_cons" as the last covariate for selection eqn (strangely, without this, the last covariate label will be the last covariate of the wage eqn, in this case "Northern Ireland". this does not happen in column labels)
//Also strangely, the following commands do not work if I put them before displaying labels for e(V) columns
if (`gender' == 0){
putexcel set "$results_wi/wage_eV", sheet("female wage e(V)_group1") modify 
}
else{
putexcel set "$results_wi/wage_eV", sheet("male wage e(V)_group1") modify
}
global n_selectionvars: word count $heckmanselection   //count the number of vars in list $heckmanselection
local n_selectionvars=5+$n_wagevars+1+$n_selectionvars
putexcel B`n_selectionvars'= ("_cons")
fi_estimates_save "$results_wi/heckman_`gender'_group1",replace  //to save .ster files // FI adaptation (2026-09-28, tiinasav): FUSE-safe fi_estimates_save


eststo heckman_`gender'_group1
//esttab heckman_`gender' using s_heckman_`gender'.csv, replace  label cells(b(fmt(20)) t(par fmt(2))) plain   //for simulation (plain, including all digits)
fi_esttab heckman_`gender'_group1 using "$results_wi/heckman_`gender'_group1.csv", replace label cells(b(star fmt(a3)) t(par fmt(2)))  //for writing (including at least three non-zero digits) // FI adaptation (2026-09-28, tiinasav): FUSE-safe fi_esttab

*anti-log transformation
//	gen double temp_u_`gender' = temp_lnwage - temp_lnw_`gender' if e(sample)  //this line was moved forward when entering Excel of RMSE
sum temp_u_`gender'_group1

gen temp_wage_`gender'_group1 = exp(temp_lnw_`gender'_group1 + rnormal(0,r(sd)))  // to avoid retransformation bias

//R^2
predict temp_lnw2_`gender'_group1 if e(sample), ycon
corr temp_lnwage temp_lnw2_`gender'_group1 if e(sample)
putexcel A48=("R^2")  
putexcel B48=(r(rho)^2)  //R^2 of wage eqn
gen temp_R2_lnwage_`gender'_group1=r(rho)^2  //store this variable for writing to tex later

estadd scalar R2=temp_R2_lnwage_`gender'_group1

} //end of a loop for gender 


//esttab heckman_0 heckman_1 using heckman_01.csv, replace label cells(b(star fmt(a3)) t(par fmt(2)))  //for writing (including at least three non-zero digits)
fi_esttab  heckman_1_group1 heckman_0_group1 using "$results_wi/heckman_10_group1.tex", replace label cells(b(star fmt(3))) stats(R2 N) nonumbers mtitles("Men" "Women") /// FI adaptation (2026-09-28, tiinasav): FUSE-safe fi_esttab
collabels(none) ///
title(Determinants of hourly wages, men and women aged ${age_seek_employment}-${age_force_retire} (group 1: low wages). Source: Our elaboration on EUROMOD input data for Finland /// FI adaptation (2026-09-28, tiinasav): title text
\label{tab:wage-MF}) ///
addnote("*** Results significant at 0.1\%, ** 1\%, * 5\%.") //for writing tex including female and male(including at least three non-zero digits)

fi_esttab  heckman_1_group1 heckman_0_group1 using "$results_wi/heckman_10_group1.csv", replace label cells(b(star fmt(3))) stats(R2 N) nonumbers mtitles("Men" "Women") /// FI adaptation (2026-09-28, tiinasav): FUSE-safe fi_esttab
title(Determinants of hourly wages, men and women aged ${age_seek_employment}-${age_force_retire} (group 1: low wages). Source: Our elaboration on EUROMOD input data for Finland /// FI adaptation (2026-09-28, tiinasav): title text
\label{tab:wage-MF}) ///
collabels(none) ///
addnote("*** Results significant at 0.1\%, ** 1\%, * 5\%.") //for writing csv including female and male(including at least three non-zero digits)


//dummy of being included in the Heckman sample
gen     temp_heckman_group1=temp_heckman_0_group1 if dgn==0 & group1<.   
replace temp_heckman_group1=temp_heckman_1_group1 if dgn==1 & group1<.   




***********************************************************************************************************
*** 2) Heckman estimated on the sub-sample of individuals with high wages  
***    Wage equation controls for lagged wage
***********************************************************************************************************
foreach gender in 0 1{ //loop for women and men 
*local gender=0 //for debugging
capture drop temp_lnw_`gender'_group2 
capture drop temp_heckman_`gender'_group2
capture drop temp_u_`gender'_group2
capture drop temp_wage_`gender'_group2


************************************************************************************************************************************************************
    // FI adaptation (2026-09-28, tiinasav): 00A's regions with the last omitted (fi_ls_regions_heck, see Regions), as PL omits its last (temp_region7) - PL: temp_region1-temp_region6
    // FI adaptation (2026-09-29, tiinasav): health dummies without temp_dhe_2 (Fair): Poor and Fair together are the reference (see the health status dummies above) - PL: temp_dhe_2-temp_dhe_5
    local covariates "dag temp_age2  temp_loc2_2 temp_loc2_3 temp_loc2_4  liwwh temp_dhe_3 temp_dhe_4 temp_dhe_5 ${fi_ls_regions_heck}" //temp_d_deh_M temp_d_deh_H temp_int_dehM_dag temp_int_dehH_dag
	local selection "temp_single temp_pre_partnered temp_n_ch temp_d_ch2 dag temp_age2  temp_loc2_2 temp_loc2_3 temp_loc2_4 liwwh temp_dhe_3 temp_dhe_4 temp_dhe_5 ${fi_ls_regions_heck}" //temp_d_deh_M temp_d_deh_H temp_int_dehM_dag temp_int_dehH_dag

	local filter "dgn==`gender' & temp_not_flexible==0 & group2<." 
	heckman temp_lnwage `covariates' if `filter', select(`selection')  twostep
	// FI adaptation (2026-09-29, tiinasav): sample, category-cell and coefficient checks for the 11B report (fi_heckman_diag.ado; leaves e(), r() and the data as they were)
	fi_heckman_diag if `filter', block(g2_`=cond(`gender'==0,"F","M")') label("`=cond(`gender'==0,"Women","Men")', normal wages (group2) - wage prediction (3rd gender loop)") `fi_hd_opts'
************************************************************************************************************************************************************

****************
*output tables *
****************
version 13																

matrix results = r(table)
matrix results = results[1..6,1...]'   //extract the first six rows of results, and then transpose results
if (`gender' == 0){
putexcel set "$results_wi/wage", sheet("female wage_group2") modify
}
else{
putexcel set "$results_wi/wage", sheet("male wage_group2") modify
}
*putexcel set hu_gender`gender'_wages, replace
putexcel A3 = matrix(results, names) //names nformat(number_d2)  //write estimates in Excel from cell A3 (Stata 13)
//putexcel A3 = matrix(results), names nformat(number_d2)  //write in Excel from cell A3 (Stata 15)
putexcel A45=("sigma")
putexcel B45=(e(sigma))

putexcel A46=("rho")
putexcel B46=(e(rho))

//////////////////////////////////////predicted log wage//////////////////////////////////////////////////////////////////////////////////////////////////////////////////
predict temp_lnw_`gender'_group2, ycon     //predict logwage (ycon option: expected value of the dependent variable conditional on the dependent variable being observed)
gen temp_heckman_`gender'_group2=( e(sample)==1)
			                    
sum temp_lnwage temp_lnw_`gender'_group2 if e(sample) & temp_lnwage != . // RMK: average predicted on observed only 
sum temp_lnwage temp_lnw_`gender'_group2 if e(sample) // RMK: average predicted on all 
			                    
gen double temp_u_`gender'_group2 = temp_lnwage - temp_lnw_`gender'_group2 if e(sample)
sum temp_u_`gender'_group2

//////////////////////////////////////predicted probability of being employed////////////////////////////////////////////////////////////////////////////////////////////// 
* Predict the linear prediction (xbsel) from the selection equation
predict xbsel_`gender'_group2, xbsel
*Convert the linear prediction into a probability of being employed using the normal CDF
gen temp_pr_`gender'_group2 = normal(xbsel_`gender'_group2)
sum temp_pr_`gender'_group2 if e(sample)
///////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////

putexcel A47=("RMSE of wage eqn")  
putexcel B47=(r(sd))  //sd of the residuals of wage eqn

global heckmanwage "`covariates'"
global heckmanselection "`selection'"

macro list heckmanwage
//display labels for covariates of wage eqn & label for the dependent variable temp_lnwage (log(hourly wage))
global n_wagevars: word count $heckmanwage   //count the number of vars in list $heckmanwage

local row = 4
foreach x of varlist $heckmanwage{
describe `x'
local varlabel : var label `x'
putexcel B`row' = ("`varlabel'")
describe temp_lnwage
local ylabel: var label temp_lnwage
putexcel A`row' = ("`ylabel'")
local row = `row'+1
}
//for _cons
describe temp_lnwage
local ylabel: var label temp_lnwage
local n_wagevars=4+$n_wagevars
putexcel A`n_wagevars'= ("`ylabel'")


//display labels for covariates of selection eqn
macro list heckmanselection
local row = 4+$n_wagevars+1  //"+1" because need to leave a cell for _cons for the wage eqn
foreach x of varlist $heckmanselection {
describe `x'
local varlabel : var label `x'
putexcel B`row' = ("`varlabel'")

local row = `row'+1
}


//put in variance-covariance matrix of heckman
matrix results=e(V)
if (`gender' == 0){
putexcel set "$results_wi/wage_eV", sheet("female wage e(V)_group2") modify
}
else{
putexcel set "$results_wi/wage_eV", sheet("male wage e(V)_group2") modify
}
putexcel A3 = matrix(results, names) //names nformat(number_d2)  //write e(V) in Excel from cell A3 (Stata 13)

//display labels for e(V) matrix 
//Labels on the Excel rows (for e(V))
//-labels of covariates for wage eqn
local row = 5
foreach x of varlist $heckmanwage {
describe `x'
local varlabel : var label `x'
putexcel B`row' = ("`varlabel'")
local ylabel: var label temp_lnwage
putexcel A`row' = ("`ylabel'")
local row = `row'+1
}
//-(put the label of "temp_lnwage" for _cons in wage eqn)
local ylabel: var label temp_lnwage
local row=5+$n_wagevars
putexcel A`row'= ("`ylabel'")

//-labels of covariates for selection eqn
local row = 5+$n_wagevars+1  //"+1" because need to leave a cell for _cons for the wage eqn
foreach x of varlist $heckmanselection {
describe `x'
local varlabel : var label `x'
putexcel B`row' = ("`varlabel'")
local row = `row'+1
}

//Labels on the Excel columns (for e(V))
//-labels of covariates for wage eqn

local col=3
foreach x of varlist $heckmanwage {
describe `x'
local varlabel : var label `x'
fi_excelcol `col'   //Convert a column index into a name of an Excel column (e.g. 3->C) // FI adaptation (2026-09-29, tiinasav): fi_excelcol.ado (ADO/) instead of SSC excelcol
local colname `r(column)'    //`colname'is now the name of Excel column
putexcel B`row' = ("`varlabel'")
local ylabel: var label temp_lnwage
putexcel `colname'3 = ("`ylabel'")
putexcel `colname'4 = ("`varlabel'")
local col = `col'+1
}
//-(put the label of "temp_lnwage" for _cons in wage eqn)
local ylabel: var label temp_lnwage
local col=3+$n_wagevars
fi_excelcol `col'   //Convert a column index into a name of an Excel column (e.g. 3->C) // FI adaptation (2026-09-29, tiinasav): fi_excelcol.ado (ADO/) instead of SSC excelcol
local colname `r(column)'    //`colname'is now the name of Excel column
putexcel `colname'3= ("`ylabel'")
//-labels of covariates for selection eqn

local col=3+$n_wagevars+1  //"+1" because need to leave a cell for _cons for the wage eqn
foreach x of varlist $heckmanselection {
describe `x'
local varlabel : var label `x'
fi_excelcol `col'   //Convert a column index into a name of an Excel column (e.g. 3->C) // FI adaptation (2026-09-29, tiinasav): fi_excelcol.ado (ADO/) instead of SSC excelcol
local colname `r(column)'    //`colname'is now the name of Excel column
putexcel `colname'4 = ("`varlabel'")
local col = `col'+1
}
//for e(v) matrix row, put "_cons" as the last covariate for selection eqn (strangely, without this, the last covariate label will be the last covariate of the wage eqn, in this case "Northern Ireland". this does not happen in column labels)
//Also strangely, the following commands do not work if I put them before displaying labels for e(V) columns
if (`gender' == 0){
putexcel set "$results_wi/wage_eV", sheet("female wage e(V)_group2") modify
}
else{
putexcel set "$results_wi/wage_eV", sheet("male wage e(V)_group2") modify
}
global n_selectionvars: word count $heckmanselection   //count the number of vars in list $heckmanselection
local n_selectionvars=5+$n_wagevars+1+$n_selectionvars
putexcel B`n_selectionvars'= ("_cons")
fi_estimates_save "$results_wi/heckman_`gender'_group2",replace  //to save .ster files // FI adaptation (2026-09-28, tiinasav): FUSE-safe fi_estimates_save


eststo heckman_`gender'_group2
//esttab heckman_`gender' using s_heckman_`gender'.csv, replace  label cells(b(fmt(20)) t(par fmt(2))) plain   //for simulation (plain, including all digits)
fi_esttab heckman_`gender'_group2 using "$results_wi/heckman_`gender'_group2.csv", replace label cells(b(star fmt(a3)) t(par fmt(2)))  //for writing (including at least three non-zero digits) // FI adaptation (2026-09-28, tiinasav): FUSE-safe fi_esttab

*anti-log transformation
//	gen double temp_u_`gender' = temp_lnwage - temp_lnw_`gender' if e(sample)  //this line was moved forward when entering Excel of RMSE
sum temp_u_`gender'_group2

gen temp_wage_`gender'_group2 = exp(temp_lnw_`gender'_group2 + rnormal(0,r(sd)))  // to avoid retransformation bias

//R^2
predict temp_lnw2_`gender'_group2 if e(sample), ycon
corr temp_lnwage temp_lnw2_`gender'_group2 if e(sample)
putexcel A48=("R^2")  
putexcel B48=(r(rho)^2)  //R^2 of wage eqn
gen temp_R2_lnwage_`gender'_group2=r(rho)^2  //store this variable for writing to tex later

estadd scalar R2=temp_R2_lnwage_`gender'_group2

} //end of a loop for gender 

//esttab heckman_0 heckman_1 using heckman_01.csv, replace label cells(b(star fmt(a3)) t(par fmt(2)))  //for writing (including at least three non-zero digits)
fi_esttab  heckman_1_group2 heckman_0_group2 using "$results_wi/heckman_10_group2.tex", replace label cells(b(star fmt(3))) stats(R2 N) nonumbers mtitles("Men" "Women") /// FI adaptation (2026-09-28, tiinasav): FUSE-safe fi_esttab
collabels(none) ///
title(Determinants of hourly wages, men and women aged ${age_seek_employment}-${age_force_retire} (group 2: normal wages). Source: Our elaboration on EUROMOD input data for Finland /// FI adaptation (2026-09-28, tiinasav): title text
\label{tab:wage-MF}) ///
addnote("*** Results significant at 0.1\%, ** 1\%, * 5\%.") //for writing tex including female and male(including at least three non-zero digits)

fi_esttab  heckman_1_group2 heckman_0_group2 using "$results_wi/heckman_10_group2.csv", replace label cells(b(star fmt(3))) stats(R2 N) nonumbers mtitles("Men" "Women") /// FI adaptation (2026-09-28, tiinasav): FUSE-safe fi_esttab
title(Determinants of hourly wages,  men and women aged ${age_seek_employment}-${age_force_retire} (group2: normal wages). Source: Our elaboration on EUROMOD input data for Finland /// FI adaptation (2026-09-28, tiinasav): title text
\label{tab:wage-MF}) ///
collabels(none) ///
addnote("*** Results significant at 0.1\%, ** 1\%, * 5\%.") //for writing csv including female and male(including at least three non-zero digits)

//dummy of being included in the Heckman sample 
gen    temp_heckman_group2 =temp_heckman_0_group2 if dgn==0 & group2<. 
replace temp_heckman_group2=temp_heckman_1_group2 if dgn==1 & group2<.  

// FI adaptation (2026-10-05, tiinasav): PL's sensitivity checks on hourly wages 800-1000 removed: PL's
// display-only summaries, with no meaning for hourly wages in EUR.
*PL original: sum temp_wage_0_group1 temp_wage_0_group2 if dgn==0 & temp_obs_wage>=800 & temp_obs_wage<900 (and 900-1000, and the same for dgn==1)


*===============================================================================
*           Output coefficients and VC Matrix to Excel  
*===============================================================================
// FI adaptation (2026-09-28, tiinasav): REGRESSOR labels for the four
// blocks below, one per covariate, in the covariate lists' own order - PL's
// names, with 00A's region names (fi_ls_region_names_out: FI1B FI1C FI1D)
// in place of PL4 PL5 PL6 PL10.
// fi_heckman_cols.ado turns them into each block's var_list (minus any
// regressor Stata omitted, plus Constant / InverseMillsRatio) and computes
// the Excel columns PL hardcodes (C-R, S-AK, AL).
// FI adaptation (2026-09-29, tiinasav): no Dhe_Fair - temp_dhe_2 left out of the equations below (Poor and Fair are the health reference)
local fi_wlabels "Dag Dag_sq Deh_c3_Medium Deh_c3_High Deh_c3_Medium_Dag Deh_c3_High_Dag Liwwh Dhe_Good Dhe_VeryGood Dhe_Excellent ${fi_ls_region_names_out}"
local fi_slabels "Dcpst_Partnered Children D_Children2 `fi_wlabels'"

**********************************************************
* Sample: Working age (16-75) women with low wages  
* DV: Log gross hourly wage 
**********************************************************
* Prep storage 
capture drop pred lwage_hour_hat wage_hour_hat esample pred_hourly_wage
gen lwage_hour_hat = .
gen wage_hour_hat = .
gen esample = .
gen pred_hourly_wage = .


************************************************************************************************************************************************************
// FI adaptation (2026-09-28, tiinasav): 00A's regions without the reference FI19 (fi_ls_regions_out, see Regions) - PL: temp_drgn1_2-temp_drgn1_5
// FI adaptation (2026-09-29, tiinasav): health dummies without temp_dhe_2 (Fair): Poor and Fair together are the reference (see the health status dummies above) - PL: temp_dhe_2-temp_dhe_5
local covariates "dag temp_age2 temp_d_deh_M temp_d_deh_H temp_int_dehM_dag temp_int_dehH_dag liwwh temp_dhe_3 temp_dhe_4 temp_dhe_5 ${fi_ls_regions_out}" //temp_d_deh_M temp_d_deh_H temp_int_dehM_dag temp_int_dehH_dag
local selection "temp_partnered temp_n_ch temp_d_ch2 dag temp_age2 temp_d_deh_M temp_d_deh_H temp_int_dehM_dag temp_int_dehH_dag liwwh temp_dhe_3 temp_dhe_4 temp_dhe_5 ${fi_ls_regions_out}" //temp_d_deh_M temp_d_deh_H temp_int_dehM_dag temp_int_dehH_dag

local filter "dgn==0 & temp_not_flexible==0 & group1<." 
heckman temp_lnwage `covariates' if `filter', select(`selection')  twostep
// FI adaptation (2026-09-29, tiinasav): sample, category-cell and coefficient checks for the 11B report (fi_heckman_diag.ado; leaves e(), r() and the data as they were)
fi_heckman_diag if `filter', block(W1) label("Women, low wages (group1) - W1, exported to reg_wages / reg_employment_selection") `fi_hd_opts'
// FI adaptation (2026-09-28, tiinasav): Excel columns and labels from e(b) (fi_heckman_cols.ado)
fi_heckman_cols, wagelabels(`fi_wlabels') sellabels(`fi_slabels')
local fi_wc1 "`r(wfirst)'"
local fi_wc2 "`r(wsecond)'"
local fi_wcl "`r(wlast)'"
local fi_sc1 "`r(sfirst)'"
local fi_scl "`r(slast)'"
local fi_lc "`r(lcol)'"
local fi_wvarlist "`r(wvarlist)'"
local fi_svarlist "`r(svarlist)'"

/***************************************************************************/
* Eigenvalue stability check 

* Extract variance-covariance matrix
matrix V = e(V)

* Preserve data state
preserve

* Export V to dataset
clear
svmat double V

* Drop zero rows and columns
forvalues r = 1/2 {
    egen rowsum = rowtotal(*)
    drop if rowsum == 0
    drop rowsum
    xpose, clear
}

* Recreate trimmed VCV matrix
mkmat *, matrix(V_trimmed)

restore

* Eigen decomposition
matrix symeigen X lambda = V_trimmed

* Largest eigenvalue
scalar max_eig = lambda[1,1]

* Smallest-to-largest eigenvalue ratio
scalar min_ratio = lambda[1, colsof(lambda)] / max_eig

* Check 1: near singularity
// FI adaptation (2026-10-05, tiinasav): tolerance from 00A (vcv_eig_tol) - PL: 1.0e-12. Plain $ form: a ${...} on an opening-brace line confuses the parser (CLAUDE.md).
if max_eig < $vcv_eig_tol {
    display as error "CRITICAL ERROR: Heckman VCV near singular"
    display as error "Max eigenvalue = " max_eig
    exit 999
}

* Check 2: ill-conditioning
// FI adaptation (2026-10-05, tiinasav): tolerance from 00A (vcv_eig_tol) - PL: 1.0e-12. Plain $ form: a ${...} on an opening-brace line confuses the parser (CLAUDE.md).
if min_ratio < $vcv_eig_tol {
    display as error "ERROR: Heckman VCV ill-conditioned"
    display as error "Min/Max eigenvalue ratio = " min_ratio
    exit 506
}

display "VCV stability check passed"
display "Max eigenvalue: " max_eig
display "Min/Max ratio: " min_ratio

/***************************************************************************/
  
* Obtain predicted values (log wage) with selection correction

predict pred if `filter', ycond  // ycond -> include IMR in prediction to account for selection into employment
replace lwage_hour_hat = pred if `filter'

gen in_sample_w1 = e(sample)	

* Correct bias when transforming from log to levels 
cap drop epsilon
gen epsilon = rnormal()*e(sigma) 

replace pred_hourly_wage = exp(lwage_hour_hat + epsilon) if `filter' 


twoway (hist temp_obs_wage if `filter', width(0.5) ///
	lcolor(gs12) fcolor(gs12)) ///
	(hist pred_hourly_wage if `filter' & (!missing(pred_hourly_wage)), width(0.5) ///
		fcolor(none) lcolor(red)), ///
	title("Gross Hourly Wage (Level)") ///
	subtitle("Women, low wages") ///
	xtitle("EUR") /// FI adaptation (2026-09-28, tiinasav): EUR (PL: PLN)
	legend(lab(1 "EU-SILC") lab(2 "Prediction")) ///
	note("Notes: Sample condition `filter'", size(vsmall))	

fi_graph_export "${results_wi}/W1_hist.png", replace // FI adaptation (2026-09-28, tiinasav): FUSE-safe fi_graph_export

graph drop _all 

sum temp_obs_wage if `filter' [aw=dwt]
sum pred_hourly_wage if `filter' & (!missing(pred_hourly_wage)) [aw=dwt]
  
 
* Save sample validation 
fi_save "${local_data}/W1_sample", replace // FI adaptation (2026-09-28, tiinasav): FUSE-safe fi_save
	
cap drop pred epsilon	
 
* Formatted results
* Clean up matrix of estimates 
* Note: Zeros values are eliminated 
matrix b = e(b)	
matrix V = e(V)

* Store variance-covariance matrix 
preserve

putexcel set "${results_wi}/var_cov", sheet("var_cov") replace
putexcel A1 = matrix(V)

import excel "${results_wi}/var_cov", sheet("var_cov") clear

describe
local no_vars = `r(k)'	
	
forvalues i = 1/2 {
	egen row_sum = rowtotal(*)
	drop if row_sum == 0 
	drop row_sum
	xpose, clear	
}	
	
mkmat v*, matrix(var)	

* Second stage
putexcel set "${results_wi}/reg_wages_raw", sheet("W1_raw") replace
putexcel C2 = matrix(var)
		
restore	

* Store estimated coefficients 
* Initialize a counter for non-zero coefficients
local non_zero_count = 0
//local names : colnames b

* Loop through each element in `b` to count non-zero coefficients
forvalues i = 1/`no_vars' {
    if (b[1, `i'] != 0) {
        local non_zero_count = `non_zero_count' + 1
    }
}

* Create a new row vector to hold only non-zero coefficients
matrix nonzero_b = J(1, `non_zero_count', .)

* Populate nonzero_b with non-zero coefficients from b
local index = 1
forvalues i = 1/`no_vars' {
    if (b[1, `i'] != 0) {
        matrix nonzero_b[1, `index'] = b[1, `i']
        local index = `index' + 1
    }
}

putexcel set "${results_wi}/reg_wages_raw", sheet("W1_raw") modify 
putexcel B2 = matrix(nonzero_b') //, names nformat(number_d2) 

preserve

import excel "${results_wi}/reg_wages_raw", sheet("W1_raw") /*firstrow*/  ///
	clear
ds 

//define which cells are to be dropped 
drop if `fi_wc1' == 0 & `fi_wc2'==0 // FI adaptation (2026-09-28, tiinasav): columns from fi_heckman_cols - PL: drop if C == 0 & D==0
//drop A 
drop `fi_sc1'-`fi_scl' // FI adaptation (2026-09-28, tiinasav): columns from fi_heckman_cols - PL: drop S-AK


mkmat *, matrix(Women2)
matrix list Women2

putexcel set "${results_wi}/reg_wages", sheet("W1") modify   
putexcel B2 = matrix(Women2)

restore 


* Labelling 
putexcel set "${results_wi}/reg_wages", sheet("W1") modify 

// FI adaptation (2026-09-28, tiinasav): built by fi_heckman_cols (above).
// PL's list: Dag Dag_sq Deh_c3_Medium Deh_c3_High Deh_c3_Medium_Dag
// Deh_c3_High_Dag Liwwh Dhe_Fair Dhe_Good Dhe_VeryGood Dhe_Excellent
// PL4 PL5 PL6 PL10 Constant InverseMillsRatio
local var_list `fi_wvarlist'

	
putexcel A1 = ("REGRESSOR")
putexcel B1 = ("COEFFICIENT")

local i = 1 	
foreach var in `var_list' {
	local ++i
	
	putexcel A`i' = ("`var'")
	
} 	

local i = 2 	
foreach var in `var_list' {
    local ++i

    if `i' <= 26 {
        local letter = char(64 + `i')  // Convert 1=A, 2=B, ..., 26=Z
        putexcel `letter'1 = ("`var'")
    }
    else {
        local first = char(64 + int((`i' - 1) / 26))  // First letter: A-Z
        local second = char(65 + mod((`i' - 1), 26)) // Second letter: A-Z
        putexcel `first'`second'1 = ("`var'")  // Correctly places AA-ZZ
    }
}


* First stage
preserve

import excel "${results_wi}/reg_wages_raw", sheet("W1_raw") /*firstrow*/ ///
	clear
ds 

drop if `fi_sc1'== 0 // FI adaptation (2026-09-28, tiinasav): columns from fi_heckman_cols - PL: drop if S== 0
//drop A 
drop `fi_wc1'-`fi_wcl' // FI adaptation (2026-09-28, tiinasav): columns from fi_heckman_cols - PL: drop C-R
drop `fi_lc' // FI adaptation (2026-09-28, tiinasav): columns from fi_heckman_cols - PL: drop AL


mkmat *, matrix(Women2)
matrix list Women2

putexcel set "${results_wi}/reg_employment_selection", sheet("W1-sel") modify   
putexcel B2 = matrix(Women2)

restore 

* Labelling 
putexcel set "${results_wi}/reg_employment_selection", sheet("W1-sel") modify 
	
// FI adaptation (2026-09-28, tiinasav): built by fi_heckman_cols (above).
// PL's list: Dcpst_Partnered Children D_Children2 Dag Dag_sq
// Deh_c3_Medium Deh_c3_High Deh_c3_Medium_Dag Deh_c3_High_Dag Liwwh
// Dhe_Fair Dhe_Good Dhe_VeryGood Dhe_Excellent PL4 PL5 PL6 PL10 Constant
local var_list `fi_svarlist'

putexcel A1 = ("REGRESSOR")
putexcel B1 = ("COEFFICIENT")

local i = 1 	
foreach var in `var_list' {
	local ++i
	
	putexcel A`i' = ("`var'")
	
} 	

local i = 2 	
foreach var in `var_list' {
    local ++i

    if `i' <= 26 {
        local letter = char(64 + `i')  // Convert 1=A, 2=B, ..., 26=Z
        putexcel `letter'1 = ("`var'")
    }
    else {
        local first = char(64 + int((`i' - 1) / 26))  // First letter: A-Z
        local second = char(65 + mod((`i' - 1), 26)) // Second letter: A-Z
        putexcel `first'`second'1 = ("`var'")  // Correctly places AA-ZZ
    }
}

cap drop lambda


* Calculate RMSE 
cap drop residuals squared_residuals  
gen residuals = temp_lnwage - lwage_hour_hat
gen squared_residuals = residuals^2

preserve 
keep if `filter'
sum squared_residuals 
di "RMSE for women with low wages:  " sqrt(r(mean))
putexcel set "${results_wi}/reg_RMSE_wages.xlsx", sheet("FI") modify // FI adaptation (2026-09-28, tiinasav): sheet FI (PL: "PL")
putexcel A1=("REGRESSOR") B1=("COEFFICIENT") ///
A2=("W1") B2=(sqrt(r(mean))) 
restore 


**********************************************************
* Sample: Working age (16-75) men with low wages  
* DV: Log gross hourly wage 
**********************************************************
* Prep storage 
capture drop pred lwage_hour_hat wage_hour_hat esample pred_hourly_wage
gen lwage_hour_hat = .
gen wage_hour_hat = .
gen esample = .
gen pred_hourly_wage = .


************************************************************************************************************************************************************
// FI adaptation (2026-09-28, tiinasav): 00A's regions without the reference FI19 (fi_ls_regions_out, see Regions) - PL: temp_drgn1_2-temp_drgn1_5
// FI adaptation (2026-09-29, tiinasav): health dummies without temp_dhe_2 (Fair): Poor and Fair together are the reference (see the health status dummies above) - PL: temp_dhe_2-temp_dhe_5
local covariates "dag temp_age2 temp_d_deh_M temp_d_deh_H temp_int_dehM_dag temp_int_dehH_dag liwwh temp_dhe_3 temp_dhe_4 temp_dhe_5 ${fi_ls_regions_out}" //temp_d_deh_M temp_d_deh_H temp_int_dehM_dag temp_int_dehH_dag
local selection "temp_partnered temp_n_ch temp_d_ch2 dag temp_age2 temp_d_deh_M temp_d_deh_H temp_int_dehM_dag temp_int_dehH_dag liwwh temp_dhe_3 temp_dhe_4 temp_dhe_5 ${fi_ls_regions_out}" //temp_d_deh_M temp_d_deh_H temp_int_dehM_dag temp_int_dehH_dag

local filter "dgn==1 & temp_not_flexible==0 & group1<." 
heckman temp_lnwage `covariates' if `filter', select(`selection')  twostep
// FI adaptation (2026-09-29, tiinasav): sample, category-cell and coefficient checks for the 11B report (fi_heckman_diag.ado; leaves e(), r() and the data as they were)
fi_heckman_diag if `filter', block(M1) label("Men, low wages (group1) - M1, exported to reg_wages / reg_employment_selection") `fi_hd_opts'
// FI adaptation (2026-09-28, tiinasav): Excel columns and labels from e(b) (fi_heckman_cols.ado)
fi_heckman_cols, wagelabels(`fi_wlabels') sellabels(`fi_slabels')
local fi_wc1 "`r(wfirst)'"
local fi_wc2 "`r(wsecond)'"
local fi_wcl "`r(wlast)'"
local fi_sc1 "`r(sfirst)'"
local fi_scl "`r(slast)'"
local fi_lc "`r(lcol)'"
local fi_wvarlist "`r(wvarlist)'"
local fi_svarlist "`r(svarlist)'"

/***************************************************************************/
* Eigenvalue stability check 

* Extract variance-covariance matrix
matrix V = e(V)

* Preserve data state
preserve

* Export V to dataset
clear
svmat double V

* Drop zero rows and columns
forvalues r = 1/2 {
    egen rowsum = rowtotal(*)
    drop if rowsum == 0
    drop rowsum
    xpose, clear
}

* Recreate trimmed VCV matrix
mkmat *, matrix(V_trimmed)

restore

* Eigen decomposition
matrix symeigen X lambda = V_trimmed

* Largest eigenvalue
scalar max_eig = lambda[1,1]

* Smallest-to-largest eigenvalue ratio
scalar min_ratio = lambda[1, colsof(lambda)] / max_eig

* Check 1: near singularity
// FI adaptation (2026-10-05, tiinasav): tolerance from 00A (vcv_eig_tol) - PL: 1.0e-12. Plain $ form: a ${...} on an opening-brace line confuses the parser (CLAUDE.md).
if max_eig < $vcv_eig_tol {
    display as error "CRITICAL ERROR: Heckman VCV near singular"
    display as error "Max eigenvalue = " max_eig
    exit 999
}

* Check 2: ill-conditioning
// FI adaptation (2026-10-05, tiinasav): tolerance from 00A (vcv_eig_tol) - PL: 1.0e-12. Plain $ form: a ${...} on an opening-brace line confuses the parser (CLAUDE.md).
if min_ratio < $vcv_eig_tol {
    display as error "ERROR: Heckman VCV ill-conditioned"
    display as error "Min/Max eigenvalue ratio = " min_ratio
    exit 506
}

display "VCV stability check passed"
display "Max eigenvalue: " max_eig
display "Min/Max ratio: " min_ratio

/***************************************************************************/
  
* Obtain predicted values (log wage) with selection correction

predict pred if `filter', ycond  // ycond -> include IMR in prediction to account for selection into employment
replace lwage_hour_hat = pred if `filter'

gen in_sample_m1 = e(sample)	

* Correct bias when transforming from log to levels 
cap drop epsilon
gen epsilon = rnormal()*e(sigma) 

replace pred_hourly_wage = exp(lwage_hour_hat + epsilon) if `filter' 


twoway (hist temp_obs_wage if `filter', width(0.5) ///
	lcolor(gs12) fcolor(gs12)) ///
	(hist pred_hourly_wage if `filter' & (!missing(pred_hourly_wage)), width(0.5) ///
		fcolor(none) lcolor(red)), ///
	title("Gross Hourly Wage (Level)") ///
	subtitle("Men, low wages") ///
	xtitle("EUR") /// FI adaptation (2026-09-28, tiinasav): EUR (PL: PLN)
	legend(lab(1 "EU-SILC") lab(2 "Prediction")) ///
	note("Notes: Sample condition `filter'", size(vsmall))	

fi_graph_export "${results_wi}/M1_hist.png", replace // FI adaptation (2026-09-28, tiinasav): FUSE-safe fi_graph_export

graph drop _all 

sum temp_obs_wage if `filter' [aw=dwt]
sum pred_hourly_wage if `filter' & (!missing(pred_hourly_wage)) [aw=dwt]
  
 
* Save sample validation 
fi_save "${local_data}/M1_sample", replace // FI adaptation (2026-09-28, tiinasav): M1_sample - PL writes this M1 block's sample to M2_sample (overwritten by the M2 block below); FUSE-safe fi_save
	
cap drop pred epsilon	
 
* Formatted results
* Clean up matrix of estimates 
* Note: Zeros values are eliminated 
matrix b = e(b)	
matrix V = e(V)

* Store variance-covariance matrix 
preserve

putexcel set "${results_wi}/var_cov", sheet("var_cov") replace
putexcel A1 = matrix(V)

import excel "${results_wi}/var_cov", sheet("var_cov") clear

describe
local no_vars = `r(k)'	
	
forvalues i = 1/2 {
	egen row_sum = rowtotal(*)
	drop if row_sum == 0 
	drop row_sum
	xpose, clear	
}	
	
mkmat v*, matrix(var)	

* Second stage
putexcel set "${results_wi}/reg_wages_raw", sheet("M1_raw") replace
putexcel C2 = matrix(var)
		
restore	

* Store estimated coefficients 
* Initialize a counter for non-zero coefficients
local non_zero_count = 0
//local names : colnames b

* Loop through each element in `b` to count non-zero coefficients
forvalues i = 1/`no_vars' {
    if (b[1, `i'] != 0) {
        local non_zero_count = `non_zero_count' + 1
    }
}

* Create a new row vector to hold only non-zero coefficients
matrix nonzero_b = J(1, `non_zero_count', .)

* Populate nonzero_b with non-zero coefficients from b
local index = 1
forvalues i = 1/`no_vars' {
    if (b[1, `i'] != 0) {
        matrix nonzero_b[1, `index'] = b[1, `i']
        local index = `index' + 1
    }
}

putexcel set "${results_wi}/reg_wages_raw", sheet("M1_raw") modify 
putexcel B2 = matrix(nonzero_b') //, names nformat(number_d2) 

preserve

import excel "${results_wi}/reg_wages_raw", sheet("M1_raw") /*firstrow*/  ///
	clear
ds 

//define which cells are to be dropped 
drop if `fi_wc1' == 0 & `fi_wc2'==0 // FI adaptation (2026-09-28, tiinasav): columns from fi_heckman_cols - PL: drop if C == 0 & D==0
//drop A 
drop `fi_sc1'-`fi_scl' // FI adaptation (2026-09-28, tiinasav): columns from fi_heckman_cols - PL: drop S-AK


mkmat *, matrix(Women2)
matrix list Women2

putexcel set "${results_wi}/reg_wages", sheet("M1") modify   
putexcel B2 = matrix(Women2)

restore 


* Labelling 
putexcel set "${results_wi}/reg_wages", sheet("M1") modify 

// FI adaptation (2026-09-28, tiinasav): built by fi_heckman_cols (above).
// PL's list: Dag Dag_sq Deh_c3_Medium Deh_c3_High Deh_c3_Medium_Dag
// Deh_c3_High_Dag Liwwh Dhe_Fair Dhe_Good Dhe_VeryGood Dhe_Excellent
// PL4 PL5 PL6 PL10 Constant InverseMillsRatio
local var_list `fi_wvarlist'

	
putexcel A1 = ("REGRESSOR")
putexcel B1 = ("COEFFICIENT")

local i = 1 	
foreach var in `var_list' {
	local ++i
	
	putexcel A`i' = ("`var'")
	
} 	

local i = 2 	
foreach var in `var_list' {
    local ++i

    if `i' <= 26 {
        local letter = char(64 + `i')  // Convert 1=A, 2=B, ..., 26=Z
        putexcel `letter'1 = ("`var'")
    }
    else {
        local first = char(64 + int((`i' - 1) / 26))  // First letter: A-Z
        local second = char(65 + mod((`i' - 1), 26)) // Second letter: A-Z
        putexcel `first'`second'1 = ("`var'")  // Correctly places AA-ZZ
    }
}


* First stage
preserve

import excel "${results_wi}/reg_wages_raw", sheet("M1_raw") /*firstrow*/ ///
	clear
ds 

drop if `fi_sc1'== 0 // FI adaptation (2026-09-28, tiinasav): columns from fi_heckman_cols - PL: drop if S== 0
//drop A 
drop `fi_wc1'-`fi_wcl' // FI adaptation (2026-09-28, tiinasav): columns from fi_heckman_cols - PL: drop C-R
drop `fi_lc' // FI adaptation (2026-09-28, tiinasav): columns from fi_heckman_cols - PL: drop AL


mkmat *, matrix(Women2)
matrix list Women2

putexcel set "${results_wi}/reg_employment_selection", sheet("M1-sel") modify   
putexcel B2 = matrix(Women2)

restore 

* Labelling 
putexcel set "${results_wi}/reg_employment_selection", sheet("M1-sel") modify 
	
// FI adaptation (2026-09-28, tiinasav): built by fi_heckman_cols (above).
// PL's list: Dcpst_Partnered Children D_Children2 Dag Dag_sq
// Deh_c3_Medium Deh_c3_High Deh_c3_Medium_Dag Deh_c3_High_Dag Liwwh
// Dhe_Fair Dhe_Good Dhe_VeryGood Dhe_Excellent PL4 PL5 PL6 PL10 Constant
local var_list `fi_svarlist'

putexcel A1 = ("REGRESSOR")
putexcel B1 = ("COEFFICIENT")

local i = 1 	
foreach var in `var_list' {
	local ++i
	
	putexcel A`i' = ("`var'")
	
} 	

local i = 2 	
foreach var in `var_list' {
    local ++i

    if `i' <= 26 {
        local letter = char(64 + `i')  // Convert 1=A, 2=B, ..., 26=Z
        putexcel `letter'1 = ("`var'")
    }
    else {
        local first = char(64 + int((`i' - 1) / 26))  // First letter: A-Z
        local second = char(65 + mod((`i' - 1), 26)) // Second letter: A-Z
        putexcel `first'`second'1 = ("`var'")  // Correctly places AA-ZZ
    }
}

cap drop lambda


* Calculate RMSE 
cap drop residuals squared_residuals  
gen residuals = temp_lnwage - lwage_hour_hat
gen squared_residuals = residuals^2

preserve 
keep if `filter'
sum squared_residuals 
di "RMSE for men with low wages:  " sqrt(r(mean))
putexcel set "${results_wi}/reg_RMSE_wages.xlsx", sheet("FI") modify // FI adaptation (2026-09-28, tiinasav): sheet FI (PL: "PL")
putexcel A1=("REGRESSOR") B1=("COEFFICIENT") ///
A3=("M1") B3=(sqrt(r(mean))) 
restore 



**********************************************************
* Sample: Working age (16-75) women with normal wages 
* DV: Log gross hourly wage 
**********************************************************
* Prep storage 
capture drop pred lwage_hour_hat wage_hour_hat esample pred_hourly_wage
gen lwage_hour_hat = .
gen wage_hour_hat = .
gen esample = .
gen pred_hourly_wage = .


************************************************************************************************************************************************************
// FI adaptation (2026-09-28, tiinasav): 00A's regions without the reference FI19 (fi_ls_regions_out, see Regions) - PL: temp_drgn1_2-temp_drgn1_5
// FI adaptation (2026-09-29, tiinasav): health dummies without temp_dhe_2 (Fair): Poor and Fair together are the reference (see the health status dummies above) - PL: temp_dhe_2-temp_dhe_5
local covariates "dag temp_age2 temp_d_deh_M temp_d_deh_H temp_int_dehM_dag temp_int_dehH_dag liwwh temp_dhe_3 temp_dhe_4 temp_dhe_5 ${fi_ls_regions_out}" //temp_d_deh_M temp_d_deh_H temp_int_dehM_dag temp_int_dehH_dag
local selection "temp_partnered temp_n_ch temp_d_ch2 dag temp_age2 temp_d_deh_M temp_d_deh_H temp_int_dehM_dag temp_int_dehH_dag liwwh temp_dhe_3 temp_dhe_4 temp_dhe_5 ${fi_ls_regions_out}" //temp_d_deh_M temp_d_deh_H temp_int_dehM_dag temp_int_dehH_dag

local filter "dgn==0 & temp_not_flexible==0 & group2<." 
heckman temp_lnwage `covariates' if `filter', select(`selection')  twostep
// FI adaptation (2026-09-29, tiinasav): sample, category-cell and coefficient checks for the 11B report (fi_heckman_diag.ado; leaves e(), r() and the data as they were)
fi_heckman_diag if `filter', block(W2) label("Women, normal wages (group2) - W2, exported to reg_wages / reg_employment_selection") `fi_hd_opts'
// FI adaptation (2026-09-28, tiinasav): Excel columns and labels from e(b) (fi_heckman_cols.ado)
fi_heckman_cols, wagelabels(`fi_wlabels') sellabels(`fi_slabels')
local fi_wc1 "`r(wfirst)'"
local fi_wc2 "`r(wsecond)'"
local fi_wcl "`r(wlast)'"
local fi_sc1 "`r(sfirst)'"
local fi_scl "`r(slast)'"
local fi_lc "`r(lcol)'"
local fi_wvarlist "`r(wvarlist)'"
local fi_svarlist "`r(svarlist)'"

/***************************************************************************/
* Eigenvalue stability check 

* Extract variance-covariance matrix
matrix V = e(V)

* Preserve data state
preserve

* Export V to dataset
clear
svmat double V

* Drop zero rows and columns
forvalues r = 1/2 {
    egen rowsum = rowtotal(*)
    drop if rowsum == 0
    drop rowsum
    xpose, clear
}

* Recreate trimmed VCV matrix
mkmat *, matrix(V_trimmed)

restore

* Eigen decomposition
matrix symeigen X lambda = V_trimmed

* Largest eigenvalue
scalar max_eig = lambda[1,1]

* Smallest-to-largest eigenvalue ratio
scalar min_ratio = lambda[1, colsof(lambda)] / max_eig

* Check 1: near singularity
// FI adaptation (2026-10-05, tiinasav): tolerance from 00A (vcv_eig_tol) - PL: 1.0e-12. Plain $ form: a ${...} on an opening-brace line confuses the parser (CLAUDE.md).
if max_eig < $vcv_eig_tol {
    display as error "CRITICAL ERROR: Heckman VCV near singular"
    display as error "Max eigenvalue = " max_eig
    exit 999
}

* Check 2: ill-conditioning
// FI adaptation (2026-10-05, tiinasav): tolerance from 00A (vcv_eig_tol) - PL: 1.0e-12. Plain $ form: a ${...} on an opening-brace line confuses the parser (CLAUDE.md).
if min_ratio < $vcv_eig_tol {
    display as error "ERROR: Heckman VCV ill-conditioned"
    display as error "Min/Max eigenvalue ratio = " min_ratio
    exit 506
}

display "VCV stability check passed"
display "Max eigenvalue: " max_eig
display "Min/Max ratio: " min_ratio

/***************************************************************************/
  
* Obtain predicted values (log wage) with selection correction

predict pred if `filter', ycond  // ycond -> include IMR in prediction to account for selection into employment
replace lwage_hour_hat = pred if `filter'

gen in_sample_w2 = e(sample)	

* Correct bias when transforming from log to levels 
cap drop epsilon
gen epsilon = rnormal()*e(sigma) 

replace pred_hourly_wage = exp(lwage_hour_hat + epsilon) if `filter' 


twoway (hist temp_obs_wage if `filter', width(0.5) ///
	lcolor(gs12) fcolor(gs12)) ///
	(hist pred_hourly_wage if `filter' & (!missing(pred_hourly_wage)), width(0.5) ///
		fcolor(none) lcolor(red)), ///
	title("Gross Hourly Wage (Level)") ///
	subtitle("Women, normal wages") ///
	xtitle("EUR") /// FI adaptation (2026-09-28, tiinasav): EUR (PL: PLN)
	legend(lab(1 "EU-SILC") lab(2 "Prediction")) ///
	note("Notes: Sample condition `filter'", size(vsmall))	

fi_graph_export "${results_wi}/W2_hist.png", replace // FI adaptation (2026-09-28, tiinasav): FUSE-safe fi_graph_export

graph drop _all 

sum temp_obs_wage if `filter' [aw=dwt]
sum pred_hourly_wage if `filter' & (!missing(pred_hourly_wage)) [aw=dwt]
  
 
* Save sample validation 
fi_save "${local_data}/W2_sample", replace // FI adaptation (2026-09-28, tiinasav): FUSE-safe fi_save
	
cap drop pred epsilon	
 
* Formatted results
* Clean up matrix of estimates 
* Note: Zeros values are eliminated 
matrix b = e(b)	
matrix V = e(V)

* Store variance-covariance matrix 
preserve

putexcel set "${results_wi}/var_cov", sheet("var_cov") replace
putexcel A1 = matrix(V)

import excel "${results_wi}/var_cov", sheet("var_cov") clear

describe
local no_vars = `r(k)'	
	
forvalues i = 1/2 {
	egen row_sum = rowtotal(*)
	drop if row_sum == 0 
	drop row_sum
	xpose, clear	
}	
	
mkmat v*, matrix(var)	

* Second stage
putexcel set "${results_wi}/reg_wages_raw", sheet("W2_raw") replace
putexcel C2 = matrix(var)
		
restore	

* Store estimated coefficients 
* Initialize a counter for non-zero coefficients
local non_zero_count = 0
//local names : colnames b

* Loop through each element in `b` to count non-zero coefficients
forvalues i = 1/`no_vars' {
    if (b[1, `i'] != 0) {
        local non_zero_count = `non_zero_count' + 1
    }
}

* Create a new row vector to hold only non-zero coefficients
matrix nonzero_b = J(1, `non_zero_count', .)

* Populate nonzero_b with non-zero coefficients from b
local index = 1
forvalues i = 1/`no_vars' {
    if (b[1, `i'] != 0) {
        matrix nonzero_b[1, `index'] = b[1, `i']
        local index = `index' + 1
    }
}

putexcel set "${results_wi}/reg_wages_raw", sheet("W2_raw") modify 
putexcel B2 = matrix(nonzero_b') //, names nformat(number_d2) 

preserve

import excel "${results_wi}/reg_wages_raw", sheet("W2_raw") /*firstrow*/  ///
	clear
ds 

//define which cells are to be dropped 
drop if `fi_wc1' == 0 & `fi_wc2'==0 // FI adaptation (2026-09-28, tiinasav): columns from fi_heckman_cols - PL: drop if C == 0 & D==0
//drop A 
drop `fi_sc1'-`fi_scl' // FI adaptation (2026-09-28, tiinasav): columns from fi_heckman_cols - PL: drop S-AK


mkmat *, matrix(Women2)
matrix list Women2

putexcel set "${results_wi}/reg_wages", sheet("W2") modify   
putexcel B2 = matrix(Women2)

restore 


* Labelling 
putexcel set "${results_wi}/reg_wages", sheet("W2") modify 

// FI adaptation (2026-09-28, tiinasav): built by fi_heckman_cols (above).
// PL's list: Dag Dag_sq Deh_c3_Medium Deh_c3_High Deh_c3_Medium_Dag
// Deh_c3_High_Dag Liwwh Dhe_Fair Dhe_Good Dhe_VeryGood Dhe_Excellent
// PL4 PL5 PL6 PL10 Constant InverseMillsRatio
local var_list `fi_wvarlist'

	
putexcel A1 = ("REGRESSOR")
putexcel B1 = ("COEFFICIENT")

local i = 1 	
foreach var in `var_list' {
	local ++i
	
	putexcel A`i' = ("`var'")
	
} 	

local i = 2 	
foreach var in `var_list' {
    local ++i

    if `i' <= 26 {
        local letter = char(64 + `i')  // Convert 1=A, 2=B, ..., 26=Z
        putexcel `letter'1 = ("`var'")
    }
    else {
        local first = char(64 + int((`i' - 1) / 26))  // First letter: A-Z
        local second = char(65 + mod((`i' - 1), 26)) // Second letter: A-Z
        putexcel `first'`second'1 = ("`var'")  // Correctly places AA-ZZ
    }
}


* First stage
preserve

import excel "${results_wi}/reg_wages_raw", sheet("W2_raw") /*firstrow*/ ///
	clear
ds 

drop if `fi_sc1'== 0 // FI adaptation (2026-09-28, tiinasav): columns from fi_heckman_cols - PL: drop if S== 0
//drop A 
drop `fi_wc1'-`fi_wcl' // FI adaptation (2026-09-28, tiinasav): columns from fi_heckman_cols - PL: drop C-R
drop `fi_lc' // FI adaptation (2026-09-28, tiinasav): columns from fi_heckman_cols - PL: drop AL


mkmat *, matrix(Women2)
matrix list Women2

putexcel set "${results_wi}/reg_employment_selection", sheet("W2-sel") modify   
putexcel B2 = matrix(Women2)

restore 

* Labelling 
putexcel set "${results_wi}/reg_employment_selection", sheet("W2-sel") modify 
	
// FI adaptation (2026-09-28, tiinasav): built by fi_heckman_cols (above).
// PL's list: Dcpst_Partnered Children D_Children2 Dag Dag_sq
// Deh_c3_Medium Deh_c3_High Deh_c3_Medium_Dag Deh_c3_High_Dag Liwwh
// Dhe_Fair Dhe_Good Dhe_VeryGood Dhe_Excellent PL4 PL5 PL6 PL10 Constant
local var_list `fi_svarlist'

putexcel A1 = ("REGRESSOR")
putexcel B1 = ("COEFFICIENT")

local i = 1 	
foreach var in `var_list' {
	local ++i
	
	putexcel A`i' = ("`var'")
	
} 	

local i = 2 	
foreach var in `var_list' {
    local ++i

    if `i' <= 26 {
        local letter = char(64 + `i')  // Convert 1=A, 2=B, ..., 26=Z
        putexcel `letter'1 = ("`var'")
    }
    else {
        local first = char(64 + int((`i' - 1) / 26))  // First letter: A-Z
        local second = char(65 + mod((`i' - 1), 26)) // Second letter: A-Z
        putexcel `first'`second'1 = ("`var'")  // Correctly places AA-ZZ
    }
}

cap drop lambda


* Calculate RMSE 
cap drop residuals squared_residuals  
gen residuals = temp_lnwage - lwage_hour_hat
gen squared_residuals = residuals^2

preserve 
keep if `filter'
sum squared_residuals 
di "RMSE for women with normal wages:  " sqrt(r(mean))
putexcel set "${results_wi}/reg_RMSE_wages.xlsx", sheet("FI") modify // FI adaptation (2026-09-28, tiinasav): sheet FI (PL: "PL")
putexcel A1=("REGRESSOR") B1=("COEFFICIENT") ///
A4=("W2") B4=(sqrt(r(mean))) 
restore 


**********************************************************
* Sample: Working age (16-75) men with normal wages 
* DV: Log gross hourly wage 
**********************************************************
* Prep storage 
capture drop pred lwage_hour_hat wage_hour_hat esample pred_hourly_wage
gen lwage_hour_hat = .
gen wage_hour_hat = .
gen esample = .
gen pred_hourly_wage = .


************************************************************************************************************************************************************
// FI adaptation (2026-09-28, tiinasav): 00A's regions without the reference FI19 (fi_ls_regions_out, see Regions) - PL: temp_drgn1_2-temp_drgn1_5
// FI adaptation (2026-09-29, tiinasav): health dummies without temp_dhe_2 (Fair): Poor and Fair together are the reference (see the health status dummies above) - PL: temp_dhe_2-temp_dhe_5
local covariates "dag temp_age2 temp_d_deh_M temp_d_deh_H temp_int_dehM_dag temp_int_dehH_dag liwwh temp_dhe_3 temp_dhe_4 temp_dhe_5 ${fi_ls_regions_out}" //temp_d_deh_M temp_d_deh_H temp_int_dehM_dag temp_int_dehH_dag
local selection "temp_partnered temp_n_ch temp_d_ch2 dag temp_age2 temp_d_deh_M temp_d_deh_H temp_int_dehM_dag temp_int_dehH_dag liwwh temp_dhe_3 temp_dhe_4 temp_dhe_5 ${fi_ls_regions_out}" //temp_d_deh_M temp_d_deh_H temp_int_dehM_dag temp_int_dehH_dag

local filter "dgn==1 & temp_not_flexible==0 & group2<." 
heckman temp_lnwage `covariates' if `filter', select(`selection')  twostep
// FI adaptation (2026-09-29, tiinasav): sample, category-cell and coefficient checks for the 11B report (fi_heckman_diag.ado; leaves e(), r() and the data as they were)
fi_heckman_diag if `filter', block(M2) label("Men, normal wages (group2) - M2, exported to reg_wages / reg_employment_selection") `fi_hd_opts'
// FI adaptation (2026-09-28, tiinasav): Excel columns and labels from e(b) (fi_heckman_cols.ado)
fi_heckman_cols, wagelabels(`fi_wlabels') sellabels(`fi_slabels')
local fi_wc1 "`r(wfirst)'"
local fi_wc2 "`r(wsecond)'"
local fi_wcl "`r(wlast)'"
local fi_sc1 "`r(sfirst)'"
local fi_scl "`r(slast)'"
local fi_lc "`r(lcol)'"
local fi_wvarlist "`r(wvarlist)'"
local fi_svarlist "`r(svarlist)'"

/***************************************************************************/
* Eigenvalue stability check 

* Extract variance-covariance matrix
matrix V = e(V)

* Preserve data state
preserve

* Export V to dataset
clear
svmat double V

* Drop zero rows and columns
forvalues r = 1/2 {
    egen rowsum = rowtotal(*)
    drop if rowsum == 0
    drop rowsum
    xpose, clear
}

* Recreate trimmed VCV matrix
mkmat *, matrix(V_trimmed)

restore

* Eigen decomposition
matrix symeigen X lambda = V_trimmed

* Largest eigenvalue
scalar max_eig = lambda[1,1]

* Smallest-to-largest eigenvalue ratio
scalar min_ratio = lambda[1, colsof(lambda)] / max_eig

* Check 1: near singularity
// FI adaptation (2026-10-05, tiinasav): tolerance from 00A (vcv_eig_tol) - PL: 1.0e-12. Plain $ form: a ${...} on an opening-brace line confuses the parser (CLAUDE.md).
if max_eig < $vcv_eig_tol {
    display as error "CRITICAL ERROR: Heckman VCV near singular"
    display as error "Max eigenvalue = " max_eig
    exit 999
}

* Check 2: ill-conditioning
// FI adaptation (2026-10-05, tiinasav): tolerance from 00A (vcv_eig_tol) - PL: 1.0e-12. Plain $ form: a ${...} on an opening-brace line confuses the parser (CLAUDE.md).
if min_ratio < $vcv_eig_tol {
    display as error "ERROR: Heckman VCV ill-conditioned"
    display as error "Min/Max eigenvalue ratio = " min_ratio
    exit 506
}

display "VCV stability check passed"
display "Max eigenvalue: " max_eig
display "Min/Max ratio: " min_ratio

/***************************************************************************/
  
* Obtain predicted values (log wage) with selection correction

predict pred if `filter', ycond  // ycond -> include IMR in prediction to account for selection into employment
replace lwage_hour_hat = pred if `filter'

gen in_sample_m2 = e(sample)	

* Correct bias when transforming from log to levels 
cap drop epsilon
gen epsilon = rnormal()*e(sigma) 

replace pred_hourly_wage = exp(lwage_hour_hat + epsilon) if `filter' 


twoway (hist temp_obs_wage if `filter', width(0.5) ///
	lcolor(gs12) fcolor(gs12)) ///
	(hist pred_hourly_wage if `filter' & (!missing(pred_hourly_wage)), width(0.5) ///
		fcolor(none) lcolor(red)), ///
	title("Gross Hourly Wage (Level)") ///
	subtitle("Men") ///
	xtitle("EUR") /// FI adaptation (2026-09-28, tiinasav): EUR (PL: PLN)
	legend(lab(1 "EU-SILC") lab(2 "Prediction")) ///
	note("Notes: Sample condition `filter'", size(vsmall))	

fi_graph_export "${results_wi}/M2_hist.png", replace // FI adaptation (2026-09-28, tiinasav): FUSE-safe fi_graph_export

graph drop _all 

sum temp_obs_wage if `filter' [aw=dwt]
sum pred_hourly_wage if `filter' & (!missing(pred_hourly_wage)) [aw=dwt]
  
 
* Save sample validation 
fi_save "${local_data}/M2_sample", replace // FI adaptation (2026-09-28, tiinasav): FUSE-safe fi_save
	
cap drop pred epsilon	
 
* Formatted results
* Clean up matrix of estimates 
* Note: Zeros values are eliminated 
matrix b = e(b)	
matrix V = e(V)

* Store variance-covariance matrix 
preserve

putexcel set "${results_wi}/var_cov", sheet("var_cov") replace
putexcel A1 = matrix(V)

import excel "${results_wi}/var_cov", sheet("var_cov") clear

describe
local no_vars = `r(k)'	
	
forvalues i = 1/2 {
	egen row_sum = rowtotal(*)
	drop if row_sum == 0 
	drop row_sum
	xpose, clear	
}	
	
mkmat v*, matrix(var)	

* Second stage
putexcel set "${results_wi}/reg_wages_raw", sheet("M2_raw") replace
putexcel C2 = matrix(var)
		
restore	

* Store estimated coefficients 
* Initialize a counter for non-zero coefficients
local non_zero_count = 0
//local names : colnames b

* Loop through each element in `b` to count non-zero coefficients
forvalues i = 1/`no_vars' {
    if (b[1, `i'] != 0) {
        local non_zero_count = `non_zero_count' + 1
    }
}

* Create a new row vector to hold only non-zero coefficients
matrix nonzero_b = J(1, `non_zero_count', .)

* Populate nonzero_b with non-zero coefficients from b
local index = 1
forvalues i = 1/`no_vars' {
    if (b[1, `i'] != 0) {
        matrix nonzero_b[1, `index'] = b[1, `i']
        local index = `index' + 1
    }
}

putexcel set "${results_wi}/reg_wages_raw", sheet("M2_raw") modify 
putexcel B2 = matrix(nonzero_b') //, names nformat(number_d2) 

preserve

import excel "${results_wi}/reg_wages_raw", sheet("M2_raw") /*firstrow*/  ///
	clear
ds 

//define which cells are to be dropped 
drop if `fi_wc1' == 0 & `fi_wc2'==0 // FI adaptation (2026-09-28, tiinasav): columns from fi_heckman_cols - PL: drop if C == 0 & D==0
//drop A 
drop `fi_sc1'-`fi_scl' // FI adaptation (2026-09-28, tiinasav): columns from fi_heckman_cols - PL: drop S-AK


mkmat *, matrix(Women2)
matrix list Women2

putexcel set "${results_wi}/reg_wages", sheet("M2") modify   
putexcel B2 = matrix(Women2)

restore 


* Labelling 
putexcel set "${results_wi}/reg_wages", sheet("M2") modify 

// FI adaptation (2026-09-28, tiinasav): built by fi_heckman_cols (above).
// PL's list: Dag Dag_sq Deh_c3_Medium Deh_c3_High Deh_c3_Medium_Dag
// Deh_c3_High_Dag Liwwh Dhe_Fair Dhe_Good Dhe_VeryGood Dhe_Excellent
// PL4 PL5 PL6 PL10 Constant InverseMillsRatio
local var_list `fi_wvarlist'

	
putexcel A1 = ("REGRESSOR")
putexcel B1 = ("COEFFICIENT")

local i = 1 	
foreach var in `var_list' {
	local ++i
	
	putexcel A`i' = ("`var'")
	
} 	

local i = 2 	
foreach var in `var_list' {
    local ++i

    if `i' <= 26 {
        local letter = char(64 + `i')  // Convert 1=A, 2=B, ..., 26=Z
        putexcel `letter'1 = ("`var'")
    }
    else {
        local first = char(64 + int((`i' - 1) / 26))  // First letter: A-Z
        local second = char(65 + mod((`i' - 1), 26)) // Second letter: A-Z
        putexcel `first'`second'1 = ("`var'")  // Correctly places AA-ZZ
    }
}


* First stage
preserve

import excel "${results_wi}/reg_wages_raw", sheet("M2_raw") /*firstrow*/ ///
	clear
ds 

drop if `fi_sc1'== 0 // FI adaptation (2026-09-28, tiinasav): columns from fi_heckman_cols - PL: drop if S== 0
//drop A 
drop `fi_wc1'-`fi_wcl' // FI adaptation (2026-09-28, tiinasav): columns from fi_heckman_cols - PL: drop C-R
drop `fi_lc' // FI adaptation (2026-09-28, tiinasav): columns from fi_heckman_cols - PL: drop AL


mkmat *, matrix(Women2)
matrix list Women2

putexcel set "${results_wi}/reg_employment_selection", sheet("M2-sel") modify   
putexcel B2 = matrix(Women2)

restore 

* Labelling 
putexcel set "${results_wi}/reg_employment_selection", sheet("M2-sel") modify 
	
// FI adaptation (2026-09-28, tiinasav): built by fi_heckman_cols (above).
// PL's list: Dcpst_Partnered Children D_Children2 Dag Dag_sq
// Deh_c3_Medium Deh_c3_High Deh_c3_Medium_Dag Deh_c3_High_Dag Liwwh
// Dhe_Fair Dhe_Good Dhe_VeryGood Dhe_Excellent PL4 PL5 PL6 PL10 Constant
local var_list `fi_svarlist'

putexcel A1 = ("REGRESSOR")
putexcel B1 = ("COEFFICIENT")

local i = 1 	
foreach var in `var_list' {
	local ++i
	
	putexcel A`i' = ("`var'")
	
} 	

local i = 2 	
foreach var in `var_list' {
    local ++i

    if `i' <= 26 {
        local letter = char(64 + `i')  // Convert 1=A, 2=B, ..., 26=Z
        putexcel `letter'1 = ("`var'")
    }
    else {
        local first = char(64 + int((`i' - 1) / 26))  // First letter: A-Z
        local second = char(65 + mod((`i' - 1), 26)) // Second letter: A-Z
        putexcel `first'`second'1 = ("`var'")  // Correctly places AA-ZZ
    }
}

cap drop lambda


* Calculate RMSE 
cap drop residuals squared_residuals  
gen residuals = temp_lnwage - lwage_hour_hat
gen squared_residuals = residuals^2

preserve 
keep if `filter'
sum squared_residuals 
di "RMSE for men with normal wages:  " sqrt(r(mean))
putexcel set "${results_wi}/reg_RMSE_wages.xlsx", sheet("FI") modify // FI adaptation (2026-09-28, tiinasav): sheet FI (PL: "PL")
putexcel A1=("REGRESSOR") B1=("COEFFICIENT") ///
A5=("M2") B5=(sqrt(r(mean))) 
restore 



*=======================================================================
*           Two ways of wage imputations
*=======================================================================

*------------------------------------------------------------
* // @@@ WAGE IMPUTATION METHOD #wage1 @@@
* make predicted wage=yivwg for everyone
*------------------------------------------------------------	
/*//make predicted wage=yivwg (yivwg: name for predicted hourly wage in UKMOD)
cap gen yivwg=temp_wage_0_group1 if dgn==0 & group1==1    //women with low wages 
replace yivwg=temp_wage_1_group1 if dgn==1 & group1==1    //men with low wages 
replace yivwg=temp_wage_0_group2 if dgn==0 & group2==1    //women with high wages  
replace yivwg=temp_wage_1_group2 if dgn==1 & group2==1    //men with high wages 
for non-working take group 2 prediction 
replace yivwg=temp_wage_0_group2 if dgn==0 & nonworking==1     
replace yivwg=temp_wage_1_group2 if dgn==1 & nonworking==1  
*/

/*Different Wage Structures: By splitting the workers into two wage groups, we are recognizing that the wage determination process might differ significantly between those reporting low wages and those earning higher wages. 
As a result, predicting wages for the non-employed needs to take both structures into account.
Reweighting Using Probabilities:
1/ When we compute the probability of being employed from each subsample, we capture the likelihood that a non-employed individual would "belong" to either group (low-wage or high-wage).
2/ Reweighting the predicted wages using these probabilities can be thought of as a weighted average of the potential wages from both models. 
This accounts for uncertainty about which wage group a non-employed individual might fall into if they were employed.
3/ Normalization: Dividing by the sum of the two probabilities ensures that the weights add up to 1, maintaining the coherence of the predicted wage distribution.
*/

*predicted wages for everyone incl working using predictions from equation 1
cap drop yivwg1
gen yivwg1 =. 
replace yivwg1 = temp_wage_0_group1 if dgn==0  
replace yivwg1 = temp_wage_1_group1 if dgn==1 
sum yivwg1

*predicted wages for everyone incl working using predictions from equation 2
cap drop yivwg2
gen yivwg2 =. 
replace yivwg2 = temp_wage_0_group2 if dgn==0  
replace yivwg2 = temp_wage_1_group2 if dgn==1 
sum yivwg2


*predicted wages for everyone incl working using mixed predictions 
// FI adaptation (2026-09-30, tiinasav): the weight of the low-wage equation
// is P(low wage | working), from the two selection probits' odds against
// not working: in selection model k (group k's workers against the not
// working) the odds P_k / (1 - P_k) are (group k workers) / (not working),
// so P(low | working) = odds_1 / (odds_1 + odds_2). PL's P1 / (P1 + P2)
// compares two probabilities of working estimated on different samples: it
// averaged about 0.4 in the 2026-09-29 run against a low-wage share of
// about 9 % of workers, which pulled predicted wages towards the low-wage
// equation (user decision 2026-09-30). With P_k = p_k / (p_k + p_0): as
// p_0 -> 0 (likely workers) both P_k -> 1 and PL's weight -> 0.5 whatever
// the group, while for a large p_0 P_k is close to odds_k and the two rules
// nearly agree. The odds rule needs the same not-working persons in both
// selection samples, which holds here (group1 and group2 are both 0 for
// them). The odds are computed as normal(xb) / normal(-xb),
// which stays finite where normal(xb) rounds to 1.
// PL: weight_1 = temp_pr_1 / (temp_pr_1 + temp_pr_2), weight_2 likewise
foreach gender in 0 1 {
tempvar fi_odds1 fi_odds2
gen double `fi_odds1' = normal(xbsel_`gender'_group1) / normal(-xbsel_`gender'_group1)
gen double `fi_odds2' = normal(xbsel_`gender'_group2) / normal(-xbsel_`gender'_group2)
gen weight_`gender'_group1 = `fi_odds1' / (`fi_odds1' + `fi_odds2')
gen weight_`gender'_group2 = `fi_odds2' / (`fi_odds1' + `fi_odds2')
drop `fi_odds1' `fi_odds2'
} 
cap drop yivwg
gen yivwg =. 
replace yivwg = weight_0_group1*temp_wage_0_group1 + weight_0_group2*temp_wage_0_group2 if dgn==0 //weight low * wage low + weight high * wage high 
replace yivwg = weight_1_group1*temp_wage_1_group1 + weight_1_group2*temp_wage_1_group2 if dgn==1 //weight low * wage low + weight high * wage high 

sum yivwg if group1==1
sum yivwg if group2==1
sum yivwg if nonworking==1

assert yivwg!=. 

// FI adaptation (2026-09-29, tiinasav): no PL counterpart. Observed against
// predicted hourly wage (yivwg, the wage EUROMOD gets) by sex and wage
// group in the labour supply sample - mean, SD and percentiles - for the
// 11B report: the user saw the predicted distribution flatter than the
// observed one and asked whether that is a concern; the numbers belong in
// the report. Posted to a local tempfile, then saved FUSE-safely.
// 2026-09-29: also the two equations' own predictions (yivwg1 low-wage,
// yivwg2 normal-wage) and the weight yivwg gives the low-wage one
// (fi_w_low = weight_G_group1), so the report shows how much each person's
// predicted wage leans on the low-wage equation compared with the share of
// low-wage workers (group1's N against all workers' N).
capture drop fi_w_low
gen double fi_w_low = cond(dgn == 0, weight_0_group1, weight_1_group1)
tempname fi_wp
tempfile fi_wp_f
postfile `fi_wp' byte dgn str8 grp str14 wvar long n double(mean sd p10 p25 p50 p75 p90) using `fi_wp_f', replace
foreach fi_g in 0 1 {
    foreach fi_grp in all low normal notwork {
        local fi_if "dgn == `fi_g' & (group1 == 1 | group2 == 1)"
        if "`fi_grp'" == "low" local fi_if "dgn == `fi_g' & group1 == 1"
        if "`fi_grp'" == "normal" local fi_if "dgn == `fi_g' & group2 == 1"
        if "`fi_grp'" == "notwork" local fi_if "dgn == `fi_g' & nonworking == 1"
        foreach fi_v in temp_obs_wage yivwg yivwg1 yivwg2 fi_w_low {
            if "`fi_grp'" == "notwork" & "`fi_v'" == "temp_obs_wage" continue
            quietly summarize `fi_v' if `fi_if' & temp_not_flexible == 0 & `fi_v' < ., detail
            if r(N) == 0 continue
            post `fi_wp' (`fi_g') ("`fi_grp'") ("`fi_v'") (r(N)) (r(mean)) (r(sd)) (r(p10)) (r(p25)) (r(p50)) (r(p75)) (r(p90))
        }
    }
}
postclose `fi_wp'
preserve
    use `fi_wp_f', clear
    gen double debug_share = ${ls_debug_share}
    gen str11 run_date = "`c(current_date)'"
    fi_save "${dir_reg_data}/diag_11_ls_wage_pred_FI.dta", replace
restore
drop fi_w_low


*Trim predicted wage to get rid of outliers??? 
/*centile yivwg,  centile(1 2 3 4 5 95 96 97 98 99)  
return list
replace yivwg = `r(c_1)'  if yivwg <= `r(c_1)'
replace yivwg = `r(c_10)' if yivwg >= `r(c_10)'
*/
// FI adaptation (2026-10-05, tiinasav): top cap of the predicted wages at the same percentile of the observed
// wage as the observed wage's own cap (00A ls_wage_pctile_high) - PL: centile(1 2 3 4 5 95 96 97 98 99), r(c_10) = p99.
centile temp_obs_wage if lhw>0,  centile(${ls_wage_pctile_high})
return list
replace yivwg1 = `r(c_1)' if yivwg1 >= `r(c_1)'
replace yivwg2 = `r(c_1)' if yivwg2 >= `r(c_1)'
replace yivwg = `r(c_1)' if yivwg >= `r(c_1)'
sum yivwg1 if yivwg<. 
sum yivwg2 if yivwg<. 
sum yivwg if yivwg<. 

// FI adaptation (2026-10-05, tiinasav): no PL counterpart. Fit of the wage
// equations for the 11B report (user's request): R^2 = squared correlation
// of the observed and the predicted log hourly wage among each Heckman
// sample's workers - the R2 this script's esttab tables report - for the
// all-wage-levels equation (stage 1) and the low- and normal-wage equations
// (stage 2). Also the final wage yivwg (stage 4, after the top cap): it
// mixes the two equations and carries the normal draw added to each
// prediction, so its R^2 is expected to be lower. Changes no data.
tempname fi_r2
tempfile fi_r2_f
postfile `fi_r2' byte dgn str8 eq long n double r2 using `fi_r2_f', replace
foreach fi_g in 0 1 {
    foreach fi_e in all group1 group2 {
        local fi_sfx = cond("`fi_e'" == "all", "", "_`fi_e'")
        capture confirm variable temp_R2_lnwage_`fi_g'`fi_sfx' temp_lnw2_`fi_g'`fi_sfx' temp_heckman_`fi_g'`fi_sfx'
        if _rc != 0 continue
        quietly count if temp_heckman_`fi_g'`fi_sfx' == 1 & temp_lnwage < . & temp_lnw2_`fi_g'`fi_sfx' < .
        local fi_n = r(N)
        quietly summarize temp_R2_lnwage_`fi_g'`fi_sfx', meanonly
        post `fi_r2' (`fi_g') ("`fi_e'") (`fi_n') (r(mean))
    }
    tempvar fi_lny
    quietly gen double `fi_lny' = ln(yivwg) if yivwg > 0 & yivwg < .
    capture quietly corr temp_lnwage `fi_lny' if dgn == `fi_g' & (group1 == 1 | group2 == 1) & temp_not_flexible == 0
    if _rc == 0 post `fi_r2' (`fi_g') ("yivwg") (r(N)) (r(rho)^2)
    drop `fi_lny'
}
postclose `fi_r2'
preserve
    use `fi_r2_f', clear
    gen str11 run_date = "`c(current_date)'"
    fi_save "${dir_reg_data}/diag_11_ls_wage_r2_FI.dta", replace
restore


//gen temp_obs_wage=temp_y/(lhw*4.3)    
//observed wages vs predicted wages  
su temp_obs_wage yivwg if temp_work==1 & temp_heckman_group1==1 & yivwg!=-1
bysort dgn:su temp_obs_wage yivwg if temp_work==1 & temp_heckman_group1==1 & yivwg!=-1
//observed wages vs predicted wages  
su temp_obs_wage yivwg if temp_work==1 & temp_heckman_group2==1 & yivwg!=-1
bysort dgn:su temp_obs_wage yivwg if temp_work==1 & temp_heckman_group2==1 & yivwg!=-1


*********************************************
* Graph of predicted wage vs. observed wage *
*********************************************
version 14
**************
*scatterplot *
**************
*graph for both groups
foreach gender in 0 1 { //beginning of gender loop 

	twoway(scatter yivwg temp_obs_wage if dgn==`gender' & (temp_heckman_`gender'_group1 == 1 | temp_heckman_`gender'_group2==1) & yivwg>0)(line temp_obs_wage temp_obs_wage if dgn==`gender')
	fi_graph_export "$results_wi/wages_scatter_`gender'.png", as(png) replace // FI adaptation (2026-09-28, tiinasav): FUSE-safe fi_graph_export
*graph for group 1
	twoway(scatter yivwg1 temp_obs_wage if dgn==`gender' & (temp_heckman_`gender'_group1 == 1) & yivwg1>0)(line temp_obs_wage temp_obs_wage if dgn==`gender')
	fi_graph_export "$results_wi/wages_scatter_`gender'_group1.png", as(png) replace // FI adaptation (2026-09-28, tiinasav): FUSE-safe fi_graph_export
*graph for group 2
	twoway(scatter yivwg2 temp_obs_wage if dgn==`gender' & (temp_heckman_`gender'_group2 == 1) & yivwg2>0)(line temp_obs_wage temp_obs_wage if dgn==`gender')
	fi_graph_export "$results_wi/wages_scatter_`gender'_group2.png", as(png) replace // FI adaptation (2026-09-28, tiinasav): FUSE-safe fi_graph_export

	
************	
*histogram *
************
*graph for both groups
if (`gender' == 0){
	
	twoway (histogram temp_obs_wage if dgn==`gender' & (temp_heckman_`gender'_group1 == 1 | temp_heckman_`gender'_group2==1) & temp_obs_wage != .,  ///
	       percent color(green) start(0) width(1)) ///
		   (histogram         yivwg if dgn==`gender' & (temp_heckman_`gender'_group1 == 1 | temp_heckman_`gender'_group2==1) & temp_obs_wage != ., ///
		   percent fcolor(none) lcolor(black) start(0) width(1)), ///
		   legend(order(1 "observed" 2 "predicted" )) ///
		   subtitle("Women") ///
		   ytitle("percent") ///
           xtitle("hourly wage, EUR") /// FI adaptation (2026-09-28, tiinasav): EUR (PL: PLN)
           xscale(range(0 100))
}
else{
	
	twoway (histogram temp_obs_wage if dgn==`gender' & (temp_heckman_`gender'_group1 == 1 | temp_heckman_`gender'_group2==1) & temp_obs_wage != ., ///
	       percent color(green)  start(0) width(1)) ///
		   (histogram         yivwg if dgn==`gender' & (temp_heckman_`gender'_group1 == 1 | temp_heckman_`gender'_group2==1) & temp_obs_wage != ., ///
		   percent fcolor(none) lcolor(black) start(0) width(1)), ///
		   legend(order(1 "observed" 2 "predicted" )) ///
		   subtitle("Men") ///
		   ytitle("percent") ///
           xtitle("hourly wage, EUR") /// FI adaptation (2026-09-28, tiinasav): EUR (PL: PLN)
           xscale(range(0 100))
}

fi_graph_export "$results_wi/obs_wage_`gender'.png", as(png) replace // FI adaptation (2026-09-28, tiinasav): FUSE-safe fi_graph_export



*graph for group 1
if (`gender' == 0){
	
	twoway (histogram temp_obs_wage if dgn==`gender' & (temp_heckman_`gender'_group1 == 1) & temp_obs_wage != .,  ///
	       percent color(green)  start(0) width(1)) ///
		   (histogram        yivwg1 if dgn==`gender' & (temp_heckman_`gender'_group1 == 1) & temp_obs_wage != ., ///
		   percent fcolor(none) lcolor(black) start(0) width(1)), ///
		   legend(order(1 "observed" 2 "predicted" )) ///
		   subtitle("Women") ///
		   ytitle("percent") ///
           xtitle("hourly wage, EUR") /// FI adaptation (2026-09-28, tiinasav): EUR (PL: PLN)
           xscale(range(0 100))
}
else{
	
	twoway (histogram temp_obs_wage if dgn==`gender' & (temp_heckman_`gender'_group1 == 1) & temp_obs_wage != ., ///
	       percent color(green)  start(0) width(1)) ///
		   (histogram        yivwg1 if dgn==`gender' & (temp_heckman_`gender'_group1 == 1) & temp_obs_wage != ., ///
		   percent fcolor(none) lcolor(black) start(0) width(1)), ///
		   legend(order(1 "observed" 2 "predicted" )) ///
		   subtitle("Men") ///
		   ytitle("percent") ///
           xtitle("hourly wage, EUR") /// FI adaptation (2026-09-28, tiinasav): EUR (PL: PLN)
           xscale(range(0 100))
}

fi_graph_export "$results_wi/obs_wage_`gender'_group1.png", as(png) replace // FI adaptation (2026-09-28, tiinasav): FUSE-safe fi_graph_export

*graph for group 2
if (`gender' == 0){
	
	twoway (histogram temp_obs_wage if dgn==`gender' & (temp_heckman_`gender'_group2==1) & temp_obs_wage != ., ///
	       percent color(green)  start(0) width(1)) ///
		   (histogram        yivwg2 if dgn==`gender' & (temp_heckman_`gender'_group2==1) & temp_obs_wage != ., ///
		   percent fcolor(none) lcolor(black) start(0) width(1)), ///
		   legend(order(1 "observed" 2 "predicted" )) ///
		   subtitle("Women") ///
		   ytitle("percent") ///
           xtitle("hourly wage, EUR") /// FI adaptation (2026-09-28, tiinasav): EUR (PL: PLN)
           xscale(range(0 100))
}
else{
	
	twoway (histogram temp_obs_wage if dgn==`gender' & (temp_heckman_`gender'_group2==1) & temp_obs_wage != ., ///
	       percent color(green)  start(0) width(1)) ///
		   (histogram        yivwg2 if dgn==`gender' & (temp_heckman_`gender'_group2==1) & temp_obs_wage != ., ///
		   percent fcolor(none) lcolor(black) start(0) width(1)), ///
		   legend(order(1 "observed" 2 "predicted" )) ///
		   subtitle("Men") ///
		   ytitle("percent") ///
           xtitle("hourly wage, EUR") /// FI adaptation (2026-09-28, tiinasav): EUR (PL: PLN)
           xscale(range(0 100))
}

fi_graph_export "$results_wi/obs_wage_`gender'_group2.png", as(png) replace // FI adaptation (2026-09-28, tiinasav): FUSE-safe fi_graph_export
} //end of gender loop
 
duplicates report //50581  obs 

sum temp_obs_wage if temp_obs_wage>0, d
sum yivwg if yivwg>0, d

// FI adaptation (2026-10-07, tiinasav): no PL counterpart. With
// ls_wage_source = "08" (00A) the wage of the hours alternatives comes from
// SimPaths' own wage equations (08_reg_wages_FI.do) as Java computes it,
// instead of the Heckman wage above (kept as yivwg_heck); see
// add_wage08_FI.do. "heckman" keeps PL's wage. Before afterheckman is saved,
// so the adult children chain (which merges afterheckman) gets it too.
if !inlist("${ls_wage_source}", "08", "heckman") {
    display as error "ls_wage_source (00A_master_conditions_FI.do) must be 08 or heckman; it is ${ls_wage_source}."
    exit 198
}
if "${ls_wage_source}" == "08" do "${do_files}/add_wage08_FI.do"
else {
    capture drop ls_ptf
    gen double ls_ptf = 1
}

fi_save afterheckman,replace // FI adaptation (2026-09-28, tiinasav): FUSE-safe fi_save

*--------------------------------------------------------------------------------------------------------------------------
*Drop individuals outside of flexible households (in "singles"' or couples' households)
*For the ease of running EUROMOD
*--------------------------------------------------------------------------------------------------------------------------
/*We keep clean single households (exactly 1 flexible worker) and clean couple households (exactly 2 flexible workers), 
and drop anything that does not match this simple household structure*/

use afterheckman,clear
//already problematic with lhw_f vbl
duplicates report idperson  //count how many unique individuals there are
di r(unique_value) //50581 obs  

bysort idhh: egen temp_with_singles=total(temp_singles), missing  //missing as 0
replace temp_with_singles=(temp_with_singles>0)   //dummy of at least one family member is "singles"

bysort idhh: egen temp_with_couples=total(temp_couples), missing
replace temp_with_couples=(temp_with_couples>0)   //dummy of at least one family member is "couples"

count if temp_singles==1 & temp_n_ch>0 //1,029 obs 

//check whether a not flexible individual can have temp_with_couples=1 and temp_with_singles=1 at the same time 
su dag if temp_with_singles==1 &temp_with_couples==1 &temp_not_flexible==1  
tab les if temp_with_singles==1 &temp_with_couples==1 &temp_not_flexible==1  //they are either pre-school or student or pensioner or disabled 
***
su temp_singles temp_couples temp_not_flexible if temp_with_singles==1 &temp_with_couples==1  //this shows singles, couples, and not flexible individuals can all live together

count if temp_with_singles==1 &temp_with_couples==1  //8,550 obs

//count if there are more than one flexible workers (lone parent+child aged between 16 and 18 and not student) in a "singles"' household
gen worker_count=(temp_not_flexible==0)
bysort idhh: egen number_workers_singleshh=total(worker_count) if temp_singles==1, missing
su number_workers_singles
count if number_workers_singleshh>1 & temp_singles==1   // 4,012 obs
duplicates report idhh if number_workers_singleshh>1 & temp_singles==1  

//check there are no more than TWO flexible workers in a "COUPLES"' household
bysort idhh: egen number_workers_coupleshh=total(worker_count) if temp_couples==1, missing
su number_workers_couples
count if number_workers_coupleshh>2 & temp_couples==1 //1,006 obs 
drop if number_workers_coupleshh>2 & temp_couples==1 //DP: keep them to save sample size  ???
duplicates report idperson  //count how many unique individuals there are
di r(unique_value) //49575 obs 

count if number_workers_coupleshh<2 & temp_couples==1   //no such obs 
drop if number_workers_coupleshh<2 & temp_couples==1 
duplicates report idperson  //count how many unique individuals there are
di r(unique_value)  //49575 obs

//assert number_workers_coupleshh==2 if temp_couples==1
assert number_workers_coupleshh>=2 if temp_couples==1

//dropping mixed hholds with singles and couples 
count if temp_with_singles==1 &temp_with_couples==1 // 8,242 obs
drop if temp_with_singles==1 &temp_with_couples==1  //to remove "mixed hhs" (hhs who are flexible singles but live with flexible couples,
// or hhs who are flexible couples but live with flexible singles)
duplicates report idperson  //count how many unique individuals there are
di r(unique_value) //41,333 obs 

*No. of hhs (lone parent+child aged between 16 and 18 and not student) 
drop if number_workers_singleshh>1 & temp_singles==1   //to remove hhs with multiple ls flexible singles living together
//(2,983 observations deleted)
duplicates report idperson  //count how many unique individuals there are
di r(unique_value) //38350 obs 

assert number_workers_singles==1 if temp_singles==1

// FI adaptation (2026-11-16, tiinasav): no PL counterpart (user decision
// 2026-11-16; 00A's ls_l12_drop_others). The household of a flexible
// person without a partner (temp_singles_indep, groups L1/L2; one at most
// per household after the drop above) is dropped whole when it has a
// member other than that person and his or her own children under
// age_becomes_responsible - e.g. parents, an adult child, a sibling or an
// unrelated adult. Script 2a takes the household's income (hhcon =
// ils_dispy summed over idhh), so their incomes counted as the person's,
// while Java's income is the benefit unit's (BenefitUnit.java) and an
// adult forms a benefit unit of their own from age_becomes_responsible.
// The dropped persons are in afterheckman but not in this model, so the
// adult children chain takes them as it takes every person dropped here
// (adult children 1: merge with afterheckman, keep if _merge == 2): an
// adult child whose parents are not retired enters L6/L7 there with his
// or her own income, the others leave the labour supply sample.
foreach fi_g in ls_l12_drop_others age_becomes_responsible {
    if "${`fi_g'}" == "" {
        display as error "Script 1: global `fi_g' (00A_master_conditions_FI.do) is missing."
        exit 198
    }
}
if "${ls_l12_drop_others}" == "1" {
    tempvar fi_sxid fi_sx fi_oth fi_hho fi_hht
    quietly gen double `fi_sxid' = idperson if temp_singles_indep == 1
    quietly egen double `fi_sx' = max(`fi_sxid'), by(idhh)
    quietly gen byte `fi_oth' = !missing(`fi_sx') & idperson != `fi_sx' & !((idmother == `fi_sx' | idfather == `fi_sx') & dag < ${age_becomes_responsible})
    quietly egen byte `fi_hho' = max(`fi_oth'), by(idhh)
    quietly egen byte `fi_hht' = tag(idhh) if `fi_hho' == 1
    quietly count if `fi_hht' == 1
    local fi_l12h = r(N)
    quietly count if `fi_hho' == 1 & temp_singles_indep == 1
    local fi_l12p = r(N)
    quietly count if `fi_hho' == 1
    display as text "ls_l12_drop_others = 1: dropping `fi_l12h' households (`fi_l12p' flexible persons without a partner, " r(N) " persons in all) with members other than the flexible person and his or her children under ${age_becomes_responsible}."
    tab dgn if `fi_hho' == 1 & temp_singles_indep == 1
    drop if `fi_hho' == 1
    drop `fi_sxid' `fi_sx' `fi_oth' `fi_hho' `fi_hht'
}

gen temp_alt_n=(temp_with_singles==1 & temp_with_couples==0) //dummy of individuals that should have n alternatives
gen temp_alt_nsq=(temp_with_couples==1)   //dummy of individuals that should have n^2 alternatives
gen temp_drop=(temp_with_singles==0 & temp_with_couples==0)  //dummy of individuals that can be dropped from EUROMOD input data 
//because they are neither singles nor couples and do not live with singles or couples
assert temp_not_flexible==1 if temp_drop==1  //check that all individuals who will be dropped are not flexible
assert temp_alt_n+temp_alt_nsq+temp_drop==1

//check hours of work after all the drops 
fre temp_lhw_dobs_0 if dgn==0 & temp_couples ==1 //24.3% with zero hours ==> 23.3%
fre temp_lhw_dobs_1 if dgn==1 & temp_couples ==1 //8.6% with zero hours ==> 6.9% 

fre temp_lhw_dobs_0 if dgn==0 & temp_singles_indep==1 //33.9% with zero hours ==> 29.7% 
fre temp_lhw_dobs_1 if dgn==1 & temp_singles_indep==1 //24.3% with zero hours ==> 21.3% 

fre temp_lhw_dobs_0 if dgn==0 & temp_singles_dep==1 //48.2% with zero hours ==> 47.6%
fre temp_lhw_dobs_1 if dgn==1 & temp_singles_dep==1 //26.5% with zero hours ==> 27.2%


*=======================================================================
*           Labour supply alternatives
*=======================================================================
tab les if temp_drop==1
tab dag if temp_drop==1 &(les==2|les==3)

drop if temp_drop==1  //to reduce the burden of EUROMOD
duplicates report idperson  //count how many unique individuals there are
//(8,810 observations deleted) 29540 obs remain 

* create columns with imputed alternatives (same for everyone who is labour supply flexible)
// FI adaptation (2026-09-28, tiinasav): the alternatives' hours come from
// the representative-hours globals (0, lhw_rep_1_g ... lhw_rep_3_g) rather
// than from levelsof on the observed temp_lhw_dobs_g: identical when every
// bracket is observed, but levelsof would silently drop an alternative
// (and break lhw_mf below) if a small or debug sample had nobody in one.
foreach gender in 0 1{
gen byte temp_lhw_dobs_`gender'_0 = 0 if temp_not_flexible==0
forvalues i = 1/$n_workchoices {
	gen byte temp_lhw_dobs_`gender'_`i' = ${lhw_rep_`i'_`gender'} if temp_not_flexible==0
}  //loop end of ls alternatives `i'
}  //loop end of gender `gender'
sum temp_lhw_dobs_*


/*
forvalues i = 1 (1) $n_workchoices{
	assert lhw != .
	replace temp_bracket = `i' if lhw > $min_hours_`i'
}
*/

* choice set: generation of $n_choices^2 columns
// first index refers to male choice, second index refers to female choice
// note: couples (both partners flexible) have access to all $n_choices^2 options, 
// note: Although "singles" have access only to $n_choices options, I replicate these $n_choices across all choices of their partners.
// note: not flexible individuals' all options =0 hrs 
// Due to the way to construct fake id* to cheat EUROMOD, the treatment to "singles" and not flexible individuals is only for the purpose 
// of linking with flexible people in the same hh to provide info for EUROMOD.
forvalues m=0/$n_workchoices  {
	forvalues f=0/$n_workchoices  {
	
		capture drop lhw_`m'`f'
		gen byte lhw_`m'`f' = .
		replace lhw_`m'`f'=0 if temp_not_flexible==1  //both genders of not flexible individuals
		// males
		replace lhw_`m'`f' = temp_lhw_dobs_1_`m' if dgn == 1 & (temp_couples==1 |temp_singles==1) 		 //male partner in flexible couples	and male individuals in "singles"	 
		
		// females
		replace lhw_`m'`f' = temp_lhw_dobs_0_`f' if dgn == 0 & (temp_couples==1 |temp_singles==1)  		 //female partner in flexible couples and female individuals in "singles" 	 
	}
}

* choice conversion
// for flexible couples, flag for choice_`m'`f' is switched on only when the male partner chooses `m' and the female partner chooses `f'
// for second type of "singles", the inflexible partner always chooses 1st bracket (ie. 0 hours)
// for first type of "singles" (without a partner), we assume that their virtual partner chooses 1st bracket (ie. 0 hours).
// first index refers to male choice, second index refers to female choice

add_partner_variables "temp_bracket_0 temp_bracket_1 dgn" 
		replace partner_temp_bracket_0 = 0 if idpartner>0 &partner_dgn==0 &(temp_p_student==1|temp_p_sick_dis==1|temp_p_workage==0) //second type of "singles"' partner must not work
		replace partner_temp_bracket_1 = 0 if idpartner>0 &partner_dgn==1 &(temp_p_student==1|temp_p_sick_dis==1|temp_p_workage==0) //second type of "singles"' partner must not work


forvalues m=0/$n_workchoices {
	forvalues f=0/$n_workchoices {
		gen byte temp_choicehh_`m'`f' = .
		// males
		replace temp_choicehh_`m'`f' = (temp_bracket_1 == `m' & partner_temp_bracket_0 == `f') 	if dgn == 1 & temp_couples==1  	 //male partner in flexible couples
		replace temp_choicehh_`m'`f' = (temp_bracket_1 == `m') 							if dgn == 1 & temp_singles==1 & `f' == 0   	//male "singles"
		// females
		replace temp_choicehh_`m'`f' = (temp_bracket_0 == `f' & partner_temp_bracket_1 == `m') 	if dgn == 0 & temp_couples==1  	 //female partner in flexible couples
		replace temp_choicehh_`m'`f' = (temp_bracket_0 == `f') 							if dgn == 0 & temp_singles==1 & `m' == 0   	//female "singles"
	}
}


drop partner_temp_bracket* 
*------------------------------------------------------------
* Earnings
*------------------------------------------------------------	
// FI adaptation (2026-09-28, tiinasav): EUROMOD FI's own yem / yse kept as
// they are. PL rebuilds them here from its PL-only components:
// cap drop yem yse, gen yem = yempj + yemtj, gen yse = yseag + ysebs
gen temp_em=(yem>yse |(yem==yse & yem!=0))  //assign income to be employed income or self-employed income depending on whether yem>=yse for workers
gen temp_se=(yse>yem)   //assign income to be employed income or self-employed income depending on whether yem>yse for workers

assert temp_em==(1-temp_se) if yem!=0|yse!=0 //checking that non-zero hours working regimes either belong to temp_em or temp_se category
gen temp_nonworker=(yem==0 & yse==0)
assert (temp_em+temp_se+temp_nonworker==1) //checking that all regimes belong to one of the following: temp_em, temp_se, temp_nonworker
//for workers' all states, assume all income are employed income or self-employed income depending which is their major income source in their actual state

forvalues m=0/$n_workchoices {
	forvalues f=0/$n_workchoices {
gen yem_`m'`f' = .
gen yse_`m'`f' = .

// FI adaptation (2026-10-07, tiinasav): fi_pt = ls_ptf (add_wage08_FI.do:
// 08's part-time wage factor, 1 with the Heckman wage) for alternatives
// under ls_java_min_hours_ft hours, as Java's Person.getHourlyWageRate.
// PL: yivwg*lhw_`m'`f'*4.3 in the three lines below.
// FI adaptation (2026-12-04, tiinasav): and 4.3 -> weeks_per_month (00A).
tempvar fi_pt
gen double `fi_pt' = cond(lhw_`m'`f' > 0 & lhw_`m'`f' < ${ls_java_min_hours_ft}, ls_ptf, 1)
replace yem_`m'`f'=yivwg*`fi_pt'*lhw_`m'`f'*${weeks_per_month} if temp_em==1		   
replace yse_`m'`f'=0 if temp_em==1 

replace yse_`m'`f'=yivwg*`fi_pt'*lhw_`m'`f'*${weeks_per_month} if temp_se==1  
replace yem_`m'`f'=0 if temp_se==1 

// for non-workers' counterfacual states, assume all income are employed income
replace yem_`m'`f'=yivwg*`fi_pt'*lhw_`m'`f'*${weeks_per_month} if temp_nonworker==1	
replace yse_`m'`f'=0 if temp_nonworker==1

// FI adaptation (2026-10-15, tiinasav): drop fi_pt. A do-file keeps its
// tempvars (__000000 etc.) until it ends, so each pass's fi_pt was saved
// into individuals_wage and clashed with the tempvars of a later script's
// programs (adult children 3, 2026-10-15: r(110) "variable __000000
// already defined").
drop `fi_pt'
  }
}

gen temp_yem=yem
gen temp_yse=yse
drop yem yse
*NOTE: for both the actual and counter-factural states, yem and yse are computed using wage*discretised hours of work. This now holds automatically because wage is generated as income/discritized hours


*-----------------------------------------------------------------------------------
* Generation of new identifiers for each LS alternative
*-----------------------------------------------------------------------------------
/*
foreach var in idhh idperson idpartner idfather idmother {
	capture drop `var'*
}
*/
forvalues m=0/$n_workchoices {
	forvalues f=0/$n_workchoices {
		foreach var in idhh idperson idpartner idfather idmother  {
			gen double `var'_`m'`f' = `var' * 100 + `m'*10 + `f'  //fake id to cheat EUROMOD
			replace `var'_`m'`f' = 0 if `var' == 0
		}
	}
}

*check idperson identifies persons uniquely
duplicates r idperson
gen double temp_idorigperson2=idperson		 			//save original id. idorigperson (within hh id) already existed and not the same as idperson
gen temp_idorigpartner=idpartner
gen temp_idorighh=idhh
gen temp_idorigmother=idmother
gen temp_idorigfather=idfather
drop idperson idpartner idhh idmother idfather

format temp_id* %15.0g 
duplicates r temp_idorigperson2
di r(unique_value) //8045 obs
/*
foreach var of varlist idhh idperson idpartner idfather idmother lhw yem yse {
	quietly rename `var' obs_`var'
}

*/
preserve
drop idhh_* idperson_* idpartner_* idfather_* idmother_*  lhw_* yem_* yse_* temp_choicehh_*
fi_save full_info,replace // FI adaptation (2026-09-28, tiinasav): FUSE-safe fi_save
restore
fi_save beforeReshape.dta,replace // FI adaptation (2026-09-28, tiinasav): FUSE-safe fi_save


*=======================================================================
*            Reshaping data 
*=======================================================================

use beforeReshape.dta, clear
duplicates report temp_idorigperson2  //count how many unique individuals there are
di r(unique_value) //29540  obs

keep  temp_idorigperson2 idhh_* idperson_* idpartner_* idfather_* idmother_*  lhw_* yem_* yse_* temp_choicehh_*

local reshapevbles = "idhh_ idperson_ idpartner_ idfather_ idmother_  lhw_ yem_ yse_  temp_choicehh_"
reshape long `reshapevbles', i(temp_idorigperson2) j(temp_option) string


format id* %15.0g 
		foreach var in idhh idperson idpartner idfather idmother  lhw yem yse  temp_choicehh  {
		rename `var'_ `var'
}
duplicates report idperson	// no duplicates
duplicates report idhh		

merge m:1 temp_idorigperson2 using full_info
assert _merge==3
drop _merge
gen ind_option = substr(temp_option,1,1) if dgn==1  //alternative bracket for individual male
replace ind_option = substr(temp_option,2,1) if dgn==0 //alternative bracket for individual female
destring ind_option, force replace
gen temp_choice=(ind_option==temp_bracket_0) if dgn==0  //dummy for female individual choice
replace temp_choice=(ind_option==temp_bracket_1) if dgn==1  //dummy for male individual choice

drop ind_option

destring temp_option, force gen (temp_seq)
//check data structure 
gsort temp_idorigperson2 temp_seq //Place observations in ascending order of temp_seq within ascending order of original person id
bysort temp_idorigperson2:egen temp_seq2=seq() //give each working regime a label from 1 to $n_choice^2
replace lhw=0 if temp_not_flexible==1  //not flexible persons should have zero hours of work

bysort temp_idorigperson2: egen double mean_choicehh=mean(temp_choicehh)  //compute the mean of flag of hh choice for the same individual
assert mean_choicehh==1/($n_choices)^2 if temp_couples==1 //for an individual in a flexible couple, 1 option is chosen from ($n_choices)^2 options
assert mean_choicehh==1/($n_choices) if temp_singles==1  //for an individual in "singles", 1 option is chosen from $n_choices options
assert lhw!=. & yem!=. & yse!=. if temp_singles==1|temp_couples==1 //make sure lhw, yse, yse are not missing for sample to be included in labour supply estimation
drop mean_choicehh

assert temp_choicehh!=. if temp_couples==1  
assert temp_choicehh==. if temp_not_flexible==1
//note: for each individual in "singles", $n_choices out of $n_choices^2 temp_choicehh are non-missing

gen count=1 
bysort temp_idorigperson2: egen sum_option=total(count)  //compute the sum of options
assert sum_option==$n_choices^2   //up to this point, every individual has $n_choices^2 alternatives
drop count sum_option


//update in v8
drop if temp_choicehh==. & temp_singles==1   //drop invalid rows for singles
duplicates report temp_idorigperson2  //count how many unique individuals there are
di r(unique_value)


bysort idhh: egen temp_with_singles2=total(temp_singles)  //the previously generated temp_with_singles may not be useful because up to this point some singles are dropped already 
drop if temp_with_singles2==0 & temp_with_couples==0 & temp_not_flexible==1  //delete not flexible people with no singles or couples to attach to
duplicates report temp_idorigperson2  //count how many unique individuals there are
di r(unique_value) //28235 obs 

gen count=1
bysort temp_idorigperson2: egen sum_option=total(count)  //compute the sum of options

assert sum_option==$n_choices^2 if temp_alt_nsq==1  //yes
assert sum_option==$n_choices if temp_alt_n==1  
su temp_alt_nsq temp_with_singles temp_with_couples if temp_not_flexible==1
drop count sum_option
//check again
assert temp_choicehh!=. if temp_couples==1
assert temp_choicehh!=. if temp_singles==1  //this is new because now singles only have $n_choices kept, solved-contradiction: all aged 16,17,temp_alt_nsq==1, having 12 choices
assert temp_choicehh==. if temp_not_flexible==1

*+++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++
* Correct values for benefits 1/2
*+++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++
// @@@ BENEFITS COUNTERFACTUAL ALLOCATION: ASSUMPTION #2(A) @@@
/*SIMULATED BENEFITS:
Do not worry about them as EUROMOD calculates
the right amount in all choices, given other variables are set correctly.

*the code below is not relevant for PL 
*Notes about bunct_s (unemployment benefit (JSA)): PARTLY SIMULATED, i.e. IT IS SIMULATED BUT THE SIMULATION TAKES SOME VALUES FROM THE DATA. YOU CAN CONSIDER THAT AS "SIMULATED"
//check which variables are used to simulate and manipulate those variables rather than the bunct_s per se, to make bunct_s=0:
preserve
keep id* les bunct
rename les temp_les
rename bunct temp_bunct
save les_bunct,replace //store the original les and bunct for future use if needed
restore
replace les=5 if temp_singles==1|temp_couples==1
replace bunct=0 if temp_singles==1|temp_couples==1
*/

// @@@ BENEFITS COUNTERFACTUAL ALLOCATION: ASSUMPTION #2(B1) @@@
/*BENEFITS NOT SIMULATED, COMPATIBLE WITH A WORKING CONDITION BUT DEPEND ON YEM\LHW:
Set them to zero (Otherwise they are positive only in the observed choice and not modelled in the other choices, 
and this creates a bias in the estimates of the utility function).*/
/*Italy 
drop if (bmals>0|bmase>0)& lhw==0 & (temp_singles==1|temp_couples==1) // bmals:Maternity payments (lump sum); bmase:Maternity payments (only self emp).
duplicates report temp_idorigperson2  //count how many unique individuals there are
di r(unique_value)

replace bsa00=0 if temp_singles==1|temp_couples==1   //Social assistance(Minimum Insertion Income )
replace bsa01=0 if temp_singles==1|temp_couples==1   //Social assistance (Basic Needs Debit Card )
*/
/*UK
replace bot=0 if temp_singles==1|temp_couples==1   //other benefits
drop if (bmaer>0|bmana>0)& lhw==0 & (temp_singles==1|temp_couples==1) // bmaer: Statutory maternity pay; bmana: Maternity Allowance (Only 40 obs are dropped from the original whole sample)
*Notes about maternity leave:
// Assume that one who receives at least one of the these benefits (Statutory maternity pay (bmaer) or Maternity Allowance (bmana)) 
//as being on maternity leave but think of them as “working”.
*/

/*DP: No such benefits in HU (materinity ones are simulated)*/

/*PL: 
fre bcc	//Supplement to the family allowance for parents who take unpaid childcare leave to care for a young child.
fre bchunlp //benefit for unemployed lone parents
fre bma	//Maternity allowance
fre ysv	//severance payment
*/
// FI adaptation (2026-09-28, tiinasav): PL's own variables (bcc bchunlp
// bma ysv) replaced by fi_ls_ben_b1 (FI master-elast.do); empty until
// the benefits FI takes from the input data are classified - the list
// printed below shows this dataset's own benefit and pension variables for
// that.
if "${fi_ls_ben_b1}${fi_ls_ben_b2}${fi_ls_ben_b3}" == "" {
    display as text "WARNING: fi_ls_ben_b1/b2/b3 are empty - benefit assumptions 2(B1)-2(B3) not applied. Benefit and pension variables in the data:"
    capture noisily ds b* p*
}
foreach var of global fi_ls_ben_b1 { // FI adaptation (2026-09-29, tiinasav): "of global" - no brace-form global on a loop's opening line (see the variable check near the top)
replace `var'=0 if temp_singles==1|temp_couples==1   
} 
/*(488 real changes made)
(0 real changes made)
(4,236 real changes made)
(20 real changes made)
*/

// @@@ BENEFITS COUNTERFACTUAL ALLOCATION: ASSUMPTION #2(B2) @@@
/*BENEFITS NOT SIMULATED, NOT COMPATIBLE WITH A WORKING CONDITION AND DO NOT DEPEND ON YEM\LHW:
Set them equal to the amount in the observed choice.*/
/* HU: 
bed: education related income (oktatással kapcsolatos támogatás)
bho: housing benefit
botre: other regular benefits - N/A in the dataset 
bfaot: other family benefits (includes maternity allowance, child care fee and nursing fee) - N/A in the dataset 
*/

/*PL: 
fre bsaot //neither permanent nor temporary social assistance ==> granted once or occasionally for specific urgent needs
fre bed	//scholarships
*/
cap drop mean_*
foreach var of global fi_ls_ben_b2 { // FI adaptation (2026-09-28, tiinasav): fi_ls_ben_b2 (00A) - PL: bed bsaot; 2026-09-29: "of global", see the variable check near the top
bysort temp_idorigperson2: egen mean_`var'=mean(`var')
//assert `var'==mean_`var'  //make sure `var' is equal to the amount in the observed choice
assert abs(`var' - mean_`var') <= ${ls_ben_invar_tol} // FI adaptation (2026-10-05, tiinasav): tolerance from 00A (ls_ben_invar_tol) - PL: 0.1
drop mean_`var'
}
 
// @@@ BENEFITS COUNTERFACTUAL ALLOCATION: ASSUMPTION #2(B3) @@@
/*
BENEFITS NOT SIMULATED, NOT COMPATIBLE WITH A WORKING CONDITION AND AN INDIVIDUAL RECEIVES THEM IN THE OBSERVED CHOICE (E.G. A DISABILITY BENEFIT):
Exclude this individual from the sample used for labour supply estimates because it means that, in the observed choice, the individual
has some charateristics incompatible with a working condition
*/
/* Italy 
drop if bunct01>0 & (temp_singles==1|temp_couples==1)  //Unemployment benefit (Cassa Integrazione Guadagni)
drop if bunct02>0 & (temp_singles==1|temp_couples==1)  //Unemployment benefit (Indennita' di Disoccupazione - Mobilita')
drop if bunst>0 & (temp_singles==1|temp_couples==1)  //Unemployment benefit s.t. training
drop if yunsv>0 & (temp_singles==1|temp_couples==1)  //Severance pay (Liquidazioni da lavoro - TFR)
duplicates report temp_idorigperson2  //count how many unique individuals there are
di r(unique_value)
*/
/*UK
drop if bedes>0 & (temp_singles==1|temp_couples==1) //Student payments
drop if bedsl>0 & (temp_singles==1|temp_couples==1) //Student Loan
drop if bdioa>0 & (temp_singles==1|temp_couples==1) //Attendance allowance
drop if bdisc>0 & (temp_singles==1|temp_couples==1) //Disability living allowance
drop if bdimb>0 & (temp_singles==1|temp_couples==1) //Disability living (mobility) allowance
drop if bdiscwa>0 & (temp_singles==1|temp_couples==1) //PIP living allowance
drop if bdimbwa>0 & (temp_singles==1|temp_couples==1) // PIP mobility

drop if bdict0117>0 & (temp_singles==1|temp_couples==1) //Incapacity Benefit 2017
drop if bdict0118>0 & (temp_singles==1|temp_couples==1) //Incapacity Benefit 2018
drop if bdict0217>0  & (temp_singles==1|temp_couples==1) //Contributory ESA 2017
drop if bdict0218>0  & (temp_singles==1|temp_couples==1) //Contributory ESA 2018

drop if bdiwi>0 & (temp_singles==1|temp_couples==1) //Industrial injuries pension
drop if bcrdi>0 & (temp_singles==1|temp_couples==1) //Invalid care allowance
drop if bdisv>0 & (temp_singles==1|temp_couples==1) //Severe disablement allowance
drop if bhlwk>0 & (temp_singles==1|temp_couples==1)  //Statutory sick pay
drop if buntr>0 & (temp_singles==1|temp_couples==1) //Training allowance
*/

/*HU: only pdi - disability pension -  could be classified as such  
drop if pdi>0 & (temp_singles==1|temp_couples==1) */

/*PL: all pensions are compatible with working condition but their earnings are (strictly) limited and may affect their pension. Not sure how to account for that because they are not simulated.  
==> opted for removing people on disability pensions completely 
fre pdi00 //Disability pension (agricultural and non-agricultural)
fre pdinw //Social pension
fre poa00 //Retirement pension (agricultural and non-agricultural)
fre poafr //Farmer's structural pension
fre poaot //pension : old age : other
fre psu00 //Survivors pension (agricultural and non-agricultural)
fre pyr	//Pre-retirement allowance and benefit
*/
// FI adaptation (2026-09-28, tiinasav): PL's own line is
// drop if pdi00>0 | pdinw>0 & (temp_singles==1|temp_couples==1)
// which, as & binds tighter than |, drops everyone with pdi00>0 (also
// not-flexible household members) but only flexible persons with pdinw>0.
// FI: each variable in fi_ls_ben_b3 (FI master-elast.do), with PL's stated
// rule - flexible persons only (see the ASSUMPTION #2(B3) comment above).
// FI adaptation (2026-09-29, tiinasav): "of global" on the loop line below,
// see the variable check near the top.
// FI adaptation (2026-10-16, tiinasav): the recipient's partner in a
// flexible couple is dropped too (user decision 2026-10-16). Dropping only
// the recipient left the partner in the sample with a household whose
// income lacks the recipient's, and with household options that still
// list the recipient's hours. One flexible couple per household at most
// (number_workers_coupleshh == 2 above), so the partner is the other
// temp_couples == 1 person of the same temp_idorighh. Applies to every
// fi_ls_ben_b3 variable, pdi00 included.
// FI adaptation (2026-11-05, tiinasav): no PL counterpart (user decision
// 2026-11-05). A couple with only one flexible partner (temp_singles_dep,
// sheets SingleDep_Females / SingleDep_Males) is dropped whole when either
// partner receives a benefit of 00A's fi_ls_ben_b3_cpl (the parental
// allowance and the child home care allowance) - also when it is the
// partner who is not flexible, whom the B3 drop below does not check. The
// couple is the flexible person and the partner by the original ids
// (temp_idorigperson2 / temp_idorigpartner); both are dropped, the
// household's other members stay. Not for pdi00: a partner unable to work
// is one of the reasons the partner is not flexible. The adult children
// chain has no temp_singles_dep, so this is in script 1 only. Before the B3
// drop, so that a couple whose flexible partner is the recipient is still
// found as a couple.
// FI adaptation (2026-11-10, tiinasav): fi_ls_ben_b3_cpl is empty and
// fi_ls_ben_b3 holds no family benefit (user decisions 2026-11-10; 00A's
// ls_fam_alt 0, which kept them in the lists, removed 2026-12-08, CHANGES
// 943), so no couple is dropped here and no recipient of the parental
// allowance or the home care allowance below: fi_ls_family_alt.ado (after
// fi_ls_unemp_alt) sets both by hours alternative instead.
foreach v in temp_singles_dep temp_idorigpartner {
    capture confirm variable `v'
    if _rc != 0 {
        display as error "script 1: `v' missing before the fi_ls_ben_b3_cpl drop."
        exit 111
    }
}
tempvar fi_rc fi_ck fi_ckr fi_ckd fi_ckt
quietly gen byte `fi_rc' = 0
foreach var of global fi_ls_ben_b3_cpl {
quietly replace `fi_rc' = 1 if `var' > 0 & !missing(`var')
}
quietly gen double `fi_ck' = cond(temp_idorigpartner > 0 & !missing(temp_idorigpartner), min(temp_idorigperson2, temp_idorigpartner), temp_idorigperson2)
quietly egen byte `fi_ckr' = max(`fi_rc'), by(`fi_ck')
quietly egen byte `fi_ckd' = max(temp_singles_dep == 1), by(`fi_ck')
quietly egen byte `fi_ckt' = tag(temp_idorigperson2)
quietly count if `fi_ckt' & `fi_ckr' == 1 & `fi_ckd' == 1 & temp_singles_dep == 1
display as text "Couples with one flexible partner where either receives ${fi_ls_ben_b3_cpl}: " r(N) " dropped (flexible person and partner)"
drop if `fi_ckr' == 1 & `fi_ckd' == 1
drop `fi_rc' `fi_ck' `fi_ckr' `fi_ckd' `fi_ckt'

// The B3 drop itself (see the comments of 2026-09-28 to 2026-10-16 above).
tempvar fi_b3 fi_b3c fi_b3t
quietly gen byte `fi_b3' = 0
foreach var of global fi_ls_ben_b3 {
quietly replace `fi_b3' = 1 if `var'>0 & (temp_singles==1|temp_couples==1)
}
quietly egen byte `fi_b3c' = max(`fi_b3' == 1 & temp_couples == 1), by(temp_idorighh)
quietly egen byte `fi_b3t' = tag(temp_idorigperson2)
quietly count if `fi_b3t' & `fi_b3' == 1
local fi_b3n = r(N)
quietly count if `fi_b3t' & `fi_b3' == 0 & `fi_b3c' == 1 & temp_couples == 1
display as text "Benefit assumption 2(B3) (${fi_ls_ben_b3}): " `fi_b3n' " recipients and " r(N) " partners in flexible couples dropped"
drop if `fi_b3' == 1 | (`fi_b3c' == 1 & temp_couples == 1)
drop `fi_b3' `fi_b3c' `fi_b3t'

// FI adaptation (2026-11-16, tiinasav): no PL counterpart (user decision
// 2026-11-16; 00A's fi_ls_pens_pt). A flexible recipient of a pension of
// fi_ls_pens_pt (disability and old-age pension) whose observed hours
// class is part-time (temp_bracket_<sex> 1, 1-34 h) is dropped, in a
// flexible couple together with the partner: a partial pension combined
// with part-time work is not a free choice of hours. The amount tested is
// the observed one (copied into every alternative by the full_info merge).
// Hours are those of the interview (2022), the pension of the income year
// (2021).
foreach v in temp_bracket_0 temp_bracket_1 dgn temp_idorighh temp_idorigperson2 {
    capture confirm variable `v'
    if _rc != 0 {
        display as error "script 1: `v' missing before the fi_ls_pens_pt drop."
        exit 111
    }
}
tempvar fi_pp fi_ppc fi_ppt
quietly gen byte `fi_pp' = 0
foreach var of global fi_ls_pens_pt {
    capture confirm variable `var'
    if _rc != 0 {
        display as error "script 1: `var' (fi_ls_pens_pt, 00A) is not in the data."
        exit 111
    }
    quietly replace `fi_pp' = 1 if `var' > 0 & !missing(`var') & (temp_singles==1|temp_couples==1) & cond(dgn == 0, temp_bracket_0, temp_bracket_1) == 1
}
quietly egen byte `fi_ppc' = max(`fi_pp' == 1 & temp_couples == 1), by(temp_idorighh)
quietly egen byte `fi_ppt' = tag(temp_idorigperson2)
quietly count if `fi_ppt' & `fi_pp' == 1
local fi_ppn = r(N)
quietly count if `fi_ppt' & `fi_pp' == 0 & `fi_ppc' == 1 & temp_couples == 1
display as text "Pensions with part-time work (fi_ls_pens_pt: ${fi_ls_pens_pt}): " `fi_ppn' " recipients at 1-34 hours and " r(N) " partners in flexible couples dropped"
drop if `fi_pp' == 1 | (`fi_ppc' == 1 & temp_couples == 1)
drop `fi_pp' `fi_ppc' `fi_ppt'


/////////////////////////////////////////////////////////////
//Now after benefit correction, check data structure again //
/////////////////////////////////////////////////////////////
gen d=1
bysort temp_idorigperson2: egen count=total(d)
su count
drop if count!=($n_choices)^2 &temp_alt_nsq==1
duplicates report temp_idorigperson2  //count how many unique individuals there are
di r(unique_value) 

drop if count!=($n_choices) &temp_alt_n==1
duplicates report temp_idorigperson2  //count how many unique individuals there are
di r(unique_value) 

drop d count
gsort temp_idorigperson2 temp_seq //Place observations in ascending order of temp_seq within ascending order of original person id
assert lhw==0 if temp_not_flexible==1  //not flexible persons should have zero hours of work

bysort temp_idorigperson2: egen double mean_choicehh=mean(temp_choicehh)  //compute the mean of flag of hh choice for the same individual
assert mean_choicehh==1/($n_choices)^2 if temp_couples==1 //for an individual in a flexible couple, 1 option is chosen from ($n_choices)^2 options
assert mean_choicehh==1/($n_choices) if temp_singles==1  //for an individual in "singles", 1 option is chosen from $n_choices options
assert lhw!=. & yem!=. & yse!=. if temp_singles==1|temp_couples==1 //make sure lhw, yse, yse are not missing for sample to be included in labour supply estimation

drop mean_choicehh


/*
//@@@ tax compliance assumption #1@@@
//assume full tax compliance, set yseev and ysenr to 0 and hence set TCA  off in EUROMOD
//NOTE: an additional step to finish this assumption is to set TCA off which means adding -extSwitch "TCA=off" in the command to run EUROMOD later
//      Without this additional step, EUROMOD will still keep the defualt setting, i.e. TCA is on. 
//replace yseev=0 
//replace ysenr=0

//@@@ tax compliance assumption #2@@@
//assume no full tax compliance, fill in yseev, ysenr
//replace yseev=0.5*yse  //50% SE income reported to tax authority under no full tax compliance
//replace ysenr=0.5*yse  //50% SE income not reported to tax authority under no full tax compliance
gen ratio_yseev=yseev/(yseev+ysenr)   //this is how the ratio of total se income reported to tax authority (assume this to be the same in every alternative for the same individual)
gen ratio_ysenr=ysenr/(yseev+ysenr)   //this is how the ratio of total se income not reported to tax authority (assume this to be the same in every alternative for the same individual)
replace yseev=ratio_yseev*yse if yseev!=0|ysenr!=0
replace ysenr=ratio_ysenr*yse if yseev!=0|ysenr!=0
assert yseev!=.
assert ysenr!=.
*/

*+++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++
* FI: unemployment benefits by hours alternative
*+++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++
// FI adaptation (2026-10-14, tiinasav): no PL counterpart (user decisions
// 2026-10-14). The input data's unemployment benefits and their months of
// receipt come into every hours alternative with full_info (merge above),
// and EUROMOD FI pays them whatever the hours: an observed recipient had
// the same benefit at 50 hours as at 0 hours, an observed employee none at
// 0 hours. fi_ls_unemp_alt.ado sets them by hours alternative (00A's
// ls_unemp_alt): none at hours above 0; at 0 hours 12 months for the
// observed recipients, and the earnings-related allowance or the labour
// market subsidy for the observed employees. Details in the ado's header.
// FI adaptation (2026-10-16, tiinasav): the observed employees' benefit at
// 0 hours (rules 3 and 4) is off by default (00A's ls_ub_employed = 0,
// user decision 2026-10-16), so only the observed recipients get one: at
// 0 hours, and with ls_unemp_alt = 2 adjusted to the earnings at
// part-time hours.
// FI adaptation (2026-10-16, tiinasav): with 00A's ls_ub_elig_lag = 1 (a
// trial, user decision 2026-10-16) every flexible person gets one at 0
// hours by the previous panel wave's activity status instead (temp_l1_emp
// from temp_dhe.dta, drawn where missing): employed - the earnings-related
// allowance, not employed - the labour market subsidy (rules 5 and 6).
// PL gives EUROMOD the observed benefits in every alternative; its
// UK-inherited les = 5 and bunct = 0 lines under ASSUMPTION 2(A) above
// stay commented out.
// FI adaptation (2026-11-17, tiinasav): memsave() - with 00A's
// ls_ub_member 1 the ado saves the observed recipients its fund
// membership model is estimated on, and adult children 1 estimates its
// own model on them and its own recipients together (user decision
// 2026-11-17; see the ado's header).
fi_ls_unemp_alt, memsave("${local_data}/temp_ub_member_est.dta")

*+++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++
* FI: parental allowance and child home care allowance by hours alternative
*+++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++
// FI adaptation (2026-11-10, tiinasav): no PL counterpart (user decision
// 2026-11-10: the recipients into the labour supply sample, in place of
// assumption 2(B3)'s drop of them). The input data's bma, bmamy, bcc and
// bccmy come into every hours alternative with full_info.
// fi_ls_family_alt.ado: none at hours above 0; at 0 hours the observed
// recipients' parental allowance for their own months and the home care
// allowance for the rest of the year to a parent with a child aged 1-2.
// The unemployment benefit months set above are cut at 0 hours so that all
// months add up to at most 12. Details in the ado's header. After
// fi_ls_unemp_alt, whose months it reads.
// FI adaptation (2026-12-08, tiinasav): one rule only, the family leave the
// whole year or none (user decision 2026-12-08, CHANGES 943). 00A's
// ls_fam_alt 2 (the observed leave in every hours alternative, work only in
// the other months) and ls_fam_alt 1's draw of the months were removed.
fi_ls_family_alt

*------------------------------------------------------------
* Store information not for EUROMOD for later use
*------------------------------------------------------------
preserve
keep id* temp*
fi_save temp_file.dta, replace // FI adaptation (2026-09-28, tiinasav): FUSE-safe fi_save
restore
duplicates report temp_idorigperson2  //count how many unique individuals there are
di r(unique_value) //27463
assert temp_singles_indep+temp_singles_dep+temp_couples+temp_not_flexible==1
count if temp_singles_indep==1&temp_choicehh==1 //3,192
count if temp_singles_dep==1 &temp_choicehh==1 //1,457
count if temp_couples==1 &temp_choicehh==1 //11,388
count if temp_not_flexible==1&temp_choicehh==1 //0

/*VERY IMPORTANT: PL model does not use yem and yse as other models do. PL splits these income by type because different tax regimes are applied to different types of earnings  
This needs to be chnaged before data enters the model otherwise there will be no diferences in earnings by alternatives */
/////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
// FI adaptation (2026-09-28, tiinasav): PL's split of yem / yse back into
// its PL-only components (yempj yemtj yseag ysebs, the one of each pair the
// person had in the data) removed - EUROMOD FI reads yem / yse themselves,
// which already hold each alternative's earnings (see the note above).
// FI adaptation (2026-10-13, tiinasav): the yse half of PL's split
// restored (user decision 2026-10-13). EUROMOD FI does read yem, but not
// yse: in its output yse equals the sum of its parts yse00 + yse01, so
// the self-employed had the same earnings in every hours alternative. Each
// alternative's yse goes into EUROMOD FI's parts (00A's ls_yse_parts, in
// place of PL's yseag / ysebs) in the person's observed proportions;
// see fi_yse_parts.ado for how this differs from PL's rule for persons
// with both parts. The originals are kept as temp_<part>, as PL's
// temp_yseag / temp_ysebs, for the wage2 block below.
fi_yse_parts
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
fi_save individuals.dta,replace // FI adaptation (2026-09-28, tiinasav): FUSE-safe fi_save

*=======================================================================
*           create EUROMOD input data
*=======================================================================
*----------------------------------------------------------------------------------------------------
* singles_wage1.dta as input data(Predicted wage for everyone), but not in the EM input folder yet
*-----------------------------------------------------------------------------------------------------	
use individuals,clear
drop temp*                                                 //This is because as per EUROMOD conventions, some variables should not appear in the input database.
sort idhh idperson
drop number*  partner_dgn _est* //ratio*

fi_save individuals_wage1.dta, replace // FI adaptation (2026-09-28, tiinasav): FUSE-safe fi_save

*-------------------------------------------------------------------------------------------------------------
* singles_wage2.dta as input data(Predicted wage for non-workers only), but not in the EM input folder yet
*-------------------------------------------------------------------------------------------------------------	
use individuals,clear
drop number*  partner_dgn _est* //ratio*

***************************************************
* // @@@ WAGE IMPUTATION METHOD #wage2@@@
* make predicted wage=yivwg only for non-workers 
*(before this yivwg=predicted wage for everyone)
****************************************************	
replace yivwg=temp_obs_wage if temp_em==1|temp_se==1 //for workers used for the Heckman estimation, wages=actual wages
// FI adaptation (2026-09-28, tiinasav): PL's generic yem / yse block below
// is used (PL keeps it commented out and applies its PL-only component
// correction instead, removed further down).
//for workers' all states, assume all income are employed income or self-employed income depending which is their major income source in their actual state
// FI adaptation (2026-12-04, tiinasav): PL's 4.3 -> weeks_per_month (00A)
// in the three lines below.
replace yem=yivwg*lhw*${weeks_per_month} if temp_em==1		   
replace yse=0 if temp_em==1 

replace yse=yivwg*lhw*${weeks_per_month} if temp_se==1                     
replace yem=0 if temp_se==1 

// for non-workers' counterfacual states, assume all income are employed income
replace yem=yivwg*lhw*${weeks_per_month} if temp_nonworker==1	&temp_choice==0  

// FI adaptation (2026-12-08, tiinasav): the work factor of 00A's
// ls_fam_alt 2 (temp_fam_wf, earnings x (12 - leave months) / 12 for the
// family leave recipients) no longer applied here: the rule was removed
// (user decision 2026-12-08, CHANGES 943).

// FI adaptation (2026-09-28, tiinasav): PL's "additional correction of
// earnings specific for PL model" removed - the same wage2 recomputation
// on its PL-only components yempj yemtj yseag ysebs; FI's is the generic
// yem / yse block above.
// FI adaptation (2026-10-13, tiinasav): the yse part of that correction
// restored with EUROMOD FI's parts of yse, as above the wage1 file: the
// recomputed yse into ls_yse_parts by the observed shares (temp_<part>,
// kept in individuals.dta).
fi_yse_parts
///////////////////////////////////////////////////////////////////////////////////////////////////////////////////

drop temp*                                                 //This is because as per EUROMOD conventions, some variables should not appear in the input database.
sort idhh idperson

fi_save individuals_wage2.dta, replace // FI adaptation (2026-09-28, tiinasav): FUSE-safe fi_save

*+++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++
* Correct values for benefits 2/2
*To be precise, no actual correction is done here, the point is to replicate benefits to 
*all alternatives to make a data set called special_partners.dta,
*and append this to the "singles" to make EUROMOD input data
// @@@ BENEFITS COUNTERFACTUAL ALLOCATION: ASSUMPTION #1 @@@
*+++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++

*loop through wage1, wage2:export as em input file, then run EM, then save output in the result folder for labour supply estimation, 
*named "individuals_output_wage`i'"

// FI adaptation (2026-10-07, tiinasav): only the wage imputation method in
// use ($impmethod, 00A) - PL builds both (foreach i in 1 2) although its
// master uses method 1 only; the second pass doubled this script's run time.
*PL original: foreach i in 1 2{
foreach i in $impmethod { 
//local i=2  //only do for wage1 
use individuals_wage`i',clear
// FI adaptation (2026-11-11, tiinasav): fi_em_export - the work history liwwh in months in the EUROMOD input (EUROMOD's unit), years stay in memory
fi_em_export "${em_input}/${file_input}.txt", replace nolabel delim(tab) //create input data for EUROMOD // FI adaptation (2026-09-28, tiinasav): forward slashes (PL's backslash stops the macro from expanding) and FUSE-safe fi_export_delimited
************************************************************
*						Run EUROMOD with Stata
************************************************************
//note that input data for PL is in national currency - but we want output is euros - this needs to be manually changed in model settings. 
version 13
* Call EUROMOD 

capture erase "${em_output}/${file_output}.txt"  //erase previous output file, this is done in case EUROMOD call from Stata fails, to be sure we are not opening an early run of the model // FI adaptation (2026-09-28, tiinasav): forward slashes (fi_run_euromod also removes the file with shell rm -f, which works on a read-only file)
 //2018 earnings (2019 data) and 2018 system                                                          
// FI adaptation (2026-09-28, tiinasav): FI's EUROMOD run - fi_run_euromod.ado
// runs system policy_year on the file exported above through
// run_euromod_fi.py and checks that the output exists. PL's own line:
// shell <em_exe> -emPath <em_models> -sys PL_2018 -data PL_2019_b3 -forceOutputInEuro
fi_run_euromod

*import EUROMOD RUN

// FI adaptation (2026-11-11, tiinasav): fi_em_import - EUROMOD's output with liwwh back in years (see fi_em_export.ado)
fi_em_import "${em_output}/${file_output}.txt"  //import data from txt file in output folder // FI adaptation (2026-09-28, tiinasav): forward slashes

/*drop individuals causing errors 
drop if idperson==1000200 //parts of yse do not sum up 0 <> 9666.6659
drop if idpesron==1000201 //parts of yse do not sum up 0 <> 9666.6659
drop if idperson==1000202 //parts of yse do not sum up 0 <> 9666.6659
drop if idperson==7925000120 //parts of yse do not sum up 1705.46648 <> 2131.8331
drop if idperson==7925000121 //parts of yse do not sum up 1705.46648 <> 2131.8331
*/

fi_save individuals_output_wage`i',replace // FI adaptation (2026-09-28, tiinasav): FUSE-safe fi_save

// FI adaptation (2026-10-15, tiinasav): no PL counterpart. 00A's
// ls_unemp_alt = 2 (user decisions 2026-10-15): the adjusted unemployment
// benefit (soviteltu) at part-time hours, which EUROMOD FI_2021 does not
// compute. The run above is the first one: fi_ls_unemp_level.ado saves
// each person's full monthly allowance at 0 hours from it, and
// fi_ls_unemp_adj.ado gives the part-time rows their adjusted months of
// receipt; EUROMOD then runs a second time and its output replaces the
// first one's. The elasticity runs reuse ub_level_wage`i'.
if ${ls_unemp_alt} == 2 {
    fi_ls_unemp_level, wagefile(individuals_wage`i') tempfile(temp_file) saving(ub_level_wage`i')
    use individuals_wage`i', clear
    quietly merge 1:1 idperson using temp_file, keepusing(temp_idorigperson2) assert(match) nogenerate
    fi_ls_unemp_adj using ub_level_wage`i'
    drop temp*
    sort idhh idperson
    // FI adaptation (2026-11-11, tiinasav): fi_em_export - the work history liwwh in months in the EUROMOD input (EUROMOD's unit), years stay in memory
    fi_em_export "${em_input}/${file_input}.txt", replace nolabel delim(tab)
    capture erase "${em_output}/${file_output}.txt"
    fi_run_euromod
    // FI adaptation (2026-11-11, tiinasav): fi_em_import - EUROMOD's output with liwwh back in years (see fi_em_export.ado)
    fi_em_import "${em_output}/${file_output}.txt"
    fi_save individuals_output_wage`i',replace
}

// FI adaptation (2026-09-30, tiinasav): no PL counterpart. The benefit
// and pension variables EUROMOD computes (the _s outputs), saved once
// (FI adaptation (2026-10-07, tiinasav): in the one pass of the method in use,
// $impmethod; previously wage1) for the benefit table of the 11B report: a b* or p* variable of
// the input data counts as computed by EUROMOD when its _s counterpart is
// in the output, otherwise as taken from the input data.
if `i' == ${impmethod} {
    capture ds b*_s p*_s
    local fi_simv "`r(varlist)'"
    local fi_ns : word count `fi_simv'
    preserve
        clear
        quietly set obs `=max(`fi_ns', 1)'
        gen str32 simvar = ""
        forvalues fi_k = 1/`fi_ns' {
            local fi_sv : word `fi_k' of `fi_simv'
            quietly replace simvar = "`fi_sv'" in `fi_k'
        }
        quietly drop if simvar == ""
        gen str40 em_system = "${policy_year}"
        gen str11 run_date = "`c(current_date)'"
        fi_save "${dir_reg_data}/diag_11_ls_benefit_sim_FI.dta", replace
    restore
}

}

log close
