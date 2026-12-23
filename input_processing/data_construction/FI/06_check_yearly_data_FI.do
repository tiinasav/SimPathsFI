********************************************************************************
* PROJECT:              SimPathsFI
* DO-FILE NAME:         06_check_yearly_data_FI.do
* DESCRIPTION:          Builds summary-statistics tables (N, mean, sd, min,
* 						max per variable, by year) on each year's final
* 						simulation-ready population (05's output) and on
* 						the pre-drop "fs" snapshot (04's output), for
* 						regression-checking a pipeline re-run against a
* 						previous one. Exported to Excel (see note (8)
* 						below for why this no longer uses outreg2).
********************************************************************************
* COUNTRY:              FI
* DATA:         	    EU-SILC panel dataset
* AUTHORS: 				Daria Popova, Tiina Sävilammi
* LAST UPDATE:         	September 2026 TS
* NOTE:					Called from 00_master_data_set_construction_FI.do -
* 						see master file for further details.
*						Use -9 for missing values
* 						Alter number of regions in the locals for each country
********************************************************************************
* FI adaptation (2026-07-30, tiinasav): renamed from
* 06_check_yearly_data_PL.do (this same file, previously sitting in this FI
* folder as an unrenamed PL copy - not
* input_processing/data_construction/PL's own, separate, untouched copy).
* Not yet wired into 00_master_data_set_construction_FI.do (that do-call is
* still commented out there, consistent with 01B-06 also still being
* commented out pending staged, manually-verified rollout - see
* 05_drop_hholds_slice_and_refactoring_FI.do's own header for the same
* convention). Functional changes, each flagged inline where they occur:
* (1) this file reads "population_initial_${country}_YYYY.dta" from
* "$dir_data" directly, but 05_drop_hholds_slice_and_refactoring_FI.do (and
* PL's own, equally untouched 05_drop_hholds_slice_and_refactoring_PL.do)
* both save that file under "$dir_data/refactored/" - a latent path
* mismatch inherited unmodified from PL's own pipeline (PL's own file was
* not edited, per CLAUDE.md convention; documented here instead), fixed
* below; (2) "${age_become_responsible}" (missing the "s") is used where
* every other script in this pipeline sets and reads
* "${age_becomes_responsible}" - this global is therefore always empty
* here, another latent bug inherited unmodified from PL's own
* 06_check_yearly_data_PL.do (the same typo also appears in PL's own
* 07_version_comparison_PL.do, not touched here as it is out of scope for
* this file); (3) added a required-globals check (and, at the time, an
* outreg2-installed check - removed again in note (8) once outreg2 itself
* was removed from this file), matching this pipeline's established "fail
* clearly rather than silently guess" convention; (4) varlist2's enumerated dummy names
* (drgn1_1..drgn1_5, dhe_1..dhe_5, etc.) assume Poland's own category
* counts - a real run against actual FI data at the time proved this wrong
* (drgn1 had only 3 categories in Finland then, not 5 - see note (7)
* below; as of 2026-09-04 drgn1 has 4 categories, see
* data_construction/FI/02_create_variables_FI.do's REGION section - the
* dynamic discovery mechanism in note (7) needed no change either time),
* so rather than substituting another guessed count, both loops now discover
* however many dummy variables actually exist each year at runtime
* instead of assuming any fixed number, per note (7); (5) added the Read-Only-Save
* Workaround (see CLAUDE.md) to both "save ..., replace" calls; (6) a real
* run against the fixed path in (1) above then failed immediately with
* "variable deh_c4 not found" - tracing this found a much deeper, genuine
* structural mismatch, present identically in PL's own untouched pipeline
* (confirmed by reading 05_drop_hholds_slice_and_refactoring_PL.do itself):
* 05's "Rename Variables following new Codebook" section (both FI's and
* PL's) renames and trims every variable BEFORE saving to
* population_initial_${country}_YYYY.dta - e.g. dgn becomes demMaleFlag,
* deh_c4 becomes eduHighestC4, and variables like dcpst/les_c3/dhhtp_c8/
* ssscp/sedag/sprfm/dagsp/dehsp_c3/dhesp/lessp_c3/lesdf_c4/lessp_c4 are
* dropped entirely, never renamed. varlist_cat/varlist2 below were written
* for the PRE-rename, PRE-trim schema and so no longer match what the
* FIRST loop (SUMMARY STATA FOR FINAL INITIAL POPULATIONS, on 05's output)
* actually loads - this is a pre-existing, latent breakage inherited from
* PL's own pipeline, not something introduced by porting to FI (PL's own
* 06 would fail identically the moment it was ever run against PL's own
* current 05 output). The SECOND loop (SUMMARY STATA FOR INITIAL
* POPULATIONS PRE-DROP, on 04's "fs" files) is NOT affected - 04 does not
* do this renaming, so varlist_cat/varlist2's original PL-era names are
* still correct there and were left untouched. Added
* varlist_cat_final/varlist2_final, mapping every variable varlist_cat/
* varlist2 already covers through 05's actual rename to its new name, and
* dropping the ones 05 no longer keeps at all - used only by the FIRST
* loop, right where it is defined, so the SECOND loop's untouched original
* lists are not affected; (7) a real run against note (6)'s fix then
* failed with "variable demRgn_4 not found" - Finland's own
* drgn1/demRgn (NUTS2, time-consistent) genuinely has only 3 categories
* (Southern Finland / Länsi-Suomi / Northern and Eastern Finland), not
* Poland's 5, confirmed directly from that run's own "tab demRgn" output.
* Hardcoding "3" in place of "5" would only trade one fragile,
* country-specific assumption for another, with no guarantee every
* SIMULATION year has the same category count either - "tab var,
* gen(var_)" only ever creates as many dummies as categories actually
* present in that year's data. Replaced the fixed dummy-name enumeration
* in both varlist2 (second loop) and what was varlist2_final (first
* loop) with varlist2_base/varlist2_final_base (non-dummy variables
* only) plus a dynamic, per-year discovery step right after each loop's
* own "tab ..., gen()" runs, using "unab" to collect however many dummy
* variables actually exist that year for each categorical variable -
* this cannot go stale for any year, in either country, unlike a
* hardcoded list. This also made the separate "does this dummy variable
* exist" check from note (4) unnecessary - "unab" itself already stops
* with a clear error if its wildcard matches nothing; (8) outreg2 itself
* repeatedly hit "file ... sumstats.txt is read-only; cannot be modified
* or erased" on its own internal companion file - first under "append",
* then identically again after a shell-rm-then-retry, a one-second sleep,
* and switching to a per-year "replace" file, four attempts in total, all
* unsuccessful, all against outreg2's own internal file handling on this
* FUSE mount rather than anything this file's own code controls. Removed
* outreg2 entirely, per the user's own suggestion: both year loops now
* compute the same descriptive statistics with plain "sum" and locals (no
* third-party package, no file writes inside the loop at all) and save a
* small per-year dataset via Stata's own "save" - the SAME mechanism
* already proven reliable throughout this pipeline. Excel export
* (Stata's native "export excel", not outreg2) happens exactly ONCE,
* after each loop, on the combined multi-year dataset - minimising how
* many times any file gets touched at all, rather than touching a
* growing or per-year file 13 times over. The outreg2-installed
* dependency check from note (3) was removed along with it, since nothing
* in this file calls outreg2 anymore.

* FI adaptation (2026-07-30, tiinasav): required-globals check, matching
* 05_drop_hholds_slice_and_refactoring_FI.do's own equivalent check.
* FI adaptation (2026-09-25, tiinasav): start time of this script, for the run time
* shown in 06B_summary_FI.do's report (computed right before that call).
global rt_start_dc06 = clock("`c(current_date)' `c(current_time)'", "DMYhms")
local missing_globals ""
foreach g in country dir_data first_sim_year last_sim_year ///
	age_becomes_responsible {
	if "${`g'}" == "" local missing_globals "`missing_globals' `g'"
}
if `"`missing_globals'"' != "" {
	display as error "ERROR: the following required global(s) are not set:`missing_globals'"
	display as error "Run 00_master_data_set_construction_FI.do first (or at least 00A_master_conditions_FI.do, in this same Stata session) before running this file."
	exit 198
}

* FI adaptation (2026-07-30, tiinasav): outreg2 no longer used anywhere in
* this file (removed after repeatedly hitting an unresolvable read-only
* error on its own internal companion file - see the comments in both
* year loops below), so this dependency check no longer applies. Left
* removed rather than kept as dead code.

cap log close
//log using "${dir_log}/06_check_yearly_data.log", replace

* All variables 
#delimit ;
local varlist 
idhh                    
idbenefitunit                 
idperson                    
idpartner                    
idmother                      
idfather                        
swv                            
dgn                           
dag                            
dcpst                          
dnc02                           
dnc                           
ded                            
deh_c3                        
deh_c4                        
sedex                         
les_c3                        
dlltsd                         
dhe                            
ydses_c5                       
yplgrs_dv                       
ypnbihs_dv                      
yptciihs_dv                     
//dhhtp_c8                       
ssscp                        
dcpen                        
dcpyy                           
dcpex                     
dcpagdf                     
ynbcpdf_dv                  
der                           
sedag                        
sprfm                         
dagsp                     
dehsp_c3                     
dhesp                          
lessp_c3                     
stm                           
lesdf_c4   
dhh_owned                     
lhw                             
drgn1                            
dct                             
dwt_sampling           
les_c4                             
lessp_c4                         
adultchildflag          
dwt                              
obs_earnings_hourly
l1_obs_earnings_hourly     
ypncp                           
ypnoab 
l1_les_c3 
l1_les_c4
;
#delimit cr // cr stands for carriage return

*varlist for categorical variables 
#delimit ;
local varlist_cat 
dcpst              
deh_c3
deh_c4    
les_c3
dhe                    
ydses_c5 
dhhtp_c8                    
dehsp_c3                     
dhesp 
lessp_c3                     
lesdf_c4                       
les_c4                     
lessp_c4          
drgn1   
l1_les_c3 
l1_les_c4     
;
#delimit cr // cr stands for carriage return 


*new varlist with categorical variables output by category
* FI adaptation (2026-07-30, tiinasav): see the matching comment further
* below (above "varlist2_final_base") for the full reasoning - a fixed
* enumeration of dummy variable names (e.g. "drgn1_1".."drgn1_5") assumes
* a category count that can vary by year and by country (Finland's
* drgn1/demRgn has only 3 categories, not Poland's 5, confirmed against
* real data). Replaced with "varlist2_base" (the non-dummy variables
* only) here, plus "varlist2_dummy_vars" (which of varlist_cat's
* variables get their dummies included in the final varlist2 - matches
* exactly what the original, fully-enumerated list included: every
* varlist_cat variable except dhhtp_c8 (its own dummies were commented
* out above) and l1_les_c3/l1_les_c4 (tabbed for recoding but never
* referenced in the original varlist2 either)). The dummy portion of
* varlist2 itself is built dynamically inside the year loop below, right
* after "tab ..., gen()" runs, via "unab" - discovering however many
* dummies actually exist that year instead of assuming a fixed count.
#delimit ;
local varlist2_base
idhh
idbenefitunit
idperson
idpartner
idmother
idfather
swv
dgn
dag
dcpst
dnc02
dnc
ded
sedex
dlltsd
ypncp
ypnoab
yplgrs_dv
ypnbihs_dv
yptciihs_dv
ssscp
dcpen
dcpyy
dcpex
dcpagdf
ynbcpdf_dv
der
sedag
sprfm
dagsp
stm
lhw
dct
dwt_sampling
adultchildflag
dwt
;
#delimit cr

#delimit ;
local varlist2_dummy_vars
dcpst
deh_c3
deh_c4
les_c3
dhe
ydses_c5
dehsp_c3
dhesp
lessp_c3
lesdf_c4
les_c4
lessp_c4
drgn1
;
#delimit cr // cr stands for carriage return

* FI adaptation (2026-07-30, tiinasav): see header note (6) - varlist_cat
* and varlist2 above are for the SECOND loop's "fs" files (04's output,
* not renamed). These "_final" versions are for the FIRST loop's files
* (05's output, renamed and trimmed to the simulation codebook) - each
* name below is the new-codebook name for exactly one variable
* varlist_cat/varlist2 already covered; variables 05 drops entirely
* (dcpst, les_c3, dhhtp_c8, ssscp, dcpen, dcpex, sedag, sprfm, dagsp,
* dehsp_c3, dhesp, lessp_c3, lesdf_c4, lessp_c4, dwt_sampling, l1_les_c3)
* have no equivalent here.
#delimit ;
local varlist_cat_final
eduHighestC3
eduHighestC4
healthSelfRated
yHhQuintilesMonthC5
labC4
demRgn
;
#delimit cr

* FI adaptation (2026-07-30, tiinasav): a real run against actual FI data
* crashed here - "variable demRgn_4 not found" - because Finland's
* drgn1/demRgn (NUTS2, time-consistent) has only 3 categories (Southern
* Finland / Länsi-Suomi / Northern and Eastern Finland), not Poland's 5,
* and "tab demRgn, gen(demRgn_)" only ever creates as many dummies as
* categories actually present that year. Hardcoding "3" instead of "5"
* would only trade one fragile assumption for another - the same risk
* applies to every OTHER categorical variable below, and there is no
* guarantee every year has the same category count as the year that
* happened to be checked first. Replaced the fixed enumeration of dummy
* names with "varlist2_final_base" (the non-dummy variables only) here,
* plus a dynamic discovery step inside the year loop below (right after
* "tab ..., gen()" runs) that finds however many dummies actually exist
* for each variable that year via "unab", instead of assuming any fixed
* count - this cannot go stale for any year or any variable, unlike a
* hardcoded list.
#delimit ;
local varlist2_final_base
idHh
idBu
idPers
idPartner
idMother
idFather
statCollectionWave
demMaleFlag
demAge
demNChild0to2
demNChild
eduSpellFlag
eduExitSampleFlag
healthDsblLongtermFlag
yCapitalPersMonth
yPensPersGrossMonth
yEmpPersGrossMonth
yNonBenPersGrossMonth
yMiscPersGrossMonth
demPartnerNYear
demAgePartnerDiff
yPersAndPartnerGrossDiffMonth
eduReturnFlag
statInterviewYear
labHrsWorkWeek
demCountry
demAdultChildFlag
wgtCrossMainSurvey
;
#delimit cr

* FI adaptation (2026-07-30, tiinasav): clears any per-year summary-stats
* .dta files (see the "sum"/"save"-based replacement for outreg2 in both
* year loops below) left over from a previous run before starting a fresh
* one - optional in principle since each year's own "save ..., replace"
* overwrites its file regardless, but keeps a clean slate if the
* simulated year range ever shrinks and would otherwise leave a stale
* file for a year no longer produced.
forvalues year = $first_sim_year/$last_sim_year {
	cap erase "$dir_data/refactored/summary_stats_${country}_`year'.dta"
	cap erase "$dir_data/summary_stats_fs_${country}_`year'.dta"
}

/******************** SUMMARY STATA FOR FINAL INITIAL POPULATIONS *************/
* FI adaptation (2026-07-30, tiinasav): "$dir_data/refactored/" - see the
* header note (1) above. 05_drop_hholds_slice_and_refactoring_FI.do saves
* this file there, not directly under "$dir_data".
forvalues year = $first_sim_year/$last_sim_year {

	use "$dir_data/refactored/population_initial_${country}_`year'.dta", clear

	* FI adaptation (2026-07-30, tiinasav): "eduHighestC4" - see header note
	* (6). 05 renamed deh_c4 to eduHighestC4 before saving this file.
	replace eduHighestC4 = 4 if eduHighestC4 == 0

	foreach var of local varlist_cat_final {

		recode `var' (0=.) (-9=.)
		cap drop `var'_*
		tab `var', gen(`var'_)

	}

	* FI adaptation (2026-07-30, tiinasav): see the comment above
	* "varlist2_final_base"'s definition - builds the full varlist2_final
	* (base variables plus however many dummy variables actually exist for
	* THIS year, discovered via "unab" rather than assumed) now that the
	* "tab ..., gen()" step above has run for this year's data. "unab"
	* itself already stops with a clear Stata error if a wildcard matches
	* nothing at all, so no separate existence check is needed on top of it.
	local varlist2_final "`varlist2_final_base'"
	foreach var of local varlist_cat_final {
		unab thisdummies : `var'_*
		local varlist2_final "`varlist2_final' `thisdummies'"
	}
	local varlist2_final "`varlist2_final' labWageHrly labWageHrlyL1"

	foreach var of local varlist2_final {

	recode `var' (-9=.)

	}

	order `varlist2_final'
	qui sum `varlist2_final' , de

	* FI adaptation (2026-07-30, tiinasav): PL's original saved this
	* year's recodes/dummies back over
	* population_initial_${country}_YYYY.dta - the ACTUAL simulation input
	* file 05 produces, not a copy - meaning any crash between "use" above
	* and a completed "save" here (e.g. any of the outreg2 failures this
	* session) could leave that real input file truncated/corrupted, as a
	* real run did: a later attempt hit "file ...
	* population_initial_FI_2011.dta not Stata format". This script's own
	* job is only to CHECK 05's output, not to persist its own recodes
	* (-9 to missing, category dummies) back into it - nothing downstream
	* reads those in-place edits - so this save-back is removed entirely.
	* If this file is ever corrupted (as above), re-run
	* 05_drop_hholds_slice_and_refactoring_FI.do to regenerate a clean
	* version - it is the only script that creates this file from scratch.
	* FI adaptation (2026-07-30, tiinasav): "statInterviewYear" - see header
	* note (6). 05 renamed stm to statInterviewYear before saving this file.
	* FI adaptation (2026-07-30, tiinasav): outreg2 itself repeatedly hit
	* "file ... sumstats.txt is read-only; cannot be modified or erased"
	* here - first on its "append" mode's own internal ".txt" companion
	* file, then identically again after a shell-rm-then-retry, a
	* one-second sleep, and switching "append" to a per-year "replace" -
	* four attempts at working around outreg2's OWN internal file handling
	* on this FUSE mount, all unsuccessful. Removed outreg2 from this loop
	* entirely per the user's own suggestion: compute the same descriptive
	* statistics (N, mean, sd, min, max per variable) using only "sum" and
	* plain locals - no third-party package, no file writes at all here -
	* and save the result as a small per-year dataset using Stata's own
	* "save", the SAME mechanism already proven reliable throughout this
	* pipeline (capture + shell-rm + retry). Excel export happens exactly
	* ONCE, after this loop ends, on the combined multi-year dataset (see
	* below) - minimising how many times any file gets touched, rather
	* than touching a growing or per-year file 13 times over.
	local stat_varname ""
	local stat_n ""
	local stat_mean ""
	local stat_sd ""
	local stat_min ""
	local stat_max ""
	foreach v of local varlist2_final {
		quietly sum `v'
		local this_n = r(N)
		* FI adaptation (2026-07-30, tiinasav): a real run showed outreg2's
		* own "Following variable has no observation, not included:
		* demCountry" note - i.e. at least one variable here can be
		* entirely missing for a given year. "sum" leaves r(mean)/r(sd)/
		* r(min)/r(max) completely UNDEFINED (not just missing) when
		* r(N)==0, so referencing them directly would error out - guarded
		* here instead of assuming every variable always has data.
		if `this_n' > 0 {
			local this_mean = r(mean)
			local this_sd = r(sd)
			local this_min = r(min)
			local this_max = r(max)
		}
		else {
			local this_mean = .
			local this_sd = .
			local this_min = .
			local this_max = .
		}
		local stat_varname "`stat_varname' `v'"
		local stat_n "`stat_n' `this_n'"
		local stat_mean "`stat_mean' `this_mean'"
		local stat_sd "`stat_sd' `this_sd'"
		local stat_min "`stat_min' `this_min'"
		local stat_max "`stat_max' `this_max'"
	}

	preserve
		clear
		local nvars : word count `varlist2_final'
		quietly set obs `nvars'
		gen int year = `year'
		gen str40 variable = ""
		gen long n = .
		gen double mean = .
		gen double sd = .
		gen double min = .
		gen double max = .
		forvalues i = 1/`nvars' {
			local vn : word `i' of `stat_varname'
			local nn : word `i' of `stat_n'
			local mn : word `i' of `stat_mean'
			local sdn : word `i' of `stat_sd'
			local minn : word `i' of `stat_min'
			local maxn : word `i' of `stat_max'
			replace variable = "`vn'" in `i'
			replace n = `nn' in `i'
			replace mean = `mn' in `i'
			replace sd = `sdn' in `i'
			replace min = `minn' in `i'
			replace max = `maxn' in `i'
		}
		capture quietly save "$dir_data/refactored/summary_stats_${country}_`year'.dta", replace
		if _rc != 0 {
			shell rm "$dir_data/refactored/summary_stats_${country}_`year'.dta"
			quietly save "$dir_data/refactored/summary_stats_${country}_`year'.dta", replace
		}
	restore

}

* FI adaptation (2026-07-30, tiinasav): combines every year's summary-stats
* .dta (saved above) into one dataset and writes it to Excel exactly ONCE,
* via Stata's own native "export excel" - not outreg2 - for the reasons
* given in the loop above.
clear
forvalues yy = $first_sim_year/$last_sim_year {
	capture confirm file "$dir_data/refactored/summary_stats_${country}_`yy'.dta"
	if _rc == 0 {
		quietly append using "$dir_data/refactored/summary_stats_${country}_`yy'.dta"
	}
}
sort year variable

* FI adaptation (2026-07-30, tiinasav): also saved as .dta (for
* 06B_summary_FI.do to read directly) alongside the .xlsx export below.
capture quietly save "$dir_data/diag_06_final_summary_stats.dta", replace
if _rc != 0 {
	shell rm "$dir_data/diag_06_final_summary_stats.dta"
	quietly save "$dir_data/diag_06_final_summary_stats.dta", replace
}

capture quietly export excel using "$dir_data/population_initial_${country}_sumstats.xlsx", ///
	firstrow(variables) replace
if _rc != 0 {
	shell rm "$dir_data/population_initial_${country}_sumstats.xlsx"
	quietly export excel using "$dir_data/population_initial_${country}_sumstats.xlsx", ///
		firstrow(variables) replace
}


/**************** SUMMARY STATA FOR INITIAL POPULATIONS PRE-DROP **************/

forvalues year = $first_sim_year/$last_sim_year {

	use "$dir_data/population_initial_fs_${country}_`year'.dta", clear

	cap gen dwt_sampling = 0
	cap gen hu_pop = 0
	cap gen surv_pop = 0
	cap gen multiplier = 0
	* FI adaptation (2026-07-30, tiinasav): "age_becomes_responsible" - see
	* header note (2) above. The original "age_become_responsible" (missing
	* the "s") is never set anywhere in this pipeline, so this line always
	* silently failed inside the "cap" (adult/child weren't otherwise used
	* downstream in this file, so it had no visible symptom until now).
	cap gen adult = dag >= ${age_becomes_responsible}
	cap gen child = 1 - adult

	replace deh_c4 = 4 if deh_c4 == 0

	foreach var of local varlist_cat {

		recode `var' (0=.) (-9=.)
		cap drop `var'_*
		tab `var', gen(`var'_)

	}

	* FI adaptation (2026-07-30, tiinasav): builds varlist2 from
	* varlist2_base plus however many dummy variables actually exist this
	* year for each of varlist2_dummy_vars, via "unab" - see the comment
	* above "varlist2_base"'s own definition. Replaces the fixed
	* enumeration that assumed Poland's category counts (e.g. drgn1_1..5)
	* and would otherwise fail on Finland's real data (drgn1 has only 3
	* categories).
	local varlist2 "`varlist2_base'"
	foreach var of local varlist2_dummy_vars {
		unab thisdummies : `var'_*
		local varlist2 "`varlist2' `thisdummies'"
	}
	local varlist2 "`varlist2' obs_earnings_hourly l1_obs_earnings_hourly"

	foreach var of local varlist2 {

		recode `var' (-9=.)

	}

order `varlist2'
qui sum `varlist2' , de

* FI adaptation (2026-07-30, tiinasav): save-back removed - see the
* matching comment in the first loop above for the full reasoning
* (this is 04's actual "fs" output file, not a copy; this script only
* needs to check it, not persist its own in-place recodes into it).
* FI adaptation (2026-07-30, tiinasav): outreg2 removed from this loop
* entirely - same reasoning and same replacement (plain "sum" + locals,
* saved via Stata's own "save") as the first loop above.
local stat_varname ""
local stat_n ""
local stat_mean ""
local stat_sd ""
local stat_min ""
local stat_max ""
foreach v of local varlist2 {
	quietly sum `v'
	local this_n = r(N)
	* FI adaptation (2026-07-30, tiinasav): same guard as the first loop's
	* equivalent block above - see that comment for the full reasoning.
	if `this_n' > 0 {
		local this_mean = r(mean)
		local this_sd = r(sd)
		local this_min = r(min)
		local this_max = r(max)
	}
	else {
		local this_mean = .
		local this_sd = .
		local this_min = .
		local this_max = .
	}
	local stat_varname "`stat_varname' `v'"
	local stat_n "`stat_n' `this_n'"
	local stat_mean "`stat_mean' `this_mean'"
	local stat_sd "`stat_sd' `this_sd'"
	local stat_min "`stat_min' `this_min'"
	local stat_max "`stat_max' `this_max'"
}

preserve
	clear
	local nvars : word count `varlist2'
	quietly set obs `nvars'
	gen int year = `year'
	gen str40 variable = ""
	gen long n = .
	gen double mean = .
	gen double sd = .
	gen double min = .
	gen double max = .
	forvalues i = 1/`nvars' {
		local vn : word `i' of `stat_varname'
		local nn : word `i' of `stat_n'
		local mn : word `i' of `stat_mean'
		local sdn : word `i' of `stat_sd'
		local minn : word `i' of `stat_min'
		local maxn : word `i' of `stat_max'
		replace variable = "`vn'" in `i'
		replace n = `nn' in `i'
		replace mean = `mn' in `i'
		replace sd = `sdn' in `i'
		replace min = `minn' in `i'
		replace max = `maxn' in `i'
	}
	capture quietly save "$dir_data/summary_stats_fs_${country}_`year'.dta", replace
	if _rc != 0 {
		shell rm "$dir_data/summary_stats_fs_${country}_`year'.dta"
		quietly save "$dir_data/summary_stats_fs_${country}_`year'.dta", replace
	}
restore

}

* FI adaptation (2026-07-30, tiinasav): combines every year's summary-stats
* .dta (saved above) into one dataset and writes it to Excel exactly ONCE -
* see the matching comment after the first loop above for the full
* reasoning.
clear
forvalues yy = $first_sim_year/$last_sim_year {
	capture confirm file "$dir_data/summary_stats_fs_${country}_`yy'.dta"
	if _rc == 0 {
		quietly append using "$dir_data/summary_stats_fs_${country}_`yy'.dta"
	}
}
sort year variable

* FI adaptation (2026-07-30, tiinasav): also saved as .dta - see the
* matching comment after the first loop's combine step above.
capture quietly save "$dir_data/diag_06_fs_summary_stats.dta", replace
if _rc != 0 {
	shell rm "$dir_data/diag_06_fs_summary_stats.dta"
	quietly save "$dir_data/diag_06_fs_summary_stats.dta", replace
}

capture quietly export excel using "$dir_data/population_initial_fs_${country}_sumstats.xlsx", ///
	firstrow(variables) replace
if _rc != 0 {
	shell rm "$dir_data/population_initial_fs_${country}_sumstats.xlsx"
	quietly export excel using "$dir_data/population_initial_fs_${country}_sumstats.xlsx", ///
		firstrow(variables) replace
}

* FI adaptation (2026-07-30, tiinasav): these erased the old single
* "append"-accumulated files' stray ".txt" companions after both loops
* finished - no longer needed, this script no longer produces a file
* under that name at all (see the "cap erase" forvalues loop near the
* top of this file for the per-year equivalent).

/************************** RUN 06B SUMMARY ****************************/
* FI adaptation (2026-07-30, tiinasav): same pattern as 02-05 calling
* their own "B" summary do-files at their own end - now that
* diag_06_final_summary_stats.dta/diag_06_fs_summary_stats.dta above
* exist, run 06B_summary_FI.do automatically so
* yearly_data_check_summary_FI.html is always regenerated immediately
* after a 06 run.
* FI adaptation (2026-09-25, tiinasav): run time of this script so far, shown
* in 06B_summary_FI.do's report.
global rt_secs_dc06 ""
if "${rt_start_dc06}" != "" global rt_secs_dc06 = round((clock("`c(current_date)' `c(current_time)'", "DMYhms") - ${rt_start_dc06}) / 1000)
do "$dir_do/06B_summary_FI.do"

/**************************** REFRESH INDEX.HTML *******************************/
* FI adaptation (2026-07-30, tiinasav): same reasoning as 03/04/05's own
* equivalent call - index.html is only ever regenerated by whichever of
* index_FI.do's callers ran most recently, so call it again here too,
* after 06B has just produced its own report.
do "$dir_do/index_FI.do"

* FI adaptation (2026-09-04, tiinasav): log close moved here, after the 06B
* and index_FI.do calls above - see 02_create_variables_FI.do's own matching
* note for why (a crash inside 06B/index_FI.do was invisible in the log,
* since logging had already stopped before either of them ran).
cap log close

/*
*************************************************************
*clean up new initial populations - keep only required vars *
*************************************************************
forvalues year=2011/2020 {
insheet using "$dir_data/population_initial_HU_`year'.csv", clear  

keep idhh idbenefitunit idperson idpartner idmother idfather swv dgn dag dcpst dnc02 dnc ded deh_c3 sedex les_c3 dlltsd dhe ///
ydses_c5 yplgrs_dv ypnbihs_dv yptciihs_dv dhhtp_c8 ssscp dcpen dcpyy dcpex dcpagdf ynbcpdf_dv der sedag sprfm dagsp dehsp_c3 dhesp ///
lessp_c3 stm lesdf_c4 dhh_owned lhw drgn1 dct dwt_sampling les_c4 ///
lessp_c4 adultchildflag multiplier dwt obs_earnings_hourly l1_obs_earnings_hourly ///
ypncp ypnoab

save "$dir_data/population_initial_HU_`year'.dta", replace
outsheet using "$dir_data/population_initial_HU_`year'.csv", nolabel replace
}


