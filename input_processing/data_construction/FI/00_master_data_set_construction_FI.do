/*******************************************************************************
* PROJECT:             	SimPaths EU
* DO-FILE NAME:        	00_master.do
* DESCRIPTION:         	Main do-file to set the main parameters (country, paths)
*  						and call sub-scripts to construct dataset for 
* 						analysis of Finland. 
********************************************************************************
* COUNTRY:              FI
* DATA:         	    Longitudinal EU-SILC UDB version, survey waves (swv)
* 						2006-2024 (interview year stm 2005-2024, since the
* 						2006 wave's own P-file interviews include stm=2005
* 						respondents - see 02_create_variables_FI.do's own
* 						KEEP RELEVANT WAVES section)
* AUTHORS: 				Tiina Sävilammi
* LAST UPDATE:          July 2026 TS
* 
********************************************************************************
* NOTES:
*	ENSURE HAVE ALREADY SET UP 00A_master_conditions_FI.do FILE.
*
*   Before running these files, the cumulative panel for each file type 
* 	(D, H, R, P) must be constructed. These cumulative panels should be created 
* 	following the procedure set out in *GESIS Papers 2022/10*. The do-files to 
* 	perform this procedure are contained in the "GESIS set-ups" subfolder 
* 	located in the same directory as this file.
*
*   Currently, compiling the master* files is done separately to avoid data  
*   storage constraints.
*
*   -----------------------------------------------------------------------
*    Assumptions imposed to align the SILC data with simulation rules:
*   -----------------------------------------------------------------------
*
*   - Retirement:
*       - Treated as an absorbing state
*       - Must retire by a specified maximum age
*       - Cannot retire before a specified minimum age
*
*   - Education:
*       - Leave education no earlier than a specified minimum age
*       - Must leave the initial education spell by a specified maximum age
*       - Cannot return to education after retirement
*
*   - Work:
*       - Can work from a specified minimum age
*       - Activity status and hours of work populated consistently:
*           → Assume not working if report hours = 0 
*           → Assume hours = 0 if not working
* 		- If missing partial information, don't assume the missing is 0 and 
* 			impute (hot-deck)
*
*   - Leaving the parental home:
*       - Can leave from a specified minimum age
* 		- Become the effective head of hh even when living with parents when 
* 			paretns retire or reach state retirment age
*
*   - Home ownership:
*       - Can own a home from a specified minimum age
*
*   - Partnership formation:
*       - Can form a partnership from a specified minimum age
*
*   - Disability:
*       - Treated as a subsample of the not-employed population
*
*   The relevant age thresholds are defined in globals defined in "DEFINE 
* 	PARAMETERS" section below. 
* 	Throughout also construct relevant flags and produce a log file 
* 	"flag_descriptives.xlsx" to see the extent of the adjustments to the raw 
* 	data. 
*
*   -----------------------------------------------------------------------
*    Country-specific settings checklist (moved here 2026-07-08, tiinasav
*    from 02_create_variables_FI.do, which now just points back to this file):
*   -----------------------------------------------------------------------
*
*   - CPI
*   - Average gross wages (avg_wage_YYYY): monthly wage income (EUR/month,
* 		annual/12), used for wage imputation. FI source: Tilastokeskus
* 		StatFin tjt/11py.px, palkkatulot 18-64. Defined as globals below
* 		in 00A_master_conditions_FI.do; extend when updating last_data_year.
*   - Rotation group weight bug check (FI: done, no bug found — see inline
* 		comment at the WEIGHTS section of 02_create_variables_FI.do).
*   - NUTS1/2 regions (level varies by country; FI uses NUTS2. Check if
* 		classification has remained constant throughout the observation
* 		window — FI: merged into 3 stable groups, see REGION section of
* 		02_create_variables_FI.do).
*   - Country code (FI: done — global country "FI" in
* 		00A_master_conditions_FI.do; used via ${country} throughout).
*   - Pension age (FI: done — gender-neutral 65, globals in
* 		00A_master_conditions_FI.do).
*   - Max age a female can have a child (FI: done — $age_have_child_max = 49,
* 		defined in 00A_master_conditions_FI.do; used via global throughout).
*   - EU-SILC age top-coding threshold (FI: done — $age_max_topcode = 80,
* 		defined in 00A_master_conditions_FI.do; used in 02_create_variables_FI.do's
* 		top-coding cap and SHARE-informed age imputation, and in
* 		02B_panel_summary_FI.do's Table 14 (all three stages). PL's original
* 		hardcodes 78 - check the new country's raw max age (Table 14, stage 1)
* 		rather than assuming it).
*
*   -----------------------------------------------------------------------
*    Additional notes on implementation: 
*   -----------------------------------------------------------------------
*
*   - Impute health score (generalized ordered logit model).
*   - Constructing age is not straight forward as not directly reported in the 
* 	  data, therefore: 
*       → Use interview age (RX010) where available
*       → Otherwise use age at end of interview year (PX020). This results in 
* 			upward bias of age.
*   - Set education = 0 (na) while in initial education spell. 
*
*   -----------------------------------------------------------------------
*   Remaining disparities between initial populations and simulation rules:
*   -----------------------------------------------------------------------
*
*   - Ages at which females can have a child. [Be informed by the sample?]
*	  Permit teenage mothers in this script (deal with in 03_ )
*   - A few higher/older education spells (30+) that last multiple years 
*     in the simulation can only return to education for single year spells. 
* 	- Number of children vars (all ages or 0-2) don't account for feasibility 
* 		of age at birth of the mother. 
*
*******************************************************************************/

/*
* Stata packages to install
ssc install fre
ssc install tsspell
ssc install carryforward
ssc install outreg2
ssc install filelist
ssc install gologit2
*/

clear all
set more off
set type double
set maxvar 30000
set matsize 1000

/*******************************************************************************
* DEFINE DIRECTORIES
*******************************************************************************/

* FI adaptation (2026-08-25, tiinasav): dir_work/dir_do/dir_data/dir_log/
* dir_graphs moved to 00A_master_conditions_FI.do, at the user's request -
* the goal is that every country-specific value lives in 00A or in the
* input/<CC>/ Excel files, not split across each pipeline's own master
* script.
* FI adaptation (2026-08-26, tiinasav): dir_ind/dir_long_eusilc ALSO moved
* to 00A - they were left here originally on the assumption nothing
* outside this file needed them, which turned out to be wrong (see 00A's
* own comment on this move for the real bug this caused). Checked for
* below, alongside the other required globals.
/*******************************************************************************
* DEFINE PARAMETERS & PROCESS IF CONDITIONS
*******************************************************************************/

// FI adaptation (2026-07-27, tiinasav): hardcoded "FI" instead of ${country}
// interpolation - the conditions file was renamed 00_master_conditions_FI.do
// -> 00A_master_conditions_FI.do (to reflect run order), but PL's own
// 00_master_conditions_PL.do (called by the separate, untouched
// 00_master_data_set_construction_PL.do) was deliberately left unrenamed, so
// the shared ${country} template would otherwise break for PL.
* FI adaptation (2026-08-25, tiinasav): changed from calling
* 00A_master_conditions_FI.do directly (first via "${dir_work}/...", then
* via a hardcoded literal path once dir_work moved into 00A itself) to a
* required-globals check, at the user's explicit request: 00A must now be
* run MANUALLY, first, in this same Stata session, before EITHER master
* script (this one, or regression_estimates/FI/00_master_regression_estimates_FI.do)
* - so that no hardcoded, user/machine-specific path to 00A needs to live
* in any 00-master file at all. This matches this file's own long-
* standing header note above ("ENSURE HAVE ALREADY SET UP
* 00A_master_conditions_FI.do FILE.") - now enforced with a real check,
* not just a comment easy to miss.
local missing_globals ""
if "${dir_work}"   == "" local missing_globals "`missing_globals' dir_work"
if "${dir_do}"     == "" local missing_globals "`missing_globals' dir_do"
if "${dir_data}"   == "" local missing_globals "`missing_globals' dir_data"
if "${dir_log}"    == "" local missing_globals "`missing_globals' dir_log"
if "${dir_graphs}" == "" local missing_globals "`missing_globals' dir_graphs"
if "${dir_ind}"        == "" local missing_globals "`missing_globals' dir_ind"
if "${dir_long_eusilc}" == "" local missing_globals "`missing_globals' dir_long_eusilc"
if "${country}"    == "" local missing_globals "`missing_globals' country"

if `"`missing_globals'"' != "" {
    display as error "00_master_data_set_construction_FI.do: the following required global(s) are not set:`missing_globals'"
    display as error "Run 00A_master_conditions_FI.do first (in this same Stata session) - it sets dir_work/dir_do/dir_data/dir_log/dir_graphs/dir_ind/dir_long_eusilc and country - then re-run this file."
    exit 198
}
//do "$dir_ind/SimPaths/_SimPathsFI/input_processing/00_master_conditions_PL.do"

/*******************************************************************************
* EXECUTE FILES
*******************************************************************************/
do "$dir_do/01_prepare_pooled_data_${country}.do"

// FI adaptation (2026-07-08, tiinasav): backfills pl031 for 2018-2020, which
// the cumulative panel leaves largely missing for those years (see the
// script's own docstring for root cause). Must run after 01 and before 02.
do "$dir_do/01B_fix_pl031_gap_${country}.do"

do "$dir_do/02_create_variables_${country}.do"

do "$dir_do/03_create_benefit_units_${country}.do"

do "$dir_do/04_reweight_${country}.do"

* FI adaptation (2026-08-07, tiinasav): uncommented along with 01B-04 and 06
* above/below, at the user's request - all of 01B-06 had already been
* individually run and manually verified by hand (standalone), so this
* wires the whole already-verified chain into the master's own automatic
* run order. Loads its own input directly from
* "$dir_data/${country}-SILC_pooled_all_obs_04.dta" (04_reweight_FI.do's
* own output file).
do "$dir_do/05_drop_hholds_slice_and_refactoring_${country}.do"

do "$dir_do/06_check_yearly_data_${country}.do"
