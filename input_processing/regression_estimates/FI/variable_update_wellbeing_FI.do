/*******************************************************************************
* PROJECT:          SimPathsFI
* DO-FILE NAME:     variable_update_wellbeing_FI.do
* DESCRIPTION:      Builds the exposure and control variables of the wellbeing
*                    models (12 financial distress, 13 life satisfaction, 14
*                    extended health module) on the pooled estimation data.
* COUNTRY:          Finland
* AUTHORS:          Tiina Sävilammi
* LAST UPDATE:      December 2026 TS
********************************************************************************
* NOTES:
*       FI adaptation (2026-10-20, tiinasav): FI translation of the exposure
*       block of UK SimPaths variable_update.do (lines 1236-1330: income,
*       poverty and employment transitions, hours bands). UK builds income
*       and poverty here from ydisp; FI's income, poverty, benefit, distress
*       and life satisfaction variables already come from
*       data_construction/FI/02_create_variables_FI.do (econ_realequivinc,
*       econ_poverty, econ_benefits, financial_distress, dls, lhw), so this
*       file only turns them into the regressors.
*
*       FI adaptation (2026-10-28, tiinasav): the weekly hours dummies follow
*       the hours categories of the FI labour supply model (00A
*       fi_hrs_cat_cutoffs, Labour.java CATEGORY_FI_1-3), not UK's 0/10/20/
*       30/40 bands (lhw_c5): simulated hours come from those categories.
*       Needs fi_hrs_cat_cutoffs from 00A_master_conditions_FI.do.
*
*       USAGE: called by 12, 13 and 14 right after
*           use "$dir_input_data/${country}_pooled_ipop", clear
*           xtset idperson swv
*       and before dropping children (lags need the earlier waves).
*
*       Regressor names are the Java names of UK SimPaths'
*       reg_financial_distress.xlsx / reg_health_wellbeing.xlsx (Person.java
*       DoublesVariables), so the same Java code can read the FI files.
*       Exceptions: Dlltsd_L1 (UK Dlltsd01_L1; FI Java already has Dlltsd_L1),
*       the lagged health dummies Dhe_Fair_L1 ... Dhe_Excellent_L1 that replace
*       UK's SF-12 physical score Dhe_pcs_L1 (not in EU-SILC; user decision
*       2026-10-15), and the region dummies FI1B/FI1C/FI1D.
*
*       Definitions follow FI Java (Person.java getDoubleValue), not UK
*       Stata, where the two differ (CHANGES_TO_CODE.md entry 890):
*        - Employment transitions exclude the long-term sick or disabled, as
*          in Java's EmployedToUnemployed / UnemployedToEmployed /
*          PersistentUnemployed (UK Stata does not exclude them).
*        - RealIncomeChange = ln(y + 1) - ln(y_L1 + 1) when both incomes are
*          non-negative, else 0 (BenefitUnit.java); UK Stata uses
*          D.log_income.
*       The transition dummies are missing when the UK exposure variable
*       (exp_emp, exp_poverty) is missing, so a model using them is
*       estimated on the same sample as UK's factor-variable version
*       (students and retirees in t-1 or t, and the first wave, drop out).
*******************************************************************************/

// FI adaptation (2026-10-20, tiinasav): missing values are -9 in the pooled
// data (02's RECODE MISSING VALUES); 0 is also treated as missing for the
// categorical variables that start at 1, as in 05_reg_health_FI.do.
// FI adaptation (2026-10-28, tiinasav): lhw added for the hours dummies.
foreach v in dls financial_distress econ_poverty econ_benefits lhw lhw_c5 dhh_owned ///
    dlltsd les_c3 les_c4 dhe ydses_c5 dcpst dnc deh_c3 deh_c4 dhhtp_c4 drgn1 ///
    dgn dag dagsq ded {
    capture confirm variable `v'
    if _rc == 0 quietly replace `v' = . if `v' == -9
}
foreach v in dhe deh_c3 les_c3 les_c4 ydses_c5 dhhtp_c4 drgn1 dcpst {
    capture confirm variable `v'
    if _rc == 0 quietly replace `v' = . if `v' == 0
}

sort idperson swv
xtset idperson swv


/********************************* EXPOSURES ***********************************/

* Employment transitions (UK exp_emp: 11 / 13 / 31 / 33)
gen exp_emp = .
replace exp_emp = 11 if L.les_c4 == 1 & les_c4 == 1
replace exp_emp = 13 if L.les_c4 == 1 & les_c4 == 3
replace exp_emp = 31 if L.les_c4 == 3 & les_c4 == 1
replace exp_emp = 33 if L.les_c4 == 3 & les_c4 == 3
lab var exp_emp "Employment transition t-1 -> t (11/13/31/33)"

gen byte EmployedToUnemployed = (exp_emp == 13 & dlltsd != 1) if exp_emp < .
gen byte UnemployedToEmployed = (exp_emp == 31 & L.dlltsd != 1) if exp_emp < .
gen byte PersistentUnemployed = (exp_emp == 33 & dlltsd != 1 & L.dlltsd != 1) if exp_emp < .

* Poverty transitions (UK exp_poverty: 0 / 1 / 2 / 3)
gen exp_poverty = .
replace exp_poverty = 0 if econ_poverty == 0 & L.econ_poverty == 0
replace exp_poverty = 1 if econ_poverty == 1 & L.econ_poverty == 0
replace exp_poverty = 2 if econ_poverty == 0 & L.econ_poverty == 1
replace exp_poverty = 3 if econ_poverty == 1 & L.econ_poverty == 1
lab var exp_poverty "Poverty transition t-1 -> t (0/1/2/3)"

gen byte NonPovertyToPoverty = (exp_poverty == 1) if exp_poverty < .
gen byte PovertyToNonPoverty = (exp_poverty == 2) if exp_poverty < .
gen byte PersistentPoverty   = (exp_poverty == 3) if exp_poverty < .

* Income change (Java definition, see header)
gen double RealIncomeChange = 0 if econ_realequivinc < . & L.econ_realequivinc < .
replace RealIncomeChange = ln(econ_realequivinc + 1) - ln(L.econ_realequivinc + 1) ///
    if econ_realequivinc >= 0 & L.econ_realequivinc >= 0 & ///
    econ_realequivinc < . & L.econ_realequivinc < .
gen byte RealIncomeDecrease_D = (econ_realequivinc < L.econ_realequivinc) ///
    if econ_realequivinc < . & L.econ_realequivinc < .

* Financial distress: current (DLS2, H1b) and lagged (FD).
* UK names both "FinancialDistress" in their own sheets; 12 renames the lag.
// FI adaptation (2026-10-22, tiinasav): the lagged exposures (t-2 -> t-1)
// of the removed H1 lag spec are no longer built.
gen byte FinancialDistress    = financial_distress
gen byte FinancialDistress_L1 = L.financial_distress


/********************************* CONTROLS ************************************/

gen byte D_Home_owner_L1 = L.dhh_owned
gen byte Dcpst_Single_L1 = (L.dcpst == 2) if L.dcpst < .
gen Dnc_L1 = L.dnc
gen byte Dlltsd_L1 = L.dlltsd
gen Dls_L1 = L.dls
gen Dag_L1 = L.dag
gen Dag_sq_L1 = L.dagsq
gen byte Dgn = dgn
gen byte Deh_c3_Medium = (deh_c3 == 2) if deh_c3 < .
gen byte Deh_c3_Low    = (deh_c3 == 3) if deh_c3 < .
forvalues q = 2/5 {
    gen byte Ydses_c5_Q`q'_L1 = (L.ydses_c5 == `q') if L.ydses_c5 < .
}
* Lagged self-rated health, reference Poor (replaces UK's Dhe_pcs_L1)
gen byte Dhe_Fair_L1      = (L.dhe == 2) if L.dhe < .
gen byte Dhe_Good_L1      = (L.dhe == 3) if L.dhe < .
gen byte Dhe_VeryGood_L1  = (L.dhe == 4) if L.dhe < .
gen byte Dhe_Excellent_L1 = (L.dhe == 5) if L.dhe < .
* Lagged region (UK L.drgn1), reference ${drgn1_lvl1_name}; names from 00A
gen byte ${drgn1_lvl2_name} = (L.drgn1 == ${drgn1_lvl2}) if L.drgn1 < .
gen byte ${drgn1_lvl3_name} = (L.drgn1 == ${drgn1_lvl3}) if L.drgn1 < .
gen byte ${drgn1_lvl4_name} = (L.drgn1 == ${drgn1_lvl4}) if L.drgn1 < .
* Weekly hours categories, reference 0 hours
// FI adaptation (2026-10-28, tiinasav): categories of the FI labour supply
// model instead of UK's lhw_c5 bands (6-15, 16-25, 26-35, 36+), at the user's
// request. Simulated hours come from these categories, so UK's 6-15 and 26-35
// would never occur in a run. With fi_hrs_cat_cutoffs "34 40" the dummies are
// Lhw_1_34, Lhw_35_40 and Lhw_41plus; the bounds match Labour.java's
// convertHoursToLabour (hours > 0 and <= 34, <= 40, above 40).
if "${fi_hrs_cat_cutoffs}" == "" {
    display as error "Required global fi_hrs_cat_cutoffs not set. Run the current 00A_master_conditions_FI.do first, in this Stata session."
    exit 198
}
local hrs_lo 1
local hrs_prev 0
foreach c of global fi_hrs_cat_cutoffs {
    gen byte Lhw_`hrs_lo'_`c' = (lhw > `hrs_prev' & lhw <= `c') if lhw < .
    local hrs_prev `c'
    local hrs_lo = `c' + 1
}
gen byte Lhw_`hrs_lo'plus = (lhw > `hrs_prev') if lhw < .
gen Ypncp_L1  = L.ypncp
gen Ypnoab_L1 = L.ypnoab
* UK names the lagged benefit indicator D_Econ_benefits (no _L1), as does Java
gen byte D_Econ_benefits = L.econ_benefits
* Time: stm is the calendar year in the pooled data
gen Year_transformed = stm - 2000
gen byte Y2020 = (stm == 2020)
gen byte Y2021 = (stm == 2021)
