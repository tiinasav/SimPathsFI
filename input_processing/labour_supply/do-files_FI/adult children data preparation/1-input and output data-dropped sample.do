**************************************************************************
* 			Poland EM data (PL_2019_b3.txt data)
*       for adult children, split households, run EM
* AUTHORS:     PL original (SimPathsEU), Tiina Sävilammi (FI adaptation)
* LAST UPDATE: December 2026
************************************************************************
/*This code extracts adult children who were excluded from the standard labour supply sample 
and prepares them as a separate estimation group */
// FI adaptation (2026-09-29, tiinasav): FI copy of PL's script, run by FI
// master-elast.do after 3b on script 1's beforeReshape and afterheckman.
// Its alternatives, earnings, benefit and EUROMOD steps repeat script 1's,
// so they take script 1's FI changes (see its header), each marked below:
// - person ids: double instead of long, and the new households' id offset
//   (PL's lambda = 10000000) a power of ten above every idperson, since
//   FI's ids (EU-SILC rb030) may have more digits than PL's;
// - idorigperson: PL's data has idorigperson = idperson; the checks also
//   accept a within-household member number (idperson = idhh*100 +
//   idorigperson, PL's comment calls that the UK rule), and the variable
//   is created as idperson if FI's EUROMOD data lacks it;
// - alternatives' hours from the representative-hours globals (lhw_rep);
// - earnings: EUROMOD FI's own yem / yse (PL's PL-only components yempj
//   yemtj yseag ysebs removed, also PL's split back into them); since
//   2026-10-13 each alternative's yse is split back into EUROMOD FI's parts
//   of yse (00A's ls_yse_parts, fi_yse_parts.ado), as in script 1;
// - non-simulated benefits: fi_ls_ben_b1/b2/b3 (00A); since 2026-10-16 b3
//   also drops the parental allowance and child home care allowance
//   recipients and the partner of a b3 recipient in a flexible couple, as
//   in script 1; since 2026-11-10 the parental allowance and home care
//   allowance recipients stay and fi_ls_family_alt.ado sets both by hours
//   alternative, as in script 1 (since 2026-12-08 one rule: the family
//   leave is the whole year or none);
// - unemployment benefits by hours alternative (since 2026-10-14):
//   fi_ls_unemp_alt.ado, and since 2026-10-15 the adjusted benefit at
//   part-time hours with a second EUROMOD run, as in script 1; the
//   observed employees' benefit at 0 hours only with 00A's
//   ls_ub_employed = 1 (default 0 since 2026-10-16); with ls_ub_elig_lag =
//   1 (since 2026-10-16) everyone's benefit at 0 hours by the previous
//   panel wave's activity status;
// - EUROMOD run through fi_run_euromod.ado; forward slashes in paths;
//   FUSE-safe fi_* file writes.
// - household copies (since 2026-11-16, 00A's ls_ac_hh_copy): each adult
//   child gets the other members of his or her original household into
//   his or her split household, so that EUROMOD sees the parents (see the
//   note after the split below).

global file_log="input_output_data-adult children"

// FI adaptation (2026-09-29, tiinasav): PL's own hours brackets commented
// out, so FI master-elast.do's globals (built from fi_hrs_cat_cutoffs:
// 1-34 / 35-40 / 41+) stay in force. PL's 1-39 / 40 / 41+ would otherwise
// overwrite them for every script run after this one - adult children 2,
// whose hours dummies now use min_hours_2_0 and min_hours_3_0, and 4a-4d.
*global n_choices = 4           // 4 choices: no work, plus 3 hours brackets. 						   
*global n_workchoices = $n_choices - 1     // 3 choices with positive supply of hours, 1 choice with 0 hours. 	

*HU 2018 hours discretisation 
*female
*global min_hours_1_0 = 1		// min hrs for [1,39] 
*global min_hours_2_0 = 40		// min hrs for [40,49]
*global min_hours_3_0 = 41       // min hrs for [41,+inf)

*male
*global min_hours_1_1 = 1		// min hrs for [1,39]  
*global min_hours_2_1 = 40		//  min hrs for [40,49]
*global min_hours_3_1 = 41       // min hrs for [41,+inf)


cd "$local_data"
pwd

*version 13
capture log close
fi_log_using "$file_log", replace // FI adaptation (2026-09-29, tiinasav): FUSE read-only-safe log using (fi_log_using.ado)

clear all
// FI adaptation (2026-10-05, tiinasav): seed from 00A (ls_seed) - PL: 1
set seed ${ls_seed}																//same seed gives same results	
// FI adaptation (2026-12-04, tiinasav): weeks_per_month (00A, 365.25 /
// (7 * 12) as Java's WEEKS_PER_MONTH) replaces PL's 4.3 in the earnings of
// the hours alternatives, as in script 1.
if "${weeks_per_month}" == "" {
    display as error "Adult children script 1: global weeks_per_month not set - run 00A_master_conditions_FI.do first (in this same Stata session)."
    exit 198
}


use beforeReshape.dta, clear

keep temp_idorigperson2 
rename temp_idorigperson2 idperson
//try changing "double" to "long" for idperson
gen double idperson2=idperson // FI adaptation (2026-09-29, tiinasav): double - PL: long, which holds integers only up to 2,147,483,647 and would turn a longer id into missing
drop idperson
rename idperson2 idperson

/*afterheckman.dta contains everyone remaining after all the sample trimming for the standard model.
We merge adult children (beforeReshape) with afterheckman.
We keep only the individuals who appear in afterheckman but NOT in beforeReshape.
These are exactly the individuals:
… who were dropped from your standard LS model
… but still exist in the overall survey */
merge 1:1 idperson using afterheckman  
assert _merge!=1  //beforeReshape sample is a subsample of afterheckman
keep if _merge==2  //keep only those obs dropped from the std model
drop _merge

duplicates report idperson  //count how many unique individuals there are
//21041 obs 

//fre temp_adultchildflag


*add the hh split code here 
*=======================================================================
*           Household composition
*=======================================================================
// FI adaptation (2026-09-29, tiinasav): double instead of long for the ids here and in the household split below (see the header note)
gen double temp_before_idperson=idperson		 			//save id's before the artificial hh split. 
gen double temp_before_idpartner=idpartner
gen double temp_before_idhh=idhh
gen double temp_before_idmother=idmother
gen double temp_before_idfather=idfather
	format temp_before_id*  %20.0g
	format id*  %20.0g
	format temp_before_id*  %20.0g
	format id*  %20.0g
// FI adaptation (2026-09-29, tiinasav): PL's check is
// assert idperson==idorigperson
// (PL's data). FI's EUROMOD data has not been checked for idorigperson:
// it is created as idperson if missing, and the check accepts either PL's
// form or a within-household member number (idperson = idhh*100 +
// idorigperson). Both give the same keep condition below, and the new ids
// of the household split (new_idhh*100 + idorigperson) stay unique.
capture confirm variable idorigperson
if _rc != 0 {
    display as text "idorigperson not in the data - set to idperson, as in PL's data."
    gen double idorigperson = idperson
}
assert idperson==idorigperson | idperson == idhh * 100 + idorigperson  //this is not the same as UK
keep if idperson == idhh * 100 + mod(idorigperson,idhh*100)  //0 obs dropped
	*------------------------------------------------------------------------------------------------------
	* "Adjust" households: each household will only be comprised of one or two partners (male and female), and their children 
	* dgn: 0 (female); 1 (male)
	* Same-sex partners are temporarily assigned “virtual” genders so that EUROMOD can treat the pair as a male–female couple.
	*------------------------------------------------------------------------------------------------------
	// count same-sex partner
	add_partner_variables "dgn"
	tab dgn partner_dgn, m
	
	// assign "virtual" sex to same-sex partners (first record: male; second record: female)

	* female senior partner turned into "virtual" male
	gen dgn2 = 1 if dgn == 0 & partner_dgn == 0 & idperson < idpartner
	add_mother_variables "dgn2" 
	replace dgn = 1 if dgn2 == 1
	replace idfather = idmother if mother_dgn2 == 1   // these are the mothers who have been turned into "virtual" males
	replace idmother = 0 		if mother_dgn2 == 1
	drop mother_dgn2
	drop dgn2
	
	* male junior partner turned into "virtual" female
	gen dgn2 = 0 if dgn == 1 & partner_dgn == 1 & idperson > idpartner		
	add_father_variables "dgn2"
	replace dgn = dgn2 if dgn2 == 0
	replace idmother = idfather if father_dgn2 == 0   // these are the fathers who have been turned into "virtual" females
	replace idfather = 0 		if father_dgn2 == 0
	drop father_dgn2
	drop dgn2
	
	drop partner_dgn
	
	// check no more same-sex partners
	add_partner_variables "dgn"
	assert dgn != partner_dgn if dgn!=.  //added "if dgn!=."
	drop if dgn==.  //added
	drop partner_dgn
	
	// check fathers are males and mothers are females
    add_father_variables "dgn"
	add_mother_variables "dgn"
	assert father_dgn != 0
	assert mother_dgn != 1
	drop father_dgn mother_dgn
	
	// check that parents' id are within the household
	gen double idhh_father = floor(idfather/100) // FI adaptation (2026-09-29, tiinasav): double - PL: long
	gen double idhh_mother = floor(idmother/100) // FI adaptation (2026-09-29, tiinasav): double - PL: long
	assert idhh_father == idhh if idhh_father != 0
	assert idhh_mother == idhh if idhh_mother != 0
	drop idhh_father idhh_mother 
	
	// assert rule for creating idperson
	drop if idhh==.  //added
	//assert idperson == idhh * 100 + idorigperson  //this rule is for UK
	assert idperson == idhh * 100 + mod(idorigperson,idhh*100)
	
	// FI adaptation (2026-09-29, tiinasav): lambda = the smallest power of
	// ten above every idperson (PL: 10000000, above PL's ids), so that each
	// new household id lambda + idperson is above every original id; ids in
	// double (PL: long) - see the header note
	quietly summarize idperson
	scalar lambda = 10^(floor(log10(r(max))) + 1)
	display "Household split: new household ids = " %20.0f lambda " + idperson"
	gen double new_idhh = idhh
	gen double new_idperson = idperson
	gen double new_idpartner = idpartner
	gen double new_idmother = idmother
	gen double new_idfather = idfather
	format id* new_* %20.0g // FI adaptation (2026-09-29, tiinasav): %20.0g - PL: %12.0g, too narrow to show FI's longer ids
	
	// FI adaptation (2026-10-05, tiinasav): the split age (PL: 16, literal) is 00A's age_seek_employment, the labour supply age (Java's MIN_AGE_FLEXIBLE_LABOUR_SUPPLY, 16) - used for every 16 below, both the adults' and the children's side. The last assert below used dag > 16 in PL; now >=, the same age as the split itself.
	// single individuals aged 16+ (anyone aged >= 16 whose idpartner=0 forms a new household on his/her own)
	gen byte d_single = (dag >= ${age_seek_employment} & idpartner == 0 )
	replace new_idhh = lambda + idperson if d_single //new_idhh created for those with idpartner=0
	replace new_idperson = new_idhh * 100 + idorigperson if d_single  //corresponding idperson for those with idpartner=0
	replace new_idmother = 0 if d_single  //because they are 16+
	replace new_idfather = 0 if d_single  //because they are 16+
	*Note that new_idpartner does not need to be changed for singles because they are equal to the old idpartner which is 0.
	drop d_single 
	
	// males in couples aged 16+ ... (anyone aged >= 16 whose idpartner>0 forms a new household with his/her partner)
	gen byte d_malepartner = (dag >= ${age_seek_employment} & idpartner > 0 & dgn == 1)
	replace new_idhh = lambda + idperson if d_malepartner     //new_idhh created for male partners
	replace new_idperson = new_idhh*100+idorigperson if d_malepartner    //corresponding new_idperson for male partners
	* new_idpartner will be imputed below (female id have not been reset yet)
	replace new_idmother = 0 if d_malepartner  //because they are 16+
	replace new_idfather = 0 if d_malepartner  //because they are 16+
	
	// ... and their female partners
	add_partner_variables "new_idhh new_idperson"   // first round: impute the new ids of the male partners to their female partners
	gen byte d_femalepartner = (dag >= ${age_seek_employment} & idpartner > 0 & dgn == 0)
	replace new_idhh = partner_new_idhh if d_femalepartner  //new_idhh=new_idhh of their partners
	replace new_idperson = new_idhh * 100 + idorigperson if d_femalepartner //corresponding new_idperson for female partners
	replace new_idpartner = partner_new_idperson if d_femalepartner
	replace new_idmother = 0 if d_femalepartner  //because they are 16+
	replace new_idfather = 0 if d_femalepartner  //because they are 16+
	drop d_femalepartner
	drop partner_new*
	
	// now that female partners have their new id, this can be imputed to their male partners
    add_partner_variables "new_idperson"   // second round: impute the new ids of the female partners to their male partners
	replace new_idpartner = partner_new_idperson if d_malepartner
	drop d_malepartner
	drop partner_new*
	
	**Note: Up to this point, everyone aged >=16 (whether have a partner or not) has 
	**been assigned a new_idhh, new_idperson,new_idpartner, new_idmother, new_idfather.
	
	// add dependent children (<16) to their father's hh if no mother
	add_father_variables "new_idhh new_idperson"	
	gen byte d_childfather = (dag < ${age_seek_employment} & idfather > 0 & idmother == 0)  //children who have a father but no mother
	replace new_idhh = father_new_idhh if d_childfather  //assgin new_idhh of their father to them
	replace new_idperson = new_idhh * 100 + idorigperson if d_childfather  //corresponding new_idperson for these children
	replace new_idfather = father_new_idperson if d_childfather	  //corresponding new_idfather
	drop d_childfather
	
	// add dependent children (<16) to their mother's hh, if any
	add_mother_variables "new_idhh new_idperson"	
	gen byte d_childmother = (dag < ${age_seek_employment} & idmother > 0)  //children who have a mother (whehter have a father or not)
	replace new_idhh = mother_new_idhh if d_childmother   //assgin new_idhh of their mother to them (overwritten for those children have both parents)
	replace new_idperson = new_idhh * 100 + idorigperson if d_childmother
	replace new_idfather = father_new_idperson if d_childmother
	replace new_idfather = 0 if new_idfather == .		// children with no father have missing father_new_idperson
	replace new_idmother = mother_new_idperson if d_childmother  //corresponding new_idmother
	drop d_childmother
	
	**Note: Up to this point, everyone aged <16 has 
	**been assigned a new_idhh, new_idperson,new_idpartner, new_idmother, new_idfather.

	// repeat for children of under-age fathers (eg. idhh == 661)
	drop father_new*
	add_father_variables "new_idhh new_idperson"	
	gen byte d_childfather = (dag < ${age_seek_employment} & idfather > 0 & idmother == 0)
	replace new_idhh = father_new_idhh if d_childfather
	replace new_idperson = new_idhh * 100 + idorigperson if d_childfather
	replace new_idfather = father_new_idperson if d_childfather	
	drop d_childfather
	
	// repeat for children of under-age mothers (eg. idhh == 661)
	drop mother_new*
	add_mother_variables "new_idhh new_idperson"	
	gen byte d_childmother = (dag < ${age_seek_employment} & idmother > 0)
	replace new_idhh = mother_new_idhh if d_childmother
	replace new_idperson = new_idhh * 100 + idorigperson if d_childmother
	replace new_idfather = father_new_idperson if d_childmother
	replace new_idfather = 0 if new_idfather == .		// children with no father have missing father_new_idperson
	replace new_idmother = mother_new_idperson if d_childmother
	drop d_childmother
	
	drop father_new* mother_new*

	// drop dependent children (<16) with no mother nor father
	drop if dag < ${age_seek_employment} & idmother == 0 & idfather == 0 //(15 observations deleted)

	
	replace idhh = new_idhh
	replace idperson = new_idperson
	replace idpartner = new_idpartner
	replace idpartner = 0 if idpartner == .
	replace idmother = new_idmother
	replace idfather = new_idfather
	drop new_*
	drop if idperson==.  //added
	duplicates report idperson  //no duplicate
	
	assert idfather>0 | idmother>0 if dag < ${age_seek_employment}
	assert idfather==0 if dag >= ${age_seek_employment}

// FI adaptation (2026-11-16, tiinasav): no PL counterpart (user decision
// 2026-11-16; 00A's ls_ac_hh_copy). The split above gives every adult a
// household of his or her own and sets idmother / idfather to 0, so
// EUROMOD FI cannot means-test an adult child's labour market subsidy
// against the parents' income (bunmt_fi functions 11-12: GetParentsIncome
// over tu_household_fi, if idfather > 0 or idmother > 0) nor compute the
// general housing allowance for the whole dwelling. Each adult child
// (temp_singles_indep == 1 and temp_adultchildflag == 1) therefore gets a
// copy of the other members of his or her original household in his or
// her own split household: ids within that household (household x 100 +
// idorigperson, as the split), the links between them (partner, mother,
// father) mapped to the copies, and the child's own idmother / idfather to
// the copies of the parents. The copies are not flexible (temp_ac_copy =
// 1): their hours and earnings stay as observed in every alternative (set
// after the earnings below), and the benefit rules of this script, which
// apply to flexible persons only, leave their benefits as in the input
// data. Siblings who are adult children too get households of their own
// with copies of the others. The other split households (the parents' own
// and so on) stay as before. Adult children 2 and 3 leave the copies out
// of the income (hhcon), so it stays the child's own with his or her own
// children, as before.
if "${ls_ac_hh_copy}" == "" {
    display as error "adult children 1: global ls_ac_hh_copy (00A_master_conditions_FI.do) is missing."
    exit 198
}
gen byte temp_ac_copy = 0
if "${ls_ac_hh_copy}" == "1" {
    foreach v in temp_singles_indep temp_adultchildflag temp_not_flexible temp_before_idhh temp_before_idperson temp_before_idpartner temp_before_idmother temp_before_idfather idorigperson {
        capture confirm variable `v'
        if _rc != 0 {
            display as error "adult children 1: `v' missing before the household copies (ls_ac_hh_copy)."
            exit 111
        }
    }
    tempfile fi_acall fi_acmap fi_acfoc fi_accp
    quietly save `fi_acall'
    * original id -> member number in the copies
    keep temp_before_idperson idorigperson
    rename (temp_before_idperson idorigperson) (fi_lnk_orig fi_lnk_iop)
    quietly save `fi_acmap'
    * the adult children and their split households
    use `fi_acall', clear
    quietly keep if temp_singles_indep == 1 & temp_adultchildflag == 1
    keep temp_before_idhh temp_before_idperson idhh
    rename (temp_before_idperson idhh) (fi_ac_focal fi_ac_newhh)
    local fi_acn = _N
    quietly save `fi_acfoc'
    * the copies: the members of each adult child's original household who
    * are not in his or her split household already (the child and his or
    * her own children), once per adult child
    use `fi_acall', clear
    quietly joinby temp_before_idhh using `fi_acfoc'
    quietly drop if idhh == fi_ac_newhh
    quietly replace idhh = fi_ac_newhh
    quietly replace idperson = fi_ac_newhh * 100 + idorigperson
    foreach r in partner mother father {
        quietly gen double fi_lnk_orig = temp_before_id`r'
        quietly merge m:1 fi_lnk_orig using `fi_acmap', keep(master match) nogenerate
        quietly replace id`r' = cond(temp_before_id`r' > 0 & !missing(fi_lnk_iop), fi_ac_newhh * 100 + fi_lnk_iop, 0)
        drop fi_lnk_orig fi_lnk_iop
    }
    quietly replace temp_ac_copy = 1
    foreach v in temp_singles temp_couples temp_singles_indep temp_singles_dep temp_adultchildflag {
        capture confirm variable `v'
        if _rc == 0 quietly replace `v' = 0
    }
    quietly replace temp_not_flexible = 1
    local fi_acc = _N
    drop fi_ac_focal fi_ac_newhh
    quietly save `fi_accp'
    * the adult children's own links to the copies of their parents
    use `fi_acall', clear
    foreach r in mother father {
        quietly gen double fi_lnk_orig = temp_before_id`r'
        quietly merge m:1 fi_lnk_orig using `fi_acmap', keep(master match) nogenerate
        quietly replace id`r' = idhh * 100 + fi_lnk_iop if temp_singles_indep == 1 & temp_adultchildflag == 1 & temp_before_id`r' > 0 & !missing(fi_lnk_iop)
        drop fi_lnk_orig fi_lnk_iop
    }
    append using `fi_accp'
    format id* %20.0g
    isid idperson
    quietly count if temp_ac_copy == 0 & temp_singles_indep == 1 & temp_adultchildflag == 1 & (idmother > 0 | idfather > 0)
    display as text "ls_ac_hh_copy = 1: " `fi_acn' " adult children, " r(N) " of them with a parent in the EUROMOD household; " `fi_acc' " copies of the other members of their original households."
}


/*------------------------------------------------------------CHECK below
This code sorts households into:
Singles households
→ exactly one flexible adult (lone parent or single adult)
Couples households
→ exactly two flexible adults (couple)
Households that should be dropped
→ households with no flexible adults (students, children, non-participants)
It also performs consistency checks to ensure no impossible households exist (e.g. households with both singles and couples, or >2 flexible workers).
*/

bysort idhh: egen temp_with_singles=total(temp_singles), missing  //missing as 0
replace temp_with_singles=(temp_with_singles>0)   //dummy of at least one family member is "singles"

bysort idhh: egen temp_with_couples=total(temp_couples), missing
replace temp_with_couples=(temp_with_couples>0)   //dummy of at least one family member is "couples"
count if temp_singles==1 & temp_n_ch>0 //332 obs 

//check whether a not flexible individual can have temp_with_couples=1 and temp_with_singles=1 at the same time : no such cases 
su dag if temp_with_singles==1 &temp_with_couples==1 &temp_not_flexible==1  //they are <16 and either pre-school or student
tab les if temp_with_singles==1 &temp_with_couples==1 &temp_not_flexible==1  //they are <16 and either pre-school or student
***
su temp_singles temp_couples temp_not_flexible if temp_with_singles==1 &temp_with_couples==1  //this shows singles, couples, and not flexible individuals can all live together

count if temp_with_singles==1 &temp_with_couples==1  //0 obs

//count if there are more than one flexible workers (lone parent+child aged between 16 and 18 and not student) in a "singles"' household
gen worker_count=(temp_not_flexible==0)
bysort idhh: egen number_workers_singleshh=total(worker_count) if temp_singles==1, missing
su number_workers_singleshh
count if number_workers_singleshh>1 & temp_singles==1   //0 obs
//duplicates report idhh if number_workers_singleshh>1 & temp_singles==1  

//check there are no more than TWO flexible workers in a "COUPLES"' household
bysort idhh: egen number_workers_coupleshh=total(worker_count) if temp_couples==1, missing
su number_workers_couples
count if number_workers_coupleshh>2 & temp_couples==1   //0 obs
drop if number_workers_coupleshh>2 & temp_couples==1 //new in "using original hhs"
drop if number_workers_coupleshh<2 & temp_couples==1 //0 obs dropped 
assert number_workers_coupleshh==2 if temp_couples==1

duplicates report idperson  //count how many unique individuals there are

count if temp_p_student //16 obs 
//dropping
drop if temp_with_singles==1 &temp_with_couples==1  //0 obs dropped
duplicates report idperson  //count how many unique individuals there are

*Given the no. of hhs (lone parent+child aged between 16 and 18 and not student) is small, drop them
drop if number_workers_singleshh>1 & temp_singles==1   //0 obs dropped
duplicates report idperson  //count how many unique individuals there are

assert number_workers_singles==1 if temp_singles==1
drop worker_count number_* //22/1/2021
gen temp_alt_n=(temp_with_singles==1 & temp_with_couples==0) //dummy of individuals that should have n alternatives
gen temp_alt_nsq=(temp_with_couples==1)   //dummy of individuals that should have n^2 alternatives
gen temp_drop=(temp_with_singles==0 & temp_with_couples==0)  //dummy of individuals that can be dropped from EUROMOD input data because they are neither singles nor couples and do not live with singles or couples
assert temp_not_flexible==1 if temp_drop==1  //check that all individuals who will be dropped are not flexible
assert temp_alt_n+temp_alt_nsq+temp_drop==1

*=======================================================================
*           Labour supply alternatives
*=======================================================================
drop if temp_drop==1  //to reduce the burden of EUROMOD
duplicates report idperson  //count how many unique individuals there are

* create columns with imputed alternatives (same for everyone who is labour supply flexible)
// FI adaptation (2026-09-29, tiinasav): as in script 1, the alternatives'
// hours come from the representative-hours globals (0, lhw_rep_1_g ...
// lhw_rep_3_g) rather than from levelsof on the observed temp_lhw_dobs_g,
// which would silently drop an alternative if nobody in this smaller
// sample were in one bracket. PL's loop:
// foreach gender in 0 1 - levelsof temp_lhw_dobs_gender - one column per level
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
// Due to the way to construct fake id* to cheat EUROMOD, the treatment to "singles" and not flexible individuals is only for the purpose of linking with flexible people in the same hh 
// to provide info for EUROMOD.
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

	    add_partner_variables  "temp_bracket_0 temp_bracket_1 dgn"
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
// FI adaptation (2026-09-29, tiinasav): EUROMOD FI's own yem / yse kept as
// they are, as in script 1. PL rebuilds them here from its PL-only
// components (a real run stopped on "yempj not found"):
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

// FI adaptation (2026-10-07, tiinasav): the part-time wage factor ls_ptf
// (from afterheckman: add_wage08_FI.do, 1 with the Heckman wage) for
// alternatives under ls_java_min_hours_ft hours, as script 1 and Java's
// Person.getHourlyWageRate. PL: yivwg*lhw_`m'`f'*4.3 below.
capture confirm variable ls_ptf
if _rc != 0 gen double ls_ptf = 1
tempvar fi_pt
gen double `fi_pt' = cond(lhw_`m'`f' > 0 & lhw_`m'`f' < ${ls_java_min_hours_ft}, ls_ptf, 1)
// FI adaptation (2026-12-04, tiinasav): 4.3 -> weeks_per_month (00A) in
// the three lines below.
replace yem_`m'`f'=yivwg*`fi_pt'*lhw_`m'`f'*${weeks_per_month} if temp_em==1		   
replace yse_`m'`f'=0 if temp_em==1 

replace yse_`m'`f'=yivwg*`fi_pt'*lhw_`m'`f'*${weeks_per_month} if temp_se==1                     
replace yem_`m'`f'=0 if temp_se==1 

// for non-workers' counterfacual states, assume all income are employed income
replace yem_`m'`f'=yivwg*`fi_pt'*lhw_`m'`f'*${weeks_per_month} if temp_nonworker==1	
replace yse_`m'`f'=0 if temp_nonworker==1
// FI adaptation (2026-10-15, tiinasav): drop fi_pt. A do-file keeps its
// tempvars (__000000 etc.) until it ends, so each pass's fi_pt was saved
// into individuals_wage-dropped_sample and clashed with the tempvars of
// adult children 3's programs (2026-10-15: r(110) "variable __000000
// already defined").
drop `fi_pt'
  }
}
// FI adaptation (2026-11-16, tiinasav): the household copies of
// ls_ac_hh_copy (after the split above) keep their observed hours and
// earnings in every alternative - the lines above give a person who is not
// flexible 0 hours and the earnings of 0 hours.
forvalues m=0/$n_workchoices {
    forvalues f=0/$n_workchoices {
        quietly replace lhw_`m'`f' = lhw if temp_ac_copy == 1
        quietly replace yem_`m'`f' = yem if temp_ac_copy == 1
        quietly replace yse_`m'`f' = yse if temp_ac_copy == 1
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
/*
foreach var of varlist idhh idperson idpartner idfather idmother lhw yem yse {
	quietly rename `var' obs_`var'
}

*/
preserve
drop idhh_* idperson_* idpartner_* idfather_* idmother_*  lhw_* yem_* yse_* temp_choicehh_*
fi_save full_info-dropped_sample,replace // FI adaptation (2026-09-29, tiinasav): FUSE-safe fi_save
restore
fi_save beforeReshape-dropped_sample.dta,replace // FI adaptation (2026-09-29, tiinasav): FUSE-safe fi_save


*=======================================================================
*            Reshaping data 
*=======================================================================

use beforeReshape-dropped_sample.dta, clear

keep  temp_idorigperson2 idhh_* idperson_* idpartner_* idfather_* idmother_*  lhw_* yem_* yse_* temp_choicehh_*

local reshapevbles = "idhh_ idperson_ idpartner_ idfather_ idmother_  lhw_ yem_ yse_ temp_choicehh_"
reshape long `reshapevbles', i(temp_idorigperson2) j(temp_option) string

duplicates report temp_idorigperson2  //count how many unique individuals there are
di r(unique_value)

format id* %20.0g 
		foreach var in idhh idperson idpartner idfather idmother  lhw yem yse temp_choicehh  {
		rename `var'_ `var'
}
duplicates report idperson	// no duplicates
duplicates report idhh		

merge m:1 temp_idorigperson2 using full_info-dropped_sample
assert _merge==3
drop _merge
gen ind_option = substr(temp_option,1,1) if dgn==1  //alternative bracket for individual male
replace ind_option = substr(temp_option,2,1) if dgn==0 //alternative bracket for individual female
destring ind_option, replace

gen temp_choice=(ind_option==temp_bracket_0) if dgn==0  //dummy for female individual choice
replace temp_choice=(ind_option==temp_bracket_1) if dgn==1  //dummy for male individual choice
drop ind_option

destring temp_option, gen (temp_seq)
//check data structure 
gsort temp_idorigperson2 temp_seq //Place observations in ascending order of temp_seq within ascending order of original person id
bysort temp_idorigperson2:egen temp_seq2=seq() //give each working regime a label from 1 to $n_choice^2
assert lhw==0 if temp_not_flexible==1 & temp_ac_copy != 1  //not flexible persons should have zero hours of work // FI adaptation (2026-11-16, tiinasav): except the household copies of ls_ac_hh_copy, which keep their observed hours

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
di r(unique_value)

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
// FI adaptation (2026-09-29, tiinasav): PL's own variables (bcc bchunlp
// bma ysv) replaced by fi_ls_ben_b1 (FI master-elast.do), as in script 1;
// empty until FI's non-simulated benefits are classified.
if "${fi_ls_ben_b1}${fi_ls_ben_b2}${fi_ls_ben_b3}" == "" {
    display as text "WARNING: fi_ls_ben_b1/b2/b3 are empty - benefit assumptions 2(B1)-2(B3) not applied."
}
foreach var of global fi_ls_ben_b1 {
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
foreach var of global fi_ls_ben_b2 { // FI adaptation (2026-09-29, tiinasav): fi_ls_ben_b2 (FI master-elast.do), as in script 1 - PL: bed bsaot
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
// FI adaptation (2026-09-29, tiinasav): as in script 1 - PL's own line is
// drop if pdi00>0 | pdinw>0 & (temp_singles==1|temp_couples==1)
// which, as & binds tighter than |, drops everyone with pdi00>0 (also
// not-flexible household members) but only flexible persons with pdinw>0.
// FI: each variable in fi_ls_ben_b3 (FI master-elast.do), with PL's stated
// rule - flexible persons only.
// FI adaptation (2026-10-16, tiinasav): the recipient's partner in a
// flexible couple is dropped too (user decision 2026-10-16). Dropping only
// the recipient left the partner in the sample with a household whose
// income lacks the recipient's, and with household options that still
// list the recipient's hours. One flexible couple per household at most
// (number_workers_coupleshh == 2 above), so the partner is the other
// temp_couples == 1 person of the same temp_idorighh. Applies to every
// fi_ls_ben_b3 variable, pdi00 included.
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
        display as error "adult children 1: `v' missing before the fi_ls_pens_pt drop."
        exit 111
    }
}
tempvar fi_pp fi_ppc fi_ppt
quietly gen byte `fi_pp' = 0
foreach var of global fi_ls_pens_pt {
    capture confirm variable `var'
    if _rc != 0 {
        display as error "adult children 1: `var' (fi_ls_pens_pt, 00A) is not in the data."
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
 
//////////////////////////////////////////////////////////////
//Now after benefit correction, check data structure again  //
//////////////////////////////////////////////////////////////
gen d=1
bysort temp_idorigperson2: egen count=total(d)
su count
drop if count!=($n_choices)^2 &temp_alt_nsq==1
drop if count!=($n_choices) &temp_alt_n==1

duplicates report temp_idorigperson2  //count how many unique individuals there are
di r(unique_value) //

drop d count
gsort temp_idorigperson2 temp_seq //Place observations in ascending order of temp_seq within ascending order of original person id
assert lhw==0 if temp_not_flexible==1 & temp_ac_copy != 1  //not flexible persons should have zero hours of work // FI adaptation (2026-11-16, tiinasav): except the household copies of ls_ac_hh_copy, which keep their observed hours

bysort temp_idorigperson2: egen double mean_choicehh=mean(temp_choicehh)  //compute the mean of flag of hh choice for the same individual
assert mean_choicehh==1/($n_choices)^2 if temp_couples==1 //for an individual in a flexible couple, 1 option is chosen from ($n_choices)^2 options
assert mean_choicehh==1/($n_choices) if temp_singles==1  //for an individual in "singles", 1 option is chosen from $n_choices options
assert lhw!=. & yem!=. & yse!=. if temp_singles==1|temp_couples==1 //make sure lhw, yse, yse are not missing for sample to be included in labour supply estimation

drop mean_choicehh

/*
//@@@ tax compliance assumption #1@@@
//assume full tax compliance, set yseev and ysenr to 0 and hence set TCA off in EUROMOD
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
// FI adaptation (2026-11-17, tiinasav): memadd() - with 00A's
// ls_ub_member 1 the fund membership model is estimated on this chain's
// observed recipients and those of the standard chain, which script 1
// saved (memsave; user decision 2026-11-17: alone this chain had 110
// recipients, and logit dropped 35 of them for perfect prediction).
fi_ls_unemp_alt, memadd("${local_data}/temp_ub_member_est.dta")

*+++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++
* FI: parental allowance and child home care allowance by hours alternative
*+++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++
// FI adaptation (2026-11-10, tiinasav): as in script 1 (user decisions
// 2026-11-10) - the recipients are not dropped by 2(B3) above, and
// fi_ls_family_alt.ado sets bma, bmamy, bcc and bccmy by hours alternative.
// Details in the ado's header.
// FI adaptation (2026-12-08, tiinasav): one rule only, the family leave the
// whole year or none (user decision 2026-12-08, CHANGES 943); 00A's
// ls_fam_alt 2 (the observed leave in every alternative, work only in the
// other months) removed.
fi_ls_family_alt

*------------------------------------------------------------
* Store information not for EUROMOD for later use
*------------------------------------------------------------	

preserve
keep id* temp*
fi_save temp_file-dropped_sample.dta, replace // FI adaptation (2026-09-29, tiinasav): FUSE-safe fi_save
restore

/*VERY IMPORTANT: PL model does not use yem and yse as other models do. PL splits these income by type because different tax regimes are applied to different types of earnings  
This needs to be chnaged before data enters the model otherwise there will be no diferences in earnings by alternatives */
/////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
// FI adaptation (2026-09-29, tiinasav): PL's split of yem / yse back into
// its PL-only components (yempj yemtj yseag ysebs, the one of each pair the
// person had in the data) removed, as in script 1 - EUROMOD FI reads yem /
// yse themselves, which already hold each alternative's earnings.
// FI adaptation (2026-10-13, tiinasav): the yse half of PL's split
// restored, as in script 1 (user decision 2026-10-13): EUROMOD FI reads
// yem but not yse - in its output yse equals the sum of its parts - so
// each alternative's yse goes into EUROMOD FI's parts (00A's
// ls_yse_parts, in place of PL's yseag / ysebs) in the person's observed
// proportions (fi_yse_parts.ado). Originals kept as temp_<part> for the
// wage2 block below.
fi_yse_parts
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////

fi_save individuals-dropped_sample.dta,replace // FI adaptation (2026-09-29, tiinasav): FUSE-safe fi_save

*=======================================================================
*           create EUROMOD input data
*=======================================================================
*----------------------------------------------------------------------------------------------------
* singles_wage1.dta as input data(Predicted wage for everyone), but not in the EM input folder yet
*-----------------------------------------------------------------------------------------------------	
use individuals-dropped_sample,clear
drop temp*             //This is because as per EUROMOD conventions, some variables should not appear in the input database.
sort idhh idperson
//drop number* ratio* partner_dgn
drop  partner_dgn //ratio*
drop _est_heckman_*
fi_save individuals_wage1-dropped_sample.dta, replace // FI adaptation (2026-09-29, tiinasav): FUSE-safe fi_save

*-------------------------------------------------------------------------------------------------------------
* singles_wage2.dta as input data(Predicted wage for non-workers only), but not in the EM input folder yet
*-------------------------------------------------------------------------------------------------------------	
use individuals-dropped_sample,clear

***************************************************
*// @@@ WAGE IMPUTATION METHOD #wage2@@@
* make predicted wage=yivwg only for non-workers 
*(before this yivwg=predicted wage for everyone)
****************************************************	
// FI adaptation (2026-11-16, tiinasav): "& temp_ac_copy != 1" in the six lines below - the household copies of ls_ac_hh_copy keep their observed earnings
replace yivwg=temp_obs_wage if (temp_em==1|temp_se==1) & temp_ac_copy != 1 //for workers used for the Heckman estimation, wages=actual wages
// FI adaptation (2026-09-29, tiinasav): PL's generic yem / yse block below
// is used, as in script 1 (PL keeps it commented out and applies its
// PL-only component correction instead, removed further down).
//for workers' all states, assume all income are employed income or self-employed income depending which is their major income source in their actual state

// FI adaptation (2026-12-04, tiinasav): PL's 4.3 -> weeks_per_month (00A)
// in the three lines below.
replace yem=yivwg*lhw*${weeks_per_month} if temp_em==1 & temp_ac_copy != 1
replace yse=0 if temp_em==1 & temp_ac_copy != 1

replace yse=yivwg*lhw*${weeks_per_month} if temp_se==1 & temp_ac_copy != 1
replace yem=0 if temp_se==1 & temp_ac_copy != 1

// for non-workers' counterfacual states, assume all income are employed income
replace yem=yivwg*lhw*${weeks_per_month} if temp_nonworker==1 & temp_choice==0 & temp_ac_copy != 1

// FI adaptation (2026-12-08, tiinasav): the work factor of 00A's
// ls_fam_alt 2 (temp_fam_wf, earnings x (12 - leave months) / 12 for the
// family leave recipients) no longer applied here: the rule was removed
// (user decision 2026-12-08, CHANGES 943).

/*VERY IMPORTANT: here's an additional correction of earnings specific for PL model */
/////////////////////////////////////////////////////////////////////////////////////////////////////////////////
// FI adaptation (2026-09-29, tiinasav): PL's "additional correction of
// earnings specific for PL model" removed, as in script 1 - the same wage2
// recomputation on its PL-only components yempj yemtj yseag ysebs; FI's is
// the generic yem / yse block above.
// FI adaptation (2026-10-13, tiinasav): the yse part of that correction
// restored with EUROMOD FI's parts of yse, as in script 1: the recomputed
// yse into ls_yse_parts by the observed shares (temp_<part>).
fi_yse_parts
///////////////////////////////////////////////////////////////////////////////////////////////////////////////////


drop temp*                                                 //This is because as per EUROMOD conventions, some variables should not appear in the input database.
sort idhh idperson

fi_save individuals_wage2-dropped_sample.dta, replace // FI adaptation (2026-09-29, tiinasav): FUSE-safe fi_save

*+++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++
* Correct values for benefits 2/2
*To be precise, no actual correction is done here, the point is to replicate benefits to 
*all alternatives to make a data set called special_partners.dta,
*and append this to the "singles" to make EUROMOD input data
// @@@ BENEFITS COUNTERFACTUAL ALLOCATION: ASSUMPTION #1 @@@
*+++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++

*loop through wage1, wage2:export as em input file, then run EM, then save output in the result folder for labour supply estimation, 
*named "IT_individuals_output_wage`i'"

// FI adaptation (2026-10-07, tiinasav): only the wage imputation method in
// use ($impmethod, 00A) - PL builds both (foreach i in 1 2) although its
// master uses method 1 only; the second pass doubled this script's run time.
*PL original: foreach i in 1 2{
foreach i in $impmethod { 
//local i=1
use individuals_wage`i'-dropped_sample,clear
// FI adaptation (2026-11-11, tiinasav): fi_em_export - the work history liwwh in months in the EUROMOD input (EUROMOD's unit), years stay in memory
fi_em_export "${em_input}/${file_input}.txt", replace nolabel delim(tab) //create input data for EUROMOD // FI adaptation (2026-09-29, tiinasav): forward slashes (PL's backslash stops the macro from expanding) and FUSE-safe fi_export_delimited
sort idhh
format id*  %20.0g
capture drop ch* // FI adaptation (2026-09-29, tiinasav): capture - after the export this has no effect (as in PL), and a wildcard matching nothing would stop the script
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
fi_em_import "${em_output}/${file_output}.txt"                                                            //import data from txt file in output folder // FI adaptation (2026-09-29, tiinasav): forward slashes
fi_save individuals_output_wage`i'-dropped_sample,replace // FI adaptation (2026-09-29, tiinasav): FUSE-safe fi_save

// FI adaptation (2026-10-15, tiinasav): no PL counterpart. 00A's
// ls_unemp_alt = 2 (user decisions 2026-10-15): the adjusted unemployment
// benefit (soviteltu) at part-time hours, which EUROMOD FI_2021 does not
// compute. The run above is the first one: fi_ls_unemp_level.ado saves
// each person's full monthly allowance at 0 hours from it, and
// fi_ls_unemp_adj.ado gives the part-time rows their adjusted months of
// receipt; EUROMOD then runs a second time and its output replaces the
// first one's. The elasticity runs reuse ub_level_wage`i'-dropped_sample.
if ${ls_unemp_alt} == 2 {
    fi_ls_unemp_level, wagefile(individuals_wage`i'-dropped_sample) tempfile(temp_file-dropped_sample) saving(ub_level_wage`i'-dropped_sample)
    use individuals_wage`i'-dropped_sample, clear
    quietly merge 1:1 idperson using temp_file-dropped_sample, keepusing(temp_idorigperson2) assert(match) nogenerate
    fi_ls_unemp_adj using ub_level_wage`i'-dropped_sample
    drop temp*
    sort idhh idperson
    // FI adaptation (2026-11-11, tiinasav): fi_em_export - the work history liwwh in months in the EUROMOD input (EUROMOD's unit), years stay in memory
    fi_em_export "${em_input}/${file_input}.txt", replace nolabel delim(tab)
    capture erase "${em_output}/${file_output}.txt"
    fi_run_euromod
    // FI adaptation (2026-11-11, tiinasav): fi_em_import - EUROMOD's output with liwwh back in years (see fi_em_export.ado)
    fi_em_import "${em_output}/${file_output}.txt"
    fi_save individuals_output_wage`i'-dropped_sample,replace
}

}


log close
