/*******************************************************************************
* PROJECT:              SimPathsFI
* DO-FILE NAME:         dc_check_rows_FI.do
* DESCRIPTION:          Checks that the person-year data in memory has no
*                       empty rows and one row per person and wave.
********************************************************************************
* COUNTRY:              FI
* DATA:                 EU-SILC panel dataset (02 onward)
* AUTHORS:              Tiina Sävilammi
* LAST UPDATE:          December 2026 TS
********************************************************************************
* NOTES:                FI adaptation (2026-12-21, tiinasav): no PL counterpart.
*                       Added at the user's request, to check after each merge
*                       that could add rows that none was added.
*
*                       USAGE (the data stays in memory and is not changed,
*                       sort order included):
*                           do "$dir_do/dc_check_rows_FI.do" "<label>"
*                           do "$dir_do/dc_check_rows_FI.do" "<label>" bu
*                       <label> names the place in the log, e.g. "02: after
*                       the mother merge". With bu, idbenefitunit must also
*                       be filled (03 onward).
*                       The label must not contain a comma: do reads the
*                       text after a comma as its own options, even inside
*                       the quotes ("option after not allowed", r(198), on a
*                       real run on 2026-12-21). Leave out apostrophes too.
*
*                       The run stops (r(459)) after listing up to 20 rows if
*                         - a row has no idperson, swv or idhh (or, with bu,
*                           no idbenefitunit). A merge whose using-only rows
*                           are kept, e.g. by a bare "drop _merge", adds rows
*                           like this: only the merge keys are filled. A real
*                           run stopped on 11 such rows in 02 on 2026-12-21
*                           (CHANGES_TO_CODE.md, entry 1011);
*                         - idperson and swv do not identify the rows.
*
*                       Why a do-file and not a program in 00A: the master
*                       00_master_data_set_construction_FI.do runs
*                       "clear all" after 00A, and that drops programs.
*******************************************************************************/

args dcr_label dcr_bu

local dcr_vars "idperson swv idhh"
if "`dcr_bu'" == "bu" local dcr_vars "`dcr_vars' idbenefitunit"
foreach v of local dcr_vars {
    capture confirm variable `v'
    if _rc != 0 {
        display as error "dc_check_rows_FI.do (`dcr_label'): variable `v' not found."
        exit 111
    }
}
local dcr_cond : subinstr local dcr_vars " " ", ", all
local dcr_cond "missing(`dcr_cond')"

quietly count if `dcr_cond'
local dcr_nbad = r(N)
if `dcr_nbad' > 0 {
    display as error "dc_check_rows_FI.do (`dcr_label'): `dcr_nbad' row(s) with a missing `dcr_vars'. These are empty rows, e.g. from a merge that kept its using-only rows. First rows:"
    preserve
        quietly keep if `dcr_cond'
        list `dcr_vars' in 1/`=min(20, _N)', sep(0) noobs
    restore
    exit 459
}

capture isid idperson swv
if _rc != 0 {
    display as error "dc_check_rows_FI.do (`dcr_label'): idperson and swv do not identify the rows. First duplicates:"
    preserve
        quietly duplicates tag idperson swv, generate(dcr_dup)
        quietly keep if dcr_dup > 0
        sort idperson swv
        list `dcr_vars' in 1/`=min(20, _N)', sep(0) noobs
    restore
    exit 459
}

display as text "dc_check_rows_FI.do (`dcr_label'): " as result _N as text " rows, none empty, one row per idperson and swv."
