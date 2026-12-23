**************************************************************************
*           EUROMOD donors: the input data with the flexible persons
*           in work or out of work the whole year, as in the labour
*           supply alternatives (for SimPaths' donor set)
* AUTHORS:     Tiina Sävilammi
* LAST UPDATE: December 2026
************************************************************************
// FI adaptation (2026-12-07, tiinasav): no PL counterpart (user decisions
// 2026-12-07). SimPaths imputes taxes and benefits from EUROMOD donors
// (input/FI/EUROMODoutput/fi_<year>_std.txt): each simulated benefit unit
// gets a donor's disposable income, or the donor's ratio of disposable to
// original income (DonorTaxImputation.java). The labour supply models are
// estimated on hours alternatives in which a flexible person works the
// hours of the alternative the whole year, or is out of work the whole
// year with the unemployment benefit of fi_ls_unemp_alt.ado. EUROMOD's
// input data has the observed part-year situations instead (earnings of a
// few months, unemployment benefit for some months), so a donor at 40
// hours could have the income of 3 months of work. This script builds a
// copy of the EUROMOD input data in which the flexible persons are made
// full-year as the labour supply alternatives are; R then runs EUROMOD's
// systems on it (tools/euromod_donor_run_FI.R, INPUT_FILE), and the
// outputs replace the donor files. The output files themselves are not
// edited: EUROMOD must compute the taxes and benefits from the changed
// input, or disposable and original income would not match.
//
// Persons changed: the flexible persons of script 1 (std singles and
// couples), i.e. temp_singles or temp_couples - ages age_seek_employment
// to age_force_retire, not a pensioner, student or disabled (les not 4,
// 6, 8); the adult children of the second chain are among them. Everyone
// else is exported unchanged. Unlike script 1, nobody is dropped: the
// households without a panel link and Aland stay (user decision 2,
// 2026-12-07), and so do the recipients whose family leave takes the
// whole year (user decision 4).
//
// Rules, in this order (user decisions 2026-12-07):
//   1. Hours (lhw), as script 1: with 00A's ls_lhw_selfrep 1 the hours
//      EUROMOD imputed (lhw_f 4) of a person who reported not being
//      employed in the panel wave (temp_sr_emp 0) are 0; hours above 0
//      with no earnings (yem + yse = 0) are 0 (script 1's "lhw = 0 if
//      temp_obs_wage == 0").
//   2. Earnings at hours above 0 (decision 1): yem x 12 / liwmy, and
//      yse x 12 / liwmy when les = 2 (self-employed), so the observed
//      monthly earnings level holds for the whole year. A floor case
//      (liwmy 1 with no full- or part-time work months, liwftmy +
//      liwptmy = 0: EUROMOD's data puts liwmy at least 1 when there are
//      earnings) gets the 08 wage of script 1 (afterheckman.dta's yivwg,
//      where ls_wage08 = 1) x lhw x weeks_per_month (x ls_ptf under
//      ls_java_min_hours_ft hours, as script 1's alternatives) in the major
//      income source (temp_em: yem, temp_se: yse), the other source 0.
//      A floor case without the 08 wage keeps its observed earnings.
//   3. Earnings at 0 hours: 0, as in the 0-hour alternative (additional
//      point 1).
//   4. Unemployment benefits: fi_ls_unemp_alt.ado with 00A's settings as
//      they are (decision 3) - hours above 0: no benefit, liwmy 12; 0 hours:
//      the rules of the previous panel wave's status (5, 6, 9 with the
//      current settings). The previous wave's status, where missing, and
//      fund membership are drawn here, by fi_ls_unemp_alt itself (seeds
//      ls_seed and ls_seed + 1), not taken from the labour supply files
//      (user's answer to additional point 2). The rules' constants are the
//      ones of policy_year (FI_2021) for every EUROMOD system, as in the
//      labour supply pipeline.
//      Wage basis of rule 5: fi_ls_unemp_alt looks for the earnings of the
//      full-time alternative, which a donor (one row per person) does not
//      have. Where the program leaves the basis to that row, this script
//      sets it to what the full-time row would hold in script 1: 0 for the
//      self-employed (temp_se), else the 08 wage x the full-time
//      representative hours lhw_rep_2_<sex> x weeks_per_month (x
//      ati_<year - 1> / ati_<year> with ls_ub_lag_wage prev).
//   5. Family benefits: fi_ls_family_alt.ado itself, the program of the
//      labour supply pipeline, so the donors follow the same rules as the
//      hours alternatives (the family leave is the whole year or none): at
//      hours above 0 no parental allowance or home care allowance (bma,
//      bmamy, bcc, bccmy 0) and the earnings of rule 2 for the whole year;
//      at 0 hours the own observed parental allowance months and the home
//      care allowance for the rest of the year to one parent with a child
//      aged 1-2 (00A's ls_fam_bcc_base), and the unemployment benefit
//      months cut so that all months add up to at most 12. One row per
//      person here, so a household is one household alternative of the
//      program.
//      FI adaptation (2026-12-08, tiinasav): the rule of the user's test of
//      2026-12-07 (then ls_fam_alt 1 with ls_fam_months "full") is the only
//      rule since the user decision of 2026-12-08 (CHANGES 943). The rule
//      of ls_fam_alt 2 written out here before (leave months L kept at
//      every hours alternative, earnings x (12 - L) / 12, hours 0 with L =
//      12) was removed; commit 2f6d705 still has it.
//   6. yse into EUROMOD FI's parts (ls_yse_parts) by fi_yse_parts.ado,
//      for the persons whose yse changed only.
// The work history liwwh stays in months (fi_ls_unemp_alt reads it in
// years, so it is divided by 12 for that call and restored afterwards).
// The columns and the row order are those of the input file, and the
// values of every column the rules above do not change are exported as
// they were imported (asdouble).
//
// Needs: 00A_master_conditions_FI.do in the same Stata session, and the
// files script 1 of the labour supply pipeline (FI master-elast.do) writes
// to ${dir_reg_data}/labour_supply from the same EUROMOD dataset
// (file_input) with ls_debug_share 1: temp_dhe.dta (panel wave status
// and wage) and afterheckman.dta (the 08 wage). FI master-elast.do need not
// be run in the same session: its globals that this script uses are
// derived here as the master derives them when they are not set.
//
// Usage (Stata on the Linux server, after 00A_master_conditions_FI.do):
//   do "${dir_work}/labour_supply/do-files_FI/donors_fullyear_FI.do"
// Output:
//   ${em_models}/Input/${file_input}${don_fy_suffix}.txt   EUROMOD input
//   ${dir_reg_data}/labour_supply/donors_fy_persons_FI.dta  one row per
//       person: the changed variables before and after, and the rules
//   ${dir_reg_data}/labour_supply/donors_fy_persons_FI.csv  the groups
//       for tools/euromod_donor_compare_FI.R
//   ${dir_reg_log}/labour_supply/donors_fullyear_FI.log
// Then tools/euromod_donor_run_FI.R with INPUT_FILE set to the output
// file runs the systems; its own end lists the steps into SimPaths.

version 16
capture log close don_fy

* ---- globals --------------------------------------------------------------
local missing_globals ""
foreach g in dir_work dir_reg_data dir_reg_log em_models file_input policy_year age_seek_employment age_force_retire age_form_partnership weeks_per_month ls_java_min_hours_ft ls_yse_parts ls_lhw_selfrep ls_unemp_alt ls_fam_bcc_base ls_fam_flag_eur ls_debug_share ls_seed ls_em_region_var fi_hrs_cat_cutoffs max_hours_java don_fy_suffix {
    if "${`g'}" == "" local missing_globals "`missing_globals' `g'"
}
if "`missing_globals'" != "" {
    display as error "donors_fullyear_FI.do: required global(s) not set:`missing_globals' - run 00A_master_conditions_FI.do first."
    exit 198
}
* the unemployment benefit rule: 1 (or 0, observed benefits kept) - 2 needs
* the adjusted benefit of EUROMOD runs on the part-time alternatives
if !inlist("${ls_unemp_alt}", "0", "1") {
    display as error "donors_fullyear_FI.do: ls_unemp_alt = ${ls_unemp_alt} in 00A_master_conditions_FI.do; the donors are built for 0 or 1 only (2 adjusts the part-time alternatives' benefit with extra EUROMOD runs, which a donor does not have)."
    exit 198
}
* afterheckman.dta must cover the whole data
if "${ls_debug_share}" != "1" {
    display as error "donors_fullyear_FI.do: ls_debug_share = ${ls_debug_share} in 00A_master_conditions_FI.do; script 1 must have been run on the full data (1), as the 08 wage comes from its afterheckman.dta."
    exit 198
}

* paths: FI master-elast.do's globals where they are set, else the same paths
local dl "${local_data}"
if "`dl'" == "" local dl "${dir_reg_data}/labour_supply"
local emin "${em_original}"
if "`emin'" == "" local emin "${em_models}/Input"
local lg "${log}"
if "`lg'" == "" local lg "${dir_reg_log}/labour_supply"
local fin "`emin'/${file_input}.txt"
local fout "`emin'/${file_input}${don_fy_suffix}.txt"
capture mkdir "`lg'"
capture adopath ++ "${dir_work}/labour_supply/do-files_FI/ADO"

* the full-time representative hours of FI master-elast.do (lhw_rep_2_0,
* lhw_rep_2_1), with the master's formula when the master has not been run
* in this session (fi_ls_unemp_alt.ado needs them)
local nwc = wordcount("${fi_hrs_cat_cutoffs}") + 1
local c1 : word 1 of ${fi_hrs_cat_cutoffs}
local mn2 = `c1' + 1
local mx2 = ${max_hours_java}
if `nwc' > 2 {
    local c2 : word 2 of ${fi_hrs_cat_cutoffs}
    local mx2 = `c2'
}
local don_ft = floor((`mn2' + `mx2') / 2)
foreach g in 0 1 {
    if "${lhw_rep_2_`g'}" == "" global lhw_rep_2_`g' = `don_ft'
}

fi_log_using "`lg'/donors_fullyear_FI.log", replace text name(don_fy)
display as text "donors_fullyear_FI.do, `c(current_date)' `c(current_time)'"
display as text "Input:  `fin'"
display as text "Output: `fout'"
display as text "Full-time representative hours (lhw_rep_2_0 / lhw_rep_2_1): ${lhw_rep_2_0} / ${lhw_rep_2_1}"

foreach f in "`fin'" "`dl'/temp_dhe.dta" "`dl'/afterheckman.dta" {
    capture confirm file "`f'"
    if _rc != 0 {
        display as error "donors_fullyear_FI.do: file not found: `f'"
        if strpos("`f'", ".dta") > 0 display as error "Script 1 of the labour supply pipeline (FI master-elast.do) writes it; run it first with file_input ${file_input}."
        log close don_fy
        exit 601
    }
}
if "`fin'" == "`fout'" {
    display as error "donors_fullyear_FI.do: don_fy_suffix is empty - the output would overwrite the EUROMOD input data, which the labour supply pipeline reads."
    log close don_fy
    exit 198
}

* ---- the EUROMOD input data -------------------------------------------------
* the header line, to check that the import keeps every column name
tempname fh
file open `fh' using "`fin'", read text
file read `fh' don_hdr
file close `fh'
local don_hdr : subinstr local don_hdr "`=char(9)'" " ", all
local don_hdr : subinstr local don_hdr "`=char(13)'" "", all
local don_hdr : list retokenize don_hdr

* asdouble: values of the columns not changed are exported as they were read
import delimited "`fin'", clear delimiters(tab) varnames(1) case(preserve) asdouble
unab orig : _all
local same : list don_hdr === orig
if `same' != 1 {
    display as error "donors_fullyear_FI.do: the imported column names differ from the header of `fin' - the export would not keep the input's columns."
    local d1 : list don_hdr - orig
    local d2 : list orig - don_hdr
    display as error "Only in the header: `d1'"
    display as error "Only after import: `d2'"
    log close don_fy
    exit 459
}
local n_cols : word count `orig'
quietly ds, has(type string)
if "`r(varlist)'" != "" {
    display as error "donors_fullyear_FI.do: column(s) read as text, which EUROMOD would drop: `r(varlist)'"
    log close don_fy
    exit 459
}
local n_obs = _N
display as text "Imported `n_obs' persons and `n_cols' columns."
isid idperson

local fi_req "idhh idperson idpartner dag dgn les deh dwt ${ls_em_region_var} lhw yem yse liwmy liwftmy liwptmy liwwh lunmy bunmy yempv bunct bunnc bunmt bunctmy bunncmy bunmtmy bma bmamy bcc bccmy ${ls_yse_parts}"
if ${ls_lhw_selfrep} == 1 local fi_req "`fi_req' lhw_f"
// FI adaptation (2026-12-07, tiinasav): fi_ls_family_alt.ado finds the
// children by their mother and father ids
local fi_req "`fi_req' idmother idfather"
local fi_miss ""
foreach v of local fi_req {
    capture confirm variable `v'
    if _rc != 0 local fi_miss "`fi_miss' `v'"
}
if "`fi_miss'" != "" {
    display as error "donors_fullyear_FI.do: variable(s) not in the EUROMOD input data:`fi_miss'"
    log close don_fy
    exit 111
}
foreach v of local orig {
    if substr("`v'", 1, 5) == "temp_" {
        display as error "donors_fullyear_FI.do: the input data has a column `v'; this script's working variables start with temp_. Rename them here before running."
        log close don_fy
        exit 459
    }
}

gen long temp_don_ord = _n
* the values before the rules, for the checks and the person file; the
* variables the rules change in double storage (a column of whole numbers
* is imported as an integer type, and x 12 / liwmy would be truncated)
foreach v in lhw yem yse liwmy liwwh dag lunmy bunmy yempv bunct bunnc bunmt bunctmy bunncmy bunmtmy {
    gen double temp_don0_`v' = `v'
    quietly recast double `v'
}
foreach p of global ls_yse_parts {
    gen double temp_don0_`p' = `p'
    quietly recast double `p'
}

* ---- panel wave status and wage (script 1's temp_dhe.dta) --------------------
capture noisily merge 1:1 idperson using "`dl'/temp_dhe.dta", keep(master match) keepusing(temp_l1_emp temp_l1_wage temp_sr_emp) gen(temp_don_mpan)
if _rc != 0 {
    display as error "donors_fullyear_FI.do: temp_dhe.dta could not be merged by idperson with temp_l1_emp, temp_l1_wage and temp_sr_emp - rerun script 1 (add_original_SILC_vars.do of 2026-11-30 or later writes them)."
    log close don_fy
    exit 459
}

* ---- the 08 wage (script 1's afterheckman.dta) -------------------------------
preserve
    use idperson yivwg ls_ptf ls_wage08 using "`dl'/afterheckman.dta", clear
    capture isid idperson
    if _rc != 0 {
        display as error "donors_fullyear_FI.do: idperson is not unique in afterheckman.dta."
        log close don_fy
        exit 459
    }
    rename (yivwg ls_ptf ls_wage08) (temp_don_w08 temp_don_ptf temp_don_has08)
    tempfile w08
    save `w08'
restore
merge 1:1 idperson using `w08', gen(temp_don_mls)
quietly count if temp_don_mls == 2
if r(N) > 0 {
    display as error "donors_fullyear_FI.do: " r(N) " persons of afterheckman.dta are not in `fin' - afterheckman.dta comes from another EUROMOD dataset or an older run. Rerun script 1 with file_input ${file_input}."
    log close don_fy
    exit 459
}
quietly replace temp_don_has08 = 0 if missing(temp_don_has08) | missing(temp_don_w08) | temp_don_w08 <= 0
sort temp_don_ord

* ---- the flexible persons, as script 1 --------------------------------------
* script 1 sets the age of a partnered person under age_form_partnership to
* it before the flags; here only for the flags and fi_ls_unemp_alt (dag is
* restored before the export)
quietly replace dag = ${age_form_partnership} if dag < ${age_form_partnership} & idpartner > 0
gen byte temp_don_wa = (dag >= ${age_seek_employment} & dag <= ${age_force_retire})
gen byte temp_don_ok = (temp_don_wa == 1 & les != 6 & les != 8 & les != 4)
preserve
    keep idperson les temp_don_wa
    rename (idperson les temp_don_wa) (idpartner temp_don_ples temp_don_pwa)
    tempfile pv
    save `pv'
restore
merge m:1 idpartner using `pv', keep(master match) nogen
sort temp_don_ord
* a partner who is a student, disabled, a pensioner, out of working age or
* not in the data makes the person one whose partner cannot choose hours
gen byte temp_don_pbad = (temp_don_ples == 6 | temp_don_ples == 8 | temp_don_ples == 4 | temp_don_pwa != 1)
gen byte temp_singles = (temp_don_ok == 1 & (idpartner == 0 | (idpartner > 0 & temp_don_pbad == 1)))
gen byte temp_couples = (temp_don_ok == 1 & idpartner > 0 & temp_don_pbad == 0)
gen byte temp_don_flex = (temp_singles == 1 | temp_couples == 1)
* major income source, on the observed earnings (script 1's temp_em / temp_se)
gen byte temp_em = (yem > yse | (yem == yse & yem != 0))
gen byte temp_se = (yse > yem)

quietly count if temp_don_flex == 1 & missing(lhw, yem, yse, liwmy, liwftmy, liwptmy)
if r(N) > 0 {
    display as error "donors_fullyear_FI.do: " r(N) " flexible persons with lhw, yem, yse, liwmy, liwftmy or liwptmy missing."
    log close don_fy
    exit 459
}
display as text _n "Persons by flexibility (temp_singles: no partner who can choose hours; temp_couples: both partners flexible), with and without a panel link (temp_dhe.dta) and in script 1's data (afterheckman.dta):"
tab temp_singles temp_couples, missing
tab temp_don_flex temp_don_mpan, missing
tab temp_don_flex temp_don_mls, missing

* ---- rule 1: hours ------------------------------------------------------------
gen byte temp_don_sr0 = 0
if ${ls_lhw_selfrep} == 1 {
    quietly replace temp_don_sr0 = 1 if temp_don_flex == 1 & lhw_f == 4 & temp_sr_emp == 0 & lhw > 0 & lhw < .
    quietly replace lhw = 0 if temp_don_sr0 == 1
}
quietly count if temp_don_sr0 == 1
local n_sr0 = r(N)
gen byte temp_don_y0 = (temp_don_flex == 1 & lhw > 0 & lhw < . & yem + yse == 0)
quietly replace lhw = 0 if temp_don_y0 == 1
quietly count if temp_don_y0 == 1
local n_y0 = r(N)
display as text _n "Hours set to 0, flexible persons: ls_lhw_selfrep (imputed hours, not employed in the panel wave) `n_sr0', no earnings `n_y0'."

* ---- rules 2 and 3: earnings ------------------------------------------------
gen byte temp_don_h = (temp_don_flex == 1 & lhw > 0 & lhw < .)
gen byte temp_don_floor = (temp_don_h == 1 & liwmy == 1 & liwftmy + liwptmy == 0 & (yem != 0 | yse != 0))
gen byte temp_don_ann = (temp_don_h == 1 & temp_don_floor == 0 & liwmy >= 1 & liwmy < 12)
quietly replace yem = yem * 12 / liwmy if temp_don_ann == 1 & yem > 0
quietly replace yse = yse * 12 / liwmy if temp_don_ann == 1 & yse > 0 & les == 2
* floor cases: the 08 wage x hours in the major source
gen double temp_don_fy = temp_don_w08 * lhw * ${weeks_per_month} * cond(lhw < ${ls_java_min_hours_ft}, temp_don_ptf, 1) if temp_don_floor == 1 & temp_don_has08 == 1
quietly replace yem = cond(temp_em == 1, temp_don_fy, 0) if temp_don_floor == 1 & temp_don_has08 == 1
quietly replace yse = cond(temp_se == 1, temp_don_fy, 0) if temp_don_floor == 1 & temp_don_has08 == 1
quietly count if temp_don_h == 1 & liwmy < 1
local n_nomy = r(N)
quietly count if temp_don_floor == 1
local n_floor = r(N)
quietly count if temp_don_floor == 1 & temp_don_has08 == 0
local n_fl_no08 = r(N)
quietly count if temp_don_ann == 1
local n_ann = r(N)
* 0 hours: no earnings
gen byte temp_don_z = (temp_don_flex == 1 & lhw == 0)
quietly count if temp_don_z == 1 & (yem != 0 | yse != 0)
local n_z = r(N)
quietly replace yem = 0 if temp_don_z == 1
quietly replace yse = 0 if temp_don_z == 1
display as text _n "Earnings of the flexible persons with hours above 0: annualised x 12 / liwmy `n_ann' (yse only with les 2), floor cases (liwmy 1, liwftmy + liwptmy 0) `n_floor' (of them without the 08 wage, observed earnings kept: `n_fl_no08'), hours above 0 with liwmy 0 (kept): `n_nomy'."
display as text "Flexible persons at 0 hours whose observed earnings were set to 0: `n_z'."

* ---- rule 4: unemployment benefits (fi_ls_unemp_alt.ado) ----------------------
gen double temp_idorigperson2 = idperson
gen byte temp_choice = 1
quietly replace liwwh = liwwh / 12
fi_ls_unemp_alt
quietly replace liwwh = temp_don0_liwwh
capture confirm variable temp_ub_rule
if _rc != 0 gen byte temp_ub_rule = 0
* the wage basis of rule 5 where fi_ls_unemp_alt looks for the full-time
* alternative, which a donor does not have (see the header)
local n_b08 0
local n_bnone 0
if "${ls_unemp_alt}" == "1" & "${ls_ub_elig_lag}" == "1" & lower(trim("${ls_ub_lag_kind}")) == "full" {
    fi_ls_ub_year ls_ub_qpermin
    local yr "`r(year)'"
    local yp = `yr' - 1
    local fi_wage = lower(trim("${ls_ub_lag_wage}"))
    if "`fi_wage'" == "" local fi_wage "ft"
    local fi_atif 1
    if "`fi_wage'" == "prev" local fi_atif = ${ati_`yp'} / ${ati_`yr'}
    * the full-time alternative's earnings as script 1 builds them: wage x
    * representative hours x weeks_per_month (x ls_ptf under
    * ls_java_min_hours_ft hours), 0 for the self-employed
    gen double temp_don_rep = cond(dgn == 0, ${lhw_rep_2_0}, ${lhw_rep_2_1})
    gen double temp_don_yft = cond(temp_se == 1, 0, temp_don_w08 * temp_don_rep * ${weeks_per_month} * cond(temp_don_rep < ${ls_java_min_hours_ft}, temp_don_ptf, 1)) if temp_ub_rule == 5 & (temp_se == 1 | temp_don_has08 == 1)
    gen byte temp_don_bfix = (temp_ub_rule == 5)
    if "`fi_wage'" == "prev" quietly replace temp_don_bfix = 0 if temp_l1_wage > 0 & !missing(temp_l1_wage)
    quietly replace yempv = temp_don_yft * `fi_atif' if temp_don_bfix == 1 & !missing(temp_don_yft)
    quietly count if temp_don_bfix == 1 & !missing(temp_don_yft)
    local n_b08 = r(N)
    quietly count if temp_don_bfix == 1 & missing(temp_don_yft)
    local n_bnone = r(N)
    display as text _n "Rule 5 wage basis from the full-time alternative (ls_ub_lag_wage `fi_wage'): 0 for the self-employed, else the 08 wage x full-time hours x weeks_per_month" cond("`fi_wage'" == "prev", " x ati_`yp' / ati_`yr'", "") ": `n_b08' persons; without the 08 wage (basis as in the input data): `n_bnone'."
}

* ---- rule 5: family benefits (fi_ls_family_alt.ado) ---------------------------
gen double temp_don_fl = cond(bma > 0 & bmamy > 0 & !missing(bma, bmamy), bmamy, 0) + cond(bcc > 0 & bccmy > 0 & !missing(bcc, bccmy), bccmy, 0)
quietly replace temp_don_fl = min(temp_don_fl, 12)
// FI adaptation (2026-12-07, tiinasav): the labour supply pipeline's own
// program (rule 5 of the header). temp_don_frule: 1 = flexible at hours
// above 0 with family leave in the input data (the benefits removed), 2 =
// flexible at 0 hours with a family benefit after the rule; 0 = the others.
gen double temp_idorigpartner = idpartner
gen double temp_idorigmother = idmother
gen double temp_idorigfather = idfather
fi_ls_family_alt
sort temp_don_ord
gen byte temp_don_frule = 0
quietly replace temp_don_frule = 1 if temp_don_flex == 1 & lhw > 0 & lhw < . & temp_don_fl > 0
quietly replace temp_don_frule = 2 if temp_don_flex == 1 & lhw == 0 & (bmamy > 0 | bccmy > 0)
quietly count if temp_don_frule == 1
local n_f1 = r(N)
quietly count if temp_don_flex == 1 & lhw == 0 & temp_don_fl > 0
local n_f2o = r(N)
quietly count if temp_don_frule == 2
local n_f2 = r(N)
quietly count if temp_don_frule == 2 & temp_don_fl == 0
local n_f2n = r(N)
display as text _n "Family leave (the whole year or none, ls_fam_bcc_base ${ls_fam_bcc_base}): flexible persons at hours above 0 whose family benefits were removed `n_f1'; at 0 hours with a family benefit after the rule `n_f2' (of them without one in the input data: `n_f2n'; with one in the input data before the rule: `n_f2o')."
display as text "Months of the flexible persons at 0 hours with a family benefit, before (input data) and after, weighted by dwt:"
gen double temp_don_fl1 = bmamy + bccmy
quietly count if temp_don_frule == 2
if r(N) > 0 tabstat temp_don_fl temp_don_fl1 if temp_don_frule == 2 [aweight = dwt], by(dgn) statistics(n mean) format(%5.2f)
* the earnings level of rule 2 against the hours alternatives' (the 08
* wage x hours x weeks_per_month): a median well below 1 among the
* persons with family leave in the input data would mean that liwmy
* counted the leave months as months in work, and the annualised
* earnings stayed part-year
gen double temp_don_r08 = (yem + yse) / (temp_don_w08 * lhw * ${weeks_per_month} * cond(lhw < ${ls_java_min_hours_ft}, temp_don_ptf, 1)) if temp_don_h == 1 & temp_don_floor == 0 & temp_don_has08 == 1 & lhw > 0 & lhw < .
gen byte temp_don_rgrp = (temp_don_fl > 0) if !missing(temp_don_r08)
label define temp_don_rgrp 0 "no family leave" 1 "family leave in the input", replace
label values temp_don_rgrp temp_don_rgrp
display as text "Earnings after rule 2 / (08 wage x hours x weeks_per_month), flexible persons at hours above 0 (floor cases left out):"
quietly count if !missing(temp_don_r08)
if r(N) > 0 tabstat temp_don_r08, by(temp_don_rgrp) statistics(n p25 p50 p75) format(%5.2f)

* ---- rule 6: yse into its parts -----------------------------------------------
fi_yse_parts
foreach p of global ls_yse_parts {
    quietly replace `p' = temp_don0_`p' if yse == temp_don0_yse
}

* ---- checks -------------------------------------------------------------------
quietly replace dag = temp_don0_dag
sort temp_don_ord
assert temp_don_ord == _n
assert _N == `n_obs'
* nobody outside the flexible persons changes
local fi_bad ""
foreach v in lhw yem yse liwmy liwwh dag lunmy bunmy yempv bunct bunnc bunmt bunctmy bunncmy bunmtmy {
    quietly count if temp_don_flex == 0 & !(`v' == temp_don0_`v' | (missing(`v') & missing(temp_don0_`v')))
    if r(N) > 0 local fi_bad "`fi_bad' `v' (`=r(N)')"
}
foreach p of global ls_yse_parts {
    quietly count if temp_don_flex == 0 & !(`p' == temp_don0_`p' | (missing(`p') & missing(temp_don0_`p')))
    if r(N) > 0 local fi_bad "`fi_bad' `p' (`=r(N)')"
}
if "`fi_bad'" != "" {
    display as error "donors_fullyear_FI.do: values changed for persons who are not flexible:`fi_bad'"
    log close don_fy
    exit 459
}
quietly count if temp_don_flex == 1 & (liwmy < 0 | liwmy > 12 | missing(liwmy))
if r(N) > 0 {
    display as error "donors_fullyear_FI.do: " r(N) " flexible persons with liwmy outside 0-12."
    log close don_fy
    exit 459
}
quietly count if temp_don_flex == 1 & (missing(yem) | missing(yse) | missing(yempv)) & !missing(temp_don0_yem, temp_don0_yse, temp_don0_yempv)
if r(N) > 0 {
    display as error "donors_fullyear_FI.do: " r(N) " flexible persons whose yem, yse or yempv became missing."
    log close don_fy
    exit 459
}
// FI adaptation (2026-12-07, tiinasav): after the rules no flexible person
// has hours above 0 without earnings (rule 1's condition)
quietly count if temp_don_flex == 1 & lhw > 0 & lhw < . & yem + yse == 0
if r(N) > 0 {
    display as error "donors_fullyear_FI.do: " r(N) " flexible persons with hours above 0 and no earnings."
    log close don_fy
    exit 459
}
// FI adaptation (2026-12-07, tiinasav): every flexible person at hours
// above 0 works the whole year, the persons whose family benefits were
// removed (temp_don_frule 1) too
// FI adaptation (2026-12-08, tiinasav): the exception of the leave months
// kept at hours above 0 (ls_fam_alt 2's temp_don_frule 3) removed with that
// rule (CHANGES 943)
quietly count if temp_don_h == 1 & liwmy != 12 & "${ls_unemp_alt}" == "1"
if r(N) > 0 {
    display as error "donors_fullyear_FI.do: " r(N) " flexible persons with hours above 0 whose liwmy is not 12."
    log close don_fy
    exit 459
}

* ---- summary --------------------------------------------------------------------
gen byte temp_don_grp = cond(temp_don_flex == 0, 0, cond(lhw > 0, 1, 2))
label define temp_don_grp 0 "not flexible" 1 "flexible, hours > 0" 2 "flexible, 0 hours", replace
label values temp_don_grp temp_don_grp
gen byte temp_don_ub0 = (temp_don0_bunct > 0 & temp_don0_bunctmy > 0) | (temp_don0_bunnc > 0 & temp_don0_bunncmy > 0) | (temp_don0_bunmt > 0 & temp_don0_bunmtmy > 0)
gen byte temp_don_ub1 = (bunct > 0 & bunctmy > 0) | (bunnc > 0 & bunncmy > 0) | (bunmt > 0 & bunmtmy > 0)
display as text _n "Before (temp_don0_) and after, weighted by dwt: monthly earnings, months in work, unemployment benefit (any of bunct, bunnc, bunmt with months)."
tabstat temp_don0_yem yem temp_don0_yse yse temp_don0_liwmy liwmy temp_don_ub0 temp_don_ub1 [aweight = dwt], by(temp_don_grp) statistics(mean) format(%9.2f)
display as text "Unemployment benefit rule of the flexible persons (fi_ls_unemp_alt):"
tab temp_ub_rule temp_don_grp if temp_don_flex == 1, missing

* ---- person file ---------------------------------------------------------------
preserve
    keep idperson idhh dgn dag les dwt temp_don_* temp_don0_* temp_singles temp_couples temp_em temp_se temp_l1_emp temp_l1_wage temp_sr_emp temp_ub_* lhw yem yse liwmy lunmy bunmy yempv bunct bunnc bunmt bunctmy bunncmy bunmtmy ${ls_yse_parts}
    // FI adaptation (2026-12-08, tiinasav): temp_don_s and temp_don_ub of
    // ls_fam_alt 2 out with that rule (CHANGES 943); the three left exist
    // in every run
    drop temp_don_pwa temp_don_ples temp_don_pbad
    gen str40 em_dataset = "${file_input}"
    gen str11 run_date = "`c(current_date)'"
    fi_save "`dl'/donors_fy_persons_FI.dta", replace
    * the groups for tools/euromod_donor_compare_FI.R (base R reads no .dta)
    keep idperson temp_don_grp temp_don_flex temp_don_floor temp_don_frule temp_ub_rule temp_don0_lhw lhw
    rename (temp_don_grp temp_don_flex temp_don_floor temp_don_frule temp_ub_rule temp_don0_lhw lhw) (grp flex floor fam_rule ub_rule lhw_in lhw_fy)
    fi_export_delimited "`dl'/donors_fy_persons_FI.csv", replace nolabel delim(tab)
restore

* ---- export ----------------------------------------------------------------------
keep `orig'
order `orig'
fi_export_delimited "`fout'", replace nolabel delim(tab)
display as text _n "Written: `fout'"

* the file read back: the same columns, persons and order as the input
import delimited "`fout'", clear delimiters(tab) varnames(1) case(preserve) asdouble
unab back : _all
local same : list back === orig
if `same' != 1 | _N != `n_obs' {
    display as error "donors_fullyear_FI.do: `fout' read back has " _N " rows and the columns are " cond(`same' == 1, "the same", "not the same") " - expected `n_obs' rows and the input's columns."
    log close don_fy
    exit 459
}
gen long temp_don_back = _n
merge 1:1 idperson using "`dl'/donors_fy_persons_FI.dta", keepusing(temp_don_ord) nogen keep(match)
quietly count if temp_don_back == temp_don_ord
if r(N) != `n_obs' {
    display as error "donors_fullyear_FI.do: the persons of `fout' or their order differ from the input's."
    log close don_fy
    exit 459
}
display as text "Checked: `n_obs' persons and `n_cols' columns in the input's order."
display as text _n "Next: tools/euromod_donor_run_FI.R with INPUT_FILE <- " `"""' "`fout'" `"""' " runs the EUROMOD systems on it."
log close don_fy
