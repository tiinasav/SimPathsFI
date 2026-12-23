***************************************************************************************
* PROJECT: ESPON: construct a cross-sectional panel dataset deom EU-SILC database
* AUTHORS: Zhechun He, Daria Popova (PL original), Tiina Sävilammi
* LAST UPDATE: December 2026
* **************************************************************************************
// FI adaptation (2026-09-28, tiinasav): FI version of PL's own
// add_original_SILC_vars.do. PL adds self-rated health to its EUROMOD
// input data by reading PH010 from its original EU-SILC cross-sectional
// P-file and saving it by id (temp_dhe.dta), which script 1 merges on.
// FI takes dhe from the SimPaths panel instead (FI_pooled_ipop.dta, built
// by data_construction/FI, the same file the 0X_reg_*_FI.do regressions
// use), wave ls_health_panel_year (00A: 2022), and merges it the same way,
// by id (user decision 2026-09-28). The panel's own ids are GESIS's
// upid/uhid, but the EU-SILC person id rb030 is their last digits, and
// that is EUROMOD's idperson (EUROMOD's data requirement document:
// idperson = rb030). labour_supply/test_id_match_euromod_panel_FI.do
// confirmed the link on real data (2026-09-28): EUROMOD FI_2022_b1 against
// panel wave 2022 matched 20,551 of the panel's 20,585 persons, every
// match with the same sex and a consistent age, and 8,653 of 8,653 panel
// households, all in the same region.
// The panel's dhe is PH010 reverse-coded exactly as PL's recode below, for
// the interviewed respondent; for the other adults (FI's selected-respondent
// design: PH010 is asked of one person 16+ per household) it is the
// panel's own imputation (gologit2 with a random draw,
// 02_create_variables_FI.do), flagged flag_dhe_imp == 1. That flag is
// carried along (as fi_dhe_imp) so script 1 can fit its own fill-in model
// on interviewed respondents only. Children have dhe = -9 in the panel
// (PH010 is not asked of them) and are left missing, as in PL. Reads the
// panel only - never writes to it.
version 14
clear
set logtype smcl
set more off
set mem 200m
set type double

// FI adaptation (2026-09-28, tiinasav): PL reads its P-file here (insheet
// using ".../EU-SILC-2019-orig/UDB_cPL19P.csv") and builds idhh/idperson
// from px030/pb030; FI reads its panel wave instead (see the note above).
// The panel wave must be the EUROMOD dataset's own collection year (the
// 4 characters after "FI_" in its name): the ids stay the same from year
// to year, so another wave would still match the persons who were in the
// panel that year - silently, with that year's health.
local fi_em_year = substr("${file_input}", 4, 4)
if "`fi_em_year'" != "${ls_health_panel_year}" {
    display as error "add_original_SILC_vars.do: ls_health_panel_year (${ls_health_panel_year}) is not the collection year of file_input (${file_input}: `fi_em_year') - set both in 00A_master_conditions_FI.do."
    exit 198
}
local fi_panel "${dir_input_data}/${country}_pooled_ipop.dta"
capture confirm file "`fi_panel'"
if _rc != 0 {
    display as error "add_original_SILC_vars.do: FI panel not found: `fi_panel' - run data_construction/FI (00_master_data_set_construction_FI.do) first."
    exit 601
}
// FI adaptation (2026-10-16, tiinasav): l1_les_c4 too - the activity
// status of the previous wave (02_create_variables_FI.do: l.les_c4 by the
// panel's person id), for fi_ls_unemp_alt.ado's eligibility by the previous
// wave (00A's ls_ub_elig_lag; see the end of this file).
capture describe l1_les_c4 using "`fi_panel'"
if _rc != 0 {
    display as error "add_original_SILC_vars.do: l1_les_c4 not in the FI panel `fi_panel' - rerun data_construction/FI (02 keeps it)."
    exit 111
}
// FI adaptation (2026-11-11, tiinasav): with 00A's ls_ub_lag_wage prev,
// also l1_ypl_ub_mnth - the previous wave's employee cash income per month
// worked (data_construction/FI 02; at panel wave 2022 the income of 2020),
// the wage basis of fi_ls_unemp_alt.ado's rule 5 (user decision
// 2026-11-11, the L1-L7 work; the default since 2026-11-20).
local fi_wagevar ""
if lower(trim("${ls_ub_lag_wage}")) == "prev" {
    capture describe l1_ypl_ub_mnth using "`fi_panel'"
    if _rc != 0 {
        display as error "add_original_SILC_vars.do: l1_ypl_ub_mnth not in the FI panel `fi_panel' - rerun data_construction/FI (02 keeps it since 2026-11-11, CHANGES_TO_CODE.md entry 924), or set ls_ub_lag_wage ft."
        exit 111
    }
    local fi_wagevar "l1_ypl_ub_mnth"
}
// FI adaptation (2026-11-30, tiinasav): les_c4 too - the wave's own
// self-reported activity status, for 00A's ls_lhw_selfrep (see the end of
// this file).
use swv idperson dhe flag_dhe_imp dag les_c4 l1_les_c4 `fi_wagevar' if swv == ${ls_health_panel_year} using "`fi_panel'", clear
qui count
if r(N) == 0 {
    display as error "add_original_SILC_vars.do: the FI panel has no wave swv == ${ls_health_panel_year} (ls_health_panel_year in 00A_master_conditions_FI.do)."
    exit 2000
}
display in y "FI panel wave ${ls_health_panel_year} - number of observations: " r(N)

// FI adaptation (2026-09-28, tiinasav): EUROMOD's idperson (= rb030) from
// the panel's idperson. The panel's idperson is upid destrung
// (02_create_variables_FI.do): upid = country (2 letters) + rotation group
// (1 digit) + dropout year (4 digits) + rb030 (eusilcpanel_loop.do), and
// destring removed the letters, so rb030 is the digits from the 6th on.
// Checked here rather than assumed: digits 2-5 must read as a year (they
// would not if a rotation group ever had 2 digits), and the result must be
// unique within the wave. PL merges on idhh and idperson; FI on idperson
// alone - it is unique and already contains the household id
// (rb030 = db030 * 100 + member number), while the panel's idhh is
// reassigned for some children (03, 05).
gen str20 fi_idp_str = string(idperson, "%20.0f")
gen fi_dropout_year = real(substr(fi_idp_str, 2, 4))
qui count if !inrange(fi_dropout_year, 2000, 2100)
if r(N) > 0 {
    display as error "add_original_SILC_vars.do: " r(N) " panel idperson values do not have the expected layout (rotation group, 4-digit dropout year, rb030) - cannot recover rb030."
    exit 459
}
gen double fi_rb030 = real(substr(fi_idp_str, 6, .))
capture isid fi_rb030
if _rc != 0 {
    display as error "add_original_SILC_vars.do: the recovered rb030 is not unique in panel wave ${ls_health_panel_year}."
    exit 459
}
drop idperson fi_idp_str fi_dropout_year
rename fi_rb030 idperson
sort idperson

/**********************************Health status*******************************/
/*fre PH010
PH010 -- PH010

Freq.	Percent	Valid	Cum.

Valid
1            1543	10.28	11.92	11.92
2            4769	31.79	36.84	48.76
3            4503	30.01	34.79	83.55
4            1582	10.54	12.22	95.77
5             547	3.65	4.23	100.00
Total       12944	86.28	100.00
Missing .            2059	13.72
Total               15003	100.00

code negative values to missing, reverse code so 5 = excellent and higher number means better health
*/

// FI adaptation (2026-09-28, tiinasav): the panel's dhe is already coded
// as PL's recode of PH010 gives it (1 Poor, 2 Fair, 3 Good, 4 Very good,
// 5 Excellent - 02_create_variables_FI.do), so PL's recode is not needed;
// only the panel's -9 (children) becomes missing.
replace dhe = . if dhe < 0
gen byte fi_dhe_imp = flag_dhe_imp if dhe < .
lab var fi_dhe_imp "=1 if the panel's dhe is the panel's own imputation (not interviewed)"
display in y "Panel dhe by source, persons ${age_becomes_semi_responsible}+ (fi_dhe_imp: 0 interviewed, 1 imputed by the panel):"
tab dhe fi_dhe_imp if dag >= ${age_becomes_semi_responsible}, missing // FI adaptation (2026-09-29, tiinasav): PH010 age from 00A
la var dhe "Health status"
// FI adaptation (2026-10-16, tiinasav): no PL counterpart. The previous
// wave's activity status for fi_ls_unemp_alt.ado (00A's ls_ub_elig_lag):
// temp_l1_emp = 1 employed or self-employed (les_c4 1), 0 student, not
// employed or retired (2-4), missing if the person is not in the previous
// wave (new rotation group, attrition). Measured a year before the hours of
// the EUROMOD data, so not by the observed choice. The temp_ prefix keeps
// it out of the EUROMOD input (script 1 drops temp* before the export).
gen byte temp_l1_emp = cond(l1_les_c4 == 1, 1, cond(inrange(l1_les_c4, 2, 4), 0, .))
lab var temp_l1_emp "=1 if employed in the previous panel wave (l1_les_c4), missing if not in it"
display in y "Previous wave's activity status, persons ${age_becomes_semi_responsible}+ of panel wave ${ls_health_panel_year} (temp_l1_emp: 1 employed, 0 not, . not in the previous wave):"
tab temp_l1_emp if dag >= ${age_becomes_semi_responsible}, missing
// FI adaptation (2026-11-11, tiinasav): temp_l1_wage = the previous
// wave's monthly wage (above), missing if not in the panel's previous wave,
// not asked for (ls_ub_lag_wage ft) or not above 0.
gen double temp_l1_wage = .
if "`fi_wagevar'" != "" {
    replace temp_l1_wage = l1_ypl_ub_mnth if l1_ypl_ub_mnth > 0 & !missing(l1_ypl_ub_mnth)
    display in y "Previous wave's monthly wage (temp_l1_wage, EUR), persons employed in the previous wave:"
    summarize temp_l1_wage if temp_l1_emp == 1, detail
    quietly count if temp_l1_emp == 1 & missing(temp_l1_wage)
    display in y "Employed in the previous wave without it (missing or 0): " r(N)
}
lab var temp_l1_wage "Previous panel wave's employee income per month worked (EUR), ls_ub_lag_wage prev"
// FI adaptation (2026-11-30, tiinasav): no PL counterpart. The wave's own
// activity status for 00A's ls_lhw_selfrep (script 1): temp_sr_emp = 1
// self-reported employed or self-employed (les_c4 1), 0 student, not
// employed or retired (2-4), missing if not known (les_c4 -9). The same
// interview as EUROMOD's hours; the starting population's definition of
// working (02_create_variables_FI.do).
gen byte temp_sr_emp = cond(les_c4 == 1, 1, cond(inrange(les_c4, 2, 4), 0, .))
lab var temp_sr_emp "=1 if self-reported employed in the panel wave (les_c4 1), 0 if not (2-4)"
display in y "Self-reported activity status, persons ${age_becomes_semi_responsible}+ of panel wave ${ls_health_panel_year} (temp_sr_emp: 1 employed, 0 not, . not known):"
tab temp_sr_emp if dag >= ${age_becomes_semi_responsible}, missing
// FI adaptation (2026-12-01, tiinasav): no PL counterpart. The person's
// age at the interview (the panel wave's dag), for 00A's ls_child_terms:
// script 1 takes the age of each person's youngest child from it, the age
// the starting population has (EUROMOD's dag is the age at the end of the
// income year). Missing if the panel has none (-9).
gen int temp_pan_dag = dag if dag >= 0 & !missing(dag)
lab var temp_pan_dag "Age at the interview, panel wave ${ls_health_panel_year}"
keep idperson dhe fi_dhe_imp temp_l1_emp temp_l1_wage temp_sr_emp temp_pan_dag
sort idperson
fi_save "${local_data}/temp_dhe.dta", replace // FI adaptation (2026-09-28, tiinasav): PL's own data folder path; FUSE-safe fi_save
