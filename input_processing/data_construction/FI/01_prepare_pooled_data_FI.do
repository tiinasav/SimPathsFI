********************************************************************************
* PROJECT:              SImPaths EU
* DO-FILE NAME:         01_prepare_pooled_data_FI.do
* DESCRIPTION:          Compiles panel dataset from EU-SILC
********************************************************************************
* COUNTRY:              FI
* DATA:         	    EU-SILC panel based on the EU-SILC longitudinal datasets
* 						created using GESIS Stata script:
* 						https://www.gesis.org/gml/european-microdata/eu-silc.
********************************************************************************
* AUTHORS: 				Daria Popova, Ashley Burdett, Tiina Sävilammi
* LAST UPDATE:          December 2026 TS
* NOTE:					Called from 00_master_FI.do - see master file for further
* 						details
********************************************************************************
/* This script uses a cumulative panel sample created with a script eusilcpanel_loop.do,
adapted from the GESIS set-ups written by Borst, Marwin/Wirth, Heike (2022);
Each year, Eurostat publishes a series of separate datasets covering only up to
4 years, even though it has been collecting data since 2003.
“eusilcpanel” is a script written by Marwin Borst in the form of a Stata package
(eusilcpanel.ado; eusilcpanel.sthlp; totalpopulation.dta), that is able to
merge these chunks of data into one cumulative dataset (separately for the
D-,H-,R- and P-data).
*/
/*
STRUCTURE OF THIS FILE

  The script builds a person-level panel dataset for a single country by
  sequentially merging the four EU-SILC master files produced by the panel
  construction scripts (01-04 in eu_silc_do_2025/).

  Files are merged in the following order, with R as the base:

    R (Personal Register) — loaded first as the base. Contains all persons
      in the sample including children under 16. Key identifiers: upid
      (unique person ID across releases), uhid (unique household ID), year.

    P (Personal Data) — merged 1:1 on year+upid+uhid. Contains income and
      personal variables for adults aged 16 and above only. After this merge:
      - Adults (in both R and P): have full R and P variables
      - Children (in R only, not P): retained with R variables only
      - Records in P but not R: dropped (should not occur in clean data)

    D (Household Register) — merged 1:m on year+uhid. D is household-level
      so one D row maps to multiple persons. keep if _merge==3 retains only
      persons whose household appears in D.

      RESOLVED - FI adaptation (2026-07-08, tiinasav): confirmed by
      cross-checking the raw (pre-panel) EU-SILC release CSVs directly in R
      (matching R/P-file person IDs to D-file household IDs via
      hhid = personID %/% 100). Every person in R/P has a matching D-file
      household for all years EXCEPT the newest ("anchor") survey year in
      the release, where several thousand persons' households are not yet
      in the D-file (e.g. FI 2024: 7,166 of 21,612 R-file persons; 0 missing
      for 2021-2023). This is the EU-SILC household register lagging behind
      person-level publication for the most recent wave, not a bug in
      eusilcpanel_loop.do's deduplication — it self-resolves once a later
      GESIS panel release supersedes the newest year's D-file. Practical
      effect: person/household counts for the LATEST year in any given
      panel build will look artificially low versus the raw release CSVs
      until the panel is rebuilt with a newer anchor year. See Section 1
      of 02B_panel_summary_FI.do for the same caveat in the HTML report.

    H (Household Data) — merged 1:m on year+uhid, same logic as D.

  KEY IDENTIFIERS
    upid  — unique personal ID across releases (country + rotation group +
             dropout year + pid). Not the same as the raw pid in the source data
    uhid  — unique household ID across releases (same construction logic).
    year  — EU-SILC survey (data collection) year: eusilcpanel_loop.do sets
             year = db010 (rb010/pb010 in the R/P files); incomes refer to the
             previous calendar year. (Becomes swv in 02_create_variables_FI.do.)
             FI adaptation (2026-09-28, tiinasav): PL's header (and this one
             until now) called year the income reference year. The code sets
             it from db010, and labour_supply/test_id_match_euromod_panel_FI.do
             confirmed it on real data: EUROMOD FI_2022_b1 (collected 2022,
             incomes 2021) matches panel year 2022 almost completely, 2021
             and 2023 only for the rotation groups interviewed in both years.

  OUTPUT
    ${country}-SILC_pooled_all_obs_01.dta — person-level panel for the target
    country, containing all household members (adults and children) with
    combined R, P, D, and H variables. Flag variables (*_f, *_i) are dropped.
    Written only at the end; the previous run's copy is removed at the start.
    Stage files (FI only, kept for checking a stopped run):
    ${country}-SILC_pooled_all_obs_01_R.dta (R), _01_RP.dta (R+P) and
    _01_RPD.dta (R+P+D).
*/

********************************************************************************
* FI adaptation (2026-12-21, tiinasav): required globals, checked here so that
* a run without 00A stops with a clear message. No PL counterpart.
local missing_globals ""
foreach g in country dir_data dir_long_eusilc dir_log {
    if "${`g'}" == "" local missing_globals "`missing_globals' `g'"
}
if "`missing_globals'" != "" {
    display as error "01_prepare_pooled_data_FI.do: required globals not set:`missing_globals'"
    display as error "Run 00A_master_conditions_FI.do first (in this same Stata session)."
    exit 198
}

cap log close
// FI adaptation (2026-12-21, tiinasav): log enabled (commented out in PL).
// Without it the id checks at the end of this script reached no log file,
// and the "cap log close" above closed whatever log an earlier interactive
// run had left open. FUSE-safe capture and retry, as in 02.
cap mkdir "${dir_log}"
capture log using "${dir_log}/01_prepare_pooled_data.log", replace
if _rc != 0 {
	shell rm "${dir_log}/01_prepare_pooled_data.log"
	log using "${dir_log}/01_prepare_pooled_data.log", replace
}

//cd "$dir_data"

// FI adaptation (2026-10-05, tiinasav): remove the previous run's final file
// first, so that if this run stops part-way 02 finds no _01.dta at all
// (and stops with "file not found") instead of silently using the previous
// run's data. Not the read-only workaround - that one still applies to each
// save below. Stage files: _01_R (R), _01_RP (R+P), _01_RPD (R+P+D);
// _01.dta (R+P+D+H) is saved only at the end. PL saves every stage to
// _01.dta, so a run that stopped part-way left a partial file that looked
// complete (e.g. R only, which made 02 stop at "pb110 not found").
capture confirm file "${dir_data}/${country}-SILC_pooled_all_obs_01.dta"
if _rc == 0 shell rm "${dir_data}/${country}-SILC_pooled_all_obs_01.dta"

* Load Personal Register (R-FILE), i.e. all people incl children
use "$dir_long_eusilc/MasterR", clear
keep if country == "$country"

// FI adaptation (2026-07-08, tiinasav): raw MasterR row count by year, taken
// BEFORE any merge in this script. Compare directly against the raw EU-SILC
// release count (e.g. table(Rdata_2024$RB010) for year 2024) to check whether
// eusilcpanel_loop.do's rotation-group deduplication (urtgrp/drpout_year
// logic) already undercounts the newest ("anchor") survey year before this
// script even runs. D/H-merge diagnostics below confirmed zero person-level
// loss there, so the gap must be here or upstream in eusilcpanel_loop.do.
preserve
    gen byte obs = 1
    collapse (sum) n_MasterR = obs, by(year)
    display "--- Raw MasterR row count by year (before any merge) ---"
    list year n_MasterR, sep(0)
    capture quietly save "${dir_data}/diag_R_raw_by_year.dta", replace
    if _rc != 0 {
    	shell rm "${dir_data}/diag_R_raw_by_year.dta"
    	quietly save "${dir_data}/diag_R_raw_by_year.dta", replace
    }
restore

drop *_f
sort year uhid upid
count //629,932
// FI adaptation (2026-10-05, tiinasav): stage file R - PL saves every stage to the final _01.dta (see the note at the top of this script).
capture quietly save "${dir_data}/${country}-SILC_pooled_all_obs_01_R.dta", replace
if _rc != 0 {
	shell rm "${dir_data}/${country}-SILC_pooled_all_obs_01_R.dta"   // FI adaptation (2026-07-01, tiinasav): delete before save because FUSE marks file read-only after merge using
	quietly save "${dir_data}/${country}-SILC_pooled_all_obs_01_R.dta", replace
}

* Load and merge Personal Data (P-FILE), i.e. people aged 16 and above
clear
use "$dir_long_eusilc/MasterP"
keep if country == "$country"

// FI adaptation (2026-07-08, tiinasav): raw MasterP row count by year,
// BEFORE the "duplicates drop year upid" below. Compare against raw
// table(Pdata_2024$PB010) to check whether MasterP itself already
// undercounts the anchor year (same logic as the MasterR check above).
preserve
    gen byte obs = 1
    collapse (sum) n_MasterP_pre_dedup = obs, by(year)
    display "--- Raw MasterP row count by year (before duplicates drop) ---"
    list year n_MasterP_pre_dedup, sep(0)
    capture quietly save "${dir_data}/diag_P_raw_by_year.dta", replace
    if _rc != 0 {
    	shell rm "${dir_data}/diag_P_raw_by_year.dta"
    	quietly save "${dir_data}/diag_P_raw_by_year.dta", replace
    }
restore

drop *_f *_i
duplicates drop year upid, force

// FI adaptation (2026-07-08, tiinasav): MasterP row count by year AFTER
// "duplicates drop year upid, force". If this differs sharply from the
// pre-dedup count above for 2024 specifically, the dedup step itself
// (not eusilcpanel_loop.do) is removing genuinely distinct 2024 persons —
// e.g. an upid collision that only affects the newest, still-short
// rotation-group history.
preserve
    gen byte obs = 1
    collapse (sum) n_MasterP_post_dedup = obs, by(year)
    display "--- MasterP row count by year (after duplicates drop year upid) ---"
    list year n_MasterP_post_dedup, sep(0)
    capture quietly save "${dir_data}/diag_P_dedup_by_year.dta", replace
    if _rc != 0 {
    	shell rm "${dir_data}/diag_P_dedup_by_year.dta"
    	quietly save "${dir_data}/diag_P_dedup_by_year.dta", replace
    }
restore

* FI adaptation (2026-08-26, tiinasav; changed twice on 2026-12-21):
* "duplicates drop year upid" above drops rows where the SAME computed upid
* is attached to two different uhid values. Two P rows with the same
* (country, year, pb030) under different upid values are another matter.
* From 2026-08-26 they were read as the same person in two releases
* (02B_panel_summary_FI.do's Table 5B; CHANGES_TO_CODE.md entries 258-266),
* and a majority vote here kept one of them, person by person.
*
* That reading was wrong. The listing of diag_partner_conflict_FI.do on
* 2026-12-21 showed that in 2012-2013 rotation group 1 (prefix FI12013) and
* rotation group 3 (FI32015) use the same raw household and person ids for
* different households: other members, other birth years and sexes. A raw id
* identifies a household or a person only within one panel (a rotation
* group's 4 years: the rotation group and the drop-out year of the prefix).
* Other rotation groups use the same raw ids in the same years, and the same
* rotation group uses them again in a later panel. Raw household id 1000900,
* for example, is three different households: FI12013 in 2012-2013, FI32015
* in 2012 and FI12025 in 2022-2024. This is why eusilcpanel_loop.do puts the
* rotation group and the drop-out year into upid and uhid. A household
* belongs to one panel for all its years, and a rotation group has one panel
* in a year.
* The vote was removed on 2026-12-21. Id check 8 at the end of this script
* stops the run if a raw id is used twice in a year within one rotation
* group.
*
* Difference from PL (2026-12-21, tiinasav): the counts below and the id
* checks at the end of this script have no PL counterpart; like PL, this
* script deduplicates only with "duplicates drop year upid". The masters
* also have a different origin: PL's come from GESIS's original set-up
* scripts, FI's from eusilcpanel_loop.do (written for this project, a looped
* version of GESIS's eusilcpanel_2020). eusilcpanel_loop.do takes each
* rotation group and year from one release, so a household or person twice
* in a year and rotation group is not expected; id check 8 stops the run if
* one occurs.
bysort country year pb030: gen int pdup_n = _N
gen pdup_rg = substr(upid, 3, 1)
bysort country year pdup_rg pb030: gen int pdup_nrg = _N
quietly count if pdup_n > 1 & !missing(pb030)
local pdup_rows = r(N)
quietly count if pdup_nrg > 1 & !missing(pb030)
local pdup_rows_rg = r(N)
display "01_prepare_pooled_data_FI.do: `pdup_rows' P rows share their (year, country, pb030) with another row, `pdup_rows_rg' of them within the same rotation group. A raw id shared by two rotation groups belongs to two persons; within one rotation group id check 8 stops the run."
drop pdup_n pdup_rg pdup_nrg

count //509,299
merge 1:1 year upid uhid using "${dir_data}/${country}-SILC_pooled_all_obs_01_R.dta", force // FI adaptation (2026-10-05, tiinasav): stage file - PL: _01.dta
fre _merge

// FI adaptation (2026-07-08, tiinasav): per-year breakdown of this R+P merge.
// _merge==1 = P-file row (master here) with no matching R row — dropped by
// "drop if _merge==1" below; should be ~0 since P should be a subset of R.
// From 2026-12-21 every P row reaches this merge: the person-level vote that
// dropped some of them before it was removed (see the note above).
// _merge==2 = R-only rows (children, or adults never interviewed for P) —
// always kept, not a loss. _merge==3 = matched R+P. This isolates whether
// the R+P merge itself sheds 2024 rows, as opposed to MasterR/MasterP
// already being short (see the two raw counts saved above).
preserve
    gen byte merge1 = (_merge == 1)
    collapse (sum) n_P_no_R_dropped = merge1 (count) n_total_rows = _merge, by(year)
    display "--- R+P merge failures by year (_merge==1 rows dropped below) ---"
    list year n_total_rows n_P_no_R_dropped, sep(0)
    capture quietly save "${dir_data}/diag_RP_merge_by_year.dta", replace
    if _rc != 0 {
    	shell rm "${dir_data}/diag_RP_merge_by_year.dta"
    	quietly save "${dir_data}/diag_RP_merge_by_year.dta", replace
    }
restore

drop if _merge == 1

drop _merge
* FI adaptation (2026-12-21, tiinasav): the household rule of the same day
* (copies of a household within one rotation group, then the same person
* twice in a year and rotation group) was removed at the user's request
* after a real run found nothing for it to do: 0 households with two copies
* in a year and rotation group, 0 remaining persons with two rows. Like PL,
* this script now deduplicates only with "duplicates drop year upid", and
* "drop _merge" follows the R+P merge as in PL. A copy that appears later
* stops the run in id check 8 at the end of this script instead of being
* merged here without a stop (CHANGES_TO_CODE.md entries 1024-1031, 1034).

sort year uhid upid
// FI adaptation (2026-10-05, tiinasav): stage file RP - PL saves every stage to the final _01.dta (see the note at the top of this script).
capture quietly save "${dir_data}/${country}-SILC_pooled_all_obs_01_RP.dta", replace
if _rc != 0 {
	shell rm "${dir_data}/${country}-SILC_pooled_all_obs_01_RP.dta"   // FI adaptation (2026-07-01, tiinasav): delete before save because FUSE marks file read-only after merge using
	quietly save "${dir_data}/${country}-SILC_pooled_all_obs_01_RP.dta", replace
}

* Load and merge Household Register (D-FILE)
clear
use "$dir_long_eusilc/MasterD"
keep if country == "$country"
drop *_f
sort year uhid
duplicates drop year uhid, force
count
merge 1:m year uhid using "${dir_data}/${country}-SILC_pooled_all_obs_01_RP.dta" // FI adaptation (2026-10-05, tiinasav): stage file - PL: _01.dta
fre _merge

// FI adaptation (2026-07-08, tiinasav): per-year diagnostic for the merge
// originally flagged by "not sure why some households are not merged" below.
// ROOT CAUSE FOUND (see docstring above): the raw EU-SILC D-file itself does
// not yet cover all R/P-file households for the newest survey year in the
// release (e.g. FI 2024: 7,166 of 21,612 R-file persons have no D-file
// household; 0 missing for 2021-2023). eusilcpanel_loop.do's MasterR/MasterP
// construction already requires a valid D-file link (uhid/urtgrp is derived
// from db075 in the D-file) when it builds the cumulative panel, so that
// filtering happens THERE, upstream of this script. Consequently
// n_dropped_person_no_D/n_dropped_person_no_H here are expected to be ~0 —
// they confirm that no ADDITIONAL loss happens in this script's own D/H
// merges, not that no loss occurred at all. _merge==1 = MasterD household
// rows with no matching person — should be rare/zero and would indicate the
// reverse problem (household register entries never showing up in R/P).
// FI adaptation (2026-12-18, tiinasav): from 2026-12-18 to 2026-12-21
// n_D_hh_no_person also counted the household copies that this script's
// deduplication of R rows had emptied. That step was removed on 2026-12-21
// (see the note after the R+P merge), so it again counts only D rows with no
// person.
preserve
    gen byte merge2 = (_merge == 2)
    gen byte merge1 = (_merge == 1)
    collapse (sum) n_dropped_person_no_D = merge2 ///
             (sum) n_D_hh_no_person      = merge1 ///
             (count) n_total_rows        = _merge ///
             , by(year)
    display "--- D-merge failures by year (rows dropped by 'keep if _merge==3' below) ---"
    list year n_total_rows n_D_hh_no_person n_dropped_person_no_D, sep(0)
    capture quietly save "${dir_data}/diag_D_merge_by_year.dta", replace
    if _rc != 0 {
    	shell rm "${dir_data}/diag_D_merge_by_year.dta"
    	quietly save "${dir_data}/diag_D_merge_by_year.dta", replace
    }
restore

keep if _merge == 3
// FI adaptation (2026-07-08, tiinasav): root cause resolved — see docstring
// at top of file. Not a bug; expected for the newest survey year only.
drop _merge
sort year uhid upid
// FI adaptation (2026-10-05, tiinasav): stage file RPD - PL saves every stage to the final _01.dta (see the note at the top of this script).
capture quietly save "${dir_data}/${country}-SILC_pooled_all_obs_01_RPD.dta", replace
if _rc != 0 {
	shell rm "${dir_data}/${country}-SILC_pooled_all_obs_01_RPD.dta"   // FI adaptation (2026-07-01, tiinasav): delete before save because FUSE marks file read-only after merge using
	quietly save "${dir_data}/${country}-SILC_pooled_all_obs_01_RPD.dta", replace
}

* Load and merge Household Data (H-FILE)
clear
use "$dir_long_eusilc/MasterH"
keep if country == "$country"
drop *_f *_i

duplicates drop year uhid, force
count

merge 1:m year uhid using "${dir_data}/${country}-SILC_pooled_all_obs_01_RPD.dta" // FI adaptation (2026-10-05, tiinasav): stage file - PL: _01.dta
fre _merge

// FI adaptation (2026-07-08, tiinasav): same per-year diagnostic as the
// D-merge above, applied to the H-file join (identical merge/keep pattern,
// same resolved root cause — see docstring at top of file).
preserve
    gen byte merge2 = (_merge == 2)
    gen byte merge1 = (_merge == 1)
    collapse (sum) n_dropped_person_no_H = merge2 ///
             (sum) n_H_hh_no_person      = merge1 ///
             (count) n_total_rows        = _merge ///
             , by(year)
    display "--- H-merge failures by year (rows dropped by 'keep if _merge==3' below) ---"
    list year n_total_rows n_H_hh_no_person n_dropped_person_no_H, sep(0)
    capture quietly save "${dir_data}/diag_H_merge_by_year.dta", replace
    if _rc != 0 {
    	shell rm "${dir_data}/diag_H_merge_by_year.dta"
    	quietly save "${dir_data}/diag_H_merge_by_year.dta", replace
    }
restore

keep if _merge == 3
drop _merge
drop db050 //db050 -- Primary strata (Only CH)
sort year uhid upid
// FI adaptation (2026-10-05, tiinasav): labels set before the final save -
// PL sets them after its last save, so they never reach the file.
label variable db010 "year"
label variable db020 "country"
label variable db040 "region"
label variable db090 "household cross-sectional weight"

* FI adaptation (2026-12-21, tiinasav): identifier checks after the
* deduplication and the merges, at the user's request. No PL counterpart.
* 02 builds idperson from upid, idhh from uhid, and idfather, idmother and
* idpartner from urtgrp joined to rb220, rb230 and rb240, so these checks
* cover the ids every later stage uses.
* The run stops if one of these fails; they hold by construction:
*   1. no empty rows: year, upid, uhid and pid are filled;
*   2. one row per year and upid;
*   3. a row's upid, uhid and urtgrp carry the same 7-character prefix
*      (country, rotation group, drop-out year), as eusilcpanel_loop.do
*      builds them;
*   7. (added later the same day, at the user's request) a household or a
*      person is in the panel for at most 4 years: every uhid and every upid
*      is in at most 4 survey years, all of them from the drop-out year in
*      its prefix minus 3 to the drop-out year. EU-SILC follows a rotation
*      group for 4 years, and eusilcpanel_loop.do sets the drop-out year from
*      the years in which the group is observed, so an id with more years,
*      or with a year outside that window, mixes two panels;
*   8. (added with 7) one copy per rotation group: in a year and rotation
*      group (the 3rd character of the prefix), a raw household id (uhid
*      after its prefix) has one uhid, and a raw pid has one row. A rotation
*      group has one panel in a year, so a second uhid or row is a copy,
*      which eusilcpanel_loop.do should not produce.
*   Checks 7 and 8 run right after 3; they are numbered after 4-6 because
*   they were added later.
* These are counted by year, saved to diag_id_check_01_by_year.dta and shown
* without stopping the run (4 as information, 5 and 6 as warnings):
*   4. a pid (country, pid) with more than one row in a year. Check 8 rules
*      this out within a rotation group, so the raw id is used in two
*      rotation groups, for two different persons: not an error. In 2012-
*      2013 rotation groups 1 and 3 share raw ids (see the note above the
*      R+P merge);
*   5. a person's upid changes between years within a rotation group
*      (country, rotation group, pid; n_id_change: rows whose upid differs
*      from the previous row of the same key). Two classes (2026-12-21, at
*      the user's request), from the drop-out years of the two upids:
*        n_id_change_same    they differ by less than 4: the same panel of
*                            the rotation group under two prefixes, so the
*                            same person. idperson changes with the upid,
*                            the panel history splits in two and the lags
*                            are missing at the change: an error;
*        n_id_change_diff    they differ by 4 or more: the next panel of the
*                            same rotation group reuses the raw id for
*                            another person; not an error.
*      A raw id reused in another rotation group is not a change here (see
*      4). Until the restriction to one rotation group, the classes came from
*      birth year and sex compared across rotation groups, which found the
*      "same person" by chance;
*   6. a link to a person not in the data in the same year: urtgrp joined to
*      rb220 (father), rb230 (mother) or rb240 (partner) is not a upid of
*      that year. 02 stops the run on such links (see its note on links to
*      persons not in the data).
foreach v in year upid uhid pid urtgrp rb220 rb230 rb240 rb080 rb090 {
    capture confirm variable `v'
    if _rc != 0 {
        display as error "01_prepare_pooled_data_FI.do (id checks): variable `v' not found."
        exit 111
    }
}
quietly count if missing(year) | upid == "" | uhid == "" | pid == ""
if r(N) > 0 {
    display as error "01_prepare_pooled_data_FI.do: " r(N) " rows without year, upid, uhid or pid (empty rows). First rows:"
    preserve
        quietly keep if missing(year) | upid == "" | uhid == "" | pid == ""
        list year upid uhid pid in 1/`=min(20, _N)', sep(0) noobs
    restore
    exit 459
}
capture isid year upid
if _rc != 0 {
    display as error "01_prepare_pooled_data_FI.do: year and upid do not identify the rows. First duplicates:"
    preserve
        quietly duplicates tag year upid, generate(idc_dup)
        quietly keep if idc_dup > 0
        sort year upid
        list year upid uhid pid in 1/`=min(20, _N)', sep(0) noobs
    restore
    exit 459
}
quietly count if substr(upid, 1, 7) != substr(uhid, 1, 7) | substr(upid, 1, 7) != urtgrp
if r(N) > 0 {
    display as error "01_prepare_pooled_data_FI.do: " r(N) " rows whose upid, uhid and urtgrp do not start with the same prefix. First rows:"
    preserve
        quietly keep if substr(upid, 1, 7) != substr(uhid, 1, 7) | substr(upid, 1, 7) != urtgrp
        list year upid uhid urtgrp in 1/`=min(20, _N)', sep(0) noobs
    restore
    exit 459
}
display as text "01_prepare_pooled_data_FI.do: id checks 1-3 passed (no empty rows, year-upid unique, upid/uhid/urtgrp prefixes agree)."

* 7. Every uhid and upid in at most 4 years, all inside its rotation group's
* 4 years (drop-out year in the prefix minus 3 to the drop-out year). A
* missing drop-out year fails too.
local idc_bad7 = 0
foreach v in uhid upid {
    preserve
        keep year `v'
        bysort `v' year: keep if _n == 1
        gen int idc_dpyr = real(substr(`v', 4, 4))
        by `v': gen int idc_nyears = _N
        by `v': egen int idc_first = min(year)
        by `v': egen int idc_last = max(year)
        gen byte idc_out = (idc_nyears > 4 | missing(idc_dpyr) | idc_first < idc_dpyr - 3 | idc_last > idc_dpyr)
        by `v': gen byte idc_id1 = (_n == 1)
        quietly count if idc_out & idc_id1
        local idc_n7 = r(N)
        if `idc_n7' > 0 {
            display as error "01_prepare_pooled_data_FI.do (id check 7): `idc_n7' `v' values are in more than 4 years, or in a year outside their rotation group's 4 years (drop-out year in the prefix minus 3 to the drop-out year). First rows:"
            quietly keep if idc_out
            list `v' year idc_dpyr idc_nyears in 1/`=min(40, _N)', sepby(`v') noobs
        }
    restore
    local idc_n7_`v' = `idc_n7'
    local idc_bad7 = `idc_bad7' + `idc_n7'
}

* 8. One copy per year and rotation group: a raw household id has one uhid,
* a raw pid one row
preserve
    keep country year uhid
    bysort year uhid: keep if _n == 1
    gen idc_rg  = substr(uhid, 3, 1)
    gen idc_raw = substr(uhid, 8, .)
    bysort country year idc_rg idc_raw: gen int idc_ncopy = _N
    quietly count if idc_ncopy > 1
    local idc_n8h = r(N)
    if `idc_n8h' > 0 {
        display as error "01_prepare_pooled_data_FI.do (id check 8): `idc_n8h' uhid values share their year, rotation group and raw household id with another uhid. First rows:"
        quietly keep if idc_ncopy > 1
        sort country year idc_rg idc_raw uhid
        list year idc_rg idc_raw uhid in 1/`=min(40, _N)', sepby(year idc_raw) noobs
    }
restore
preserve
    keep country year upid uhid pid rb080 rb090
    gen idc_rg = substr(upid, 3, 1)
    bysort country year idc_rg pid: gen int idc_ncopy = _N
    quietly count if idc_ncopy > 1
    local idc_n8p = r(N)
    if `idc_n8p' > 0 {
        display as error "01_prepare_pooled_data_FI.do (id check 8): `idc_n8p' rows share their year, rotation group and raw pid with another row. First rows:"
        quietly keep if idc_ncopy > 1
        sort country year idc_rg pid upid
        list year idc_rg pid upid uhid rb080 rb090 in 1/`=min(40, _N)', sepby(year pid) noobs
    }
restore
if `idc_bad7' + `idc_n8h' + `idc_n8p' > 0 {
    display as error "01_prepare_pooled_data_FI.do: id checks 7-8 failed (check 7: uhid `idc_n7_uhid', upid `idc_n7_upid'; check 8: uhid `idc_n8h', rows `idc_n8p'). The run stops here; see the rows listed above."
    exit 459
}
display as text "01_prepare_pooled_data_FI.do: id checks 7-8 passed (every household and person in at most 4 years, all inside its rotation group's 4 years; one uhid per raw household id and one row per raw pid in each year and rotation group)."

* Ids of each year, for check 6. Built before the preserve below, because
* Stata allows only one preserve at a time.
tempfile idc_ids
preserve
    keep year upid
    rename upid idc_target
    gen byte idc_found = 1
    save `idc_ids'
restore
preserve
    keep country year upid uhid pid urtgrp rb220 rb230 rb240
    * 4. pids with more than one row in a year (in two rotation groups, as
    * check 8 has passed)
    bysort country year pid: gen int idc_nyr = _N
    * 5. upid changes between years within a rotation group, classed by the
    * difference of the drop-out years (check 7 has made them non-missing)
    gen idc_rg = substr(upid, 3, 1)
    gen int idc_dpyr = real(substr(upid, 4, 4))
    sort country idc_rg pid year upid
    by country idc_rg pid: gen byte idc_change = (_n > 1 & upid != upid[_n-1])
    by country idc_rg pid: gen byte idc_chsame = (idc_change & abs(idc_dpyr - idc_dpyr[_n-1]) < 4)
    gen byte idc_chdiff = (idc_change & !idc_chsame)
    by country idc_rg pid: egen byte idc_switcher = max(idc_chsame)
    by country idc_rg pid: gen byte idc_pfirst = (_n == 1)
    quietly count if idc_switcher == 1 & idc_pfirst == 1
    local idc_npers_switch = r(N)
    * 6. links to a person not in the data in the same year
    foreach v in rb220 rb230 rb240 {
        capture confirm numeric variable `v'
        if _rc == 0 {
            gen str40 idc_target = urtgrp + string(`v', "%18.0f") if !missing(`v')
        }
        else {
            gen str40 idc_target = urtgrp + `v' if `v' != ""
        }
        quietly merge m:1 year idc_target using `idc_ids', keep(master match) nogenerate
        gen byte idc_dang_`v' = (idc_target != "" & idc_found != 1)
        drop idc_target idc_found
    }
    gen byte idc_twice = (idc_nyr > 1)
    gen byte one = 1
    collapse (sum) n_rows = one n_pid_twice = idc_twice n_id_change = idc_change ///
        n_id_change_same = idc_chsame n_id_change_diff = idc_chdiff ///
        n_rows_switcher = idc_switcher n_dang_father = idc_dang_rb220 ///
        n_dang_mother = idc_dang_rb230 n_dang_partner = idc_dang_rb240, by(year)
    sort year
    display as text "--- Id checks 4-6 by year (01_prepare_pooled_data_FI.do) ---"
    display as text "n_pid_twice: rows of a pid with two rows in the year (two rotation groups); n_id_change: rows whose upid differs from the previous row"
    display as text "of the same rotation group and pid, split into _same (same panel under two prefixes, an error) and _diff (the next panel reuses the raw id);"
    display as text "n_rows_switcher: all rows of the persons with a _same change; n_dang_*: links to a person not in the data in the same year."
    list, sep(0) noobs abbreviate(12)
    foreach v in n_pid_twice n_id_change n_id_change_same n_id_change_diff n_rows_switcher n_dang_father n_dang_mother n_dang_partner {
        quietly summarize `v'
        local idc_tot_`v' = r(sum)
    }
    capture quietly save "${dir_data}/diag_id_check_01_by_year.dta", replace
    if _rc != 0 {
        shell rm "${dir_data}/diag_id_check_01_by_year.dta"
        quietly save "${dir_data}/diag_id_check_01_by_year.dta", replace
    }
restore
if `idc_tot_n_pid_twice' > 0 {
    display as text "01, id check 4: `idc_tot_n_pid_twice' rows belong to a pid (country, pid) with two rows in the same year. Check 8 has passed, so the two rows are in two rotation groups: the raw id is used for two different persons. Not an error."
}
if `idc_tot_n_id_change' > 0 {
    display as text "01, id check 5: `idc_tot_n_id_change' upid changes between years within a rotation group: `idc_tot_n_id_change_same' within one panel (same person), `idc_tot_n_id_change_diff' to the next panel of the rotation group (raw id reused for another person, not an error)."
}
if `idc_tot_n_id_change_same' > 0 {
    display as error "WARNING (01, id check 5): the upid of `idc_npers_switch' persons changes within one panel of their rotation group (drop-out years less than 4 apart; `idc_tot_n_id_change_same' changes, `idc_tot_n_rows_switcher' rows). Their idperson in 02 changes too, which splits their panel history and drops their lags at the change."
}
local idc_tot_dang = `idc_tot_n_dang_father' + `idc_tot_n_dang_mother' + `idc_tot_n_dang_partner'
if `idc_tot_dang' > 0 {
    display as error "WARNING (01, id check 6): `idc_tot_dang' links point to a person not in the data in the same year (father `idc_tot_n_dang_father', mother `idc_tot_n_dang_mother', partner `idc_tot_n_dang_partner'). 02 stops the run on such links (its check on links to persons not in the data)."
}
if `idc_tot_n_id_change_same' + `idc_tot_dang' == 0 {
    display as text "01_prepare_pooled_data_FI.do: id checks 5-6 passed (upid the same in all years of a panel, every link found)."
}

// FI adaptation (2026-10-05, tiinasav): the final file is written only here,
// once every stage has succeeded.
capture quietly save "${dir_data}/${country}-SILC_pooled_all_obs_01.dta", replace
if _rc != 0 {
	shell rm "${dir_data}/${country}-SILC_pooled_all_obs_01.dta"   // FI adaptation (2026-07-01, tiinasav): delete before save because FUSE marks file read-only after merge using
	quietly save "${dir_data}/${country}-SILC_pooled_all_obs_01.dta", replace
}


display "Run finished on $S_DATE at $S_TIME"
capture log close
