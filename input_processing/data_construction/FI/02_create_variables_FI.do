/*******************************************************************************
* PROJECT:              SimPaths EU
* DO-FILE NAME:         02_create_variables.do
* DESCRIPTION:          Creates variables from SILC.  
********************************************************************************
* COUNTRY:              FI
* DATA:         	    EU-SILC panel dataset  
* AUTHORS: 				Claire Fenwick, Daria Popova, Ashley Burdett,
* 						Aleksandra Kolndrekaj, Tiina Sävilammi
* LAST UPDATE:          December 2026 TS
********************************************************************************
* NOTES:				This do-file creates the main variables used in SimPaths
*						from EU-SILC variables, and imposes consistency with
* 						simulation assumptions as noted in 00A_master_conditions_FI.do.
*
* 						INPUT:  ${country}-SILC_pooled_all_obs_01.dta
*								(person-level panel, output of 01_prepare_pooled_data)
*
* 						OUTPUT:
* 						  Data: $dir_data/02_pre_drop.dta (pre-cutoff snapshot,
* 						        before the "keep if swv >= first_sim_year - 1"
* 						        filter near the end of this file)
* 						        $dir_data/${country}-SILC_pooled_all_obs_02.dta
* 						        (final output - post-cutoff, this is what
* 						        03_create_benefit_units_FI.do reads as its own INPUT)
* 						    Key variables created:
* 						    dag       — age (RX010 or PX020-based)
* 						    dgn       — gender (0=female, 1=male)
* 						    deh_c3/4  — education (3/4-category ISCED)
* 						    les_c3/4  — activity status (3-cat: empl/stud/not-empl;
* 						               4-cat: adds retired)
* 						    dlltsd    — disability (long-term sickness/disability)
* 						    dlrtrd    — retired dummy
* 						    lhw       — usual weekly hours of work
* 						    dhe       — self-assessed health (1–5 scale)
* 						    dagpns/dagpns_y/dagpns_y1 — at/reaching statutory pension age
* 						    dimxwt    — individual cross-sectional weight (rescaled RB060)
* 						    sprfm     — female fertile age dummy
* 						    dcpst     — partnership status
* 						    ded       — in initial education spell
* 						    drgn1     — NUTS2 region (4 NUTS2012 groups,
* 						                numbered to match EUROMOD's own
* 						                donor-file region variable)
* 						    CPI       — HICP price index (base 2015=100)
* 						    yplgrs_annual — gross annual employment income (real)
* 						    moecd_eq  — modified OECD household equivalence scale
* 						    dls, financial_distress, econ_realequivinc,
* 						    log_income, econ_poverty, econ_benefits, lhw_c5 —
* 						               wellbeing / financial distress inputs
* 						               (WELLBEING section, added 2026-10-15)
*
* 						  Excel: $dir_work/flag_descriptives.xlsx  (sheet: ${country})
* 						    Counts and percentages for each data-consistency adjustment
* 						    and imputation applied during variable construction:
* 						    health imputation, retirement enforcements, hours/status
* 						    consistency fixes, disability override, education imputation,
* 						    wage imputation, age imputation (16 adjustment categories).
*
* 						-9 for missing values.
* 						"upid uhid year" uniquely identifies observations in the
* 						loaded dataset.
*
* 						FI adaptation (2026-07-08, tiinasav): the country-by-country
* 						"things to change" checklist (CPI, wages, weights, regions,
* 						country code, pension age, fertility age cutoff) has moved to
* 						00_master_data_set_construction_FI.do, alongside the other
* 						country-specific settings for this pipeline.
*
* TO DO:
*******************************************************************************/

* FI adaptation (2026-09-25, tiinasav): start time of this script, for the run time
* shown in 02B_panel_summary_FI.do's report (computed right before that call).
global rt_start_dc02 = clock("`c(current_date)' `c(current_time)'", "DMYhms")
cap log close
// FI adaptation (2026-08-31, tiinasav): enabled at the user's request (was
// commented out, inherited unchanged from PL) - FUSE-safe capture+shell
// rm+retry pattern, same as every save/export in this pipeline (see
// CLAUDE.md's Read-Only-Save Workaround) and already used this same way
// in regression_estimates/FI/07_reg_retirement_FI.do. cap mkdir first
// since $dir_log is never created elsewhere for this pipeline.
cap mkdir "${dir_log}"
capture log using "${dir_log}/02_create_variables.log", replace
if _rc != 0 {
	shell rm "${dir_log}/02_create_variables.log"
	log using "${dir_log}/02_create_variables.log", replace
}

//cd "${dir_data}"

set seed 1104

// FI adaptation (2026-12-04, tiinasav): weeks_per_month (00A) converts
// weekly hours to monthly hours in the hourly wage block below; stop with a
// clear message if 00A has not been run in this Stata session.
if "${weeks_per_month}" == "" {
	display as error "02_create_variables_FI.do: global weeks_per_month not set - run 00A_master_conditions_FI.do first (in this same Stata session)."
	exit 198
}
// FI adaptation (2026-12-21, tiinasav): dir_do (00A) locates
// dc_check_rows_FI.do, the row check called after the merges below.
if "${dir_do}" == "" {
	display as error "02_create_variables_FI.do: global dir_do not set - run 00A_master_conditions_FI.do first (in this same Stata session)."
	exit 198
}

// FI adaptation (2026-07-03, tiinasav): vars_05_20 not needed for FI. FI uses a
// single 2006-2024 GESIS panel (survey waves; interview year stm reaches back
// to 2005 for the 2006 wave's respondents) where pl030/rb210/pe040/pl051 are
// consistent throughout. The PL version patched a gap between two separate
// panel releases; that gap does not exist in the FI panel. Files removed
// from extra_var_info/.
// do "$dir_do/extra_var_info/vars_05_20_${country}.do"

* Load data 
use "$dir_data/${country}-SILC_pooled_all_obs_01.dta", clear

lab def dummy 1 "yes" 0 "no"


/**************************** DATA COLLECTION WAVE ****************************/
/* 
swv >> used to set the panel. The variable 'year' is unique to this 
cumulative dataset made by GESIS, not the EU-SILC panel. pb010/hb010/db010/rb010 
is the original 'year of the survey' variable. 
*/
gen swv = year

lab var swv "Data collection wave"

fre swv


/*********************** YEAR OF THE PERSONAL INTERVIEW ***********************/
/* 
stm: year of the personal interview (pb110) or year of the household 
interview could be used (hb060) 
*/
gen stm = pb110

lab var stm "Interview year"

sort upid uhid year 

* Assign missings year of the personal interview
sort uhid upid year

bysort uhid year: egen pb110_max = max(pb110)
replace stm = pb110_max if missing(stm)

drop pb110_max

* Any futher missing values are filled in using the household interview variable
replace stm = hb060 if missing(stm)

fre stm

// FI adaptation (2026-07-03, tiinasav): PL data had swv == stm for all obs.
// FI has 771 obs, confined to the 2006 data-collection wave only (not the
// full 2006-2024 panel), where stm (interview year - see Table 13's own
// docstring in 02B_panel_summary_FI.do, which uses this same variable for
// dag = stm - rb080) differs from swv (the survey/data-collection wave
// year - just the calendar year, gen swv = year above), always
// stm = swv - 1. CONFIRMED (2026-07-15, see diagnostic below): two
// distinct mechanisms, not one:
//   - 601 obs (78%): pb100 == 4 (Oct-Dec personal interview quarter) — a
//     late-year interview pooled into the following year's wave.
//   - 170 obs (22%): pb110 (and therefore pb100) is missing entirely for
//     these obs — stm was filled by the household-level fallback above
//     (pb110_max within uhid/year, or hb060), unrelated to interview timing.
// No early-January cases (pb100 == 1) occur in either group, refuting the
// original hypothesis this comment used to state. Not an error - stm
// retains the best available interview-year information; more accurate for
// age computation than swv would be.

count if swv != stm
tab swv stm if swv != stm
/*
      Data | Interview
collection |    year
      wave |      2005 |     Total
-----------+-----------+----------
      2006 |       771 |       771 
-----------+-----------+----------
     Total |       771 |       771 
*/
// FI adaptation (2026-07-15, tiinasav): breaks down the 771 mismatches above
// by interview quarter; missing pb100 = no personal interview record at all
// (stm filled via household-level fallback, see comment above).
gen stm_swv_diff = stm - swv
tab stm_swv_diff pb100 if stm_swv_diff != 0, missing
/* 
stm_swv_di |         pb100
        ff |         4          . |     Total
-----------+----------------------+----------
        -1 |       601        170 |       771 
-----------+----------------------+----------
     Total |       601        170 |       771 
*/

drop stm_swv_diff

/******************************** INTERVIEW DATE ******************************/
/* 
The exact date of interview is not available in EU-SILC (no day recorded, only 
the quarter and the year of the personal interview). Therefore date is made so 
that all interviews happened on the 1st of the last month in the quarter. e.g. 
an interview recorded as taking place in January, February, March, 2015 is 
recorded in Int_Date as 1st March 2005. Any missing variables in the quarter 
have been reported as 06 (June) as it is in the middle of the year, and any 
missing variables in the year have been recorded as the year the survey 
took place. 
*/
gen intdatd_dv = 01 

gen intdatm_dv = 00
replace intdatm_dv = 03 if pb100 == 1
replace intdatm_dv = 06 if pb100 == 2
replace intdatm_dv = 06 if pb100 == .
replace intdatm_dv = 09 if pb100 == 3
replace intdatm_dv = 12 if pb100 == 4

gen intdaty_dv = 0000
replace intdaty_dv = pb110
replace intdaty_dv = year if intdaty_dv == .
gen Int_Date = mdy(intdatm_dv, intdatd_dv, intdaty_dv) 
format Int_Date %d

lab var Int_Date "Interview Date"

fre Int_Date


/**************************** HOUSEHOLD IDENTIFIER ****************************/
/* 
In the original EU-SILC longitudinal wave files, a household is identified 
with the Household ID variable px030/db030/hb030/rb040, in this dataset - 
created from the cumulative longitidutional dataset by GESIS - the variable 
uhid uniquely identifies households.
*/
clonevar idhh = uhid 

lab var idhh "Household identifier"

destring idhh, replace ignore($country)
format idhh %-18.0g

bysort year: sum idhh 


/********************************* INDIVIDUALS ID *****************************/ 
/* 
In the original EU-SILC longitudinal wave files, a person is identified with 
the variable rb030/pb030 (their personal ID) in this dataset - the cumulative 
longitidutional dataset - the created variable upid uniquely identifies 
observations. 
*/
clonevar idperson = upid
 
lab var idperson "Unique cross wave identifier"

destring idperson, replace ignore($country)
format idperson %-20.0g

bysort year: sum idperson


/******************************** SET PANEL ***********************************/
duplicates report year idperson 

/*
Duplicates in terms of year idperson

--------------------------------------
   Copies | Observations       Surplus
----------+---------------------------
        1 |       452672             0
--------------------------------------

FI adaptation (2026-07-20, tiinasav): in the Finnish EU-SILC data, every
row has Copies = 1 / Surplus = 0 - i.e. no idperson appears in two households
(idhh) in the same year, unlike in the original PL data (shown below for
reference), where 2,580 observations were duplicated in this sense and 1,290
surplus rows were dropped by "duplicates drop swv idperson" below.

Original PL output:
--------------------------------------
   Copies | Observations       Surplus
----------+---------------------------
        1 |       752845             0
        2 |         2580          1290
--------------------------------------

The check and the subsequent "duplicates drop" are kept in place even though
they currently drop nothing for FI, in case future EU-SILC data updates
introduce people residing in two households within the same year.

The unique identifier of observations is idperson idhh and year not just
idperson year. Therefore need a standard rule to rule out people residing in two
household in a single year, generating two observations for the individual for
that year.
The duplicates command in Stata preserves the first occurence of each duplicate,
so sorting uniquely before runing the duplicates command should ensure the same
dataset is generated everytime the do file is run.
*/

sort upid year uhid // AB: added to ensure drop the same duplicates each time 

duplicates drop swv idperson, force //(1,290 observations deleted)
xtset idperson swv 

sort upid year 


/***************************** DECEASED FLAG **********************************/

gen flag_deceased = 0 
replace flag_deceased = 1 if rb110 == 6 

lab var flag_deceased "FLAG: Individual deied in the previous year"


/********************************* GENDER *************************************/
gen dgn = rb090
recode dgn 2 = 0 	//dgn = 0 is female, 1 is male

lab var dgn "Gender" 
lab define dgn 1 "male" 0 "female"
lab val dgn dgn

sort idperson swv

* Impute as time invariant characteristic
* FI adaptation (2026-07-20, tiinasav): loop bound was hardcoded to 6 (with a
* stale "max length 5 years" comment, inherited from the PL original); now
* driven by $panel_max_waves (00A_master_conditions_FI.do), set to 4 for FI's
* EU-SILC rotation groups, so this generalises to other countries' panel lengths.
* Value copied to a local first: a "${...}" global reference on the same line
* as the loop's opening brace confuses Stata's parser (r(198), "code follows
* on the same line as open brace") - it matches the block-open brace to the
* first "{" on the line, which is the one inside "${panel_max_waves}".
local panel_max_waves = ${panel_max_waves}
forvalues i = 1/`panel_max_waves' {
	
	replace dgn = l`i'.dgn if missing(dgn) & ///
		!missing(l`i'.dgn) & idperson == l`i'.idperson 
		
}

fre year dgn
// FI adaptation (2026-07-20, tiinasav): replaced "bysort year: sum dgn" with
// tabstat - same reasoning as for idhh/idperson above (one compact table
// instead of a repeated block per year); mean here is meaningful (share male)
tabstat dgn, by(year) statistics(n mean) format(%9.3f) columns(statistics)  


/********************************* ID PARTNER *********************************/ 
/* 
Dataset quirks: the original variable that identifies an individual's
partner in the EU-SILC is rb240/pb180. However, GESIS made a new unique personal 
identifier (upid) for all individuals in this cumulative longitudional dataset, 
and as a result rb240 may no longer be unique and does not match-up with upid 
(required for future merging). As upid is simply a combination of urtgrp 
(a variable made by GESIS that identifies the rotational group and dropout year 
an individual belongs to) and the original unique personal identifier (rb030) it 
is possible to update rb240 to be consistent with GESIS's new unique personal 
identifier. Thus, I combine urtgrp and rb240 to ensure idpartner aligns with 
upid and do the same for idfather and idmother. 

Note on the variable: rb240 includes married people and partners in a 
consensual union (with or without a legal basis).
*/
tostring rb240, replace format(%18.0g) 
gen idpartner = (urtgrp + rb240)
destring rb240, replace
destring idpartner, replace ignore($country)
replace idpartner = . if rb240 == .

lab var idpartner "Unique cross wave identifier of partner"
recode idpartner . = -9
format idpartner %18.0g


/**************** ID FATHER (includes natural/step/adoptive) ******************/
tostring rb220, replace format(%18.0g)   
gen idfather = (urtgrp + rb220)
destring rb220, replace
destring idfather, replace ignore($country)
replace idfather = . if rb220 == .

lab var idfather "Father unique identifier"
format idfather %18.0g
recode idfather . = -9


/******************* ID MOTHER (includes natural/step/adoptive) ***************/
tostring rb230, replace format(%18.0f)  
gen str30 idmother = (urtgrp + rb230)
destring rb230, replace
destring idmother, replace ignore($country)
replace idmother = . if rb230 == .

lab var idmother "Mother unique identifier"
recode idmother . = -9
format idmother %18.0g

// FI adaptation (2026-12-21, tiinasav): no PL counterpart. Every idfather,
// idmother and idpartner must point to a person in the same wave (swv).
// They join the person's own rotation-group prefix (urtgrp) to the raw id
// of the parent or partner (rb220, rb230, rb240). Links to persons not in
// the wave came from 01 merging different households of two rotation groups
// that share raw ids. A real run stopped here on 2026-12-21 at
// "assert obs_earnings_hourly == 0 if les_c4 != 1 & les_c4 > 0": the
// dependent-child merges further down had added an empty row for each such
// parent. This block first repointed or cleared such links (entry 1011).
// Since 01 no longer compares rows of different rotation groups, a run on
// 2026-12-21 found none, and the repair became a stopping check at the
// user's request (entry 1033): a new link of this kind means a new error
// upstream, which a repair would hide. 01's id check 6 counts the same
// links from the raw ids.
preserve
    keep swv idperson
    duplicates drop swv idperson, force
    gen byte plk_exists = 1
    rename idperson plk_id
    tempfile plk_ids
    save `plk_ids'
restore
local plk_nbad = 0
foreach v in idfather idmother idpartner {
    rename `v' plk_id
    quietly merge m:1 swv plk_id using `plk_ids', keep(master match) nogen
    rename plk_id `v'
    quietly count if `v' > 0 & !missing(`v') & plk_exists != 1
    local plk_n_`v' = r(N)
    if `plk_n_`v'' > 0 {
        display as error "02_create_variables_FI.do: `plk_n_`v'' rows have `v' pointing to a person not in the same wave. First rows:"
        preserve
            quietly keep if `v' > 0 & !missing(`v') & plk_exists != 1
            sort swv idperson
            list swv idperson upid `v' in 1/`=min(20, _N)', sep(0) noobs
        restore
    }
    local plk_nbad = `plk_nbad' + `plk_n_`v''
    drop plk_exists
}
if `plk_nbad' > 0 {
    display as error "02_create_variables_FI.do: `plk_nbad' links point to a person not in the same wave (father `plk_n_idfather', mother `plk_n_idmother', partner `plk_n_idpartner'). The run stops here; see the rows listed above and 01's id check 6."
    exit 459
}
display as text "02_create_variables_FI.do: every idfather, idmother and idpartner points to a person in the same wave."

sort idperson year 


/******************************* AGE ******************************************/ 
/* 
EU-SILC has a number of possible variables that could be used to create age. 
Age at end of inc ref period (px020), age at the time of the interview (rx010), 
as well as year of birth (rb080). 

The choice implies depends on the number of missing values and when you want to 
measure age. 
- px020 Age at the beginning of the calender year of the interview
- rb080 Year of birth
- rx010 Age at the interview

FI adaptation (2026-07-20, tiinasav): fixed the rb080 line above - the PL
original mislabelled it "Age at the end of the calender year of the
interview", which is what dag = stm - rb080 (below) would need to NOT be
an age subtraction. rb080 is year of birth, per the EU-SILC codebook and
per this file's own note a few lines above ("as well as year of birth (rb080)").

Choice will impact the age at which we have information about personal data 
variables and how we deal with new borns. 

If born in the current year and use age at the beginning of the year will get 
individuals with age = -1.
If use age at the end of the calender year, don't get any information for 
individuals with stated age of 16. 

Note that most personal interviews occur in the second quarter of the calender 
year for PL. 

Note that looks like to have a personal interview have to be 16 at the end of 
the previous calender as when rx010 == 16 & px020 is missig so are all fo the 
activity variable. Min(px020) = 16. 

This suggests it is prefereable to use variable rx010 where possible and then 
allow for an upward bias by using the age at the end of the calender year as the 
back up when rx010 is not available. 

Also note that age is top coded at 78.We address this by imposing longitudinal
consistency for those observed turning 78 within their individual panel. For
those who are at least 78 across in all of thier observations, we impute age
randomly drawing from a gender-specific log-normal distribution, with parameters
informed by SHARE data. Longitudinal consistency is also imposed in these
cases.

FI adaptation (2026-07-27, tiinasav): the cap is now $age_max_topcode (80, not
78 - see 00A_master_conditions_FI.do), and the log-normal draw's parameters
come from StatFin population-by-age data rather than SHARE, with the partner
age-gap computed empirically from this dataset's own non-topcoded couples
rather than from SHARE. See the FI-adaptation notes further below (~line
556, ~788) for details and sourcing.
*/

gen dag = stm - rb080
replace dag = rx010 if rx010 != . 
	
lab var dag "Age"

fre dag
tab dag year

* Save raw age (dag) missingness and top-coding diagnostics by year and sex,
* BEFORE any cap is enforced below, for panel_summary HTML (Table 13)
// FI adaptation (2026-07-27, tiinasav): Table 13 stage 2's "${age_max_topcode}+" band (diag_age_groups_by_year.dta,
// saved further below) is built from dag AFTER the cap at line ~417/451 is enforced, so it
// cannot show whether top-coding at $age_max_topcode is a genuine feature of the FI source data or an
// artifact of code inherited from the PL do-file (together with the re-imputation
// below, which assumes top-coding is real). This block captures
// the true raw value and its missingness before any cap, so Table 13 can check that
// assumption instead of just repeating it. If n_gt78 is non-zero in some year, the raw FI
// data is not actually capped at $age_max_topcode and the inherited PL logic may not be needed for FI.
// Age threshold parametrized via $age_max_topcode (00A_master_conditions_FI.do; PL's
// original hardcodes 78, FI is 80 - see CHANGES_TO_CODE.md). The saved column names
// (n_eq77/n_ge78/n_gt78) keep their PL-derived literal names for continuity with older
// runs, even though the values they hold now reflect $age_max_topcode, not literally 77/78.
* FI adaptation (2026-07-28, tiinasav): mean/SD/min of raw dag, pooled across
* sex (by swv only) - added so Table 13's Raw column group can show the same
* Mean/SD/Min columns as its Capped/Imputed groups (previously Raw had only
* Max, no Mean/SD/Min at all - inconsistent headers across the three
* stages). Computed as its OWN preserve/restore, by(swv) only, not by(swv
* dgn) like the block below - a sex-split mean/SD cannot be correctly
* re-pooled into an overall mean/SD later just by summing/maxing, unlike
* n_obs/n_missing/max_age, which the report's own by(swv) re-collapse
* (sum/max) handles correctly regardless of the sex split. Kept as a
* separate top-level preserve rather than nested inside the block below -
* Stata does not support nested preserve within the same do-file scope.
preserve
    collapse (mean) mean_age_raw = dag (sd) sd_age_raw = dag (min) min_age_raw = dag, by(swv)
    tempfile t_rawpooled
    save `t_rawpooled'
restore

preserve
    gen byte obs         = 1
    gen byte age_missing = missing(dag)
    gen byte age_eq77    = (dag == ${age_max_topcode} - 1) if !missing(dag)
    gen byte age_ge78    = (dag >= ${age_max_topcode}) if !missing(dag)
    gen byte age_gt78    = (dag >  ${age_max_topcode}) if !missing(dag)
    collapse (sum) n_obs = obs n_missing = age_missing n_eq77 = age_eq77 ///
             n_ge78 = age_ge78 n_gt78 = age_gt78 (max) max_age = dag, ///
             by(swv dgn)
    merge m:1 swv using `t_rawpooled', nogen
    capture quietly save "${dir_data}/diag_age_topcoding_raw_by_year.dta", replace
    if _rc != 0 {
    	shell rm "${dir_data}/diag_age_topcoding_raw_by_year.dta"
    	quietly save "${dir_data}/diag_age_topcoding_raw_by_year.dta", replace
    }
restore

* FI adaptation (2026-07-27, tiinasav): OPEN QUESTION, not yet resolved - the
* n_ge78/n_gt78 shares saved above are fairly stable across 2004-2020 but
* jump sharply from 2021 onward (roughly 1.3-2.9% ge-cap share in
* 2004-2020 vs. 5.1%/5.0%/6.0%/7.5% in 2021-2024; n_gt78 similarly jumps
* from single digits per year to 231/170/179/556 in 2021-2024 - see Table 13
* in 02B_panel_summary_FI.do). This coincides with EU-SILC's EU-wide 2021
* methodological redesign (IESS Framework Regulation EU 2019/1700), and
* Finland's EU-SILC demographic variables are, per Eurostat, sourced largely
* from population registers - a plausible but UNCONFIRMED explanation is
* that FI's age/date-of-birth construction became more register-based
* (exact register age) rather than interview-based around 2021, dissolving
* a previous interview-response ceiling near age 80. Finland's true 80+
* population share rose only gradually over this period (~0.1pp/year per
* Eurostat), far too little to explain a jump this size by genuine
* demographic change - a data/methodology artifact is more likely. Not
* confirmed against FI-specific Statistics Finland/Eurostat quality reports
* (inaccessible to automated search when this was flagged) - treat as a
* lead for manual follow-up, not a settled finding.

* Enforce top coding at $age_max_topcode
sort idperson swv

* Age is at the cap now but wasn't cap-1 in the person's previous wave, so they were already top-coded (didn't just turn onto the cap)
gen flag_age_topcoded = (dag == ${age_max_topcode} & dag[_n-1] != ${age_max_topcode} - 1 & ///
	idperson == idperson[_n-1])

lab var flag_age_topcoded "FLAG: Age top-coded."

replace dag = ${age_max_topcode} if dag > ${age_max_topcode} & dag != .

* Check age
sort idperson swv 
gen age_dif = dag - dag[_n-1] if idperson == idperson[_n-1] & ///
	swv == swv[_n-1] + 1
	
tab age_dif	
tab rb080 if age_dif > 2 & age_dif != . 
/*
FI adaptation (2026-07-20, tiinasav): in the Finnish data the cutoff is 1943,
not 1942 as in the original PL note below - almost all big jumps in age_dif
come from respondents with rb080 (birth year) in 1940-1943, with 1943 alone
accounting for 48% of them (see tab rb080 above). Same birth-year bottom-coding
phenomenon as in PL, just shifted by a year for FI.

Original PL note: almost all big jumps are due to a sudden change in birth year
to be <= 1942.
*/

drop age_dif

* Impose panel consistency to help overcome possible repeat ages due to
* interview timing
* Trust each person's first observed wave's dag; force every later wave's age
* to be the PREVIOUS wave's already-corrected dag_new + 1, overwriting whatever
* that later wave's raw dag (rb080-derived) said - this removes the birth-year
* bottom-coding noise diagnosed above, since true age must rise by exactly 1
* per year regardless of what a later wave's birth year implies.
gen dag_new = dag
replace dag_new = dag_new[_n-1] + 1 if idperson == idperson[_n-1] & ///
	swv == swv[_n-1] + 1

* Enforce top coding
replace dag_new = ${age_max_topcode} if dag_new > ${age_max_topcode}

gen age_dif = dag_new - dag_new[_n-1] if idperson == idperson[_n-1] & ///
	swv == swv[_n-1] + 1
	
tab age_dif

// FI adaptation (2026-07-01, tiinasav): ensure graphs directory exists before first export
cap mkdir "$dir_graphs"

// FI adaptation (2026-07-20, tiinasav): added "discrete" to both hist calls -
// age is integer-valued, and without it Stata's auto bin width doesn't align
// to whole years, producing a sawtooth/comb artifact (alternating tall/short
// bars) that looks like a real pattern in the data but isn't.
twoway ///
    (hist dag, discrete color(blue%40) lcolor(blue%80)) ///
    (hist dag_new, discrete color(red%40) lcolor(red%80)), ///
    legend(order(1 "dagm" 2 "dag_new" )) ///
    title("Comparison of Age Variables") ///
    xtitle("Age") ytitle("Density") graphregion(color(white)) ///
    name(g_age_orig, replace)
graph export "$dir_graphs/02_age_orig_vs_constructed.png", name(g_age_orig) replace
graph drop _all

/*
The comparison of the distributions shows they are very close - the one 
disparity be a slightly lower mass at the max age which is consistent with 
the error being driven by potential mislabeling of year of birth to year <= 1942
*/

replace dag = dag_new

drop dag_new age_dif

tab dag
fre dag

* Save yearly age-group breakdown for panel_summary HTML (Section 8)
// FI adaptation (2026-07-20, tiinasav): age-structure chart requested for
// panel_summary_FI.do, built from dag AFTER the panel-consistency fix above
// (not the raw, birth-year-noisy dag) - includes mean/sd/min/max alongside
// the age-group shares, as requested for the summary table.
preserve
	gen byte age_grp = .
	replace age_grp = 1 if dag >= 0  & dag <= 15
	replace age_grp = 2 if dag >= 16 & dag <= 24
	replace age_grp = 3 if dag >= 25 & dag <= 49
	replace age_grp = 4 if dag >= 50 & dag <= 64
	replace age_grp = 5 if dag >= 65 & dag <= ${age_max_topcode} - 1
	replace age_grp = 6 if dag >= ${age_max_topcode} & dag != .

	forvalues g = 1/6 {
		gen byte is_g`g' = (age_grp == `g')
	}
	* FI adaptation (2026-07-27, tiinasav): added n_missing (Table 13's
	* Capped column group) - previously only the Raw stage tracked missing
	* dag; this makes the three stages directly comparable on missingness
	* too, not just on the age-band shares.
	gen byte age_missing = missing(dag)
	collapse (sum) n_g1 = is_g1 n_g2 = is_g2 n_g3 = is_g3 ///
		n_g4 = is_g4 n_g5 = is_g5 n_g6 = is_g6 ///
		n_missing = age_missing ///
		(mean) mean_age = dag ///
		(sd) sd_age = dag ///
		(min) min_age = dag ///
		(max) max_age = dag ///
		(count) n_persons = age_grp, by(swv)
	forvalues g = 1/6 {
		gen share_g`g' = n_g`g' / n_persons * 100
	}
	capture quietly save "${dir_data}/diag_age_groups_by_year.dta", replace
	if _rc != 0 {
		shell rm "${dir_data}/diag_age_groups_by_year.dta"
		quietly save "${dir_data}/diag_age_groups_by_year.dta", replace
	}
restore
// FI adaptation (2026-07-20, tiinasav): replaced "bys swv: sum dag" with
// tabstat - one compact table instead of a repeated block per year (unlike
// idhh/idperson, mean/sd here are meaningful since dag is age, not an ID)
tabstat dag, by(swv) statistics(n mean sd min max) format(%9.2f) columns(statistics)
	

* Impute age of those whose age is top-coded at $age_max_topcode

* For those that turn onto the cap in the panel let their age naturally evolve
sort idperson swv
gen turn_78 = (idperson == idperson[_n-1] & dag[_n-1] == ${age_max_topcode} - 1 & dag == ${age_max_topcode})

replace turn_78 = 1 if idperson == idperson[_n-1] & turn_78[_n-1] == 1

replace dag = dag[_n-1] + 1 if turn_78 == 1

* For the remaining top-coded cases
/*
Original PL note: we will impute the ages by randomly drawing from a log
normal charactersized by parameters obtained from SHARE data.

Mean and standard deviation of log age of males and females aged 78+ (SHARE's
own reference age).
			0. male		1. female
    Mean	4.4			4.4
    SD		0.043		0.037

*/

* Flag remaining top-coded observations
gen topcoded78 = 1 if dag == ${age_max_topcode} & turn_78 == 0

* FI adaptation (2026-07-27, tiinasav): quantifies how much of the top-coded
* population each year is resolved deterministically (turn_78 - known from
* panel history, no randomness) vs. randomly (topcoded78 - SHARE/StatFin
* log-normal draw), since Table 13's "Imputed" stage otherwise folds both
* together and could read as if everyone in it was randomly drawn.
* panel_gap flags turn_78 cases where the previous row for that person is
* NOT the immediately preceding survey year (idperson/swv already
* guaranteed to match by turn_78's own construction) - i.e. the person was
* absent from an intervening wave, so the "+1 per wave" stepping used to
* reconstruct their age (line ~543) undercounts the true elapsed years.
preserve
    gen byte resolved_turn78 = (turn_78 == 1)
    gen byte resolved_random = (topcoded78 == 1)
    gen byte panel_gap       = (turn_78 == 1 & swv != swv[_n-1] + 1)
    collapse (sum) n_turn78 = resolved_turn78 n_random = resolved_random ///
             n_panel_gap = panel_gap, by(swv)
    capture quietly save "${dir_data}/diag_topcode_resolution_by_year.dta", replace
    if _rc != 0 {
    	shell rm "${dir_data}/diag_topcode_resolution_by_year.dta"
    	quietly save "${dir_data}/diag_topcode_resolution_by_year.dta", replace
    }
restore

* FI adaptation (2026-07-27, tiinasav): meanlog/sdlog replaced with FI-specific
* values computed from StatFin population-by-age data instead of the
* SHARE-derived (cross-country) constants above - see $age_impute_meanlog_*/
* $age_impute_sdlog_* globals in 00A_master_conditions_FI.do for the source
* and computation.
gen meanlog = .
gen sdlog   = .

replace meanlog = ${age_impute_meanlog_m} if dgn == 1 & topcoded78 == 1
replace sdlog   = ${age_impute_sdlog_m}   if dgn == 1 & topcoded78 == 1

replace meanlog = ${age_impute_meanlog_f} if dgn == 0 & topcoded78 == 1
replace sdlog   = ${age_impute_sdlog_f}   if dgn == 0 & topcoded78 == 1

* Simulate skewed ages imposing truncation

* Calculate the lower bound probability to ensure impute at least the cap age
gen lower_prob = normal((ln(${age_max_topcode}) - meanlog) / sdlog) if topcoded78 == 1

* Draw a uniform random number between lower_prob and 1
sort idperson swv 
gen u_truncated = lower_prob + (1 - lower_prob) * runiform() if topcoded78 == 1

* Generate imputed age
gen dag_sim = floor(exp(meanlog + sdlog * invnormal(u_truncated))) if ///
	topcoded78 == 1
	
* Impose panel consistency 
replace dag_sim = dag_sim[_n-1] + 1 if idperson == idperson[_n-1] & ///
	dag_sim[_n-1] != . 
	
* Populate main age var
replace dag = dag_sim if topcoded78 == 1 & dag_sim >= ${age_max_topcode}

* Enforce top-coding at 100 in line with population projections
replace dag = 100 if dag > 100 & dag != . 
	
drop  meanlog sdlog lower_prob u_truncated 	

count if dag == . 
tab dag 
hist dag, discrete name(g_age_topcode, replace)
graph export "$dir_graphs/02_age_post_topcode.png", name(g_age_topcode) replace
graph drop _all


/************************* REGION (NUTS 1 or NUTS 2) **************************/
// FI adaptation (2026-07-01, tiinasav): The NUTS level used in EU-SILC db040 varies
// by country. Larger countries (e.g. Poland) use NUTS1 (numeric codes); smaller
// countries like Finland use NUTS2 (4-character string codes, e.g. "FI1B").
// Adapt this section for each country accordingly.
/*
ISSUE: Finland's NUTS2 classification changed around 2012.

	Old NUTS2005 (pre-2012, present in EU-SILC data from ~2004-2010):
		FI13 - Itä-Suomi
		FI18 - Etelä-Suomi
		FI19 - Länsi-Suomi
		FI1A - Pohjois-Suomi

	New NUTS2012 (2012 revision, present from ~2007 onward in rotation-panel data):
		FI1B - Helsinki-Uusimaa
		FI1C - Etelä-Suomi
		FI19 - Länsi-Suomi      (unchanged across both classifications)
		FI1D - Pohjois- ja Itä-Suomi

	Both classifications appear simultaneously in the backward-selected panel
	because each rotation group's data is taken from its most recent release,
	and releases from different years used different NUTS revisions.

	// FI adaptation (2026-09-04, tiinasav): RESTORED to the full 4 NUTS2012
	// regions, numbered to match EUROMOD's own donor-file region variable -
	// confirmed against the real FI_<year>_std.txt donor files (which report
	// 4 distinct region values, not 3) and against the EUROMOD Finland
	// country report's own NUTS2005->NUTS2012 crosswalk (drgn2 in the report;
	// see CHANGES_TO_CODE.md for the confirmed numbering). Supersedes the
	// 2026-07-01 3-group merge below, which combined FI1B+FI1C into one
	// "southern Finland" group solely to reconcile the pre-2012 NUTS2005
	// codes - that grouping never matched EUROMOD's own numbering, so it is
	// no longer used.
	//
	// NUTS2005 -> NUTS2012 crosswalk (pre-2012 db040 values only; from ~2007
	// onward db040 already reports the NUTS2012 codes directly) and the
	// resulting numbering (matches EUROMOD's donor-file region variable):
	//     drgn1 = 1: FI19               (Länsi-Suomi, unchanged both eras)
	//     drgn1 = 2: FI1B               (Helsinki-Uusimaa - NUTS2012 only,
	//                                    no distinct NUTS2005 predecessor)
	//     drgn1 = 3: FI18 -> FI1C       (Etelä-Suomi, old -> new code)
	//     drgn1 = 4: FI13, FI1A -> FI1D (Itä-Suomi + Pohjois-Suomi -> Pohjois-
	//                                    ja Itä-Suomi, old -> new codes)
	//
	// NOTE: FI1B (Helsinki-Uusimaa) was carved out of old FI18 (Etelä-Suomi)
	// in the 2012 revision and has no separate NUTS2005 predecessor code -
	// pre-2012 db040 cannot distinguish Helsinki-Uusimaa from the rest of old
	// Etelä-Suomi, so pre-2012 observations can never be classified as
	// drgn1 = 2 (old FI18 always maps to drgn1 = 3). This is a genuine
	// limitation of the source classification, not a bug: the finer
	// distinction did not exist before 2012.
	//
	// NOTE 2 (2026-09-04, tiinasav): a handful of FI18 observations persist
	// into swv == 2010, past where FI13/FI1A cleanly stop (2009) - these are
	// set to drgn1 = -9 (missing) rather than folded into drgn1 = 3, since
	// which of FI1B/FI1C they actually belong to cannot be determined.
	//
	// Superseded 3-group merge (used 2026-07-01 to 2026-09-03, no longer
	// used - kept here only for the historical record):
	//     Group 1 (FI1B): FI18 + FI1B + FI1C  — southern Finland
	//     Group 2 (FI19): FI19                 — Länsi-Suomi (unchanged)
	//     Group 3 (FI1D): FI13 + FI1A + FI1D  — northern and eastern Finland
*/

// FI adaptation (2026-07-01, tiinasav): db040 is a string in FI; cannot use
// clonevar + destring as in PL. Map string NUTS2 codes directly to numeric groups.
// FI adaptation (2026-09-04, tiinasav): restored to 4 groups (see ISSUE note
// above) - numbering matches EUROMOD's own donor-file region variable, not an
// arbitrary internal choice.
gen drgn1 = .
replace drgn1 = 1 if db040 == "FI19"
replace drgn1 = 2 if db040 == "FI1B"
replace drgn1 = 3 if inlist(db040, "FI18", "FI1C")
replace drgn1 = 4 if inlist(db040, "FI13", "FI1A", "FI1D")

// FI adaptation (2026-09-04, tiinasav): a handful of FI18 (old Etelä-Suomi)
// observations persist into swv == 2010, after the 2012 NUTS revision should
// already have superseded that code in the source data (FI13/FI1A show no
// such residual - they stop cleanly after 2009). Rather than force these
// into drgn1 = 3 alongside genuine pre-2012 FI18, treat them as missing:
// unlike the bulk pre-2010 FI18 observations, these few are close enough to
// the classification boundary that whether they belong in FI1B or FI1C
// specifically cannot be determined from db040 alone, and folding them into
// either would be a guess.
replace drgn1 = -9 if db040 == "FI18" & swv == 2010

lab var drgn1 "Region (NUTS2012, EUROMOD-compatible numbering)"
lab define drgn1 ///
	1 "FI19 - Länsi-Suomi" ///
	2 "FI1B - Helsinki-Uusimaa" ///
	3 "FI1C - Etelä-Suomi" ///
	4 "FI1D - Pohjois- ja Itä-Suomi"

lab values drgn1 drgn1

recode drgn1 (. = -9)

fre drgn1
tab drgn1 year, col
bys swv: sum drgn1 if drgn1 > 0

// FI adaptation (2026-08-21, tiinasav): save final generated region (drgn1)
// counts by year for 02B_panel_summary_FI.do's Table 4 - the generated,
// time-consistent region grouping used downstream by the model, as opposed
// to the raw db040 NUTS1/NUTS2 coverage shown in Tables 2-3.
preserve
    gen byte obs = 1
    collapse (sum) n_drgn1 = obs, by(swv drgn1)
    capture quietly save "${dir_data}/diag_drgn1_by_year.dta", replace
    if _rc != 0 {
        shell rm "${dir_data}/diag_drgn1_by_year.dta"
        quietly save "${dir_data}/diag_drgn1_by_year.dta", replace
    }
restore


/******************************** COUNTRY *************************************/
// FI adaptation (2026-09-07, tiinasav): PL's original leaves this
// "gen dct = ." with no replace anywhere - dct (renamed demCountry in
// 05_drop_hholds_slice_and_refactoring_FI.do) is left entirely missing in
// every downstream file, confirmed by a real 06_check_yearly_data_FI.do
// sumstats run showing "demCountry, n=0" for every year. Not fixed in
// PL's own file (out of scope per CLAUDE.md - PL is another country's
// existing codebase) but fixed here: 4 is Finland's own EUROMOD country
// code, per Country.java's own documented EUROMOD country-code table
// (FI("Finland", 4)) - the same table CloneBenefitUnit.java/
// Variables2019b.java/Parameters.java already treat "dct" as a numeric
// donor-matching column against.
gen dct = 4
lab var dct "Country code: $country"


/******************************** UNION ***************************************/
/* 
Generate union variable to indicate if there is a partner in the hh; dun should 
not distinguish between partners with and without legal recognition and thus 
include both cohabiting couples and married couples. 

PB200 - Consensual union 
	1	Yes, on a legal basis	
	2	Yes, without a legal basis	
	3	No

In EU-SILC: a family `nuclei' is constituted when two persons (of either sex) 
choose to live together as a married couple, in a registered partnership, or in 
a consensual union, whether or not they have children; single parents with 
children also constitute a family unit, while people living alone do not, nor do 
groups of unrelated people who choose to share a house together (for example, 
students).
  
Consensual union with a legal basis includes both married couples and registered
partners and without refers to a "de facto" partner. 
Both modalities have to live in the same household in both instances.  
From my understanding, this includes same sex couples. 

In variable construction assume that not married if missing information unless
partner information is missing. 
*/

gen dun = (idpartner > 0)

lab var dun "Has a partner"

* FI adaptation (2026-07-20, tiinasav): comment said "16+", but
* age_form_partnership is 18 in both this file and the PL original - fixed.
* Check age distribution of those with a partner, before the age-18 override below
tab dag if dun == 1

gen flag_young_partnership = (dag < ${age_form_partnership} & dun == 1)

* Override: no partnership below age_form_partnership, regardless of raw idpartner
replace dun = 0 if dag < ${age_form_partnership}

* Final partnered/not-partnered split after the age-18 override
fre dun
* Partnered share by year
tab dun year, col
* Sanity check: dun==0 (no partner) should account for all idpartner==-9 (sentinel)
bys dun: sum idpartner if idpartner == -9
* dun==0 with idpartner>0 = the age-18 override cases (valid partner ID, but too young)
bys dun: sum idpartner if idpartner > 0


/**************************** PARTNER'S AGE ***********************************/ 
/*
To preserve the the empirical relationship between partners ages, we adjust the
individual age imputations using the distribution of the age gap - originally
taken from SHARE data, now computed empirically from this dataset's own
non-topcoded couples (see the FI-adaptation note below, ~line 788). Logic of code:
- Merge in individual age relabelled as partner's age 
- Adjust individual age if in a parnership and for one or both partners all 
observations are top-coded. Three cases: 
	Case A: Female partner top-coded, male partner not/observed turning 78 
				-> Resimulate female age
	Case B: Male partner top-coded, female partner not/observed turning 78 
				-> Resimulate male partner gap 
	Case C: Both partner's top-coded
				-> Resimulate female partner age using simulatd male age as 
				anchor
Impose longitudinal consistency. 
- Merge in new individual ages to update partner age variable. 	

Note, in the future may want to adjust the distributions used to draw from. 
*/

* Merge in individual age relabelled as partner age
preserve

keep swv idperson dag turn_78 topcoded78
rename idperson idpartner
rename dag dagsp 
rename turn_78 turn_78sp 
rename topcoded78 topcoded78sp
capture quietly save "$dir_data/temp_age", replace
if _rc != 0 {
	shell rm "${dir_data}/temp_age.dta"   // FI adaptation (2026-07-01, tiinasav): delete before save because FUSE marks file read-only after merge using
	quietly save "$dir_data/temp_age", replace
}

restore

merge m:1 swv idpartner using "$dir_data/temp_age"

lab var dagsp "Partner's age"

keep if _merge == 1 | _merge == 3
drop _merge

sort idperson swv 
fre dagsp if idpartner > 0  
// FI adaptation (2026-07-20, tiinasav): replaced "bys swv: sum dagsp" with
// tabstat - one compact table instead of a repeated block per year
tabstat dagsp, by(swv) statistics(n mean sd min max) format(%9.2f) columns(statistics)

hist dag, discrete name(g_dag_pre, replace)
hist dagsp, discrete name(g_dagsp_pre, replace)
hist dag if dgn == 0, discrete name(g_dag_f_pre, replace)
hist dagsp if dgn == 1, discrete name(g_dagsp_m_pre, replace)
graph combine g_dag_pre g_dagsp_pre g_dag_f_pre g_dagsp_m_pre, ///
    title("Age distributions (pre partner-age adjustment)") col(2) ///
    name(g_age_pre, replace)
graph export "$dir_graphs/02_age_partner_pre_adj.png", name(g_age_pre) replace
graph drop _all

sort idperson swv

* Update top-coded ages to account for empirical joint age distribution
/*
Original PL note - statistics related to partnership age difference for
couples age 78+ in the SHARE data (Gap = own age - partner's age):

			Mean							Standard	deviation
			dif_age_female   dif_age_male	dif_age_female	dif_age_male

29. Poland	-4.496     	 	4.496			4.944			4.944

NOTE: Could adjust parameters to be the age gap for those 70 to empirically
account for Cases A and B below.

Q: Is there empirical justifcation for using a normal distribution? I image it's
skewed distribution as males are typically older than females?

*/

set seed 123456

* FI adaptation (2026-07-27, tiinasav): replaced the SHARE/Poland-derived
* mean_gap/sd_gap (4.496/4.944, a different country's estimate) with the
* empirical spousal age gap computed directly from this dataset's own
* non-topcoded couples - self-contained (needs no external data source at
* all) and specific to Finland's own sample instead of a cross-country
* proxy. Sample: partnered (dun==1), male respondent (dgn==1, so gap =
* husband's age - wife's age, matching the original framing above) with
* neither partner top-coded (topcoded78==0 & topcoded78sp==0), i.e. both
* ages are genuinely observed, not already needing imputation themselves.
* Checked whether StatFin offers a table with the age-gap distribution for
* existing (not just newly married) couples - table 12c5 (Perheet) doesn't
* expose it, and the only table that does (121g, solmitut avioliitot) only
* covers newly contracted marriages, which would carry the same
* generation-mismatch problem SHARE's cross-country estimate already had.
// FI adaptation (2026-07-27, tiinasav): topcoded78/topcoded78sp are coded
// 1 vs. missing (gen ... = 1 if ..., inherited PL style - see line ~559),
// never literally 0, so "not top-coded" must be checked with missing(),
// not == 0 (which would never match anything and left gap_sample always
// false, emp_gap always missing, and the regression below erroring with
// "no observations").
quietly gen byte gap_sample = (dun == 1 & dgn == 1 & missing(topcoded78) & missing(topcoded78sp) & dagsp != .)
quietly gen double emp_gap = dag - dagsp if gap_sample == 1
quietly summarize emp_gap
display "Empirical spousal age gap (husband - wife), non-topcoded couples: N=" r(N) " mean=" r(mean) " sd=" r(sd)
local emp_mean_gap = r(mean)
local emp_sd_gap   = r(sd)

* FI adaptation (2026-07-27, tiinasav): skewness/kurtosis for the original
* PL/SHARE note's own question about whether a normal distribution is
* justified - see hist below and Table 14 for the rendered figure/values.
quietly summarize emp_gap, detail
local emp_skew = r(skewness)
local emp_kurt = r(kurtosis)
display "Skewness=" `emp_skew' " Kurtosis=" `emp_kurt' " (normal = 0 / 3)"

* FI adaptation (2026-08-24, tiinasav): one observation per idperson - his
* first survey year as a partnered, non-top-coded man - instead of every
* gap_sample==1 person-year. For an unchanged couple the age gap barely
* moves from one survey year to the next (both partners simply age by one
* year), so a second, third, ... person-year for the same man is not new
* information about the population age-gap distribution, it is close to
* the same value derived again - pseudo-replication. The 2026-08-20
* vce(cluster idperson) fix below corrected the resulting STANDARD ERRORS
* for the repeated measurement but left the point estimate itself built
* from the duplicated rows; one row per man removes the duplication at its
* source instead, so clustering is no longer needed. sum(gap_sample) is a
* running count within each idperson's rows (already sorted by swv at line
* 902) - it equals 1 exactly at that man's first gap_sample==1 row,
* wherever in his panel that falls, so someone whose first-ever appearance
* in the data is NOT gap_sample-eligible is still picked up correctly at
* his first eligible year rather than being dropped entirely. Note: this
* does not distinguish a continuing couple from a remarriage - if
* idperson's partner changes between two non-top-coded years, that later,
* genuinely different couple's gap is dropped along with the duplication,
* since the request was specifically one observation per man, not per
* couple.
bysort idperson (swv): gen byte gap_first_obs = gap_sample == 1 & sum(gap_sample) == 1

* FI adaptation (2026-07-27, tiinasav): regression of the gap on own age
* (dag) - used directly below to predict the gap for the Case A/B/C
* imputation (previously this regression was diagnostic-only and a single
* overall mean_gap/sd_gap constant was used everywhere, echoing the
* original PL note's own uncertainty above, "Could adjust parameters to be
* the age gap for those 70 ..."). Survey year (swv) dropped as a predictor
* per user review of Figures 15/16: the by-age trend (Figure 15) looked
* real, the by-year trend (Figure 16) did not look convincing, so keeping
* swv would add a doubtful predictor without a clear justification. Saved
* for panel_summary HTML (Table 14).
quietly regress emp_gap dag if gap_first_obs == 1
local reg_n     = e(N)
local reg_r2    = e(r2)
local coef_dag  = _b[dag]
local se_dag    = _se[dag]
local p_dag     = 2*ttail(e(df_r), abs(`coef_dag' / `se_dag'))
local coef_cons = _b[_cons]
local se_cons   = _se[_cons]
local p_cons    = 2*ttail(e(df_r), abs(`coef_cons' / `se_cons'))
local resid_sd  = e(rmse)
display "Mean model: N=" `reg_n' " men (one observation per idperson)"

* FI adaptation (2026-07-27, tiinasav): sd_gap is now ALSO age-varying, not
* just mean_gap - visual review of Figure 15's confidence-interval widths
* suggested the constant-SD (homoskedastic) assumption behind resid_sd
* above is not well justified: the gap looks both more volatile and less
* precisely estimated at the youngest and oldest observed ages than in the
* middle of the range. Model: regress ln(residual^2) on dag and dag^2 (a
* standard log-linear heteroskedasticity model - always positive once
* exponentiated back, and free to fall or rise at either end, matching the
* U-ish shape in Figure 15) instead of picking arbitrary age-band cutoffs
* with no statistical basis for where to place them.
predict resid_e if gap_first_obs == 1, residuals
gen double ln_resid_sq = ln(resid_e^2 + 1e-6) if gap_first_obs == 1
gen double dag_sq = dag^2 if gap_first_obs == 1
quietly regress ln_resid_sq dag dag_sq if gap_first_obs == 1
local coef_var_dag   = _b[dag]
local coef_var_dagsq = _b[dag_sq]
local coef_var_cons  = _b[_cons]
local var_r2         = e(r2)
drop resid_e ln_resid_sq dag_sq

* FI adaptation (2026-07-27, tiinasav): bounds of the regression sample's
* own age range - used below to CLIP the anchor age before evaluating the
* (quadratic) variance model. A quadratic can blow up or collapse
* unrealistically once evaluated far outside the range it was fit on,
* which happens for Case C's anchor age (can reach 100, well beyond this
* non-topcoded sample's observed ages).
quietly summarize dag if gap_first_obs == 1
local gap_age_min = r(min)
local gap_age_max = r(max)
local sd_pred_at_min = sqrt(exp(`coef_var_cons' + `coef_var_dag'*`gap_age_min' + `coef_var_dagsq'*`gap_age_min'^2))
local sd_pred_at_max = sqrt(exp(`coef_var_cons' + `coef_var_dag'*`gap_age_max' + `coef_var_dagsq'*`gap_age_max'^2))

preserve
    clear
    set obs 1
    gen n           = `reg_n'
    gen r2          = `reg_r2'
    gen coef_dag    = `coef_dag'
    gen se_dag      = `se_dag'
    gen p_dag       = `p_dag'
    gen coef_cons   = `coef_cons'
    gen se_cons     = `se_cons'
    gen p_cons      = `p_cons'
    gen resid_sd      = `resid_sd'
    gen coef_var_dag   = `coef_var_dag'
    gen coef_var_dagsq = `coef_var_dagsq'
    gen coef_var_cons  = `coef_var_cons'
    gen var_r2         = `var_r2'
    gen gap_age_min    = `gap_age_min'
    gen gap_age_max    = `gap_age_max'
    gen sd_pred_at_min = `sd_pred_at_min'
    gen sd_pred_at_max = `sd_pred_at_max'
    gen mean_gap_used = `emp_mean_gap'
    gen sd_gap_used   = `emp_sd_gap'
    gen skew_gap      = `emp_skew'
    gen kurt_gap      = `emp_kurt'
    capture quietly save "${dir_data}/diag_spousal_gap_check.dta", replace
    if _rc != 0 {
    	shell rm "${dir_data}/diag_spousal_gap_check.dta"
    	quietly save "${dir_data}/diag_spousal_gap_check.dta", replace
    }
restore

* FI adaptation (2026-07-27, tiinasav): graphs for the diagnostic regression
* above - mean gap by own age, and by survey year, each with a simple
* bivariate fitted line (lfit). These are illustrative bivariate trends, not
* the multiple-regression line from the table (which controls for the other
* variable at the same time), so slopes will be close but not identical to
* the reported coefficients.
* FI adaptation (2026-07-27, tiinasav): added 95% CI error bars (rcap) around
* each per-bin mean, from the within-bin SD and n of the underlying raw
* (non-collapsed) gaps - shows how precisely each age/year mean is estimated,
* since bins with few couples (e.g. very old ages, early panel years) can look
* just as "flat" as well-estimated ones on a bare scatter. Bins with a single
* observation have an undefined SD/CI and are plotted as a point with no bar.
* FI adaptation (2026-08-24, tiinasav): these three figures (by-age, by-year,
* histogram below) now draw on gap_first_obs rather than gap_sample, matching
* the regression sample above - keeps the visual justification for the model
* (dag trend real, swv trend not) consistent with the actual sample the model
* is fit on, instead of the larger, pseudo-replicated full panel. Figure 18
* (Case A/B/C boxplot, further below) is unaffected - it plots the
* imputation's own output on the top-coded target rows, not this regression's
* fitting sample.
preserve
    keep if gap_first_obs == 1
    collapse (mean) emp_gap (sd) sd_gap = emp_gap (count) n_gap = emp_gap, by(dag)
    gen ci_hw = invttail(n_gap - 1, 0.025) * sd_gap / sqrt(n_gap) if n_gap > 1
    gen gap_lo = emp_gap - ci_hw
    gen gap_hi = emp_gap + ci_hw
    twoway (rcap gap_lo gap_hi dag) (scatter emp_gap dag) (lfit emp_gap dag), ///
        title("Spousal age gap by own age") ///
        ytitle("Mean age gap (husband - wife)") xtitle("Own age (dag)") ///
        legend(off) name(g_gap_by_age, replace)
    graph export "$dir_graphs/02_spousal_gap_by_age.png", name(g_gap_by_age) replace
    graph drop _all
restore

preserve
    keep if gap_first_obs == 1
    collapse (mean) emp_gap (sd) sd_gap = emp_gap (count) n_gap = emp_gap, by(swv)
    gen ci_hw = invttail(n_gap - 1, 0.025) * sd_gap / sqrt(n_gap) if n_gap > 1
    gen gap_lo = emp_gap - ci_hw
    gen gap_hi = emp_gap + ci_hw
    twoway (rcap gap_lo gap_hi swv) (scatter emp_gap swv) (lfit emp_gap swv), ///
        title("Spousal age gap by survey year") ///
        ytitle("Mean age gap (husband - wife)") xtitle("Survey year") ///
        legend(off) name(g_gap_by_year, replace)
    graph export "$dir_graphs/02_spousal_gap_by_year.png", name(g_gap_by_year) replace
    graph drop _all
restore

* FI adaptation (2026-07-27, tiinasav): histogram of the raw (unconditional)
* gap distribution - answers the original PL/SHARE note's own question
* ("Is there empirical justification for using a normal distribution? I
* image it's a skewed distribution as males are typically older than
* females?"). A normal draw (rnormal(mean_gap, sd_gap)) is still used below
* regardless of what this shows - this is diagnostic only.
preserve
    keep if gap_first_obs == 1
    hist emp_gap, discrete title("Spousal age gap distribution") ///
        xtitle("Age gap (husband - wife)") ytitle("Density") ///
        name(g_gap_hist, replace)
    graph export "$dir_graphs/02_spousal_gap_hist.png", name(g_gap_hist) replace
    graph drop _all
restore

drop gap_sample gap_first_obs emp_gap

* FI adaptation (2026-07-27, tiinasav): mean_gap AND sd_gap are now both
* age-varying predictions, evaluated at each row's known anchor partner's
* age (dagsp) - replacing the single overall constants used previously
* (`emp_mean_gap'/`emp_sd_gap' above, kept only as reference figures in
* Table 13, no longer used here). mean_gap comes from the emp_gap~dag
* regression; sd_gap comes from the ln(residual^2)~dag+dag^2
* heteroskedasticity model above (both fit on the same non-topcoded
* couples). Applied uniformly to whichever partner's age is the known
* anchor: male's age in Cases A/C, female's age in Case B - the regression
* sample itself is husband-only rows by construction (dag = husband's age
* there), but the fitted age trend is applied here regardless of which
* partner's age dagsp holds in a given case. The anchor age is CLIPPED to
* the regression sample's own observed range (`gap_age_min'-`gap_age_max')
* before evaluating either formula, since Case C's anchor age (the male
* partner's own already-imputed age) can reach 100 - well beyond that
* range - and an unclipped quadratic variance term in particular could
* blow up or collapse unrealistically that far outside the fitted data.
gen double dagsp_clip = min(max(dagsp, `gap_age_min'), `gap_age_max') if dagsp != .
gen mean_gap = `coef_cons' + `coef_dag' * dagsp_clip
gen double ln_var_pred = `coef_var_cons' + `coef_var_dag'*dagsp_clip + `coef_var_dagsq'*dagsp_clip^2 if dagsp != .
gen sd_gap = sqrt(exp(ln_var_pred))
drop dagsp_clip ln_var_pred

* Adjust imputed own age accounting for empirical distribution of age gap 

gen dag_sim_orig = dag_sim 

gen dag_sim2 = . 

bysort idperson (turn_78sp): gen turn_78sp_panel = (turn_78sp[_N] == 1)

sort idperson swv 

* Case A: Female top-coded (all obs), Male is NOT
* 	Update: female age = male age - gap
* FI adaptation (2026-07-27, tiinasav): replaced the unconditional
* rnormal(mean_gap, sd_gap) draw - which almost always needed the
* brute-force floor below, piling nearly all Case A females up exactly at
* $age_max_topcode instead of a plausible spread above it (this is exactly
* what the original PL note's own question below flags) - with a
* LEFT-truncated normal draw of the gap. Reasoning: female's true age =
* dagsp - gap must be >= $age_max_topcode, and dagsp <= $age_max_topcode
* here, so gap itself must be <= (dagsp - $age_max_topcode) - a small
* negative (or zero) number, i.e. the wife is (atypically) older than the
* husband. That IS the correct structural implication of "wife topcoded,
* husband not" whenever the husband isn't himself at the cap - but
* mean_gap/sd_gap describe the population's TYPICAL (usually positive)
* gap, so an unconditional draw satisfies this constraint only rarely.
* Truncating the draw at the threshold (same inverse-CDF technique as the
* log-normal age draw earlier in this do-file, mirrored here for a left
* instead of right truncation) draws directly from the feasible region
* instead of drawing an implausible gap and then discarding it via the
* floor. This also unifies the old two branches (dagsp < cap, and dagsp ==
* cap via turn_78sp) into one formula, since the threshold (dagsp -
* $age_max_topcode) is well-defined either way and the old "+" vs "-" split
* at the cap boundary is no longer needed.
gen byte gap_caseA = (topcoded78 == 1 & dgn == 0 & dun == 1 & dagsp != . & ///
	(dagsp < ${age_max_topcode} | (dagsp == ${age_max_topcode} & turn_78sp == 1)))

gen double gapA_thresh = dagsp - ${age_max_topcode} if gap_caseA == 1
gen double gapA_pupper = normal((gapA_thresh - mean_gap) / sd_gap) if gap_caseA == 1
gen double gapA_u      = runiform() * gapA_pupper if gap_caseA == 1
gen double gapA_draw   = mean_gap + sd_gap * invnormal(gapA_u) if gap_caseA == 1

replace dag_sim2 = round(dagsp - gapA_draw) if gap_caseA == 1

* Impose lower bound, brute force - now just a defensive backstop (should
* rarely trigger given the truncated draw above; also catches the rare
* case where the draw underflows to missing at an extreme threshold)
replace dag_sim2 = ${age_max_topcode} if gap_caseA == 1 & (dag_sim2 < ${age_max_topcode} | dag_sim2 == .)

/*
Q (ORIGINAL, now answered - see FI adaptation note above and Table 13's
"Case A/B/C partner age-gap imputation" diagnostic table): Seems to be
almost always forcing the female spouse to be younger than their male
partner even though we know that they aren't => use parameters of the
conditional distribution or run the loop as mentioned above?
A: Yes, confirmed - the diagnostic table shows how often the old
unconditional-draw-then-floor approach would have piled Case A up exactly
at $age_max_topcode. Fixed via the truncated normal draw above.
*/

* Case B: Male top-coded, Female is NOT
* 	Update: male age = female age + gap

* Female partner always < ${age_max_topcode}
replace dag_sim2 = round(dagsp + rnormal(mean_gap, sd_gap)) if ///
    topcoded78 == 1 & dgn == 1 &  dun == 1 & dagsp < ${age_max_topcode}

* Female partner turns ${age_max_topcode}
replace dag_sim2 = round(dagsp + rnormal(mean_gap, sd_gap)) if ///
    topcoded78 == 1 & dgn == 1 &  dun == 1 & dagsp == ${age_max_topcode} & turn_78sp == 1

* Impose lower bound
replace dag_sim2 = ${age_max_topcode} if topcoded78 == 1 & dgn == 1 & dun == 1 & ///
	dagsp < ${age_max_topcode} & dagsp != . & dag_sim2 < ${age_max_topcode}

replace dag_sim2 = ${age_max_topcode} if topcoded78 == 1 & dgn == 1 & dun == 1 & ///
	dagsp == ${age_max_topcode} & turn_78sp == 1 & dagsp != . & dag_sim2 < ${age_max_topcode}

* FI adaptation (2026-07-27, tiinasav): diagnostic only (Table 13) - not a
* logic change. Unlike Case A/C, Case B's "typical" positive gap direction
* already tends to push dagsp + gap above the cap on its own, which is why
* it was never flagged as a bunching problem - this just quantifies that
* for comparison against Case A/C's old pileup rate.
gen byte gap_caseB = (topcoded78 == 1 & dgn == 1 & dun == 1 & dagsp != . & ///
	(dagsp < ${age_max_topcode} | (dagsp == ${age_max_topcode} & turn_78sp == 1)))
gen double gapB_thresh = ${age_max_topcode} - dagsp if gap_caseB == 1
gen double gapB_pold   = normal((gapB_thresh - mean_gap) / sd_gap) if gap_caseB == 1

sort idperson swv


* Impose longitudinal consistency
replace dag_sim2 = dag_sim2[_n-1] + 1 if idperson == idperson[_n-1] & ///
	idpartner == idpartner[_n-1] & dag_sim2[_n-1] != . & topcoded78 == 1 & ///
	turn_78sp_panel == 0

replace dag_sim2 = dag_sim2[_n-1] + 1 if idperson == idperson[_n-1] & ///
	idpartner == idpartner[_n-1] & dag_sim2[_n-1] != . & topcoded78 == 1 & ///
	turn_78sp == 1 & dagsp > ${age_max_topcode}

* Impose longitudinal consistency for own age for those whose partner turns ${age_max_topcode}
* Lagged observations
replace dag_sim2 = dag_sim2[_n+1] - 1 if idperson == idperson[_n+1] & ///
	idpartner == idpartner[_n+1] & dag_sim2[_n+1] != . & turn_78sp[_n+1] == 1

replace dag_sim2 = dag_sim2[_n+2] - 2 if idperson == idperson[_n+2] & ///
	idpartner == idpartner[_n+2] & dag_sim2[_n+2] != . & ///
	turn_78sp[_n+2] == 1 & turn_78sp[_n+1] == 0

replace dag_sim2 = dag_sim2[_n+3] - 3 if idperson == idperson[_n+3] & ///
	idpartner == idpartner[_n+3] & dag_sim2[_n+3] != . & ///
	turn_78sp[_n+3] == 1 & turn_78sp[_n+2] == 0

replace dag_sim2 = dag_sim2[_n+4] - 4 if idperson == idperson[_n+4] & ///
	idpartner == idpartner[_n+4] & dag_sim2[_n+4] != . & ///
	turn_78sp[_n+4] == 1 & turn_78sp[_n+3] == 0


* Case C: Both all obs top-coded ${age_max_topcode}+
* 	Take male partner's imputed age as given and update female partner's age
* FI adaptation (2026-07-27, tiinasav): same truncated-draw fix as Case A
* above, and for the same reason (see the original PL note's own question
* below) - here dagsp (the male partner's own already-imputed age) is
* itself >= $age_max_topcode, so the threshold (dagsp - $age_max_topcode)
* is >= 0; the unconditional draw was violating it most often exactly when
* dagsp was close to the cap (i.e. the male's own imputed age landed near
* $age_max_topcode, which the earlier log-normal draw makes fairly common).
gen byte gap_caseC = (topcoded78 == 1 & topcoded78sp == 1 & dgn == 0 & dun == 1 & dagsp != .)

gen double gapC_thresh = dagsp - ${age_max_topcode} if gap_caseC == 1
gen double gapC_pupper = normal((gapC_thresh - mean_gap) / sd_gap) if gap_caseC == 1
gen double gapC_u      = runiform() * gapC_pupper if gap_caseC == 1
gen double gapC_draw   = mean_gap + sd_gap * invnormal(gapC_u) if gap_caseC == 1

replace dag_sim2 = round(dagsp - gapC_draw) if gap_caseC == 1

/*
Q (ORIGINAL, now answered - see FI adaptation note above and Table 13's
"Case A/B/C partner age-gap imputation" diagnostic table): Again seems
like we might want to use the condition distribution because keeps making
many of the females too young whom will be made ${age_max_topcode} in the
current approach?
A: Yes, confirmed - same fix and same diagnostic table as Case A.
*/

* Impose ower bound - now just a defensive backstop (see Case A note above)
replace dag_sim2 = ${age_max_topcode} if gap_caseC == 1 & (dag_sim2 < ${age_max_topcode} | dag_sim2 == .)

* Impose longitudinal consistency
replace dag_sim2 = dag_sim2[_n-1] + 1 if idperson == idperson[_n-1] & ///
	idpartner == idpartner[_n-1] & dag_sim2[_n-1] != . & ///
	topcoded78 == 1 & topcoded78sp == 1 & dgn == 0 &  dun == 1

* FI adaptation (2026-07-27, tiinasav): quantifies, for Table 13, how often
* the OLD (unconditional-draw-then-floor-clip) approach would have piled
* Case A/B/C's imputed age up exactly at $age_max_topcode, versus how often
* the NEW approach (truncated draw for A/C, unchanged for B) actually does
* after this section's resolution - answers the original PL note's own
* questions on Case A and Case C with real numbers instead of a hunch.
* old_pileup_prob is exact and analytical (no extra random draw needed):
* for A/C it is 1 - gapX_pupper (the truncation's own upper-tail mass is
* exactly the probability the old unconditional draw would have landed in
* the infeasible region); for B it is gapB_pold directly.
preserve
	gen byte final_at_cap = (dag_sim2 == ${age_max_topcode}) if dag_sim2 != .

	gen double old_pileup_prob = .
	replace old_pileup_prob = 1 - gapA_pupper if gap_caseA == 1
	replace old_pileup_prob = gapB_pold       if gap_caseB == 1
	replace old_pileup_prob = 1 - gapC_pupper if gap_caseC == 1

	* FI adaptation (2026-07-27, tiinasav): age_diff = husband's age minus
	* wife's age (same sign convention as emp_gap/mean_gap throughout this
	* file), computed from whichever of dagsp/dag_sim2 holds each partner's
	* age in a given case: Case A (dagsp=husband known, dag_sim2=wife just
	* imputed) and Case C (dagsp=husband's own already-imputed age,
	* dag_sim2=wife just imputed) both give age_diff = dagsp - dag_sim2;
	* Case B (dag_sim2=husband just imputed, dagsp=wife known) gives
	* age_diff = dag_sim2 - dagsp. Used for Table 13's per-case
	* mean/95% CI summary.
	gen double age_diff = .
	replace age_diff = dagsp - dag_sim2 if gap_caseA == 1
	replace age_diff = dag_sim2 - dagsp if gap_caseB == 1
	replace age_diff = dagsp - dag_sim2 if gap_caseC == 1

	gen str1 gap_case = ""
	replace gap_case = "A" if gap_caseA == 1
	replace gap_case = "B" if gap_caseB == 1
	replace gap_case = "C" if gap_caseC == 1

	keep if gap_case != ""

	* FI adaptation (2026-07-28, tiinasav): boxplot (Stata's graph box default
	* draws outside/outlier values as individual points) of age_diff by case -
	* answers "why is Case A's mean/CI negative" visually. Case A is defined
	* by construction as wife top-coded (true age >= age cap) AND husband NOT
	* top-coded (true age < age cap), which structurally forces husband <
	* wife for EVERY observation in that case (see the FI adaptation note
	* above gap_caseA), not just on average - the boxplot shows this as
	* Case A's whole box (not just its mean) sitting below zero, unlike
	* Case B/C, with no need to assume the underlying gap draw is somehow
	* insufficiently dispersed.
	graph box age_diff, over(gap_case, relabel(1 "Case A" 2 "Case B" 3 "Case C")) ///
		yline(0) title("Case A/B/C: resulting age differences (husband - wife)") ///
		ytitle("Age difference, years (husband - wife)") ///
		name(g_case_gap_box, replace)
	graph export "$dir_graphs/02_case_gap_boxplot.png", name(g_case_gap_box) replace
	graph drop _all

	collapse (count) n = dag_sim2 (mean) old_pileup_pct = old_pileup_prob ///
		final_at_cap_pct = final_at_cap mean_dag_sim2 = dag_sim2 ///
		mean_age_diff = age_diff (sd) sd_age_diff = age_diff, by(gap_case)
	replace old_pileup_pct = old_pileup_pct * 100
	replace final_at_cap_pct = final_at_cap_pct * 100
	gen double age_diff_ci_hw = invttail(n - 1, 0.025) * sd_age_diff / sqrt(n)
	gen double age_diff_ci_lo = mean_age_diff - age_diff_ci_hw
	gen double age_diff_ci_hi = mean_age_diff + age_diff_ci_hw
	capture quietly save "${dir_data}/diag_case_gap_check.dta", replace
	if _rc != 0 {
		shell rm "${dir_data}/diag_case_gap_check.dta"
		quietly save "${dir_data}/diag_case_gap_check.dta", replace
	}
restore

drop gap_caseA gapA_thresh gapA_pupper gapA_u gapA_draw ///
	gap_caseB gapB_thresh gapB_pold ///
	gap_caseC gapC_thresh gapC_pupper gapC_u gapC_draw

	
* Update spouse age information so that it is consistent with these updates
* Repeat the above merging process using updated age variable 

replace dag = dag_sim2 if dag_sim2 != . 

preserve

keep swv idperson dag turn_78 topcoded78
rename idperson idpartner
rename dag dagsp2 
rename turn_78 turn_78sp 
rename topcoded78 topcoded78sp
capture quietly save "$dir_data/temp_age", replace
if _rc != 0 {
	shell rm "${dir_data}/temp_age.dta"   // FI adaptation (2026-07-01, tiinasav): delete before save because FUSE marks file read-only after merge using
	quietly save "$dir_data/temp_age", replace
}

restore

merge m:1 swv idpartner using "$dir_data/temp_age"

lab var dagsp "Partner's age"

keep if _merge == 1 | _merge == 3
drop _merge

sort idperson swv 

replace dagsp = dagsp2 if dagsp != . 

* Impose top-code at 100
replace dag = 100 if dag > 100 & dag != .
replace dagsp = 100 if dagsp > 100 & dagsp != .

* Save yearly age-group breakdown of the FINAL dag (after turn_78 /
* topcoded78 re-imputation and the partner age-gap Case A/B/C
* adjustments above, and the 100-cap just enforced) for panel_summary
* HTML (Table 13, third view: "after re-imputation")
// FI adaptation (2026-07-27, tiinasav): same 6-band structure as the
// "after cap" breakdown above (diag_age_groups_by_year.dta), so the two are
// directly comparable - band 6 ($age_max_topcode+) should hold the same
// persons in both (re-imputation only redraws their exact age, truncated
// to stay >= $age_max_topcode; it doesn't move anyone into or out of band 6),
// but its internal mean/sd/max should now spread up towards 100 instead of
// sitting at exactly $age_max_topcode.
preserve
	gen byte age_grp = .
	replace age_grp = 1 if dag >= 0  & dag <= 15
	replace age_grp = 2 if dag >= 16 & dag <= 24
	replace age_grp = 3 if dag >= 25 & dag <= 49
	replace age_grp = 4 if dag >= 50 & dag <= 64
	replace age_grp = 5 if dag >= 65 & dag <= ${age_max_topcode} - 1
	replace age_grp = 6 if dag >= ${age_max_topcode} & dag != .

	forvalues g = 1/6 {
		gen byte is_g`g' = (age_grp == `g')
	}
	* FI adaptation (2026-07-27, tiinasav): added n_missing (Table 13's
	* Imputed column group) - see matching note on the "after cap" block
	* above. Should be 0 in every year (re-imputation is meant to resolve
	* everyone still missing after the cap), included for completeness.
	gen byte age_missing = missing(dag)
	collapse (sum) n_g1 = is_g1 n_g2 = is_g2 n_g3 = is_g3 ///
		n_g4 = is_g4 n_g5 = is_g5 n_g6 = is_g6 ///
		n_missing = age_missing ///
		(mean) mean_age = dag ///
		(sd) sd_age = dag ///
		(min) min_age = dag ///
		(max) max_age = dag ///
		(count) n_persons = age_grp, by(swv)
	forvalues g = 1/6 {
		gen share_g`g' = n_g`g' / n_persons * 100
	}
	capture quietly save "${dir_data}/diag_age_groups_final_by_year.dta", replace
	if _rc != 0 {
		shell rm "${dir_data}/diag_age_groups_final_by_year.dta"
		quietly save "${dir_data}/diag_age_groups_final_by_year.dta", replace
	}
restore

// FI adaptation (2026-07-27, tiinasav): removed a dormant, commented-out
// couple_id-based alternative to the Case A/B/C partner age-gap logic above
// (its own note said "doesn't seem to work universally"). It was never
// FI-authored - an exact copy of already-dead code in the PL original
// (input_processing/data_construction/PL/02_create_variables_PL.do,
// ~line 772-850), which still holds it for reference. Never executed here.

tab dag 
tab dagsp 

hist dag, discrete name(g_dag_final, replace)
hist dagsp, discrete name(g_dagsp_final, replace)

hist dag if dgn == 0, discrete name(g_dag_f_final, replace)
hist dagsp if dgn == 1, discrete name(g_dagsp_m_final, replace)

/*
Q: As suspected this approach leads to the creation of a larger mass at 78 and
just above for females, I believe becuase we are using brute force to make them
78 (+1, +2...). Given our focus isn't on the elderly per se I don't think this
is crucial, but its not ideal.
*/

count if dag == .

graph combine g_dag_final g_dagsp_final g_dag_f_final g_dagsp_m_final, ///
    title("Final age and partner age distributions") col(2) ///
    name(g_age_final, replace)
graph export "$dir_graphs/02_age_partner_final.png", name(g_age_final) replace
graph drop _all

* Age squared 
gen dagsq = dag^2

lab var dagsq "Age squared"
				
drop dag_sim dag_sim2 dag_sim_orig dagsp2 mean_gap sd_gap			

sum dagsq
count if dun == 1 & dagsp == .


/************************** PARTNERSHIP STATUS ********************************/
/* 
Construct a variable that only indicates whether the individual is single or 
partnered, we don't differenciate between those that have previosuly been in a 
partnership and those that have never. 

For consistency utilize idpartner variable. 
*/
gen dcpst = -9 
replace dcpst = 1 if idpartner > 0 // partnered 
replace dcpst = 2 if idpartner < 0 // single
	
lab var dcpst "Partnership status"
lab def dcpst 1 "partnered" 2 "single" 
lab val dcpst dcpst 

fre dcpst // no missing values 
tab dcpst year, col
// FI adaptation (2026-07-20, tiinasav): replaced "bys swv: sum dcpst" with
// tabstat - one compact table instead of a repeated block per year. dcpst is
// coded 1=partnered/2=single, so mean - 1 = share single (e.g. mean 1.49 = 49% single)
tabstat dcpst if dcpst > 0, by(swv) statistics(n mean) format(%9.3f) columns(statistics) 

* Impose min partnership formation age (own and partner)
replace flag_young_partnership = 1 if dcpst == 1 & dag < ${age_form_partnership}
replace flag_young_partnership = 1 if dcpst == 1 & ///
	dagsp < ${age_form_partnership}

lab var flag_young_partnership ///
	"FLAG: Made single because stated in a partnership below the age permitted to form in simulation"
	
replace dcpst = 2 if dag < ${age_form_partnership}

count if dcpst == . 
tab dcpst 

* Check consistency 
tab dun dcpst


/****************************** WIDOW STATUS **********************************/

gen widow = 1 if pb190 == 4 
replace widow = 0 if pb190 != . & pb190 != 4
replace widow = -9 if pb190 == .

lab var widow "Widow flag" 

* Check consistency 
tab dcpst widow

replace widow = 0 if dcpst == 1		// let idpartner overall widow status

* Save yearly partnership/widow status breakdown for panel_summary HTML (Section 7)
// FI adaptation (2026-07-20, tiinasav): family-relations summary table
// requested for panel_summary_FI.do, built from dcpst/widow as already
// computed above (no separate re-derivation). Also add interview timing
// within the year (intdatm_dv, created above from pb100: 3/6/9/12 =
// Mar/Jun/Sep/Dec quarter-end proxy), since dcpst/widow are point-in-time
// statuses assessed at that interview date, not for the whole year.
preserve
	gen byte is_partnered = (dcpst == 1)
	gen byte is_single    = (dcpst == 2)
	gen byte is_widow     = (widow == 1)
	gen byte is_intm3     = (intdatm_dv == 3)
	gen byte is_intm6     = (intdatm_dv == 6)
	gen byte is_intm9     = (intdatm_dv == 9)
	gen byte is_intm12    = (intdatm_dv == 12)
	collapse (sum) n_partnered = is_partnered n_single = is_single n_widow = is_widow ///
		n_intm3 = is_intm3 n_intm6 = is_intm6 n_intm9 = is_intm9 n_intm12 = is_intm12 ///
		(mean) avg_int_month = intdatm_dv ///
		(count) n_persons = dcpst, by(swv)
	gen share_partnered = n_partnered / n_persons * 100
	gen share_single    = n_single    / n_persons * 100
	gen share_widow     = n_widow     / n_persons * 100
	gen share_intm3     = n_intm3     / n_persons * 100
	gen share_intm6     = n_intm6     / n_persons * 100
	gen share_intm9     = n_intm9     / n_persons * 100
	gen share_intm12    = n_intm12    / n_persons * 100
	capture quietly save "${dir_data}/diag_family_by_year.dta", replace
	if _rc != 0 {
		shell rm "${dir_data}/diag_family_by_year.dta"
		quietly save "${dir_data}/diag_family_by_year.dta", replace
	}
restore


/***************************** PARTNER'S GENDER *******************************/
/* 
In the cumulative longitidutional dataset created by GESIS, a unique 
household ID (uhid) and unique personal id (upid) were created. 
This no longer matches partner IDs/mother & father IDs/etc. 
*/
duplicates report idpartner swv if idpartner > 0 
	// swv, stm or year are all equal, so any of this could be used for merging 

preserve

keep swv idperson dgn
rename idperson idpartner
rename dgn dgnsp
capture quietly save "$dir_data/temp_dgn", replace
if _rc != 0 {
	shell rm "${dir_data}/temp_dgn.dta"   // FI adaptation (2026-07-01, tiinasav): delete before save because FUSE marks file read-only after merge using
	quietly save "$dir_data/temp_dgn", replace
}

restore

merge m:1 idpartner swv using "$dir_data/temp_dgn" 
	//m:1 because some people have idpartner = -9
	
lab var dgnsp "Partner's gender"
keep if _merge == 1 | _merge == 3
drop _merge

lab values dgnsp dgn
recode dgnsp (. = -9)

fre dgnsp if idpartner > 0 
tab dgnsp year, col 


/******************************* HEALTH STATUS ********************************/
* FI adaptation (2026-07-08, tiinasav): save ph010 (general health, EU-SILC's
* raw 1=very good...5=very bad scale) category distribution and missingness
* by year for panel_summary HTML (Table 10) instead of listing to console.
preserve
    gen byte has_p_h = (pb010 != .)
    forvalues c = 1/5 {
        gen byte is_ph010_`c' = (ph010 == `c')
    }
    gen byte is_ph010_miss = (has_p_h == 1 & ph010 == .)
    collapse (sum) n_vgood = is_ph010_1 n_good = is_ph010_2 n_fair = is_ph010_3 ///
             n_bad = is_ph010_4 n_vbad = is_ph010_5 n_miss = is_ph010_miss ///
             (sum) n_obs = has_p_h, by(swv)
    capture quietly save "${dir_data}/diag_ph010_by_year.dta", replace
    if _rc != 0 {
    	shell rm "${dir_data}/diag_ph010_by_year.dta"
    	quietly save "${dir_data}/diag_ph010_by_year.dta", replace
    }
restore

* Save the same ph010 breakdown split by px040 (respondent-selection status:
* EU-SILC codebook 1=all hhld members 16+ interviewed, 2=selected respondent,
* 3=not selected respondent) for panel_summary HTML (Table 15).
// FI adaptation (2026-07-20, tiinasav): documents that ph010's ~50% missing
// rate is NOT survey non-response but the "selected respondent" design - only
// one household member 16+ is personally interviewed each year (px040==1
// never occurs in FI data), so px040==3 structurally never has ph010.
// Confirmed against Tilastokeskus's Elinolotilasto quality report, which
// notes a separate weight for personal/subjective items for exactly this
// reason (proxy respondents cannot answer them).
preserve
    gen byte has_p_h = (pb010 != .)
    forvalues c = 1/5 {
        gen byte is_ph010_`c' = (ph010 == `c')
    }
    gen byte is_ph010_miss = (has_p_h == 1 & ph010 == .)
    collapse (sum) n_vgood = is_ph010_1 n_good = is_ph010_2 n_fair = is_ph010_3 ///
             n_bad = is_ph010_4 n_vbad = is_ph010_5 n_miss = is_ph010_miss ///
             (sum) n_obs = has_p_h, by(swv px040)
    capture quietly save "${dir_data}/diag_ph010_by_px040_year.dta", replace
    if _rc != 0 {
    	shell rm "${dir_data}/diag_ph010_by_px040_year.dta"
    	quietly save "${dir_data}/diag_ph010_by_px040_year.dta", replace
    }
restore

// FI adaptation (2026-07-27, tiinasav): the RB250-based corroborating
// check (added earlier the same day) and its report table were removed at
// the user's request, replaced in 02B_panel_summary_FI.do by a grouped bar
// chart of health status by group (Interviewed/Not interviewed/Imputed).
// Removed here too since nothing downstream reads
// diag_ph010_by_rb250_year.dta anymore - see CHANGES_TO_CODE.md for the
// RB250 finding itself (only 2 values in FI's data; doesn't distinguish
// interviewed from proxy).

/* Use ph010 (general health) variable: category distribution and
missingness by year — see Table 8, panel_summary_FI.html.

Reverse code so 5 = excellent and higher number means better health

Have many missing values so (stochastically) impute using an ordered probit
model.
*/

* Reverse code
recode ph010 (5 = 1 "Poor") ///
	(4 = 2 "Fair") ///
	(3 = 3 "Good") ///
	(2 = 4 "Very good") ///
	(1 = 5 "Excellent") ///
	, into(dhe)
	
lab var dhe "Health status"
fre dhe 
tab dhe year, col 

* Impute missing values
fre dag if missing(dhe) 

* Generalized ordered logit model
// FI adaptation (2026-07-01, tiinasav): install gologit2 if not present
ssc install gologit2, replace
recode dgn dag dagsq drgn1 (-9 = .), gen (dgn2 dag2 dagsq2 drgn12)
fre dgn2 dag2 dagsq2 drgn12
xi: gologit2 dhe i.dgn2 dag2 dagsq ib3.drgn12 i.swv if dhe < .
// FI adaptation (2026-10-19, tiinasav): keep this model's fit for 02B
// Table 19b, which compares it with the socio-economic alternative below.
scalar dhe_imp_basic_r2 = e(r2_p)
scalar dhe_imp_basic_n  = e(N)

predict p1 p2 p3 p4 p5

* Create CDF
gen p1p2 = p1 + p2 
gen p1p2p3 = p1p2 + p3
gen p1p2p3p4 = p1p2p3 + p4 

sort idperson swv 

* Add heterogenity
gen rnd = runiform()

* Create imputation
gen imp_dhe = cond((rnd < p1), 1, cond(rnd < p1p2, 2, ///
	cond(rnd < p1p2p3, 3, cond(rnd < p1p2p3p4, 4, 5))))

sum imp_dhe if missing(dhe) & dag > 0 & dag < 16 // all children missing data
sum imp_dhe if !missing(dhe) & dag > 0 & dag < 16
sum imp_dhe if missing(dhe) & dag >= 16
sum imp_dhe if !missing(dhe) & dag >= 16

* Comparison plot
* Observed vs predicted of those with observations
twoway ///
    (hist dhe if dag >= 16, color(blue%40) lcolor(blue%80)) ///
    (hist imp_dhe if dag >= 16 & dhe !=., color(red%40) lcolor(red%80)), ///
    legend(order(1 "dhe" 2 "imputed dhe" )) ///
    title("Comparison of Health Variables (with observations)") ///
    xtitle("Health score") ///
    ytitle("Density") ///
    graphregion(color(white)) name(g_health_obs, replace)
graph export "$dir_graphs/02_health_imp_with_obs.png", name(g_health_obs) replace

* Observed vs predicted all adults
twoway ///
    (hist dhe if dag >= 16, color(blue%40) lcolor(blue%80)) ///
    (hist imp_dhe if dag >= 16, color(red%40) lcolor(red%80)), ///
    legend(order(1 "dhe" 2 "imputed dhe" )) ///
    title("Comparison of Health Variables (all adults)") ///
    xtitle("Health score") ///
    ytitle("Density") ///
    graphregion(color(white)) name(g_health_all, replace)
graph export "$dir_graphs/02_health_imp_all.png", name(g_health_all) replace

graph drop _all

* Add imputation flag 
gen flag_dhe_imp = missing(dhe)
lab var flag_dhe_imp "FLAG: =1 if dhe is imputed"
replace dhe = round(imp_dhe) if missing(dhe) & dag >= 16
replace dhe = -9 if dag < 16

bys flag_dhe_imp: fre dhe if dag <= 16
bys flag_dhe_imp: fre dhe if dag > 16

* FI adaptation (2026-07-27, tiinasav): resolution breakdown for a new
* Table 18 (panel_summary HTML) - how much of the final dhe comes from
* each source: not applicable (children under 16 - ph010 is never asked of
* them, so there is nothing to observe or impute, hence dhe = -9),
* originally observed (this person was that year's single selected/
* interviewed respondent), or stochastically imputed (gologit2-based, for
* adults who were NOT that year's selected respondent - sex/age/region/year
* predict a distribution and a category is drawn at random from it, not
* just the most likely one, same technique as the education Pass-2 model).
preserve
	gen byte dhe_stage = .
	replace dhe_stage = 1 if dag < 16
	replace dhe_stage = 2 if dag >= 16 & flag_dhe_imp == 0
	replace dhe_stage = 3 if dag >= 16 & flag_dhe_imp == 1

	collapse (count) n = dhe (mean) mean_dhe = dhe, by(dhe_stage swv)
	capture quietly save "${dir_data}/diag_dhe_resolution_by_year.dta", replace
	if _rc != 0 {
		shell rm "${dir_data}/diag_dhe_resolution_by_year.dta"
		quietly save "${dir_data}/diag_dhe_resolution_by_year.dta", replace
	}
restore

* FI adaptation (2026-07-27, tiinasav): category breakdown of the IMPUTED
* group specifically (Table 15's new "Imputed" column group), using the
* same vgood/good/fair/bad/vbad naming as the ph010-based Interviewed/Not
* interviewed groups above, so all three can sit side by side in one table.
* dhe is ph010 reverse-coded (dhe=5 <-> ph010=1 "Very good" ... dhe=1 <->
* ph010=5 "Very bad") - mapped back here for a like-for-like comparison.
preserve
	keep if dag >= 16 & flag_dhe_imp == 1
	gen byte is_vgood = (dhe == 5)
	gen byte is_good  = (dhe == 4)
	gen byte is_fair  = (dhe == 3)
	gen byte is_bad   = (dhe == 2)
	gen byte is_vbad  = (dhe == 1)
	gen byte is_miss  = missing(dhe)
	gen byte one = 1
	collapse (sum) n_vgood = is_vgood n_good = is_good n_fair = is_fair ///
		n_bad = is_bad n_vbad = is_vbad n_miss = is_miss ///
		(sum) n_obs = one, by(swv)
	capture quietly save "${dir_data}/diag_dhe_imputed_by_year.dta", replace
	if _rc != 0 {
		shell rm "${dir_data}/diag_dhe_imputed_by_year.dta"
		quietly save "${dir_data}/diag_dhe_imputed_by_year.dta", replace
	}
restore


drop dgn2 dag2 dagsq2 drgn12 _Idgn2_1 _Iswv_* p1* p2 p3 p4 p5 rnd imp_dhe

fre dhe 
tab dhe year, col 
bys swv: sum dhe 


/************************** PARTNER'S HEALTH STATUS ***************************/
preserve

keep swv idperson dhe flag_dhe_imp

rename idperson idpartner
rename dhe dhesp
rename flag_dhe_imp flag_dhesp_imp

capture quietly save "$dir_data/temp_dhe", replace
if _rc != 0 {
	shell rm "${dir_data}/temp_dhe.dta"   // FI adaptation (2026-07-01, tiinasav): delete before save because FUSE marks file read-only after merge using
	quietly save "$dir_data/temp_dhe", replace
}

restore

merge m:1 swv idpartner using "$dir_data/temp_dhe"

lab var dhesp "Partner's health status"
keep if _merge == 1 | _merge == 3
drop _merge

cap lab define dhe 1 "Poor" 2 "Fair" 3 "Good" 4 "Very good" 5 "Excellent"
lab values dhesp dhe 

replace dhesp = -9 if missing(dhesp) & idpartner > 0

fre dhesp if idpartner > 0 
tab dhesp year, col 
bys swv: sum dhesp 


/**************************** ENTER PARTNERSHIP *******************************/
/*
Only populated if able to transition into a relationship
*/
sort idperson swv 
xtset idperson swv 

gen dcpen = -9
replace dcpen = 0 if (l.dcpst == 2)
replace dcpen = 1 if (dcpst == 1 & l.dcpst == 2)
replace dcpen = 1 if dcpst == 1 & dag == ${age_form_partnership}	// added

lab val dcpen dummy
lab var dcpen "Enter partnership"

fre dcpen // 67% missing
tab dcpen year, col
bys swv: sum dcpen if dcpen >= 0 

/*
* Check why there are so many missing values : all good  
preserve 
xtset idperson swv
bysoplrt idperson: egen interview_count = count(swv)
bysort idperson (swv): gen first_appearance = (swv == swv[1])

tab2 dcpst dcpen if swv>=2011, m
tab2 dcpst dcpen if swv>=2011, m r nof 
tab2 dcpst dcpen if swv>=2011 & interview_count>=2 & first_appearance!=1, m
tab2 dcpst dcpen if swv>=2011 & interview_count>=2 & first_appearance!=1, ///
	m r nof
restore 
*/


/****************************** NEW PARTNERSHIP *******************************/
gen new_rel = 0 if dcpst == 1
replace new_rel = 1 if dcpen == 1

lab var new_rel "Partnership in first year"

tab new_rel year, col 
bys swv: sum new_rel if new_rel >= 0 


/**************************** EXIT PARTNERSHIP ********************************/
/*
Only populated if can transition out of a partnership (not because of death 
of a partner). 
*/
sort idperson swv 
xtset idperson swv 

gen dcpex = -9
replace dcpex = 0 if l.dcpst == 1
replace dcpex = 1 if dcpst == 2 & l.dcpst == 1 
replace dcpex = -9 if widow == 1 & dcpex == 1 & pb190[_n-1] != 4

// are there old people that remains married but there partner disappears? 
count if dag >= 65 & pb190 == 2 & idpartner == -9 
count if dag >= 65 & pb200 == 1 & idpartner == -9 
count if dag >= 65 & pb200 == 2 & idpartner == -9 

count if dag >= 65 & pb190 == 2 & idpartner == -9 & dcpex == 1 
count if dag >= 65 & pb200 == 1 & idpartner == -9 & dcpex == 1 
count if dag >= 65 & pb200 == 2 & idpartner == -9 & dcpex == 1 

count if dag >= 65 & pb190 == 2 & idpartner == -9 & dcpex == 1 
count if dag >= 65 & pb200 == 1 & idpartner == -9 & dcpex == 1 
count if dag >= 65 & pb200 == 2 & idpartner == -9 & dcpex == 1 

// but these tabs also apply to other age groups
// is there a way to distinguish the destination of a partner? 

preserve 

keep idperson swv rb120 flag_deceased

rename idperson idpartner 
rename flag_deceased flag_deceased_sp
rename rb120 sp_movee_to 

replace swv = swv - 1

capture quietly save "$dir_data/temp_rel_end", replace
if _rc != 0 {
	shell rm "${dir_data}/temp_rel_end.dta"   // FI adaptation (2026-07-01, tiinasav): delete before save because FUSE marks file read-only after merge using
	quietly save "$dir_data/temp_rel_end", replace
}


restore 

merge m:1 idpartner swv using "$dir_data/temp_rel_end"
 
sort idperson swv 

drop if _m == 2 

* Eliminate incorrect exits due to deceased partner entry 
replace dcpex = -9 if flag_deceased_sp[_n-1] == 1 & idperson == idperson[_n-1] 

drop _m

lab val dcpex dummy
lab var dcpex "Exit partnership" 

fre dcpex //65% missing 
tab dcpex year, col
bys swv: sum dcpex if dcpex >= 0 

* Check consistency 
tab dun dcpex


/**************************** PARTNER AGE DIFFERENCE **************************/
gen dcpagdf = dag - dagsp if dagsp != . & idpartner != -9

lab var dcpagdf "Partnership age difference"

fre dcpagdf // 
tab dcpagdf year, col
bys swv: sum dcpagdf


/************************ ECONOMIC ACTIVITY STATUS ****************************/
/* 
Activity status is coded very differently in EU-SILC to Understanding Society
** pl030/pl031 is "self-defined economic status" and has the most detail but 
many missings, 
I use rb210 "basic activity status", which is less granular (i.e. information 
on students is not available), to fill in some of the missings 
*/

/* AB: In 2021 pl032 replaced pl031. However for PL the values for earlier years 
in which pl031 was collected have not been converted into pl032 and pl031 is not 
in the dataset. Therefore many values for 2018-2020 missing for the later 
panels. For now merging observations from Clare's original panel which only goes 
up to 2020 and therefore doesn't have this problem because only includes pl031.

PL031 - Self defined current economic status 
	1	Employee working full-time	
	2	Employee working part-time	
	3	Self-employed working full-time (including family worker)	
	4	Self-employed working part-time (including family worker)	
	5	Unemployed	2427	
	6	Pupil, student, further training, unpaid work experience	
	7	In retirement or in early retirement or has given up business	
	8	Permanently disabled or/and unfit to work	
	10	Fulfilling domestic tasks and care responsibilities	
	11	Other inactive person	
	
RB210 - Basic activity status
	1	At work	
	2	Unemployed	
	3	In retirement or early retirement	
	4	Other inactive person	

PL032 - Self defined current economic status 	
	1	Employed	
	2	Unemployed	
	3	Retired	
	4	Unable to work due to long-standing health problems	
	5	Student, pupil	
	6	Fulfilling domestic tasks	
	7	Compulsory military or civilian service	
	8	Other

RB211 - Main activity status (self-defined)
	1	Employed	
	2	Unemployed	
	3	Retired	
	4	Unable to work due to long-standing health problems	
	5	Student, pupil	
	6	Fulfilling domestic tasks	
	8	Other	

PL040A - Status in employement 	
	1	Self-employed with employees	
	2	Self-employed without employees	
	3	Employee	
	4	Family worker (unpaid)
*/

// FI adaptation (2026-07-03, tiinasav): merge from temp_orig_econ_status removed.
// PL/HU needed this because pl031 was replaced by pl032 in 2021 without backcoding.
// FI uses a single 2005-2024 GESIS panel — check if pl031/rb210 have gaps post-2020;
// if so, investigate whether pl032 values can fill them directly (no separate panel needed).
// merge 1:1 pid hid year using "$dir_data/temp_orig_econ_status"
// replace pl031 = pl031_orig if pl031 == . & pl031_orig != .
// replace rb210 = rb210_orig if rb210 == . & rb210_orig != .
// drop if _m == 2
// drop _m *_orig

* Save pl030/pl031/pl032 coverage by year for panel_summary HTML (Section 5)
// FI adaptation (2026-07-06, tiinasav): shows which activity status variable is
// available each year; reveals the pl031→pl032 transition point (cf. PL where
// pl031 disappeared post-2020 without backcoding, requiring a separate panel merge).
preserve
    gen byte has_pl030 = (pl030 != . & pl030 > 0)
    gen byte has_pl031 = (pl031 != . & pl031 > 0)
    gen byte has_pl032 = (pl032 != . & pl032 > 0)
    // FI adaptation (2026-07-08, tiinasav): n_obs now counts P-file-matched
    // (adult, 16+) rows only, using pb010 (P-file's own year variable, only
    // non-missing for rows that matched MasterP in the R+P merge in
    // 01_prepare_pooled_data_FI.do) as the P-file indicator. Previously this
    // was a (count) of has_pl030, which is never missing and so counted ALL
    // pooled rows including R-only children who are never asked
    // pl030/pl031/pl032 — an inflated, misleading denominator. n_obs now
    // matches "Adults (MasterP)" in Section 1, not "Persons (MasterR)".
    gen byte has_p = (pb010 != .)
    collapse (sum) n_pl030 = has_pl030 n_pl031 = has_pl031 n_pl032 = has_pl032 ///
             (sum) n_obs = has_p, by(swv)
    capture quietly save "${dir_data}/diag_activity_vars_by_year.dta", replace
    if _rc != 0 {
    	shell rm "${dir_data}/diag_activity_vars_by_year.dta"
    	quietly save "${dir_data}/diag_activity_vars_by_year.dta", replace
    }
restore

* Save PL030/PL031/PL032 raw level breakdown by year for panel_summary HTML
* (Section 5), captured before any recoding below.
// FI adaptation (2026-07-09, tiinasav): added so the user can inspect which
// raw levels feed into each year's les_c4 category, after noticing les_c4's
// "Not employed" share does not track Statistics Finland's official
// unemployment rate (StatFin 13aj) — "Not employed" is a broad bucket
// (unemployed, disabled, domestic, military, other-inactive combined), of
// which unemployment is only one raw level (pl030==3 / pl031==5 / pl032==2).
preserve
    gen byte has_p_lvl = (pb010 != .)
    forvalues lvl = 1/9 {
        gen byte pl030_`lvl' = (pl030 == `lvl')
    }
    // FI adaptation (2026-07-10, tiinasav): pl031==9 ("in compulsory military
    // community or service") added — it was previously omitted here on the
    // same incorrect assumption corrected below at the les_c3 recode.
    forvalues lvl = 1/11 {
        gen byte pl031_`lvl' = (pl031 == `lvl')
    }
    forvalues lvl = 1/8 {
        gen byte pl032_`lvl' = (pl032 == `lvl')
    }
    collapse (sum) pl030_1 pl030_2 pl030_3 pl030_4 pl030_5 pl030_6 pl030_7 ///
             pl030_8 pl030_9 pl031_1 pl031_2 pl031_3 pl031_4 pl031_5 ///
             pl031_6 pl031_7 pl031_8 pl031_9 pl031_10 pl031_11 pl032_1 pl032_2 ///
             pl032_3 pl032_4 pl032_5 pl032_6 pl032_7 pl032_8 ///
             (sum) n_obs_lvl = has_p_lvl, by(swv)
    capture quietly save "${dir_data}/diag_pl03x_levels_by_year.dta", replace
    if _rc != 0 {
    	shell rm "${dir_data}/diag_pl03x_levels_by_year.dta"
    	quietly save "${dir_data}/diag_pl03x_levels_by_year.dta", replace
    }
restore

* 2009-2020 (full coverage 2009-2017; declining 2018-2020 due to pl031→pl032 transition)
// FI adaptation (2026-07-10, tiinasav): pl031==9 ("in compulsory military
// community or service" per Eurostat's EU-SILC codebook — GESIS
// Codebook_EU-SILC-panel.pdf, and the DIW/DOCSILC065 variable list) was
// missing from the "Not employed" bucket below, unlike pl030==7 and
// pl032==7 which both cover the same concept. This was the same class of
// bug already found and fixed for pl030==7 (see the comment a few lines
// down) — it was missed here originally because of an incorrect assumption
// that pl031 has no distinct military-service code at all. Without pl031==9
// here, anyone with that value fell through to missing (-9) instead of
// "Not employed". Same gap exists in 02_create_variables_PL.do (out of
// scope to fix there).
recode pl031 (1 2 3 4 = 1 "Employed or self-employed") ///
	(6 = 2 "Student") ///
	(5 7 8 9 10 11 = 3 "Not employed") ///
	, into(les_c3)

lab var les_c3 "LABOUR MARKET: Activity status"

// FI adaptation (2026-10-19, tiinasav): les_src records which raw variable
// set each row's les_c3 (diagnostic only, not kept). Used by the Table 29b
// diagnostic below to check whether the 2020 -> 2021 employment transitions
// compare different source variables (PL031 or RB210 in 2020, PL032 in 2021).
gen byte les_src = .
replace les_src = 2 if inrange(les_c3, 1, 3)
lab define les_src 1 "PL030" 2 "PL031" 3 "PL032" 4 "PL040A" 5 "RB210" ///
	6 "RB211" 7 "Age rule (student)"
lab val les_src les_src

* 2004-2008
replace les_c3 = 1 if (pl030 == 1 | pl030 == 2) & les_c3 == .
replace les_c3 = 2 if (pl030 == 4) & les_c3 == .
// FI adaptation (2026-07-08, tiinasav): pl030==7 (in compulsory military or
// community service) was missing from this list, unlike pl031/pl032 which
// both map their military-service code into "Not employed" (pl031==9 and
// pl032==7 respectively — see the pl031==9 fix a few lines up, corrected
// 2026-07-10). Without pl030==7 here, 2004-2008 conscripts relied solely on
// the rb210 register-variable fallback further down to be classified, and
// were left missing whenever rb210 was also missing for them.
replace les_c3 = 3 if (pl030 == 3 | pl030 == 5 | pl030 == 6 | pl030 == 7 | ///
	pl030 == 8 | pl030 == 9) & les_c3 == .
replace les_src = 1 if les_c3 < . & les_src == . // FI adaptation (2026-10-19, tiinasav): see les_src above

* 2021-2024
replace les_c3 = 1 if les_c3 == . & pl032 == 1
replace les_c3 = 2 if les_c3 == . & pl032 == 5
replace les_c3 = 3 if les_c3 == . & inrange(pl032,2,4)
replace les_c3 = 3 if les_c3 == . & inrange(pl032,6,8)
replace les_src = 3 if les_c3 < . & les_src == . // FI adaptation (2026-10-19, tiinasav): see les_src above

replace les_c3 = 1 if les_c3 == . & pl040a == 1
replace les_c3 = 1 if les_c3 == . & pl040a == 2
replace les_c3 = 1 if les_c3 == . & pl040a == 3
replace les_src = 4 if les_c3 < . & les_src == . // FI adaptation (2026-10-19, tiinasav): see les_src above

* Utilizing alternative raw variables from register dataset
* 2005-2020
replace les_c3 = 1 if rb210 == 1 & les_c3 == .
replace les_c3 = 3 if inrange(rb210,2,4) & les_c3 == .
replace les_src = 5 if les_c3 < . & les_src == . // FI adaptation (2026-10-19, tiinasav): see les_src above

* 2021-2024
replace les_c3 = 1 if rb211 == 1 & les_c3 == .
replace les_c3 = 2 if rb211 == 5 & les_c3 == .
replace les_c3 = 3 if (inrange(rb211,2,4) | rb211 == 6 | rb211 == 8 ) & ///
	les_c3 == .
replace les_src = 6 if les_c3 < . & les_src == . // FI adaptation (2026-10-19, tiinasav): see les_src above

* For people under the age of age_leave_school set activity status to student
replace les_c3 = 2 if dag < ${age_leave_school}
replace les_src = 7 if dag < ${age_leave_school} // FI adaptation (2026-10-19, tiinasav): see les_src above
 
tab year if !missing(les_c3) 
tab year if missing(les_c3) 

fre les_c3 // 1.6% missing 
tab les_c3 year, col
bys swv: sum les_c3

replace les_c3 = -9 if les_c3 == . 


/******************** ECONOMIC ACTIVITY STATUS WITH RETIREMENT ****************/ 
/*
Variable construction choice seems to matter here. 
At present, the pl* vars take precedent when constructing les_c3, however this 
precidence was not imposed when coding les_c4. 
Implement precendent here as well. 

Also note that the original method of no priority to pl* vars creates a some 
retired people who are working or students according to les_c3. 

Conditions imposed to make consistent with SimPaths: 
	- Can not retire below a given age 
	- Retirement is an absorbing stated
	- Force retirement above a given age
*/
clonevar les_c4 = les_c3

replace les_c4 = 4 if pl031 == 7 | pl030 == 5 | pl032 == 3 
replace les_c4 = 4 if pl031 == . &  pl030 == . & rb210 == 3 
replace les_c4 = 4 if pl032 == . & rb211 == 3

// FI adaptation (2026-12-18, tiinasav): self-reported pensioners who received
// disability benefits are coded as not employed (les_c4 = 3) and, in the
// dlltsd block below, as long-term sick or disabled. This applies when they
// are younger than the lowest old-age pension age of their interview year.
// This is the coding Statistics Finland used until it dropped its register
// correction. See dis_reclass_pyd in 00A for the source, and
// diag_activity_sources_FI.do tables 6, 7 and 9 for the evidence. Without
// this rule the share of the disabled falls with the EU-SILC release, not
// with the calendar year.
// The pension age comes from the Retirement_age sheet of
// input/FI/scenario_retirementAgeFixed.xlsx (year, Male, Female), the file
// Java reads as FixedRetirementAge. It is looked up by the interview year
// stm, the year dag refers to. An interview year before the file's first
// year takes the first year's age, as Java's
// Parameters.extendValueTimeSeries does.
// The later rules treat these persons like anyone else:
//   - retirement stays absorbing: a person coded retired in an earlier year
//     is coded retired again, and gets dlltsd = 0;
//   - below age_can_retire the person would be not employed anyway.
// dis_reclass_pyd = 0 in 00A switches this rule off (PL's coding).
// The rule sits before the diag_lesc4 collapses below, so 02B's les_c4
// tables show these persons as not employed.
local missing_globals ""
if "${dis_reclass_pyd}" == "" local missing_globals "`missing_globals' dis_reclass_pyd"
if "${dir_input_cc}" == ""    local missing_globals "`missing_globals' dir_input_cc"
if `"`missing_globals'"' != "" {
    display as error "02_create_variables_FI.do (les_c4): missing global(s):`missing_globals' - define them in 00A_master_conditions_FI.do."
    exit 198
}
// The pension age (drc_age) is read whether the rule is on or off: the
// dlltsd block below also uses it for its table of the disabled at or
// above the pension age, and drops it there.
local drc_xlsx "${dir_input_cc}/scenario_retirementAgeFixed.xlsx"
capture confirm file "`drc_xlsx'"
if _rc != 0 {
    display as error "02_create_variables_FI.do (les_c4): `drc_xlsx' not found - it gives the pension age for the disability benefit reclassification."
    exit 601
}
// Read the sheet into a local "<year> <age men> <age women> ..." and
// restore the data before using it.
local drc_list ""
preserve
    import excel "`drc_xlsx'", sheet("Retirement_age") firstrow case(lower) clear
    capture confirm numeric variable year male female
    if _rc != 0 {
        display as error "`drc_xlsx', sheet Retirement_age: expected numeric columns year, Male, Female."
        exit 198
    }
    drop if missing(year)
    sort year
    local drc_y0 = year[1]
    forvalues i = 1/`=_N' {
        local drc_list "`drc_list' `=year[`i']' `=male[`i']' `=female[`i']'"
    }
restore
gen drc_age = .
local drc_n : word count `drc_list'
forvalues i = 1(3)`drc_n' {
    local drc_yr : word `i' of `drc_list'
    local drc_m  : word `=`i'+1' of `drc_list'
    local drc_f  : word `=`i'+2' of `drc_list'
    quietly replace drc_age = `drc_m' if stm == `drc_yr' & dgn == 1
    quietly replace drc_age = `drc_f' if stm == `drc_yr' & dgn == 0
}
local drc_m0 : word 2 of `drc_list'
local drc_f0 : word 3 of `drc_list'
quietly replace drc_age = `drc_m0' if stm < `drc_y0' & dgn == 1
quietly replace drc_age = `drc_f0' if stm < `drc_y0' & dgn == 0
display as text "Pension age from `drc_xlsx' (first year `drc_y0'; earlier interview years take its age)."
tab stm dgn if !missing(drc_age), summarize(drc_age) means nostandard nofreq

gen byte flag_dis_reclass = 0
if ${dis_reclass_pyd} == 1 {
    capture confirm numeric variable py130g
    if _rc != 0 {
        display as error "02_create_variables_FI.do (les_c4): py130g is missing or not numeric - the disability benefit reclassification needs it."
        exit 198
    }
    replace flag_dis_reclass = 1 if (pl031 == 7 | pl030 == 5 | pl032 == 3) & ///
        py130g > 0 & !missing(py130g) & !missing(drc_age) & dag < drc_age
    display as text "Self-reported retired below the pension age, by interview year: 1 = disability benefits, coded disabled"
    tab stm flag_dis_reclass if (pl031 == 7 | pl030 == 5 | pl032 == 3) & ///
        !missing(drc_age) & dag < drc_age, row
}
lab var flag_dis_reclass ///
    "FLAG: Retired with disability benefits below pension age, coded disabled"
replace les_c4 = 3 if flag_dis_reclass == 1
// FI adaptation (2026-12-18, tiinasav): keep les_c3 consistent. The flag can
// come from one variable while les_c3 was set from another. Example: pl031
// says employed (les_c3 = 1) and pl032 says retired. Before this rule such a
// row was retired, and "replace les_c3 = 3 if les_c4 == 4" below then set
// les_c3 = 3. A reclassified row (les_c4 = 3) no longer passes that line, so
// it is set here. Without this, les_c3 = 1 and les_c4 = 3: the wage block
// leaves obs_earnings_hourly missing, and its check
// "assert obs_earnings_hourly == 0 if les_c4 != 1 & les_c4 > 0" fails.
// A real run on 2026-12-18 stopped there with 11 rows.
count if flag_dis_reclass == 1 & les_c3 != 3
replace les_c3 = 3 if flag_dis_reclass == 1

lab var les_c4 "LABOUR MARKET: Activity status, inc retirement"
lab define les_c4  1 "Employed or self-employed"  2 "Student"  ///
	3 "Not employed"  4 "Retired"
lab val les_c4 les_c4

* Save recoded (les_c4) activity-status breakdown by year for panel_summary
* HTML (Section 5, alongside the raw pl030/pl031/pl032 coverage saved above)
// FI adaptation (2026-07-08, tiinasav): les_c4 is the single harmonized
// variable that recodes pl030 (2004-2008), pl031 (2009-2020, via
// "recode pl031 (1 2 3 4=1 Employed)(6=2 Student)(5 7 8 10 11=3 Not employed),
// into(les_c3)") and pl032 (2021-2024, via "les_c3=1 if pl032==1",
// "=2 if pl032==5", "=3 if inrange(pl032,2,4)|inrange(pl032,6,8)") into one
// consistent 4-category scale spanning the whole panel, with retirement
// (les_c4==4) layered on top from pl031==7 | pl030==5 | pl032==3 (falling
// back to rb210==3/rb211==3 when the pl0xx variable itself is missing). The
// four categories collapse PL032's original 8 levels (Employed/Unemployed/
// Retired/Unable to work/Student/Domestic/Military/Other) into the groups
// actually used by the model: Employed, Student, Not employed (everything
// else), Retired. Captured here, before the age-based retirement-consistency
// rules below (flag_no_retire_young/flag_retire_absorb/flag_retire_force)
// are applied, so this reflects the direct pl0xx-to-les_c4 recoding only.
preserve
    // FI adaptation (2026-07-08, tiinasav): the category dummies must be
    // restricted to has_p_lc4==1 rows. les_c4 is cloned from les_c3, which
    // sets Student (2) for EVERY row with dag < age_leave_school regardless
    // of P-file match (children are R-file only, never asked pl030/pl031/
    // pl032) — without this restriction n_employed+n_student+n_notemployed+
    // n_retired summed to more than n_obs and more than 100% (children
    // inflating n_student while excluded from the n_obs denominator).
    gen byte has_p_lc4  = (pb010 != .)
    gen byte is_emp      = (les_c4 == 1) & has_p_lc4
    gen byte is_stud      = (les_c4 == 2) & has_p_lc4
    gen byte is_noemp     = (les_c4 == 3) & has_p_lc4
    gen byte is_ret       = (les_c4 == 4) & has_p_lc4
    collapse (sum) n_employed = is_emp n_student = is_stud ///
             n_notemployed = is_noemp n_retired = is_ret ///
             (sum) n_obs = has_p_lc4, by(swv)
    capture quietly save "${dir_data}/diag_lesc4_by_year.dta", replace
    if _rc != 0 {
    	shell rm "${dir_data}/diag_lesc4_by_year.dta"
    	quietly save "${dir_data}/diag_lesc4_by_year.dta", replace
    }
restore

// FI adaptation (2026-08-25, tiinasav): same breakdown as
// diag_lesc4_by_year.dta immediately above, but by SINGLE-YEAR age (dag)
// as well as year - added at the user's request to see, empirically, the
// highest age at which a meaningful share of the FI population is still
// employed (candidate evidence for age_force_retire/
// MAX_AGE_FLEXIBLE_LABOUR_SUPPLY, rendered as Table 24 in
// 02B_panel_summary_FI.do). Captured at this SAME point in the pipeline as
// diag_lesc4_by_year.dta - i.e. BEFORE the age-based retirement-consistency
// rules below (flag_no_retire_young/flag_retire_absorb/flag_retire_force),
// in particular before "replace les_c4 = 4 if dag >= ${age_force_retire}"
// - deliberately, not by oversight: collapsing this AFTER that forced
// rewrite would show 100% retired at every age >= age_force_retire purely
// by construction (the pipeline itself just set it that way), not because
// the data says so, which would make the resulting diagnostic circular
// evidence for the very parameter it is meant to check.
preserve
    gen byte has_p_lc4  = (pb010 != .)
    gen byte is_emp      = (les_c4 == 1) & has_p_lc4
    gen byte is_stud      = (les_c4 == 2) & has_p_lc4
    gen byte is_noemp     = (les_c4 == 3) & has_p_lc4
    gen byte is_ret       = (les_c4 == 4) & has_p_lc4
    collapse (sum) n_employed = is_emp n_student = is_stud ///
             n_notemployed = is_noemp n_retired = is_ret ///
             (sum) n_obs = has_p_lc4, by(swv dag)
    capture quietly save "${dir_data}/diag_lesc4_by_age_year.dta", replace
    if _rc != 0 {
    	shell rm "${dir_data}/diag_lesc4_by_age_year.dta"
    	quietly save "${dir_data}/diag_lesc4_by_age_year.dta", replace
    }
restore

tab2 les_c3 les_c4

* Impose consistency across les_c3 and les_c4
replace les_c3 = 3 if les_c4 == 4  // 0 changes

* Rule out retirement before a certain age 
gen flag_no_retire_young = (dag < ${age_can_retire} & les_c4 == 4) 

lab var flag_no_retire_young ///
	"FLAG: Made non-employed because stated to retire before the age of 50"

replace les_c4 = 3 if dag < ${age_can_retire} & les_c4 == 4 	// 888 changes

* Make retirement an absorbing state - primarily eliminates returning to 
* education among the retired 
sort idperson swv 

gen flag_retire_absorb = 0 if les_c4 == 4
replace flag_retire_absorb = 0 if idperson == idperson[_n-1] & ///
	flag_retire_absorb[_n-1] == 0
	
replace flag_retire_absorb = 1 if les_c4 != 4 & flag_retire_absorb == 0 	
replace flag_retire_absorb = 0 if flag_retire_absorb == . 

lab var flag_retire_absorb ///
	"FLAG: Changed activity status due to retirement absorbing assumption"

replace les_c4 = 4 if idperson == idperson[_n-1] & les_c4[_n-1] == 4 & ///
	les_c4 != 4  // 7,689 changes 

* Force retirement above a certain age 
gen flag_retire_force = 0 
replace flag_retire_force = 1 if dag >= ${age_force_retire} & les_c4 != 4
	// 6,440 changes

lab var flag_retire_force ///
	"FLAG: Forced into retirement due to age (after absorbign assumption)"

replace les_c3 = 3 if dag >= ${age_force_retire}	
replace les_c4 = 4 if dag >= ${age_force_retire}	
	
* Make les_c3 consistent with change made to les_c4
replace les_c3 = 3 if les_c4 == 4 	// 2,901 changes 	

* Check consistency 
tab2 les_c3 les_c4, row

fre les_c4 	// 1.1% missing 
tab les_c4 year, col
bys swv: sum les_c4

replace les_c4 = -9 if les_c4 == . 


/************************ LONG-TERM SICK OR DISABLED **************************/
/*
Effectively treat disabled/long-term sick as a mututlly exclusive activity 
status.
*/

gen dlltsd = 0
replace dlltsd = 1 if pl030 == 6 | pl031 == 8 | pl032 == 4
// FI adaptation (2026-12-18, tiinasav): self-reported pensioners with
// disability benefits below the pension age (flag_dis_reclass, set in the
// les_c4 block above) are long-term sick or disabled. Those whom the
// absorbing-retirement rule coded retired again get dlltsd = 0 below, like
// all other retired (they are counted in flag_disabled_to_retire).
replace dlltsd = 1 if flag_dis_reclass == 1

lab var dlltsd "DEMOGRAPHIC: LT sick or disabled"

* Check consistency with les_c3
tab dlltsd les_c3 
tab dlltsd les_c4

* Impose consistency 
replace dlltsd = -9 if les_c3 == -9 

* Check consistency with les_c4
* Assume mutual exclusivity, retirement and disabled
tab dlltsd les_c4

gen flag_disabled_to_retire = (les_c4 == 4 & dlltsd == 1)

lab var flag_disabled_to_retire ///
"FLAG: Replaced disabled status with 0 due to conflict with imposed retirement"

replace dlltsd = 0 if les_c4 == 4	// 2,195 changes

// FI adaptation (2026-12-18, tiinasav): how many reclassified rows stay
// disabled (dlltsd = 1) and how many the absorbing-retirement rule turned
// back to retired (les_c4 = 4, dlltsd = 0).
tab flag_dis_reclass les_c4 if flag_dis_reclass == 1
tab flag_dis_reclass dlltsd if flag_dis_reclass == 1

// FI adaptation (2026-12-18, tiinasav): persons at or above the pension age
// (drc_age, from scenario_retirementAgeFixed.xlsx, see the les_c4 block)
// who are still long-term sick or disabled (dlltsd = 1) after all the rules
// above. In Finland a disability pension turns into an old-age pension at
// the lowest old-age pension age. These are therefore the rows that a rule
// "disabled at or above the pension age -> retired, dlltsd = 0" would
// change. They are persons who still give "permanently disabled" as their
// main activity after the pension age; the self-reported pensioners
// reclassified above are already retired at that age.
// - Persons: those with a P-file record (pb010 not missing).
// - Counts are unweighted.
// - Work = labour income in the income year (py010g + py050g above 0; the
//   year before the survey) or usual weekly hours above 0 at the interview
//   (pl060).
// Saved by wave year as diag_dis_over_pension_by_year.dta for 02B
// (Table 38).
preserve
    keep if pb010 != . & !missing(dag)
    gen byte dop_one  = 1
    gen byte dop_ovp  = (!missing(drc_age) & dag >= drc_age)
    gen byte dop_ret  = dop_ovp & les_c4 == 4
    gen byte dop_dis  = (dlltsd == 1)
    gen byte dop_aff  = dop_ovp & dop_dis
    gen byte dop_a1   = dop_aff & dag < 65
    gen byte dop_a2   = dop_aff & inrange(dag, 65, 69)
    gen byte dop_a3   = dop_aff & dag >= 70
    gen byte dop_men  = dop_aff & dgn == 1
    gen byte dop_pyd  = dop_aff & py130g > 0 & !missing(py130g)
    gen byte dop_work = dop_aff & ((py010g > 0 & !missing(py010g)) | ///
        (py050g > 0 & !missing(py050g)) | (pl060 > 0 & !missing(pl060)))
    collapse (sum) n_p = dop_one n_ovp = dop_ovp n_ret_ovp = dop_ret ///
        n_dis = dop_dis n_aff = dop_aff n_aff_a1 = dop_a1 n_aff_a2 = dop_a2 ///
        n_aff_a3 = dop_a3 n_aff_men = dop_men n_aff_pyd = dop_pyd ///
        n_aff_work = dop_work, by(swv)
    gen sh_ret_ovp = 100 * n_ret_ovp / n_ovp
    gen sh_aff_ovp = 100 * n_aff / n_ovp
    gen sh_aff_dis = 100 * n_aff / n_dis
    gen sh_aff_p   = 100 * n_aff / n_p
    display as text "Disabled (dlltsd = 1) at or above the pension age, by wave (unweighted):"
    list swv n_ovp sh_ret_ovp n_dis n_aff sh_aff_ovp sh_aff_dis n_aff_a1 ///
        n_aff_a2 n_aff_a3 n_aff_pyd n_aff_work, noobs sep(0) abbreviate(10)
    capture quietly save "${dir_data}/diag_dis_over_pension_by_year.dta", replace
    if _rc != 0 {
        shell rm "${dir_data}/diag_dis_over_pension_by_year.dta"
        quietly save "${dir_data}/diag_dis_over_pension_by_year.dta", replace
    }
restore
drop drc_age
	
tab les_c3 les_c4
	
fre dlltsd 
tab dlltsd year, col 
bys swv: sum dlltsd

tab les_c3 dll 
tab les_c4 dll


/******************* PARTNER LONG-TERM SICK OR DISABLED ***********************/
preserve

keep swv idperson dlltsd
rename idperson idpartner
rename dlltsd dlltsd_sp

capture quietly save "$dir_data/temp_dlltsd", replace
if _rc != 0 {
	shell rm "${dir_data}/temp_dlltsd.dta"   // FI adaptation (2026-07-01, tiinasav): delete before save because FUSE marks file read-only after merge using
	quietly save "$dir_data/temp_dlltsd", replace
}

restore

merge m:1 swv idpartner using "$dir_data/temp_dlltsd"

lab var dlltsd_sp "Partner's long-term sick"

keep if _merge == 1 | _merge == 3
drop _merge

fre dlltsd_sp if idpartner > 0 
tab dlltsd_sp year, col 


/******************************* UNEMPLOYMENT *********************************/
fre pl020 pl031

gen unemp = (pl030 == 3 | pl031 == 5 | pl032 == 2)

replace unemp = -9 if les_c3 == -9
replace unemp = -9 if dag < $age_seek_employment 

lab var unemp "Unemployed dummy"

replace unemp = -9 if les_c3 == -9 
 
fre unemp
tab unemp year, col 
bys swv: sum unemp

* Check consistency 
tab unemp les_c3 
tab unemp les_c4 

* Impose consistency with retirement 
gen flag_unemp_to_retire = (les_c4 == 4  & unemp == 1)

lab var flag_unemp_to_retire ///
	"FLAG: Replaced unemployed with 0 due to retirement status enforcement"

replace unemp = 0 if les_c4 == 4 & unemp == 1 	// 65 changes

tab unemp dlltsd

tab unemp les_c3 
tab unemp les_c4 


/*********************** IN INITIAL EDUCATION SPELL ***************************/
/* 
In the understanding society data notes from codebook differ from the code 
below: In education from jbstat variable, where jbstat = 7 then in education. 
If missing then used previous or next wave's labour force status and dates left
education to fill in.
If have returned to education following a break then ded = 0.

sort idperson swv 
cap gen ded = 0 
replace ded = 1 if pl031 == 6 & (l.pl031==6 ) //| l.pl031 == .
replace ded = 1 if pl030 == 4 & (l.pl030==4 ) //| l.pl030 == .

/*is a full-time student now and was full-time student in previous wave*/

la val ded dummy
la var ded "DEMOGRAPHIC : In Continuous Education"
//fre ded
//bys ded: fre dag 
*/

/*
Decision 25/10/2024: We opted to revise this variable to ensure that individuals 
who are observed out of thei initial education spell in one year, aren't 
recorded as being in initial education spell in future years. 
We include current students who were not observed in the previous wave if 
they are aged <= 25  because the average age of graduates in HU after Master's  
is 25.2 years 
(https://gpseducation.oecd.org/...
CountryProfile?primaryCountry=HUN&treshold=10&topic=EO) 
SImilar figures found for PL. 
*/
sort idperson swv 
xtset idperson swv

gen ded = 0 

* Everyone under 16 should be in education 
replace ded = 1 if dag < ${age_leave_school} 

replace ded = 1 if pl030 == 4 & idperson != idperson[_n-1] & dag <= 25
replace ded = 1 if pl031 == 6 & idperson != idperson[_n-1] & dag <= 25 
replace ded = 1 if pl032 == 5 & idperson != idperson[_n-1] & dag <= 25 

replace ded = 1 if l.ded == 1 & pl030 == 4 
replace ded = 1 if l.ded == 1 & pl031 == 6 
replace ded = 1 if l.ded == 1 & pl032 == 5 
replace ded = 1 if l.ded == 1 & pl032 == . & rb211 == 5 

* Cannot be in initial education spell above a specific age in simulation
//replace les_c3 = 3 if ded == 1 & dag >= ${age_force_leave_spell1_edu}
//replace les_c4 = 3 if ded == 1 & dag >= ${age_force_leave_spell1_edu}

replace ded = 0 if dag >= ${age_force_leave_spell1_edu}

lab var ded "In initial education spell"

* FI adaptation (2026-09-04, tiinasav): flag for "vastavalmistunut" (just
* left initial education this year) - defined here, immediately after ded
* itself, while the panel is still xtset and l.ded is known-good (ded's
* own construction above already relies on the same lag). This survives
* unchanged to the much later education-by-year diagnostic block (ded is
* never dropped in this file), where it is used to check
* SimPathsModel.java's actual education-alignment population: NOT the
* whole 16-45 stock (educationLevelAlignment(), line ~1978, filters on
* person.isToLeaveSchool() before counting High/Low shares) but only the
* annual FLOW of people leaving their initial education spell.
gen byte newgrad = (ded == 0 & l.ded == 1)
lab var newgrad "Just left initial education spell this wave (vastavalmistunut)"

fre ded // 22% obs 
tab ded year, col 
tab dag ded, row
bys swv: sum ded

* Ensure don't return to initial education spell once left 
sort idperson swv 

count if ded == 1 & ded[_n-1] == 0 & idperson == idperson[_n-1] 	// 0 obs 

* Check consistency 
tab ded les_c3 
tab ded les_c4 

tab ded unemp
tab ded dlltsd 

* Age in estimation limited to 16-29
tab dag ded 


/******************************** STUDENT *************************************/
gen studentflag = -9 
replace studentflag = 0 if les_c3 == 1 | les_c3 == 3
replace studentflag = 1 if les_c3 == 2 

label var studentflag "Student"

tab les_c3 studentflag 
tab les_c4 studentflag 


/**************************** HOURS OF WORK ***********************************/
/*
PL060 - Number of hours usually worked per week usually worked in current main 
job 
*/
clonevar lhw = pl060

lab var lhw "Hours worked per week"

* Impose age restrictions
* Cannot work when a child
replace lhw = 0 if dag < ${age_seek_employment}

* Cannot work above a certain age
replace lhw = 0 if dag >= ${age_force_retire}	

* Check consistency - how many non-workers report positive hours? 
bys les_c3: fre lhw 
bys les_c4: fre lhw 
	
sort idperson swv	
	
/*
Imposing consistency: We decided to assume the "non-working" response is true,
this implies: 
	- zero hours => not working activity status 
	- not working activity status => zero hours

We also have many observations with missing information that require an 
additional rule. 
	- positive hours and missing activity => employed 
	- working and missing hours => impute hours 

Impute hours using surrounding observations for longitudinal consistency and 
then use hot deck imputation by age group and sex. 

*/	
	
* Consistency of zero hours cases
tab les_c3 if lhw == 0 	
tab les_c4 if lhw == 0 	

sum lhw if les_c3 == 2	
sum lhw if les_c3 == 4	
	
* Overwrite hours work if report not working 
gen flag_impose_zero_hours_ne = (lhw > 0 & lhw != . & les_c4 == 3)
gen flag_impose_zero_hours_retire = (lhw > 0 & lhw != . & les_c4 == 4)
gen flag_impose_zero_hours_student = (lhw > 0 & lhw != . & les_c3 == 2)

lab var flag_impose_zero_hours_ne ///
	"FLAG: Replaced +ive hours of work with 0 as report not-employed"
lab var flag_impose_zero_hours_retire ///
	"FLAG: Replaced +ive hours of work with 0 as report retired"
lab var flag_impose_zero_hours_student ///
	"FLAG: Replaced +ive hours of work with 0 as report student"

replace lhw = 0 if les_c3 == 3	
replace lhw = 0 if les_c3 == 2	

* Overwrite activity status if report zero hours 
gen flag_not_work_hours = (lhw  == 0 & les_c3 == 1)

lab var flag_not_work_hours ///
	"FLAG: Replaced activity status with non-employed as report 0 hours"

replace les_c3 = 3 if lhw  == 0 & les_c3 == 1 

* Consistency of missing hours cases 
tab les_c3 if lhw == .
tab les_c4 if lhw == . 
		
* Overwrite les_c* if report hours but missing activity status information
gen flag_missing_act_hours = (lhw > 0 & lhw != . & les_c3 == -9)

lab var flag_missing_act_hours ///
"FLAG: Replaced missing activity status with working as report positive hours"

replace les_c3 = 1 if lhw > 0 & lhw != . & les_c3 == -9		
replace les_c4 = 1 if lhw > 0 & lhw != . & les_c3 == 1 & les_c4 == -9		
		
* Investigate the characteristics of those missing hours and reporting to work
gen x = (lhw == .)
tab swv x if les_c4 == 1, row // up to 20% missing in a year 

tab dag if les_c4 == 1 & lhw == . // distributed across all ages (16-74)

tab pl040 if les_c4 == 1 & lhw == .  // most employees (69%)
count if pl040 == . & les_c4 == 1 & lhw == . & dag >= 16	//34,038

tab pl145 if les_c4 == 1 & lhw == .  // most full time workers (88%)
count if pl145 == . & les_c4 == 1 & lhw == . & dag >= 16	//33,475

tab pl141 if les_c4 == 1 & lhw == .  // most have perm written contract (57%)
count if pl141 == . & les_c4 == 1 & lhw == . & dag >= 16	//33,732

count if les_c4 == 1 & lhw == . & dag >= 16 & pl030 == . & pl031 == . & ///
	pl032 ==.  	// 33,112 of 34,132 missing pl* variable information 
		
/*
Appears there is an issue with many missing observations in the personal data 
file whilst have information in the register dataset. 
Personal register files contains high level info for individuals currently 
living in the household. The personal data file contains more detailed 
information for all members of the hh 16+ for whom the information could be 
completed. 
Currently don't have the flag variables in the dataset but could investigate 
this is the case to check logic. 

Suggest to impute these missing hours because treating these observations as not
employed would creating a large bias given the magnitude of the issue. 

Below, first impose longitudinal consistency - use own adjacent values. 
For the remaining observations use empirical hot deck imputation within strata. 
(age group and gender)
*/		
		
* Longitudinal consistency 
sort idperson swv

* Backwards
* Direct 
gen flag_missing_hours_act_adj = (lhw == . & les_c3 == 1 & ///
	les_c3[_n-1] == 1 & lhw[_n-1] != . & idperson == idperson[_n-1] & ///
	swv == swv[_n-1] + 1)

* Fill 	
replace flag_missing_hours_act_adj = 1 if lhw == . & les_c3 == 1 & ///
	flag_missing_hours_act_adj[_n-1] == 1 & idperson == idperson[_n-1] & ///
	swv == swv[_n-1] + 1	

replace lhw = lhw[_n-1] if lhw == . & les_c3 == 1 & les_c3[_n-1] == 1 & ///
	lhw[_n-1] != . & idperson == idperson[_n-1] & swv == swv[_n-1] + 1
		// 6,074 changes 
		
count if lhw == . & les_c4 == 1  	// 28,061	

* Forwards
// FI adaptation (2026-12-22, tiinasav): this step now runs on rows sorted
// by descending wave, as SimPathsEU did in PL's script on 2026-11-27
// (0a7013c). Row _n-1 is then the person's next wave, and replace sees the
// hours it has just filled, so a run of missing waves is filled back from
// the next observed wave, as the "Backwards" step above fills a run forward.
// PL's original sorted by ascending wave and read row _n+1: replace runs
// from the top, so it filled only the wave just before an observed one,
// and its chain step compared swv with swv[_n-1] - 1, which flagged only
// chance rows at a person's first wave. FI's version of 2026-12-21 had
// commented that step out and kept the one-wave fill. More hours are now
// filled here and fewer go to the hot-deck below. See CHANGES_FI_EU.md,
// section 3.
gsort idperson -swv

* Direct
replace	flag_missing_hours_act_adj = 1 if lhw == . & les_c3 == 1 & ///
	les_c3[_n-1] == 1 & lhw[_n-1] != . & idperson == idperson[_n-1] & ///
	swv == swv[_n-1] - 1

* Fill
replace flag_missing_hours_act_adj = 1 if lhw == . & les_c3 == 1 & ///
	flag_missing_hours_act_adj[_n-1] == 1 & idperson == idperson[_n-1] & ///
	swv == swv[_n-1] - 1

replace lhw = lhw[_n-1] if lhw == . & les_c3 == 1 & les_c3[_n-1] == 1 & ///
	lhw[_n-1] != . & idperson == idperson[_n-1] & swv == swv[_n-1] - 1

sort idperson swv

lab var flag_missing_hours_act_adj ///
"FLAG: Replaced missing hours with positive amount using info from adjacent cells as report working "

count if lhw == . & les_c4 == 1  	// 25,483

* Imputation 
set seed 102345

sort idperson swv

* Observations to be imputed 
gen need_imp = (les_c4 == 1 & lhw == .)
 
* Strata
gen ageband = floor(dag/10)*10

egen stratum = group(ageband dgn), label   

* Donor pool 
preserve 

keep if les_c4 == 1 & lhw > 0 & lhw != .
keep lhw stratum idperson swv
bys stratum (idperson swv): gen draw = _n
bys stratum (idperson swv): gen n_donors  = _N
rename lhw donor_lhw
drop idperson
capture quietly save "$dir_data/temp_lhw_donors", replace
if _rc != 0 {
	shell rm "${dir_data}/temp_lhw_donors.dta"   // FI adaptation (2026-07-01, tiinasav): delete before save because FUSE marks file read-only after merge using
	quietly save "$dir_data/temp_lhw_donors", replace
}

* Counts lookup (one row per stratum)
keep stratum n_donors
bys stratum: keep if _n == 1
capture quietly save "$dir_data/temp_donorsN", replace
if _rc != 0 {
	shell rm "${dir_data}/temp_donorsN.dta"   // FI adaptation (2026-07-01, tiinasav): delete before save because FUSE marks file read-only after merge using
	quietly save "$dir_data/temp_donorsN", replace
}

restore

merge m:1 stratum using "$dir_data/temp_donorsN", nogen

* Assign random donor 
gen draw = . 

sort stratum idperson swv

bys stratum (idperson swv): replace draw = ceil(runiform()*n_donors[1]) if ///
	need_imp == 1 & n_donors > 0 

merge m:1 stratum draw using "$dir_data/temp_lhw_donors", ///
	keepusing(donor_lhw draw) 

drop if _m == 2 
drop _m
	
replace lhw = donor_lhw if need_imp == 1 

tab lhw if need_imp == 1
		 		
rename need_imp	flag_missing_hours_act_imp

lab var flag_missing_hours_act_imp	///
"FLAG: Replaced hours from missing to positive amount using hot deck imputation"	
			
drop x donor_lhw n_donor draw 			
			
count if lhw == . & les_c3 == -9 	// 8,461 cases
		
* Check consistency - how many workers do not report hours? 
tab les_c3 if lhw == . 
tab les_c3 if lhw > 0 & lhw != . 
tab les_c3 if lhw == 0 

tab les_c4 if lhw == . 
tab les_c4 if lhw > 0 & lhw != .
tab les_c4 if lhw == 0 

tab les_c3 les_c4

count if les_c3 == .
count if les_c4 == .

count if les_c3 == -9
count if les_c4 == -9 
count if les_c4 == -9  & lhw == . 	// 8,461

/**** DIAGNOSTIC: HOURS-OF-WORK DISTRIBUTION BY YEAR/GENDER (Table 23) ********/
* FI adaptation (2026-08-24, tiinasav): added at the user's request, to
* inform the final choice of weekly-hours category cutoffs for the
* labour-supply utility model (fi_hrs_cat_cutoffs, set in
* 00A_master_conditions_FI.do) - shows the ACTUAL observed distribution of
* lhw (hours worked, final cleaned/imputed state as of this point in the
* script) by survey year and by gender, before finalising whether the
* preliminary 1-34/35-40/41+ bands are appropriate, and whether they
* should stay symmetric across gender or split (like IT's own scheme).
* Restricted to lhw > 0 (people actually working) - the zero-hours mass is
* a separate question (activity status), not part of deciding where to
* draw the hours-band cutoffs.
preserve
    keep if lhw > 0 & lhw < .

    * Numeric check: % of (working) person-years falling in each CURRENT
    * candidate band, by year and gender - not just a bin count, so this
    * also verifies today's candidate fi_hrs_cat_cutoffs actually behave as
    * intended (dynamic: works for however many cutoffs that list holds).
    local cutoffs ${fi_hrs_cat_cutoffs}
    local n_cat = wordcount("`cutoffs'") + 1
    gen byte hrs_cat_check = .
    local lo = 1
    forvalues c = 1/`n_cat' {
        if `c' < `n_cat' {
            local hi : word `c' of `cutoffs'
            replace hrs_cat_check = `c' if lhw >= `lo' & lhw <= `hi'
        }
        else {
            replace hrs_cat_check = `c' if lhw >= `lo' & lhw < .
        }
        local lo = `hi' + 1
    }

    contract swv dgn hrs_cat_check, freq(n)
    bysort swv dgn: egen n_total = total(n)
    gen double pct = 100 * n / n_total

    capture quietly save "$dir_data/diag_hours_by_year.dta", replace
    if _rc != 0 {
        shell rm "$dir_data/diag_hours_by_year.dta"
        quietly save "$dir_data/diag_hours_by_year.dta", replace
    }
restore

* Figure 19 (single-year selector image): distribution of lhw shown as a
* line (frequency-polygon style - connects each hour value's own % point,
* rather than histogram bars) at the user's request, with reference lines
* at the current candidate cutoffs (fi_hrs_cat_cutoffs). One COMBINED
* image per survey year (women red, men blue, in the same chart), used by
* 02B_panel_summary_FI.do's single year-selector dropdown (right after
* Table 23) - one dropdown now drives both genders' displayed year at
* once, since they're the same image. File count is data-driven (however
* many distinct swv values exist), not hardcoded.
* FI adaptation (2026-08-24, tiinasav): an earlier version of this
* diagnostic also produced an all-years-overlaid image per gender
* (former Figures 19-20, via xtline ..., overlay) as the default view,
* with these single-year charts as a secondary option. The user found the
* all-years view unreadable (too many overlaid years, Stata's colour
* cycle repeating past ~15) and asked to drop it entirely rather than
* improve it, and to combine the two per-gender single-year images (which
* used to need two separate dropdowns) into the one coloured-by-gender
* image described above.
* FI adaptation (2026-08-24, tiinasav): a real run hit r(621) "already
* preserved" here - the loops below each called their own "preserve"
* while THIS block's own outer "preserve" (protecting the caller's
* in-memory dataset) was still active. Plain Stata supports only one
* preserve/restore level at a time - it is not stack-based - so nesting
* a second preserve inside an already-active one always fails this way.
* Fixed by using a tempfile instead: the contracted pct dataset is saved
* once, then re-loaded fresh ("use ..., clear") inside each loop
* iteration - no preserve/restore needed inside the loops at all, since
* reloading the tempfile already gives a clean copy every time. The
* single outer preserve/restore (around this whole diagnostic block)
* remains, and is never nested.
preserve
    keep if lhw > 0 & lhw < .
    contract lhw dgn swv, freq(n)
    bysort dgn swv: egen n_total = total(n)
    gen double pct = 100 * n / n_total

    capture quietly save "$dir_data/diag_hours_dist_by_year.dta", replace
    if _rc != 0 {
        shell rm "$dir_data/diag_hours_dist_by_year.dta"
        quietly save "$dir_data/diag_hours_dist_by_year.dta", replace
    }

    tempfile hoursdist
    save `hoursdist'

    * FI adaptation (2026-08-24, tiinasav): a real run's single-year charts
    * showed no red cutoff lines at all, with no error - traced to
    * ${fi_hrs_cat_cutoffs} silently resolving empty in that Stata session
    * (e.g. 00A_master_conditions_FI.do not (re-)run first, or run before
    * this global existed there), which made the "foreach c of local
    * cutoffs" loop below a silent no-op, leaving `xlines' empty rather
    * than raising any error. This check surfaces that condition loudly
    * instead - matching 11_reg_labour_supply_FI.do's own required-globals
    * check style - rather than producing charts that quietly render
    * without their reference lines.
    if "${fi_hrs_cat_cutoffs}" == "" {
        display as error "HOURS OF WORK diagnostic: fi_hrs_cat_cutoffs is empty - the single-year charts will be drawn WITHOUT their red cutoff reference lines. Run 00A_master_conditions_FI.do first (in this same Stata session)."
    }
    local cutoffs ${fi_hrs_cat_cutoffs}
    local xlines ""
    foreach c of local cutoffs {
        local half = `c' + 0.5
        local xlines `"`xlines' xline(`half', lcolor(gray) lpattern(dash))"'
    }

    * FI adaptation (2026-08-24, tiinasav): finer x-axis tick marks, at the
    * user's request - Stata's automatic ticking on a 0-100ish hours axis
    * only labelled every 20 hours by default, too coarse to tell whether
    * a peak sits at, say, 37 or 40. Every 5 hours instead, angled so the
    * ~20 resulting labels don't overlap. Cutoff lines changed from red to
    * gray (still dashed) in the same edit - red is now the WOMEN data
    * line's own colour (see below), so a red cutoff line would have been
    * confusable with it.
    local hrs_xlabel "xlabel(0(5)100, angle(45) labsize(vsmall))"

    levelsof swv, local(hours_years)

    * FI adaptation (2026-08-24, tiinasav): one COMBINED chart per year (not
    * one per gender) - both genders' lines overlaid in the same image,
    * women red / men blue, at the user's request, replacing both the
    * separate per-gender single-year charts and the (now removed)
    * all-years-overlaid Figures 19-20, which the user found unreadable
    * and asked to drop entirely rather than improve.
    foreach y of local hours_years {
        use `hoursdist', clear
        keep if swv == `y'
        twoway (line pct lhw if dgn == 0, sort lcolor(red) lwidth(medthick)) ///
               (line pct lhw if dgn == 1, sort lcolor(blue) lwidth(medthick)), ///
            `xlines' `hrs_xlabel' ///
            legend(order(1 "Women" 2 "Men") position(6) size(small)) ///
            title("Weekly hours worked (lhw), `y'") ///
            xtitle("Hours worked per week") ytitle("% of that year's working population") ///
            name(g_hours_combined, replace)
        graph export "$dir_graphs/02_hours_combined_`y'.png", name(g_hours_combined) replace
        graph drop _all
    }
restore


/********************* LAGGED ECONOMIC ACTIVITY STATUS ************************/
* Without retirement 
xtset idperson swv
sort idperson swv 

gen l1_les_c3 = l.les_c3 

lab def l1_les_c3 1 "Employed or self_employed" 2 "Student" 3 "Not employed"
lab val l1_les_c3 l1_les_c3
lab var l1_les_c3"LABOUR MARKET: Activity status, t-1"

* With retirement 
xtset idperson swv
sort idperson swv 

gen l1_les_c4 = l.les_c4 

lab def l1_les_c4 1 "Employed or self_employed" 2 "Student" ///
	3 "Not employed" 4 "Retired"
lab val l1_les_c4 l1_les_c4
lab var l1_les_c4 "LABOUR MARKET: Activity status, inc retirement, t-1"


/************************** PARTNER'S ACTIVITY STATUS *************************/
* Without retirement 
preserve

keep swv idperson idhh les_c3
rename les_c3 lessp_c3
rename idperson idpartner
capture quietly save "$dir_data/temp_lesc3", replace
if _rc != 0 {
	shell rm "${dir_data}/temp_lesc3.dta"   // FI adaptation (2026-07-01, tiinasav): delete before save because FUSE marks file read-only after merge using
	quietly save "$dir_data/temp_lesc3", replace
}

restore

merge m:1 swv idpartner idhh using "$dir_data/temp_lesc3"
keep if _merge == 1 | _merge == 3

lab var lessp_c3 "Partner's activity status"
drop _merge

fre lessp_c3
tab lessp_c3 year, col 

* With retirement
preserve

keep swv idperson idhh les_c4
rename les_c4 lessp_c4
rename idperson idpartner
capture quietly save "$dir_data/temp_lesc4", replace
if _rc != 0 {
	shell rm "${dir_data}/temp_lesc4.dta"   // FI adaptation (2026-07-01, tiinasav): delete before save because FUSE marks file read-only after merge using
	quietly save "$dir_data/temp_lesc4", replace
}

restore

merge m:1 swv idpartner idhh using "$dir_data/temp_lesc4"
keep if _merge == 1 | _merge == 3 

lab var lessp_c4 "LABOUR MARKET: Partner's activity status"
lab val lessp_c4 les_c4
drop _merge

fre lessp_c4
tab lessp_c4 year, col 


/********************** OWN AND SPOUSE ACTIVITY LEVELS ************************/
gen lesdf_c4 = -9
replace lesdf_c4 = 1 if les_c3 == 1 & lessp_c3 == 1 & dcpst == 1 
	// Both employed
replace lesdf_c4 = 2 if les_c3 == 1 & (lessp_c3 == 2 | lessp_c3 == 3) & ///
	dcpst == 1 // Employed, spouse not employed
replace lesdf_c4 = 3 if (les_c3 == 2 | les_c3 == 3) & lessp_c3 == 1 & ///
	dcpst == 1 // Not employed, and spouse employed
replace lesdf_c4 = 4 if (les_c3 == 2 | les_c3 == 3) & ///
	(lessp_c3 == 2 | lessp_c3 == 3) & dcpst == 1 //Both not employed

lab def lesdf_c4 1 "Both employed" 2 "Employed and spouse not employed" ///
	3 "Not employed and spouse employed" 4 "Both not employed" -9 "Missing"
lab val lesdf_c4 lesdf_c4

lab var lesdf_c4 "LABOUR MARKET: Own and spouse activity status"

fre lesdf_c4
tab lesdf_c4 year, col
bys swv: sum lesdf_c4 if lesdf_c4 >= 0


/*************************** EMPLOYMENT EXPERIENCE ****************************/
gen liwwh = -9
replace liwwh = pl200 if pl200 >= 0 & pl200 != . 
replace liwwh = 55 if pl200 > 55 & pl200 != . //make upper censoring consistent

lab var liwwh "LABOUR MARKET: Number of years spent in paid work"

fre liwwh 
tab liwwh year, col 
bys swv: sum liwwh if liwwh >= 0


/************************* EDUCATIONAL ATTAINMENT *****************************/
/* 
Use pe040 variable, code negative values to missing
	Low education: 		Other qualification, no qualification
	Medium education: 	Other higher degree, A-level etc, GCSE etc
	High education: 	Degree
	
EU SILC variables: Variables top coded 
PE040 - Highest ISCED evel attained
	0		Pre-primary education	
	1		Primary education	
	2		Lower secondary education	
	3		(Upper) secondary education	
	4		Post-secondary non-tertiary education	
	5		1st & 2nd stage of tertiary education	
	100		Primary education	
	200		Lower secondary education 
	300		Upper secondary education (not further specified)
	344		Level completion, with direct access to tertiary education	
	353		Level completion, without direct access to tertiary education	
	354		Level completion, with direct access to tertiary education	
	400		Post-secondary non-tertiary education (not further specified) 
	450		Vocational education	
	500		Short cycle tertiary	

PE041- Highest ISCED evel attained
	0		No formal education or below ISCED 1	
	100		ISCED 1 Primary education	161	0.6	1.9
	200		ISCED 2 Lower secondary education 
	340		ISCED 3 Upper secondary education- general
	344		ISCED 3 Upper secondary education (general) 
			- level completion, w/ direct access to tertiary education 
	350		ISCED 3 Upper secondary education - vocational (age 35 and over)	
	353		ISCED 3 Upper secondary education (vocational) 
			- level completion, w/o direct access to tertiary education 
	354		ISCED 3 Upper secondary education (vocational) 
			- level completion, w/ direct access to tertiary education 
	450		ISCED 4 Post-secondary non-tertiary education - vocational	
	500		IT: ISCED 5 
	
AB: In 2021 pe041 replaced pe040. However for HU the values for earlier years 
in which pe040 was collected have not been converted into pe041 and pe040 is not 
in the dataset. Therefore many values for 2018-2020 missing for the later 
panels. For now merging observations from Clare's original panel which only goes 
up to 2020 and therefore doesn't have this problem because only includes pe040. 
*/

replace pe040 = . if pe040 < 0
sort  idperson swv

// FI adaptation (2026-07-03, tiinasav): merge from temp_orig_edu removed.
// HU needed this because pe040 was replaced by pe041 in 2021 without backcoding.
// FI uses a single 2005-2024 GESIS panel — check if pe040 has gaps post-2020;
// if so, investigate whether pe041 values can fill them directly.
// merge 1:1 year pid hid using "$dir_data/temp_orig_edu"
// replace pe040 = pe040_orig if pe040 == . & pe040_orig != .
// drop if _m == 2
// drop _m pe040_orig

* 2005-2020
gen deh_c3 = .
replace deh_c3 = 3 if pe040 == 0 | pe040 == 1 | pe040 == 2 | pe040 == 100 ///
	| pe040 == 200
replace deh_c3 = 2 if pe040 == 3 | pe040 == 4 | (pe040 >= 300 & pe040 < 500)
replace deh_c3 = 1 if pe040 == 5 | (pe040 >= 500 & pe040 <= 1000)
		
* 2021-2023		
replace deh_c3 = 3 if pe041 == 0 | pe041 == 100 | pe041 == 200
replace deh_c3 = 2 if pe041 >= 300 &  pe041 < 500
replace deh_c3 = 1 if pe041 >= 500 &  pe041 <= 800
		
lab var deh_c3 "Education status, 3 cat"
lab define l_deh_c3 3 "low" 2 "medium" 1 "high" 
lab values deh_c3 l_deh_c3
					
* Assume in initial education spell until at least 15 
* 	- education not yet assigned impose low for now	
replace deh_c3 = 3 if dag < ${age_leave_school} 

replace deh_c3 = -9 if deh_c3 == .

* FI adaptation (2026-07-27, tiinasav): missingness-by-year, RAW stage
* (before any imputation) - Table 17 (panel_summary HTML). Companion to
* diag_edu_missing_by_year_pass1.dta (after Pass 1, saved further below)
* and diag_edu_missing_by_year_final.dta (after Pass 2, saved near the end
* of this section) - same age filter (dag > 16) as the missingness logit
* model, so the three stages are directly comparable side by side.
preserve
	keep if dag > 16
	gen byte edu_missing_raw = (deh_c3 == -9)
	collapse (sum) n_missing = edu_missing_raw (count) n_obs = edu_missing_raw, by(swv)
	gen pct_missing = n_missing / n_obs * 100
	capture quietly save "${dir_data}/diag_edu_missing_by_year_raw.dta", replace
	if _rc != 0 {
		shell rm "${dir_data}/diag_edu_missing_by_year_raw.dta"
		quietly save "${dir_data}/diag_edu_missing_by_year_raw.dta", replace
	}
restore

fre deh_c3	// 10% missing, 74,846
fre dag if deh_c3 == -9  
fre year if deh_c3 == -9  
tab deh_c3 year, col
bys swv: sum deh_c3 if deh_c3 > 0 

gen deh_orig  = deh_c3 

* Impute missing values 
/* 
Impute missing values using the monotonicity of education. Individuals can only 
increase their educaiton level over time and there is a min and a mix, 
therefore can use lagged and lead values for those who have not been students 
in the intervening period (and sometimes before and after given max/min).
Max of 5 previous observations per indiviudal due to max 6 wave panel for each 
individual. 
*/

sort idperson swv
xtset idperson swv 

* Non-student dummy 
gen non_student = (les_c3 != 2)
replace non_student = . if les_c3 == -9		

* Variable containing imputed values 
gen imp_deh_mono = deh_c3 if deh_c3 > 0 

bysort idperson (swv): gen count = _n

sort idperson swv

* Looking backwards 
forvalues i = 2/5 {
	
	* High in the past, high today (max and monotonic)
	replace imp_deh_mono = imp_deh_mono[_n-1] if ///
		idperson == idperson[_n-1] & imp_deh_mono[_n-1] == 1 & ///
		imp_deh_mono == . & count == `i' 
	
	* Populate with previous observation if:
	
	* Remain a non-student 
	replace imp_deh_mono = imp_deh_mono[_n-1] if ///
		idperson == idperson[_n-1] & non_student[_n-1] == 1 & ///
		non_student == 1 & imp_deh_mono == . & imp_deh_mono[_n-1] != . & ///
		count == `i' 
		
	* Remain a student 	
	replace imp_deh_mono = imp_deh_mono[_n-1] if ///
		idperson == idperson[_n-1] & non_student[_n-1] == 0 & ///
		non_student == 0 & imp_deh_mono == . & imp_deh_mono[_n-1] != . & ///
		count == `i' 
		
	* Transition into education 	
	replace imp_deh_mono = imp_deh_mono[_n-1] if ///
		idperson == idperson[_n-1] & non_student[_n-1] == 1 & ///
		non_student == 0 & imp_deh_mono == . & imp_deh_mono[_n-1] != . & ///
		count == `i'

	* Student current, missing previous 
	replace imp_deh_mono = imp_deh_mono[_n-1] if ///
		idperson == idperson[_n-1] & non_student[_n-1] == . & ///
		non_student == 0 & imp_deh_mono == . & imp_deh_mono[_n-1] != . & ///
		count == `i' 		
		
	* Missing current, non-student previous 
	replace imp_deh_mono = imp_deh_mono[_n-1] if ///
		idperson == idperson[_n-1] & non_student[_n-1] == 1 & ///
		non_student == . & imp_deh_mono == . & imp_deh_mono[_n-1] != . & ///
		count == `i' 	
	
}

* Looking forwards

* Reverse sort
gsort idperson -swv 

forvalues i = 4(-1)1 {
	
	* Low in the future, low today (min and monotonicity)
	replace imp_deh_mono = imp_deh_mono[_n-1] if ///
		idperson == idperson[_n-1] & imp_deh_mono[_n-1] == 3 & ///
		imp_deh_mono == . & count == `i' 	
		
	* Populate with future observation if:
	
	* Remain a non-student 
	replace imp_deh_mono = imp_deh_mono[_n-1] if ///
		idperson == idperson[_n-1] & non_student[_n-1] == 1 & ///
		non_student == 1 & imp_deh_mono == . & imp_deh_mono[_n-1] != . & ///
		count == `i' 
		
	* Remain a student 
	replace imp_deh_mono = imp_deh_mono[_n-1] if ///
		idperson == idperson[_n-1] & non_student[_n-1] == 0 & ///
		non_student == 0 & imp_deh_mono == . & imp_deh_mono[_n-1] != . & ///
		count == `i' 	
		
	* Transition into education next year
	replace imp_deh_mono = imp_deh_mono[_n-1] if ///
		idperson == idperson[_n-1] & non_student[_n-1] == 0 & ///
		non_student == 1 & imp_deh_mono == . & imp_deh_mono[_n-1] != . & ///
		count == `i' 		
	
	* Missing current, student next
	replace imp_deh_mono = imp_deh_mono[_n-1] if ///
		idperson == idperson[_n-1] & non_student[_n-1] == 0 & ///
		non_student == . & imp_deh_mono == . & imp_deh_mono[_n-1] != . & ///
		count == `i' 	
	
	* Non-student current, missing next
	replace imp_deh_mono = imp_deh_mono[_n-1] if ///
		idperson == idperson[_n-1] & non_student[_n-1] == . & ///
		non_student == 1 & imp_deh_mono == . & imp_deh_mono[_n-1] != . & ///
		count == `i' 	
}

sort idperson swv 

tab deh_c3 // 10%

* Missing 
replace imp_deh_mono = -9 if imp_deh_mono == . 

tab imp_deh_mono // 6%

// FI adaptation (2026-12-21, tiinasav): PL's "gen flag_deh_imp_mono = 1 if
// ..." left every other row missing, so the flag was 1 or missing (-9 after
// the final recode), never 0, and the flag table (Table 19, rows 17 and 19)
// showed 100 %. Now 1 = imputed by deduction, 0 = not. imp_deh_mono is never
// missing here (recoded to -9 just above).
gen byte flag_deh_imp_mono = (imp_deh_mono != -9 & deh_c3 == -9)

lab var flag_deh_imp_mono "FLAG: =1, impute age using logical deduction"

* Comparison plot
twoway (histogram deh_c3 if deh_c3 > 0, percent color(blue%50) ///
	barwidth(0.8)) ///
	(histogram imp_deh_mono if imp_deh_mono > 0, percent color(red%50) barwidth(0.8)), ///
	title("Education imputation — full sample") ///
	legend(label(1 "Observed deh_c3") label(2 "Imputed imp_deh_mono") ) ///
	graphregion(color(white)) name(g_edu_imp_full, replace)
graph export "$dir_graphs/02_edu_imp_full.png", name(g_edu_imp_full) replace

twoway (histogram deh_c3 if deh_c3 > 0 & dag < 30 & dag > 16, percent ///
	color(blue%50) barwidth(0.8)) ///
	(histogram imp_deh_mono if imp_deh_mono > 0 & dag < 30 & dag > 16, percent ///
	color(red%50) barwidth(0.8)), ///
	title("Education imputation — ages 17–29") ///
	legend(label(1 "Observed deh_c3") label(2 "Imputed imp_deh_mono") ) ///
	graphregion(color(white)) name(g_edu_imp_young, replace)
graph export "$dir_graphs/02_edu_imp_young.png", name(g_edu_imp_young) replace

graph drop _all

* FI adaptation (2026-07-27, tiinasav): numeric version of the Figure 8/9
* comparison above (Table 17, panel_summary HTML) - exact percentages
* instead of only a visual bar-height comparison, for both the full sample
* and the 17-29 age group (where missing education is most common). Now
* includes the "Missing" category (deh_cat 9, standing in for -9) alongside
* High/Medium/Low/Missing, and the file is renamed
* diag_edu_dist_raw_pass1.dta - it is merged in 02B_panel_summary_FI.do
* with a same-shaped "final" (Pass 2) file into one combined Raw/Pass
* 1/Pass 2 table, mirroring Table 13's Raw/Capped/Imputed age table.
* Percentages are now of the TOTAL sample (including still-missing rows),
* not just the non-missing rows, so the 4 categories sum to 100% and the
* size of "Missing" is directly visible/comparable across stages.
foreach s in full young {
	if "`s'" == "full" local sfilt "1"
	else local sfilt "dag < 30 & dag > 16"

	quietly count if `sfilt'
	local n_tot_`s' = r(N)

	foreach cat in 1 2 3 9 {
		if `cat' == 9 local cc "-9"
		else local cc "`cat'"
		quietly count if deh_c3 == `cc' & `sfilt'
		local n_obs_`s'_`cat' = r(N)
		quietly count if imp_deh_mono == `cc' & `sfilt'
		local n_imp_`s'_`cat' = r(N)
	}
}

preserve
	clear
	set obs 8
	gen str8 sample = ""
	gen byte deh_cat = .
	gen long n_obs = .
	gen long n_imp = .
	gen double pct_obs = .
	gen double pct_imp = .

	local row = 0
	foreach s in full young {
		foreach cat in 1 2 3 9 {
			local row = `row' + 1
			replace sample = "`s'" in `row'
			replace deh_cat = `cat' in `row'
			replace n_obs = `n_obs_`s'_`cat'' in `row'
			replace n_imp = `n_imp_`s'_`cat'' in `row'
			replace pct_obs = `n_obs_`s'_`cat'' / `n_tot_`s'' * 100 in `row'
			replace pct_imp = `n_imp_`s'_`cat'' / `n_tot_`s'' * 100 in `row'
		}
	}
	capture quietly save "${dir_data}/diag_edu_dist_raw_pass1.dta", replace
	if _rc != 0 {
		shell rm "${dir_data}/diag_edu_dist_raw_pass1.dta"
		quietly save "${dir_data}/diag_edu_dist_raw_pass1.dta", replace
	}
restore

* Add imputed values to variable
replace deh_c3 = imp_deh_mono if deh_c3 == -9
		
fre deh_c3
fre dag if deh_c3 == -9  
fre year if deh_c3 == -9  
tab deh_c3 year, col
bys swv: sum deh_c3 if deh_c3 > 0 

count if deh_c3 == -9  // 44,266

/*
Still missing education level information if: 
- Missing education when transition out of education 
- Individual does not report any education level in their panel 
- Missing activity status and missing education level 
- Missing previous activity status (and now a non-student)

Use regression based imputation at the end of the file to impute the remaining
missing values. 
*/


* Create four category version with an unassigned cat for those in initial edu 
* spell 
gen deh_c4 = deh_c3 

replace deh_c4 = 0 if dag < ${age_leave_school} 
replace deh_c4 = 0 if ded == 1

lab var deh_c4 "Education status, 4 cat"
lab define deh_c4 3 "low" 2 "medium" 1 "high" 0 "na"
lab values deh_c4 deh_c4

count if deh_c4 == -9 	// 44,265
count if deh_c4 == -9 & les_c4 == -9  	// 3,031


/*************************** PARENT'S EDUCATION STATUS ************************/ 
/* 
There is no variable for parent's education status in EU-SILC, but can be 
made for those with parent IDs in the data.
1. Create mothers and fathers education levels in new file with person and hh id 
2. Merge by father and mother id and hh id 

However this requires individuals to live with their parents and therefore isn't
particularly useful for our purposes.

Create variables but leave missing so able to utilize the stadnard strucuture of 
SimPaths. 
*/

gen dehm_c4 = .
gen dehf_c4 = .
gen dehmf_c4 = . 

/*
preserve
keep swv idperson idhh deh_c3
drop if missing(deh_c3)
rename idperson idmother
rename deh_c3 mother_educ
capture quietly save "$dir_data/mother_edu", replace
if _rc != 0 {
	shell rm "${dir_data}/mother_edu.dta"   // FI adaptation (2026-07-01, tiinasav): delete before save because FUSE marks file read-only after merge using
	quietly save "$dir_data/mother_edu", replace
}

rename idmother idfather
rename mother_educ father_educ
capture quietly save "$dir_data/father_edu", replace
if _rc != 0 {
	shell rm "${dir_data}/father_edu.dta"   // FI adaptation (2026-07-01, tiinasav): delete before save because FUSE marks file read-only after merge using
	quietly save "$dir_data/father_edu", replace
}
restore

merge m:1 swv idmother idhh using "$dir_data/mother_edu" 
keep if _merge == 1 | _merge == 3
drop _merge
merge m:1 swv idfather idhh using "$dir_data/father_edu"
keep if _merge == 1 | _merge == 3
drop _merge

replace dehm_c4 = mother_educ
replace dehf_c4 = father_educ

fre dehm_c4 if dgn > 0 & dag > 0
fre dehf_c4 if dgn > 0 & dag > 0

* Identify the highest parental education status 
//recode dehm_c4 dehf_c4 (.=0) 
egen dehmf_c4 = rowmax(dehm_c4 dehf_c4)
lab var dehmf_c4 "highest parental education status"
fre dehmf_c4
//recode dehm_c4 dehf_c4 (0 = .) 
fre dehmf_c4 if dehm_c4 == . 
fre dehmf_c4 if dehf_c4 == . 

/* Only a third of the dataset has an observation for parental education and so 
the following code used to predict the value is not very accurate. 
Perhaps it could be improved using income or other related factors? For now, it 
is coded out.
 
*Predict highest parental education status if missing 
*Recode education level (outcome variable) so 1 = Low education, 
* 2 = Medium education, 3 = High education
recode dehmf_c4 ///
	(1 = 3) ///
	(3 = 1) ///
	, gen(dehmf_c4_recoded)
	
la def dehmf_c4_recoded 1 "Low" 2 "Medium" 3 "High"
la val dehmf_c4_recoded dehmf_c4_recoded
fre dehmf_c4_recoded

*ordered probit model to replace missing values  
recode dgn dag drgn1 (-9=.) , gen (dgn2 dag2 drgn12)
fre dgn2 dag2 drgn12

xi: oprobit dehmf_c4_recoded i.dgn2 dag2 ib8.drgn12 i.swv, vce(robust)
predict pred_probs1 pred_probs2 pred_probs3, pr

//Identify the category with the highest predicted probability
egen max_prob = rowmax(pred_probs1 pred_probs2 pred_probs3)
//Impute missing values based on predicted probabilities
gen imp_dehmf_c4_recoded = .
replace imp_dehmf_c4_recoded = 1 if max_prob == pred_probs1
replace imp_dehmf_c4_recoded = 2 if max_prob == pred_probs2
replace imp_dehmf_c4_recoded = 3 if max_prob == pred_probs3

fre imp_dehmf_c4_recoded if missing(dehmf_c4_recoded) 
fre imp_dehmf_c4_recoded if !missing(dehmf_c4_recoded)

recode imp_dehmf_c4_recoded ///
	(1 = 3) ///
	(3 = 1) ///
	, gen(imp_dehmf_c4)

tab2 imp_dehmf_c4_recoded imp_dehmf_c4

cap gen dehmf_c4_flag = missing(dehmf_c4) 
lab var dehmf_c4_flag "=1 if dehmf_c4 is imputed"
replace dehmf_c4 = round(imp_dehmf_c4) if missing(dehmf_c4) 
lab define dehmf_c4 1 "High" 2 "Medium" 3 "Low"

bys dehmf_c4_flag: fre dehmf_c4

drop dehmf_c4_recoded dgn2 dag2 drgn12 _Idgn2_1 _Iswv_* pred_probs* max_prob ///
	imp_dehmf_c4_recoded imp_dehmf_c4
*/
*/


/*************************** RETURN TO EDUCATION ******************************/
/*
Only populated when at risk of transitioning into education 
*/
xtset idperson swv
sort idperson swv 

cap gen der = -9
replace der = 0 if l.ded == 0 & l.les_c3 != 2 & l.les_c3 != -9  
replace der = 1 if les_c3 == 2 & der == 0 
replace der = -9 if les_c3 == -9 

lab val der dummy
lab var der "Return to education"

fre der // 51% of observation missing value 
tab der year, col 
bys swv: sum der if der >= 0

* Can not return to education once retired
sort idperson swv 
replace der = -9 if l.les_c4 == 4 

* Check consistency 
tab der ded 

tab dag der

tab der les_c3
tab der les_c4
	
	
/******************************* LEAVE EDUCATION ******************************/
/*
Only populated if can transition out of education 
Populated if can choose to leave education in the simulation, aged 16-29
*/
sort idperson swv 

gen sedex = -9 
replace sedex = 0 if l.les_c3 == 2 & les_c3 != -9 
replace sedex = 1 if les_c3 != 2 & sedex == 0 & les_c3 != -9 

* Make consistent with the simulation 
* Cannot leave school before turnign 16
replace sedex = -9 if dag < ${age_leave_school}
* Do not have the choice to leave school after the age of 29 (1 year only)
replace sedex = -9 if dag >= ${age_force_leave_spell1_edu}
	
lab val sedex dummy
lab var sedex "Transition out of education"

fre sedex // 84% missing
fre sedex if sedex > -9 // 29% leave
tab sedex year, col

* Check consistency 
tab ded sedex
tab sedex les_c3
tab sedex les_c4

tab dag sedex 


/****************************** RETIRED ***************************************/
gen dlrtrd = 0
replace dlrtrd = 1 if les_c4 == 4

replace dlrtrd = -9 if les_c3 == -9

// FI adaptation (2026-08-31, tiinasav): backfill genuinely missing years to
// 0 ("not yet retired") whenever a LATER year for the same person already
// confirms dlrtrd==0. This is not a new assumption - les_c4==4 is already an
// absorbing state (see the "kerran eläkkeellä, aina eläkkeellä" carry-
// forward at the les_c4 stage above), so dlrtrd is monotone non-decreasing
// over a person's panel: if a later year is confirmed not-yet-retired,
// every earlier year must also be not-yet-retired, whether it was reported
// or not. Cascades through any number of consecutive missing years by
// walking backwards (descending swv) - the same single-command cascading
// mechanism the les_c4 carry-forward uses, just walking the opposite
// direction and propagating 0 instead of 4. Deliberately does NOT touch a
// missing year that is instead followed by a confirmed 1 (entered
// retirement): unlike the "later year is 0" case, that pattern does not pin
// down a single true value for the gap year (the transition could have
// happened in the gap itself, or only in the year data resumes), so
// resolving it would require an assumption, not a deduction - left as -9.
gen byte flag_dlrtrd_backfill = (dlrtrd == -9)
gsort idperson -swv
replace dlrtrd = 0 if idperson == idperson[_n-1] & dlrtrd == -9 & ///
	dlrtrd[_n-1] == 0
sort idperson swv
replace flag_dlrtrd_backfill = 0 if flag_dlrtrd_backfill == 1 & dlrtrd == -9

lab var flag_dlrtrd_backfill ///
	"FLAG: Backfilled missing dlrtrd to 0 - a later year confirms not yet retired"

// FI adaptation (2026-08-31, tiinasav): at the user's explicit request -
// resolves the "0 0 NA 1" bridge-gap case (a dlrtrd==-9 row bounded by a
// confirmed 0 at the nearest earlier known year and a confirmed 1 at the
// nearest later known year) by drawing, once per gap, a uniformly random
// candidate year within it to be the transition year - 2 candidate years
// gives a fair coin flip (the single-missing-year case discussed in
// chat), more candidates for a longer gap get equal weight each. This IS
// an assumption about timing, not a deduction like the backfill just
// above - so every resolved row is flagged via
// flag_dlrtrd_bridge_imputed, for anyone who wants to exclude these from
// analyses that require directly-observed transitions. Runs after the
// backfill above (so the "known" set it searches already includes
// anything the backfill just resolved) and before drtren is computed
// just below, so drtren's own unmodified formula naturally derives the
// correct value for every resolved row: once dlrtrd is fully 0/1 across
// a resolved gap, "replace drtren = 1 if dlrtrd==1 & l.dlrtrd==0" finds
// exactly the drawn transition year, and every other row in the gap
// correctly stays -9, same as any other already-retired,
// not-newly-transitioning row elsewhere in the data (see chat discussion
// for the full reasoning). Uses $bridge_impute_seed
// (00A_master_conditions_FI.do) so this is reproducible across runs.
if "${bridge_impute_seed}" == "" {
	display as error "bridge_impute_seed not set - run 00A_master_conditions_FI.do first (in this same Stata session), then re-run this file."
	exit 198
}
set seed ${bridge_impute_seed}

sort idperson swv
gen byte dlrtrd_known_br = (dlrtrd == 0 | dlrtrd == 1)
gen temp_dlrtrd_nomiss_br = dlrtrd if dlrtrd_known_br

* Nearest earlier known value + its year, carried forward
gen last_known_dlrtrd_br = temp_dlrtrd_nomiss_br
gen year_last_known_br   = year if dlrtrd_known_br
replace last_known_dlrtrd_br = last_known_dlrtrd_br[_n-1] if ///
	idperson == idperson[_n-1] & missing(last_known_dlrtrd_br)
replace year_last_known_br = year_last_known_br[_n-1] if ///
	idperson == idperson[_n-1] & missing(year_last_known_br)

* Nearest later known value + its year, carried backward
gsort idperson -swv
gen next_known_dlrtrd_br = temp_dlrtrd_nomiss_br
gen year_next_known_br   = year if dlrtrd_known_br
replace next_known_dlrtrd_br = next_known_dlrtrd_br[_n-1] if ///
	idperson == idperson[_n-1] & missing(next_known_dlrtrd_br)
replace year_next_known_br = year_next_known_br[_n-1] if ///
	idperson == idperson[_n-1] & missing(year_next_known_br)
sort idperson swv

gen byte flag_dlrtrd_bridge_imputed = (dlrtrd == -9 & ///
	last_known_dlrtrd_br == 0 & next_known_dlrtrd_br == 1)
gen gap_length_years_br = year_next_known_br - year_last_known_br if ///
	flag_dlrtrd_bridge_imputed == 1

* Saved BEFORE the random draw below, for 07B_reg_retirement_summary_FI.do's
* "dlrtrd bridge-gap" table (entry 279) - now shows how many rows were
* resolved this way each year, not how many remain open (there are none
* left once this block finishes running).
preserve
    collapse (sum) n_bridge_01 = flag_dlrtrd_bridge_imputed ///
        (mean) avg_gap_length_years = gap_length_years_br, by(year)
    capture quietly save "${dir_data}/diag_dlrtrd_bridge01_by_year.dta", replace
    if _rc != 0 {
        shell rm "${dir_data}/diag_dlrtrd_bridge01_by_year.dta"
        quietly save "${dir_data}/diag_dlrtrd_bridge01_by_year.dta", replace
    }
restore

* One random draw per gap INSTANCE (same idperson + same bookend years),
* not per row - a multi-year gap must resolve consistently (can't have
* year n+1 randomly "retired" and year n+2 randomly "not yet retired"
* within the very same gap).
egen long gap_id_br = group(idperson year_last_known_br) if ///
	flag_dlrtrd_bridge_imputed == 1
bysort gap_id_br (swv): gen double gap_draw_br = ///
	ceil(runiform() * gap_length_years_br) if _n == 1 & ///
	flag_dlrtrd_bridge_imputed == 1
bysort gap_id_br (swv): replace gap_draw_br = gap_draw_br[1] if ///
	flag_dlrtrd_bridge_imputed == 1

replace dlrtrd = 0 if flag_dlrtrd_bridge_imputed == 1 & ///
	(year - year_last_known_br) < gap_draw_br
replace dlrtrd = 1 if flag_dlrtrd_bridge_imputed == 1 & ///
	(year - year_last_known_br) >= gap_draw_br

* FI adaptation (2026-09-01, tiinasav): additional diagnostic requested by the
* user, to test whether the bridge-gap fix's small per-year effect (e.g. 2020:
* 2.22% -> 2.57%, well under the naive back-of-envelope projection) is because
* a multi-year gap's single random draw spreads the resolved transition across
* several candidate calendar years instead of concentrating it in the year
* with the most raw missing rows. n_bridge_rows_dated_year (by year Y) counts
* existing -9 rows dated Y before resolution - same measure as n_bridge_01
* above. n_bridge_landed (by year Y) counts GAP INSTANCES (not rows) whose
* random draw actually placed the transition (dlrtrd first == 1) in year Y -
* i.e. the year drtren==1 fires for that person. Comparing the two by year
* shows how much a raw-missingness spike (e.g. 2020) gets diluted across
* neighbouring years once resolved.
preserve
    collapse (sum) n_bridge_rows_dated_year = flag_dlrtrd_bridge_imputed, by(year)
    tempfile bridge_rows_dated_yr
    quietly save `bridge_rows_dated_yr'
restore

preserve
    keep if flag_dlrtrd_bridge_imputed == 1
    bysort gap_id_br (swv): keep if _n == 1
    gen landed_year_br = year_last_known_br + gap_draw_br
    gen byte one_br = 1
    collapse (sum) n_bridge_landed = one_br, by(landed_year_br)
    rename landed_year_br year
    tempfile bridge_landed_yr
    quietly save `bridge_landed_yr'
restore

preserve
    use `bridge_rows_dated_yr', clear
    merge 1:1 year using `bridge_landed_yr', nogen
    replace n_bridge_rows_dated_year = 0 if missing(n_bridge_rows_dated_year)
    replace n_bridge_landed = 0 if missing(n_bridge_landed)
    sort year
    capture quietly save "${dir_data}/diag_dlrtrd_bridge_landed_by_year.dta", replace
    if _rc != 0 {
        shell rm "${dir_data}/diag_dlrtrd_bridge_landed_by_year.dta"
        quietly save "${dir_data}/diag_dlrtrd_bridge_landed_by_year.dta", replace
    }
restore

drop dlrtrd_known_br temp_dlrtrd_nomiss_br last_known_dlrtrd_br ///
	year_last_known_br next_known_dlrtrd_br year_next_known_br ///
	gap_length_years_br gap_id_br gap_draw_br

lab var flag_dlrtrd_bridge_imputed ///
	"FLAG: dlrtrd/drtren resolved via random per-gap draw (0 0 NA 1 bridge case) - assumption, not deduction"

fre flag_dlrtrd_bridge_imputed

sort idperson swv

lab var dlrtrd "DEMOGRAPHIC : Retired"

fre dlrtrd // 31.36% retired
tab dlrtrd year, col

tab les_c3 dlrtrd
tab les_c4 dlrtrd


/**************************** ENTER RETIREMENT ********************************/
/* 
Only populated if at risk of transition.
*/
sort idperson swv
gen drtren = -9

// FI adaptation (2026-08-31, tiinasav): classify "not yet retired" from the
// CURRENT year's dlrtrd directly instead of only its lag. dlrtrd is reliable
// on its own now - les_c4 is absorbing, and dlrtrd's remaining missing years
// were just backfilled to 0 immediately above wherever a later year
// confirms not-yet-retired (flag_dlrtrd_backfill) - so there is no need to
// depend on l.dlrtrd alone. The original "replace drtren = 0 if l.dlrtrd ==
// 0" checked only the PRIOR year, so a row whose CURRENT year's status was
// itself unknown (dlrtrd==-9, e.g. a broken idperson/pb030 link into that
// year) silently became "0" (confirmed not retired) instead of staying
// excluded (-9) - this understated the at-risk-of-transition population
// specifically in years with poor raw coverage (see the retirement
// transition rate investigation, CHANGES_TO_CODE.md entries 256-276).
// "Entered retirement" (=1) is unchanged in rigor: it still requires BOTH
// the current year to be retired AND the prior year to be confirmed
// not-yet-retired - a single missing year immediately before a genuine
// transition (e.g. employed -> missing -> retired) is a distinct, narrower
// gap this change does not close; see chat discussion for why closing it
// would require an assumption about timing, not just this reordering.
replace drtren = 0 if dlrtrd == 0
replace drtren = 1 if dlrtrd == 1 & l.dlrtrd == 0

* Impose simulation eligability
replace drtren = -9 if dag < $age_can_retire

lab val drtren dummy
lab var drtren "DEMOGRAPHIC: Enter retirement"

fre drtren //54.5% missing
tab drtren year, col

tab drtren les_c4

* FI adaptation (2026-08-27, tiinasav): saved for 02B_panel_summary_FI.do's
* own "TEMPORARY: drtren coverage by year" table - drtren is R1a/R1b's
* (07_reg_retirement_FI.do) actual dependent variable, and it needs the
* PRIOR wave's row for the same idperson (=upid, see the "clonevar
* idperson = upid" line near the top of this file) to be anything other
* than missing (-9). Saved here, right after drtren is finalized, so the
* report can show its own year-by-year coverage downstream of every
* upstream fix (01_prepare_pooled_data_FI.do's majority-vote pb030 dedup,
* 01B_fix_pl031_gap_FI.do's pl031 backfill) - the closest diagnostic yet
* to "are the regressions actually getting real data" for a given year.
preserve
    gen byte obs = 1
    gen byte drtren_m9 = (drtren == -9)
    gen byte drtren_0  = (drtren == 0)
    gen byte drtren_1  = (drtren == 1)
    * FI adaptation (2026-08-27, tiinasav): a real run showed the overall
    * % valid looking normal for 2020/2021 (~15%, in line with every other
    * year) - reassuring, but the "-9" bucket mixes two very different
    * populations: people below $age_can_retire (forced to -9 by "Impose
    * simulation eligability" above, regardless of whether l.dlrtrd was
    * even available - normal, unrelated to the pb030/upid issue this
    * investigation is chasing) and people AT OR ABOVE that age whose -9
    * reflects a genuinely missing l.dlrtrd. Since roughly 85% of every
    * year is age-ineligible, that much larger group can mask a real
    * coverage problem specific to the age-eligible (R1a/R1b-relevant)
    * population. Splitting by age_eligible uses drtren's CURRENT value
    * for that check safely - the age overwrite above only ever touches
    * dag < $age_can_retire rows, so for the age-eligible subset drtren's
    * final value is identical to what it was before that overwrite ran.
    gen byte age_eligible = (dag >= $age_can_retire)
    gen byte elig_missing = drtren_m9 & age_eligible
    gen byte elig_valid   = (drtren_0 | drtren_1) & age_eligible
    collapse (sum) n_obs = obs n_drtren_missing = drtren_m9 ///
        n_drtren_notret = drtren_0 n_drtren_ret = drtren_1 ///
        n_age_eligible = age_eligible n_elig_missing = elig_missing ///
        n_elig_valid = elig_valid, by(year)
    gen pct_drtren_valid = (n_drtren_notret + n_drtren_ret) / n_obs * 100
    gen pct_elig_valid   = n_elig_valid / n_age_eligible * 100
    capture quietly save "${dir_data}/diag_drtren_by_year.dta", replace
    if _rc != 0 {
        shell rm "${dir_data}/diag_drtren_by_year.dta"
        quietly save "${dir_data}/diag_drtren_by_year.dta", replace
    }
restore

// FI adaptation (2026-08-31, tiinasav): the "0 0 NA 1" bridge-gap
// diagnostic that used to live here (entry 279) moved up to right after
// the dlrtrd backfill, above the RETIRED section's "sort idperson swv" /
// "lab var dlrtrd" lines - it now RESOLVES these rows (random per-gap
// draw, at the user's request) rather than only counting them, so it has
// to run before drtren is computed just above, not after. See that
// block's own comment (and flag_dlrtrd_bridge_imputed) for the full
// reasoning; diag_dlrtrd_bridge01_by_year.dta is still saved there, now
// showing how many rows were resolved each year rather than how many
// remain open.


/**************************** PENSION AGE *************************************/
// FI adaptation (2026-10-02, tiinasav): year- and sex-specific age, as in the
// PL original, but read from 00A's pension_age_table ("<year> <age men>
// <age women>" rows) instead of PL's inline years and ages, so this block
// serves any country's schedule. Replaces the flat 65 / 65 of
// pension_age_men / pension_age_women (2026-07-03), which differed from the
// 63 / 64 that Java uses for the same regressors (FixedRetirementAge, see
// 00A). The year is the interview year stm, the year dag refers to.
if "${pension_age_table}" == "" {
	display as error "pension_age_table is not set - run 00A_master_conditions_FI.do first."
	exit 198
}
local pa_n : word count ${pension_age_table}
if mod(`pa_n', 3) != 0 {
	display as error "pension_age_table (00A) must hold <year> <age men> <age women> rows; it has `pa_n' words, not a multiple of 3."
	exit 198
}

gen pension_age = .
forvalues i = 1(3)`pa_n' {
	local pa_yr : word `i' of ${pension_age_table}
	local pa_m  : word `=`i'+1' of ${pension_age_table}
	local pa_f  : word `=`i'+2' of ${pension_age_table}
	quietly replace pension_age = `pa_m' if stm == `pa_yr' & dgn == 1
	quietly replace pension_age = `pa_f' if stm == `pa_yr' & dgn == 0
}

quietly count if missing(pension_age) & inlist(dgn, 0, 1) & !missing(stm)
if r(N) > 0 {
	quietly levelsof stm if missing(pension_age) & inlist(dgn, 0, 1) & !missing(stm), local(pa_missing) clean
	display as error "pension_age_table (00A) has no row for interview year(s): `pa_missing'."
	// FI adaptation (2026-10-05, tiinasav): show the table this session
	// holds - the global comes from the last 00A run, so an older 00A
	// (not re-run, or not synced to Linux) lacks rows the current one has.
	display as error "pension_age_table in this Stata session: ${pension_age_table}"
	display as error "If 00A_master_conditions_FI.do already has a row for these years, sync it and run 00A again in this session; otherwise add the rows to 00A."
	exit 198
}

tab stm dgn, summarize(pension_age) means nostandard nofreq

gen dagpns = 0
replace dagpns = 1 if !missing(pension_age) & dag >= pension_age

fre dagpns

* Became eligible for the state pension this year
gen dagpns_y = 0
replace dagpns_y = 1 if !missing(pension_age) & dag == pension_age

* Became eligible for state pension last year (age + 1)
gen dagpns_y1 = 0
replace dagpns_y1 = 1 if !missing(pension_age) & dag == pension_age + 1

drop pension_age

lab var dagpns   "DEMOGRAPHIC: At or above statutory pension age"
lab var dagpns_y  "DEMOGRAPHIC: Reached statutory pension age this year"
lab var dagpns_y1 "DEMOGRAPHIC: Reached statutory pension age last year (age+1)"

tab dag dagpns_y


/**************************** PENSION AGE OF SPOUSE ***************************/
* Above state pension age dummy 
preserve

keep swv idperson idhh dagpns
rename dagpns dagpns_sp
rename idperson idpartner

capture quietly save "$dir_data/temp_dagpns", replace
if _rc != 0 {
	shell rm "${dir_data}/temp_dagpns.dta"   // FI adaptation (2026-07-01, tiinasav): delete before save because FUSE marks file read-only after merge using
	quietly save "$dir_data/temp_dagpns", replace
}

restore

merge m:1 swv idpartner idhh using "$dir_data/temp_dagpns"
keep if _merge == 1 | _merge == 3
drop _merge

lab var dagpns_sp "Pension age - partner"

replace dagpns_sp = -9 if idpartner < 0

* At age when can first claim state pension or year after
preserve

keep swv idperson idhh dagpns_y dagpns_y1 
rename dagpns_y dagpns_y_sp
rename dagpns_y1 dagpns_y1_sp
rename idperson idpartner

capture quietly save "$dir_data/temp_dagpns_y", replace
if _rc != 0 {
	shell rm "${dir_data}/temp_dagpns_y.dta"   // FI adaptation (2026-07-01, tiinasav): delete before save because FUSE marks file read-only after merge using
	quietly save "$dir_data/temp_dagpns_y", replace
}

restore

merge m:1 swv idpartner idhh using "$dir_data/temp_dagpns_y"
keep if _merge == 1 | _merge == 3
drop _merge

lab var dagpns_y_sp "Age became eligable for pension - partner"
lab var dagpns_y1_sp "Age+1 became eligable for pension - partner"

replace dagpns_y_sp = -9 if idpartner < 0
replace dagpns_y1_sp = -9 if idpartner < 0

fre dagpns_sp 
fre dagpns_y_sp
fre dagpns_y1_sp


/*************************** NOT RETIRED WORK STATUS **************************/
gen lesnr_c2 = -9 

replace lesnr_c2 = 0 if les_c4 == 1
replace lesnr_c2 = 1 if inrange(les_c4,2,3)
	
lab var lesnr_c2 "Not retired work status"
lab define lesnr_c2 0 "in work" 1 "not in work"
lab val lesnr_c2 lesnr_c2 

fre lesnr_c2 
tab lesnr_c2 year, col


/*************************** SAME SEX PARTNERSHIP *****************************/
gen ssscp = 0 if idpartner > 0
replace ssscp = 1 if dcpst == 1 & dgn == dgnsp & dgnsp != .

lab val ssscp dummy
lab var ssscp "Partnership is same sex"

fre ssscp //0.02%
tab ssscp year, col


/*************************** PARTNERSHIP DURATION *****************************/
/*
There are no equivalent variables in EU-SILC for partnership duration 
prior to the entry into the panel.
Max duration is 4 years due to individual panel length
*/
preserve 

keep idperson idpartner swv 
replace idpartner = . if idpartner < 0

xtset idperson swv 
tsspell idpartner 
rename _seq partnershipDuration 
replace partnershipDuration = . if idpartner == .

keep swv idperson partnershipDuration 

capture quietly save "$dir_data/temp_partnershipDuration", replace
if _rc != 0 {
	shell rm "${dir_data}/temp_partnershipDuration.dta"   // FI adaptation (2026-07-01, tiinasav): delete before save because FUSE marks file read-only after merge using
	quietly save "$dir_data/temp_partnershipDuration", replace
}

restore

merge 1:1 swv idperson using "$dir_data/temp_partnershipDuration", keep(1 3) ///
	nogen 

gen dcpyy = partnershipDuration if idpartner > 0
replace dcpyy = partnershipDuration if (idpartner > 0)
lab var dcpyy "Years in partnership"

by swv: fre dcpyy

* Alternative - observed with partnered status for x consecutive years
sort idperson swv 
gen dcpyy_st = 1 if dcpst == 1 
replace dcpyy_st = dcpyy_st + dcpyy_st[_n-1] if idperson == idperson[_n-1] & ///
	swv == swv[_n-1] + 1 & dcpyy_st != . & dcpyy_st[_n-1] != . 
	
lab var dcpyy_st "Observed with partnered status for x consecutive years"

replace dcpyy = -9 if dcpyy == . 
replace dcpyy_st = -9 if dcpyy_st == . 

tab dcpyy_st swv, col

tab dcpst dcpyy_st


/*********************** YEAR PRIOR TO ENDING RELATIONSHIP ********************/
/* 
Impossible to know for the most recent wave so set to 0 to keep the variable.
All observations populated, not just those in a relationship 
*/
sort idperson swv 

gen scpexpy = 0
replace scpexpy = 1 if f.dcpex == 1 
replace scpexpy = -9 if swv == $last_data_year   // no next-year data for last panel year
// FI adaptation (2026-12-21, tiinasav): also -9 when the next wave is missing
// for other reasons (the person leaves the panel before the last year, or
// a gap). f.dcpex is then missing, so "f.dcpex == 1" left these rows at 0
// ("not the year before a separation") although it is unknown. f.dcpex ==
// -9 (not partnered, so not at risk) still gives 0. Nothing downstream
// reads scpexpy.
replace scpexpy = -9 if missing(f.dcpex)

lab val scpexpy dummy
lab var scpexpy "Year prior to exiting partnership"

fre scpexpy // 1%
tab scpexpy year, col 


/*************************** FEMALE FERTILE DUMMY *****************************/
gen sprfm = 0
replace sprfm = 1 if dgn == 0 & dag >= ${age_have_child_min} & ///
	dag <= ${age_have_child_max}

lab val sprfm dummy
lab var sprfm "Woman in fertility range dummy (18-49)"

fre sprfm 
tab sprfm year, col


/**************************** NUMBER OF CHILDREN ******************************/
/* 
Note idmother and idfather are not just reported if the bioloigcal parent but 
also the step parent etc. 
Doesn't account for the age of the mother, therefore permits teenage and old
mothers. 
*/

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

capture quietly save "$dir_data/temp_depChild_mother", replace
if _rc != 0 {
	shell rm "${dir_data}/temp_depChild_mother.dta"   // FI adaptation (2026-07-01, tiinasav): delete before save because FUSE marks file read-only after merge using
	quietly save "$dir_data/temp_depChild_mother", replace
}

restore 

merge 1:m idperson swv using "$dir_data/temp_depChild_mother"
// FI adaptation (2026-12-21, tiinasav): keep only parents who are in the
// data. A parent id with no row of its own (_merge == 2) used to add an
// empty row (only idperson, swv and the child counts), which stopped the
// obs_earnings_hourly assert. The rule on links to persons not in the
// data (after idmother is built) now prevents such ids; this is the
// safety net, and the count should be 0.
count if _merge == 2
drop if _merge == 2
drop _merge
// FI adaptation (2026-12-21, tiinasav): no empty rows, one row per person
// and wave (dc_check_rows_FI.do).
do "$dir_do/dc_check_rows_FI.do" "02: after the mother child-count merge"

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

capture quietly save "$dir_data/temp_depChild_father", replace
if _rc != 0 {
	shell rm "${dir_data}/temp_depChild_father.dta"   // FI adaptation (2026-07-01, tiinasav): delete before save because FUSE marks file read-only after merge using
	quietly save "$dir_data/temp_depChild_father", replace
}

restore 

merge 1:m idperson swv using "$dir_data/temp_depChild_father"
// FI adaptation (2026-12-21, tiinasav): keep only parents who are in the
// data. A parent id with no row of its own (_merge == 2) used to add an
// empty row (only idperson, swv and the child counts), which stopped the
// obs_earnings_hourly assert. The rule on links to persons not in the
// data (after idmother is built) now prevents such ids; this is the
// safety net, and the count should be 0.
count if _merge == 2
drop if _merge == 2
drop _merge
// FI adaptation (2026-12-21, tiinasav): no empty rows, one row per person
// and wave (dc_check_rows_FI.do).
do "$dir_do/dc_check_rows_FI.do" "02: after the father child-count merge"

gen dnc = 0 
gen dnc02 = 0 

replace dnc = dnc_m if dgn == 0 & dnc_m < . 
replace dnc02 = dnc02_m if dgn == 0 & dnc_m < . 

replace dnc = dnc_f if dgn == 1 & dnc_f < . 
replace dnc02 = dnc02_f if dgn == 1 & dnc_f < . 

lab var dnc "Number of own dependent children 0-${age_max_dep_child} in hh"
lab var dnc02 "Number of own dependent children aged 0-2 in hh"

drop dnc_* dnc02_*


fre dnc dnc02
tab dnc year, col
tab dnc02 year, col
bys year: sum dnc 
bys year: sum dnc02 

sum dag if dnc != 0 , de

tab dag year if dgn == 0 & dnc > 0 , col
tab dag year if dgn == 1 & dnc > 0 , col

/*
No age consistency imposed here 
*/

count if dag > 42 & dgn == 0 & dnc02 > 0 & dnc02 != . // 246 cases 
count if dag > 44 & dgn == 0 & dnc02 > 0 & dnc02 != . // 101 cases 


/*********************** NUMBER OF NEW BORN CHILDREN **************************/
gen child0 = 0
replace child0 = 1 if dag < 1 
bysort idmother swv: egen dchpd = total(child0) if idmother > 0

fre dchpd

preserve 

keep swv idmother dchpd
rename idmother idperson 
rename dchpd mother_dchpd

drop if idperson < 0

collapse (max) mother_dchpd, by(idperson swv)
duplicates report idperson swv

capture quietly save "$dir_data/mother_dchpd", replace
if _rc != 0 {
	shell rm "${dir_data}/mother_dchpd.dta"   // FI adaptation (2026-07-01, tiinasav): delete before save because FUSE marks file read-only after merge using
	quietly save "$dir_data/mother_dchpd", replace
}

restore 

merge 1:1 swv idperson using "$dir_data/mother_dchpd", keepusing (mother_dchpd)
keep if _merge == 1 | _merge == 3

replace mother_dchpd = 0 if dgn == 1
replace mother_dchpd = 0 if dgn == 0 & _m == 1

drop _merge
drop dchpd

rename mother_dchpd dchpd

lab var dchpd "Women's number of new born children"

fre dchpd 
tab dchpd year, col

tab dchpd dnc02 if dgn == 0 

tab dag dchpd if dgn == 0 

* FI adaptation (2026-07-08, tiinasav): save age distribution of women with
* a new-born child (dchpd==1) for panel_summary HTML (Table 9) instead of
* listing to console — motivates the age_have_child_max flag below.
preserve
    keep if dgn == 0 & dchpd == 1
    gen byte obs = 1
    collapse (sum) n_births = obs, by(dag)
    capture quietly save "${dir_data}/diag_fertility_age.dta", replace
    if _rc != 0 {
    	shell rm "${dir_data}/diag_fertility_age.dta"
    	quietly save "${dir_data}/diag_fertility_age.dta", replace
    }
restore

gen flag_old_mother = (dchpd == 1 & dag > ${age_have_child_max} & dgn == 0)

lab var flag_old_mother "FLAG: Have a new born child above the max fertile age"

replace dchpd = -9 if flag_old_mother == 1

tab dag dchpd if dgn == 0, row

gen give_birth = (dchpd > 0 & dchpd < 4)

tab dag give_birth if dgn == 0, col

// FI adaptation (2026-07-27, tiinasav): added "discrete" - same missing-bar/
// comb artifact as the age histogram fixed earlier (~line 442): without it,
// Stata's auto bin width doesn't align to whole years, and one bin lands on
// an integer boundary that catches almost no observations, showing as a
// near-empty gap right around the distribution's peak.
hist dag if give_birth == 1 &  dgn == 0, discrete name(g_birth_age, replace)
graph export "$dir_graphs/02_birth_age_mothers.png", name(g_birth_age) replace
graph drop _all


/***************************** ADULT CHILD FLAG *******************************/
/*
Decision 24/10/25: Agreed that to be an adult child the following conditions 
have to hold: 
	- 16+ years old
	- Not in a partnership 
	- Lives with at least one parent
	- Is at least 15 years younger than both of their parents
	- At least one parent in the hh is working age and not retired. 
*/

* Merge in parental age and activity status information 
preserve 

keep if dgn == 0
keep swv idhh idperson dag les_c4 dagpns
rename idperson idmother
rename dag dagmother
rename les_c4 les_c4_mother
rename dagpns dagpns_mother

capture quietly save "$dir_data/temp_mother_info", replace
if _rc != 0 {
	shell rm "${dir_data}/temp_mother_info.dta"   // FI adaptation (2026-07-01, tiinasav): delete before save because FUSE marks file read-only after merge using
	quietly save "$dir_data/temp_mother_info", replace
}

restore, preserve

keep if dgn == 1
keep swv idhh idperson dag les_c4 dagpns
rename idperson idfather
rename dag dagfather
rename les_c4 les_c4_father
rename dagpns dagpns_father

capture quietly save "$dir_data/temp_father_info", replace
if _rc != 0 {
	shell rm "${dir_data}/temp_father_info.dta"   // FI adaptation (2026-07-01, tiinasav): delete before save because FUSE marks file read-only after merge using
	quietly save "$dir_data/temp_father_info", replace
}

restore

merge m:1 swv idhh idmother using "$dir_data/temp_mother_info"
keep if _merge == 1 | _merge == 3
drop _merge

merge m:1 swv idhh idfather using "$dir_data/temp_father_info"
keep if _merge == 1 | _merge == 3
drop _merge


gen adultchildflag = 0 

* Adult children live with at least one parent, are at least 18 years old and 
* do not have a partner (have as 17 for the transition below)
replace adultchildflag = 1 if (!missing(dagmother) | !missing(dagfather)) ///
	& dag >= (${age_leave_parental_home} - 1) & idpartner <= 0	

* Not an adult child if both parents are retired and/or at statutory retirement
* age 
replace adultchildflag = 0 if dagpns_mother == 1 & dagpns_father == . 
replace adultchildflag = 0 if dagpns_mother == . & dagpns_father == 1 
replace adultchildflag = 0 if dagpns_mother == 1 & dagpns_father == 1 

replace adultchildflag = 0 if les_c4_mother == 4 & les_c4_father == . 
replace adultchildflag = 0 if les_c4_mother == . & les_c4_father == 4 
replace adultchildflag = 0 if les_c4_mother == 4 & les_c4_father == 4 

replace adultchildflag = 0 if les_c4_mother == 4 & dagpns_father == 1 
replace adultchildflag = 0 if les_c4_father == 4 & dagpns_mother == 1 

* Not an adult child if (both) parents are less than 15 years older than the 
* coresiding child
replace adultchildflag = 0 if dagfather - dag <= 15 & dagmother == . 
replace adultchildflag = 0 if dagfather == .  & dagmother - dag <= 15 
replace adultchildflag = 0 if dagfather - dag <= 15 & dagmother - dag <= 15 

* Account for cases missing information
replace adultchildflag = -9 if idmother != -9 & ///
	(dagmother == . | les_c4_mother == .) & ///
	dag >= (${age_leave_parental_home} - 1)
	
replace adultchildflag = -9 if idfather != -9 & ///
	(dagfather == . | les_c4_father == .) & ///
	dag >= (${age_leave_parental_home} - 1)
	
	
fre adultchildflag
tab adultchildflag year, col

tab dag if adultchildflag == 1 & swv > 2010


/************************ EXIT THE PARENTAL HOME ******************************/
/* 
Only populated if eligable for transition. 1 means that the individual exits the 
parental home. 
Leaving the parental home corresponds with the defintion of adult child; 
an individual can leave the parental home they move out of the hh or if they 
become the "responsible adult".  
*/
sort idperson swv

gen dlftphm = -9 
 
replace dlftphm = 0 if adultchildflag[_n-1] == 1  & adultchildflag != -9 & ///
	idperson == idperson[_n-1] & swv == swv[_n-1] + 1
	
replace dlftphm = 0 if dag == ${age_leave_parental_home} & adultchildflag == 1 
	
replace dlftphm = 1 if adultchildflag == 0 & adultchildflag[_n-1] == 1 & ///
	idperson == idperson[_n-1]  & swv == swv[_n-1] + 1

* Correct age fo adult child flag 
replace adultchildflag = 0 if dag == ${age_leave_parental_home} - 1
	
	
lab val dlftphm dummy
lab var dlftphm "DEMOGRAPHIC: Exit the Parental Home"

bys swv: fre dlftphm 
tab dlftphm year, col

tab dlftphm adultchildflag 


/************************ HOUSEHOLD COMPOSITION *******************************/
/*
Note: For consistency with the simulation adult children and children above
age to become responsible should be assigned "no children" category, even if 
there are some children in the household 
*/
* Without economic activity 
cap gen dhhtp_c4 = -9
replace dhhtp_c4 = 1 if dcpst == 1 & dnc == 0 //Coupled, no children
replace dhhtp_c4 = 2 if dcpst == 1 & dnc > 0 //Coupled, children
replace dhhtp_c4 = 3 if dcpst == 2 & dnc == 0  //| adultchildflag == 1) 
	//Not partnered, no children 
replace dhhtp_c4 = 4 if dcpst == 2 & dnc > 0 & dhhtp_c4 != 3 
	//Not partnered, children

lab def dhhtp_c4_lb 1 "Couple with no dep children" ///
	2 "Couple with dep children" ///
	3 "Single with no dep children" ///
	4 "Single with dep children"
lab val dhhtp_c4 dhhtp_c4_lb
lab var dhhtp_c4 "Household composition"

fre dhhtp_c4 // 3.53% single parents
tab dhhtp_c4 year, col 

* With economic activity 
gen dhhtp_c8 = . 

replace dhhtp_c8 = 1 if dhhtp_c4 == 1 & lessp_c3 == 1
replace dhhtp_c8 = 2 if dhhtp_c4 == 1 & lessp_c3 == 2
replace dhhtp_c8 = 3 if dhhtp_c4 == 1 & lessp_c3 == 3	
replace dhhtp_c8 = 4 if dhhtp_c4 == 2 & lessp_c3 == 1
replace dhhtp_c8 = 5 if dhhtp_c4 == 2 & lessp_c3 == 2
replace dhhtp_c8 = 6 if dhhtp_c4 == 2 & lessp_c3 == 3	
replace dhhtp_c8 = 7 if dhhtp_c4 == 3
replace dhhtp_c8 = 8 if dhhtp_c4 == 4

lab def dhhtp_c8 	1 "Couple with no children, spouse employed" ///
					2 "Couple with no children, spouse student" ///
					3 "Couple with no children, spouse not employed" ///
					4 "Couple with children, spouse employed" ///
					5 "Couple with children, spouse student" ///
					6 "Couple with children, spouse not employed" ///
					7 "Single with no children" ///
					8 "Single with children" 
lab val dhhtp_c8 dhhtp_c8	

lab var dhhtp_c8 "Household composition with economic activity info"

fre dhhtp_c8 // 1.87% single parents
tab dhhtp_c8 year, col 	
// FI adaptation (2026-07-20, tiinasav): replaced "bys swv: sum dhhtp_c8" with
// tabstat - one compact table instead of a repeated block per year (the
// category breakdown is already in "tab dhhtp_c8 year, col" just above; this
// keeps only n/mean as a quick per-year summary)
tabstat dhhtp_c8, by(swv) statistics(n mean) format(%9.3f) columns(statistics) 


/************************** OECD EQUIVALENCE SCALE ****************************/
* Temporary number of children 0-13 and 14-18 to create OECD hh equiv scale
gen depChild_013 = 1 if (dag >= 0 & dag <= 13) & (idmother > 0 | idfather > 0) 

gen depChild_1418 = 1 if (dag >= 14 & dag <= 18) & (idmother > 0 | idfather > 0) 

bys swv idhh: egen dnc013 = sum(depChild_013)
bys swv idhh: egen dnc1418 = sum(depChild_1418)
drop depChild_013 depChild_1418

gen moecd_eq = . //Modified OECD equivalence scale
replace moecd_eq = 1.5 if dhhtp_c4 == 1
replace moecd_eq = 0.3*dnc013 + 0.5*dnc1418 + 1.5 if dhhtp_c4 == 2
replace moecd_eq = 1 if dhhtp_c4 == 3
replace moecd_eq = 0.3*dnc013 + 0.5*dnc1418 + 1 if dhhtp_c4 == 4

drop dnc013 dnc1418


/******************** IN INITIAL EDUCATION SPELL AGE RANGE ********************/
gen sedag = 1 if dag >= $age_leave_school & dag <= $age_force_leave_spell1_edu
replace sedag = 0 if missing(sedag)

lab val sedag dummy
lab var sedag "Initial education spell age range"

fre sedag 
tab sedag year, col 


/***************** WAS IN INITIAL EDUCATION SPELL SAMPLE **********************/
/* 
Consists of those observed in education in all preceding periods t-1,t-2,t-n, 
where n is the number of observations of a particular individual we have.
1 includes first instance of not being in education.
*/
sort idperson swv 
gen sedcsmpl = 0
replace sedcsmpl = 1 if (dag >= ${age_leave_school} & ///
	dag < ${age_force_leave_spell1_edu}) & l.ded == 1 

lab var sedcsmpl "SYSTEM: Continuous education sample"
lab def sedcsmpl  1 "Aged 16-29 and were in continuous education"	
lab val sedcsmpl sedcsmpl


/********************** RETURN TO EDUCATION SAMPLE ****************************/
/*
Consists of those who have left their initial education spell above the age of 
16 adn not retired
*/
gen sedrsmpl = 0 
// FI adaptation (2026-12-21, tiinasav): "les_c4 != 4" replaced with
// inrange(les_c4, 1, 3) and "!missing(dag)" added, so that an unknown
// activity status (-9) or age does not enter the sample. Nothing downstream
// reads sedrsmpl.
replace sedrsmpl = 1 if dag >= ${age_leave_school} & !missing(dag) & inrange(les_c4, 1, 3) & ded == 0

lab var sedrsmpl "SYSTEM : Return to education sample"
lab def  sedrsmpl  1 "Aged 16+, not retired and not in initial education spell"
lab val sedrsmpl sedrsmpl


/******************* IN INITIAL EDUCATION SPELL SAMPLE ************************/
/* 
Generated from sedcsmpl and ded variables. Sample: Respondents who were in 
initial education spell and left it. 
*/
//fre ded
gen scedsmpl = 0 
replace scedsmpl = 1 if sedcsmpl == 1 & ded == 0 

lab var scedsmpl "SYSTEM : Not in continuous education sample"
lab def scedsmpl  1 "Left continuous education"
lab val scedsmpl scedsmpl


/**************************** INCOME VARIABLES ********************************/
/*
A key difference here appears to be that income in EU-SILC is yearly, whereas 
USoc has monthly income. Further, net income is usually not recorded, so all 
figures are gross. Also the income information covers the previous calender year 
and therefore actually is more relevant for the previous year. 

Note that for wages there is an inconsistency. Details about the adjustment 
below. 

Generate individual income variables:
*/
/* 
UK version: egen ypnb = rowtotal(fimnlabgrs_dv fimnpen_dv fimnmisc_dv ///
	inc_stp inc_tu inc_ma); 
inc_stp, inc_tu and inc_ma generated at the beginning from income file

1 - fimnlabgrs_dv: 	total personal monthly labour income gross: employee 
						cash or near cash income (gross). 
						
DP: Note that in UKHLS the variable fimnlabgrs_dv  contains "labour income" 
(see here: https://www.understandingsociety.ac.uk/documentation/...
mainstage/variables/fihhmnlabgrs_dv/_) 
so my understanding is that self-employment income should also be included here. 
SILC also has a variable py020g – fringe benefits – currently not included here 
(neither inlcuded in the EUROMOD definition of original income)  

EU-SILC version: 

py010g py050g py020g
					
py010g :  	Employee cash or near cash income 
py050g :	Cash benefits or losses from self-employment 
py020g : 	Non-cash employee income [Omitted]

These variables correspond to a the previous calender year. 

2 - fimnpen_dv: 	Monthly amount of net pension income		

DP: The Usoc description says that this variable includes receipts reported in 
the income data file where w_ficode equals [2] pension from a previous employer,
or [3]  pension from a spouse's previous employer.  
This is assumed to be reported net of tax. So in the UK these are occupational 
pensions.  
I think it is correct to use py080g in SILC as an equivalent. 
EU-SILC version: 

py080g 
												
py080g: 	Pension from individual	private	plans	

3 - fimnmisc_dv: 	monthly amount of net miscellaneous income

DP: The Usoc description says this includes receipts reported in the income data 
file where w_ficode equals 
-  educational grant (not student loan or tuition fee loan), 
-  payments from a family member not living here, or 
-  any other regular payment (not asked in Wave 1). This is assumed to be 
	reported net of tax. 

During our last discussion it became clear that this variable was meaning to 
approximate EUROMOD market income, which does not include scholarships 
(they are considered as benefits) ==> 
==> they have to be removed from the market income in the UK as well.   

4 -  "inc_stp" "inc_tu" "inc_ma" are generated in the UK  do-file called 
"01_prepare_ukhls_pooled_data" 
gen inc_stp = frmnthimp_dv if ficode == 1 (NI Retirement/State Retirement 
(Old Age) Pension) ==> the decision was not to include state pensions  

gen inc_tu = frmnthimp_dv if ficode == 25 (Trade Union / 
Friendly Society Payment)

gen inc_ma = frmnthimp_dv if ficode == 26 (Maintenance or Alimony)

EU SILC variables: 

hy080g hy081g hy110g hy040g hy090g

hy080g: 	Regular interhousehold cash transfer received
hy081g: 	Alimony and maintenance payments 
hy110g: 	Income received by people aged under 16
hy040g: 	Income frm rental of a property or land 
hy090g: 	Intrst, div, prof frm cptl inv in uncorp bsn

DP: Household level variables so should  be split equally among all adults. 
Could be attributed to individuals by splitting it among all eligible children 
in relation to child income.  (in EUROMOD these types of incomes are split 
between the oldest couple in the household). 
*/


/************************************ CPI *************************************/
/*
Harmonised index of consumer prices (HICP), annual average index, base 2015=100.
Values defined as $cpi_YYYY globals in 00_master_conditions_${country}.do —
update them there when changing country or extending the time series.
Source and metadata: see master_conditions comment above the cpi_* globals.
*/
gen CPI = .
forvalues yr = $first_data_year/$last_data_year {
	replace CPI = ${cpi_`yr'} if stm == `yr'
}
lab var CPI "HICP, all items, base 2015"


/****************************** REAL HOURLY WAGES *****************************/
/*
There are data issues here: 
	- Data is collected at the annual level 
	- The annual information corresponds to the previous calender year 
	- Income from self-employment can be negative 
	
Decided on the following: 

wage_hr 	= Annual employemnt income / Annual # hours worked 
			= Annual employemnt income / (# months worked * # hours worked ...
											a week * weeks_per_month)										
	
Data year:	T-1		T 		T+1
Hrs:		T-1		T		T+1
Income:		T-2		T-1		T
# month: 	T-2		T-1		T

# Months worked last year can be constructed using the PL211* variables 

PL211A - Main activity January

1	Employee working full-time	
2	Employee working part-time	
3	Self-employed working full-time (including family worker)	
4	Self-employed working part-time (including family worker)	
5	Unemployed	
6	Student, pupil	
7	Retired	
8	Unable to work due to long-standing health problems	
10	Fulfilling domestic tasks	
11	Other

=> Create a measure of hourly wages for year T using hour info from yr T 
and wage info and number of months worked info from T+1
*/

xtset idperson swv
sort idperson swv 

* Create monthly income for T-1 
* Annual gross real labour income in T-1
egen yplgrs_annual = rowtotal(py010g py050g)
	// missing = 0 

* Impose non-negativity 
gen flag_neg_labour_annual = (yplgrs_annual < 0)
lab var flag_neg_labour_annual "FLAG: negative labour income reported"

replace yplgrs_annual = 0 if yplgrs_annual < 0

* Turn into real gross annual labour income using lagged CPI to account for timing
// FI adaptation (2026-07-01, tiinasav): parameterized via $first_data_year/$last_data_year.
// CPI values read from $cpi_YYYY globals defined in 00A_master_conditions_FI.do.
local _yr2_from = $first_data_year - 2000 + 1   // 6  (2006 = first year needing lagged CPI)
local _yr2_to   = $last_data_year  - 2000        // 24 (matches last survey year in panel)
forvalues i = `_yr2_from'/`_yr2_to' {

	local j    = `i' - 1
	local yr_j = 2000 + `j'

	replace yplgrs_annual = yplgrs_annual/(${cpi_`yr_j'}/100) if swv == 2000 + `i'

}

gen flag_missing_lbr_income = (py010g == . & py050g == .)
lab var flag_missing_lbr_income ///
	"FLAG: missing info for both labour income variables"

* Save yearly × les_c4 breakdown of non-employed with positive labour income
// FI adaptation (2026-07-06, tiinasav): PL data has an assert that non-employed
// (les_c4 != 1) must have zero labour income. FI violates this because EU-SILC
// income reference year (t-1) can overlap a status change. Diagnose here using
// yplgrs_annual (py010g + py050g, real terms) before any zeroing, so panel_summary
// Section 5 shows the raw extent of the mismatch.
count if yplgrs_annual > 0 & yplgrs_annual != . & les_c4 != 1 & les_c4 > 0
tab les_c4 if yplgrs_annual > 0 & yplgrs_annual != . & les_c4 != 1 & les_c4 > 0
tab swv    if yplgrs_annual > 0 & yplgrs_annual != . & les_c4 != 1 & les_c4 > 0
preserve
    // FI adaptation (2026-07-10, tiinasav): kept Employed (les_c4==1) in this
    // save too (was previously "keep if les_c4 != 1 & les_c4 > 0") so
    // panel_summary Table 8 can show an Employed column for comparison -
    // n_nonemp is a misnomer once Employed is included, but kept as-is to
    // avoid touching the reshape/foreach code in panel_summary_FI.do
    // that reads it by that name.
    keep if les_c4 > 0
    gen byte has_wage = (yplgrs_annual > 0 & yplgrs_annual != .)
    collapse (sum) n_has_wage = has_wage (count) n_nonemp = has_wage, by(swv les_c4)
    capture quietly save "${dir_data}/diag_nonemplwage_by_year.dta", replace
    if _rc != 0 {
    	shell rm "${dir_data}/diag_nonemplwage_by_year.dta"
    	quietly save "${dir_data}/diag_nonemplwage_by_year.dta", replace
    }
restore

* Months worked in year T-1
// do not account for ft or pt here
// wrk_X is 1 if the person was employed that month, 0 if not, missing (.) if
// that month's PL211X activity code itself is missing
foreach month in a b c d e f g h i j k l {

	gen wrk_`month' = (inrange(pl211`month',1,4))

	replace wrk_`month' = . if pl211`month' == .

}

egen months_wrk = rowtotal(wrk_a wrk_b wrk_c wrk_d wrk_e wrk_f wrk_g wrk_h ///
	wrk_i wrk_j wrk_k wrk_l) // treats missing as 0
	
egen months_wrk_missing = rowmiss(wrk_a wrk_b wrk_c wrk_d wrk_e wrk_f wrk_g ///
	wrk_h wrk_i wrk_j wrk_k wrk_l)	
	
// FI adaptation (2026-07-10, tiinasav): the specific figures in the
// comments below (6,440; 11.44; 12; 89,855) are inherited verbatim from
// 02_create_variables_PL.do - identical numbers, never re-run on FI data
// (confirmed via diff against the PL file - byte-for-byte identical text).
// The user's own empirical check (R, rowSums of missing PL211A-L by year
// and PL03x, on the raw P-files) confirms the "missing all or missing
// none" pattern DOES hold through roughly 2020 (interview-collected
// PL211A-L/PL030-031 era), but changes sharply from 2021 onward: 2021 is a
// roughly 50/50 transition year (about half of observations fully
// present, half fully missing), and from 2022 missingness drops to
// essentially ZERO - everyone has complete monthly data. This lines up
// with Statistics Finland's 2021 shift from interview-collected to
// income-register-based monthly activity data (see the CLAUDE-session
// research in CHANGES_TO_CODE.md's 2026-07-10 entries; likely source:
// Tilastokeskus's "Väestön pääasiallinen toiminta kuukausittain"
// experimental statistic, produced since 2021 from income register
// benefit data - not confirmed as literally the same source, but timing
// and content strongly match). Practical implication: the "missing some ->
// assume not working" / "missing all -> assume mode months" imputation a
// few lines down is doing real work pre-2021, but is largely a no-op for
// 2022+ rows, since there is essentially nothing left to impute once the
// register era begins.
tab months_wrk_missing
	//almost all observations that report monthly info, have info for the whole
	// yr - missing all or missing none


tab months_wrk if months_wrk_missing == 0 & yplgrs_annual != 0
/*
 6,440 say they worked no months last year and yet have labour income
 mainly self-employed income so distribute across the year
*/

sum months_wrk if months_wrk_missing == 0 & les_c3 == 1, de
tab months_wrk if les_c3 == 1, sort
// mean 11.44 months worked on average across workers
// mode 12 months among the working

count if yplgrs_annual > 0 & months_wrk_missing != 0 // 89,855
/*
 => many missing values regarding months worked last year (pre-2021; see
    FI adaptation note above - this is largely resolved from 2022 onward)
 => if missing some monthly working information assume not working in the
	missing months
 =>  if missing all monthly information assume working the mode number of months
*/

* Monthly gross real labour income T-1	
gen yplgrs_mnth = yplgrs_annual / months_wrk if months_wrk_missing == 0 

* Missing values 
/*
If missing some months assume not working those months
*/
replace yplgrs_mnth = yplgrs_annual / months_wrk if ///
	inrange(months_wrk_missing,1,11)

/*
If missing all monthly information assume the mode number of work months 
*/
tab months_wrk if months_wrk_missing == 0 & les_c3 == 1
replace yplgrs_mnth = yplgrs_annual / 12 if months_wrk_missing == 12 

/*
If have annual income and report working zero months assume the mode number of 
work months. Note this income is mainly from self-employed income 
*/
replace yplgrs_mnth = yplgrs_annual / 12 if months_wrk == 0 

* Check 
sum yplgrs_mnth 

sort idperson swv 

* Hourly wage 
replace lhw = . if lhw == -9 

gen obs_earnings_hourly = .

// FI adaptation (2026-12-04, tiinasav): 4.33 -> 00A's weeks_per_month
// (365.25 / (7 * 12), Java's WEEKS_PER_MONTH), here and in the two other
// hours-to-month conversions below (last year's earnings, yplgrs).
replace obs_earnings_hourly = f.yplgrs_mnth/(lhw*${weeks_per_month}) if les_c4 == 1

lab var obs_earnings_hourly ///
	"Observed hourly real wages, emp and self-emp, adjusted for timing"

* Impose consistency  
replace obs_earnings_hourly = 0 if les_c3 == 2 | les_c3 == 3 

// at this point les_c3 == -9 and lhw == . align 

count if obs_earnings_hourly == .		// 98,922
count if obs_earnings_hourly == . & idperson != idperson[_n+1] 	// 97,181
count if obs_earnings_hourly == . & idperson == idperson[_n+1] & ///
	les_c3 == -9  // 408
count if obs_earnings_hourly == . & idperson == idperson[_n+1] & ///
	les_c3 == 1 & swv != swv[_n+1] - 1 		//1,333
// accounted for all cases 	
	
count if obs_earnings_hourly == 0 & les_c3 == 1 	// 19,434
count if obs_earnings_hourly == 0 & les_c3 == 1 & idperson == idperson[_n+1]
	// 19,434
count if obs_earnings_hourly == 0 & les_c3 == 1 & yplgrs_annual[_n+1] == 0 & ///
	flag_missing_lbr_income[_n+1] == 1 & idperson == idperson[_n+1] // 4,635
count if obs_earnings_hourly == 0 & les_c3 == 1 & yplgrs_annual[_n+1] == 0 & ///
	flag_missing_lbr_income[_n+1] == 0 & idperson == idperson[_n+1]	// 14,799
// accounted for all cases 	
	
/*
Missing wage observations:
1- almost all due to being the last observation in individual's panel 
2- missing activity information 
3- missing adjacent observation 

Zero wage observations
4- next year is missing labour income information 
5- next year reports zero labour income 

How to address each case:
- uprate previously reported wages 
- use last years earnings and this years hours
- use next years wages 

- use hot deck imputation

https://bdl.stat.gov.pl/bdl/dane/podgrup/tablica

*/ 
// FI adaptation (2026-07-02, tiinasav): Finnish monthly wage income (ages 18-64, EUR/month)
// from $avg_wage_YYYY globals in 00A_master_conditions_FI.do (Tilastokeskus annual/12).
// Source: StatFin tjt/11py.px, palkkatulot keskiarvo. Covers first_data_year–last_data_year.
* Average gross wages
forvalues yr = $first_data_year/$last_data_year {
	local nn = `yr' - 2000
	gen avg_wage_`nn' = ${avg_wage_`yr'}
}

replace obs_earnings_hourly = . if obs_earnings_hourly == 0 & les_c3 == 1 

gen x = 1 if les_c3 == 1 & obs_earnings_hourly == . 

* Imputation
// FI adaptation (2026-07-02, tiinasav): upper bound changed to $last_data_year now that
// avg_wage globals cover the full panel through 2024.
local _yr2_from = $first_data_year - 2000 + 1   // 6
local _yr2_to   = $last_data_year  - 2000        // 24
// FI adaptation (2026-12-22, tiinasav): the growth factors are built first
// and the three rules run in separate loops, as SimPathsEU did in PL's
// script on 2026-11-27 (0a7013c). PL's original ran the rules in one loop
// and had three bugs, which FI's version shared:
//   - the next-year rule divided by the growth factor from year i-1 to i,
//     not by the step it reverses, from year i to i+1;
//   - the last- and next-year rules took the adjacent row without checking
//     that it is the adjacent year, so after a gap year a wage came from
//     two years away, uprated by one year's growth;
//   - the third rule used yplgrs_mnth != 0 and no hours or employment
//     check, so it would have taken negative earnings and people not in
//     work. In FI's data (and PL's) this changed no wage: negative
//     earnings are set to 0 above ("Impose non-negativity"), people not
//     in work have obs_earnings_hourly = 0, and rows with unknown
//     activity have no hours. The new conditions make this explicit.
// Rule 1 now runs forward through the years and rule 2 backward, so each
// fills a run of missing years from the nearest observed wage, and rule 3
// is used only where neither found one. See CHANGES_FI_EU.md, section 3.
forvalues i = `_yr2_from'/`_yr2_to' {

	local j = `i'-1

	gen nwage_growth_`j'`i' = avg_wage_`i'/avg_wage_`j'

	local yr_i = 2000 + `i'
	local yr_j = 2000 + `j'
	gen inflation_change_`j'`i' = ${cpi_`yr_i'} / ${cpi_`yr_j'}

	gen growth_factor_`j'`i' = nwage_growth_`j'`i'/inflation_change_`j'`i'

}

* Rule 1: use last year's wage
forvalues i = `_yr2_from'/`_yr2_to' {

	local j = `i'-1

	replace obs_earnings_hourly = ///
		obs_earnings_hourly[_n-1] * growth_factor_`j'`i' ///
		if idperson == idperson[_n-1] & les_c3 == 1 & les_c3[_n-1] == 1 & ///
		swv == 2000 + `i' & swv == swv[_n-1] + 1 & obs_earnings_hourly == .

}

* Rule 2: use next year's wage, from the last year back
forvalues i = `_yr2_to'(-1)`_yr2_from' {

	local j = `i'-1

	replace obs_earnings_hourly = ///
		obs_earnings_hourly[_n+1] / growth_factor_`j'`i' ///
		if idperson == idperson[_n+1] & les_c3 == 1 & les_c3[_n+1] == 1 & ///
		swv == 2000 + `j' & swv[_n+1] == swv + 1 & obs_earnings_hourly == .

}

* Rule 3: use last year's earnings and this year's hours
// FI adaptation (2026-12-04, tiinasav): 4.33 -> weeks_per_month (00A)
forvalues i = `_yr2_from'/`_yr2_to' {

	local j = `i'-1

	replace obs_earnings_hourly = ///
		(yplgrs_mnth/(lhw*${weeks_per_month})) * growth_factor_`j'`i' if ///
		obs_earnings_hourly == . & swv == 2000 + `i' & les_c3 == 1 & ///
		yplgrs_mnth > 0 & !missing(yplgrs_mnth) & lhw > 0 & !missing(lhw)

}

gen flag_wage_imp_panel = (x == 1 & obs_earnings_hourly != . )

label var flag_wage_imp_panel ///
	"FLAG: wage imputed using surrounding panel information and uprating"
	
count if obs_earnings_hourly == .		// 25,041
count if obs_earnings_hourly == . & idperson != idperson[_n+1] 	// 14,613
count if obs_earnings_hourly == . & idperson == idperson[_n+1] & ///
	les_c3 == -9  // 408
count if obs_earnings_hourly == . & idperson == idperson[_n+1] & ///
	les_c3 == 1 & swv != swv[_n+1] - 1 		// 89
	
count if obs_earnings_hourly == . & les_c3 == 1 & yplgrs_annual[_n+1] == 0 & ///
	flag_missing_lbr_income[_n+1] == 1 & idperson == idperson[_n+1] // 605
count if obs_earnings_hourly == . & les_c3 == 1 & yplgrs_annual[_n+1] == 0 & ///
	flag_missing_lbr_income[_n+1] == 0 & idperson == idperson[_n+1]	// 9,363
	
count if obs_earnings_hourl == 0 & les_c3 == 1		// 0 
	
* Use hot deck imputation for the remaining missing observations among the 
* working

gen flag_wage_hotdeck = (les_c3 == 1 & missing(obs_earnings_hourly))

lab var flag_wage_hotdeck "FLAG: wage imputed using hotdeck imputation"

* Strata
cap drop ageband 
// FI adaptation (2026-12-22, tiinasav): PL's original moved only the band
// 70 into the band 60, so the employed aged 80 or more (dag runs to 100
// here) formed small strata of their own, where a stratum without a donor
// left the wage missing, and an unknown age (-9) formed a band -10. Now
// every age from 60 up is in one band and an unknown age gets none, as
// SimPathsEU did in PL's script on 2026-11-27 (0a7013c). See
// CHANGES_FI_EU.md, section 3.
gen ageband = floor(dag/10)*10 if !missing(dag) & dag >= 0
replace ageband = 60 if ageband >= 60 & !missing(ageband)
	// group 70+ year olds with 60+ to ensure matches

cap drop stratum 
egen stratum = group(ageband drgn1 dgn swv), label(strutum, replace)  

* Define donor pool
preserve

keep if les_c3 == 1 & obs_earnings_hourly != . 
keep obs_earnings_hourly stratum idperson swv 
bys stratum (idperson swv): gen draw = _n
bys stratum (idperson swv): gen n_donors  = _N
rename obs_earnings_hourly donor_wages
drop idperson swv
capture quietly save "$dir_data/temp_wages_donors", replace
if _rc != 0 {
	shell rm "${dir_data}/temp_wages_donors.dta"   // FI adaptation (2026-07-01, tiinasav): delete before save because FUSE marks file read-only after merge using
	quietly save "$dir_data/temp_wages_donors", replace
}

keep stratum n_donors
bys stratum: keep if _n == 1
capture quietly save "$dir_data/temp_donorsN", replace
if _rc != 0 {
	shell rm "${dir_data}/temp_donorsN.dta"   // FI adaptation (2026-07-01, tiinasav): delete before save because FUSE marks file read-only after merge using
	quietly save "$dir_data/temp_donorsN", replace
}

restore

* Attached number of donors in each stratum
merge m:1 stratum using "$dir_data/temp_donorsN", nogen

* Assign random donor 
gen draw = . 

sort stratum idperson swv

by stratum (idperson swv): replace draw = ceil(runiform()*n_donors[1]) if ///
	flag_wage_hotdeck == 1 & n_donors > 0 

* Attach donor	
merge m:1 stratum draw using "$dir_data/temp_wages_donors", ///
	keepusing(donor_wages draw) 

drop if _m == 2 
drop _m
	
replace obs_earnings_hourly = donor_wage if flag_wage_hotdeck == 1 

drop donor_wage ageband stratum dra n_donor

count if obs_earnings_hourly == . & les_c3 == 1

* FI adaptation (2026-07-27, tiinasav): resolution breakdown + distribution
* for Table 20 (panel_summary HTML) - how much of obs_earnings_hourly
* (real hourly wage, employed persons) comes from each source: directly
* observed/computed from reported income and hours, resolved via
* panel-based uprating (flag_wage_imp_panel - adjacent wave's wage grown
* forward/back by the average-wage/CPI growth factor), or resolved via
* hot-deck imputation (flag_wage_hotdeck - a random donor's wage within the
* same age-band/region/sex/year stratum) - the two flags are mutually
* exclusive by construction (hot-deck only fires where panel-uprating left
* a gap).
preserve
	keep if les_c3 == 1
	gen byte wage_stage = 1
	replace wage_stage = 2 if flag_wage_imp_panel == 1
	replace wage_stage = 3 if flag_wage_hotdeck == 1

	collapse (count) n = obs_earnings_hourly (mean) mean_wage = obs_earnings_hourly ///
		(sd) sd_wage = obs_earnings_hourly, by(wage_stage swv)
	capture quietly save "${dir_data}/diag_wage_resolution_by_year.dta", replace
	if _rc != 0 {
		shell rm "${dir_data}/diag_wage_resolution_by_year.dta"
		quietly save "${dir_data}/diag_wage_resolution_by_year.dta", replace
	}
restore

* Lagged wage
xtset idperson swv 

gen l1_obs_earnings_hourly = .

replace l1_obs_earnings_hourly = l.obs_earnings_hourly 
lab var l1_obs_earnings_hourly ///
	"Observed hourly real wages, emp and self-emp, t-1, adjusted for timing"

// FI adaptation (2026-11-11, tiinasav): no PL counterpart (user decision
// 2026-11-11, labour supply variant V1b). The previous wave's employee cash
// income per month worked, in nominal euros: the wage basis of the
// earnings-related unemployment allowance at 0 hypothetical hours
// (labour_supply fi_ls_unemp_alt.ado, 00A's ls_ub_lag_wage), i.e. the wage
// before the income year. Wave swv's py010g is the income of calendar year
// swv - 1, so at swv 2022 (EUROMOD FI_2022, incomes 2021) the lag is the
// income of 2020. Employee income only (py010g, not py050g): the allowance
// is based on wages. Nominal, unlike the CPI-deflated yplgrs_annual above:
// EUROMOD reads the wage basis in euros of that year. Months worked as for
// yplgrs_mnth above: months_wrk if above 0, else 12.
gen double ypl_ub_mnth = max(py010g, 0) / cond(months_wrk > 0, months_wrk, 12) if !missing(py010g)
gen double l1_ypl_ub_mnth = l.ypl_ub_mnth
lab var l1_ypl_ub_mnth ///
	"Employee cash income per month worked, nominal EUR, previous wave's income year"
drop ypl_ub_mnth

// FI adaptation (2026-11-25, tiinasav): no PL counterpart (user decision
// 2026-11-25 for the 08 wage equations, after the test
// regression_estimates/FI/diag_08_ot_test_FI.do on branch
// feature/ls-unemp-benefits, CHANGES_TO_CODE.md entries 817-823 there).
// Two flags of the wage observation obs_earnings_hourly, whose earnings
// are the next wave's income (f.yplgrs_mnth above):
// obs_pt_incyr: part-time in the income year of the wage - in the next
//   wave's PL211A-L more months as a part-time employee or self-employed
//   (codes 2 and 4) than full-time (codes 1 and 3); missing without such
//   months (PL211 not asked, or no next wave). 08 estimates its part-time
//   term with it: the interview hours (lhw) often belong to another spell
//   than the income year's earnings (in the test, 59 % of the interview's
//   part-timers with PL211 months were mostly full-time in the income year).
// obs_selfemp: the wage observation is a self-employed person's -
//   self-employed or family worker in the main job at the interview (PL040
//   / PL040A codes 1, 2, 4), or in the income year (the next wave's income
//   and PL211; the own wave's where there is no next wave) self-employment
//   income above the employee income (PY050G > PY010G, or a loss with no
//   employee income) or more months as self-employed (PL211 codes 3-4) than
//   as an employee (codes 1-2). 08 takes its lower trim limit from the
//   employees' wages.
gen byte fi_m_ft = 0
gen byte fi_m_pt = 0
gen byte fi_m_se = 0
gen byte fi_m_em = 0
foreach m in a b c d e f g h i j k l {
	capture confirm variable pl211`m'
	if _rc == 0 {
		replace fi_m_ft = fi_m_ft + inlist(pl211`m', 1, 3)
		replace fi_m_pt = fi_m_pt + inlist(pl211`m', 2, 4)
		replace fi_m_se = fi_m_se + inlist(pl211`m', 3, 4)
		replace fi_m_em = fi_m_em + inlist(pl211`m', 1, 2)
	}
}
gen byte fi_pt_inc = (fi_m_pt > fi_m_ft) if fi_m_ft + fi_m_pt > 0
gen byte fi_se_now = 0
foreach v in pl040 pl040a {
	capture confirm variable `v'
	if _rc == 0 replace fi_se_now = 1 if inlist(`v', 1, 2, 4)
}
gen double fi_y050 = cond(missing(py050g), 0, py050g)
gen double fi_y010 = cond(missing(py010g), 0, py010g)
gen byte fi_se_inc = (fi_y050 > 0 & fi_y050 > max(fi_y010, 0)) | (fi_y050 < 0 & fi_y010 <= 0) | (fi_m_se > fi_m_em)
xtset idperson swv
gen byte obs_pt_incyr = f.fi_pt_inc
lab var obs_pt_incyr ///
	"Part-time in the income year of obs_earnings_hourly (next wave's PL211 months)"
gen byte obs_selfemp = (fi_se_now == 1 | f.fi_se_inc == 1)
replace obs_selfemp = 1 if missing(f.fi_se_inc) & fi_se_inc == 1
lab var obs_selfemp ///
	"Wage observation of a self-employed (PL040 at interview, or income year's income or PL211)"
tab obs_pt_incyr if !missing(obs_earnings_hourly), missing
tab obs_selfemp if !missing(obs_earnings_hourly), missing
drop fi_m_ft fi_m_pt fi_m_se fi_m_em fi_pt_inc fi_se_now fi_y050 fi_y010 fi_se_inc
	
sum obs_earnings_hourly if les_c3 == 1
sum obs_earnings_hourly if les_c3 == 2
sum obs_earnings_hourly if les_c3 == 3
sum obs_earnings_hourly if les_c3 == -9

drop yplgrs_annual yplgrs_mnth


/************** GROSS REAL MONTHLY PERSONAL EMPLOYMENT INCOME *****************/
/*
Use wage and hours worked info instead of reported amounts in py010g py050g
Use real wages therefore already in real terms. 
*/
/*
egen yplgrs = rowtotal(py010g py050g)
replace yplgrs =  yplgrs / 12

fre yplgrs if yplgrs < 0 // 0 obs

* Impose non-negativity
replace yplgrs = 0 if yplgrs < 0 

*/

// FI adaptation (2026-12-04, tiinasav): 4.33 -> weeks_per_month (00A)
gen yplgrs = obs_earnings_hourly * lhw * ${weeks_per_month}
assert yplgrs >= 0   

count if yplgrs == . 	// 8,461

* Checks
// FI adaptation (2026-07-01, tiinasav): FI has obs where les_c4 != 1 but
// obs_earnings_hourly > 0. Likely because EU-SILC income reference year (t-1)
// can partially overlap with a different current-year activity status. Diagnose
// then enforce zero for model consistency (non-employed must have zero labour income).
count if obs_earnings_hourly > 0 & obs_earnings_hourly != . & les_c4 != 1 & les_c4 > 0
tab les_c4 if obs_earnings_hourly > 0 & obs_earnings_hourly != . & les_c4 != 1 & les_c4 > 0
tab swv if obs_earnings_hourly > 0 & obs_earnings_hourly != . & les_c4 != 1 & les_c4 > 0

// FI adaptation (2026-07-01, tiinasav): diagnostic has moved to after yplgrs_annual
// construction (see below, ~line 3262) to capture the raw EU-SILC t-1 income issue

replace obs_earnings_hourly = 0 if les_c4 != 1 & les_c4 > 0 & ///
    obs_earnings_hourly > 0 & obs_earnings_hourly != .
replace yplgrs = 0 if les_c4 != 1 & les_c4 > 0 & yplgrs > 0
assert yplgrs == 0 if les_c4 != 1 & les_c4 > 0
assert obs_earnings_hourly == 0 if les_c4 != 1 & les_c4 > 0

sum obs_earnings_hourly if les_c3 == 2
count if obs_earnings_hourly == . & les_c3 == 2
count if lhw == . & les_c3 == 2

sum obs_earnings_hourly if les_c3 == 3
count if obs_earnings_hourly == . & les_c3 == 3
count if lhw == . & les_c3 == 3
// all missing for those who are working 

count if obs_earnings_hourly == . & les_c3 < 0 
count if lhw == . & les_c3 < 0 
// if missing some, missing all relevant info 


/**************** GROSS NOMINAL MONTHLY PERSONAL CAPITAL INCOME ***************/
/* 
UK version:  
gen ypncp = ///
	asinh((fimninvnet_dv+fimnmisc_dv+fimnprben_dv)*gross_net_ratio*(1/CPI)) 
	
1 - fimninvnet_dv: 	Investment income

2 -  fimnmisc_dv: 	Net miscellaneous income. Educational grant 
					(not student loan or tuition fee loan), payments from a 
					family member not living here, or any other regular payment 
					(not asked in Wave 1).
					
3 -  fimnprben_dv: 	Net private benefit income. Trade union/friendly society 
					payment, maintenance or alimony, or sickness and accident
					insurance.  

EU SILC version see above. 		
NOTE: The raw variables have no missing or negative values. 			

*/

* Household level variables are assigned to all adult hh members 
* ==> split them equally among all adults in hh
gen adult = (dag >= $age_adult) //18 yo and over 
bysort stm idhh : egen n_adults = total(adult) 

lab var n_adults "Number of adults in hh" 

gen child = (dag < $age_adult) //below 18 yo 
bysort stm idhh : egen n_child = total(child) 

lab var n_child "Number of children in hh" 

* NOTE: No negative values or missing values 
foreach var in hy080g hy110g hy040g hy090g {
	
	gen `var'_pc = `var'/n_adults
	replace `var'_pc = 0 if child == 1
	
} 

egen ypncp_temp = rowtotal(hy080g_pc hy110g_pc hy040g_pc hy090g_pc)
gen ypncp = ypncp_temp / 12

* Check for missing values == if missing on all the components 
count if hy080g == . & hy110g == . &  hy040g == . &  hy090g == . // 0 obs 
count if hy080g == . | hy110g == . |  hy040g == . |  hy090g == . 

	
/*********** GROSS NONMINAL MONTHLY PERSONAL PRIVATE PENSION INCOME ***********/
/*
UK version: 
fimnpen_dv:	 Monthly amount of net pension income	

EU SILC version 
py080g: 	Pension from individual private plans (gross) 

NOTE: The raw variable has many missing (.) values. 
*/

gen ypnoab = py080g / 12

* Code missing as zero 
recode ypnoab (. = 0) 

sum ypnoab
sum ypnoab if year == 2013
sum ypnoab if year == 2016
sum ypnoab if year == 2019
sum ypnoab if year == 2023

count if py080g == . & dag >= 16 


/*********** GROSS NOMINAL MONTHLY PERSONAL NON-BENEFIT INCOME ****************/
/*
Note: This is supposed to mirror UKMOD market income 

	=  employment income +  private pensions income +  capital income 
	
Use components instead of raw vars so that changes feed through 
*/
/*
egen ypnb_temp = rowtotal(py010g py050g py080g hy080g_pc hy110g_pc ///
	hy040g_pc hy090g_pc)
gen ypnb = ypnb_temp / 12

fre ypnb if ypnb < 0 
/* obs with negative income (due to negative self-employment income) but many of 
these are close to zero ==> recode them to zero */

* Impose non-negativity 
replace ypnb = 0 if  ypnb < 0 

sum ypnb 
assert ypnb >= 0 
*/

* Adjust gross eomployment income (yplgrs) so in nominal terms 
gen temp_yplgrs = yplgrs * (CPI/100)

egen ypnb = rowtotal(temp_yplgrs ypncp ypnoab)

sum ypnb if year == 2013
sum ypnb if year == 2016
sum ypnb if year == 2019
sum ypnb if year == 2023

* Check for missing values == if missing on all the components 
count if  py080g >= . & hy080g >= . & ///
	hy110g >= . & hy040g >= . & hy090g >= . 
	
count if (py080g >= . | hy080g >= . | ///
	hy110g >= . | hy040g >= . | hy090g >= .) & dag >= 16 
	
count if dag >= 16 
//=> 20% of adult observations have some missing income information 


/****** GROSS NOMINAL MONTHLY PERSONAL NON-EMPLOYMENT NON-BENEFIT INCOME ******/
/*
 = capital income + private pension income 
 
UK version:  egen yptc = rowtotal(fimnpen_dv fimnmisc_dv inc_stp inc_tu inc_ma)

EU SILC use the same variables as indicated above.  
*/

egen yptc = rowtotal(ypncp ypnoab)


/************* SPOUSE GROSS PERSONAL MONTHLY NON-BENEFIT INCOME ***************/
preserve
keep swv idperson idhh ypnb
rename ypnb ypnbsp
rename idperson idpartner
capture quietly save "$dir_data/temp_ypnb", replace
if _rc != 0 {
	shell rm "${dir_data}/temp_ypnb.dta"   // FI adaptation (2026-07-01, tiinasav): delete before save because FUSE marks file read-only after merge using
	quietly save "$dir_data/temp_ypnb", replace
}
restore

merge m:1 swv idpartner idhh using "$dir_data/temp_ypnb"
keep if _merge == 1 | _merge == 3
drop _merge


/************* EQUIV HH/BEN UNIT GROSS MONTHLY NON-BENEFIT INCOME *************/
/* 
Couples = sum of partners incomes. Singles = own income 
*/ 
sum ypnb ypnbsp

egen yhhnb = rowtotal(ypnb ypnbsp) if dhhtp_c4 == 1 | dhhtp_c4 == 2 

replace yhhnb = ypnb if dhhtp_c4 == 3 | dhhtp_c4 == 4 

* Equivalise 
replace yhhnb = (yhhnb/moecd_eq)

sum yhhnb
sum yhhnb if year == 2013
sum yhhnb if year == 2016
sum yhhnb if year == 2019
sum yhhnb if year == 2023


/****************** NOMINAL MONTHLY PERSONAL DISPOSABLE INCOME *****************/

* Create hh value of company car variable 
replace py021g = 0 if py021g == . 
bysort stm idhh : egen hh_comp_car = total(py021g) 

* Hh disp net company car 
gen ydisp_hh = hy020 - hh_comp_car

* Split hh level vars into individual amounts 
gen ydisp = ydisp_hh/n_adults
replace ydisp = 0 if child == 1

* Create monthly amount 
replace ydisp = ydisp / 12


/************************ REAL MONTHLY GROSS INCOMES **************************/
* Adjust for inflation:
* NOTE: yplgrs already in real terms as derived from real wages 
replace ypnb = ypnb/(CPI/100)
replace yptc = yptc/(CPI/100)
replace ypnbsp = ypnbsp/(CPI/100)
replace ypncp  = ypncp/(CPI/100)
replace ypnoab = ypnoab/(CPI/100)
replace yhhnb = yhhnb/(CPI/100)
replace ydisp = ydisp/(CPI/100)

lab var ypnb "Gross real monthly personal non-benefit income" 
lab var yptc "Gross real monthly personal non-employment, non-benefit income"
lab var yplgrs "Gross real monthly personal employment income"	
lab var ypnbsp "Spouse's gross real monthly personal non-benefit income"
lab var ypncp "Gross real monthly personal capital income"
lab var ypnoab "Gross real monthly personal private pension income"
lab var yhhnb "Equivalized gross real monthly non-benefit hh income"
lab var ydisp "Disposable real monthly personal income"

* FI adaptation (2026-07-27, tiinasav): distribution/missingness overview
* for Table 22 (panel_summary HTML; stale "Table 21" reference here fixed
* 2026-08-24 - the report's own tables were renumbered at some point after
* this comment was written, without updating it) - these income aggregates feed the
* EUROMOD donor-matching tax/benefit imputation directly but had no
* diagnostic anywhere in the report. Mean/median/SD/N by year for the key
* income levels, in real terms, before the asinh transforms below.
* FI adaptation (2026-08-24, tiinasav): at the user's request, after
* "Miksi keskimääräinen tulo on näin matala?" surfaced that a raw
* full-sample MEAN - dragged down by the many zero/near-zero incomes of
* children, students and retirees included in this same collapse - is easy
* to misread as a typical wage. Added (a) median alongside mean for every
* income variable, a more robust summary of the same visibly-skewed
* distribution, and (b) a second, working-age-only version of every
* statistic (age_seek_employment to age_force_retire - the SAME
* working-age bound 00A_master_conditions_FI.do already uses for the
* wage/labour-supply if-conditions, not a new definition), suffixed _wa,
* so the two populations can be compared side by side instead of only
* inferred from the N obs column. Two separate collapse passes (full
* sample, then the working-age subset) rather than one - collapse applies
* to whatever sample is currently in memory, so a second population needs
* its own preserve/restore + collapse + merge, not an extra "if" on the
* same call.
preserve
	gen byte one = 1
	collapse (mean) mean_yplgrs=yplgrs mean_ypncp=ypncp mean_ypnoab=ypnoab ///
		mean_ypnb=ypnb mean_ydisp=ydisp mean_yhhnb=yhhnb ///
		(median) med_yplgrs=yplgrs med_ypncp=ypncp med_ypnoab=ypnoab ///
		med_ypnb=ypnb med_ydisp=ydisp med_yhhnb=yhhnb ///
		(sd) sd_yplgrs=yplgrs sd_ypncp=ypncp sd_ypnoab=ypnoab ///
		sd_ypnb=ypnb sd_ydisp=ydisp sd_yhhnb=yhhnb ///
		(count) n_yplgrs=yplgrs n_ypncp=ypncp n_ypnoab=ypnoab ///
		n_ypnb=ypnb n_ydisp=ydisp n_yhhnb=yhhnb ///
		(sum) n_obs=one, by(swv)
	tempfile diag_income_full
	save `diag_income_full'
restore

preserve
	keep if dag >= ${age_seek_employment} & dag <= ${age_force_retire}
	gen byte one = 1
	collapse (mean) mean_yplgrs_wa=yplgrs mean_ypncp_wa=ypncp mean_ypnoab_wa=ypnoab ///
		mean_ypnb_wa=ypnb mean_ydisp_wa=ydisp mean_yhhnb_wa=yhhnb ///
		(median) med_yplgrs_wa=yplgrs med_ypncp_wa=ypncp med_ypnoab_wa=ypnoab ///
		med_ypnb_wa=ypnb med_ydisp_wa=ydisp med_yhhnb_wa=yhhnb ///
		(sd) sd_yplgrs_wa=yplgrs sd_ypncp_wa=ypncp sd_ypnoab_wa=ypnoab ///
		sd_ypnb_wa=ypnb sd_ydisp_wa=ydisp sd_yhhnb_wa=yhhnb ///
		(count) n_yplgrs_wa=yplgrs n_ypncp_wa=ypncp n_ypnoab_wa=ypnoab ///
		n_ypnb_wa=ypnb n_ydisp_wa=ydisp n_yhhnb_wa=yhhnb ///
		(sum) n_obs_wa=one, by(swv)
	tempfile diag_income_wa
	save `diag_income_wa'
restore

preserve
	* FI adaptation (2026-08-24, tiinasav): plain merge, no assert(match) -
	* a survey year with zero working-age observations (not expected in
	* practice, but not impossible either) would simply be absent from
	* `diag_income_wa', which must not crash this save; its _wa columns are
	* left as sample-missing for that year instead, rendered as "—" by
	* Table 22 the same way an ordinary n==0 already is.
	use `diag_income_full', clear
	merge 1:1 swv using `diag_income_wa', nogenerate
	capture quietly save "${dir_data}/diag_income_by_year.dta", replace
	if _rc != 0 {
		shell rm "${dir_data}/diag_income_by_year.dta"
		quietly save "${dir_data}/diag_income_by_year.dta", replace
	}
restore

gen ypnoab_lvl = ypnoab


/*********** INVERSE HYPERBOLIC SINE REAL MONTHLY GROSS INCOMES ***************/
/* 
This (monotonic) transformation is useful for data that exhibit highly skewed 
distributions, as it can help stabilize variance and normalise the 
distribution.
*/
gen ypnbihs_dv = asinh(ypnb)
gen yptciihs_dv = asinh(yptc)
gen yplgrs_dv = asinh(yplgrs)
gen ypnbihs_dv_sp = asinh(ypnbsp)
replace ypncp = asinh(ypncp)
replace ypnoab = asinh(ypnoab)
gen yhhnb_asinh = asinh(yhhnb)

lab var ypnbihs_dv 	"Gross real monthly personal non-benefit income, asinh"
lab var yptciihs_dv ///
	"Gross real monthly personal non-employment, non-benefit income, asinh"
lab var yplgrs_dv 	"Gross real monthly personal employment income, asinh"	
lab var ypnbihs_dv_sp ///
	"Spouse's gross real monthly personal non-benefit income, asinh"
lab var ypncp "Gross real monthly personal capital income, asinh"
lab var ypnoab "Gross real monthly personal private pension income, asinh"
lab var yhhnb_asinh "Gross real monthly household non-benefit income, asinh"
	
/*
sum ypnbihs_dv ypnbihs_dv_sp yptciihs_dv yplgrs_dv ypncp ypnoab
*/ 

/************************ LOG CAPTIAL INCOME **********************************/

gen ln_ypncp = ln(sinh(ypncp))
 
lab var ln_ypncp "Gross real monthly personal non-employment capital income, ln"
 

/***** GROSS REAL MONTHLY EQUIV HOUSEHOLD NON-BENEFIT INCOME QUINTILES ********/
sum yhhnb_asinh

/*
cap drop ydses*
forvalues stm=2005/2020 {
	xtile ydses_c5_`stm' = yhhnb_asinh if depChild != 1 & stm==`stm', nq(5)
	bys idhh: egen ydses_c5_tmp_`stm' = max(ydses_c5_`stm') if stm==`stm'
	replace ydses_c5_`stm' = ydses_c5_tmp_`stm' if missing(ydses_c5_`stm')
	drop ydses_c5_tmp_`stm'
} 

egen ydses_c5 = rowtotal(ydses_c5_2005 ydses_c5_2006 ydses_c5_2007 ///
	ydses_c5_2008 ydses_c5_2009 ydses_c5_2010 ydses_c5_2011 ydses_c5_2012 ///
	ydses_c5_2013 ydses_c5_2014 ydses_c5_2015 ydses_c5_2016 ydses_c5_2017 ///
	ydses_c5_2018 ydses_c5_2019 ydses_c5_2020)
recode ydses_c5 (0=-9) 
drop ydses_c5_2*
bys stm: fre ydses_c5
*/

/*
Problem: if many observations in yhhnb_asinh have exactly the same value, 
xtile would group them into a single quintile, causing one or more quintiles to 
have very few observations. 
This results in 2nd quintile being extremely small compared to the first 
quintile, which probably has many similar values 
Adding a very small random amount to yhhnb_asinh can help differentiate tied 
values enough to distribute them more evenly across quintiles without distorting 
the data meaningfully.
*/
sort idperson swv 

gen yhhnb_asinh_jittered = yhhnb_asinh + runiform() * 1e-5

cap drop ydses*
// FI adaptation (2026-07-01, tiinasav): parameterized via $first_data_year/$last_data_year.
forvalues stm = $first_data_year/$last_data_year {

	xtile ydses_c5_`stm' = yhhnb_asinh_jittered if depChild != 1 & ///
		stm == `stm', nq(5)

	bys idhh: egen ydses_c5_tmp_`stm' = max(ydses_c5_`stm') if stm == `stm'

	replace ydses_c5_`stm' = ydses_c5_tmp_`stm' if missing(ydses_c5_`stm')
	drop ydses_c5_tmp_`stm'

}

// Dynamic rowtotal: picks up all ydses_c5_YYYY created in the loop above.
ds ydses_c5_2*
local _ydses_vars `r(varlist)'
egen ydses_c5 = rowtotal(`_ydses_vars')
recode ydses_c5 (0 = -9)
drop ydses_c5_2*
// FI adaptation (2026-07-20, tiinasav): replaced "bys stm: fre ydses_c5" with
// tab ...,col - one compact table (quintile x year) instead of a repeated
// frequency block per year
tab ydses_c5 stm, col

lab var ydses_c5 "Gross real monthly household non-benefit income quintiles"


/***** COUPLE DIFFERENCE IN GROSS REAL MONTHLY PERSONAL NON-BENEFIT INCOME ****/
gen ynbcpdf_dv = ypnbihs_dv - ypnbihs_dv_sp
recode ynbcpdf_dv (. = -999) if idpartner < 0
recode ynbcpdf_dv (. = -999) 
sum ynbcpdf_dv 

lab var ynbcpdf_dv 	///
"Difference between own and spouse's gross personal non-benefit income, asinh"


/****************************** GROSS NET RATIO  ******************************/
/* 
There are no net incomes in EU-SILC, will be computed using EUROMOD anyway
*/  
gen gross_net_ratio = 1 


/***************************** HOME OWNERSHIP *********************************/
/* 
Dhh_owned is the definition used in the initial population and in the model 
predicting house ownership in the homeownership process of the simulation. 
Thi variable is updated in the benefit unit constrcution do file. 
*/
// bys swv: fre hh021
// FI adaptation (2026-10-15, tiinasav): HH021 (tenure status) replaced HH020
// in the GESIS panel; the PL original defaulted every person to 0 (tenant)
// and set 1 only for HH021 1-2, so anyone without an HH021 value became a
// tenant. FI uses HH021 only (user decision 2026-10-15) and leaves dhh_owned
// missing wherever HH021 itself is missing.
// FI adaptation (2026-10-19, tiinasav): the first version of this fix set 0
// for every row of any wave in which at least one person had HH021. But
// HH021 is only partially present in 2007-2009 (rotation groups sourced from
// older releases carry HH020 only), so those rows still became tenants and
// 02B Table 30 showed owner shares of 22/43/63% instead of ~81%. dhh_owned is
// now set row by row: 1 for HH021 1-2, 0 for HH021 3-5, missing otherwise.
// From 2010 on HH021 is never missing (02B Table 30), so nothing changes
// there; the 2007-2009 rows are dropped by the "keep relevant waves" cut
// below ($first_sim_year - 1 = 2010) in any case.
gen dhh_owned = .
replace dhh_owned = 1 if hh021 == 1 | hh021 == 2
replace dhh_owned = 0 if hh021 >= 3 & hh021 <= 5

lab var dhh_owned "Home ownership dummy"

fre dhh_owned
tab dhh_owned year, col 


/**************************** DISABILITY BENEFIT ******************************/
/* 
In EU-SILC, the variables 
- py130n: 	(disability benefits net), 
- py130g: 	(disability benefits gross), 
- py131g: 	(contributory and means-tested), 
- py132g: 	(contributory and non means-tested), 
- py133g: 	(non-contributory and means-tested), 
- py134g: 	(non-contributory and non means-tested) 

All may contain information on disability benefits. 

For Poland, py131g only has zero entries

The code below may well be PL specific as some of the coding of these variables 
changes between countries. 
I expect that there is probably a better/more efficient way of constructing this 
code.
*/
recode py130n (0 = -9)(. = -9), gen(py130nr)
recode py130g (0 = -9)(. = -9), gen(py130gr)
recode py132g (0 = -9)(. = -9), gen(py132gr)
recode py133g (0 = -9)(. = -9), gen(py133gr)
recode py134g (0 = -9)(. = -9), gen(py134gr)

gen bdi = 0
// FI adaptation (2026-12-22, tiinasav): PL's original listed py130gr twice
// and never py130nr, so net disability benefits were not counted. The first
// term is now py130nr, as SimPathsEU did in PL's script on 2026-11-27
// (0a7013c). Both are recoded above, so a missing value is -9 and does not
// pass >= 1. See CHANGES_FI_EU.md, section 3.
replace bdi = 1 if py130nr >= 1 | py130gr >= 1 | py132gr >= 1 | ///
	py133gr >= 1 | py134gr >= 1
lab val bdi dummy

lab var bdi "Disability benefits (dummy)"

drop py130nr py130gr py132gr py133gr py134gr

fre bdi
tab bdi year, col 


/*********************** EDUCATION STATUS - IMPUTATION 2 **********************/
/* AB: At the point missing education level for those that transition out of
education or have all missing observations. */

gen orig_deh = deh_c3

* Investigate characterisitcs - are missing observations plausibly random?
gen missing_edu = (deh_c4 == -9)

* FI adaptation (2026-07-27, tiinasav): missingness-by-year diagnostic for
* Table 17 (panel_summary HTML), PASS 1 stage (after Pass 1's mono-
* imputation, before Pass 2's gologit2 model - this is exactly the
* population missing_edu/the model below work with). Renamed
* diag_edu_missing_by_year_pass1.dta (from diag_edu_missing_by_year.dta) to
* sit alongside the RAW (diag_edu_missing_by_year_raw.dta, saved right after
* deh_c3's raw construction above) and FINAL (diag_edu_missing_by_year_final.dta,
* saved near the end of this section) stages - the logit model just below
* regresses missing_edu on, among other things, i.swv (survey year), and
* its year coefficients turn out to jump sharply for 2018-2020 in
* particular (roughly 3.0-3.4 vs close to 0 in 2006-2017, and back down to
* ~0.9-1.0 in 2021-2024) - i.e. education was missing unusually often in
* exactly those years. Saved here as an open question, similar in spirit to
* the 2021-2024 age top-coding jump investigated separately (Table 13) -
* not yet explained, flagged for follow-up rather than assumed to be a data
* artifact or a genuine effect.
preserve
	keep if dag > 16
	collapse (sum) n_missing = missing_edu (count) n_obs = missing_edu, by(swv)
	gen pct_missing = n_missing / n_obs * 100
	capture quietly save "${dir_data}/diag_edu_missing_by_year_pass1.dta", replace
	if _rc != 0 {
		shell rm "${dir_data}/diag_edu_missing_by_year_pass1.dta"
		quietly save "${dir_data}/diag_edu_missing_by_year_pass1.dta", replace
	}
restore

recode dgn dag dagsq drgn1 les_c4 dcpst ydses_c5 (-9 = .), ///
	gen (dgn2 dag2 dagsq2 drgn12 les_c42 dcpst2 ydses_c52)
fre dgn2 dag2 dagsq2 drgn12

logit missing_edu i.dgn2 dag2 dagsq ib3.drgn12 i.swv i.les_c42 i.dcpst2 ///
	i.ydses_c52 if dag > 16 

predict p_miss
kdensity p_miss if missing_edu == 1, ///
	addplot(kdensity p_miss if missing_edu == 0) ///
	name(g_edu_miss_prop, replace)
graph export "$dir_graphs/02_edu_missing_propensity.png", name(g_edu_miss_prop) replace
graph drop _all

/* Overlap is good => supports match, but shape is different suggesting that 
ppl missing education cluster at covaraiate combinations that produce higher
probability of missing than observations for which we observe education */

* Generte adjusted weight 
gen p_obs = 1 - p_miss

gen ipw = 1/p_obs if p_obs < . 

* Create addition controls 
gen les_c43 = les_c4 
replace les_c43 = 5 if les_c43 == -9 

sort idperson swv 
gen l_les_c43 = les_c43[_n-1] if idperson == idperson[_n-1]
replace l_les_c43 = 5 if idperson != idperson[_n-1]

gen exit_edu = 0 
replace exit_edu = 1 if idperson == idperson[_n-1] & les_c3[_n-1] == 2 & ///
	les_c3 != 2 & les_c3 != -9 

gen ydses_c53 = ydses_c5
replace ydses_c53 = 6 if ydses_c53 < 0

* FI adaptation (2026-07-27, tiinasav): diagnostic cross-tab of deh_c3 by
* les_c43 and by ydses_c53 (Table 16, panel_summary HTML), on the exact same
* sample/filter the gologit2 model below uses - lets us check directly
* whether the levels gologit2 struggles to identify separately in the
* "medium" equation (see the comment on the gologit2 call below) are
* genuinely sparse (few observations) or quasi-separated (many observations,
* but almost all falling in one deh_c3 category), which look identical as a
* symptom ("." SE) but call for different fixes.
preserve
	keep if deh_c3 != -9 & dag >= 16 & ded == 0
	contract deh_c3 les_c43
	bysort les_c43 (deh_c3): egen n_level = total(_freq)
	gen pct = _freq / n_level * 100
	rename _freq n
	capture quietly save "${dir_data}/diag_deh_by_les_c43.dta", replace
	if _rc != 0 {
		shell rm "${dir_data}/diag_deh_by_les_c43.dta"
		quietly save "${dir_data}/diag_deh_by_les_c43.dta", replace
	}
restore

preserve
	keep if deh_c3 != -9 & dag >= 16 & ded == 0
	contract deh_c3 ydses_c53
	bysort ydses_c53 (deh_c3): egen n_level = total(_freq)
	gen pct = _freq / n_level * 100
	rename _freq n
	capture quietly save "${dir_data}/diag_deh_by_ydses_c53.dta", replace
	if _rc != 0 {
		shell rm "${dir_data}/diag_deh_by_ydses_c53.dta"
		quietly save "${dir_data}/diag_deh_by_ydses_c53.dta", replace
	}
restore

* FI adaptation (2026-07-27, tiinasav): collinearity check among the
* gologit2 education model's regressors (Table 16, panel_summary HTML).
* Table 16's own deh_c3 x les_c43/ydses_c53 cross-tabs showed the two
* problem levels (4.les_c43 Retired, 4.ydses_c53 Q4) are neither sparse nor
* quasi-separated in deh_c3 - ruling out that explanation for why gologit2
* couldn't identify them separately in the "medium" equation. The real
* cause is more likely MULTIVARIATE: a near-collinear relationship with
* the model's OTHER regressors (most plausibly age, since dag2/dagsq are
* also in the model and "Retired" is largely age-driven), which a
* univariate deh_c3 cross-tab cannot show. Two checks, same sample/filter
* as the gologit2 model itself:
* (a) Cramer's V for every pair of the model's categorical regressors -
*     a standardised (0-1) association strength for two categorical
*     variables, analogous to a correlation coefficient.
* (b) R-squared from regressing age (dag) on each categorical regressor
*     alone - directly tests whether a regressor (especially les_c43) is
*     largely just re-expressing age, which the model's dag2/dagsq terms
*     already capture.
* FI adaptation (2026-07-29, tiinasav): FIXED "already preserved" r(621) -
* the original version of this block nested a second `preserve` inside the
* one below (to `clear`/`set obs`/build each output dataset from the locals
* just computed), but Stata does not support nested preserve/restore within
* the same do-file scope (confirmed: "Only one dataset can be preserved at
* a time"). Restructured into three separate, sequential top-level
* preserve/restore blocks instead - the first computes all the locals (on
* the filtered sample) and then restores immediately; the other two each
* independently open their own preserve afterward, purely to build and
* save one output dataset from those already-computed locals (locals
* persist regardless of what's loaded in memory, so this needs the
* filtered sample only for the tab/regress calls, not for the save steps).
preserve
	keep if deh_c3 != -9 & dag >= 16 & ded == 0

	local catvars "dgn drgn12 les_c43 exit_edu dcpst ydses_c53"
	local nvars : word count `catvars'

	* (a) Pairwise Cramer's V
	local pairidx = 0
	forvalues a = 1/`nvars' {
		local va : word `a' of `catvars'
		local bstart = `a' + 1
		forvalues b = `bstart'/`nvars' {
			local vb : word `b' of `catvars'
			local pairidx = `pairidx' + 1

			quietly tab `va' `vb', chi2
			local chi2v = r(chi2)
			local nv    = r(N)
			local mindf = min(r(r) - 1, r(c) - 1)

			local chi2_`pairidx'    = `chi2v'
			local n_`pairidx'       = `nv'
			local cramerv_`pairidx' = sqrt(`chi2v' / (`nv' * `mindf'))
			local pairname_`pairidx' = "`va' x `vb'"
		}
	}
	local npairs = `pairidx'

	* (b) R-squared from regressing age on each categorical regressor alone
	local nage = 0
	foreach v of local catvars {
		local nage = `nage' + 1
		quietly regress dag i.`v'
		local ager2_`nage'   = e(r2)
		local agevar_`nage'  = "`v'"
	}
restore

preserve
	clear
	set obs `npairs'
	gen str40 var_pair  = ""
	gen double cramers_v = .
	gen double chi2_stat  = .
	gen long n_obs        = .
	forvalues i = 1/`npairs' {
		replace var_pair   = "`pairname_`i''" in `i'
		replace cramers_v  = `cramerv_`i''    in `i'
		replace chi2_stat  = `chi2_`i''       in `i'
		replace n_obs      = `n_`i''          in `i'
	}
	gsort -cramers_v
	capture quietly save "${dir_data}/diag_edu_model_cramersv.dta", replace
	if _rc != 0 {
		shell rm "${dir_data}/diag_edu_model_cramersv.dta"
		quietly save "${dir_data}/diag_edu_model_cramersv.dta", replace
	}
restore

preserve
	clear
	set obs `nage'
	gen str20 var_name = ""
	gen double r2_with_age = .
	forvalues i = 1/`nage' {
		replace var_name     = "`agevar_`i''" in `i'
		replace r2_with_age  = `ager2_`i''    in `i'
	}
	gsort -r2_with_age
	capture quietly save "${dir_data}/diag_edu_model_age_r2.dta", replace
	if _rc != 0 {
		shell rm "${dir_data}/diag_edu_model_age_r2.dta"
		quietly save "${dir_data}/diag_edu_model_age_r2.dta", replace
	}
restore

* Generalized ordered probit - estimate on those that have left their initial
* education spell
* FI adaptation (2026-07-20, tiinasav): PL original uses raw ib3.drgn1 here,
* which still contains the -9 missing-region sentinel (unlike ib3.drgn12,
* correctly used in the near-identical missing_edu logit a few lines above).
* Stata's factor-variable syntax rejects negative values (r(452)). PL never
* seems to hit this (presumably no missing drgn1 reaches this filter in PL's
* data), but FI does. Switched to drgn12 (the already-recoded, -9=. version
* generated above) to match the missing_edu model's approach.
* FI adaptation (2026-07-27, tiinasav): without any pl()/autofit, gologit2
* estimates a fully non-parallel model (a separate coefficient per
* predictor in every threshold equation), which failed to converge on FI's
* data because some categories are sparse (les_c43==5, ydses_c53==6 - both
* flagged "identifies no observations" and dropped). Running with `autofit`
* first (which tests each predictor for whether the parallel-lines
* assumption holds, and only relaxes it where a formal test rejects that
* assumption) narrowed this a lot, but still left 2 unidentified ("." SE)
* coefficients, both in the "medium" equation: 4.les_c43 (Retired) and
* 4.ydses_c53 (4th income quintile) - both apparently too sparse/near-
* separated with respect to "medium" education specifically to estimate a
* SEPARATE "medium" coefficient for them on top of "high"'s. Since gologit2
* doesn't allow combining `autofit` with an explicit `pl()`, this
* reproduces autofit's own chosen parallel set (dag2 and exit_edu, plus the
* structurally trivial base/omitted placeholder levels of the other
* variables - see the pl() list gologit2 itself printed when run with
* autofit) and additionally constrains those 2 specific levels to be
* parallel too, instead of re-running the full autofit search. If this
* still doesn't converge, try adding iterate(200) next.
* FI adaptation (2026-07-27, tiinasav): debug speed-up, added to iterate
* faster while chasing the convergence issue above. gologit2 is slow on its
* own (numerical, not analytic, derivatives) and this sample is large
* (300k+ obs) and pweighted (robust SE adds another full pass) - restricting
* to a random ~30% subsample (reproducible via set seed) and capping
* iterations at 50 bounds a single attempt to a much shorter, predictable
* time, trading precision/full convergence for turnaround speed while
* debugging the pl() specification.
* FI adaptation (2026-07-28, tiinasav): turned into a TOGGLE instead of
* requiring manual revert-by-editing three separate pieces (the
* `& edu_debug_sample == 1' condition, `iterate(50)`, and the
* edu_debug_sample variable itself). Set to 1 for the fast debug subsample,
* or 0 (default - production) for the full sample with no iteration cap.
* Only this one setting needs to change; the gologit2 call itself is
* unchanged either way.
* FI adaptation (2026-07-29, tiinasav): moved the toggle itself to
* $edu_debug_mode in 00A_master_conditions_FI.do, alongside this pipeline's
* other central settings, instead of a local buried here.
if ${edu_debug_mode} == 1 {
	set seed 918273
	gen byte edu_debug_sample = (runiform() < 0.3)
	local edu_debug_if   "& edu_debug_sample == 1"
	local edu_debug_opts "iterate(50)"
}
else {
	local edu_debug_if   ""
	local edu_debug_opts ""
}

gologit2 deh_c3 i.dgn dag2 dagsq ib3.drgn12 swv i.les_c43 i.exit_edu i.dcpst ///
	i.ydses_c53 if deh_c3 != -9 & dag >= 16 & ded == 0 `edu_debug_if' ///
	[pweight = ipw], `edu_debug_opts' ///
	pl(dag2 0b.dgn 3b.drgn12 1b.les_c43 4.les_c43 5o.les_c43 0b.exit_edu ///
	1.exit_edu 1b.dcpst 1b.ydses_c53 4.ydses_c53 6o.ydses_c53)

predict p1 p2 p3

* Create CDF
gen p1p2 = p1 + p2 

sort idperson swv

* Add heterogenity
set seed 123567
gen rnd = runiform() 

* Create imputation
// FI adaptation (2026-12-22, tiinasav): PL's original wrote
// cond((rnd < p1), 1, cond(rnd < p1p2, 2, 3)). Where a regressor is
// missing, predict leaves p1 missing, and rnd < p1 is then true, so the
// row was imputed high education (1). The prediction is now missing there,
// as SimPathsEU did in PL's script on 2026-11-27 (0a7013c); such a row is
// filled only from its own other years, and the final replace further
// down leaves it -9 otherwise. See CHANGES_FI_EU.md, section 3.
gen byte imp_deh_pred = .
replace imp_deh_pred = 1 if rnd < p1 & !missing(rnd, p1, p2, p3)
replace imp_deh_pred = 2 if rnd >= p1 & rnd < p1p2 & !missing(rnd, p1, p2, p3)
replace imp_deh_pred = 3 if rnd >= p1p2 & !missing(rnd, p1, p2, p3)
quietly count if deh_c3 == -9 & missing(p1, p2, p3)
display as text "Education imputation: " r(N) " row(s) with unknown education have no prediction (a regressor is missing)."

* Inspection 

* Predicting high education
twoway ///
    (kdensity p1 if deh_c3 == 1, lcolor(red)) ///
    (kdensity p1 if deh_c3 == 2, lcolor(blue)) ///
    (kdensity p1 if deh_c3 == 3, lcolor(green)) ///
    , title("Density of p1 by true category") name(g_edu_p1, replace)
graph export "$dir_graphs/02_edu_model_p1.png", name(g_edu_p1) replace

* Predicting medium education
twoway ///
    (kdensity p2 if deh_c3 == 1, lcolor(red)) ///
    (kdensity p2 if deh_c3 == 2, lcolor(blue)) ///
    (kdensity p2 if deh_c3 == 3, lcolor(green)) ///
    , title("Density of p2 by true category") name(g_edu_p2, replace)
graph export "$dir_graphs/02_edu_model_p2.png", name(g_edu_p2) replace

* Predicting low education
twoway ///
    (kdensity p3 if deh_c3 == 1, lcolor(red)) ///
    (kdensity p3 if deh_c3 == 2, lcolor(blue)) ///
    (kdensity p3 if deh_c3 == 3, lcolor(green)) ///
    , title("Density of p3 by true category") name(g_edu_p3, replace)
graph export "$dir_graphs/02_edu_model_p3.png", name(g_edu_p3) replace

graph drop _all

foreach k in 1 2 3 {
	
    sum p`k' if deh_c3 == `k'

}

* Impute 
cap drop missing_edu 
gen missing_edu = (deh_c3 == -9)

* All missing
cap drop missing_count
bysort idperson (swv): egen missing_count = sum(missing_edu)
bysort idperson (swv): gen all_missing = 1 if missing_count[_N] == count[_N]

* Populate
gen imp_deh_all = deh_c3 if deh_c3 != -9 

* Impose monotonicity on those with all observations missing 

* Populate first observation with predicted value 
replace imp_deh_all = imp_deh_pred if imp_deh_all == . & count == 1 & ///
	all_missing == 1 

sort idperson swv 
	
forvalues i = 2/5 {

	* Carry forward educaiton if remain a student 
	replace imp_deh_all = imp_deh_all[_n-1] if imp_deh_all == . & ///
		count == `i' & non_student[_n-1] == 0 & non_student == 0 & ///
		all_missing == 1 & idperson == idperson[_n-1]
	
	* Carry forward education if remain a non_student 
	replace imp_deh_all = imp_deh_all[_n-1] if imp_deh_all == . & ///
		count == `i' & non_student[_n-1] == 1 & non_student == 1 & ///
		all_missing == 1 & idperson == idperson[_n-1]	
	
	* Carry forward education if become a student 
	replace imp_deh_all = imp_deh_all[_n-1] if imp_deh_all == . & ///
		count == `i' & non_student[_n-1] == 1 & non_student == 0 & ///
		all_missing == 1 & idperson == idperson[_n-1]	
	
	* Transition out of eduction - min rule 
	* Lagged 
	replace imp_deh_all = imp_deh_all[_n-1] if imp_deh_all == . & ///
		count == `i' & non_student[_n-1] == 0 & non_student == 1 & ///
		all_missing == 1 & imp_deh_all[_n-1] <= imp_deh_pred & ///
		idperson == idperson[_n-1]
		
	* Predcited	
	replace imp_deh_all = imp_deh_pred if imp_deh_all == . & ///
		count == `i' & non_student[_n-1] == 0 & non_student == 1 & ///
		all_missing == 1 & imp_deh_all[_n-1] > imp_deh_pred	& ///
		idperson == idperson[_n-1]
		
}		
				
* Those with some missing observations simply impose monotocity accounting 
* whilst imposing a cap on educaiton level using any future observed level

* Next highest observation variable to enforce consistency 
gsort idperson -count 

gen next_max_deh = imp_deh_all 
replace next_max_deh = next_max_deh[_n-1] if idperson == idperson[_n-1] & ///
	next_max_deh == . 

sort idperson count 

* If no more future observations set to zero 
replace next_max_deh = 0 if next_max_deh == . 


* First observation 

* Use predicted value if predicts lower edu level that in the future 
replace imp_deh_all = imp_deh_pred if imp_deh_all == . & count == 1 & ///
	next_max_deh <= imp_deh_pred 
	
* Use next observed max edu level if lower than predicted 	
replace imp_deh_all = next_max_deh if imp_deh_all == . & count == 1 & ///
	next_max_deh > imp_deh_pred & next_max_deh != . 
		
* Later observations 
forvalues i = 2/5 {	
	
	replace imp_deh_all = imp_deh_pred if imp_deh_all == . & count == `i' & ///
		next_max_deh <= imp_deh_pred & imp_deh_pred <= imp_deh_all[_n-1]
		
	replace imp_deh_all = imp_deh_all[_n-1] if imp_deh_all == . & ///
		count == `i' & next_max_deh <= imp_deh_all[_n-1] & ///
		imp_deh_all[_n-1] <= imp_deh_pred 
		
	replace imp_deh_all = imp_deh_all[_n-1] if imp_deh_all == . & ///
		count == `i' & imp_deh_pred <= next_max_deh & ///
		next_max_deh <= imp_deh_all[_n-1]  
		
	replace imp_deh_all = next_max_deh if imp_deh_all == . & count == `i' 
		
}

count if imp_deh_all == . 
count if imp_deh_all == -9 

count if idperson == idperson[_n-1] & imp_deh_all > imp_deh_all[_n-1]  

* All due observatsions breaking the monotoncity rule are due to inconsistencies
* in the raw data
* FI adaptation (2026-07-27, tiinasav): fixed - PL original (and FI's prior
* version) checked `deh_c3 == .`, but deh_c3 is never literally Stata-missing
* at this point: it was set to -9 (not .) for every unresolved case back at
* "replace deh_c3 = -9 if deh_c3 == ." and stays -9 through the mono-
* imputation pass above (imp_deh_mono is likewise -9, not ., where
* unresolved - see "replace imp_deh_mono = -9 if imp_deh_mono == .").
* So this flag was always 0, for every observation, in both PL and FI -
* never modified per CLAUDE.md (PL's own files are read-only), but fixed
* here since Table 17's resolution breakdown needs it to work. Matches the
* condition the actual imputation below already correctly uses (`== -9`).
// FI adaptation (2026-12-22, tiinasav): imp_deh_all != . became
// inrange(imp_deh_all, 1, 3), to match the final replace below. A row
// without a prediction can end with imp_deh_all missing or 0 (the last
// rule of the second loop copies next_max_deh, which is 0 when no later
// year is known), and that row stays -9.
gen flag_deh_imp_reg = (deh_c3 == -9 & inrange(imp_deh_all, 1, 3))

lab var flag_deh_imp_reg "FLAG: =1, education imputed via gologit2 (imp_deh_all)"

* FI adaptation (2026-07-27, tiinasav): resolution breakdown for Table 17
* (panel_summary HTML) - how much of the FINAL deh_c3 comes from each
* stage: originally observed, resolved by the mono-imputation pass
* (imp_deh_mono - own panel history/monotonicity, no model involved), or
* resolved by this regression/gologit2-based pass (imp_deh_all). Computed
* here, right before the final replace below overwrites deh_c3, using
* orig_deh (the pre-imputation value saved near the top of this section)
* and the two flags.
preserve
	gen byte deh_stage = .
	replace deh_stage = 1 if orig_deh != -9
	replace deh_stage = 2 if orig_deh == -9 & flag_deh_imp_mono == 1
	replace deh_stage = 3 if orig_deh == -9 & flag_deh_imp_mono != 1 & flag_deh_imp_reg == 1
	replace deh_stage = 4 if deh_stage == . & deh_c3 == -9

	drop if deh_stage == .
	contract deh_stage
	egen n_total = total(_freq)
	gen pct = _freq / n_total * 100
	rename _freq n
	capture quietly save "${dir_data}/diag_deh_resolution.dta", replace
	if _rc != 0 {
		shell rm "${dir_data}/diag_deh_resolution.dta"
		quietly save "${dir_data}/diag_deh_resolution.dta", replace
	}
restore

* Impute remaining missing values
// FI adaptation (2026-12-22, tiinasav): only a valid level (1-3) replaces
// -9. Without this guard, a row whose prediction is missing (see "Create
// imputation" above) would get deh_c3 missing or 0; now it stays -9 and is
// counted on the next line.
replace deh_c3 = imp_deh_all if deh_c3 == -9 & inrange(imp_deh_all, 1, 3)
replace deh_c4 = imp_deh_all if deh_c4 == -9 & inrange(imp_deh_all, 1, 3)

count if deh_c3 == -9 	// 0
count if deh_c4 == -9 	// 0

* FI adaptation (2026-07-27, tiinasav): FINAL (Pass 2) distribution
* diagnostic for Table 17 - same shape as diag_edu_dist_raw_pass1.dta
* above (sample x category), merged with it in 02B_panel_summary_FI.do to
* complete the Raw/Pass 1/Pass 2 combined table.
foreach s in full young {
	if "`s'" == "full" local sfilt "1"
	else local sfilt "dag < 30 & dag > 16"

	quietly count if `sfilt'
	local n_tot_`s' = r(N)

	foreach cat in 1 2 3 9 {
		if `cat' == 9 local cc "-9"
		else local cc "`cat'"
		quietly count if deh_c3 == `cc' & `sfilt'
		local n_final_`s'_`cat' = r(N)
	}
}

preserve
	clear
	set obs 8
	gen str8 sample = ""
	gen byte deh_cat = .
	gen long n_final = .
	gen double pct_final = .

	local row = 0
	foreach s in full young {
		foreach cat in 1 2 3 9 {
			local row = `row' + 1
			replace sample = "`s'" in `row'
			replace deh_cat = `cat' in `row'
			replace n_final = `n_final_`s'_`cat'' in `row'
			replace pct_final = `n_final_`s'_`cat'' / `n_tot_`s'' * 100 in `row'
		}
	}
	capture quietly save "${dir_data}/diag_edu_dist_final.dta", replace
	if _rc != 0 {
		shell rm "${dir_data}/diag_edu_dist_final.dta"
		quietly save "${dir_data}/diag_edu_dist_final.dta", replace
	}
restore

* FI adaptation (2026-07-27, tiinasav): FINAL (Pass 2) missingness-by-year
* diagnostic - companion to diag_edu_missing_by_year_raw.dta /
* diag_edu_missing_by_year_pass1.dta above. Should show ~0 missing in every
* year (Pass 2 is meant to resolve everything) - included for completeness
* and as a consistency check, not because a jump here is expected.
preserve
	keep if dag > 16
	gen byte edu_missing_final = (deh_c3 == -9)
	collapse (sum) n_missing = edu_missing_final (count) n_obs = edu_missing_final, by(swv)
	gen pct_missing = n_missing / n_obs * 100
	capture quietly save "${dir_data}/diag_edu_missing_by_year_final.dta", replace
	if _rc != 0 {
		shell rm "${dir_data}/diag_edu_missing_by_year_final.dta"
		quietly save "${dir_data}/diag_edu_missing_by_year_final.dta", replace
	}
restore

* Distributions
twoway ///
    (histogram orig_deh if orig_deh > 0, discrete percent color(blue%40) ///
		lcolor(blue) legend(label(1 "Observed"))) ///
    (histogram deh_c3, discrete percent color(green%40) lcolor(green) ///
        legend(label(2 "Final Distribution"))), ///
    legend(order(1 2)) ///
    title("Observed and Final Education Distributions") ///
    xlabel(1 "High" 2 "Medium" 3 "Low") name(g_edu_final, replace)
graph export "$dir_graphs/02_edu_final_dist.png", name(g_edu_final) replace

* FI adaptation (2026-09-02, tiinasav): FINAL (Pass 2) education-level
* distribution BY YEAR - companion to diag_edu_dist_final.dta (Table 17),
* which only reports the pooled (all-years) full/young distribution.
* Requested to see whether the deh_c3 mix has trended over the panel,
* which bears on whether align_educLevel.xlsx should use a flat target
* (as PL/EL/HU/IT currently do, unsourced) or a genuinely time-varying
* one for FI. Five samples: full (17+), young (17-29, same as Table 17),
* align1645 (16-45, pooled), and align1645_male/align1645_female (same
* 16-45 band split by dgn) - align1645 matches SimPathsModel.java's own
* age filter for the High/Low education-share alignment target exactly,
* and the male/female split feeds align_educLevel.xlsx's own existing
* Male/Female columns (see e.g. input/PL/align_educLevel.xlsx's "Year /
* Gender, Male, Female" schema) - a gender gap in educational attainment
* is expected per external sources.
// FI adaptation (2026-09-02, tiinasav): a single outer preserve plus a
// per-sample preserve/restore inside the foreach loop is NOT valid Stata -
// nesting preserve within the same do-file scope fails with "already
// preserved" (r(621)). Fixed by using one outer preserve and, inside the
// loop, reloading a tempfile snapshot of the original data instead of a
// second preserve/restore.
preserve
	tempfile t_orig
	save `t_orig'

	tempfile t_full t_young t_align1645 t_align1645_male t_align1645_female
	foreach s in full young align1645 align1645_male align1645_female {
		use `t_orig', clear
		if "`s'" == "full" local sfilt "dag > 16"
		else if "`s'" == "young" local sfilt "dag < 30 & dag > 16"
		else if "`s'" == "align1645" local sfilt "dag >= 16 & dag <= 45"
		else if "`s'" == "align1645_male" local sfilt "dag >= 16 & dag <= 45 & dgn == 1"
		else local sfilt "dag >= 16 & dag <= 45 & dgn == 0"		// align1645_female

		keep if `sfilt' & inlist(deh_c3, 1, 2, 3)
		contract swv deh_c3, freq(n)
		bysort swv: egen n_tot = total(n)
		gen double pct_`s' = n / n_tot * 100
		drop n n_tot
		reshape wide pct_`s', i(swv) j(deh_c3)
		rename pct_`s'1 pct_`s'_high
		rename pct_`s'2 pct_`s'_medium
		rename pct_`s'3 pct_`s'_low
		save `t_`s''
	}

	use `t_full', clear
	merge 1:1 swv using `t_young', nogen
	merge 1:1 swv using `t_align1645', nogen
	merge 1:1 swv using `t_align1645_male', nogen
	merge 1:1 swv using `t_align1645_female', nogen
	sort swv

	capture quietly save "${dir_data}/diag_edu_dist_by_year_final.dta", replace
	if _rc != 0 {
		shell rm "${dir_data}/diag_edu_dist_by_year_final.dta"
		quietly save "${dir_data}/diag_edu_dist_by_year_final.dta", replace
	}
restore

* FI adaptation (2026-09-04, tiinasav): COUNTS (not %) of newly-graduated
* ("vastavalmistuneet") by year and gender, within the same 16-45 age
* band, split by resulting deh_c3 level - checks whether the annual FLOW
* population SimPathsModel.java's educationLevelAlignment() actually
* targets (person.isToLeaveSchool(), see comment on the newgrad variable
* above) is large enough per year/gender/level to build a stable
* align_educLevel.xlsx target directly from it, or whether the broader
* 16-45 stock (the table above) remains the more practical proxy due to
* small annual flow counts.
preserve
	tempfile t_orig4
	save `t_orig4'

	tempfile t_ngmale t_ngfemale
	foreach g in male female {
		use `t_orig4', clear
		if "`g'" == "male" local gfilt "dgn == 1"
		else local gfilt "dgn == 0"

		keep if `gfilt' & newgrad == 1 & dag >= 16 & dag <= 45 & inlist(deh_c3, 1, 2, 3)
		contract swv deh_c3, freq(n_`g')
		reshape wide n_`g', i(swv) j(deh_c3)
		rename n_`g'1 n_`g'_high
		rename n_`g'2 n_`g'_medium
		rename n_`g'3 n_`g'_low
		egen n_`g'_total = rowtotal(n_`g'_high n_`g'_medium n_`g'_low)
		save `t_ng`g''
	}

	use `t_ngmale', clear
	merge 1:1 swv using `t_ngfemale', nogen
	sort swv
	foreach v of varlist n_* {
		replace `v' = 0 if missing(`v')
	}

	capture quietly save "${dir_data}/diag_edu_newgrads_by_year.dta", replace
	if _rc != 0 {
		shell rm "${dir_data}/diag_edu_newgrads_by_year.dta"
		quietly save "${dir_data}/diag_edu_newgrads_by_year.dta", replace
	}
restore

* FI adaptation (2026-09-04, tiinasav): appended as Figures 20/21 at the
* user's request - LOWESS-smoothed (bwidth=0.25, the same bandwidth
* fraction used for align_educLevel.xlsx's own LOWESS smoothing) shares
* of newly-graduated persons (vastavalmistuneet, diag_edu_newgrads_by_year
* above) by education level, one figure per sex, with NO post-2024
* projection - purely a smoothed view of the 2005-2024 observed counts.
* Same red=High/blue=Medium/green=Low convention as Figures 11-13/19.
preserve
	use "${dir_data}/diag_edu_newgrads_by_year.dta", clear
	gen double pct_male_high     = 100 * n_male_high     / n_male_total
	gen double pct_male_medium   = 100 * n_male_medium   / n_male_total
	gen double pct_male_low      = 100 * n_male_low      / n_male_total
	gen double pct_female_high   = 100 * n_female_high   / n_female_total
	gen double pct_female_medium = 100 * n_female_medium / n_female_total
	gen double pct_female_low    = 100 * n_female_low    / n_female_total

	twoway ///
		(lowess pct_male_high swv, bwidth(0.25) lcolor(red) lwidth(medthick)) ///
		(lowess pct_male_medium swv, bwidth(0.25) lcolor(blue) lwidth(medthick)) ///
		(lowess pct_male_low swv, bwidth(0.25) lcolor(green) lwidth(medthick)), ///
		legend(order(1 "High" 2 "Medium" 3 "Low")) ///
		title("Education-level shares among newly-graduated men") ///
		subtitle("LOWESS (bwidth=0.25), no projection") ///
		ytitle("% of newgrad population") xtitle("Survey year") ///
		name(g_edu_newgrad_lowess_male, replace)
	graph export "$dir_graphs/02_edu_newgrad_lowess_male.png", name(g_edu_newgrad_lowess_male) replace

	twoway ///
		(lowess pct_female_high swv, bwidth(0.25) lcolor(red) lwidth(medthick)) ///
		(lowess pct_female_medium swv, bwidth(0.25) lcolor(blue) lwidth(medthick)) ///
		(lowess pct_female_low swv, bwidth(0.25) lcolor(green) lwidth(medthick)), ///
		legend(order(1 "High" 2 "Medium" 3 "Low")) ///
		title("Education-level shares among newly-graduated women") ///
		subtitle("LOWESS (bwidth=0.25), no projection") ///
		ytitle("% of newgrad population") xtitle("Survey year") ///
		name(g_edu_newgrad_lowess_female, replace)
	graph export "$dir_graphs/02_edu_newgrad_lowess_female.png", name(g_edu_newgrad_lowess_female) replace
restore

graph drop _all

* Diagnostic graph: education-level shares over time, align1645 sample only
* (the population align_educLevel.xlsx's target actually applies to) -
* color convention matches Table 18's own p1/p2/p3 figures above
* (red=High, blue=Medium, green=Low).
preserve
	keep if deh_c3 >= 1 & deh_c3 <= 3 & dag >= 16 & dag <= 45
	contract swv deh_c3, freq(n)
	bysort swv: egen n_tot = total(n)
	gen double pct = n / n_tot * 100
	drop n n_tot
	reshape wide pct, i(swv) j(deh_c3)
	rename pct1 pct_high
	rename pct2 pct_medium
	rename pct3 pct_low

	twoway ///
		(line pct_high swv, lcolor(red) lwidth(medthick)) ///
		(line pct_medium swv, lcolor(blue) lwidth(medthick)) ///
		(line pct_low swv, lcolor(green) lwidth(medthick)), ///
		legend(order(1 "High" 2 "Medium" 3 "Low")) ///
		title("Education-level distribution by survey year, ages 16-45") ///
		subtitle("align_educLevel.xlsx's alignment population") ///
		ytitle("% of non-missing deh_c3") xtitle("Survey year") ///
		name(g_edu_dist_by_year, replace)
	graph export "$dir_graphs/02_edu_dist_by_year_align1645.png", name(g_edu_dist_by_year) replace
restore

graph drop _all
	
drop dgn2 dag2 dagsq2 drgn12 les_c42 dcpst2 ydses_c52 p1* p2 p3 rnd imp_deh*


/********* HEALTH STATUS: ALTERNATIVE IMPUTATION WITH SOCIO-ECONOMIC *********
********** COVARIATES (DIAGNOSTIC ONLY, NOT USED DOWNSTREAM) ****************/
* FI adaptation (2026-10-19, tiinasav): the dhe imputation in the HEALTH
* STATUS section above (gologit2 on sex, age, age^2, region and wave, then a
* category drawn from the predicted probabilities with a uniform random
* number) is the PL original and stays the one used downstream. Over half of
* FI adults are imputed (selected-respondent design), and that model gives
* them no socio-economic health gradient. This block fits an alternative
* that adds the socio-economic covariates H1 uses - education, activity
* status, household income quintile and household type - which only exist
* from this point of the script on. Same draw technique. The result is kept
* in dhe_imp_ses for comparison only (02B Table 19b): it is not in the final
* keep list, so 03-05 and the starting population still use dhe.
* An ordered logit (proportional odds) is used rather than an unconstrained
* gologit2: with this many dummies an unconstrained gologit2 can predict
* negative category probabilities.
recode drgn1 deh_c3 les_c4 ydses_c5 dhhtp_c4 (-9 = .), ///
	gen(hs_rgn hs_deh hs_les hs_yd hs_hh)
ologit dhe i.dgn c.dag c.dagsq i.hs_rgn i.swv i.hs_deh i.hs_les i.hs_yd i.hs_hh ///
	if flag_dhe_imp == 0 & dag >= 16 & dhe >= 1 & dhe <= 5
scalar dhe_imp_ses_r2 = e(r2_p)
scalar dhe_imp_ses_n  = e(N)
predict hs_p1 hs_p2 hs_p3 hs_p4 hs_p5 if dag >= 16

sort idperson swv
set seed 246813
gen hs_rnd = runiform()
gen dhe_imp_ses = dhe if dag >= 16 & flag_dhe_imp == 0
replace dhe_imp_ses = cond(hs_rnd < hs_p1, 1, ///
	cond(hs_rnd < hs_p1 + hs_p2, 2, ///
	cond(hs_rnd < hs_p1 + hs_p2 + hs_p3, 3, ///
	cond(hs_rnd < hs_p1 + hs_p2 + hs_p3 + hs_p4, 4, 5)))) ///
	if dag >= 16 & flag_dhe_imp == 1 & hs_p1 < .
* Imputed adults with a missing covariate keep the basic model's value.
gen byte flag_dhe_ses_fallback = (dag >= 16 & flag_dhe_imp == 1 & hs_p1 == .)
replace dhe_imp_ses = dhe if flag_dhe_ses_fallback == 1
replace dhe_imp_ses = -9 if dag < 16
lab var dhe_imp_ses "Health status, alternative imputation with socio-economic covariates (diagnostic only)"
lab var flag_dhe_ses_fallback "FLAG: dhe_imp_ses fell back to the basic imputation (missing covariate)"
count if flag_dhe_ses_fallback == 1
drop hs_rgn hs_deh hs_les hs_yd hs_hh hs_p1 hs_p2 hs_p3 hs_p4 hs_p5 hs_rnd

* FI adaptation (2026-10-19, tiinasav): observed vs imputed dhe by sex and
* broad age group, for 02B Table 19b and its figure - the selected
* respondent's own PH010 (observed), the basic imputation used downstream,
* and the socio-economic alternative above. Persons 16+, survey years from
* first_sim_year - 1 on (the data-construction sample), unweighted.
* Two-sample z tests of each imputation against observed; they ignore
* household clustering and the imputation draw, so the CIs are somewhat
* too narrow.
preserve
	keep if dag >= 16 & dhe >= 1 & dhe <= 5 & swv >= ${first_sim_year} - 1
	gen byte age_grp = 1 if dag < 30
	replace age_grp = 2 if dag >= 30 & dag < 45
	replace age_grp = 3 if dag >= 45 & dag < 65
	replace age_grp = 4 if dag >= 65 & dag < 80
	replace age_grp = 5 if dag >= 80
	keep dgn age_grp flag_dhe_imp dhe dhe_imp_ses
	tempfile t19b_all t19b_ses
	save `t19b_all'
	keep if flag_dhe_imp == 1
	gen byte src = 2
	gen val = dhe_imp_ses
	keep dgn age_grp src val
	save `t19b_ses'
	use `t19b_all', clear
	gen byte src = flag_dhe_imp
	gen val = dhe
	keep dgn age_grp src val
	append using `t19b_ses'
	gen byte one = 1
	collapse (mean) m = val (sd) sd = val (sum) n = one, by(dgn age_grp src)
	gen se = sd / sqrt(n)
	drop sd
	reshape wide m se n, i(dgn age_grp) j(src)
	forvalues k = 0/2 {
		gen lo`k' = m`k' - 1.96 * se`k'
		gen hi`k' = m`k' + 1.96 * se`k'
	}
	forvalues k = 1/2 {
		gen diff`k' = m`k' - m0
		gen z`k'    = diff`k' / sqrt(se0^2 + se`k'^2)
		gen p`k'    = 2 * normal(-abs(z`k'))
		gen str12 plab`k' = cond(p`k' < 0.001, "p<0.001", "p=" + string(p`k', "%5.3f"))
	}
	capture gen r2_basic = scalar(dhe_imp_basic_r2)
	capture gen n_basic  = scalar(dhe_imp_basic_n)
	capture gen r2_ses   = scalar(dhe_imp_ses_r2)
	capture gen n_ses    = scalar(dhe_imp_ses_n)
	capture lab drop dhe_age_grp
	lab def dhe_age_grp 1 "16-29" 2 "30-44" 3 "45-64" 4 "65-79" 5 "80+"
	lab val age_grp dhe_age_grp
	capture quietly save "${dir_data}/diag_dhe_imp_vs_obs_sex_age.dta", replace
	if _rc != 0 {
		shell rm "${dir_data}/diag_dhe_imp_vs_obs_sex_age.dta"
		quietly save "${dir_data}/diag_dhe_imp_vs_obs_sex_age.dta", replace
	}

	gen x0 = age_grp - 0.22
	gen x1 = age_grp
	gen x2 = age_grp + 0.22
	twoway (rcap lo0 hi0 x0, lcolor(navy)) ///
	       (scatter m0 x0, mcolor(navy) msymbol(O)) ///
	       (rcap lo1 hi1 x1, lcolor(cranberry)) ///
	       (scatter m1 x1, mcolor(cranberry) msymbol(D) ///
	           mlabel(plab1) mlabposition(12) mlabsize(vsmall) mlabcolor(cranberry)) ///
	       (rcap lo2 hi2 x2, lcolor(dkgreen)) ///
	       (scatter m2 x2, mcolor(dkgreen) msymbol(T) ///
	           mlabel(plab2) mlabposition(6) mlabsize(vsmall) mlabcolor(dkgreen)), ///
	       by(dgn, note("Survey years `=${first_sim_year}-1'-${last_data_year}, persons 16+, unweighted. 95% CI; p from a two-sample z test of each imputation vs observed.", size(vsmall)) ///
	           legend(position(6)) graphregion(color(white))) ///
	       xlabel(1 "16-29" 2 "30-44" 3 "45-64" 4 "65-79" 5 "80+", labsize(small)) xscale(range(0.5 5.5)) ///
	       ylabel(, labsize(small) angle(0)) ///
	       xtitle("Age group", size(small)) ytitle("Mean dhe (1 = Poor ... 5 = Excellent)", size(small)) ///
	       legend(order(2 "Observed (selected respondent)" 4 "Imputed, basic (used)" 6 "Imputed, socio-economic (diagnostic)") rows(1) size(small)) ///
	       xsize(9) ysize(5) ///
	       name(g_dhe_imp_obs, replace)
	graph export "$dir_graphs/02_dhe_imp_vs_obs_sex_age.png", name(g_dhe_imp_obs) replace
	graph drop g_dhe_imp_obs
restore


/******************** UPDATE PARTNER'S EDUCATION STATUS ***********************/
preserve

keep swv idperson deh_c3 deh_c4 flag_deh_imp_mono flag_deh_imp_reg

rename idperson idpartner
rename deh_c3 dehsp_c3 
rename deh_c4 dehsp_c4
rename flag_deh_imp_mono flag_dehsp_imp_mono
rename flag_deh_imp_reg flag_dehsp_imp_reg

capture quietly save "$dir_data/temp_dehsp", replace
if _rc != 0 {
	shell rm "${dir_data}/temp_dehsp.dta"   // FI adaptation (2026-07-01, tiinasav): delete before save because FUSE marks file read-only after merge using
	quietly save "$dir_data/temp_dehsp", replace
}

restore

merge m:1 swv idpartner using "$dir_data/temp_dehsp"

lab var dehsp_c3 "Education status partner"
lab var dehsp_c4 "Education status partner"
	
keep if _merge == 1 | _merge == 3
drop _merge

fre dehsp_c3 if idpartner > 0 
tab dehsp_c3 year, col
bys swv: sum dehsp_c3 if dehsp_c3 > 0 

fre dehsp_c4 if idpartner > 0 
tab dehsp_c4 year, col
bys swv: sum dehsp_c4 if dehsp_c4 > 0 

sort idperson swv 


/***************************** WEIGHTS ****************************************/
/*
Clare's notes: 
The EU-SILC panel contains a series of weights to ensure the sample is 
representative. 
The documentation (Eurostat, 2015) and Verma (2006) discuss how these weights 
are calculated. 
Unfortunately, for this cumulative longitudinal dataset created by GESIS, the 
original weights are no longer appropriate. 
However, GESIS discusses how to rescale two of the weights (RB060: individual 
base weight & RB064: individual longitudinal weight)

1. RB060, the so-called "modified base-weight". 
Each observation in the EU-SILC data set (R file) comes with this weight. 
In the first year of observation it equals the design weight, calibrated and 
modified to take non-responses into account. The base-weight of the years that 
follow is given by the previous year's base-weight adjusted for non-response 
rates.

2. RB064, the longitudinal weights.  
Created to be used with datasets made up of one rotational group covering four 
years (within a given release). 
They are built with the intent of making sure that this sub-sample is 
representative of the longitudinal population of the year in which the 
rotational group had been surveyed for the first time. 
RB064 is reported only during the last year of a rotational group covering four 
years. It is constant with respect to the year of observation, but varies across 
individuals. 
Since both weights are built based on single rotational groups, they can be used 
to calculate weights for a larger, cumulative sample. 

RB060 can be simply rescaled. The same goes for RB064, but in this case, one 
must restrict the merged sample to rotational groups that cover 4 years, which 
leads to loss of data. 
Also, RB064 makes sure that the sample is representative with respect to the 
longitudinal population of the year in which the rotational group was first 
surveyed. 
This means that the final result becomes something resembling a "moving sample", 
a set of sub-samples representative of different longitudinal populations. 
In practice, even though RB064 and RB060 take on very different values in some 
cases, on average, the difference is not much.

More information on the rescaling of rb060 and rb064 can be found in the GESIS 
documentation (Marwin Borst & Heike Wirth, EU-SILC Tools: eusilcpanel_2020 
First computational steps towards a cumulative sample based on the EU-SILC 
longitudinal datasets - update. GESIS Papers 2022|10)
*/

/*
DP: We decided to use Individual Cross-sectional Weight rescaled weight, RB060, 
for the initial populations. As can be seen below the popuatlion numbers closely
align with the totals of the resclaed RB060 but not with the rescaled RB062. 
For the regression estimates ==> either RB060 or RB062 or RB064 can be used, or 
no weights at all. 
*/

/* 
Weights available in the original cross-sectional EU-SILC data: 

- RB050: 	Personal cross-sectional weight (from individual roster)
			==> all current household members (of any age)
- DB090:    Household cross-sectional weight 
			==> the final estimation weights. Only the households that are 
			accepted into the database (DB135 = 1) have a cross-sectional 
			weight; the others are assigned a weight of 0. 
			
The calibration is done taking all rotational groups together. [...] (Eurostat 
(2023): Methodological Guidelines and Description of EU-SILC Target Variables. 
2022 operation (Version 7), p. 108).

Weights available in the original longitudinal EU-SILC data: 

- RB060:	 Personal base weight
- RB062:	 Longitudinal weight (two-year duration)
- RB063:	 Longitudinal weight (three-year duration)
- RB064:	 Longitudinal weight (four-year duration)
- DB095:	 Household longitudinal weight
*/ 

* EUROMOD weight based on DB090, sums up to the population of HU, see below: 
/*	

*/

/* 
RB060 - Individual Cross-sectional Weight 

The RB060 weight is referred to as the "modified base-weight" in EU-SILC. It is 
designed to ensure that observations are representative of the sample for a 
specific year and country. 

1/ In the first year of observation, RB060 is equivalent to the design weight. 
This design weight is calibrated and adjusted for non-response rates.
2/ In the following years, RB060 is adjusted based on non-response rates in the 
subsequent waves of the survey. This ensures that the weight reflects the 
participation of individuals over time.
3/ Rescaling Process: When combining multiple waves or rotational groups 
(which cover multiple years), you need to rescale RB060 by multiplying it by a 
scaling factor (rscale) that accounts for the relative size of each rotational 
group compared to the total sample. This helps maintain proportionality across t
he cumulative dataset.

The steps for rescaling RB060:
1. Sort data by rotation group and year 
2. Calculate the sum of RB060 for each rotation group within each year
3. Calculate the total RB060 for each year 
4. Rescale the RB060 weights

This scaling ensures that each rotation group contributes appropriately to the 
overall sample, and helps prevent over-representation or under-representation of
specific groups.

DB075 - Rotation Group  
"This variable must be filled only for the countries using a rotational design.
Rotational design: Refers to any sample selection which is based on a fixed 
number of sub-samples, called replications, each one representative of the 
target population at the time of their selection. 
Each year, one sub-sample rotates out and a new one is drawn as a substitute. 
In the case of a rotational design based on four replications with a rotation of
one replication per year, one of the replications must be dropped immediately 
after the first year, the second must be retained for 2 years, the third for 3 
years, and the fourth for 4 years. 
From the second year onwards, at the start of each new year one replication must 
be introduced and retained for 4 years.
Rotation group: Each replication is called a rotational group and the 
information on the group to which the household belongs is especially useful for
controlling the implementation of the sample over time. 
Regarding the numbering of the rotation groups over time, it is recommended that 
each rotation group keeps the same number throughout the period of the survey." 
[...] (Eurostat (2023): Methodological Guidelines and Description of EU-SILC 
Target Variables. 2022 operation (Version 7), p. 105).
*/

* Rescaling RB060
order stm db075 rb060, last
sort stm db075

bys stm db075: egen total_group_rb060 = total(rb060)
bys stm: egen total_rb060 = total(rb060)

cap drop rscale
gen rscale = total_group_rb060/total_rb060
// FI adaptation (2026-07-03, tiinasav): PL had a data bug in 2011 where two
// rotation groups shared db075==2, requiring the fix below. FI data has been
// checked: no duplicate group IDs in any year. The commented line is kept only
// as a reference. Large groups in 2018-2020 (~40%) are new GESIS cohorts, not bugs.
//replace rscale  = rscale/2 if stm == 2011 & db075 == 2  // PL-specific fix, not needed for FI

tab rscale 

bys stm db075: sum rscale 

gen dimxwt = rb060 * rscale 
lab var dimxwt ///
	"DEMOGRAPHIC : Individual Cross-sectional Weight based on rb060, rescaled"	

* FI adaptation (2026-07-08, tiinasav): save RB060 distribution before and
* after rescaling by year for panel_summary HTML (see 02B_panel_summary_FI.do)
* instead of listing to console; replaces two stale hardcoded console-output
* comments (rb060 before rescale here, and a separate one further up for the
* pre-rescale distribution, both removed).
preserve
    collapse (sum) rb060_total_before_rescale = rb060 ///
             (sum) dimxwt_total_after_rescale  = dimxwt, by(stm)
    capture quietly save "${dir_data}/diag_weights_by_year.dta", replace
    if _rc != 0 {
    	shell rm "${dir_data}/diag_weights_by_year.dta"
    	quietly save "${dir_data}/diag_weights_by_year.dta", replace
    }
restore

* Household Cross-sectional Weight	
/*
Cross-sectional household weight created by combining individual rescaled 
cross-sectional weights 
*/
gen one = 1 
bysort stm idhh: egen hhsize = total(one)

cap drop dhhwt
bysort stm idhh: egen dhhwt = total(dimxwt)
replace dhhwt = dhhwt/hhsize
lab var dhhwt "DEMOGRAPHIC : Household Cross-sectional Weight based on rb060"

* FI adaptation (2026-07-08, tiinasav): dhhwt summed by year is mathematically
* identical to dimxwt summed by year (dhhwt = household-level average of
* dimxwt, replicated to every household member; summing back over persons
* returns the same household total) — already shown as dimxwt_total_after_rescale
* in Table 7, so no separate diagnostic file/table is needed here.

* Cross-sectional Grossing Up Weight
gen dwt = dimxwt 
lab var dwt "DEMOGRAPHIC : Grossing-up Weight"

* Individual Longitudinal Weight RB064
/*
The GESIS documentation paper suggests how to rescale RB064 
(four-year duration weight) : 
The same rescaling logic applies to RB064 with a minor tweak: RB064 is
reported only in the last year of panel covering four years. So, the first step 
is to copy RB064 to all years of all rotational groups that come with RB064. 
Second, analysts should drop all observations with RB064s missing to make sure 
that only rotational groups covering four years are in the sample.

Since we estimate models with one lag max I tried to use RB062 
(two-year duration weight) instead of RB064
*/
count if rb062 < . 

* Copy rb062 to all years of the rotational group
cap drop rb062_imputed
bys idperson db075 (stm): gen rb062_imputed  = rb062[_N] if missing(rb062)
replace rb062_imputed = rb062 if !missing(rb062) & missing(rb062_imputed)

* Compute rescaling factor 
cap drop total_rb062_group total_rb062
bys stm db075: egen total_rb062_group = total(rb062_imputed)
bys stm: egen total_rb062 = total(rb062_imputed)

cap drop rscale 
gen rscale = total_rb062_group / total_rb062
fre rscale 

* Rescale as in rb060
cap drop dimlwt
gen dimlwt = rb062_imputed *rscale  

lab var dimlwt "DEMOGRAPHIC : Individual Longitudinal Weight  based on rb062"	

* FI adaptation (2026-07-08, tiinasav): save dimlwt distribution by year for
* panel_summary HTML (Table 7) instead of listing to console.
preserve
    collapse (sum) dimlwt_total = dimlwt, by(stm)
    capture quietly save "${dir_data}/diag_weights_longitudinal_by_year.dta", replace
    if _rc != 0 {
    	shell rm "${dir_data}/diag_weights_longitudinal_by_year.dta"
    	quietly save "${dir_data}/diag_weights_longitudinal_by_year.dta", replace
    }
restore

* Using the rescaled longitudinal weight did not work => use the rescaled
* base weight (dwt = dimxwt, set above).


/*************************** CONSISTENCY CHECKS *******************************/
* Economic activity 
tab les_c3 les_c4 
tab dag if les_c3 == 2 
count if les_c3 == . 
count if les_c4 == . 

tab les_c3 ded
tab les_c4 ded

tab les_c3 der
tab les_c4 der

tab les_c3 non_student 
tab les_c4 non_student 

tab ded der 
tab ded non_student 

sum lhw if les_c3 == 1
sum lhw if les_c3 != 1
sum lhw if les_c4 == 1
sum lhw if les_c4 != 1

tab les_c3 dlltsd
tab les_c4 dlltsd

tab les_c3 dlrtrd
tab les_c4 dlrtrd

tab les_c3 sedex
tab les_c4 sedex

tab les_c3 unemp 
tab les_c4 unemp 

sum obs_earnings_hourly if les_c3 == 1 
sum obs_earnings_hourly if les_c3 != 1
sum obs_earnings_hourly if les_c4 == 1 
sum obs_earnings_hourly if les_c4 != 1

sum yplgrs_dv if les_c3 == 1 
sum yplgrs_dv if les_c3 != 1

* Partnership 
tab dun dcpst

gen temp_idp_pop = (idpartner> -9)

tab dun temp_idp_pop 
tab dcpst temp_idp_pop 

* Fertility 


* Education 
tab ded deh_c3
tab ded deh_c4 

tab deh_c3 deh_c4


/******************** WELLBEING AND FINANCIAL DISTRESS ************************/
// FI adaptation (2026-10-15, tiinasav): new section, no equivalent in the PL
// original. Builds the inputs for the life satisfaction (DLS1/DLS2), financial
// distress (FD) and H1 transition models ported from the UK SimPaths
// wellbeing module (simpaths/SimPaths, 13_reg_health_wellbeing.do,
// 11_reg_financial_distress.do and variable_update.do lines 1250-1345).
// Placed here, before the "keep relevant waves" cut, so the diagnostics below
// cover every panel year 2005-2024; the estimation sample itself still starts
// at $first_sim_year - 1 like every other variable.
//
// Variables created (all person-level; household items are copied to every
// household member):
//   dls                - life satisfaction 0-10 (PW010). Asked only of the
//                        selected respondent (px040 == 2) and only from 2021
//                        (EU-SILC regulation 2019/1700). Not imputed: the UK
//                        version imputes missing values, FI leaves them
//                        missing so non-selected respondents drop out.
//   financial_distress - 1 if the household makes ends meet "with great
//                        difficulty" or "with difficulty" (HS120 1-2). The UK
//                        version is personal (UKHLS finnow 4-5); HS120 is a
//                        household-level item, so every member gets the
//                        household's value.
//   econ_realequivinc  - real equivalised household disposable income,
//                        HY020 / HX050 deflated with the CPI of the income
//                        reference year, stm - 1 (EU-SILC income refers to
//                        the previous calendar year; same lag yplgrs_annual
//                        uses above). Annual, EUR, 2015 prices. Missing in
//                        the first data year, which has no cpi_(stm-1). Winsorised at the pooled 0.1th/99.9th
//                        percentiles as in the UK version.
//   log_income         - ln(econ_realequivinc), missing for non-positive
//                        income.
//   econ_poverty       - 1 if econ_realequivinc is below $pov_line_share times
//                        the dwt-weighted median of the same wave.
//   econ_benefits      - 1 if the household receives social assistance
//                        (HY060G > 0) or housing allowance (HY070G > 0). The UK
//                        version is "any means-tested benefit"; this is the FI
//                        stand-in and still needs the user's confirmation
//                        before it enters the FD model.
//   lhw_c5             - weekly hours band 0/10/20/30/40, UK cut-offs.
//
// The panel transitions (exp_emp, exp_poverty, exp_incchange) are built in
// the estimation scripts, not here, as in the UK version - they are only
// computed below inside preserve/restore for the Table 29 diagnostic.

local missing_globals ""
if "${pov_line_share}" == "" local missing_globals "`missing_globals' pov_line_share"
if `"`missing_globals'"' != "" {
    display as error "02_create_variables_FI.do (WELLBEING section): missing global(s):`missing_globals' - define them in 00A_master_conditions_FI.do."
    exit 198
}

foreach v in pw010 px040 hs120 hy020 hx050 hy060g hy070g hh021 {
    capture confirm variable `v'
    if _rc != 0 {
        display as error "02_create_variables_FI.do (WELLBEING section): raw EU-SILC variable `v' not found in the pooled data - check that 01_prepare_pooled_data_FI.do still carries it."
        exit 111
    }
}

xtset idperson swv
sort idperson swv

* Life satisfaction (PW010)
gen dls = pw010 if pw010 >= 0 & pw010 <= 10
lab var dls "WELLBEING: Life satisfaction 0-10 (PW010, selected respondent only)"

* Financial distress (HS120)
gen financial_distress = .
replace financial_distress = 1 if hs120 == 1 | hs120 == 2
replace financial_distress = 0 if hs120 >= 3 & hs120 <= 6
// HS120 codes outside 1-6 (EU-SILC negative flag codes) stay missing
lab var financial_distress "WELLBEING: Household makes ends meet with (great) difficulty (HS120 1-2)"

* Real equivalised household disposable income
// FI adaptation (2026-10-19, tiinasav): deflated with the income reference
// year's CPI (stm - 1), not the survey year's. The first version used the
// same-year CPI, which in 2022 (7% inflation) made 64% of persons look like
// their real income fell (02B Table 28). The PL original's own ypnb/ydisp
// aggregates have the same same-year timing (see CHANGES_TO_CODE.md); this
// fix only covers the new wellbeing income variable.
gen temp_cpi_lag = .
forvalues yr = $first_data_year/$last_data_year {
    local yr_lag = `yr' - 1
    if "${cpi_`yr_lag'}" != "" replace temp_cpi_lag = ${cpi_`yr_lag'} if stm == `yr'
}
gen temp_equivinc = (hy020 / hx050) / (temp_cpi_lag/100) if hx050 > 0 & hy020 < . & temp_cpi_lag < .
drop temp_cpi_lag
_pctile temp_equivinc, p(0.1 99.9)
local wlo = r(r1)
local whi = r(r2)
replace temp_equivinc = `wlo' if temp_equivinc < `wlo' & temp_equivinc < .
replace temp_equivinc = `whi' if temp_equivinc > `whi' & temp_equivinc < .
gen econ_realequivinc = temp_equivinc
lab var econ_realequivinc "WELLBEING: Real equivalised household disposable income (HY020/HX050, 2015 EUR, annual)"
drop temp_equivinc

gen log_income = ln(econ_realequivinc) if econ_realequivinc > 0
lab var log_income "WELLBEING: Log of real equivalised household disposable income"

* At-risk-of-poverty flag, dwt-weighted wave median
gen econ_poverty = .
levelsof swv, local(pov_years)
foreach y of local pov_years {
    capture quietly _pctile econ_realequivinc [aw=dwt] if swv == `y' & econ_realequivinc < ., p(50)
    if _rc == 0 & r(r1) < . {
        local pov_line = ${pov_line_share} * r(r1)
        quietly replace econ_poverty = (econ_realequivinc < `pov_line') if swv == `y' & econ_realequivinc < .
    }
}
lab var econ_poverty "WELLBEING: At risk of poverty (equivalised income < pov_line_share x weighted median)"

* Means-tested benefit receipt (FI stand-in)
gen econ_benefits = .
replace econ_benefits = 0 if hy060g < . & hy070g < .
replace econ_benefits = 1 if (hy060g > 0 & hy060g < .) | (hy070g > 0 & hy070g < .)
lab var econ_benefits "WELLBEING: Household receives social assistance or housing allowance (HY060G/HY070G > 0)"

* Weekly hours bands, UK variable_update.do cut-offs
gen lhw_c5 = .
replace lhw_c5 = 0  if lhw >= 0  & lhw <= 5
replace lhw_c5 = 10 if lhw >= 6  & lhw <= 15
replace lhw_c5 = 20 if lhw >= 16 & lhw <= 25
replace lhw_c5 = 30 if lhw >= 26 & lhw <= 35
replace lhw_c5 = 40 if lhw >= 36 & lhw < .
lab var lhw_c5 "WELLBEING: Weekly hours band (0/10/20/30/40)"


/*********************** WELLBEING DIAGNOSTICS (02B) **************************/
// FI adaptation (2026-10-15, tiinasav): one wide row per wave for each of
// 02B_panel_summary_FI.do's Tables 26-31, plus Figures 22-25. Counts are
// unweighted person-year observations aged 16+ unless the variable name ends
// in _w (dwt-weighted).

* Table 26: life satisfaction
preserve
    keep if dag >= 16
    // FI adaptation (2026-10-16, tiinasav): "one" already exists here - the
    // WEIGHTS section creates it ("gen one = 1", for hhsize) and never drops
    // it - so "gen byte one" stopped 02 with r(110). Dropped first in each
    // block below, inside preserve, so the main data keeps its own copy.
    capture drop one
    gen byte one = 1
    gen byte sel = (px040 == 2)
    gen byte has_dls = (dls < .)
    gen byte has_dls_sel = (dls < . & px040 == 2)
    gen byte has_dls_lag = (dls < . & L.dls < .)
    forvalues c = 0/10 {
        gen byte d`c' = (dls == `c')
    }
    collapse (sum) n16 = one n_sel = sel n_dls = has_dls n_dls_sel = has_dls_sel ///
        n_dls_lag = has_dls_lag d0-d10 (mean) mean_dls = dls, by(swv)
    gen pct_dls = 100 * n_dls / n16
    gen pct_dls_sel = 100 * n_dls_sel / n_sel
    capture quietly save "${dir_data}/diag_dls_by_year.dta", replace
    if _rc != 0 {
        shell rm "${dir_data}/diag_dls_by_year.dta"
        quietly save "${dir_data}/diag_dls_by_year.dta", replace
    }
restore

* Table 27: financial distress, person level and household level
preserve
    keep if dag >= 16
    tempfile fd_w
    collapse (mean) fd_share_w = financial_distress [aw=dwt], by(swv)
    replace fd_share_w = 100 * fd_share_w
    save `fd_w'
restore
preserve
    keep if dag >= 16
    capture drop one // FI adaptation (2026-10-16, tiinasav): see Table 26
    gen byte one = 1
    forvalues c = 1/6 {
        gen byte h`c' = (hs120 == `c')
    }
    gen byte h_miss = !(hs120 >= 1 & hs120 <= 6)
    collapse (sum) n16 = one h1-h6 h_miss (mean) fd_share = financial_distress, by(swv)
    replace fd_share = 100 * fd_share
    merge 1:1 swv using `fd_w', nogenerate
    tempfile fd_pers
    save `fd_pers'
restore
preserve
    bysort swv idhh: keep if _n == 1
    capture drop one // FI adaptation (2026-10-16, tiinasav): see Table 26
    gen byte one = 1
    collapse (sum) n_hh = one (mean) fd_share_hh = financial_distress, by(swv)
    replace fd_share_hh = 100 * fd_share_hh
    merge 1:1 swv using `fd_pers', nogenerate
    capture quietly save "${dir_data}/diag_findist_by_year.dta", replace
    if _rc != 0 {
        shell rm "${dir_data}/diag_findist_by_year.dta"
        quietly save "${dir_data}/diag_findist_by_year.dta", replace
    }
restore

* Table 28: equivalised income and poverty
preserve
    tempfile inc_w
    collapse (p50) med_inc_w = econ_realequivinc (mean) pov_rate_w = econ_poverty [aw=dwt], by(swv)
    gen pov_line = ${pov_line_share} * med_inc_w
    replace pov_rate_w = 100 * pov_rate_w
    save `inc_w'
restore
preserve
    capture drop one // FI adaptation (2026-10-16, tiinasav): see Table 26
    gen byte one = 1
    gen byte has_inc = (econ_realequivinc < .)
    gen dlog = D.log_income
    gen byte has_dlog = (dlog < .)
    gen byte inc_down = (econ_realequivinc < L.econ_realequivinc) if econ_realequivinc < . & L.econ_realequivinc < .
    collapse (sum) n_all = one n_inc = has_inc n_dlog = has_dlog ///
        (mean) pov_rate = econ_poverty mean_dlog = dlog inc_down_share = inc_down ///
        (sd) sd_dlog = dlog, by(swv)
    replace pov_rate = 100 * pov_rate
    replace inc_down_share = 100 * inc_down_share
    merge 1:1 swv using `inc_w', nogenerate
    capture quietly save "${dir_data}/diag_income_poverty_by_year.dta", replace
    if _rc != 0 {
        shell rm "${dir_data}/diag_income_poverty_by_year.dta"
        quietly save "${dir_data}/diag_income_poverty_by_year.dta", replace
    }
restore

* Table 29: employment and poverty transitions (UK exp_emp / exp_poverty
* definitions). 2020 -> 2021 crosses the PL031 -> PL032 activity-status break.
preserve
    keep if dag >= 16
    gen exp_emp = .
    replace exp_emp = 11 if l1_les_c4 == 1 & les_c4 == 1
    replace exp_emp = 13 if l1_les_c4 == 1 & les_c4 == 3
    replace exp_emp = 31 if l1_les_c4 == 3 & les_c4 == 1
    replace exp_emp = 33 if l1_les_c4 == 3 & les_c4 == 3
    // FI adaptation (2026-10-19, tiinasav): employed <-> unemployed only (user
    // decision 2026-10-19, for the deck's transition figure; not a model
    // variable). Unemployed = les_c4 == 3 with a raw unemployed code (PL030 = 3,
    // PL031 = 5, PL032 = 2, or RB210 / RB211 = 2 when les_c3 came from the
    // register fallback). The disabled, domestic, military and other inactive
    // are left out.
    gen byte emp_u = .
    replace emp_u = 1 if les_c4 == 1
    replace emp_u = 2 if les_c4 == 3 & (pl030 == 3 | pl031 == 5 | pl032 == 2)
    replace emp_u = 2 if les_c4 == 3 & inlist(les_src, 5, 6) & (rb210 == 2 | rb211 == 2)
    gen exp_eu = .
    replace exp_eu = 11 if L.emp_u == 1 & emp_u == 1
    replace exp_eu = 12 if L.emp_u == 1 & emp_u == 2
    replace exp_eu = 21 if L.emp_u == 2 & emp_u == 1
    replace exp_eu = 22 if L.emp_u == 2 & emp_u == 2
    gen byte l1_les_src = L.les_src
    gen exp_poverty = .
    replace exp_poverty = 0 if econ_poverty == 0 & L.econ_poverty == 0
    replace exp_poverty = 1 if econ_poverty == 1 & L.econ_poverty == 0
    replace exp_poverty = 2 if econ_poverty == 0 & L.econ_poverty == 1
    replace exp_poverty = 3 if econ_poverty == 1 & L.econ_poverty == 1
    foreach c in 11 13 31 33 {
        gen byte e`c' = (exp_emp == `c')
    }
    forvalues c = 0/3 {
        gen byte p`c' = (exp_poverty == `c')
    }
    foreach c in 11 12 21 22 {
        gen byte u`c' = (exp_eu == `c')
    }
    gen byte has_emp = (exp_emp < .)
    gen byte has_eu = (exp_eu < .)
    gen byte has_pov = (exp_poverty < .)
    tempfile t29_rows
    save `t29_rows'
    collapse (sum) n_emp = has_emp e11 e13 e31 e33 n_eu = has_eu u11 u12 u21 u22 ///
        n_pov = has_pov p0-p3, by(swv)
    foreach c in 11 13 31 33 {
        gen pct_e`c' = 100 * e`c' / n_emp
    }
    foreach c in 11 12 21 22 {
        gen pct_u`c' = 100 * u`c' / n_eu
    }
    forvalues c = 0/3 {
        gen pct_p`c' = 100 * p`c' / n_pov
    }
    capture quietly save "${dir_data}/diag_exp_transitions_by_year.dta", replace
    if _rc != 0 {
        shell rm "${dir_data}/diag_exp_transitions_by_year.dta"
        quietly save "${dir_data}/diag_exp_transitions_by_year.dta", replace
    }
    // FI adaptation (2026-10-19, tiinasav): Table 29b - the same transitions
    // by the raw variable behind the status in t-1 and in t (les_src), to see
    // whether 2020 -> 2021 compares different source variables.
    use `t29_rows', clear
    keep if has_emp | has_eu
    collapse (sum) n_emp = has_emp e13 e31 n_eu = has_eu u12 u21, by(swv l1_les_src les_src)
    capture quietly save "${dir_data}/diag_exp_emp_by_src.dta", replace
    if _rc != 0 {
        shell rm "${dir_data}/diag_exp_emp_by_src.dta"
        quietly save "${dir_data}/diag_exp_emp_by_src.dta", replace
    }
restore

* Table 29b (continued): source variable of les_c3 and interview quarter
* (PB100) by year, persons aged 16+
// FI adaptation (2026-10-19, tiinasav): a shift in the interview quarter
// between years changes what "current status" captures (e.g. COVID lay-offs
// in spring 2020 and 2021).
preserve
    keep if dag >= 16
    forvalues s = 1/7 {
        gen byte s`s' = (les_src == `s')
    }
    gen byte s_miss = (les_src == .)
    forvalues q = 1/4 {
        gen byte q`q' = (pb100 == `q')
    }
    gen byte q_miss = !inrange(pb100, 1, 4)
    collapse (sum) s1-s7 s_miss q1-q4 q_miss, by(swv)
    capture quietly save "${dir_data}/diag_les_src_by_year.dta", replace
    if _rc != 0 {
        shell rm "${dir_data}/diag_les_src_by_year.dta"
        quietly save "${dir_data}/diag_les_src_by_year.dta", replace
    }
restore

* Table 30: tenure (HH021) and dhh_owned, before and after the 2026-10-15
* change (see HOME OWNERSHIP section above)
preserve
    capture drop one // FI adaptation (2026-10-16, tiinasav): see Table 26
    gen byte one = 1
    forvalues c = 1/5 {
        gen byte t`c' = (hh021 == `c')
    }
    gen byte t_miss = !(hh021 >= 1 & hh021 <= 5)
    gen byte owned_old = (hh021 == 1 | hh021 == 2)
    gen byte owned_miss = (dhh_owned >= .)
    collapse (sum) n_all = one t1-t5 t_miss owned_miss ///
        (mean) owned_new = dhh_owned owned_old, by(swv)
    replace owned_new = 100 * owned_new
    replace owned_old = 100 * owned_old
    capture quietly save "${dir_data}/diag_dhh_owned_by_year.dta", replace
    if _rc != 0 {
        shell rm "${dir_data}/diag_dhh_owned_by_year.dta"
        quietly save "${dir_data}/diag_dhh_owned_by_year.dta", replace
    }
restore

* Table 31: benefit receipt and weekly hours bands
preserve
    keep if dag >= 16
    capture drop one // FI adaptation (2026-10-16, tiinasav): see Table 26
    gen byte one = 1
    gen byte sa = (hy060g > 0 & hy060g < .)
    gen byte ha = (hy070g > 0 & hy070g < .)
    gen byte emp = (les_c4 == 1)
    foreach c in 0 10 20 30 40 {
        gen byte l`c' = (lhw_c5 == `c' & les_c4 == 1)
    }
    gen byte l_miss = (lhw_c5 >= . & les_c4 == 1)
    collapse (sum) n16 = one n_emp = emp l0 l10 l20 l30 l40 l_miss ///
        (mean) sa_share = sa ha_share = ha ben_share = econ_benefits, by(swv)
    foreach v in sa_share ha_share ben_share {
        replace `v' = 100 * `v'
    }
    foreach c in 0 10 20 30 40 {
        gen pct_l`c' = 100 * l`c' / n_emp
    }
    capture quietly save "${dir_data}/diag_benefits_lhw_by_year.dta", replace
    if _rc != 0 {
        shell rm "${dir_data}/diag_benefits_lhw_by_year.dta"
        quietly save "${dir_data}/diag_benefits_lhw_by_year.dta", replace
    }
restore

* Figure 22: life satisfaction distribution by year (16+, PW010 answered)
preserve
    keep if dag >= 16 & dls < .
    graph bar (percent), over(dls) by(swv, rows(1) note("")) ///
        bar(1, color(navy%70)) ytitle("% of respondents") graphregion(color(white)) ///
        name(g_wb_dls, replace)
    graph export "$dir_graphs/02_wb_dls_dist.png", name(g_wb_dls) replace
    graph drop _all
restore

* Figure 23: poverty rate and financial distress share by year
preserve
    use "${dir_data}/diag_income_poverty_by_year.dta", clear
    merge 1:1 swv using "${dir_data}/diag_findist_by_year.dta", nogenerate keepusing(fd_share_w)
    twoway (connected pov_rate_w swv, color(maroon)) ///
           (connected fd_share_w swv, color(navy)), ///
        legend(order(1 "At risk of poverty (dwt)" 2 "Financial distress, HS120 1-2 (dwt)") rows(1)) ///
        ytitle("%") xtitle("Survey year") graphregion(color(white)) ///
        name(g_wb_pov, replace)
    graph export "$dir_graphs/02_wb_poverty_distress.png", name(g_wb_pov) replace
    graph drop _all
restore

* Figure 24: employment transitions by year, 2020/2021 break marked
preserve
    use "${dir_data}/diag_exp_transitions_by_year.dta", clear
    twoway (connected pct_e13 swv, color(maroon)) ///
           (connected pct_e31 swv, color(forest_green)) ///
           (connected pct_e33 swv, color(navy)), ///
        xline(2020.5, lpattern(dash) lcolor(gs8)) ///
        legend(order(1 "Employed to not employed" 2 "Not employed to employed" 3 "Not employed both years") rows(1)) ///
        ytitle("% of persons with both years observed") xtitle("Survey year (t)") ///
        note("Dashed line: PL031 to PL032 activity-status change (2021).") ///
        graphregion(color(white)) name(g_wb_emp, replace)
    graph export "$dir_graphs/02_wb_emp_transitions.png", name(g_wb_emp) replace
    graph drop _all
restore

* Figure 25: home ownership share by year, old vs new dhh_owned
preserve
    use "${dir_data}/diag_dhh_owned_by_year.dta", clear
    twoway (connected owned_old swv, color(gs10) lpattern(dash)) ///
           (connected owned_new swv, color(navy)), ///
        legend(order(1 "Old: 0 when HH021 missing" 2 "New: missing when HH021 missing") rows(1)) ///
        ytitle("% of persons in owner-occupied housing") xtitle("Survey year") ///
        graphregion(color(white)) name(g_wb_own, replace)
    graph export "$dir_graphs/02_wb_dhh_owned.png", name(g_wb_own) replace
    graph drop _all
restore


/*************************** KEEP RELEVANT WAVES ******************************/
/*
Initial populations: longitudinal SILC for $first_sim_year-$last_sim_year
Estimation sample: longitudinal SILC from ($first_sim_year-1) onward
 (income from prior year back to ($first_sim_year-2))
*/
* FI adaptation (2026-07-29, tiinasav): PL's original hardcodes "keep if
* swv >= 2010" (2010 = PL's own first_sim_year - 1). PL has no separate
* data-window/simulation-window distinction anywhere in this section - its
* whole 02-05 pipeline is scoped to simulation-relevant years only, one
* year before first_sim_year onward. Briefly changed (2026-07-30) to key
* off $first_data_year instead, on the theory that this section should
* keep the full constructed-data window and let 04/05 slice down to the
* simulation window - reverted the same day after confirming PL's own
* 02_create_variables_PL.do never made that distinction here either (see
* CHANGES_TO_CODE.md for the full back-and-forth). $first_sim_year - 1 was
* already correctly parametrised against FI's own global before that
* detour - not hardcoded PL leftovers - so this is a straight revert, not
* a fresh change.
local _keep_from = $first_sim_year - 1
keep if swv >= `_keep_from'

* FI adaptation (2026-09-07, tiinasav): added at the user's request - 02's
* own true final household/person counts by year, post-cutoff (the number
* that actually reaches 03 as its INPUT). Needed because index_FI.do's
* "Dataset size by pipeline stage" table previously showed 02's row from
* diag_country_totals.dta (MasterR/MasterH - the RAW, unfiltered panel,
* all years) - a real but different reference point than 02's own
* processed output, which confused an input/output comparison across
* stages. Same collapse pattern as 03_create_benefit_units_FI.do's own
* diag_bu_summary_by_year.dta (one row per household via hh_head, total
* person-year rows via "one"), wrapped in preserve/restore so it doesn't
* disturb the main data flow.
preserve
	bysort swv idhh: gen byte hh_head = (_n == 1)
	// FI adaptation (2026-10-02, tiinasav): "one" already exists here - the
	// WEIGHTS section above creates it ("gen one = 1", for hhsize) and never
	// drops it - so "gen byte one" stopped 02 with r(110). Dropped first,
	// inside preserve, so the main data keeps its own copy.
	capture drop one
	gen byte one = 1
	tempfile t_rowlevel02
	save `t_rowlevel02'

	collapse (sum) n_persons = one, by(swv)
	tempfile t_persons02
	save `t_persons02'

	use `t_rowlevel02', clear
	keep if hh_head == 1
	collapse (count) n_households = idhh, by(swv)
	merge 1:1 swv using `t_persons02', nogen

	capture quietly save "$dir_data/diag_02_final_panel_by_year.dta", replace
	if _rc != 0 {
		shell rm "$dir_data/diag_02_final_panel_by_year.dta"
		quietly save "$dir_data/diag_02_final_panel_by_year.dta", replace
	}
restore

capture quietly save "$dir_data/02_pre_drop.dta", replace
if _rc != 0 {
	shell rm "${dir_data}/02_pre_drop.dta"   // FI adaptation (2026-07-01, tiinasav): delete before save because FUSE marks file read-only after merge using
	quietly save "$dir_data/02_pre_drop.dta", replace
}


/**************************** SENSE CHECK PLOTS *******************************/

//do "$dir_do/02_01_checks"

graph drop _all 


/*********************** CREATE ASSUMPTION DESCRIPTIVES  **********************/

* FI adaptation (2026-07-27, tiinasav): consolidates the assumption/
* consistency flags below - previously written ONLY to
* flag_descriptives.xlsx, never surfaced in the HTML report - into one
* HTML-renderable table (Table 19, panel_summary_FI.html). Covers
* retirement, hours-of-work, disability, unemployment, wage imputation and
* (for completeness/cross-check) health/education, all identified gaps in
* the report's coverage. n_total mirrors what `tab flag_X if cond` itself
* uses as its percentage base (non-missing flag values within the sample
* condition), not a blanket count of the condition alone - some flags
* (e.g. flag_retire_absorb) are only ever defined (non-missing) for a
* narrower sub-condition than the "if" filter used here.
*
* Excludes two rows present in the Excel version (further below: "Age
* imputed using deductive logic" / "regression model", tabulating
* flag_deh_imp_mono/flag_deh_imp_reg) - a labelling bug inherited in this
* section: those are the EDUCATION flags (already included below, rows 16
* and 17, under their correct label) mislabelled as "Age" - there is no
* separate age-specific flag by that name. The Excel file itself is left
* unchanged (out of scope here) - see CHANGES_TO_CODE.md.
local nflags = 21

local flagvar1  "flag_dhe_imp"
local cond1     "dag >= 16"
local desc1     "Health status imputed (gologit2)"
local samp1     "16+"

local flagvar2  "flag_dhesp_imp"
local cond2     "dag >= 16 & idpartner > 0"
local desc2     "Partner's health status imputed"
local samp2     "16+, has partner"

local flagvar3  "flag_no_retire_young"
local cond3     "dag >= 16 & dag < 50"
local desc3     "Reports being retired too young"
local samp3     "16-49"

local flagvar4  "flag_retire_absorb"
local cond4     "dag >= 50"
local desc4     "Forced to remain retired (absorbing-state assumption)"
local samp4     "50+"

local flagvar5  "flag_retire_force"
local cond5     "dag >= 75"
local desc5     "Forced into retirement (age threshold)"
local samp5     "75+"

local flagvar6  "flag_impose_zero_hours_ne"
local cond6     "dag >= 16 & dag < 75"
local desc6     "Hours reset to 0: reports not-employed"
local samp6     "16-75"

local flagvar7  "flag_impose_zero_hours_retire"
local cond7     "dag >= 16 & dag < 75"
local desc7     "Hours reset to 0: reports retired"
local samp7     "16-75"

local flagvar8  "flag_impose_zero_hours_student"
local cond8     "dag >= 16 & dag < 75"
local desc8     "Hours reset to 0: reports student"
local samp8     "16-75"

local flagvar9  "flag_not_work_hours"
local cond9     "dag >= 16 & dag < 75"
local desc9     "Activity status reset to not-employed: reports 0 hours"
local samp9     "16-75"

local flagvar10 "flag_missing_act_hours"
local cond10    "dag >= 16 & dag < 75"
local desc10    "Activity status set to employed: missing status but reports hours"
local samp10    "16-75"

local flagvar11 "flag_missing_hours_act_adj"
local cond11    "dag >= 16 & dag < 75"
local desc11    "Hours imputed from adjacent panel wave"
local samp11    "16-75"

local flagvar12 "flag_missing_hours_act_imp"
local cond12    "dag >= 16 & dag < 75"
local desc12    "Hours imputed via hot-deck"
local samp12    "16-75"

local flagvar13 "flag_disabled_to_retire"
local cond13    "dag >= 50"
local desc13    "Disability status overridden to 0 due to retirement"
local samp13    "50+"

local flagvar14 "flag_unemp_to_retire"
local cond14    "dag >= 50"
local desc14    "Unemployed status overridden to 0 due to retirement"
local samp14    "50+"

local flagvar15 "flag_old_mother"
local cond15    "dag >= 50 & dgn == 0"
local desc15    "Reports a new birth above the max fertile age"
local samp15    "Females, 50+"

local flagvar16 "flag_deh_imp_reg"
local cond16    "dag >= 16 & ded == 0"
local desc16    "Education imputed via gologit2 (regression)"
local samp16    "16+, not in initial education"

local flagvar17 "flag_deh_imp_mono"
local cond17    "dag >= 16 & ded == 0"
local desc17    "Education imputed via deductive logic (own panel history)"
local samp17    "16+, not in initial education"

local flagvar18 "flag_dehsp_imp_reg"
local cond18    "dag >= 16 & idpartner != . & idpartner != -9"
local desc18    "Partner's education imputed via regression"
local samp18    "16+, has partner"

local flagvar19 "flag_dehsp_imp_mono"
local cond19    "dag >= 16 & idpartner != . & idpartner != -9"
local desc19    "Partner's education imputed via deductive logic"
local samp19    "16+, has partner"

local flagvar20 "flag_wage_imp_panel"
local cond20    "les_c3 == 1"
local desc20    "Wage imputed from adjacent panel wave + uprating"
local samp20    "Employed"

local flagvar21 "flag_wage_hotdeck"
local cond21    "les_c3 == 1"
local desc21    "Wage imputed via hot-deck"
local samp21    "Employed"

forvalues i = 1/`nflags' {
	quietly count if (`cond`i'') & !missing(`flagvar`i'')
	local ntot_`i' = r(N)
	quietly count if `flagvar`i'' == 1 & (`cond`i'')
	local nflag_`i' = r(N)
}

preserve
	clear
	set obs `nflags'
	gen str90 flag_label   = ""
	gen str100 flag_desc   = ""
	gen str40  sample_desc = ""
	gen long n_flag  = .
	gen long n_total = .

	forvalues i = 1/`nflags' {
		replace flag_label  = "`flagvar`i''" in `i'
		replace flag_desc   = "`desc`i''"    in `i'
		replace sample_desc = "`samp`i''"    in `i'
		replace n_flag       = `nflag_`i'' in `i'
		replace n_total      = `ntot_`i''  in `i'
	}
	gen double pct_flag = n_flag / n_total * 100
	capture quietly save "${dir_data}/diag_assumption_flags.dta", replace
	if _rc != 0 {
		shell rm "${dir_data}/diag_assumption_flags.dta"
		quietly save "${dir_data}/diag_assumption_flags.dta", replace
	}
restore

* Health imputation
tab flag_dhe_imp if dag >= 16, matcell(freq) matrow(names)

scalar total = r(N)

matrix percent = (freq/total)*100

putexcel set "$dir_work/flag_descriptives", sheet("${country}") replace
putexcel B1 = ("Count") C1 = ("Percent") D1 = ("Sample")
putexcel A2 = ("Health imputed using generalized ordered logit")
putexcel A3 = matrix(names) B3 = matrix(freq) C3 = matrix(percent) 
putexcel D3 = ("16+")

* Health imputation partner 
tab flag_dhesp_imp if dag >= 16 & idpartner > 0, matcell(freq) matrow(names)

scalar total = r(N)

matrix percent = (freq/total)*100

putexcel set "$dir_work/flag_descriptives", sheet("${country}") modify
putexcel A5 = ("Partner's health imputed")
putexcel A6 = matrix(names) B6 = matrix(freq) C6 = matrix(percent) 
putexcel D6 = ("16+, has a partner")

* Report retiring too young  
tab flag_no_retire_young if dag >= 16 & dag < 50, matcell(freq) matrow(names)

scalar total = r(N)

matrix percent = (freq/total)*100

putexcel set "$dir_work/flag_descriptives", sheet("${country}") modify
putexcel A8 = ("Report being retired too young")
putexcel A9 = matrix(names) B9 = matrix(freq) C9 = matrix(percent) 
putexcel D9 = ("16-49")

* Forced to remain retired 
tab flag_retire_absorb if dag >= 50, matcell(freq) matrow(names)

scalar total = r(N)

matrix percent = (freq/total)*100

putexcel set "$dir_work/flag_descriptives", sheet("${country}") modify
putexcel A11 = ("Forced to remain retired")
putexcel A12 = matrix(names) B12 = matrix(freq) C12 = matrix(percent) 
putexcel D12 = ("50+")

* Force into retirement 
tab flag_retire_force if dag >= 75, matcell(freq) matrow(names)

scalar total = r(N)

matrix percent = (freq/total)*100

putexcel set "$dir_work/flag_descriptives", sheet("${country}") modify
putexcel A15 = ("Forced into retirement")
putexcel A16 = matrix(names) B16 = matrix(freq) C16 = matrix(percent) 
putexcel D16 = ("75+")

*  Replaced > 0 hours of work with 0 as report not-employed
tab flag_impose_zero_hours_ne if dag >= 16 & dag < 75, matcell(freq) ///
	matrow(names)

scalar total = r(N)

matrix percent = (freq/total)*100

putexcel set "$dir_work/flag_descriptives", sheet("${country}") modify
putexcel A18 = ("Replaced >0 hours of work with 0 as report not-employed")
putexcel A19 = matrix(names) B19 = matrix(freq) C19 = matrix(percent) 
putexcel D19 = ("16-75")

*  Replaced > 0 hours of work with 0 as report retired
tab flag_impose_zero_hours_retire if dag >= 16 & dag < 75, matcell(freq) ///
	matrow(names)

scalar total = r(N)

matrix percent = (freq/total)*100

putexcel set "$dir_work/flag_descriptives", sheet("${country}") modify
putexcel A21 = ("Replaced >0 hours of work with 0 as report retired")
putexcel A22 = matrix(names) B22 = matrix(freq) C22 = matrix(percent) 
putexcel D22 = ("16-75")

*  Replaced > 0 hours of work with 0 as report student
tab flag_impose_zero_hours_student if dag >= 16 & dag < 75, matcell(freq) ///
	matrow(names)

scalar total = r(N)

matrix percent = (freq/total)*100

putexcel set "$dir_work/flag_descriptives", sheet("${country}") modify
putexcel A24 = ("Replaced >0 hours of work with 0 as report student")
putexcel A25 = matrix(names) B25 = matrix(freq) C25 = matrix(percent) 
putexcel D25 = ("16-75")

* Replaced activity status as report 0 hours
tab flag_not_work_hours if dag >= 16 & dag < 75, matcell(freq) matrow(names)

scalar total = r(N)

matrix percent = (freq/total)*100

putexcel set "$dir_work/flag_descriptives", sheet("${country}") modify
putexcel A27 = ("Replaced activity status as report 0 hours")
putexcel A28 = matrix(names) B28 = matrix(freq) C28 = matrix(percent) 
putexcel D28 = ("16-75")

* Replaced activity status from missing to working as report >0 hours
tab flag_missing_act_hours if dag >= 16 & dag < 75, matcell(freq) matrow(names)

scalar total = r(N)

matrix percent = (freq/total)*100

putexcel set "$dir_work/flag_descriptives", sheet("${country}") modify
putexcel A30 = ///
	("Replaced activity status from missing to working as report >0 hours")
putexcel A31 = matrix(names) B31 = matrix(freq) C31 = matrix(percent) 
putexcel D31 = ("16-75")

* Replaced missing hours with >0 amount using adjacent cells as report working
tab flag_missing_hours_act_adj if dag >= 16 & dag < 75, matcell(freq) ///
	matrow(names)

scalar total = r(N)

matrix percent = (freq/total)*100

putexcel set "$dir_work/flag_descriptives", sheet("${country}") modify
putexcel A33 = ///
("Replaced missing hours with >0 amount using adjacent cells as report working")
putexcel A34 = matrix(names) B34 = matrix(freq) C34 = matrix(percent) 
putexcel D34 = ("16-75")

* Replaced hours from missing to >0 amount using hot deck imputation
tab flag_missing_hours_act_imp if dag >= 16 & dag < 75, matcell(freq) ///
	matrow(names)

scalar total = r(N)

matrix percent = (freq/total)*100

putexcel set "$dir_work/flag_descriptives", sheet("${country}") modify
putexcel A36 = ///
	("Replaced hours from missing to >0 amount using hot deck imputation")
putexcel A37 = matrix(names) B37 = matrix(freq) C37 = matrix(percent) 
putexcel D37 = ("16-75")

* Replaced disabled status with 0 due to retirement status
tab flag_disabled_to_retire if dag >= 50, matcell(freq) matrow(names)

scalar total = r(N)

matrix percent = (freq/total)*100

putexcel set "$dir_work/flag_descriptives", sheet("${country}") modify
putexcel A39 = ("Replaced disabled status with 0 due to retirement status")
putexcel A40 = matrix(names) B40 = matrix(freq) C40 = matrix(percent) 
putexcel D40 = ("50+")

* Replaced unemployed with 0 due to retirement status enforcement
tab flag_unemp_to_retire if dag >= 50, matcell(freq) matrow(names)

scalar total = r(N)

matrix percent = (freq/total)*100

putexcel set "$dir_work/flag_descriptives", sheet("${country}") modify
putexcel A42 = ///
	("Replaced unemployed with 0 due to retirement status enforcement")
putexcel A43 = matrix(names) B43 = matrix(freq) C43 = matrix(percent) 
putexcel D43 = ("50+")

* Old mother to new born 
tab flag_old_mother if dag >= 50 & dgn == 0, matcell(freq) ///
	matrow(names)

scalar total = r(N)

matrix percent = (freq/total)*100

putexcel set "$dir_work/flag_descriptives", sheet("${country}") modify
putexcel A45 = ///
	("Reports being a new mother but above max fertile age")
putexcel A46 = matrix(names) B46 = matrix(freq) C46 = matrix(percent) 
putexcel D46 = ("Females, 50+")

* Education level imputed using regresssion model
tab flag_deh_imp_reg if dag >= 16 & ded == 0, matcell(freq) matrow(names)

scalar total = r(N)

matrix percent = (freq/total)*100

putexcel set "$dir_work/flag_descriptives", sheet("${country}") modify
putexcel A48 = ("Education level imputed using generalized ordered logit predicted value")
putexcel A49 = matrix(names) B49 = matrix(freq) C49 = matrix(percent) 
putexcel D49 = ("16+, not in initial education spell")

* Education level imputed using deductive reasoning 
tab flag_deh_imp_mono if dag >= 16 & ded == 0, matcell(freq) matrow(names)

scalar total = r(N)

matrix percent = (freq/total)*100

putexcel set "$dir_work/flag_descriptives", sheet("${country}") modify
putexcel A51 = ("Education level imputed using deductive logic")
putexcel A52 = matrix(names) B52 = matrix(freq) C52 = matrix(percent) 
putexcel D52 = ("16+, not in initial education spell")

* Partner's education level imputed using regression model 
tab flag_dehsp_imp_reg if dag >= 16 & idpartner != . & idpartner != -9, ///
	matcell(freq) matrow(names)

scalar total = r(N)

matrix percent = (freq/total)*100

putexcel set "$dir_work/flag_descriptives", sheet("${country}") modify
putexcel A54 = ///
	("Partner's education level imputed using ordered probit predicted value")
putexcel A55 = matrix(names) B55 = matrix(freq) C55 = matrix(percent) 
putexcel D55 = ("16+, has a partner")

* Partner's education level imputed using deductive reasoning
tab flag_dehsp_imp_mono if dag >= 16 & idpartner != . & idpartner != -9, ///
	matcell(freq) matrow(names)

scalar total = r(N)

matrix percent = (freq/total)*100

putexcel set "$dir_work/flag_descriptives", sheet("${country}") modify
putexcel A57 = ///
	("Partner's education level imputed using ordered probit predicted value")
putexcel A58 = matrix(names) B58 = matrix(freq) C58 = matrix(percent) 
putexcel D58 = ("16+, has a partner")

* Wage imputed using adjacent observations in panel 
tab flag_wage_imp_panel if les_c3 == 1 , matcell(freq) matrow(names)

scalar total = r(N)

matrix percent = (freq/total)*100

putexcel set "$dir_work/flag_descriptives", sheet("${country}") modify
putexcel A60 = ("Wage imputed using adjacent cell in individual panel")
putexcel A61 = matrix(names) B61 = matrix(freq) C61 = matrix(percent) 
putexcel D61 = ("Employed")

* Wage imputed using hot deck imputation 
tab flag_wage_hotdeck if les_c3 == 1 , matcell(freq) matrow(names)

scalar total = r(N)

matrix percent = (freq/total)*100

putexcel set "$dir_work/flag_descriptives", sheet("${country}") modify
putexcel A63 = ("Wage imputed using hot deck imputation")
putexcel A64 = matrix(names) B64 = matrix(freq) C64 = matrix(percent) 
putexcel D64 = ("Employed")

* Age imputed using deductive logic
tab flag_deh_imp_mono , matcell(freq) matrow(names)

scalar total = r(N)

matrix percent = (freq/total)*100

putexcel set "$dir_work/flag_descriptives", sheet("${country}") modify
putexcel A66 = ("Age imputed using deductive logic")
putexcel A67 = matrix(names) B67 = matrix(freq) C67 = matrix(percent) 
putexcel D67 = ("All")

* Age imputed using regression model
tab flag_deh_imp_reg , matcell(freq) matrow(names)

scalar total = r(N)

matrix percent = (freq/total)*100

putexcel set "$dir_work/flag_descriptives", sheet("${country}") modify
putexcel A69 = ("Age imputed using regrssion model")
putexcel A70 = matrix(names) B70 = matrix(freq) C70 = matrix(percent) 
putexcel D70 = ("All")


/*************************** KEEP REQUIRED VARIABLES **************************/
keep idhh idperson idpartner idfather idmother dct drgn1 dnc02 dnc dgn dgnsp ///
	dag dagsq dhe dhesp dcpst ded deh_c3 deh_c4 der dehsp_c3 dehm_c4 dehf_c4 ///
	dehmf_c4 dcpen dcpyy dcpex dcpagdf dlltsd dlrtrd drtren dlftphm ///
	dhhtp_c4 dimlwt dimxwt dhhwt dwt les_c3 les_c4 lessp_c3 lessp_c4 ///
	lesdf_c4 ydses_c5 ypnbihs_dv yptciihs_dv yplgrs_dv ynbcpdf_dv ypncp ///
	ln_ypncp ypnoab swv sedex ssscp sprfm sedag stm dagsp lhw der ///
	adultchildflag sedcsmpl sedrsmpl scedsmpl dhh_owned dchpd dagpns ///
	dagpns_sp CPI dlltsd_sp ypnoab_lvl ydisp flag_* Int_Date unemp yplgrs ///
	liwwh dagpns_y dagpns_y1 dagpns_y_sp dagpns_y1_sp obs_earnings_hourly ///
	l1_obs_earnings_hourly l1_les_c3 l1_les_c4 new_rel dcpyy_st studentflag ///
	dcpyy_st dhhtp_c8 dehsp_c4 widow rb110 flag_deceased flag_deceased_sp ///
	dls financial_distress econ_realequivinc log_income econ_poverty ///
	econ_benefits lhw_c5 px040 l1_ypl_ub_mnth obs_pt_incyr obs_selfemp
// FI adaptation (2026-10-15, tiinasav): last line added for the wellbeing,
// financial distress and H1 transition models (WELLBEING section above).
// FI adaptation (2026-11-11, tiinasav): l1_ypl_ub_mnth for the labour
// supply variant V1b (see the Lagged wage block above); continuous, so it stays
// Stata missing and is not in the -9 recode below.
// FI adaptation (2026-11-25, tiinasav): obs_pt_incyr and obs_selfemp for the
// 08 wage equations (see the Lagged wage block above); categorical, so in
// the -9 recode below (08 turns -9 back to missing).

sort swv idhh idperson 


/************************* RECODE MISSING VALUES ******************************/
foreach var in idhh idperson idpartner idfather idmother dct drgn1 dnc02 ///
	dnc dgn dgnsp dag dagsq dhe dhesp dcpst ded deh_c3 deh_c4 der dehsp_c3 ///
	dehm_c4 dehf_c4 dehmf_c4 dcpen dcpyy dcpex dlltsd dlrtrd drtren ///
	dlftphm dhhtp_c4 les_c3 les_c4 lessp_c3 lessp_c4 lesdf_c4 ydses_c5 ///
	swv sedex ssscp sprfm sedag stm dagsp lhw der dhh_owned ///
	dchpd dagpns dagpns_sp CPI dlltsd_sp flag* unemp liwwh ///
	dagpns_y dagpns_y1 dagpns_y_sp dagpns_y1_sp obs_earnings_hourly ///
	l1_obs_earnings_hourly l1_les_c3 l1_les_c4 new_rel dcpyy_st new_rel ///
	dcpyy_st dhhtp_c8 studentflag dehsp_c4 widow flag_deceased ///
	flag_deceased_sp dls financial_distress econ_poverty econ_benefits lhw_c5 ///
	obs_pt_incyr obs_selfemp {
	// FI adaptation (2026-10-15, tiinasav): wellbeing categorical variables
	// added to the -9 recode; econ_realequivinc and log_income stay as Stata
	// missing like the other continuous income variables.
	
		qui recode `var' (-9/-1 = -9) (. = -9) 

}

* Recode missings in weights to zero 
foreach var in dimlwt dimxwt dhhwt dwt {
	
	qui recode `var' (. = 0) (-9/-1 = 0) 
	sum `var' if `var' < 0 
	
} 
	
* Initialise wealth to missing 
gen liquid_wealth = -9
gen smp = -9
gen rnk = -9
gen mtc = -9

* Check for duplicates in the pooled dataset 
duplicates tag idperson idhh swv, gen(dup)
fre dup
drop if dup == 1 // 0 duplicates 
drop dup
isid idperson idhh swv	

* Check create same dataset each time 
/*
Only differences should come from stochastic imputation variables 
*/
sort idperson swv 

//cf _all using "$dir_data/${country}-SILC_pooled_all_obs_02.dta"
//, verbose 


/*********************************** SAVE *************************************/
// FI adaptation (2026-12-21, tiinasav): no empty rows, one row per person
// and wave (dc_check_rows_FI.do).
do "$dir_do/dc_check_rows_FI.do" "02: before the save"
capture quietly save "$dir_data/${country}-SILC_pooled_all_obs_02.dta", replace
if _rc != 0 {
	shell rm "${dir_data}/${country}-SILC_pooled_all_obs_02.dta"   // FI adaptation (2026-07-01, tiinasav): delete before save because FUSE marks file read-only after merge using
	quietly save "$dir_data/${country}-SILC_pooled_all_obs_02.dta", replace
}

/***************************** CLEAN UP AND EXIT ******************************/
#delimit ;
local files_to_drop 
	temp_age.dta
	temp_dagpns.dta
	temp_dgn.dta
	temp_dhe.dta
	temp_dlltsd.dta
	temp_lesc3.dta
	temp_lesc4.dta
	temp_ypnb.dta
	temp_partnershipDuration.dta
	mother_dchpd.dta
	temp_dagpns_y.dta
	temp_depChild_mother.dta
	temp_depChild_father.dta
	temp_mother_info.dta
	temp_father_info.dta
	temp_donorsN.dta
	temp_lhw_donors.dta
	temp_wages_donors.dta
	temp_rel_end.dta
	;
#delimit cr 

foreach file of local files_to_drop {
	cap erase "$dir_data/`file'"
}

/************************* RUN 02B PANEL SUMMARY *******************************/
// FI adaptation (2026-07-28, tiinasav): this section used to write its own
// small, standalone diagnostic-plots gallery (02_plots_FI.html - a
// hardcoded list of <figure> blocks, one per PNG this script produces).
// Removed entirely - it duplicated, in a plainer form, exactly what
// 02B_panel_summary_FI.do's own Table 14 ("Diagnostic graphs") already
// does: link every one of these same PNGs, with fuller captions, in a
// numbered, cross-referenced table alongside the rest of the summary.
// Maintaining two divergent copies of the same figure list was pure
// duplication. Instead, now that every diag_*.dta/PNG this script produces
// exists, run 02B_panel_summary_FI.do automatically here so the full
// summary (panel_summary_FI.html + index.html) is always regenerated
// immediately after a 02 run, with no separate manual step required. 02B
// remains fully runnable on its own at any time during development too
// (see its own docstring, Option B) - this is simply the "run it
// automatically once 02 is done" path (Option A).
* FI adaptation (2026-09-25, tiinasav): run time of this script so far, shown
* in 02B_panel_summary_FI.do's report.
global rt_secs_dc02 ""
if "${rt_start_dc02}" != "" global rt_secs_dc02 = round((clock("`c(current_date)' `c(current_time)'", "DMYhms") - ${rt_start_dc02}) / 1000)
do "$dir_do/02B_panel_summary_FI.do"

// FI adaptation (2026-09-04, tiinasav): log close moved here, after the 02B
// call (which itself calls index_FI.do at its own end) - it used to close
// right after the SAVE section above, before 02B ever ran. A real crash
// inside 02B/index_FI.do (an "I/O error r(691)" from a long-open HTML file
// handle on the network mount - see CHANGES_TO_CODE.md) therefore never
// appeared in 02_create_variables.log at all, since logging had already
// stopped by the time the actual failure happened - making the log
// misleadingly look like a clean, complete run. Closing here instead means
// the log now covers everything this script does, including its own
// downstream calls.
cap log close

display "Run finished on $S_DATE at $S_TIME"
capture log close
