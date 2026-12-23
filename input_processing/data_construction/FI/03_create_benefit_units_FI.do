/*******************************************************************************
* PROJECT:              SimPathsFI
* DO-FILE NAME:         03_create_benefit_units_FI.do
* DESCRIPTION:          Screens data and creates benefit units
********************************************************************************
* COUNTRY:              FI
* DATA:         	    EU-SILC panel dataset
* AUTHORS: 				Daria Popova, Ashley Burdett, Tiina Sävilammi
* LAST UPDATE:          December 2026 TS
********************************************************************************
* NOTES:				This do-file:
* 							1. Creates benefit units ensuring the
*							characteristics are consistent with the simulation
* 							assumptions.
*
* 							2. Identifies household to be dropped in the sample
* 							due to missing values.
*
* 							3. Creates benefit level homeownership variable.
*
* 						INPUT:  ${country}-SILC_pooled_all_obs_02.dta
* 								(person-level panel, output of 02_create_variables_FI.do)
*
* 						OUTPUT:
* 						  Data: $dir_data/${country}-SILC_pooled_all_obs_03.dta
* 						    Key variables created:
* 						    idbenefitunit — benefit unit id (head's idperson)
* 						    idbupartner   — benefit unit partner's idperson (-9 if none)
* 						    child/adult   — role classification (child = below
* 						                  age_becomes_responsible and not partnered;
* 						                  teenage parents recoded to adult)
* 						    partnered     — has a (recognised) partner dummy
* 						    orphan        — no mother/father id in dataset dummy
* 						    n_child/n_child_mother/n_child_father — count of this
* 						                  person's own dependent children
* 						    dnc/dnc02     — recomputed count of dependent children
* 						                  (0-age_max_dep_child / 0-2) actually present
* 						                  in the household, replacing the original
* 						                  pooled-panel dnc/dnc02 (kept as
* 						                  dncold/dnc02old, then dropped)
* 						    dhh_owned/dhh_owned_ind — home ownership, benefit-unit-
* 						                  wide vs individual (head-only) versions
* 						    flag_orphan/flag_orphan_drop/flag_child_parent/
* 						    flag_1partner/flag_adult_child_rel/flag_drop_obs/
* 						    flag_noadult_hh_merged —
* 						                  benefit-unit consistency/assumption flags
* 						                  (see 03B_benefitunit_summary_FI.do,
* 						                  Table 2, for a consolidated HTML view;
* 						                  flag_noadult_hh_merged marks a child whose
* 						                  idhh was reassigned to a parent's actual
* 						                  household - see the note where it's created)
*
* 						  Excel: $dir_work/flag_descriptives.xlsx  (sheet: ${country})
* 						    Counts and percentages for 5 of the 6 flags above
* 						    (flag_child_parent is computed but was never written to
* 						    Excel in the original PL code either - see
* 						    03B_benefitunit_summary_FI.do's own note on this).
*
* 						  Diagnostics (for 03B_benefitunit_summary_FI.do):
* 						    $dir_data/diag_bu_summary_by_year.dta,
* 						    $dir_data/diag_bu_flags.dta,
* 						    $dir_data/diag_bu_noadult_households.dta,
* 						    $dir_data/diag_bu_teen_parents.dta,
* 						    $dir_data/diag_bu_norphan_dist.dta,
* 						    $dir_data/diag_bu_orphan_unresolved.dta,
* 						    $dir_data/diag_bu_drop_reasons.dta,
* 						    $dir_data/diag_bu_dep_children.dta,
* 						    $dir_data/diag_bu_homeownership.dta
*
* 						-9 for missing values (idbupartner, idfather, idmother when
* 						not applicable).
* 						"idperson swv" uniquely identifies observations in the
* 						loaded dataset.
*
* 						FI adaptation (2026-07-28, tiinasav): copied from PL's
* 						identical original
* 						(input_processing/data_construction/PL/03_create_benefit_units_PL.do,
* 						renamed here to match this pipeline's _FI naming convention -
* 						see 00_master_data_set_construction_FI.do, which looks for
* 						03_create_benefit_units_${country}.do). Fixed the one
* 						confirmed functional bug for FI use (the putexcel calls
* 						below hardcoded sheet("PL") - now sheet("${country}"),
* 						matching the dynamic convention 02_create_variables_FI.do
* 						already uses). The manual idhh-correction block just below
* 						(~line 200) originally hardcoded specific Polish idperson/idhh
* 						values from PL's own EU-SILC extract, which never matched
* 						anything in FI's data - see the 2026-07-29 entry below for how
* 						this was resolved once a real FI run revealed FI's own
* 						analogous cases. This file is NOT yet wired into
* 						00_master_data_set_construction_FI.do (that do-call is
* 						still commented out there, consistent with 01B/02 also
* 						still being commented out pending staged, manually-verified
* 						rollout).
*
* 						FI adaptation (2026-07-29, tiinasav): further parametrisation
* 						pass. Moved the assumed 20-year orphan/parent age gap
* 						(orphan-to-benefit-unit assignment) to
* 						$age_gap_orphan_parent in 00A_master_conditions_FI.do
* 						(was a bare literal here); replaced a bare "18" with the
* 						existing $age_form_partnership global (teenage-partner
* 						age-up); replaced the hardcoded "forvalues i = 1/13" loop
* 						bound (orphan-to-benefit-unit lookback, sized to Poland's
* 						own max household size) with a bound computed from this
* 						run's own data, so it stays correct regardless of
* 						country/sample. Also persisted 5 more of this script's own console-only
* 						diagnostics as diag_*.dta files, each with a new
* 						03B_benefitunit_summary_FI.do table: the "no adults in
* 						household" idhh list that is literally the source of the
* 						PL corrections above (Table 3); teenage-parent
* 						reclassification counts (Table 4); the orphan-count
* 						distribution and final unresolved-orphan count
* 						(Table 5); and a per-reason breakdown of why
* 						observations get dropped for missing values, which
* 						flag_drop_obs previously only reported in aggregate
* 						(Table 6).
*
* 						FI adaptation (2026-07-29, tiinasav): replaced PL's
* 						hardcoded idperson/idhh/swv corrections (the "NOT YET
* 						ADAPTED" block noted above) with a general rule, now that
* 						a real FI run's Table 3 (03B) revealed FI's own ~33 cases
* 						(2005-2024) - each a single 16-17-year-old alone under
* 						their own idhh, a known Finnish pattern of teens living
* 						away from home before turning 18. Each is now merged into
* 						idmother's (or failing that idfather's) own idhh that
* 						year automatically, via a lookup keyed on idperson+swv -
* 						no hardcoded id list required. See flag_noadult_hh_merged
* 						where it's created, and 03B Table 3's highlighted note.
* 						Also added sex(es) to Table 3 and renamed its "N members"
* 						column to "Household size" for readability.
*
* TO DO:
*******************************************************************************/

/* ============================================================
   REQUIRED GLOBALS CHECK
   ============================================================ */
* FI adaptation (2026-07-29, tiinasav): a real FI run hit "if not found
* r(111)" ~500 lines into this script - root cause: $age_gap_orphan_parent
* (added to 00A_master_conditions_FI.do) was undefined in that Stata
* session, because 03 was run directly without re-running
* 00A_master_conditions_FI.do (or the full 00_master_data_set_construction_FI.do)
* afterwards. An undefined global silently substitutes to an empty string in
* Stata, turning "dag_orphan`i' + ${age_gap_orphan_parent} if ..." into
* "dag_orphan`i' +  if ..." - a "+" with nothing after it before "if", which
* Stata tries to parse "if" itself as a variable name, producing exactly
* that cryptic error hundreds of lines from the actual cause. Checked
* explicitly here instead, so a missing global fails immediately with a
* clear message naming the culprit.
* FI adaptation (2026-09-25, tiinasav): start time of this script, for the run time
* shown in 03B_benefitunit_summary_FI.do's report (computed right before that call).
global rt_start_dc03 = clock("`c(current_date)' `c(current_time)'", "DMYhms")
local missing_globals ""
// FI adaptation (2026-12-21, tiinasav): dir_do added (dc_check_rows_FI.do).
foreach g in country dir_data dir_work dir_do age_becomes_responsible ///
	age_leave_parental_home age_form_partnership age_becomes_semi_responsible ///
	age_max_dep_child age_gap_orphan_parent {
	if "${`g'}" == "" local missing_globals "`missing_globals' `g'"
}

if `"`missing_globals'"' != "" {
	display as error "ERROR: the following required global(s) are not set:`missing_globals'"
	display as error "Run 00_master_data_set_construction_FI.do first (or at least 00A_master_conditions_FI.do, in this same Stata session) before running this file - a global added there after this session's 00A was last run will not be picked up automatically."
	exit 198
}

cap log close
// FI adaptation (2026-08-31, tiinasav): enabled at the user's request - see
// 02_create_variables_FI.do's identical fix for the full rationale.
cap mkdir "$dir_log"
capture log using "$dir_log/03_drop_hholds_create_benefit_units.log", replace
if _rc != 0 {
	shell rm "$dir_log/03_drop_hholds_create_benefit_units.log"
	log using "$dir_log/03_drop_hholds_create_benefit_units.log", replace
}

use "$dir_data/${country}-SILC_pooled_all_obs_02.dta", clear 

fre swv 

/********************* SPLIT HOUSEHOLD INTO BENEFIT UNITS *********************/

/*
RULES AND ASSUMPTIONS:

1. Each HH can contain: Responsible Male and/or Responsible Female, Children, 
Other members. In the simulation everyone starts as "Other member" and is 
assigned one of the roles in the HH.

	1.1. Responsible male and female create a partnership couple leading the HH.
	Any additional couple creates new HH. A couple with / composed of people 
	under the age to leave home (18) will still live together and set up a new 
	HH. Underage (<18) parents will be considered adults. 
		 
		 1.1.1. Children should follow the mother if she's moving to a new HH. 
		 
	1.2. After the above there should be only singles left in addition to the 
	leading couple. If they are above 18, they will leave and set up their own 
	HH. 
	
	1.3. After the above there should only be children left in addition to the 
	original HH. Children will live with mother if defined in the data, 
	otherwise with father. If neither exists, they will be considered as orphans 
	
	1.4. Orphans are assigned a woman or a man from the household in which they 
	live as a parent (defined by age difference being closest to a desired 
	target).  
*/

* Recode same sex couples as singles
replace idpartner = -9 if (ssscp == 1)
replace dcpst = 2 if (ssscp == 1)

foreach vv in dgnsp dagsp dehsp_c3 dhesp lessp_c3 lessp_c4 {
	
	replace `vv' = -9 if (ssscp == 1)
	
}
replace ssscp = 0 if idpartner == -9   
//fre ssscp

* Adult is defined as 18 or over, or if married, or has their own kids 
// DP: last condition added to avoid splitting kids from their teenager parents 
gen child = dag < ${age_becomes_responsible} & dcpst != 1   

* Count number of dep children of each person 
* For mother 
count
preserve
sort swv idhh idperson

* FI adaptation (2026-07-28, tiinasav): delete before every (re)save here -
* same write-protection workaround used throughout 02_create_variables_FI.do
* (a leftover read-only motherinfo.dta from an earlier run otherwise makes
* `save ..., replace` fail with "file ... is read-only; cannot be modified
* or erased", even with replace specified - replace only overwrites
* CONTENT, not the file's own permission bits).
capture quietly save "$dir_data/motherinfo.dta", replace
if _rc != 0 {
	shell rm "$dir_data/motherinfo.dta"
	quietly save "$dir_data/motherinfo.dta", replace
}

keep swv idhh idmother child
rename idmother idperson
bysort swv idperson: egen int n_child_mother = total(child)
	//number of dependent children who have this idmother

duplicates drop swv idperson, force
drop child

capture quietly save "$dir_data/motherinfo.dta", replace
if _rc != 0 {
	shell rm "$dir_data/motherinfo.dta"
	quietly save "$dir_data/motherinfo.dta", replace
}
restore
	
sort swv idhh idperson
merge m:1 swv idhh idperson using "$dir_data/motherinfo.dta"
fre _merge 

drop if _merge == 2 
drop _merge
count 
recode n_child_mother (. = 0)
    
* For father
count
preserve
sort swv idhh idperson

* FI adaptation (2026-07-28, tiinasav): same write-protection workaround as
* motherinfo.dta above.
capture quietly save "$dir_data/fatherinfo.dta", replace
if _rc != 0 {
	shell rm "$dir_data/fatherinfo.dta"
	quietly save "$dir_data/fatherinfo.dta", replace
}

keep swv idhh idfather child
rename idfather idperson
bysort swv idperson: egen int n_child_father = total(child)
	//number of dependent children who have this idfather

duplicates drop swv idperson, force
drop child

capture quietly save "$dir_data/fatherinfo.dta", replace
if _rc != 0 {
	shell rm "$dir_data/fatherinfo.dta"
	quietly save "$dir_data/fatherinfo.dta", replace
}
restore
	
sort swv idhh idperson
merge m:1 swv idhh idperson using "$dir_data/fatherinfo.dta"
fre _merge 

drop if _merge == 2 
drop _merge
count 
recode n_child_father (. = 0)
	
gen n_child = n_child_mother + n_child_father 
/*
n of kids this individual has ==> no double count because father's kids will 
be in their line while mothers kids will be in their line 
*/
	
sum n_child_mother if n_child_mother > 0 
sum n_child_father if n_child_father > 0 
sum n_child if n_child > 0 
	
order swv idhh idperson idpartner idmother idfather dag n_child, last 

count if child == 1 & n_child > 0 // 14 obs who are kids but have their own kids
* FI adaptation (2026-07-29, tiinasav): captured for
* diag_bu_teen_parents.dta / 03B Table 4 - see the matching capture further
* down (childhead) for where this is saved.
local n_teen_own_child = r(N)
replace child = 0 if n_child > 0  // convert teenage parents into adults

gen adult = 1 - child 

sum child adult // 82% adults 
tab adult child, col

gen partnered = (idpartner > 0) 

tab child partnered 

* Check if there are hhlds without adult(s)
assert child == 1 - adult 
cap drop num_adults  

bys swv idhh: egen num_adults = total(adult)

fre num_adults // 11 households don't contain any adults

fre idhh if num_adults == 0 
/*.
--------------------------------------------------------------------
                       |      Freq.    Percent      Valid       Cum.
-----------------------+--------------------------------------------
Valid   120131607501   |          1       8.33       8.33       8.33
        220142378001   |          1       8.33       8.33      16.67
        220142482401   |          1       8.33       8.33      25.00
        320117060501   |          1       8.33       8.33      33.33
        320117065902   |          1       8.33       8.33      41.67
        320117468301   |          1       8.33       8.33      50.00
        320153025101   |          1       8.33       8.33      58.33
        420128104401   |          1       8.33       8.33      66.67
        12022118890201 |          1       8.33       8.33      75.00
        12022120440001 |          1       8.33       8.33      83.33
        22023263590000 |          1       8.33       8.33      91.67
        32020742660001 |          1       8.33       8.33     100.00
        Total          |         12     100.00     100.00
--------------------------------------------------------------------
*/

* FI adaptation (2026-07-29, tiinasav): the "fre idhh if num_adults == 0"
* diagnostic just above is exactly the source of the PL-specific idhh
* corrections below - each idhh it lists was manually cross-checked against
* the raw data by the original PL author and given its own hardcoded fix.
* Persisted here (rather than only ever appearing in the Stata console) so
* 03B_benefitunit_summary_FI.do can show it as a table - this is how a real
* FI run would reveal whether FI's data has its own analogous cases needing
* the same kind of manual correction.
preserve
	keep if num_adults == 0
	gen byte one = 1
	bysort swv idhh: egen n_members = total(one)
	bysort swv idhh: egen min_age   = min(dag)
	bysort swv idhh: egen max_age   = max(dag)

	* FI adaptation (2026-07-29, tiinasav): sex composition, added at the
	* user's request after reviewing this table's actual contents - every
	* row turned out to be a single 16-17-year-old (n_members always 1),
	* not couples/roommates as first suspected, so this shows sex directly
	* instead of requiring a separate manual lookup to check.
	gen str1 sex_i = cond(dgn == 1, "M", "F")
	sort swv idhh idperson
	by swv idhh: gen str40 sexes = sex_i if _n == 1
	by swv idhh: replace sexes = sexes[_n-1] + ", " + sex_i if _n > 1
	by swv idhh: replace sexes = sexes[_N]

	bysort swv idhh: keep if _n == 1
	keep swv idhh n_members sexes min_age max_age
	sort swv idhh
	capture quietly save "$dir_data/diag_bu_noadult_households.dta", replace
	if _rc != 0 {
		shell rm "$dir_data/diag_bu_noadult_households.dta"
		quietly save "$dir_data/diag_bu_noadult_households.dta", replace
	}
restore

/*
In PL's original data this was due to errors in idhh ==> a handful of kids
had a different idhh from their mother's/father's ==> PL corrected this
manually, hardcoding 12 idperson/idhh/swv replacements to put each child back
in their parent's (mother's) home.
*/
* FI adaptation (2026-07-29, tiinasav): replaced PL's hardcoded idperson/idhh
* corrections (12 lines, specific to Poland's own EU-SILC extract, which
* never matched anything in FI's data) with a general rule for FI's own
* analogous cases. Table 3 in 03B_benefitunit_summary_FI.do showed FI has
* ~33 such cases (2005-2024) - unlike PL's, every single one is exactly one
* 16-17-year-old alone under their own idhh (n_members always 1), a known
* Finnish pattern of teens living away from the family home (e.g. for upper
* secondary school in another town) before turning 18, not a data-entry
* error as such. Decision (2026-07-29, discussed with tiinasav): same
* principle as PL - merge the child into their parent's actual household -
* but computed generally instead of hardcoding each idperson/idhh/swv: look
* up idmother's (or, failing that, idfather's) own idhh in the SAME swv, and
* reassign the child's idhh to match. If neither parent has their own row
* that year (truly no trace of them in the data), idhh is left as-is and
* the child falls through to the orphan-assignment logic further below,
* same as any other child with an untraceable parent.
gen flag_noadult_hh_merged = (num_adults == 0)
// FI adaptation (2026-12-21, tiinasav): a person with unknown age (dag ==
// -9) is not moved. "child" above counts dag == -9 as a child (-9 is below
// the age limit), so such a person alone made num_adults == 0. Moved into a
// parent's household, the person's dag == -9 then made dropHH (by swv idhh)
// drop the parent's whole household as well. Left in place, only the
// person's own household is dropped, as for any other row with dag == -9.
replace flag_noadult_hh_merged = 0 if dag == -9
lab var flag_noadult_hh_merged ///
	"FLAG: idhh reassigned - household/year had no adults present, merged into a parent's actual household (see 03B Table 3 for the list before this run)"

quietly count if flag_noadult_hh_merged == 1
local n_noadult_flagged = r(N)

preserve
	keep idperson swv idhh
	rename idperson idmother
	rename idhh idhh_mother
	duplicates drop idmother swv, force
	tempfile mother_idhh_lookup
	save `mother_idhh_lookup'
restore

preserve
	keep idperson swv idhh
	rename idperson idfather
	rename idhh idhh_father
	duplicates drop idfather swv, force
	tempfile father_idhh_lookup
	save `father_idhh_lookup'
restore

merge m:1 idmother swv using `mother_idhh_lookup', keep(master match) nogen
merge m:1 idfather swv using `father_idhh_lookup', keep(master match) nogen

quietly count if flag_noadult_hh_merged == 1 & (idhh_mother < . | idhh_father < .)
local n_noadult_merged = r(N)
display "Merging `n_noadult_merged' of `n_noadult_flagged' flagged observation(s) into a parent's actual household (num_adults == 0 households/years - see 03B Table 3); the rest have no traceable parent this year and fall through to the orphan-assignment logic below"

replace idhh = idhh_mother if flag_noadult_hh_merged == 1 & idhh_mother < .
replace idhh = idhh_father if flag_noadult_hh_merged == 1 & idhh_mother >= . & idhh_father < .

drop idhh_mother idhh_father

* Set benefit units
cap gen long idbenefitunit = .
cap gen long idbupartner = .

format idbenefitunit %19.0g
format idbupartner %19.0g

** Populate benefit units 
* Assign first couples 
/*
Logic of code here is to populate all in the hh and remove if not not in the 
same benefit unit. 
*/ 
order swv idhh idbenefitunit idbupartner idperson idpartner idmother ///
	idfather dag n_child partnered
	
gsort swv idhh -partnered -dag idperson 
/*
Sort hh members in descending order by partnership status and then age 
(this ensures that partnered adults go first) 
*/

bys swv idhh: replace idbenefitunit = idperson[1] 
	//oldest person becomes head of first benefit unit 

bys swv idhh: replace idbupartner = idpartner[1] 
	//partner of oldest person becomes first benefit unit partner 

replace idbupartner = . if idbupartner == -9

* Remove those who do not belong to first benefit unit  
* Adults 
replace idbupartner = . if (adult == 1 & idperson != idbenefitunit & ///
	idpartner != idbenefitunit) 
	//remove partner id for other adults in hh who are not head or partner 

replace idbenefitunit = . if (adult == 1 & idperson != idbenefitunit & ///
	idpartner != idbenefitunit) 
	//remove bu id or other adults in hh who are not head or partner 

* Children
replace idbupartner = . if (child == 1 & idfather != idbenefitunit & ///
	idmother != idbenefitunit & ((idfather != idbupartner & ///
	idmother != idbupartner) | idbupartner < 0)) 
	//remove partner id for kids that are not head's or partner's

replace idbenefitunit = . if (child == 1 & idfather != idbenefitunit & ///
	idmother != idbenefitunit & ((idfather != idbupartner & ///
	idmother != idbupartner) & idbupartner > 0)) 
	//remove bu id for kids that are not head's or partner's

//count if idhh == idhh[_n-1] & partnered == 0 & partner[_n-1] == 1 & ///
//	idbenefitunit[_n-1] == . 

* Assign single adults iving with parents to their own ben unit 
/* 
Their children are assigned to them later.
*/	

replace idbenefitunit = idperson if (missing(idbenefitunit) & adult == 1 & ///
	(missing(idpartner) | idpartner < 0)) 	
				
/* 
Create new ben unit for adults in hh who are partnered but not in the first 
ben unit 
*/
// Loop over number of couples in a hh that constitute an additional ben unit 
forvalues i = 1/3 {
		
	gsort swv idhh partnered idbenefitunit -dag idperson 
		/* 
		Sort so those without a partner go before those with and partnered
		individual who have been assigned a ben unit come before those who 
		haven't. Have children adn sinlge adults before the partnered so that 
		they are not impacted by the fill down. 
		*/
			
	* Create next benefit unit id 		
	bys swv idhh: replace idbenefitunit = idperson if ///
		(missing(idbenefitunit) & adult == 1 & partnered == 1 & ///
		!missing(idbenefitunit[_n-1]) & !missing(idbupartner[_n-1]))
		
	* Assign ben unit partner id 
	replace idbupartner = idpartner if (missing(idbupartner) & ///
		idbenefitunit == idperson & !missing(idpartner) & idpartner > 0)  

	* Fill down idbu to the rest of the unassigned couples in the hh 
	replace idbenefitunit = idbenefitunit[_n-1] if idhh == idhh[_n-1] & ///
		swv == swv[_n-1] & idbenefitunit == .  & partnered == 1 
	
	* Only keep benefit unit id for the partner 
	replace idbenefitunit = . if idbenefitunit != idpartner & ///
		idbupartner == . & partnered == 1 	
	
	* Assign ben unit partner id to the partner 
	replace idbupartner = idperson if idbenefitunit != . & ///
		idbupartner == . & partnered == 1 
	
} 

* Done? Any unassigned couples? 
count if adult == 1 & idbenefitunit == . & partnered == 1  
	// 0 partnered adults still have no benefit unit
recode idbupartner (. = -9) 

* Check if all adults are assigned to ben units 
count  if adult == 1 & idbenefitunit == .  // 0 
assert idbenefitunit != . if adult == 1 

gsort swv idhh -partnered idbenefitunit -dag idperson 

** Assign remaining children to benefit units
* Assign children to their mothers' benefit unit (where they are head or prtnr) 
gen count = 1 
bysort swv idhh: gen ttl_hh = sum(count)
replace ttl_hh = . if idbenefitunit == . 

gsort swv idhh -partnered idbenefitunit -dag idperson 

sum ttl_hh 
local max_n_bu = r(max)

forvalues i = 1/`max_n_bu' {
	
	replace idbenefitunit = idbenefitunit[_n-`i'] if idmother > 0 & ///
		missing(idbenefitunit) & child == 1 & ///
		(idmother == idbenefitunit[_n-`i'] | idmother == idbupartner[_n-`i'])
		
	replace idbupartner = idbupartner[_n-`i'] if idmother > 0 & ///
		idbupartner == -9 & child == 1 & ///
		(idmother == idbenefitunit[_n-`i'] | idmother == idbupartner[_n-`i'])	
	
} 

* Assign remaining kids to their father's ben unit 
forvalues i = 1/`max_n_bu' {
	
	replace idbenefitunit = idbenefitunit[_n-`i'] if idfather > 0 & ///
		missing(idbenefitunit) & child == 1 & ///
		(idfather == idbenefitunit[_n-`i'] | idfather == idbupartner[_n-`i']) 
		
	replace idbupartner = idbupartner[_n-`i'] if idfather > 0 & ///
		idbupartner == -9 & child == 1 & ///
		(idfather == idbenefitunit[_n-`i'] | idfather == idbupartner[_n-`i'])	
	
} 

drop ttl_hh count 

gsort swv idhh -partnered idbenefitunit -dag idperson 

* Check if all kids are assigned 
count if child == 1 & idbenefitunit == . //1 ,703 kids are still not assigned 

cap gen orphan = (idfather < 0 & idmother < 0 & child == 1)
fre orphan if idbenefitunit == . // 1,703
/*
=> all remaining are orphans i.e. don't have any information in the dataset 
about the mother or the father. 
*/

gen flag_orphan = (orphan == 1)
lab var flag_orphan ///
	"FLAG: Number of children in dataset that don't report mother or father id"

cap drop n_orphan
bys stm idhh: egen n_orphan = sum(orphan)  
fre n_orphan	
/* 
-----------------------------------------------------------
              |      Freq.    Percent      Valid       Cum.
--------------+--------------------------------------------
Valid   0     |     541036      98.88      98.88      98.88
        1     |       4259       0.78       0.78      99.66
        2     |       1343       0.25       0.25      99.90
        3     |        299       0.05       0.05      99.96
        4     |         75       0.01       0.01      99.97
        5     |        104       0.02       0.02      99.99
        6     |         10       0.00       0.00      99.99
        8     |         22       0.00       0.00     100.00
        9     |         13       0.00       0.00     100.00
        Total |     547161     100.00     100.00
-----------------------------------------------------------

*/

* FI adaptation (2026-07-29, tiinasav): persists the "fre n_orphan"
* distribution above (person-year rows by number of orphans - children with
* no reported mother/father id - in their household) for
* 03B_benefitunit_summary_FI.do's Table 5, instead of leaving it only as a
* static comment block here.
preserve
	contract n_orphan, freq(n_rows)
	egen long n_rows_total = total(n_rows)
	gen double pct_rows = n_rows / n_rows_total * 100
	drop n_rows_total
	sort n_orphan
	capture quietly save "$dir_data/diag_bu_norphan_dist.dta", replace
	if _rc != 0 {
		shell rm "$dir_data/diag_bu_norphan_dist.dta"
		quietly save "$dir_data/diag_bu_norphan_dist.dta", replace
	}
restore

order stm idhh idperson idpartner idfather idmother dag dgn adult orphan ///
	n_orphan 

/*
Assign orphans to adults in hh according that are most likely to be the parent 
by age. Assume an age difference of twenty years. 

Note: Could add an additional condition imposing a min age at which the 
theoretical birth is allowed to have taken place to to avoid theretical births 
happening too young. May have some cases in which the orphn is assigned to 
someone in their late teens/early twenties instead of their parents. 
*/	
	
* Create variables storing ages for all orphans in hh 
preserve 

keep if n_orphan > 0 
keep stm idhh idperson idpartner idfather idmother dag dgn adult orphan n_orphan
keep if orphan == 1

bys stm idhh: gen orphan_number = _n if orphan == 1  

sum n_orphan
local max_orphan = r(max)

// Loop over each orphan in hh and create corresponding age variables
forvalues i = 1/`max_orphan' {
	
	bys stm idhh: egen temp_dag_orphan`i' = sum(dag) if orphan_number == `i'  
	bys stm idhh: egen dag_orphan`i' = sum(temp_dag_orphan`i')
	drop temp_dag_orphan`i'
	
}

* FI adaptation (2026-07-28, tiinasav): same write-protection workaround as
* motherinfo.dta/fatherinfo.dta above.
capture quietly save "$dir_data/orphans.dta", replace
if _rc != 0 {
	shell rm "$dir_data/orphans.dta"
	quietly save "$dir_data/orphans.dta", replace
}

restore

count 

* Add info on orphan's age to the main dataset 
merge 1:1 stm idhh idperson using "$dir_data/orphans.dta",	///
	keepusing(dag_orphan* orphan_number)

keep if _merge == 1 | _merge == 3 

drop _merge 

count 

sum n_orphan
local max_orphan = r(max)

// Loop over the number of orphans in hh
forvalues i = 1/`max_orphan' {

	* Create age difference between them and each adult in the hh
	* FI adaptation (2026-07-29, tiinasav): assumed parent-child age gap moved
	* to $age_gap_orphan_parent in 00A_master_conditions_FI.do (was a bare
	* "20" literal here).
	gen temp_target_age`i' = dag_orphan`i' + ${age_gap_orphan_parent} if dag_orphan`i' > 0
	bys stm idhh: egen target_age`i' = mean(temp_target_age`i')
	gen agediff`i' = abs(dag - target_age`i') if adult == 1	
	
	* Select new parent for each orphan who's age is closest to target age
	sort stm idhh agediff`i' idperson 
	by stm idhh: gen newparent`i' = _n 
	by stm idhh: replace newparent`i' = 0 if _n > 1 
	replace newparent`i' = . if n_orphan == 0

	//drop dag_orphan`i' temp_target_age`i' target_age`i' agediff`i'

	* Assign this parent's idperson as orphan's idmother or idfather 
	cap drop temp_idmother_orphan`i' 
	gen double temp_idmother_orphan`i' = idperson if newparent`i' == 1 & ///
		dgn == 0
	bys stm idhh: egen idmother_orphan`i' = max(temp_idmother_orphan`i')
	format idmother_orphan`i' %19.0g
	replace idmother_orphan`i' = 0 if orphan == 0 
	//drop temp_idmother_orphan`i'

	cap drop temp_idfather_orphan`i'
	gen double temp_idfather_orphan`i' = idperson if newparent`i' == 1 & ///
		dgn == 1
	bys stm idhh: egen idfather_orphan`i' = max(temp_idfather_orphan`i')
	format idfather_orphan`i' %19.0g
	replace idfather_orphan`i' = 0 if orphan == 0 
	//drop temp_idfather_orphan`i' 

}

* Create newidmother for orphans  
cap gen newidmother = .
cap gen newidfather = .

// Loop over the number of orphan in a hh 
forvalues i = 1/`max_orphan' {
	
	replace newidmother = idmother_orphan`i' if orphan_number == `i'
	replace newidfather = idfather_orphan`i' if orphan_number == `i'
	
}

format newidmother %19.0g
format newidfather %19.0g

* Replace idmother/idfather of former orphans 
replace idmother = newidmother if orphan == 1 
replace idfather = newidfather if orphan == 1 

drop newparent* idmother_orphan* idfather_orphan*

* Assign orphans to their new mother's ben unit (they are heads or partners)
gsort swv idhh -dag -partnered -idperson

* FI adaptation (2026-07-29, tiinasav): the loop bound below used to be a
* hardcoded "1/13" (both this loop and the father one just after it) -
* evidently sized to Poland's own max household-member count. Nothing
* guarantees Finland's household sizes stay under that bound, and a too-small
* bound would silently fail to look far enough back within a household to
* find an orphan's new parent. Computed directly from this run's own data
* instead, so it is always correct for whatever country/sample is loaded.
cap drop hhsize_tmp
bys swv idhh: gen hhsize_tmp = _N
sum hhsize_tmp
local max_hhsize = r(max)
drop hhsize_tmp

forvalues i = 1/`max_hhsize' {

	replace idbenefitunit = idbenefitunit[_n-`i'] if idmother > 0 & ///
		missing(idbenefitunit) & orphan == 1 & ///
		(idmother == idbenefitunit[_n-`i'] | idmother == idbupartner[_n-`i'])

}

* If some orphans are still not assigned - assign them to father's ben unit
forvalues i = 1/`max_hhsize' {

	replace idbenefitunit = idbenefitunit[_n-`i'] if idfather > 0 & ///
		missing(idbenefitunit) & orphan == 1 & ///
		(idfather == idbenefitunit[_n-`i'] | idfather == idbupartner[_n-`i'])

}

* Fill in benefit unit partner info for previous orphans
bys stm idhh idbenefitunit (idperson): egen temp_idbupartner = max(idbupartner) 
fre temp_idbupartner if orphan == 1 
replace idbupartner = temp_idbupartner if orphan == 1 
	
* Assign them a second parent if first parent partnered
replace idfather = idbenefitunit if idmother == idbupartner & orphan == 1 
replace idfather = idbupartner if idmother == idbenefitunit & orphan == 1 

replace idfather = -9 if idfather == . 
replace idmother = -9 if idmother == . 

** Run checks 
* Any remaining orphans?
count if idbenefitunit == . // 2 obs
count if child == 1 & idbenefitunit == . // 2 obs
count if child == 1 & idbenefitunit == . & orphan == 1 // 2 orphan obs
* FI adaptation (2026-07-29, tiinasav): captured for 03B Table 5 - orphans
* that still could not be matched to any parent (by household + age
* proximity) even after the reassignment logic above, and so get dropped
* from the sample just below ("Drop remaining unassigned children").
local n_orphan_unresolved = r(N)
preserve
	clear
	set obs 1
	gen long n_orphan_unresolved = `n_orphan_unresolved'
	capture quietly save "$dir_data/diag_bu_orphan_unresolved.dta", replace
	if _rc != 0 {
		shell rm "$dir_data/diag_bu_orphan_unresolved.dta"
		quietly save "$dir_data/diag_bu_orphan_unresolved.dta", replace
	}
restore

fre adult child orphan dag if idbenefitunit == .
fre idperson if orphan == 1 & missing(idbenefitunit) 
fre idhh if orphan == 1 & missing(idbenefitunit) 


* Drop remaining unassigned children 
drop if orphan == 1 & idbenefitunit == . 

/* Alternatively could make the eldest an adult? */
/*
* Recode the first child in be nunit as adult
bys swv idhh: replace child = 0 if child == 1 & idperson == idperson[1] & ///
	orphan == 1 & num_adults == 0  
bys swv idhh: replace adult = 1 if idperson == idperson[1] & orphan == 1 & ///
	num_adults == 0 
*/

* Check if everyone is assigned to ben units 
count if idbenefitunit == .  // 0 obs unassigned
assert idbenefitunit != . 

* Check that everyone in ben unit has the same benunit partner id assigned 
//AB: idbupartner added as a secondary sorting variable to ensure replicability   
assert idbupartner != . 

replace idbupartner = . if idbupartner == -9
bys swv idbenefitunit (idbupartner): replace idbupartner = idbupartner[1] if ///
	idbupartner != idbupartner[1] //0 changes

replace idbupartner = -9 if idbupartner == .
assert idbupartner != idbenefitunit


/*************************** DROPPING BENEFIT UNITS ***************************/
/*
Remaining to benefit units necessary to make consistent with simluation 
	assumptions: 

Can only leave the parental home at 18. Therefore )nly adults (18+) can be head 
of a benefit unit: 
	- Remains some children without idenitifed parents. 
		=> Remove from sample 
	- Currently teenage mothers who live with their parents are in the sample 
		and head of their own benefit unit. 
		=> Assign the young child to the 
		grandparents effectively making the mother and child siblings. 
		
Only adults can form partnerships
	- There are some partnerships that involve individuals <18.
		=> Convert the underage teenager into an 18 yo. 
		
Partnerships require two indiviudals 
	- There are some non-reciprocated partnerships. 
		=> Remove the ben unit of the individuals that say their in an 
		unrecognized partnership. 
*/

* Check for benefit units with multiple adults of same sex
gen adultMan = adult * (dgn == 1)
gen adultWoman = adult * (dgn == 0)

gsort swv idbenefitunit

bys swv idbenefitunit: egen sumMen = sum(adultMan)
bys swv idbenefitunit: egen sumWomen = sum(adultWoman)
tab swv sumMen
tab swv sumWomen

* FI adaptation (2026-12-21, tiinasav): list the benefit units that break the
* check below before it stops the run. No PL counterpart. A real run stopped
* here on 2026-12-21 on a 2013 benefit unit with two adult women (entry 1026).
quietly count if sumMen >= 2 | sumWomen >= 2
if r(N) > 0 {
	list swv idhh idbenefitunit idperson idpartner idmother idfather dgn dag ///
		adult if sumMen >= 2 | sumWomen >= 2, sepby(swv idbenefitunit) noobs
}
assert sumMen < 2 & sumWomen < 2

* Check for duplicates in terms of swv and idperson
duplicates report swv idperson 
duplicates report stm idperson // no cases 

sort swv idbenefitunit idperson 


* Idenitfy benefit units to drop due to benefit unit inconsistencies

cap gen dropObs = . 

* Child (<18) living without a parent 
/*
Age <age that can leave the parental home and do not have an adult in the 
benefit unit 
	==> Drop orphans from sample 
*/
gen orphan_check = 1 if (idfather < 0 & idmother < 0) & ///
	(dag > 0 & dag < ${age_leave_parental_home}) 
	
gen flag_orphan_drop = (orphan_check == 1)

lab var flag_orphan_drop "FLAG: Number of orphan obs unassigned to adult"	
	
fre dag if orphan_check == 1 

replace dropObs = 1 if orphan_check == 1 

drop orphan_check 


* Teenage parent (<18) living with parents 
/* 
Above assumed head own benefit unit if a parent. Therefore teenage mothers (<18)
who with live in thier parents home are included in the sample as the head of 
a benefit unit with their child even though they are a chid themselves. 
	==> Assign the new child to their grandparents (idmother & idfather) thus 
	effectively treat the teenage mum and their child as siblings in the code. 
	
*/     
bys swv idbenefitunit: gen childhead = (idperson == idbenefitunit & ///
	dag < ${age_becomes_responsible})
	
fre childhead // 29 obs

gen flag_child_parent = (childhead == 1)

lab var flag_child_parent "FLAG: Child parent"

* FI adaptation (2026-07-29, tiinasav): consolidates this and the
* n_teen_own_child count captured earlier (right before "convert teenage
* parents into adults") into diag_bu_teen_parents.dta, for
* 03B_benefitunit_summary_FI.do's Table 4 - these two counts were
* previously only ever visible as inline "// N obs" comments in this file,
* never surfaced in an HTML report.
quietly count if childhead == 1
local n_childhead = r(N)

preserve
	clear
	set obs 2
	gen str100 metric_desc = ""
	gen long n = .
	replace metric_desc = "Children (<${age_becomes_responsible}) with their own dependent child(ren) - reclassified as adults" in 1
	replace n           = `n_teen_own_child' in 1
	replace metric_desc = "Teenage (<${age_becomes_responsible}) heads of their own benefit unit with a child - reassigned to grandparents" in 2
	replace n           = `n_childhead' in 2
	capture quietly save "$dir_data/diag_bu_teen_parents.dta", replace
	if _rc != 0 {
		shell rm "$dir_data/diag_bu_teen_parents.dta"
		quietly save "$dir_data/diag_bu_teen_parents.dta", replace
	}
restore

bys swv idbenefitunit: egen childhead_bu = max(childhead) 

gen x = (childhead == 1)

replace x = 1 if x[_n-1] == 1 & idperson == idperson[_n-1] 

sort idperson swv 

count if x == 1 & idhh != idhh[_n-1] & idperson == idperson[_n-1]
// no teenage mothers observed leaving their parental home

* Make the grandparents the parents 
* Select the household in the relevant year 
gen childhead_hh = (childhead == 1)
bysort idhh swv (childhead_hh): replace childhead_hh = childhead_hh[_N] 

sort idperson swv 

* Replace benefit unit id
* Select relevant individual ids
gen idchildhead = 0 
gen idnewmum = 0 
gen idnewdad = 0 

replace idchildhead = idperson if childhead == 1 
replace idnewmum = idmother if childhead == 1 
replace idnewdad = idfather if childhead == 1 

* Populate across the household 
bysort idhh swv (idchildhead): replace idchildhead = idchildhead[_N]
bysort idhh swv (idnewmum): replace idnewmum = idnewmum[_N]
bysort idhh swv (idnewdad): replace idnewdad = idnewdad[_N]

* Select relevant new benefit id
gen idnewbu = 0 

replace idnewbu = idbenefitunit if childhead_hh == 1 & idperson == idnewmum

bysort idhh swv (idnewbu): replace idnewbu = idnewbu[_N]

format idchildhead %18.0g
format idnewmum %18.0g
format idnewdad %18.0g
format idnewbu %18.0g

gen agenewchild = -9 
replace agenewchild = dag if idmother == idchildhead & childhead == 1 
bysort idhh swv (agenewchild): replace agenewchild = agenewchild[_N]

sort idperson swv 

replace adult = 0 if idperson == idchildhead
replace child = 1 if idperson == idchildhead

* Change benefit unit id for teen mum and their child
replace idbenefitunit = idnewbu if childhead == 1 
replace idbenefitunit = idnewbu if childhead_hh == 1 & idmother == idchildhead
replace idbenefitunit = idnewbu if childhead_hh == 1 & idfather == idchildhead

* Change parent ids for teen mum and their child
replace idfather = idnewdad if childhead_hh == 1 & idfather == idchildhead
replace idmother = idnewmum if childhead_hh == 1 & idmother == idchildhead
 
* Tidy up 
drop x childhead childhead_bu childhead_hh idchildhead idnewmum idnewdad idnewbu
 
 
* Inconsistency with partnership status 
 
* Reports being partnered but one adult in ben unit
/*
Descrepancy about whether in a partnership or not, one partner doesn't report. 
	==> Make the partner reporting the relationship single to preserve 
	benefit unit strucutres
	
	Altetnatively could just delete these individuals and their benefit units 
	
NOTE: Don't update the idmother/idfather information to -9 of the non-resident 	
parent. 
*/
bys stm idbenefitunit : egen num_adult = sum(adult)

gen partner1 = (num_adult == 1 & dcpst == 1 & adult == 1) 

bys stm idbenefitunit : egen partner1_bu = max(partner1)

fre partner1 // 168 obs 
fre partner1_bu // 225 obs 

gen flag_1partner = (partner1_bu)

lab var flag_1partner ///
	"FLAG: Number of benefit unit obervations adjusted to single because individual reports being  in a partnership but partner does not recognise"

* Update partnership related variables
xtset idperson swv 
sort idperson swv

replace dcpst = 2 if partner1 == 1

replace idpartner = -9 if partner1 == 1

replace dcpen = -9 if l.dcpst != 2 & partner1 == 1 
replace dcpen = 0 if l.dcpst == 2 & partner1 == 1 

replace dcpex = -9 if partner1 == 1 
replace dcpex = 1 if l.dcpst == 1 & partner1 == 1 
replace dcpagdf = -9 if partner1 == 1

replace lesdf_c4 = -9 if partner1 == 1

replace ssscp = 0 if partner1 == 1

replace dcpyy = -9 if partner1 == 1
replace dcpyy_st = -9 if partner1 == 1

replace dhhtp_c4 = 3 if dhhtp_c4 == 1 & partner1 == 1
replace dhhtp_c4 = 4 if dhhtp_c4 == 2 & partner1 == 1

replace dagsp = -9 if partner1 == 1 

replace dgnsp = -9 if partner1 == 1 

replace dhesp = -9 if partner1 == 1 

replace dlltsd_sp = -9 if partner1 == 1 

replace lessp_c3 = -9 if partner1 == 1 

replace lessp_c4 = -9 if partner1 == 1 

replace dagpns_sp = -9 if partner1 == 1  
replace dagpns_y_sp = -9 if partner1 == 1 
replace dagpns_y1_sp = -9 if partner1 == 1 

replace dehsp_c3 = -9 if partner1 == 1 
replace dehsp_c4 = -9 if partner1 == 1 

replace partnered = 0 if partner1 == 1

drop partner1 partner1_bu


* Reports being single but more than one adult in benenfit unit 
/*
In a relationship and one partner 17 so not indicated in dcpst 
	==> Turn the teenage partner into an 18 year old 
	
*/
gen part1adult = (num_adult == 2 & dcpst == 2 & adult == 1) 

bys stm idbenefitunit : egen part1adult_bu = max(part1adult)

gen flag_adult_child_rel = (part1adult == 1)

lab var flag_adult_child_rel ///
	"Number of adults that report being in a relationship with someone under the age of responsibility"

fre part1adult_bu // 11 obs

* FI adaptation (2026-07-29, tiinasav): was a bare "18" literal - now
* references the same age-of-partnership global used by 00A's own
* u1_if_condition/u2_if_condition, instead of duplicating the threshold.
replace dag = ${age_form_partnership} if part1adult == 1

drop part1adult part1adult_bu 


* Identify benefit units to drop due to missing values 

* Missing region 
count if drgn1 == -9 // 0 obs 
replace dropObs = 1 if drgn1 == -9

* Missing age 
count if dag == -9 // 13 obs 
replace dropObs = 1 if dag == -9

* Missing age of partner (but has a partner)
count if dagsp == -9 & idpartner != -9 // 0 obs 
replace dropObs = 1 if dagsp == -9 & idpartner != -9

* Health status - remove household if missing for those 16+ 
count if (dhe == -9 ) & dag > ${age_becomes_semi_responsible} 
	// 0 obs due to imputation  
count if (dhe == -9 ) & dag > 0 & dag <= ${age_becomes_semi_responsible} 
	// 0 obs due to imputation 
replace dropObs = 1 if (dhe == -9) & dag > ${age_becomes_semi_responsible}

* Health status of spouse - remove household if missing but ind has a spouse 
count if dhesp == -9 & idpartner != -9 // 0 obs
replace dropObs = 1 if (dhesp == -9) & idpartner != -9

* Education - remove household if missing education level for 16+
count if deh_c3 == -9 & dag >= ${age_becomes_semi_responsible} & ded == 0 
replace dropObs = 1 if deh_c3 == -9 & dag >= ${age_becomes_semi_responsible} & ///
	ded == 0

* Education of spouse - remove household if missing but individual has a spouse 
count if dehsp_c3 == -9 & idpartner != -9 // 2,896 obs 
replace dropObs = 1 if dehsp_c3 == -9 & idpartner != -9

* Partnership status 
count if dcpst == -9 // 0 obs  
replace dropObs = 1 if dcpst == -9 

* Activity status 
count if les_c3 == -9 & dag >= ${age_becomes_semi_responsible} 
replace dropObs = 1 if les_c3 == -9 & dag >= ${age_becomes_semi_responsible}

* Activity status with retirement as a separate category 
count if les_c4 == -9 & dag >= ${age_becomes_semi_responsible} 
replace dropObs = 1 if les_c4 == -9 & dag >= ${age_becomes_semi_responsible}

* Partner's activity status 
count if lessp_c3 == -9 & idpartner != -9 // 2,536 obs 
replace dropObs = 1 if lessp_c3 == -9 & idpartner != -9

* Own and spousal activity status 
count if lesdf_c4 == -9 & idpartner != -9 // 2,601 obs
replace dropObs = 1 if lesdf_c4 == -9 & idpartner != -9

* Household composition 
count if dhhtp_c4 == -9 // 0 obs 
replace dropObs = 1 if dhhtp_c4 == -9

* Income 
* Gross personal non-benefit income 
//==> no missing values by construction, theoretically can be zero 
count if ypnbihs_dv == 0 & dag >= ${age_becomes_semi_responsible} 
count if ypnbihs_dv > 0 & dag >= ${age_becomes_semi_responsible} 

* Gross personal employment income 
//==> no missing values by construction but theoretically can be zero 
count if yplgrs_dv < 0 & dag >= ${age_becomes_semi_responsible}  
count if yplgrs_dv == 0 & dag >= ${age_becomes_semi_responsible}  
count if yplgrs_dv > 0 & dag >= ${age_becomes_semi_responsible}  

* Household income quintile
//==> a few missing values for kids who live w/t other adults
count if ydses_c5 == -9 & dag >= ${age_becomes_semi_responsible}  // 0 obs 

* Gross personal non-employment capital income 
//==> no missing values by construction 
count if ypncp < 0 & dag >= ${age_becomes_semi_responsible} // 0 obs 
count if ypncp == 0 & dag >= ${age_becomes_semi_responsible} 
count if ypncp > 0 & dag >= ${age_becomes_semi_responsible} 

replace dropObs = 1 if ypnbihs_dv == -9 & dag >= ${age_becomes_semi_responsible}
replace dropObs = 1 if yplgrs_dv == -9 & dag >= ${age_becomes_semi_responsible}
replace dropObs = 1 if ydses_c5 == -9
replace dropObs = 1 if ypncp == -9 & dag >= ${age_becomes_semi_responsible}


/*************** SAVE DROP-REASON BREAKDOWN FOR 03B_benefitunit_summary_FI.do ***************/
* FI adaptation (2026-07-29, tiinasav): the ~17 "count if VAR == -9 ..." checks
* above (one per reason a household might get dropped for a missing value)
* previously only ever printed to the Stata console as "// N obs" comments,
* with no way to see the breakdown after a run. Recomputes each one's exact
* condition (matching its own "replace dropObs = 1 if ..." line above) into
* diag_bu_drop_reasons.dta for a new 03B table - same pattern as the
* flag_orphan/flag_1partner/etc. consolidation just below, but for the
* missing-value reasons that feed into flag_drop_obs/dropHH instead.
local reason1  "Missing region (drgn1)"
local vcond1   "drgn1 == -9"
local scond1   "1"
local samp1    "All"

local reason2  "Missing age (dag)"
local vcond2   "dag == -9"
local scond2   "1"
local samp2    "All"

local reason3  "Missing partner's age (dagsp)"
local vcond3   "dagsp == -9"
local scond3   "idpartner != -9"
local samp3    "Has a partner"

local reason4  "Missing own health status (dhe)"
local vcond4   "dhe == -9"
local scond4   "dag > ${age_becomes_semi_responsible}"
local samp4    "Age > ${age_becomes_semi_responsible}"

local reason5  "Missing partner's health status (dhesp)"
local vcond5   "dhesp == -9"
local scond5   "idpartner != -9"
local samp5    "Has a partner"

local reason6  "Missing own education level (deh_c3)"
local vcond6   "deh_c3 == -9"
local scond6   "dag >= ${age_becomes_semi_responsible} & ded == 0"
local samp6    "Age >= ${age_becomes_semi_responsible}, not in education"

local reason7  "Missing partner's education level (dehsp_c3)"
local vcond7   "dehsp_c3 == -9"
local scond7   "idpartner != -9"
local samp7    "Has a partner"

local reason8  "Missing partnership status (dcpst)"
local vcond8   "dcpst == -9"
local scond8   "1"
local samp8    "All"

local reason9  "Missing activity status (les_c3)"
local vcond9   "les_c3 == -9"
local scond9   "dag >= ${age_becomes_semi_responsible}"
local samp9    "Age >= ${age_becomes_semi_responsible}"

local reason10 "Missing activity status incl. retirement (les_c4)"
local vcond10  "les_c4 == -9"
local scond10  "dag >= ${age_becomes_semi_responsible}"
local samp10   "Age >= ${age_becomes_semi_responsible}"

local reason11 "Missing partner's activity status (lessp_c3)"
local vcond11  "lessp_c3 == -9"
local scond11  "idpartner != -9"
local samp11   "Has a partner"

local reason12 "Missing own+spousal activity status (lesdf_c4)"
local vcond12  "lesdf_c4 == -9"
local scond12  "idpartner != -9"
local samp12   "Has a partner"

local reason13 "Missing household composition (dhhtp_c4)"
local vcond13  "dhhtp_c4 == -9"
local scond13  "1"
local samp13   "All"

local reason14 "Missing gross personal non-benefit income (ypnbihs_dv)"
local vcond14  "ypnbihs_dv == -9"
local scond14  "dag >= ${age_becomes_semi_responsible}"
local samp14   "Age >= ${age_becomes_semi_responsible}"

local reason15 "Missing gross personal employment income (yplgrs_dv)"
local vcond15  "yplgrs_dv == -9"
local scond15  "dag >= ${age_becomes_semi_responsible}"
local samp15   "Age >= ${age_becomes_semi_responsible}"

local reason16 "Missing household income quintile (ydses_c5)"
local vcond16  "ydses_c5 == -9"
local scond16  "1"
local samp16   "All"

local reason17 "Missing non-employment capital income (ypncp)"
local vcond17  "ypncp == -9"
local scond17  "dag >= ${age_becomes_semi_responsible}"
local samp17   "Age >= ${age_becomes_semi_responsible}"

local nreasons = 17

forvalues i = 1/`nreasons' {
	quietly count if (`scond`i'')
	local ntot_r`i' = r(N)
	quietly count if (`vcond`i'') & (`scond`i'')
	local nflag_r`i' = r(N)
}

preserve
	clear
	set obs `nreasons'
	gen str100 reason_desc = ""
	gen str60  sample_desc = ""
	gen long n_flag  = .
	gen long n_total = .

	forvalues i = 1/`nreasons' {
		replace reason_desc = "`reason`i''" in `i'
		replace sample_desc = "`samp`i''"   in `i'
		replace n_flag      = `nflag_r`i'' in `i'
		replace n_total     = `ntot_r`i''  in `i'
	}
	gen double pct_flag = n_flag / n_total * 100
	capture quietly save "$dir_data/diag_bu_drop_reasons.dta", replace
	if _rc != 0 {
		shell rm "$dir_data/diag_bu_drop_reasons.dta"
		quietly save "$dir_data/diag_bu_drop_reasons.dta", replace
	}
restore


* Indicator for households with missing values
cap drop dropHH
bys swv idhh: egen dropHH = max(dropObs)
tab dropHH, mis

gen flag_drop_obs = (dropHH == 1)

lab var flag_drop_obs ///
	"FLAG: Number of observations dropped in data construction"

sort idperson swv 


/**************************** UPDATE VARIABLES ********************************/

* Number of children variables 

rename dnc dncold 
rename dnc02 dnc02old 

* Flag identifying children aged 0-17 
gen depChild = 1 if dag <= ${age_max_dep_child} & (idfather > 0 | idmother > 0)
gen depChild02 = 1 if depChild == 1 & inrange(dag,0,2)

* Mother
preserve 

drop if idmother == -9 
drop if depChild != 1 

keep idmother depChild depChild02 swv 

rename depChild has_child
rename depChild02 has_child02
rename idmother idperson 

bysort swv idperson : egen dnc_m = sum(has_child)
bysort swv idperson : egen dnc02_m = sum(has_child02)

sort idperson swv
drop if idperson == idperson[_n-1] & swv == swv[_n-1] 

drop has_child*

* FI adaptation (2026-07-28, tiinasav): same write-protection workaround as
* motherinfo.dta/fatherinfo.dta/orphans.dta above.
capture quietly save "$dir_data/temp_depChild_mother", replace
if _rc != 0 {
	shell rm "$dir_data/temp_depChild_mother.dta"
	quietly save "$dir_data/temp_depChild_mother", replace
}

restore

merge 1:m idperson swv using "$dir_data/temp_depChild_mother"
// FI adaptation (2026-12-21, tiinasav): drop the using-only rows, as the
// father merge below already does. A child whose idmother points to a
// person not in the data would otherwise add that id as a new, nearly empty
// row (the same bug as in 02, CHANGES_TO_CODE.md entry 1011). PL has the
// bare "drop _m" here.
count if _merge == 2
drop if _merge == 2
drop _m
// FI adaptation (2026-12-21, tiinasav): no empty rows, one row per person
// and wave (dc_check_rows_FI.do).
do "$dir_do/dc_check_rows_FI.do" "03: after the mother child-count merge" bu

* Father 
preserve 

drop if idfather == -9 
drop if depChild != 1 

keep idfather depChild depChild02 swv 

rename depChild has_child
rename depChild02 has_child02
rename idfather idperson 

bysort swv idperson : egen dnc_f = sum(has_child)
bysort swv idperson : egen dnc02_f = sum(has_child02)

sort idperson swv
drop if idperson == idperson[_n-1] & swv == swv[_n-1] 

drop has_child*

* FI adaptation (2026-07-28, tiinasav): same write-protection workaround as
* temp_depChild_mother above.
capture quietly save "$dir_data/temp_depChild_father", replace
if _rc != 0 {
	shell rm "$dir_data/temp_depChild_father.dta"
	quietly save "$dir_data/temp_depChild_father", replace
}

restore

merge 1:m idperson swv using "$dir_data/temp_depChild_father"
drop if _m == 2
drop _m
// FI adaptation (2026-12-21, tiinasav): no empty rows, one row per person
// and wave (dc_check_rows_FI.do).
do "$dir_do/dc_check_rows_FI.do" "03: after the father child-count merge" bu

gen dnc = 0 
gen dnc02 = 0 

replace dnc = dnc_m if dgn == 0 & dnc_m < . 
replace dnc02 = dnc02_m if dgn == 0 & dnc_m < . 

replace dnc = dnc_f if dgn == 1 & dnc_f < . 
replace dnc02 = dnc02_f if dgn == 1 & dnc_f < . 

lab var dnc "Number of own dependent children 0-${age_max_dep_child} in hh"
lab var dnc02 "Number of own dependent children aged 0-2 in hh"

drop dnc_* dnc02_*

drop dncold dnc02old

// not updated new born variable

* FI adaptation (2026-07-29, tiinasav): dnc/dnc02 are named OUTPUT variables
* in this script's own header docstring (recomputed count of dependent
* children actually present in the household) but were never shown
* anywhere in a report - persisted here for 03B_benefitunit_summary_FI.do's
* new Table 7.
preserve
	gen byte has_dep_child = (dnc > 0)
	collapse (mean) mean_dnc=dnc mean_dnc02=dnc02 (sum) n_with_dep_child=has_dep_child (count) n_persons=dnc, by(swv)
	capture quietly save "$dir_data/diag_bu_dep_children.dta", replace
	if _rc != 0 {
		shell rm "$dir_data/diag_bu_dep_children.dta"
		quietly save "$dir_data/diag_bu_dep_children.dta", replace
	}
restore


* Home ownership variable
preserve

egen tag_bu_wave = tag(idbenefitunit swv)
count if tag_bu_wave
local n_bu_before = r(N)
display "Number of benefit unit–wave combinations BEFORE selecting head: `n_bu_before'"


* Sort benefit unit members within each wave:
* 1. Highest non-benefit income (ypnbihs_dv)
* 2. Highest age (dag)
* 3. Lowest idperson (idperson)
gsort idbenefitunit swv -ypnbihs_dv -dag idperson 

* Tag the first person (the "head") per benefit unit and wave
bysort idbenefitunit swv: gen benunit_head = (_n == 1)

* Keep only benefit unit heads
keep if benunit_head == 1

* Count unique benefit-unit–wave combinations AFTER head selection
drop tag_bu_wave
egen tag_bu_wave = tag(idbenefitunit swv)
count if tag_bu_wave
local n_bu_after = r(N)
display "Number of benefit unit–wave combinations AFTER selecting head: `n_bu_after'"

* Ensure benefit unit–wave counts match before and after head selection
assert `n_bu_before' == `n_bu_after'

* Verify only one head per benefit unit per wave
by idbenefitunit swv, sort: gen n = _N
assert n == 1

keep idperson swv dhh_owned

* FI adaptation (2026-07-28, tiinasav): same write-protection workaround as
* the other temp files above.
capture quietly save "$dir_data/temp_dhh_owned", replace
if _rc != 0 {
	shell rm "$dir_data/temp_dhh_owned.dta"
	quietly save "$dir_data/temp_dhh_owned", replace
}

restore

rename dhh_owned dhh_owned_orig

merge 1:1 idperson swv using "$dir_data/temp_dhh_owned"

drop _m 
// FI adaptation (2026-12-21, tiinasav): temp_dhh_owned is a subset of this
// data, so the merge cannot add rows; checked here because the line above
// (as in PL) keeps any using-only row (dc_check_rows_FI.do).
do "$dir_do/dc_check_rows_FI.do" "03: after the home ownership merge" bu

replace dhh_owned = 0 if dhh_owned == . 

rename dhh_owned dhh_owned_ind

lab var dhh_owned_ind "Home ownership flag, only = 1 for benefit unit head"

gen dhh_owned = dhh_owned_ind

bysort idbenefitunit swv (dhh_owned): replace dhh_owned = dhh_owned[_N]
// FI adaptation (2026-12-21, tiinasav): the line above takes the largest
// value in the benefit unit, so a head's -9 (tenure unknown) lost to the
// other members' 0 and the unit was coded as not owning, while a
// one-person unit kept -9. The whole unit now gets -9 when its head's value
// is -9. No such rows today: HH021 is never missing from 2010 on (02).
bysort idbenefitunit swv: egen byte dhh_owned_unk = max(dhh_owned_ind == -9)
replace dhh_owned = -9 if dhh_owned_unk == 1
drop dhh_owned_unk
	
lab var dhh_owned "Home ownership flag, = 1 for all benefit unit members"

sort idperson swv

* FI adaptation (2026-07-29, tiinasav): dhh_owned is a named OUTPUT variable
* in this script's own header docstring but was never shown anywhere in a
* report - persisted here (one row per benefit unit per year, since
* dhh_owned is constant across all members of a bu) for
* 03B_benefitunit_summary_FI.do's new Table 8.
preserve
	bysort idbenefitunit swv: keep if _n == 1
	collapse (mean) pct_owned=dhh_owned (count) n_benefit_units=dhh_owned, by(swv)
	replace pct_owned = pct_owned * 100
	capture quietly save "$dir_data/diag_bu_homeownership.dta", replace
	if _rc != 0 {
		shell rm "$dir_data/diag_bu_homeownership.dta"
		quietly save "$dir_data/diag_bu_homeownership.dta", replace
	}
restore


/*************************** UPDATE FLAG EXCEL FILE ***************************/

* Orphans before assigning to adults
tab flag_orphan if dag < ${age_becomes_responsible}, matcell(freq) matrow(names)

scalar total = r(N)

matrix percent = (freq/total)*100

putexcel set "$dir_work/flag_descriptives", sheet("${country}") modify
putexcel A72 = ("Number of orphans in dataset")
putexcel A73 = matrix(names) B73 = matrix(freq) C73 = matrix(percent) 
putexcel D73 = ("Children")


* Orphans dropped
tab flag_orphan_drop if dag < ${age_becomes_responsible}, matcell(freq) ///
	matrow(names)

scalar total = r(N)

matrix percent = (freq/total)*100

putexcel set "$dir_work/flag_descriptives", sheet("${country}") modify
putexcel A75 = ("Number of orphans dropped")
putexcel A76 = matrix(names) B76 = matrix(freq) C76 = matrix(percent) 
putexcel D76 = ("Children")


* Individuals that report a partnership that is not recognized 
tab flag_1partner if dag >= ${age_becomes_responsible}, matcell(freq) ///
	matrow(names)

scalar total = r(N)

matrix percent = (freq/total)*100

putexcel set "$dir_work/flag_descriptives", sheet("${country}") modify
putexcel A78 = ("Number of individuals that report a partnership that is not recognized by the other partner")
putexcel A79 = matrix(names) B79 = matrix(freq) C79 = matrix(percent) 
putexcel D79 = ("Adults")


* Individuals that report a partnership that is not recognized 
tab flag_adult_child_rel if dag >= ${age_becomes_responsible}, matcell(freq) ///
	matrow(names)

scalar total = r(N)

matrix percent = (freq/total)*100

putexcel set "$dir_work/flag_descriptives", sheet("${country}") modify
putexcel A81 = ("Number of adults in a partnership with someone below the age of responsibility")
putexcel A82 = matrix(names) B82 = matrix(freq) C82 = matrix(percent) 
putexcel D82 = ("Adults")


* Dropped obs 
tab flag_drop_obs, matcell(freq) matrow(names)

scalar total = r(N)

matrix percent = (freq/total)*100

putexcel set "$dir_work/flag_descriptives", sheet("${country}") modify
putexcel A84 = ("Number of dropped observatioons (dropped at hh level)")
putexcel A85 = matrix(names) B85 = matrix(freq) C85 = matrix(percent)
putexcel D85 = ("All")


/******************* SAVE DIAGNOSTICS FOR 03B_benefitunit_summary_FI.do *******************/
* FI adaptation (2026-07-28, tiinasav): the 5 flags above were previously
* written ONLY to flag_descriptives.xlsx, never surfaced in an HTML report -
* same gap Table 19 closed for 02_create_variables_FI.do's flags. Consolidates
* them into diag_bu_flags.dta for the new 03B_benefitunit_summary_FI.do.
* flag_child_parent (teenage-parent-with-own-child case, ~line 683) is
* computed but was never written to Excel either, in the ORIGINAL PL code -
* left out here too for now, to mirror Excel's own coverage exactly; can be
* added once 03B is built out further.
local flagvar1 "flag_orphan"
local cond1    "dag < ${age_becomes_responsible}"
local desc1    "Orphan (no mother/father id in dataset)"
local samp1    "Children"

local flagvar2 "flag_orphan_drop"
local cond2    "dag < ${age_becomes_responsible}"
local desc2    "Orphan dropped from sample (unassigned to an adult)"
local samp2    "Children"

local flagvar3 "flag_1partner"
local cond3    "dag >= ${age_becomes_responsible}"
local desc3    "Reported partnership not recognised by the other partner (made single)"
local samp3    "Adults"

local flagvar4 "flag_adult_child_rel"
local cond4    "dag >= ${age_becomes_responsible}"
local desc4    "Adult in a partnership with someone below the age of responsibility (partner aged up to `=${age_becomes_responsible}')"
local samp4    "Adults"

local flagvar5 "flag_drop_obs"
local cond5    "1"
local desc5    "Observation dropped (household-level, due to a benefit-unit inconsistency or missing value)"
local samp5    "All"

local flagvar6 "flag_noadult_hh_merged"
local cond6    "1"
local desc6    "Household/year had no adults present - idhh reassigned to a parent's actual household (see 03B Table 3)"
local samp6    "All"

local nflags = 6

forvalues i = 1/`nflags' {
	quietly count if (`cond`i'') & !missing(`flagvar`i'')
	local ntot_`i' = r(N)
	quietly count if `flagvar`i'' == 1 & (`cond`i'')
	local nflag_`i' = r(N)
}

preserve
	clear
	set obs `nflags'
	gen str100 flag_desc   = ""
	gen str40  sample_desc = ""
	gen long n_flag  = .
	gen long n_total = .

	forvalues i = 1/`nflags' {
		replace flag_desc   = "`desc`i''"   in `i'
		replace sample_desc = "`samp`i''"   in `i'
		replace n_flag      = `nflag_`i''   in `i'
		replace n_total     = `ntot_`i''    in `i'
	}
	gen double pct_flag = n_flag / n_total * 100
	capture quietly save "$dir_data/diag_bu_flags.dta", replace
	if _rc != 0 {
		shell rm "$dir_data/diag_bu_flags.dta"
		quietly save "$dir_data/diag_bu_flags.dta", replace
	}
restore

* FI adaptation (2026-07-28, tiinasav): benefit-unit count and average size
* by year, for 03B_benefitunit_summary_FI.do's first table - how many
* benefit units this pipeline produces per year, and how large they are on
* average, now that idbenefitunit is fully finalised.
preserve
	bysort swv idbenefitunit: gen byte bu_head = (_n == 1)
	bysort swv idbenefitunit: gen bu_size = _N
	gen byte one = 1

	tempfile t_rowlevel
	save `t_rowlevel'

	collapse (sum) n_persons_total = one, by(swv)
	tempfile t_persons
	save `t_persons'

	use `t_rowlevel', clear
	keep if bu_head == 1
	collapse (count) n_benefit_units = idbenefitunit (mean) mean_bu_size = bu_size, by(swv)
	merge 1:1 swv using `t_persons', nogen
	capture quietly save "$dir_data/diag_bu_summary_by_year.dta", replace
	if _rc != 0 {
		shell rm "$dir_data/diag_bu_summary_by_year.dta"
		quietly save "$dir_data/diag_bu_summary_by_year.dta", replace
	}
restore


/*********************************** SAVE *************************************/

// FI adaptation (2026-12-21, tiinasav): no empty rows, one row per person
// and wave (dc_check_rows_FI.do).
do "$dir_do/dc_check_rows_FI.do" "03: before the save" bu

sort idperson swv 

//cf _all using "$dir_data/${country}-SILC_pooled_all_obs_03.dta"

* FI adaptation (2026-07-28, tiinasav): same write-protection workaround as
* the other saves in this file.
capture quietly save "$dir_data/${country}-SILC_pooled_all_obs_03.dta", replace
if _rc != 0 {
	shell rm "$dir_data/${country}-SILC_pooled_all_obs_03.dta"
	quietly save "$dir_data/${country}-SILC_pooled_all_obs_03.dta", replace
}


/***************************** CLEAN UP AND EXIT ******************************/

#delimit ;
local files_to_drop 
	motherinfo.dta
	fatherinfo.dta
	orphans.dta
	temp_depChild_mother.dta
	temp_depChild_father.dta
	temp_dhh_owned.dta
	;
#delimit cr // cr stands for carriage return

foreach file of local files_to_drop  {

	* FI adaptation (2026-07-29, tiinasav): same write-protection workaround
	* as every save in this file - Stata's own "erase" fails with "file ...
	* is read-only; cannot be modified or erased" on a leftover read-only
	* temp file from an earlier run, same as "save ..., replace" does.
	* "shell rm" bypasses the permission bit that "erase" respects.
	if fileexists("$dir_data/`file'") shell rm "$dir_data/`file'"

}


/************************* RUN 03B BENEFIT UNIT SUMMARY ************************/
* FI adaptation (2026-07-28, tiinasav): same pattern as 02_create_variables_FI.do
* calling 02B_panel_summary_FI.do at its own end - now that
* diag_bu_flags.dta/diag_bu_summary_by_year.dta above exist, run
* 03B_benefitunit_summary_FI.do automatically so benefitunit_summary_FI.html
* is always regenerated immediately after a 03 run, with no separate manual
* step required. 03B remains fully runnable on its own at any time during
* development too (see its own docstring, Option B) - this is simply the
* "run it automatically once 03 is done" path (Option A).
* FI adaptation (2026-09-25, tiinasav): run time of this script so far, shown
* in 03B_benefitunit_summary_FI.do's report.
global rt_secs_dc03 ""
if "${rt_start_dc03}" != "" global rt_secs_dc03 = round((clock("`c(current_date)' `c(current_time)'", "DMYhms") - ${rt_start_dc03}) / 1000)
do "$dir_do/03B_benefitunit_summary_FI.do"


/**************************** REFRESH INDEX.HTML *******************************/
* FI adaptation (2026-07-29, tiinasav): index.html (the tabbed landing page)
* is only ever regenerated by whichever of index_FI.do's two callers ran
* most recently - without this, a normal 02-then-03 pipeline run would leave
* index.html's "03B" tab permanently stuck showing "not found", since 02B
* (the previous home of this logic) always runs BEFORE 03/03B finish and so
* can never see benefitunit_summary_FI.html on disk yet. Calling it again
* here, after 03B has just produced that file, keeps index.html accurate
* regardless of run order. See index_FI.do's own header for the full story.
do "$dir_do/index_FI.do"

* FI adaptation (2026-09-04, tiinasav): log close moved here, after the 03B
* and index_FI.do calls above - it used to close right after the SAVE
* section, before either of them ran. See 02_create_variables_FI.do's own
* matching note for why this was changed (a crash inside 03B/index_FI.do
* was invisible in the log, since logging had already stopped).
cap log close
