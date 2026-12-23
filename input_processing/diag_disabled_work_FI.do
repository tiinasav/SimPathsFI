/*******************************************************************************
* PROJECT:        SimPathsFI
* DO-FILE NAME:   diag_disabled_work_FI.do
* DESCRIPTION:    How many long-term sick or disabled people work in Finland?
*                 Stand-alone diagnostic of the FI EU-SILC panel: no simulation,
*                 no Setup and no input database needed.
*
*                 Disabled is defined in three ways (the rows of the outputs):
*                   - dlltsd = 1, as the model uses it (02_create_variables_FI.do):
*                     the self-defined main activity is "permanently disabled"
*                     or "unable to work due to long-standing health problems"
*                     (pl030 = 6, pl031 = 8 or pl032 = 4), set to 0 for the
*                     retired (les_c4 = 4);
*                   - the same self-defined status before that retirement rule;
*                   - GALI, the EU standard measure of disability: limited in
*                     usual activities because of health problems (ph030 = 1
*                     strongly limited, 2 limited, 3 not limited). In FI only
*                     the household's selected respondent (px040 = 2) answers
*                     it, so the GALI rows use the selected respondents and
*                     their weight pb080s (pb080 if pb080s is not in the file).
*                 dlltsd = 0 and all persons are reference rows.
*
*                 Work is measured in six ways (columns A-F of the outputs):
*                   A  employed at the interview (les_c4 = 1, the model's status);
*                   B  usual weekly hours in the main job above 0 at the
*                      interview (pl060, raw);
*                   C  at least one month of work in the income reference year,
*                      the calendar year before the interview (pl211a-pl211l
*                      codes 1-4: employee or self-employed, full- or part-time);
*                   D  labour income in the income reference year (py010g +
*                      py050g above 0);
*                   E  any of B, C or D;
*                   F  months of work or labour income in the interview year
*                      itself, read from the person's next panel wave (whose
*                      income reference year it is). Missing for persons with
*                      no next wave, so F has its own number of persons.
*                 A is close to 0 for dlltsd = 1 by construction: dlltsd is a
*                 main activity status, so a person who reports it does not
*                 report work as the main activity. B-F show work done
*                 alongside it, such as part-time work on a partial disability
*                 pension.
*
* AUTHORS:        Tiina Sävilammi
* LAST UPDATE:    December 2026
*
* INPUTS:         in dir_data (default: the global dir_data of
*                 00A_master_conditions_FI.do if it is set, else
*                 <root>/input_processing/data):
*                 FI-SILC_pooled_all_obs_02.dta (02_create_variables_FI.do:
*                 swv idperson dag dgn dwt dlltsd les_c4) and
*                 FI-SILC_pooled_all_obs_01.dta (01_prepare_pooled_data_FI.do:
*                 the raw EU-SILC variables year upid px040 pl030 pl031 pl032
*                 pl040a rb210 rb211 pl060 pl211a-pl211l py010g py050g ph030
*                 pb080s pb080). The two are matched on swv = year and
*                 idperson = upid, as 02_create_variables_FI.do builds them.
*                 Licensed data, Linux server only. A raw variable that is not
*                 in the file is created as missing and named in the log and
*                 the summary.
*
* OUTPUTS:        in dir_data, for Tables 34-37 of 02B_panel_summary_FI.do:
*                 diag_dlltsd_src_by_year.dta - source of dlltsd, one row per year
*                 diag_dis_work_groups.dta    - pooled years, one row per group
*                 diag_dis_work_by_year.dta   - dlltsd = 1, one row per year
*                 diag_dis_work_age_sex.dta   - dlltsd = 1, pooled years, by
*                                               age band and sex
*                 in dir_out (default <root>/output/diag_disabled_work, not in git):
*                 the same four tables as CSV files
*                 (dlltsd_source_by_year_FI.csv, disabled_work_groups_FI.csv,
*                 disabled_work_by_year_FI.csv, disabled_work_age_sex_FI.csv),
*                 disabled_work_summary_FI.txt - short text summary
*                 diag_disabled_work_FI.log    - full log, with the checks
*
* RUN:            on its own, from the repository root (the folder holding
*                 input/):
*                 do input_processing/diag_disabled_work_FI.do
*                 The settings are at the top of the code below.
*                 02B_panel_summary_FI.do also runs this file, so a run of 02
*                 (or of 02B on its own) refreshes Tables 34-37. It passes the
*                 data folder and the output folder as the two arguments:
*                 do diag_disabled_work_FI.do "<dir_data>" "<dir_out>"
*                 The file therefore leaves the caller's state alone: no
*                 clear all, no file close _all, and the type setting is
*                 restored at the end.
*
* NOTES:          - Shares are weighted percentages of the persons of the age
*                   group (default 16-64) in each row. Persons in thousands are
*                   weighted sums per year (the average over the pooled years)
*                   and only approximate the population: the weights of the 02
*                   file come before the reweighting of 04_reweight_FI.do and
*                   05_drop_hholds_slice_and_refactoring_FI.do.
*                 - C and D refer to the year before the interview, so they
*                   include work done before a person became disabled. F
*                   refers to the interview year, but covers only persons who
*                   stay in the panel for another wave.
*                 - Labour income is in EUR per year, current prices.
*                 - The source table follows the order of precedence in which
*                   02_create_variables_FI.do sets les_c3: the self-defined
*                   main activity (pl031, pl030, pl032), pl040a, rb210, rb211
*                   and the age rule. dlltsd is read only from the
*                   self-defined status, so every other source gives
*                   dlltsd = 0, and no source gives -9. The log checks that
*                   this rebuild of dlltsd matches the 02 file.
*                 - Reads the globals dir_data, dir_work and age_leave_school
*                   if they are set; sets no globals.
*******************************************************************************/

version 16
* Arguments from 02B_panel_summary_FI.do (empty when run on its own)
args arg_data arg_out
clear
set more off
* Restored at the end, so a calling script keeps its own setting
local type0 "`c(type)'"
set type double


* ---- SETTINGS ----------------------------------------------------------------

* Repository root (the folder holding input/). Empty = the parent of the
* global dir_work if it is set, else the current directory.
local dir_w ""

* Folder of the panel files; the dta outputs are saved here too. Empty = the
* first argument, else the global dir_data if it is set, else
* <root>/input_processing/data.
local dir_data ""

local country "FI"

* Age group
local age_min 16
local age_max 64

* Age below which 02_create_variables_FI.do sets the activity status to
* student (the global age_leave_school of 00A if it is set, else 16)
local age_school = cond("${age_leave_school}" != "", "${age_leave_school}", "16")

* Survey years pooled in the group and age tables. 2021 is the first year of
* pl032; the year table shows every year.
local years_pool "2021 2022 2023 2024"

* Output folder of the CSV files, the summary and the log. Empty = the second
* argument, else <root>/output/diag_disabled_work (output/ is not in git).
local dir_out ""

* Rows with fewer persons than this are flagged in the summary
local min_n 30

* Labels of the groups (rows) and of the age bands and sexes
local lab_dis_mod  "dlltsd = 1 (malli)"
local lab_dis_self "Itse ilm. työkyvytön, ennen eläkesääntöä"
local lab_gali_sev "GALI: vaikeasti rajoittunut (1)"
local lab_gali_any "GALI: rajoittunut (1-2)"
local lab_gali_no  "GALI: ei rajoitetta (3)"
local lab_not_dis  "dlltsd = 0"
local lab_all      "Kaikki"
local lab_age1 "`age_min'-29"
local lab_age2 "30-44"
local lab_age3 "45-54"
local lab_age4 "55-`age_max'"
local lab_sex0 "Naiset"
local lab_sex1 "Miehet"
local lab_sex9 "Molemmat"


* ---- PATHS AND LOG -----------------------------------------------------------

if "`dir_w'" == "" {
    if `"${dir_work}"' != "" local dir_w "${dir_work}/.."
    else local dir_w "`c(pwd)'"
}
if "`dir_data'" == "" & `"`arg_data'"' != "" local dir_data "`arg_data'"
if "`dir_data'" == "" {
    if `"${dir_data}"' != "" local dir_data "${dir_data}"
    else local dir_data "`dir_w'/input_processing/data"
}
if "`dir_out'" == "" & `"`arg_out'"' != "" local dir_out "`arg_out'"
local f01 "`dir_data'/`country'-SILC_pooled_all_obs_01.dta"
local f02 "`dir_data'/`country'-SILC_pooled_all_obs_02.dta"
foreach f in f01 f02 {
    capture confirm file "``f''"
    if _rc {
        di as error "File not found: ``f''"
        di as error "Run 01_prepare_pooled_data_FI.do and 02_create_variables_FI.do first, or set local dir_data."
        exit 601
    }
}
if "`dir_out'" == "" {
    local dir_out "`dir_w'/output/diag_disabled_work"
    capture mkdir "`dir_w'/output"
}
capture mkdir "`dir_out'"

capture log close diagwork
capture log using "`dir_out'/diag_disabled_work_FI.log", replace text name(diagwork)
if _rc != 0 {
    shell rm "`dir_out'/diag_disabled_work_FI.log"
    log using "`dir_out'/diag_disabled_work_FI.log", replace text name(diagwork)
}

di as text "diag_disabled_work_FI.do, run `c(current_date)' `c(current_time)'"
di as text "02 file: `f02'"
di as text "01 file: `f01'"


* ---- HELPER PROGRAM ----------------------------------------------------------

* Weighted shares (percent) of the work measures and counts of one group.
* wvar = weight, by = grouping variables, nyears = divisor of the weighted sum
* (number of pooled years, 1 for a single year).
capture program drop dwk_collapse
program define dwk_collapse
    syntax , wvar(varname) by(varlist) nyears(real)
    quietly {
        gen double wcopy = `wvar'
        collapse (rawsum) n = one n_f = has_f pop = wcopy ///
            (mean) w_a w_b w_c w_d w_e w_f ///
            (p50) mw_p50 = mw_pos ylab_p50 = ylab_pos ///
            (p25) ylab_p25 = ylab_pos (p75) ylab_p75 = ylab_pos ///
            [aw = `wvar'], by(`by')
        foreach v in w_a w_b w_c w_d w_e w_f {
            replace `v' = 100 * `v'
        }
        replace pop = pop / (1000 * `nyears')
    }
end


* Saves with the read-only workaround of the network mount: a normal save
* first, and only if it fails, shell rm and a second try. dwk_save also
* stamps the run, the age group (ages) and the pooled years (pool) on the
* dta file.
capture program drop dwk_save
program define dwk_save
    args f ages pool
    char _dta[dwk_run] "`c(current_date)' `c(current_time)'"
    char _dta[dwk_ages] "`ages'"
    char _dta[dwk_pool] "`pool'"
    capture quietly save "`f'", replace
    if _rc != 0 {
        shell rm "`f'"
        quietly save "`f'", replace
    }
end
capture program drop dwk_csv
program define dwk_csv
    args f
    capture quietly export delimited using "`f'", replace
    if _rc != 0 {
        shell rm "`f'"
        quietly export delimited using "`f'", replace
    }
end


* ---- 1. RAW EU-SILC VARIABLES (01 FILE) --------------------------------------

quietly describe using "`f01'", varlist
local v01 "`r(varlist)'"
local keep01 ""
local miss01 ""
foreach v in year upid px040 pl030 pl031 pl032 pl040a rb210 rb211 pl060 py010g py050g ph030 pb080s pb080 {
    local pos : list posof "`v'" in v01
    if `pos' > 0 local keep01 "`keep01' `v'"
    else local miss01 "`miss01' `v'"
}
foreach v in year upid {
    local pos : list posof "`v'" in miss01
    if `pos' > 0 {
        di as error "Variable `v' is not in `f01'."
        exit 111
    }
}
local mon ""
local mon_miss ""
foreach m in a b c d e f g h i j k l {
    local pos : list posof "pl211`m'" in v01
    if `pos' > 0 {
        local keep01 "`keep01' pl211`m'"
        local mon "`mon' `m'"
    }
    else local mon_miss "`mon_miss' pl211`m'"
}
local miss01 = trim("`miss01' `mon_miss'")
if "`miss01'" != "" di as text "Not in the 01 file, created as missing: `miss01'"

use `keep01' using "`f01'", clear
foreach v of local miss01 {
    if substr("`v'", 1, 5) != "pl211" quietly gen `v' = .
}
rename year swv
rename upid idperson
* 02_create_variables_FI.do makes idperson numeric the same way
capture confirm string variable idperson
if !_rc quietly destring idperson, replace ignore("`country'")
capture isid swv idperson
if _rc {
    di as error "year and upid do not identify the rows of `f01'."
    exit 459
}

* Months of work (codes 1-4) and of disability (code 8) in the income reference
* year. The codes are the same before and after 2021 (the log shows the
* distribution of the first month's code by period, as a check).
quietly {
    gen byte m_work = 0
    gen byte m_dis = 0
    gen byte m_obs = 0
    foreach m of local mon {
        replace m_work = m_work + inrange(pl211`m', 1, 4)
        replace m_dis  = m_dis  + (pl211`m' == 8)
        replace m_obs  = m_obs  + (pl211`m' > 0 & pl211`m' < .)
    }
    replace m_work = . if m_obs == 0
    replace m_dis  = . if m_obs == 0
    local m1 : word 1 of `mon'
    if "`m1'" != "" gen byte act_m1 = pl211`m1'
    else gen byte act_m1 = .

    * Labour income in the income reference year (employee + self-employment)
    gen double ylab = cond(missing(py010g), 0, py010g) + cond(missing(py050g), 0, py050g) ///
        if !missing(py010g) | !missing(py050g)

    * Self-defined disability status before the retirement rule of 02
    gen byte dis_self = (pl030 == 6 | pl031 == 8 | pl032 == 4)
    replace dis_self = . if missing(pl030) & missing(pl031) & missing(pl032)

    * Weight of the selected respondent (GALI rows)
    gen double w_sel = cond(!missing(pb080s), pb080s, pb080)

    * Source of the activity status les_c3 in 02_create_variables_FI.do, in
    * its order of precedence, and so of dlltsd: 1 self-defined main activity
    * (pl031 1-11, pl030 1-9 or pl032 1-8; dlltsd is read from it), 2 pl040a
    * 1-3, 3 rb210 1-3, 4 rb210 4 (other inactive), 5 rb211 4 (unable to work
    * due to long-standing health problems), 6 rb211 1-3, 5, 6 or 8, missing =
    * no source (les_c3 and dlltsd -9). Sources 2-6 give dlltsd = 0. The age
    * rule (7) is added after the merge, where dag is known.
    gen byte dsrc = .
    replace dsrc = 1 if inrange(pl031, 1, 11) | inrange(pl030, 1, 9) | inrange(pl032, 1, 8)
    replace dsrc = 2 if missing(dsrc) & inrange(pl040a, 1, 3)
    replace dsrc = 3 if missing(dsrc) & inrange(rb210, 1, 3)
    replace dsrc = 4 if missing(dsrc) & rb210 == 4
    replace dsrc = 5 if missing(dsrc) & rb211 == 4
    replace dsrc = 6 if missing(dsrc) & inlist(rb211, 1, 2, 3, 5, 6, 8)
}

tempfile raw nxt
preserve
    keep swv idperson m_work ylab
    rename m_work nx_m_work
    rename ylab nx_ylab
    * The next wave's income reference year is this wave's survey year
    quietly replace swv = swv - 1
    quietly save `nxt'
restore
keep swv idperson px040 pl060 ph030 w_sel m_work m_dis ylab act_m1 dis_self dsrc
quietly save `raw'


* ---- 2. MODEL VARIABLES (02 FILE) AND MATCHING -------------------------------

local need02 swv idperson dag dgn dwt dlltsd les_c4
quietly describe using "`f02'", varlist
local v02 "`r(varlist)'"
foreach v of local need02 {
    local pos : list posof "`v'" in v02
    if `pos' == 0 {
        di as error "Variable `v' is not in `f02'."
        exit 111
    }
}
use `need02' using "`f02'", clear
capture isid swv idperson
if _rc {
    di as error "swv and idperson do not identify the rows of `f02'."
    exit 459
}
quietly merge 1:1 swv idperson using `raw', keep(master match) gen(m_raw)
quietly merge 1:1 swv idperson using `nxt', keep(master match) gen(m_nx)

* The 02 file codes missing as -9
foreach v in dag dgn dlltsd les_c4 {
    quietly replace `v' = . if `v' < 0
}

keep if inrange(dag, `age_min', `age_max') & dwt > 0 & !missing(dwt)

* Age rule of 02: under age_school the status is student, whatever the source
quietly replace dsrc = 7 if dag < `age_school' & m_raw == 3

gen byte in_pool = 0
foreach y of local years_pool {
    quietly replace in_pool = 1 if swv == `y'
}
quietly levelsof swv if in_pool, local(pool_found)
local n_pool : word count `pool_found'
if `n_pool' == 0 {
    di as error "None of the years in years_pool (`years_pool') is in the data."
    exit 2000
}

* Groups
gen byte g_dis_mod  = (dlltsd == 1) if !missing(dlltsd)
gen byte g_dis_self = (dis_self == 1) if !missing(dis_self)
gen byte g_gali_sev = (ph030 == 1) if inlist(ph030, 1, 2, 3) & w_sel > 0 & !missing(w_sel)
gen byte g_gali_any = inlist(ph030, 1, 2) if inlist(ph030, 1, 2, 3) & w_sel > 0 & !missing(w_sel)
gen byte g_gali_no  = (ph030 == 3) if inlist(ph030, 1, 2, 3) & w_sel > 0 & !missing(w_sel)
gen byte g_not_dis  = (dlltsd == 0) if !missing(dlltsd)
gen byte g_all      = 1
quietly count if in_pool & g_dis_mod == 1
if r(N) == 0 {
    di as error "No persons with dlltsd = 1 in the pooled years (`years_pool')."
    exit 2000
}

* Work measures
gen byte w_a = (les_c4 == 1) if !missing(les_c4)
gen byte w_b = (pl060 > 0 & pl060 < .) if m_raw == 3
gen byte w_c = (m_work > 0) if !missing(m_work)
gen byte w_d = (ylab > 0) if !missing(ylab)
gen byte w_e = max(w_b, w_c, w_d)
gen byte f_m = (nx_m_work > 0) if !missing(nx_m_work)
gen byte f_y = (nx_ylab > 0) if !missing(nx_ylab)
gen byte w_f = max(f_m, f_y)
gen byte has_f = !missing(w_f)
gen double ylab_pos = ylab if ylab > 0 & !missing(ylab)
gen double mw_pos = m_work if m_work > 0 & !missing(m_work)
gen byte one = 1

* Age bands
gen byte ageb = 1 + (dag >= 30) + (dag >= 45) + (dag >= 55)


* ---- 3. CHECKS (LOG) ---------------------------------------------------------

di _n as text "==== CHECKS ===="
quietly count
local n_all = r(N)
quietly count if m_raw == 3
local n_raw = r(N)
quietly count if m_nx == 3
local n_nx = r(N)
di as text "Persons aged `age_min'-`age_max' (all years): `n_all'; with a raw 01 record: `n_raw'; with a next wave: `n_nx'"

gen byte dlltsd_obs = !missing(dlltsd)
di _n as text "dlltsd observed, by respondent selection (px040: 2 selected, 3 not selected), pooled years"
capture noisily tab px040 dlltsd_obs if in_pool, row missing

di _n as text "Activity status at the interview (les_c4: 1 employed, 2 student, 3 not employed, 4 retired), dlltsd = 1, pooled years"
capture noisily tab les_c4 if g_dis_mod == 1 & in_pool [aw = dwt], missing

gen byte era = cond(swv <= 2020, 1, 2)
label define era 1 "-2020 (pl031)" 2 "2021- (pl032)", replace
label values era era
di _n as text "Main activity in the first month of the income reference year (pl211), dlltsd = 1, column %"
di as text "(1-4 work, 5 unemployed, 6 student, 7 retired, 8 disabled or unable to work, 9-11 other)"
capture noisily tab act_m1 era if g_dis_mod == 1 [aw = dwt], col nofreq missing

di _n as text "dlltsd by GALI, selected respondents, pooled years, row %"
capture noisily tab dlltsd ph030 if in_pool & inlist(ph030, 1, 2, 3) & w_sel > 0 & !missing(w_sel) [aw = w_sel], row nofreq

* Overlap of the two definitions, for the summary
quietly summarize g_gali_any if in_pool & g_dis_mod == 1 & !missing(g_gali_any) [aw = w_sel]
local ov1 = 100 * r(mean)
local ov1n = r(N)
quietly summarize g_dis_mod if in_pool & g_gali_any == 1 & !missing(g_dis_mod) [aw = w_sel]
local ov2 = 100 * r(mean)
local ov2n = r(N)

* dlltsd rebuilt from the source (as 02 builds it) against the 02 file. A
* difference can come only from a later change of les_c4 in 02.
gen byte dll_rep = (dis_self == 1) if !missing(dsrc)
quietly replace dll_rep = 0 if les_c4 == 4
di _n as text "dlltsd rebuilt from the raw variables (rows) against the 02 file (columns), all years"
capture noisily tab dll_rep dlltsd if m_raw == 3, missing
quietly count if m_raw == 3 & dll_rep != dlltsd
local n_rep_diff = r(N)
di as text "Rows where the rebuilt dlltsd differs from the 02 file: `n_rep_diff'"
di _n as text "Source of the activity status (dsrc) by period, all years, unweighted"
di as text "(1 self-defined, 2 pl040a, 3 rb210 1-3, 4 rb210 4, 5 rb211 4, 6 rb211 other, 7 age rule, . none)"
capture noisily tab dsrc era if m_raw == 3, missing


* ---- 4. TABLES ---------------------------------------------------------------

* 4a. Pooled years, one row per group
local grp_list dis_mod dis_self gali_sev gali_any gali_no not_dis all
tempfile res_g
local nres 0
foreach g of local grp_list {
    preserve
    quietly keep if in_pool & g_`g' == 1
    local wv dwt
    if inlist("`g'", "gali_sev", "gali_any", "gali_no") local wv w_sel
    quietly keep if `wv' > 0 & !missing(`wv')
    if _N > 0 {
        gen byte allrows = 1
        dwk_collapse, wvar(`wv') by(allrows) nyears(`n_pool')
        drop allrows
        local ++nres
        gen byte row = `nres'
        gen str12 group = "`g'"
        gen str60 label = "`lab_`g''"
        gen str8 weight = "`wv'"
        if `nres' > 1 append using `res_g'
        quietly save `res_g', replace
    }
    else di as text "Group `g': no persons in the pooled years, left out."
    restore
}

* 4b. dlltsd = 1 by year, with the shares of the age group
tempfile res_y sh_d sh_g
preserve
    quietly keep if g_dis_mod == 1
    dwk_collapse, wvar(dwt) by(swv) nyears(1)
    quietly save `res_y'
restore
preserve
    quietly keep if !missing(g_dis_mod)
    collapse (mean) sh_dis = g_dis_mod [aw = dwt], by(swv)
    quietly replace sh_dis = 100 * sh_dis
    quietly save `sh_d'
restore
preserve
    quietly keep if !missing(g_gali_any)
    if _N > 0 {
        collapse (mean) sh_gali = g_gali_any [aw = w_sel], by(swv)
        quietly replace sh_gali = 100 * sh_gali
    }
    else {
        * No GALI answers: an empty file, so the merge below adds sh_gali as missing
        clear
        gen int swv = .
        gen double sh_gali = .
    }
    quietly save `sh_g'
restore

* 4c. dlltsd = 1, pooled years, by age band and sex (9 = both)
tempfile res_as res_a
preserve
    quietly keep if in_pool & g_dis_mod == 1 & !missing(dgn)
    dwk_collapse, wvar(dwt) by(ageb dgn) nyears(`n_pool')
    quietly save `res_as'
restore
preserve
    quietly keep if in_pool & g_dis_mod == 1
    dwk_collapse, wvar(dwt) by(ageb) nyears(`n_pool')
    gen byte dgn = 9
    append using `res_as'
    sort ageb dgn
    quietly save `res_a'
restore

* 4d. Source of dlltsd by year (all persons of the age group with a raw 01
* record). Shares are dwt-weighted percentages; n_rb210_4 and n_rb211_4 count
* persons (unweighted) whose status comes from rb210 = 4 or rb211 = 4, who
* get dlltsd = 0 because they have no self-defined status.
tempfile res_s
preserve
    quietly {
        keep if m_raw == 3
        forvalues k = 1/7 {
            gen byte s`k' = (dsrc == `k')
        }
        gen byte s_none = missing(dsrc)
        gen byte dsc = (dis_self == 1)
        gen byte dis_s1 = g_dis_mod if dsrc == 1
        gen byte m8 = (m_dis > 0) if !missing(m_dis)
        gen byte r210 = (dsrc == 4)
        gen byte r211 = (dsrc == 5)
        collapse (rawsum) n = one n_rb210_4 = r210 n_rb211_4 = r211 ///
            (mean) p_src1 = s1 p_src2 = s2 p_src3 = s3 p_src4 = s4 p_src5 = s5 ///
            p_src6 = s6 p_src7 = s7 p_src_none = s_none p_dis_self = dsc ///
            sh_dis = g_dis_mod sh_dis_s1 = dis_s1 p_m8 = m8 ///
            [aw = dwt], by(swv)
        foreach v in p_src1 p_src2 p_src3 p_src4 p_src5 p_src6 p_src7 p_src_none ///
            p_dis_self sh_dis sh_dis_s1 p_m8 {
            replace `v' = 100 * `v'
        }
        merge 1:1 swv using `sh_g', nogen keep(master match)
        sort swv
        save `res_s'
    }
restore


* ---- 5. CSV FILES (dir_out) AND DTA FILES (dir_data) -------------------------

* The dta files are read by Tables 34-37 of 02B_panel_summary_FI.do. Their
* characteristics record the run, the age group and the pooled years.
local ages_txt "`age_min'-`age_max'"

use `res_s', clear
order swv n p_src1 p_src2 p_src3 p_src4 p_src5 p_src6 p_src7 p_src_none ///
    n_rb210_4 n_rb211_4 p_dis_self sh_dis sh_dis_s1 p_m8 sh_gali
dwk_csv "`dir_out'/dlltsd_source_by_year_FI.csv"
dwk_save "`dir_data'/diag_dlltsd_src_by_year.dta" "`ages_txt'" "`pool_found'"
tempfile out_s
quietly save `out_s'

use `res_g', clear
sort row
order row group label weight n pop w_a w_b w_c w_d w_e w_f n_f mw_p50 ylab_p25 ylab_p50 ylab_p75
dwk_csv "`dir_out'/disabled_work_groups_FI.csv"
* Overlap of dlltsd = 1 and GALI 1-2 (selected respondents, pooled years)
local ov1_s = string(`ov1', "%5.1f")
local ov2_s = string(`ov2', "%5.1f")
char _dta[dwk_ov1] "`ov1_s'"
char _dta[dwk_ov1n] "`ov1n'"
char _dta[dwk_ov2] "`ov2_s'"
char _dta[dwk_ov2n] "`ov2n'"
dwk_save "`dir_data'/diag_dis_work_groups.dta" "`ages_txt'" "`pool_found'"
tempfile out_g
quietly save `out_g'

use `res_y', clear
quietly merge 1:1 swv using `sh_d', nogen keep(master match)
quietly merge 1:1 swv using `sh_g', nogen keep(master match)
sort swv
order swv sh_dis sh_gali n pop w_a w_b w_c w_d w_e w_f n_f mw_p50 ylab_p25 ylab_p50 ylab_p75
dwk_csv "`dir_out'/disabled_work_by_year_FI.csv"
dwk_save "`dir_data'/diag_dis_work_by_year.dta" "`ages_txt'" "`pool_found'"
tempfile out_y
quietly save `out_y'

use `res_a', clear
order ageb dgn n pop w_a w_b w_c w_d w_e w_f n_f mw_p50 ylab_p25 ylab_p50 ylab_p75
dwk_csv "`dir_out'/disabled_work_age_sex_FI.csv"
dwk_save "`dir_data'/diag_dis_work_age_sex.dta" "`ages_txt'" "`pool_found'"
tempfile out_a
quietly save `out_a'


* ---- 6. SUMMARY --------------------------------------------------------------

* Columns are padded by characters (ustrlen), not with _col(): _col() counts
* bytes, and the letters ä and ö take two bytes each in UTF-8, which shifted
* the columns after a label that contains them.
local sum_file "`dir_out'/disabled_work_summary_FI.txt"
tempname fh
capture file open `fh' using "`sum_file'", write replace text
if _rc != 0 {
    shell rm "`sum_file'"
    file open `fh' using "`sum_file'", write replace text
}

file write `fh' "Kuinka moni pitkäaikaissairas tai työkyvytön tekee töitä? EU-SILC FI -paneeli" _n
file write `fh' "diag_disabled_work_FI.do, ajettu `c(current_date)' `c(current_time)'" _n
file write `fh' "Lähde: `f02'" _n
file write `fh' "       `f01'" _n
if "`miss01'" != "" file write `fh' "Puuttuu 01-tiedostosta (käsitelty puuttuvana): `miss01'" _n
file write `fh' "Ikä `age_min'-`age_max'. Yhdistetyt vuodet: `pool_found'." _n
file write `fh' "Taulukot ovat myös 02B_panel_summary_FI.do:n raportissa (taulukot 34-37)." _n _n
file write `fh' "Ryhmät:" _n
file write `fh' "  dlltsd = 1: pääasiallinen toiminta oman ilmoituksen mukaan pysyvästi työkyvytön tai ei pysty työskentelemään" _n
file write `fh' "    pitkäaikaisen terveysongelman vuoksi (pl030 = 6, pl031 = 8, pl032 = 4); eläkkeellä oleville 0 (malli)." _n
file write `fh' "  GALI: rajoittunut tavanomaisissa toiminnoissa terveysongelman vuoksi (ph030), EU:n vammaisuuden vakiomittari." _n
file write `fh' "    Vain kotitalouden valittu vastaaja vastaa, joten GALI-rivit ovat valittuja vastaajia, paino pb080s." _n
file write `fh' "    Muut rivit: kaikki henkilöt, paino dwt." _n _n
file write `fh' "Työn mittarit, % ryhmästä:" _n
file write `fh' "  A  työllinen haastatteluhetkellä (les_c4 = 1). Lähes 0 dlltsd = 1 -ryhmällä määritelmän vuoksi." _n
file write `fh' "  B  päätyön viikkotunnit > 0 haastatteluhetkellä (pl060)" _n
file write `fh' "  C  vähintään 1 työkuukausi tulovuonna eli haastattelua edeltävänä vuonna (pl211a-pl211l koodit 1-4)" _n
file write `fh' "  D  palkka- tai yrittäjätuloa tulovuonna (py010g + py050g > 0)" _n
file write `fh' "  E  B, C tai D" _n
file write `fh' "  F  työkuukausia tai työtuloa haastatteluvuonna (seuraavan aallon tulovuosi); vain seuraavassa aallossa" _n
file write `fh' "     mukana olevat, joten F:llä on oma henkilömääränsä (n F)." _n
file write `fh' "  C ja D sisältävät myös työn, joka tehtiin ennen työkyvyttömyyttä; F kuvaa samaa vuotta kuin ilmoitettu tila." _n _n

* Source of dlltsd by year
use `out_s', clear
file write `fh' "1. dlltsd:N LÄHDE VUOSITTAIN (% henkilöistä, paino dwt; n painottamaton)" _n
file write `fh' "   Lähde = ensimmäinen raakamuuttuja, josta 02 muodostaa toimintatilan les_c3. dlltsd luetaan vain omasta" _n
file write `fh' "   ilmoituksesta; muista lähteistä dlltsd = 0, ja ilman lähdettä -9." _n
file write `fh' "   Itse  oma ilmoitus pl030/pl031/pl032      P40A  pl040a           R210  rb210 1-3" _n
file write `fh' "   R2104 rb210 4, muu ei-aktiivinen          R2114 rb211 4, ei pysty työskentelemään terveyssyistä" _n
file write `fh' "   R211  rb211 muut koodit                   Ikä   ikäsääntö        Ei    ei lähdettä (dlltsd = -9)" _n
file write `fh' "   dll%  dlltsd = 1, % havaituista           dllI% dlltsd = 1, % itse ilmoittaneista (lähde Itse)" _n
file write `fh' "   n2104, n2114  henkilöitä, joiden tila tulee rb210 = 4:stä tai rb211 = 4:stä (dlltsd = 0)" _n
file write `fh' "   kk8   vähintään 1 kk koodi 8 (ei pysty työskentelemään terveyssyistä) tulovuonna, pl211" _n
file write `fh' "   GALI  rajoittuneet (1-2), % valituista vastaajista (pb080s)" _n
file write `fh' "Vuosi      n  Itse  P40A  R210 R2104 R2114  R211   Ikä    Ei  dll% dllI% n2104 n2114   kk8  GALI" _n
forvalues i = 1/`=_N' {
    file write `fh' %5.0f (swv[`i']) %7.0f (n[`i']) ///
        %6.1f (p_src1[`i']) %6.1f (p_src2[`i']) %6.1f (p_src3[`i']) %6.1f (p_src4[`i']) ///
        %6.1f (p_src5[`i']) %6.1f (p_src6[`i']) %6.1f (p_src7[`i']) %6.1f (p_src_none[`i']) ///
        %6.1f (sh_dis[`i']) %6.1f (sh_dis_s1[`i']) %6.0f (n_rb210_4[`i']) %6.0f (n_rb211_4[`i']) ///
        %6.1f (p_m8[`i']) %6.1f (sh_gali[`i']) _n
}
file write `fh' "   Tarkistus: dlltsd rakennettuna uudelleen lähteestä eroaa 02-tiedostosta `n_rep_diff' rivillä." _n _n

* Groups
use `out_g', clear
file write `fh' "2. RYHMÄT, YHDISTETYT VUODET" _n
file write `fh' "   1000 hlöä = painotettu henkilömäärä vuodessa (vuosien keskiarvo), vain suuntaa antava." _n
file write `fh' "   Työtulo = D:n tulo tulovuonna (EUR/v, käyvin hinnoin) niillä, joilla sitä on: mediaani (alakvartiili-yläkvartiili)." _n
file write `fh' "   Työkk = työkuukausien mediaani niillä, joilla C = 1." _n
file write `fh' "Ryhmä" _skip(39) "     n  1000 hlöä      A     B     C     D     E     F   n F  Työtulo                Työkk" _n
forvalues i = 1/`=_N' {
    local g = group[`i']
    local lab "`lab_`g''"
    local pad = max(1, 44 - ustrlen("`lab'"))
    file write `fh' "`lab'" _skip(`pad') %6.0f (n[`i']) "  " %9.0f (pop[`i']) "  " ///
        %5.1f (w_a[`i']) " " %5.1f (w_b[`i']) " " %5.1f (w_c[`i']) " " %5.1f (w_d[`i']) " " ///
        %5.1f (w_e[`i']) " " %5.1f (w_f[`i']) " " %5.0f (n_f[`i']) "  " ///
        %6.0f (ylab_p50[`i']) " (" %6.0f (ylab_p25[`i']) "-" %6.0f (ylab_p75[`i']) ")" ///
        "  " %4.0f (mw_p50[`i']) (cond(n[`i'] < `min_n', "   (n < `min_n')", "")) _n
}
file write `fh' _n "Määritelmien päällekkäisyys (valitut vastaajat, yhdistetyt vuodet, paino pb080s):" _n
file write `fh' "  dlltsd = 1 -henkilöistä GALI-rajoittuneita (1-2): " %5.1f (`ov1') " % (n = `ov1n')" _n
file write `fh' "  GALI-rajoittuneista (1-2) dlltsd = 1: " %5.1f (`ov2') " % (n = `ov2n')" _n _n

* By year
use `out_y', clear
file write `fh' "3. dlltsd = 1 VUOSITTAIN" _n
file write `fh' "   Osuus = dlltsd = 1 -henkilöiden osuus ikäryhmästä (dwt); GALI = rajoittuneiden (1-2) osuus valituista vastaajista (pb080s)." _n
file write `fh' "Vuosi  Osuus %  GALI %       n  1000 hlöä      A     B     C     D     E     F   n F" _n
forvalues i = 1/`=_N' {
    file write `fh' %5.0f (swv[`i']) "  " %7.1f (sh_dis[`i']) "  " %6.1f (sh_gali[`i']) "  " ///
        %6.0f (n[`i']) "  " %9.0f (pop[`i']) "  " ///
        %5.1f (w_a[`i']) " " %5.1f (w_b[`i']) " " %5.1f (w_c[`i']) " " %5.1f (w_d[`i']) " " ///
        %5.1f (w_e[`i']) " " %5.1f (w_f[`i']) " " %5.0f (n_f[`i']) ///
        (cond(n[`i'] < `min_n', "   (n < `min_n')", "")) _n
}
file write `fh' _n

* By age band and sex
use `out_a', clear
file write `fh' "4. dlltsd = 1 IÄN JA SUKUPUOLEN MUKAAN, YHDISTETYT VUODET" _n
file write `fh' "Ikä" _skip(5) "Sukupuoli" _skip(1) "     n  1000 hlöä      A     B     C     D     E     F   n F" _n
forvalues i = 1/`=_N' {
    local a = ageb[`i']
    local s = dgn[`i']
    local pa = max(1, 8 - ustrlen("`lab_age`a''"))
    local ps = max(1, 10 - ustrlen("`lab_sex`s''"))
    file write `fh' "`lab_age`a''" _skip(`pa') "`lab_sex`s''" _skip(`ps') %6.0f (n[`i']) "  " %9.0f (pop[`i']) "  " ///
        %5.1f (w_a[`i']) " " %5.1f (w_b[`i']) " " %5.1f (w_c[`i']) " " %5.1f (w_d[`i']) " " ///
        %5.1f (w_e[`i']) " " %5.1f (w_f[`i']) " " %5.0f (n_f[`i']) ///
        (cond(n[`i'] < `min_n', "   (n < `min_n')", "")) _n
}
file close `fh'

type "`sum_file'"

di _n as text "Outputs in `dir_out'"
di as text "dta files for 02B_panel_summary_FI.do (Tables 34-37) in `dir_data'"
log close diagwork
set type `type0'
