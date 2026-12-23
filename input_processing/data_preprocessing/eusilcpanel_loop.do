*! EU-SILC longitudinal panel builder - looped version
*! Based on eusilcpanel_2020 by Marwin Borst / Heike Wirth (GESIS)
*! Adapted to loop over years and read from CSV files
*! Refactored by Tiina Sävilammi for SimPathsFI. This looped script is
*! her own; it is not part of the GESIS release or of SimPathsEU. PL's
*! masters (SimPathsEU) were built with GESIS's original set-up scripts,
*! not with this file.
*! Last update: December 2026
*! version 1.2
*!
*! VARIABLE HANDLING
*! - import delimited reads ALL columns from each CSV automatically.
*!   Only variables requiring type conversion or identifier construction
*!   are named explicitly in this script. All other variables pass through
*!   untouched.
*! - append using ..., force allows different variable sets across years.
*!   Variables missing from a given year are filled with missing (. or "")
*!   for that year's observations. This handles EU-SILC structural changes
*!   (added/removed variables) without any year-specific code.
*! - cap tostring / cap destring: used for variables that may arrive as
*!   the wrong type, or that do not exist in all years. cap suppresses
*!   the error silently when the variable is absent.
*! - cap drop at the end of each file type removes D-file organisational
*!   variables that were joined into H/R/P masters but are not needed in
*!   the final output.
*!
*! NOTE ON upid/uhid (added 2026-07-10, tiinasav, after a cross-release
*! data-recovery script - 01B_fix_pl031_gap_FI.do - needed to reconcile
*! records against raw releases this script does NOT select):
*! - uhid/upid are built from country + rotation_group + drpout_year + a raw
*!   id (hid/pid) - see the "gen uhid = ..." / "gen upid = ..." lines below.
*!   drpout_year is computed from the CURRENT release's own (limited) year
*!   window, so it - and therefore uhid/upid - can legitimately differ
*!   across releases for the SAME real person. This is not a bug: an
*!   earlier release literally cannot know a rotation group's eventual
*!   dropout year before that year is observed. It does mean uhid/upid
*!   should not be treated as a release-independent tracking key when
*!   reconciling data ACROSS releases (e.g. raw pid/pb030 is the safer key
*!   for same-year, cross-release matching - see 01B's own header comment
*!   for the fuller reasoning).
*! - "gen suhid = substr(uhid, 1, 7)" assumes a fixed 7-character width:
*!   country (2 chars) + rotation_groupstr (assumed 1 digit) + drpout_year
*!   (4 digits). If any country/year ever produces a two-digit rotation
*!   group, this truncation would silently misalign upid. Not observed in
*!   FI's data, but not enforced by the code either - worth checking if
*!   upid-based matching ever looks wrong for a given country/year.

* NOTE (2026-12-23, tiinasav): the three paths of the configuration below
* come from simpathsfi_paths_FI.do, a local file outside the repository
* (template input_processing/simpathsfi_paths_FI_TEMPLATE.do), so the
* repository holds no user's paths. out_path is the folder 00A reads as
* dir_long_eusilc ($dir_ind/eusilc_panel), so the two cannot differ.
capture findfile simpathsfi_paths_FI.do
if _rc != 0 {
    display as error "eusilcpanel_loop.do: simpathsfi_paths_FI.do not found on the ado-path."
    display as error "Copy input_processing/simpathsfi_paths_FI_TEMPLATE.do to your Stata PERSONAL folder (see -sysdir-), name the copy simpathsfi_paths_FI.do and fill in your paths."
    exit 601
}
run "`r(fn)'"
local missing_paths ""
foreach g in path_eusilc_csv_FI dir_ind path_totalpop_FI {
    if "${`g'}" == "" local missing_paths "`missing_paths' `g'"
}
if "`missing_paths'" != "" {
    display as error "eusilcpanel_loop.do: path global(s) empty in simpathsfi_paths_FI.do:`missing_paths'"
    exit 198
}

#delimit ;

/* ============================================================
   CONFIGURATION - edit these before running
   (the paths come from simpathsfi_paths_FI.do, see above)
   ============================================================ */

local csv_path "${path_eusilc_csv_FI}" ;
local out_path "${dir_ind}/eusilc_panel" ;
local pop_path "${path_totalpop_FI}/totalpopulation_2006_2024.dta" ;
local minloopyear 2006 ;
local maxloopyear 2024 ;

/* helper program to check file existence and exit cleanly if missing */
capture program drop check_file ;
program define check_file ;
    args filepath ;
    confirm file "`filepath'" ;
end ;

/* ============================================================
   D-FILES
   ============================================================ */

tempfile masterD ;
save `masterD', emptyok ;

forvalues loopyear = `maxloopyear'(-1)`minloopyear' { ;

    display " " ;
    display "============================================" ;
    display "D-FILE: PROCESSING YEAR `loopyear'..." ;
    display "============================================" ;

    local year_short = substr("`loopyear'", 3, 2) ;
    local filetype "D" ;

	clear ;
    tempfile temp ;
    save `temp', emptyok ;

    foreach CC in EL ES FI HU IT PL SE { ;
		local CC2 `CC' ;
		if "`CC'" == "EL" & `loopyear' <= 2008 { ;
			local CC2 "GR" ;
		} ;
        local filepath "`csv_path'/`CC'/`loopyear'/UDB_l`CC2'`year_short'`filetype'.csv" ;
        display "  Trying: `filepath'" ;
        cap confirm file "`filepath'" ;
        if _rc != 0 { ;
            display as error "ERROR: file not found: `filepath'" ;
            error 601 ;
        } ;
        display "  File found, importing..." ;
		import delimited using "`filepath'", case(upper) asdouble clear ;
		cap tostring DB020, replace ;
		cap tostring DB040, replace ;
        append using `temp', force ;
        save `temp', replace ;
    } ;

    use `temp', clear ; /* get data from temp file*/

    replace DB040 = "" if DB040 == "." ;
    replace DB040 = "" if DB040 == " " ;
    sort DB020 ;

    foreach var of varlist _all { ;
        local new_var = lower("`var'") ;
        cap rename `var' `new_var' ;
    } ;

    tostring db030, replace ;
    gen year           = db010 ;
    gen country        = db020 ;
    gen hid            = db030 ;
    gen rotation_group = db075 ;
    replace country    = "EL" if country == "GR" ;
    sort country hid year ;

    bysort country rotation_group: gen nvals = _n == 1 ;
    bysort country: egen nrtgrp`loopyear' = total(nvals) ;
    drop nvals ;
    tab country nrtgrp`loopyear' ;

    if `loopyear' == `maxloopyear' { ;
        egen maxyear = max(year) ;
    } ;
    else { ;
        bysort country rotation_group: egen maxyear = max(year) ;
    } ;
    bysort country rotation_group: egen minyear = min(year) ;
    gen years_cov = maxyear - minyear + 1 ;

    if `loopyear' == `maxloopyear' { ;
        gen slctd_rtgrp = rotation_group ;
        gen lgstgrp     = 1 ;
    } ;
    else { ;
        bysort country: egen maxgrp = max(years_cov) ;
        gen slctd_rtgrp = 0 ;
        bysort country rotation_group: replace slctd_rtgrp = rotation_group if years_cov == maxgrp ;
        gen lgstgrp = 0 ;
        bysort country rotation_group: replace lgstgrp = 1 if years_cov == maxgrp ;
    } ;

    tostring rotation_group, generate(rotation_groupstr) ;

    gen drpout_year = 0 ;
    replace drpout_year = maxyear + 4 - years_cov ;
    bysort country rotation_group: egen maxyear_grp = max(year) ;
    replace drpout_year = maxyear_grp if maxyear_grp < maxyear ;

    tostring drpout_year, replace ;
    gen uhid   = country + rotation_groupstr + drpout_year + hid ;
    gen urtgrp = country + rotation_groupstr + drpout_year ;
    destring drpout_year, replace ;

    if `loopyear' == `maxloopyear' { ;

        drop rotation_groupstr maxyear_grp minyear years_cov maxyear ;

        gen drpout_year`loopyear'  = drpout_year ;
        gen slctd_urtgrp`loopyear' = urtgrp ;
        gen slctd_uhid`loopyear'   = uhid ;
        gen merge`loopyear'        = 1 ;

        save `masterD', replace ;

        preserve ;
            drop merge`loopyear' ;
            tempfile dfile`loopyear' ;
            save `dfile`loopyear'', replace ;
        restore ;

    } ;
    else { ;

        local prevyear = `loopyear' + 1 ;
        sort year country rotation_group hid ;
        merge m:m year country rotation_group using `dfile`prevyear'' ;
        replace slctd_rtgrp = rotation_group if _merge == 1 ;

        gen atag = 0 ;
        replace atag = 1 if _merge == 3 ;
        bysort country rotation_group: egen btag   = max(atag) ;
        bysort country rotation_group: egen ndrpoy = max(drpout_year`prevyear') ;
        replace drpout_year = ndrpoy if btag == 1 ;
        drop atag btag ndrpoy ;

        tostring drpout_year, replace ;
        replace uhid   = country + rotation_groupstr + drpout_year + hid ;
        replace urtgrp = country + rotation_groupstr + drpout_year ;
        destring drpout_year, replace ;

        drop rotation_groupstr maxyear_grp minyear years_cov maxyear ;

        keep if _merge == 1 ;
        drop _merge ;

        local checkyr1 = `loopyear' + 2 ;
        local checkyr2 = `loopyear' + 3 ;

        if `checkyr1' <= `maxloopyear' { ;
            merge m:m year country urtgrp using `dfile`checkyr1'' ;
            replace slctd_rtgrp = rotation_group if _merge == 1 ;
            keep if _merge == 1 ;
            drop _merge ;
        } ;

        if `checkyr2' <= `maxloopyear' { ;
            merge m:m year country urtgrp using `dfile`checkyr2'' ;
            replace slctd_rtgrp = rotation_group if _merge == 1 ;
            keep if _merge == 1 ;
            drop _merge ;
        } ;

        destring drpout_year, replace ;
        drop if slctd_rtgrp == 0 ;

        gen drpout_year`loopyear'  = drpout_year ;
        gen slctd_urtgrp`loopyear' = urtgrp ;
        gen slctd_uhid`loopyear'   = uhid ;

        preserve ;
            tempfile dfile`loopyear' ;
            save `dfile`loopyear'', replace ;
        restore ;

        merge 1:1 year uhid using `masterD' ;

        duplicates report year country hid ;
        duplicates tag year country hid, generate(test2) ;
        tab country year if test2 != 0 ;
        tab urtgrp  year if test2 != 0 ;

        gen tag1 = 0 ;
        replace tag1 = 1 if test2 != 0 ;
        bysort year country urtgrp: egen ndups = total(tag1) ;
        gen tag2 = 1 ;
        bysort year country urtgrp: egen tot   = total(tag2) ;
        gen rdups = ndups / tot ;
        gen tag3  = 0 ;
        replace tag3 = 1 if rdups > 0.5 ;
        drop tag1 tag2 ndups tot rdups ;

        bysort year country urtgrp: egen taga = max(tag3) ;
        drop tag3 ;

        tab urtgrp year if taga == 1 & lgstgrp == 0 & _merge == 1 ;
        drop if taga == 1 & lgstgrp == 0 & _merge == 1 ;
        drop test2 taga ;

        local t3 = `loopyear' + 1 ;
        local t4 = `loopyear' + 2 ;
        local t5 = `loopyear' + 3 ;

        if `t3' <= `maxloopyear' { ;
            bysort country: egen test3 = total(nrtgrp`t3') ;
            replace test3 = 0 if test3 == . ;
        } ;
        else { ;
            gen test3 = 0 ;
        } ;

        if `t4' <= `maxloopyear' { ;
            bysort country: egen test4 = total(nrtgrp`t4') ;
            replace test4 = 0 if test4 == . ;
        } ;
        else { ;
            gen test4 = 0 ;
        } ;

        if `t5' <= `maxloopyear' { ;
            bysort country: egen test5 = total(nrtgrp`t5') ;
            replace test5 = 0 if test5 == . ;
        } ;
        else { ;
            gen test5 = 0 ;
        } ;

        tab urtgrp year if
            ( test3 != 0 & lgstgrp == 0 & _merge == 1 ) &
            ( test4 != 0 & lgstgrp == 0 & _merge == 1 ) &
            ( test5 != 0 & lgstgrp == 0 & _merge == 1 ) ;
        drop if
            ( test3 != 0 & lgstgrp == 0 & _merge == 1 ) &
            ( test4 != 0 & lgstgrp == 0 & _merge == 1 ) &
            ( test5 != 0 & lgstgrp == 0 & _merge == 1 ) ;
        drop test3 test4 test5 ;

        gen merge`loopyear' = _merge ;
        drop _merge ;
        save `masterD', replace ;

    } ;

} ;

use `masterD', clear ;

gen yrelease = 0 ;
forvalues loopyear = `maxloopyear'(-1)`minloopyear' { ;
    replace yrelease = `loopyear' if merge`loopyear' == 1 ;
} ;

drop slctd_rtgrp lgstgrp drpout_year maxgrp
     nrtgrp* drpout_year* slctd_urtgrp* slctd_uhid* merge* ;

save `masterD', replace ;
save "`out_path'/MasterD.dta", replace ;
display "MasterD.dta saved." ;


/* ============================================================
   H-FILES
   ============================================================ */

tempfile masterH ;
save `masterH', emptyok ;

forvalues loopyear = `maxloopyear'(-1)`minloopyear' { ;

    display " " ;
    display "============================================" ;
    display "H-FILE: PROCESSING YEAR `loopyear'..." ;
    display "============================================" ;

    local year_short = substr("`loopyear'", 3, 2) ;
    local filetype "H" ;

	clear ; 
    tempfile temp ;
    save `temp', emptyok ;

    foreach CC in EL ES FI HU IT PL SE { ;
		local CC2 `CC' ;
		if "`CC'" == "EL" & `loopyear' <= 2008 { ;
			local CC2 "GR" ;
		} ;
        local filepath "`csv_path'/`CC'/`loopyear'/UDB_l`CC2'`year_short'`filetype'.csv" ;
        display "  Trying: `filepath'" ;
        cap confirm file "`filepath'" ;
        if _rc != 0 { ;
            display as error "ERROR: file not found: `filepath'" ;
            error 601 ;
        } ;
        display "  File found, importing..." ;
        
		import delimited using "`filepath'", case(upper) asdouble clear ;
		cap tostring HB020, replace ; 
        append using `temp', force ;
        save `temp', replace ;
    } ;

    use `temp', clear ;

    foreach var of varlist _all { ;
        local new_var = lower("`var'") ;
        cap rename `var' `new_var' ;
    } ;

    tostring hb030, replace ;
    gen year    = hb010 ;
    gen hid     = hb030 ;
    gen country = hb020 ;
    sort year country hid ;
    duplicates report country year hid ;

    merge 1:1 year country hid using `dfile`loopyear'' ;
    keep if _merge == 3 ;
    drop _merge ;
    cap destring hb100, replace force ;

    if `loopyear' == `maxloopyear' { ;
        save `masterH', replace ;
    } ;
    else { ;
        merge 1:1 year uhid using `masterH' ;
        drop _merge ;
        save `masterH', replace ;
    } ;

} ;

use `masterH', clear ;
cap drop db010 db020 db030 db040 db040_f db060 db060_f db062 db062_f
         db070 db070_f db075 db075_f db095 db095_f db100 db100_f
         db110 db110_f nrtgrp* slctd_rtgrp drpout_year drpout_year*
         slctd_urtgrp* slctd_uhid* maxgrp lgstgrp db090 db090_f merge* ;

save `masterH', replace ;
save "`out_path'/MasterH.dta", replace ;
display "MasterH.dta saved." ;


/* ============================================================
   R-FILES
   ============================================================ */

forvalues loopyear = `maxloopyear'(-1)`minloopyear' { ;

    display " " ;
    display "============================================" ;
    display "R-FILE: PROCESSING YEAR `loopyear'..." ;
    display "============================================" ;

    local year_short = substr("`loopyear'", 3, 2) ;
    local filetype "R" ;

	clear ; 
    tempfile temp ;
    save `temp', emptyok ;

    foreach CC in EL ES FI HU IT PL SE { ;
		local CC2 `CC' ;
		if "`CC'" == "EL" & `loopyear' <= 2008 { ;
			local CC2 "GR" ;
		} ;
        local filepath "`csv_path'/`CC'/`loopyear'/UDB_l`CC2'`year_short'`filetype'.csv" ;
        display "  Trying: `filepath'" ;
        cap confirm file "`filepath'" ;
        if _rc != 0 { ;
            display as error "ERROR: file not found: `filepath'" ;
            error 601 ;
        } ;
        display "  File found, importing..." ;
        import delimited using "`filepath'", case(upper) asdouble clear ;
		cap tostring RB020, replace ;
		cap tostring RB245, replace ;
		cap tostring RB250, replace ;

        append using `temp', force ;
        save `temp', replace ;
    } ;

    use `temp', clear ;

    foreach var of varlist _all { ;
        local new_var = lower("`var'") ;
        cap rename `var' `new_var' ;
    } ;

    tostring rb030, replace format("%15.0f") ;
    tostring rb040, replace ;

    gen year    = rb010 ;
    gen hid     = rb040 ;
    gen pid     = rb030 ;
    gen country = rb020 ;
    sort year country hid ;
    duplicates report country year hid pid ;
    duplicates report country year pid ;

    merge m:1 year country hid using `dfile`loopyear'' ;
    keep if _merge == 3 ;
    drop _merge ;

    // NOTE (2026-07-10, tiinasav): substr(uhid,1,7) assumes a fixed 7-char
    // width - country (2) + rotation_groupstr (1 digit) + drpout_year (4) -
    // to strip hid back off uhid before appending pid. This silently
    // misaligns if rotation_groupstr is ever 2+ digits for some
    // country/year. See the file header for the fuller caveat on upid/uhid
    // (drpout_year, and hence upid/uhid, is release-window-dependent and
    // is not a safe cross-release tracking key - use raw pid/hid instead
    // when reconciling the SAME year across releases).
    gen suhid = substr(uhid, 1, 7) ;
    gen upid  = suhid + pid ;
    drop suhid ;

    tempfile rfile`loopyear' ;
    save `rfile`loopyear'', replace ;

} ;

display "Merging R files into masterR..." ;

use `rfile`maxloopyear'', clear ;

local yr = `maxloopyear' - 1 ;
local batch1end = `minloopyear' + 10 ;
if `batch1end' > `yr' { ;
    local batch1end = `yr' ;
} ;

forvalues loopyear = `yr'(-1)`batch1end' { ;
    merge 1:1 year upid uhid using `rfile`loopyear'' ;
    drop _merge ;
} ;
tempfile masterR ;
save `masterR', replace ;

if `batch1end' > `minloopyear' { ;
    local batch2end = `minloopyear' + 5 ;
    if `batch2end' > `batch1end' - 1 { ;
        local batch2end = `minloopyear' ;
    } ;
    local batch2start = `batch1end' - 1 ;

    use `masterR', clear ;
    forvalues loopyear = `batch2start'(-1)`batch2end' { ;
        merge 1:1 year upid uhid using `rfile`loopyear'' ;
        drop _merge ;
    } ;
    save `masterR', replace ;

    if `batch2end' > `minloopyear' { ;
        local batch3start = `batch2end' - 1 ;
        use `masterR', clear ;
        forvalues loopyear = `batch3start'(-1)`minloopyear' { ;
            merge 1:1 year upid uhid using `rfile`loopyear'' ;
            drop _merge ;
        } ;
        save `masterR', replace ;
    } ;
} ;

use `masterR', clear ;
egen upidnum = group(upid) ;

cap drop db010 db020 db030 db040 db040_f db060 db060_f db062 db062_f
         db070 db070_f db075 db075_f db095 db095_f db100 db100_f
         db110 db110_f nrtgrp* slctd_rtgrp drpout_year drpout_year*
         slctd_urtgrp* slctd_uhid* maxgrp lgstgrp db090 db090_f merge* ;

save `masterR', replace ;
save "`out_path'/MasterR.dta", replace ;
display "MasterR.dta saved." ;


/* ============================================================
   P-FILES
   ============================================================ */

forvalues loopyear = `maxloopyear'(-1)`minloopyear' { ;

    display " " ;
    display "============================================" ;
    display "P-FILE: PROCESSING YEAR `loopyear'..." ;
    display "============================================" ;

    local year_short = substr("`loopyear'", 3, 2) ;
    local filetype "P" ;

	clear ;
    tempfile temp ;
    save `temp', emptyok ;

    foreach CC in EL ES FI HU IT PL SE { ;
		local CC2 `CC' ;
		if "`CC'" == "EL" & `loopyear' <= 2008 { ;
			local CC2 "GR" ;
		} ;
        local filepath "`csv_path'/`CC'/`loopyear'/UDB_l`CC2'`year_short'`filetype'.csv" ;
        display "  Trying: `filepath'" ;
        cap confirm file "`filepath'" ;
        if _rc != 0 { ;
            display as error "ERROR: file not found: `filepath'" ;
            error 601 ;
        } ;
        display "  File found, importing..." ;
		import delimited using "`filepath'", case(upper) asdouble clear ;
		cap tostring PB020, replace ;
		cap tostring PB230, replace ;
		cap tostring PB240, replace ;

		cap destring PY092G_F PY102G_F PY103G_F PY112G_F PY122G_F PY132G_F PY133G_F PY143G_F, ignore("**") replace ; /* added 2021; cap for pre-2021 files */
		append using `temp', force ;
        save `temp', replace ;
    } ;

    use `temp', clear ;

    foreach var of varlist _all { ;
        local new_var = lower("`var'") ;
        cap rename `var' `new_var' ;
    } ;

    tostring pb030, replace format("%15.0f") ;
    gen year    = pb010 ;
    gen pid     = pb030 ;
    gen country = pb020 ;
    sort year country pid ;
    duplicates report year country pid ;

    merge 1:m year country pid using `rfile`loopyear'' ;
    keep if _merge == 3 ;
    drop _merge ;

    duplicates drop year country pid, force ;

    tempfile pfile`loopyear' ;
    save `pfile`loopyear'', replace ;

} ;

display "Merging P files into masterP..." ;

use `pfile`maxloopyear'', clear ;

local yr = `maxloopyear' - 1 ;
local batch1end = `minloopyear' + 10 ;
if `batch1end' > `yr' { ;
    local batch1end = `yr' ;
} ;

forvalues loopyear = `yr'(-1)`batch1end' { ;
    merge 1:1 year upid country uhid using `pfile`loopyear'' ;
    drop _merge ;
} ;
tempfile masterP ;
save `masterP', replace ;

if `batch1end' > `minloopyear' { ;
    local batch2end = `minloopyear' + 5 ;
    if `batch2end' > `batch1end' - 1 { ;
        local batch2end = `minloopyear' ;
    } ;
    local batch2start = `batch1end' - 1 ;

    use `masterP', clear ;
    forvalues loopyear = `batch2start'(-1)`batch2end' { ;
        merge 1:1 year upid country uhid using `pfile`loopyear'' ;
        drop _merge ;
    } ;
    save `masterP', replace ;

    if `batch2end' > `minloopyear' { ;
        local batch3start = `batch2end' - 1 ;
        use `masterP', clear ;
        forvalues loopyear = `batch3start'(-1)`minloopyear' { ;
            merge 1:1 year upid country uhid using `pfile`loopyear'' ;
            drop _merge ;
        } ;
        save `masterP', replace ;
    } ;
} ;

use `masterP', clear ;
cap drop rb010 rb020 rb030 rb040 rb060 rb060_f rb062 rb062_f rb063 rb063_f
         rb064 rb064_f rb070 rb070_f rb080 rb080_f rb090 rb090_f rb100 rb100_f
         rb110 rb110_f rb120 rb120_f rb140 rb140_f rb150 rb150_f rb160 rb160_f
         rb170 rb170_f rb180 rb180_f rb190 rb190_f rb200 rb200_f rb210 rb210_f
         rb220 rb220_f rb230 rb230_f rb240 rb240_f rb245 rb245_f rb250 rb250_f
         rb260 rb260_f rb270 rb270_f rx010 rx020 hid db010 db020 db030 db040
         db040_f db060 db060_f db062 db062_f db070 db070_f db075 db075_f
         db095 db095_f db100 db100_f db110 db110_f drpout_year* slctd_urtgrp*
         slctd_uhid* merge* nrtgrp* lgstgrp maxgrp drpout_year slctd_rtgrp ;

save `masterP', replace ;
save "`out_path'/MasterP.dta", replace ;
display "MasterP.dta saved." ;


/* ============================================================
   RESCALE WEIGHTS IN R FILE
   ============================================================ */

display "Rescaling weights in R file..." ;

use "`pop_path'", clear ;

merge 1:m country year using `masterR' ;
drop if _merge == 1 ;
drop _merge ;

bysort year country: egen wcountry = total(rb060) ;
bysort year country urtgrp: egen wgroup = total(rb060) ;
gen rscale = wgroup / wcountry ;
gen rb060s = rscale * rb060 ;

gen test1 = (wcountry - pop) / pop ;
bysort year country: egen test2 = total(rb060s) ;
gen smwrate60 = (test2 - pop) / pop ;
tab country, summarize(smwrate60) ;
tab year,    summarize(rscale) ;
drop test1 test2 wgroup wcountry ;

bysort upid: egen lrb064 = max(rb064) ;
bysort year country: egen lwcountry = total(lrb064) ;
bysort year country urtgrp: egen lwgroup = total(lrb064) ;
gen lrscale = lwgroup / lwcountry ;
gen rb064s  = lrscale * lrb064 ;

gen test1 = (lwcountry - pop) / pop ;
bysort year country: egen test2 = total(rb064s) ;
gen smwrate64 = (test2 - pop) / pop ;
tab country, summarize(smwrate64) ;
tab year,    summarize(lrscale) ;
drop test1 test2 lwgroup lwcountry ;

save "`out_path'/MasterR.dta", replace ;
display "MasterR.dta (weights rescaled) saved." ;


/* ============================================================
   RESCALE WEIGHTS IN P FILE
   ============================================================ */

display "Rescaling weights in P file..." ;

use "`pop_path'", clear ;

merge 1:m country year using `masterP' ;
drop if _merge == 1 ;
drop _merge ;

bysort year country: egen wcountry = total(pb080) ;
bysort year country urtgrp: egen wgroup = total(pb080) ;
gen pscale = wgroup / wcountry ;
gen pb080s = pscale * pb080 ;

gen test1 = (wcountry - pop) / pop ;
bysort year country: egen test2 = total(pb080s) ;
gen smwrate80 = (test2 - pop) / pop ;
tab country, summarize(smwrate80) ;
tab year,    summarize(pscale) ;
drop test1 test2 wgroup wcountry ;

save "`out_path'/MasterP.dta", replace ;
display "MasterP.dta (weights rescaled) saved." ;


/* ============================================================
   DONE
   ============================================================ */

display " " ;
display as result "All done. Output files in `out_path':" ;
display as result "  MasterD.dta" ;
display as result "  MasterH.dta" ;
display as result "  MasterR.dta" ;
display as result "  MasterP.dta" ;
