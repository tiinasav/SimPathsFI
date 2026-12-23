**************************************************************************
* 			EU SILC (PL_2019_b3)
*			Labour supply estimation for couples 
* AUTHORS:     PL original (SimPathsEU), Tiina Sävilammi (FI adaptation)
* LAST UPDATE: December 2026
************************************************************************
/*
// @@@ SPECIFICATION @@@
Consumption-leisure preferences using a quadratic utility function with fixed costs. 
One model for couples with men and women's  fixed cost, using predicted wages for everyone 
*/
// FI adaptation (2026-09-29, tiinasav): FI copy of PL's script, run by FI
// master-elast.do. Changes, each marked below:
// - coefficients go to reg_labourSupplyUtility.xlsx (the workbook FI
//   master-elast.do starts with its Info sheet) - PL: _PL;
// - asclogit gets basealternative(0), the zero-hours alternative. Without
//   it asclogit normalises on the most frequently chosen alternative, and
//   the REGRESSOR rows written below (Liwwh_1 ... for the working
//   alternatives, as Java's BenefitUnit.Regressors read them, with no term
//   for zero hours) would then label the coefficients of the wrong
//   alternatives. In PL zero hours was presumably the most frequent choice;
//   in FI a full-time category may well be. The number of coefficients is
//   then checked against the number of REGRESSOR rows before writing;
// - FUSE-safe fi_log_using / fi_graph_export / fi_graph_save / fi_esttab;
// - n_choices from FI master-elast.do.
// FI adaptation (2026-11-20, tiinasav): the model chosen in the L1-L7
// work of 2026-11 (user decision 2026-11-20; the L1-L7 scripts are in
// labour_supply/arkisto/). Changes, each marked below:
// - asclogit with the weight dwt and standard errors clustered by
//   household (temp_idorighh) - PL: unweighted, not clustered;
// - the self-employed out (temp_se, script 1), the whole couple if either
//   partner is self-employed (user decision 2026-11-09);
// - the income regressors of the rows with a wage x 1.1 recomputed from
//   their own income, and the own-wage elasticities of the summary table
//   from expected hours (fi_ls_elast.ado): women's hours with the woman's
//   wage, men's hours with the man's - PL: from random draws, with the
//   observed income's regressors on those rows, and the women's row of
//   the table held the men's hours with the woman's wage;
// - the shares and means of the summary table weighted by dwt, the
//   observed hours without the appended rows.
// FI adaptation (2026-12-08, tiinasav): the woman's child terms are also
// saved to ls_l3_child_terms.dta for script 4e, which copies them onto
// the L1 and L4 sheets (00A's ls_child_copy, user decision 2026-12-08).

global file_log="${log}/couples_elast-std-simple"
// FI adaptation (2026-09-29, tiinasav): n_choices comes from FI master-elast.do (00A's fi_hrs_cat_cutoffs), as in the other FI copies - PL: set to 4 here
*global n_choices = 4           // 4 choices: no work, plus 3 hours brackets. 						   
// FI adaptation (2026-10-05, tiinasav): n_draws (PL: 100 here) is set in 00A under PL's name.
*PL original: global n_draws=100  //modify when computing elasticity100



*Housekeeping
capture log close

fi_log_using "$file_log", replace // FI adaptation (2026-09-29, tiinasav): FUSE read-only-safe log using (fi_log_using.ado)
cd "$local_data"

*=======================================================================
*           estimate hours of work for couples with female and male partners
*   Note: it is fine to use temp_idorigperson2 to be the couple's identifier 
*         as this is cross-sectional data and the partner does not vary
*=======================================================================
use couples_wage$impmethod, clear
// FI adaptation (2026-11-23, tiinasav): the sample drops below are counted
// for the 11B report (fi_ls_drop_log.ado, diag_11_ls_drops_FI.dta; user
// request 2026-11-23). PL: no such record.
fi_ls_drop_log, script(4c) reset
fi_ls_drop_log, script(4c) step("Cases in the sample file (2b)") order(1)

// FI adaptation (2026-11-20, tiinasav): the self-employed out of the
// estimation (user decision 2026-11-09, kept 2026-11-20): the whole couple
// if either partner's self-employment income exceeded the wage income in
// the income year (script 1's temp_se; the woman's from temp_file.dta,
// matched by temp_idorigpartner). Script 1 builds all their alternatives'
// earnings as self-employment income, and the unemployment benefit rules
// take the wage basis from wage income, which is 0 for them. PL: no such
// drop.
capture confirm variable temp_se temp_idorigpartner
if _rc != 0 {
    display as error "4c: temp_se or temp_idorigpartner not in couples_wage$impmethod - run script 1 and 2b again."
    exit 111
}
capture confirm file "temp_file.dta"
if _rc != 0 {
    display as error "4c: temp_file.dta (script 1) not in $local_data - needed for the woman's temp_se."
    exit 601
}
preserve
use temp_idorigperson2 temp_se using "temp_file.dta", clear
collapse (max) fi_sp_se = temp_se, by(temp_idorigperson2)
rename temp_idorigperson2 temp_idorigpartner
tempfile fi_sps
save `fi_sps'
restore
merge m:1 temp_idorigpartner using `fi_sps', keep(master match) nogenerate
tempvar fi_se
bysort temp_idorigperson2: egen byte `fi_se' = max(temp_se == 1 | fi_sp_se == 1)
count if `fi_se' == 1 & temp_choicehh == 1
display as text "4c: couples out because of self-employment: " r(N)
fi_ls_drop_log if `fi_se' == 1, script(4c) step("Self-employed (temp_se)") order(2)
drop if `fi_se' == 1
drop `fi_se' fi_sp_se
// FI adaptation (2026-11-20, tiinasav): couples whose household's other
// market income (capital and property income, private pensions and
// transfers; both partners) is outside the p1-p99 cut points of 00A out
// (user decision 2026-11-20; fi_ls_othinc_trim.ado). PL: no such drop.
fi_ls_othinc_trim, output("individuals_output_wage$impmethod.dta") tempfile("temp_file.dta") label("4c")
// FI adaptation (2026-11-23, tiinasav): the cases left for the estimation,
// counted for the 11B report, and their ids saved, so that 11B's income
// tables and graphs show the estimation sample (user request 2026-11-23).
fi_ls_drop_log, script(4c) step("Cases left for the estimation") order(9)
preserve
    quietly keep if temp_choicehh == 1 & sim_flag != 1
    keep temp_idorigperson2
    quietly duplicates drop
    fi_save "ls_estsample_4c.dta", replace
restore


// FI adaptation (2026-12-03, tiinasav): the model is written out with its
// variable names in the asclogit commands below (user decision
// 2026-12-03), one command for each value of 00A's ls_child_terms, the
// choice of model. PL lists the variables in the global vars
// ("hhcon_100 hhcon2_10000 leisure sp_leisure leisure2 sp_leisure2
// lei_sp_lei lei_hhcon_100 sp_lei_hhcon_100 hrs_40plus sp_hrs_40plus",
// with the comment "fixed_cost sp_fixed_cost") and estimates with $vars.
// FI adaptation (2026-12-01, tiinasav): the child terms are leisure x
// 1[youngest child aged 0 / 1 / 2] (script 2b: lei_ych0-lei_ych2 the
// man's, sp_lei_ych0-sp_lei_ych2 the woman's), after sp_hrs_40plus; on the
// Couples sheet MaleLeisure_YoungestChild0-2 and
// FemaleLeisure_YoungestChild0-2 after Hrs_40plus_Female.
// FI adaptation (2026-12-03, tiinasav): child terms only in this model, L3
// (user decision 2026-12-03). ls_child_terms 1 = both partners' (run B of
// 2026-12-02), 2 = the woman's only (the man's three were not significant
// in run B: z -1.32 / -0.77 / 1.24), 0 = none.
if !inlist(${ls_child_terms}, 0, 1, 2) {
    display as error "4c: 00A's ls_child_terms is ${ls_child_terms} - 0, 1 or 2 expected."
    exit 198
}
local fi_nch = cond(${ls_child_terms} == 1, 6, cond(${ls_child_terms} == 2, 3, 0))
if `fi_nch' > 0 {
    // FI adaptation (2026-12-01, tiinasav): the terms are always in the
    // model (the Couples sheet has fixed rows), so an age below 00A's
    // ls_child_min_n, or with all partners of the sex working or none, is
    // only warned about here (run A of 2026-12-01: 95 / 70 / 54 couples
    // with a youngest child aged 0 / 1 / 2; a small cell is likely only
    // with ls_debug_share below 1).
    local fi_hl "lhw sp_lhw"
    if ${ls_child_terms} == 2 local fi_hl "sp_lhw"
    forvalues fi_a = 0/2 {
        quietly count if temp_ych`fi_a' == 1 & temp_choicehh == 1 & sim_flag == 0
        local fi_cn = r(N)
        foreach fi_h of local fi_hl {
            quietly count if temp_ych`fi_a' == 1 & temp_choicehh == 1 & sim_flag == 0 & `fi_h' > 0 & !missing(`fi_h')
            local fi_cw = r(N)
            if `fi_cn' < ${ls_child_min_n} | `fi_cw' == 0 | `fi_cw' == `fi_cn' {
                display as error "WARNING 4c: `fi_cn' couples with a youngest child aged `fi_a', `fi_cw' of them with `fi_h' > 0 - below ls_child_min_n = ${ls_child_min_n} or all / none working; the coefficient of its child term rests on few cases or cannot be estimated."
            }
        }
    }
}
************************************************************************************************************************************************
//clogit temp_choicehh $vars , group (temp_idorigperson2)
// FI adaptation (2026-09-29, tiinasav): basealternative(0) - see the header note (PL: asclogit's default, the most frequent alternative)
// FI adaptation (2026-11-20, tiinasav): [pweight = dwt] and
// vce(cluster temp_idorighh) - see the header note (PL: unweighted)
if ${ls_child_terms} == 1 {
    asclogit temp_choicehh hhcon_100 hhcon2_10000 leisure sp_leisure leisure2 sp_leisure2 lei_sp_lei lei_hhcon_100 sp_lei_hhcon_100 hrs_40plus sp_hrs_40plus lei_ych0 lei_ych1 lei_ych2 sp_lei_ych0 sp_lei_ych1 sp_lei_ych2 [pweight = dwt],  case(temp_idorigperson2) alt(temp_seq) casevar(liwwh liwwh2 sp_liwwh sp_liwwh2) basealternative(0) nocons vce(cluster temp_idorighh)
}
else if ${ls_child_terms} == 2 {
    asclogit temp_choicehh hhcon_100 hhcon2_10000 leisure sp_leisure leisure2 sp_leisure2 lei_sp_lei lei_hhcon_100 sp_lei_hhcon_100 hrs_40plus sp_hrs_40plus sp_lei_ych0 sp_lei_ych1 sp_lei_ych2 [pweight = dwt],  case(temp_idorigperson2) alt(temp_seq) casevar(liwwh liwwh2 sp_liwwh sp_liwwh2) basealternative(0) nocons vce(cluster temp_idorighh)
}
else {
    asclogit temp_choicehh hhcon_100 hhcon2_10000 leisure sp_leisure leisure2 sp_leisure2 lei_sp_lei lei_hhcon_100 sp_lei_hhcon_100 hrs_40plus sp_hrs_40plus [pweight = dwt],  case(temp_idorigperson2) alt(temp_seq) casevar(liwwh liwwh2 sp_liwwh sp_liwwh2) basealternative(0) nocons vce(cluster temp_idorighh)
}
// FI adaptation (2026-09-29, tiinasav): one coefficient per REGRESSOR row written to the Couples sheet below, in e(b)'s order
// FI adaptation (2026-12-01, tiinasav): 71 + the child terms (fi_nch, above)
if colsof(e(b)) != 71 + `fi_nch' {
    display as error "asclogit returned " colsof(e(b)) " coefficients, but " 71 + `fi_nch' " REGRESSOR rows are written for Couples - the sheet would pair names with the wrong coefficients. Coefficients:"
    matrix list e(b)
    exit 498
}
if `fi_nch' > 0 {
    local fi_bn : colnames e(b)
    * an omitted (all-zero) term is named o.<name> in e(b)
    local fi_bn : subinstr local fi_bn "o." "", all
    local fi_first "sp_lei_ych0"
    if ${ls_child_terms} == 1 local fi_first "lei_ych0"
    local fi_p0 : list posof "`fi_first'" in fi_bn
    local fi_p5 : list posof "sp_lei_ych2" in fi_bn
    local fi_plast = 11 + `fi_nch'
    if `fi_p0' != 12 | `fi_p5' != `fi_plast' {
        display as error "the child terms are not the 12th-`fi_plast'th coefficients (after sp_hrs_40plus) - the REGRESSOR rows ...Leisure_YoungestChild0-2 would not match. Coefficients:"
        matrix list e(b)
        exit 498
    }
}
*************************************************************************************************************************************************

gen ll = (e(ll)) //gen log likelihood 

eststo couples_wage$impmethod
capture drop sample_couples
gen sample_couples=(e(sample))


//version 13

//////////////////////////////
//output estimation results //
//////////////////////////////
* output labels 
// FI adaptation (2026-12-03, tiinasav): sheet("Couples", replace) clears
// the sheet before this run writes it (putexcel clears it once, at the
// first write after this set; the other sheets of the workbook stay).
// The sheet has 77 or 74 rows depending on ls_child_terms, and with
// modify alone a shorter sheet kept the old run's last rows and
// covariance columns: run C of 2026-12-03 (74 rows, written over run B's
// 77) kept three of run B's rows, LiwwhSq_Male_33, Liwwh_Female_33 and
// LiwwhSq_Female_33, so the sheet had those names twice. PL: sheet("Couples") modify.
putexcel set "$results/reg_labourSupplyUtility", sheet("Couples", replace) modify // FI adaptation (2026-09-29, tiinasav): FI workbook - PL: reg_labourSupplyUtility_PL
putexcel A1 = "REGRESSOR"
putexcel A2 = "IncomeDiv100"
putexcel A3 = "IncomeSqDiv10000"
putexcel A4 = "MaleLeisure"
putexcel A5 = "FemaleLeisure"
putexcel A6 = "MaleLeisureSq"
putexcel A7 = "FemaleLeisureSq"
putexcel A8 = "MaleLeisure_FemaleLeisure"
putexcel A9 = "MaleLeisure_IncomeDiv100"
putexcel A10 = "FemaleLeisure_IncomeDiv100"
putexcel A11 = "Hrs_40plus_Male"
putexcel A12 = "Hrs_40plus_Female"
putexcel A13 = "Liwwh_Male_1"
putexcel A14 = "LiwwhSq_Male_1"
putexcel A15 = "Liwwh_Female_1"
putexcel A16 = "LiwwhSq_Female_1"
putexcel A17 = "Liwwh_Male_2"
putexcel A18 = "LiwwhSq_Male_2"
putexcel A19 = "Liwwh_Female_2"
putexcel A20 = "LiwwhSq_Female_2"
putexcel A21 = "Liwwh_Male_3"
putexcel A22 = "LiwwhSq_Male_3"
putexcel A23 = "Liwwh_Female_3"
putexcel A24 = "LiwwhSq_Female_3"
putexcel A25 = "Liwwh_Male_10"
putexcel A26 = "LiwwhSq_Male_10"
putexcel A27 = "Liwwh_Female_10"
putexcel A28 = "LiwwhSq_Female_10"
putexcel A29 = "Liwwh_Male_11"
putexcel A30 = "LiwwhSq_Male_11"
putexcel A31 = "Liwwh_Female_11"
putexcel A32 = "LiwwhSq_Female_11"
putexcel A33 = "Liwwh_Male_12"
putexcel A34 = "LiwwhSq_Male_12"
putexcel A35 = "Liwwh_Female_12"
putexcel A36 = "LiwwhSq_Female_12"
putexcel A37 = "Liwwh_Male_13"
putexcel A38 = "LiwwhSq_Male_13"
putexcel A39 = "Liwwh_Female_13"
putexcel A40 = "LiwwhSq_Female_13"
putexcel A41 = "Liwwh_Male_20"
putexcel A42 = "LiwwhSq_Male_20"
putexcel A43 = "Liwwh_Female_20"
putexcel A44 = "LiwwhSq_Female_20"
putexcel A45 = "Liwwh_Male_21"
putexcel A46 = "LiwwhSq_Male_21"
putexcel A47 = "Liwwh_Female_21"
putexcel A48 = "LiwwhSq_Female_21"
putexcel A49 = "Liwwh_Male_22"
putexcel A50 = "LiwwhSq_Male_22"
putexcel A51 = "Liwwh_Female_22"
putexcel A52 = "LiwwhSq_Female_22"
putexcel A53 = "Liwwh_Male_23"
putexcel A54 = "LiwwhSq_Male_23"
putexcel A55 = "Liwwh_Female_23"
putexcel A56 = "LiwwhSq_Female_23"
putexcel A57 = "Liwwh_Male_30"
putexcel A58 = "LiwwhSq_Male_30"
putexcel A59 = "Liwwh_Female_30"
putexcel A60 = "LiwwhSq_Female_30"
putexcel A61 = "Liwwh_Male_31"
putexcel A62 = "LiwwhSq_Male_31"
putexcel A63 = "Liwwh_Female_31"
putexcel A64 = "LiwwhSq_Female_31"
putexcel A65 = "Liwwh_Male_32"
putexcel A66 = "LiwwhSq_Male_32"
putexcel A67 = "Liwwh_Female_32"
putexcel A68 = "LiwwhSq_Female_32"
putexcel A69 = "Liwwh_Male_33"
putexcel A70 = "LiwwhSq_Male_33"
putexcel A71 = "Liwwh_Female_33"
putexcel A72 = "LiwwhSq_Female_33"

putexcel B1 = "COEFFICIENT"
putexcel C1 = "IncomeDiv100"
putexcel D1 = "IncomeSqDiv10000"
putexcel E1 = "MaleLeisure"
putexcel F1 = "FemaleLeisure"
putexcel G1 = "MaleLeisureSq"
putexcel H1 = "FemaleLeisureSq"
putexcel I1 = "MaleLeisure_FemaleLeisure"
putexcel J1 = "MaleLeisure_IncomeDiv100"
putexcel K1 = "FemaleLeisure_IncomeDiv100"
putexcel L1 = "Hrs_40plus_Male"
putexcel M1 = "Hrs_40plus_Female"
putexcel N1 = "Liwwh_Male_1"
putexcel O1 = "LiwwhSq_Male_1"
putexcel P1 = "Liwwh_Female_1"
putexcel Q1 = "LiwwhSq_Female_1"
putexcel R1 = "Liwwh_Male_2"
putexcel S1 = "LiwwhSq_Male_2"
putexcel T1 = "Liwwh_Female_2"
putexcel U1 = "LiwwhSq_Female_2"
putexcel V1 = "Liwwh_Male_3"
putexcel W1 = "LiwwhSq_Male_3"
putexcel X1 = "Liwwh_Female_3"
putexcel Y1 = "LiwwhSq_Female_3"
putexcel Z1 = "Liwwh_Male_10"
putexcel AA1 = "LiwwhSq_Male_10"
putexcel AB1 = "Liwwh_Female_10"
putexcel AC1 = "LiwwhSq_Female_10"
putexcel AD1 = "Liwwh_Male_11"
putexcel AE1 = "LiwwhSq_Male_11"
putexcel AF1 = "Liwwh_Female_11"
putexcel AG1 = "LiwwhSq_Female_11"
putexcel AH1 = "Liwwh_Male_12"
putexcel AI1 = "LiwwhSq_Male_12"
putexcel AJ1 = "Liwwh_Female_12"
putexcel AK1 = "LiwwhSq_Female_12"
putexcel AL1 = "Liwwh_Male_13"
putexcel AM1 = "LiwwhSq_Male_13"
putexcel AN1 = "Liwwh_Female_13"
putexcel AO1 = "LiwwhSq_Female_13"
putexcel AP1 = "Liwwh_Male_20"
putexcel AQ1 = "LiwwhSq_Male_20"
putexcel AR1 = "Liwwh_Female_20"
putexcel AS1 = "LiwwhSq_Female_20"
putexcel AT1 = "Liwwh_Male_21"
putexcel AU1 = "LiwwhSq_Male_21"
putexcel AV1 = "Liwwh_Female_21"
putexcel AW1 = "LiwwhSq_Female_21"
putexcel AX1 = "Liwwh_Male_22"
putexcel AY1 = "LiwwhSq_Male_22"
putexcel AZ1 = "Liwwh_Female_22"
putexcel BA1 = "LiwwhSq_Female_22"
putexcel BB1 = "Liwwh_Male_23"
putexcel BC1 = "LiwwhSq_Male_23"
putexcel BD1 = "Liwwh_Female_23"
putexcel BE1 = "LiwwhSq_Female_23"
putexcel BF1 = "Liwwh_Male_30"
putexcel BG1 = "LiwwhSq_Male_30"
putexcel BH1 = "Liwwh_Female_30"
putexcel BI1 = "LiwwhSq_Female_30"
putexcel BJ1 = "Liwwh_Male_31"
putexcel BK1 = "LiwwhSq_Male_31"
putexcel BL1 = "Liwwh_Female_31"
putexcel BM1 = "LiwwhSq_Female_31"
putexcel BN1 = "Liwwh_Male_32"
putexcel BO1 = "LiwwhSq_Male_32"
putexcel BP1 = "Liwwh_Female_32"
putexcel BQ1 = "LiwwhSq_Female_32"
putexcel BR1 = "Liwwh_Male_33"
putexcel BS1 = "LiwwhSq_Male_33"
putexcel BT1 = "Liwwh_Female_33"
putexcel BU1 = "LiwwhSq_Female_33"
// FI adaptation (2026-12-01, tiinasav): with child terms all the names
// again, the child terms after Hrs_40plus_Female in e(b)'s order
// (fi_ls_sheet_labels.ado): ls_child_terms 1 = 77 rows, 2 = 74 rows (the
// woman's only, 2026-12-03). Java reads them from BenefitUnit.java's
// regressors (CHANGES_TO_CODE.md, 876).
if ${ls_child_terms} == 1 fi_ls_sheet_labels "IncomeDiv100 IncomeSqDiv10000 MaleLeisure FemaleLeisure MaleLeisureSq FemaleLeisureSq MaleLeisure_FemaleLeisure MaleLeisure_IncomeDiv100 FemaleLeisure_IncomeDiv100 Hrs_40plus_Male Hrs_40plus_Female MaleLeisure_YoungestChild0 MaleLeisure_YoungestChild1 MaleLeisure_YoungestChild2 FemaleLeisure_YoungestChild0 FemaleLeisure_YoungestChild1 FemaleLeisure_YoungestChild2 Liwwh_Male_1 LiwwhSq_Male_1 Liwwh_Female_1 LiwwhSq_Female_1 Liwwh_Male_2 LiwwhSq_Male_2 Liwwh_Female_2 LiwwhSq_Female_2 Liwwh_Male_3 LiwwhSq_Male_3 Liwwh_Female_3 LiwwhSq_Female_3 Liwwh_Male_10 LiwwhSq_Male_10 Liwwh_Female_10 LiwwhSq_Female_10 Liwwh_Male_11 LiwwhSq_Male_11 Liwwh_Female_11 LiwwhSq_Female_11 Liwwh_Male_12 LiwwhSq_Male_12 Liwwh_Female_12 LiwwhSq_Female_12 Liwwh_Male_13 LiwwhSq_Male_13 Liwwh_Female_13 LiwwhSq_Female_13 Liwwh_Male_20 LiwwhSq_Male_20 Liwwh_Female_20 LiwwhSq_Female_20 Liwwh_Male_21 LiwwhSq_Male_21 Liwwh_Female_21 LiwwhSq_Female_21 Liwwh_Male_22 LiwwhSq_Male_22 Liwwh_Female_22 LiwwhSq_Female_22 Liwwh_Male_23 LiwwhSq_Male_23 Liwwh_Female_23 LiwwhSq_Female_23 Liwwh_Male_30 LiwwhSq_Male_30 Liwwh_Female_30 LiwwhSq_Female_30 Liwwh_Male_31 LiwwhSq_Male_31 Liwwh_Female_31 LiwwhSq_Female_31 Liwwh_Male_32 LiwwhSq_Male_32 Liwwh_Female_32 LiwwhSq_Female_32 Liwwh_Male_33 LiwwhSq_Male_33 Liwwh_Female_33 LiwwhSq_Female_33"
if ${ls_child_terms} == 2 fi_ls_sheet_labels "IncomeDiv100 IncomeSqDiv10000 MaleLeisure FemaleLeisure MaleLeisureSq FemaleLeisureSq MaleLeisure_FemaleLeisure MaleLeisure_IncomeDiv100 FemaleLeisure_IncomeDiv100 Hrs_40plus_Male Hrs_40plus_Female FemaleLeisure_YoungestChild0 FemaleLeisure_YoungestChild1 FemaleLeisure_YoungestChild2 Liwwh_Male_1 LiwwhSq_Male_1 Liwwh_Female_1 LiwwhSq_Female_1 Liwwh_Male_2 LiwwhSq_Male_2 Liwwh_Female_2 LiwwhSq_Female_2 Liwwh_Male_3 LiwwhSq_Male_3 Liwwh_Female_3 LiwwhSq_Female_3 Liwwh_Male_10 LiwwhSq_Male_10 Liwwh_Female_10 LiwwhSq_Female_10 Liwwh_Male_11 LiwwhSq_Male_11 Liwwh_Female_11 LiwwhSq_Female_11 Liwwh_Male_12 LiwwhSq_Male_12 Liwwh_Female_12 LiwwhSq_Female_12 Liwwh_Male_13 LiwwhSq_Male_13 Liwwh_Female_13 LiwwhSq_Female_13 Liwwh_Male_20 LiwwhSq_Male_20 Liwwh_Female_20 LiwwhSq_Female_20 Liwwh_Male_21 LiwwhSq_Male_21 Liwwh_Female_21 LiwwhSq_Female_21 Liwwh_Male_22 LiwwhSq_Male_22 Liwwh_Female_22 LiwwhSq_Female_22 Liwwh_Male_23 LiwwhSq_Male_23 Liwwh_Female_23 LiwwhSq_Female_23 Liwwh_Male_30 LiwwhSq_Male_30 Liwwh_Female_30 LiwwhSq_Female_30 Liwwh_Male_31 LiwwhSq_Male_31 Liwwh_Female_31 LiwwhSq_Female_31 Liwwh_Male_32 LiwwhSq_Male_32 Liwwh_Female_32 LiwwhSq_Female_32 Liwwh_Male_33 LiwwhSq_Male_33 Liwwh_Female_33 LiwwhSq_Female_33"

* output coefficients 
matrix results = r(table)
matrix results = results[1..6,1...]'   //extract the first six rows of results, and then transpose results
putexcel B2 = matrix(results /*, names*/ ) //names nformat(number_d2)  //write in Excel from cell B2 

* output variance-covariance matrix 
matrix results=e(V)
putexcel C2 = matrix(results /*, names*/ ) //names nformat(number_d2)  //write e(V) in Excel from cell C2 

// FI adaptation (2026-12-08, tiinasav): the woman's three child terms
// (sp_lei_ych0-sp_lei_ych2: the coefficient and its own variance, from
// e(b) and e(V) in full precision) saved for script 4e, which copies them
// onto the L1 and L4 sheets with 00A's ls_child_copy 1 (user decision
// 2026-12-08). Saved whenever the model has them; 4e checks them against
// this run's Couples sheet. An omitted term (o. in e(b)) has variance 0,
// which 4e refuses.
if `fi_nch' > 0 {
    tempname fi_cb fi_cV
    matrix `fi_cb' = e(b)
    matrix `fi_cV' = e(V)
    preserve
    clear
    quietly set obs 3
    quietly gen byte age = _n - 1
    quietly gen double coef = .
    quietly gen double var = .
    forvalues fi_a = 0/2 {
        local fi_j : list posof "sp_lei_ych`fi_a'" in fi_bn
        quietly replace coef = `fi_cb'[1, `fi_j'] in `=`fi_a' + 1'
        quietly replace var = `fi_cV'[`fi_j', `fi_j'] in `=`fi_a' + 1'
    }
    fi_save "ls_l3_child_terms.dta", replace
    restore
}


******************
*Predict choices *
******************
*predictions from the model, we store epsilons required for counterfactuals and predicted probabilities
predict double pred_prob 											//predicted probabilities (deterministic)
// FI adaptation (2026-12-01, tiinasav): observed and predicted (expected) share working by the youngest child's age, women (sp_lhw) and men (lhw), for the 11B report (fi_ls_childfit.ado; user decision 2026-12-01)
fi_ls_childfit if sim_flag == 0, model(L3) prob(pred_prob) hours(sp_lhw) sex(0)
fi_ls_childfit if sim_flag == 0, model(L3) prob(pred_prob) hours(lhw) sex(1)
// FI adaptation (2026-12-03, tiinasav): observed and predicted work by age, education and number of children (the woman with sp_ variables), with 95% CI, for 11B's fit check of the utility models (fi_ls_groupfit.ado; user request 2026-12-03)
fi_ls_groupfit if e(sample), model(L3) prob(pred_prob) hours(sp_lhw) sex(0) age(sp_dag) edu(sp_temp_d_deh_) nch(temp_n_ch)
fi_ls_groupfit if e(sample), model(L3) prob(pred_prob) hours(lhw) sex(1) age(dag) edu(temp_d_deh_) nch(temp_n_ch)
predict double pred_utility , xb										//deterministic component of utility
sum pred_utility 

/*
*method 1 															
*the highest deterministic utility is chosen
bys temp_idorigperson2: egen double max_utility1=max(pred_utility)		//for each agent var with highest utility 
gen pred_choicehh1=(max_utility1==pred_utility)						//dummy for predicted choices

gen pred_lhw1=lhw if pred_choicehh1==1									//male predicted hours of work pred_lhw
gen pred_sp_lhw1=sp_lhw if pred_choicehh1==1									//female predicted hours of work pred_lhw

bys temp_idorigperson2: egen temp_pred_lhw1=total(pred_lhw1)				//expand pred_lhw to all alternatives
replace pred_lhw1=temp_pred_lhw1									//expand pred_lhw to all alternatives

bys temp_idorigperson2: egen temp_pred_sp_lhw1=total(pred_sp_lhw1)				//expand pred_sp_lhw to all alternatives
replace pred_sp_lhw1=temp_pred_sp_lhw1									//expand pred_sp_lhw to all alternatives
*/

*method 2

*the highest utility=deterministic+stochastic is chosen

// FI adaptation (2026-10-05, tiinasav): seed from 00A (ls_seed_draws) - PL: 339487731
set seed ${ls_seed_draws}
gen double epsilon2= -log(-log(runiform()))	 						//random draw from an extreme value distribution (required for counterfactual)
gen double pred_utility2= pred_utility+epsilon2 					//utility=deterministic utility+stochastic utility
bys temp_idorigperson2: egen double max_utility2=max(pred_utility2) 		//for each agent highest utility 
gen pred_choicehh2=(max_utility2==pred_utility2) 					//dummy for predicted choices

gen pred_lhw2=lhw if pred_choicehh2==1							//male predicted hours of work
gen pred_sp_lhw2=sp_lhw if pred_choicehh2==1							//female predicted hours of work

bys temp_idorigperson2: egen temp_pred_lhw2=total(pred_lhw2) 				//expand pred_lhw2 to all alternatives
replace pred_lhw2=temp_pred_lhw2 								//expand pred_lhw2 to all alternatives

bys temp_idorigperson2: egen temp_pred_sp_lhw2=total(pred_sp_lhw2) 				//expand pred_sp_lhw2 to all alternatives
replace pred_sp_lhw2=temp_pred_sp_lhw2 								//expand pred_sp_lhw2 to all alternatives


**hours fit (histograms for two genders with 2 utility prediction methods)


*foreach j in 1 2{ //loop begin for utility prediction method 

/////////////////////////////////
///hours fit graph (histogram) //
/////////////////////////////////
twoway (histogram temp_hh_alt if temp_choicehh==1, xlabel(1/16, valuelabel noticks angle(45)) percent width(0.8) color(green)) ///
       (histogram temp_hh_alt if pred_choicehh2==1, percent width(0.8) fcolor(none) lcolor(black)), ///
       legend(order(1 "observed" 2 "predicted")) ///
       subtitle("Couples, both LS flexible") note("(male hours, female hours)")	

	
fi_graph_save "$results_ls/couples/his_hoursfit.gph", replace // FI adaptation (2026-09-30, tiinasav): FUSE-safe fi_graph_save (a real run stopped here on a read-only .gph)
fi_graph_export "$results_ls/couples/his_hoursfit_couples.png", as(png) replace // FI adaptation (2026-09-29, tiinasav): FUSE-safe fi_graph_export



*}  //loop end for utility prediction method

*method 1
//tab pred_lhw1 lhw if temp_choicehh==1 , m  //hours fit confusion matrix
//tab pred_sp_lhw1 sp_lhw if temp_choicehh==1 , m  //hours fit confusion matrix

*method 2	
//tab pred_lhw2 lhw if temp_choicehh==1 , m  //hours fit confusion matrix
//tab pred_sp_lhw2 sp_lhw if temp_choicehh==1 , m  //hours fit confusion matrix


sum ils_dispy hhcon
//save temp_file2_wage2.dta, replace

///////////////////////////////////////
//export estimation results to Excel //
///////////////////////////////////////
//capture erase couples_lslogit.csv
//esttab  couples_wage1 using couples_clogit.csv, replace label cells(b(star fmt(a3)) t(par fmt(2)))
// FI adaptation (2026-10-05, tiinasav): income note in EUR - PL (copied from HU/UK): "hundreds of HUF" / "hundreds of British Pounds".
fi_esttab  couples_wage$impmethod using "$results_ls/couples/ls_couples.tex", replace label cells(b(star fmt(3))) stats(ll r2_p N ) nonumbers  ///
collabels(none) ///
title(Labour supply (utility function) estimation: Couples. ///
		Notes: Income in hundreds of EUR. ///
\label{tab:hours-couples}) ///
varlabels(r2_p pseudo-R^2) ///
addnote("*** Results significant at 0.1\%, ** 1\%, * 5\%.") //for writing tex including female and male(including at least three non-zero digits)


// FI adaptation (2026-10-05, tiinasav): income note in EUR - PL (copied from HU/UK): "hundreds of HUF" / "hundreds of British Pounds".
fi_esttab  couples_wage$impmethod using "$results_ls/couples/ls_couples.csv", replace label cells(b(star fmt(3))) stats(ll r2_p N ) nonumbers  ///
collabels(none) ///
title(Labour supply (utility function) estimation: Couples. ///
		Notes: Income in hundreds of EUR. ///
\label{tab:hours-couples}) ///
varlabels(r2_p pseudo-R^2) ///
addnote("*** Results significant at 0.1\%, ** 1\%, * 5\%.") //for writing csv including female and male(including at least three non-zero digits)
/////////////////////////////////////////////

*********************
*Marginal utilities *
*********************
capture drop dU_c
capture drop dU_lei*
capture drop dU2_c
capture drop dU2_lei*

			*-----------------------------------------------------------------
			* First differential of utility w.r.t. disposable income
			*-----------------------------------------------------------------
			gen dU_c=_b[hhcon_100]+2*hhcon_100*_b[hhcon2_10000] +leisure*_b[lei_hhcon_100] +sp_leisure*_b[sp_lei_hhcon_100]
            su dU_c if temp_choicehh==1 &e(sample)
			
			
			*-----------------------------------------------------------------
			* Second differential of utility w.r.t. disposable income
			*-----------------------------------------------------------------
            gen dU2_c=2*_b[hhcon2_10000]
			su dU2_c if temp_choicehh==1 &e(sample)

			*-----------------------------------------------------------------
			* First differential of utility w.r.t. leisure of male partner
			*-----------------------------------------------------------------
			// FI adaptation (2026-10-06, tiinasav): + the partner-leisure term lei_sp_lei (MaleLeisure_FemaleLeisure), which the utility function has and its derivative needs. PL leaves it out, so its dU/dleisure is too low by b(lei_sp_lei) x partner's leisure (with FI's coefficients about 0.12, enough to turn the sign for nearly every couple). Diagnostic only: the coefficients are not affected.
			*PL original: gen double dU_lei_male  =_b[leisure]  +2*leisure   *_b[leisure2]  +hhcon_100*_b[lei_hhcon_100]
			gen double dU_lei_male  =_b[leisure]  +2*leisure   *_b[leisure2]  +hhcon_100*_b[lei_hhcon_100] +sp_leisure*_b[lei_sp_lei]
			// FI adaptation (2026-12-01, tiinasav): + the man's child terms with ls_child_terms = 1
			if ${ls_child_terms} == 1 {
				forvalues fi_a = 0/2 {
					quietly replace dU_lei_male = dU_lei_male + _b[lei_ych`fi_a'] * temp_ych`fi_a'
				}
			}
            su dU_lei_male if temp_choicehh==1 &e(sample)
			
			*-----------------------------------------------------------------
			* Second differential of utility w.r.t. leisure of male partner
			*-----------------------------------------------------------------
		    gen dU2_lei_male=2*_b[leisure2]
			su dU2_lei_male if temp_choicehh==1 &e(sample)
			
			
			*-----------------------------------------------------------------
			* First differential of utility w.r.t. leisure of female partner
			*-----------------------------------------------------------------
			// FI adaptation (2026-10-06, tiinasav): + the partner-leisure term lei_sp_lei (MaleLeisure_FemaleLeisure), which the utility function has and its derivative needs. PL leaves it out, so its dU/dleisure is too low by b(lei_sp_lei) x partner's leisure (with FI's coefficients about 0.12, enough to turn the sign for nearly every couple). Diagnostic only: the coefficients are not affected.
			*PL original: gen double dU_lei_female=_b[sp_leisure]+2*sp_leisure*_b[sp_leisure2]+hhcon_100*_b[sp_lei_hhcon_100]
			gen double dU_lei_female=_b[sp_leisure]+2*sp_leisure*_b[sp_leisure2]+hhcon_100*_b[sp_lei_hhcon_100] +leisure*_b[lei_sp_lei]
			// FI adaptation (2026-12-01, tiinasav): + the woman's child terms with ls_child_terms = 1 or 2
			if `fi_nch' > 0 {
				forvalues fi_a = 0/2 {
					quietly replace dU_lei_female = dU_lei_female + _b[sp_lei_ych`fi_a'] * temp_ych`fi_a'
				}
			}
			su dU_lei_female if temp_choicehh==1 &e(sample)
			
			*-----------------------------------------------------------------
			* Second differential of utility w.r.t. leisure of female partner
			*-----------------------------------------------------------------
		    gen dU2_lei_female=2*_b[sp_leisure2]
			su dU2_lei_female if temp_choicehh==1 &e(sample)


*version 13

/////////////////////////////////
//summary stats for covariates //
/////////////////////////////////
// FI adaptation (2026-12-03, tiinasav): the model's variables from
// asclogit's e(indvars), as the model above is written out - PL: $vars
if "`e(indvars)'" == "" {
    display as error "4c: e(indvars) is empty - the summary of the covariates needs asclogit's results."
    exit 498
}
tabstat `e(indvars)' if e(sample) & temp_choicehh==1, stat(n mean sd min max) save
return list
matlist r(StatTotal)
matrix results = r(StatTotal)'
putexcel set "$results_ls/couples/couple_sum.xlsx", replace
putexcel B3 = matrix(results /*,names*/ )
//display labels for vbls 
local row = 4
foreach x of varlist `e(indvars)' { // FI adaptation (2026-12-03, tiinasav): PL: $vars
describe `x'
local varlabel : var label `x'
putexcel A`row' = ("`varlabel'")
local row = `row'+1
}

//summary stats for vbls of interest
label variable lhw "male weekly hours of work"
label variable sp_lhw "female weekly hours of work"
// FI adaptation (2026-10-06, tiinasav): labels follow FI's education split
// deh 0-2 / 3-4 / 5 (script 1's temp_d_deh_L/M/H) - PL: deh 0-1 / 2-4 / 5-6.
label variable temp_d_deh_H "male high education (tertiary school; deh = 5)"
label variable temp_d_deh_M "male middle education (upper and post secondary school; deh = 3-4)"
label variable temp_d_deh_L "male low education (up to lower secondary school; deh = 0-2)"
label variable sp_temp_d_deh_H "female high education (tertiary school; deh = 5)"
label variable sp_temp_d_deh_M "female middle education (upper and post secondary school; deh = 3-4)"
label variable sp_temp_d_deh_L "female low education (up to lower secondary school; deh = 0-2)"
label variable hhcon "household disposable income"
label variable dag "male age"
label variable sp_dag "female age"
label variable fixed_cost "1(male works)"
label variable sp_fixed_cost "1(female works)"
// FI adaptation (2026-10-05, tiinasav): temp_region* - PL: temp_region1-temp_region3, which left out FI's fourth region (FI has temp_region1-temp_region4).
global vars_long "hhcon lhw sp_lhw fixed_cost sp_fixed_cost dag sp_dag temp_mean_age  temp_d_deh_L temp_d_deh_M temp_d_deh_H sp_temp_d_deh_L sp_temp_d_deh_M sp_temp_d_deh_H temp_n_ch* temp_d_ch* temp_region*"
tabstat $vars_long if e(sample) & temp_choicehh==1, stat(n mean sd min max) save
return list
matlist r(StatTotal)
matrix results = r(StatTotal)'
version 13
putexcel set "$results_ls/couples/couple_sum2.xlsx", replace
putexcel A3 = matrix(results,names)
//display labels for vbls 
local row = 4
foreach x of varlist $vars_long {
describe `x'
local varlabel : var label `x'
putexcel A`row' = ("`varlabel'")  //let the labels overwrite the names (making it B`row' can keep names)
local row = `row'+1
}


*export estimation results to tex
//capture erase couples_lslogit.tex
fi_esttab  couples_wage$impmethod using "$results_ls/couples/couples_clogit.tex", replace label cells(b(star fmt(a3)) t(par fmt(2)))


****************
*Elasticities  *
****************
*the highest utility=deterministic+stochastic is chosen
//firstly, append simulated hhcon resulting from an 10% increase of male partners' gross wage
append using "$local_data\sim_couples_110male_output_wage$impmethod"   //get ils_dispy and hhcon resulting from 10% increase of male partners' gross wage
append using "$local_data\sim_couples_110female_output_wage$impmethod"   //get sp_ils_dispy and hhcon resulting from 10% increase of female partners' gross wage
fre sim_flag 
// FI adaptation (2026-11-20, tiinasav): the income regressors of the
// appended rows from their own income (a wage x 1.1). Script 3b merges
// the couples file, which already has these regressors from the observed
// income, and replaces hhcon only (CHANGES_TO_CODE.md, 703). PL: not
// recomputed, so the predictions below used the observed income.
replace hhcon2 = hhcon^2 if inlist(sim_flag, 10, 11)
replace hhcon_100 = hhcon / 100 if inlist(sim_flag, 10, 11)
replace hhcon2_10000 = hhcon^2 / 10000 if inlist(sim_flag, 10, 11)
replace lei_hhcon_100 = leisure * hhcon_100 if inlist(sim_flag, 10, 11)
replace sp_lei_hhcon_100 = sp_leisure * hhcon_100 if inlist(sim_flag, 10, 11)


capture drop pred_prob
capture drop de_pred_utility
predict double pred_prob if  sim_flag==0										//predicted probabilities (deterministic)
predict double de_pred_utility if  sim_flag==0, xb										//deterministic component of utility
sum de_pred_utility if  sim_flag==0
//v15 update
//combine the following gender loop with those below
foreach gender in 0 1{  //predict for simulated data, loop begin for gender (for own wage, cross wage elast)
capture drop pred_prob_`gender'wage
capture drop de_pred_utility_`gender'wage
predict double pred_prob_`gender'wage if  sim_flag==1`gender'										//predicted probabilities (deterministic)
predict double de_pred_utility_`gender'wage if  sim_flag==1`gender', xb										//for simulated hhcon, deterministic component of utility
su de_pred_utility_`gender'wage if  sim_flag==1`gender'
//}


capture drop part_* 
capture drop sim_part_*
capture drop in_*
capture drop out_*

// FI adaptation (2026-10-05, tiinasav): seed from 00A (ls_seed_draws) - PL: 339487731
set seed ${ls_seed_draws}
//v15 update: loop for random draw
//add loop beginning
capture drop hrs_elas_`gender'wage*
capture drop sp_hrs_elas_`gender'wage*
capture drop mean_hrs_elas_`gender'wage
capture drop mean_sp_hrs_elas_`gender'wage

forvalues i = 1/$n_draws {
capture drop epsilon 
capture drop pred_utility
capture drop max_utility
capture drop pred_lhw
capture drop pred_sp_lhw
capture drop temp_pred_lhw
capture drop temp_pred_sp_lhw
*capture drop hrs_elas_`gender'wage_`i'
*capture drop sp_hrs_elas_`gender'wage_`i'

gen double epsilon= -log(-log(runiform()))	 						//random draw from an extreme value distribution (required for counterfactual)
gen double pred_utility= de_pred_utility+epsilon 	if sim_flag==0				//utility=deterministic utility+stochastic utility
//BUG! varlist not allowed
bys temp_idorigperson2: egen double max_utility=max(pred_utility) if sim_flag==0	//for each hh highest utility 
//gen pred_choice2_`gender'=(max_utility2_`gender'==pred_utility2_`gender') 						//dummy for predicted choices
//gen pred_lhw2_`gender'=lhw if pred_choice2_`gender'==1& dgn==`gender'							//predicted hours of work
gen pred_lhw=lhw if max_utility==pred_utility	& sim_flag==0 & pred_utility!=.					//predicted male partners' hours of work (only present in the chosen row)
gen pred_sp_lhw=sp_lhw if max_utility==pred_utility	& sim_flag==0 & pred_utility!=.						//predicted female partners' hours of work (only present in the chosen row)

//replace pred_lhw=0 if pred_lhw==.
//replace pred_sp_lhw=0 if pred_sp_lhw==.

bys temp_idorigperson2: egen temp_pred_lhw=total(pred_lhw) , missing				//expand pred_lhw to all alternatives (missing as 0)
bys temp_idorigperson2: egen temp_pred_sp_lhw=total(pred_sp_lhw) , missing				//expand pred_sp_lhw to all alternatives (missing as 0)

*replace pred_lhw_0=temp_pred_lhw_0 	& pred_lhw_0==.								//expand pred_lhw to all alternatives

capture drop pred_utility_`gender'wage
capture drop max_utility_`gender'wage
capture drop pred_lhw_`gender'wage
capture drop temp_pred_lhw_`gender'wage
capture drop pred_sp_lhw_`gender'wage
capture drop temp_pred_sp_lhw_`gender'wage

//v15 update: predict optimal hours for sim_hhcon
gen double pred_utility_`gender'wage= de_pred_utility_`gender'wage+epsilon 	if sim_flag==1`gender'				//utility=deterministic utility+stochastic utility
bys temp_idorigperson2: egen double max_utility_`gender'wage=max(pred_utility_`gender'wage) if sim_flag==1`gender'	//for each agent highest utility 
//gen pred_choice2_`gender'=(max_utility2_`gender'==pred_utility2_`gender') 						//dummy for predicted choices
//gen pred_lhw2_`gender'=lhw if pred_choice2_`gender'==1& dgn==`gender'							//predicted hours of work
gen pred_lhw_`gender'wage=lhw if max_utility_`gender'wage==pred_utility_`gender'wage &  sim_flag==1`gender'	& pred_utility_`gender'wage!=.						//predicted hours of work (only present in the chosen row)
gen pred_sp_lhw_`gender'wage=sp_lhw if max_utility_`gender'wage==pred_utility_`gender'wage &  sim_flag==1`gender' & pred_utility_`gender'wage!=.							//predicted hours of work (only present in the chosen row)

bys temp_idorigperson2: egen temp_pred_lhw_`gender'wage=total(pred_lhw_`gender'wage) , missing				//expand pred_lhw to all alternatives (missing as 0)
bys temp_idorigperson2: egen temp_pred_sp_lhw_`gender'wage=total(pred_sp_lhw_`gender'wage) , missing				//expand pred_lhw to all alternatives (missing as 0)

*elasticity
// FI adaptation (2026-10-05, tiinasav): elasticity = change in hours / hours / wage change; the wage change is ls_elast_wage_factor - 1 (00A) - PL: 10 * (...), i.e. 1 / 0.1.
gen hrs_elas_`gender'wage_`i'=(1/(${ls_elast_wage_factor}-1))*(temp_pred_lhw_`gender'wage-temp_pred_lhw)/temp_pred_lhw if  temp_choicehh==1
gen sp_hrs_elas_`gender'wage_`i'=(1/(${ls_elast_wage_factor}-1))*(temp_pred_sp_lhw_`gender'wage-temp_pred_sp_lhw)/temp_pred_sp_lhw if  temp_choicehh==1
//male partner participation
gen part_`gender'wage_`i'=(temp_pred_lhw>0) if  temp_choicehh==1  //dummy of participation (positive working hours) 
gen sim_part_`gender'wage_`i'=(temp_pred_lhw_`gender'wage>0) if  temp_choicehh==1  //simulated dummy of participation (positive working hours)
gen in_`gender'wage_`i'= (sim_part_`gender'wage_`i'-part_`gender'wage_`i'==1) if  temp_choicehh==1  //dummy of switching from 0 hrs to positive hrs due to an increase of gross wage
drop sim_part_`gender'wage_`i' part_`gender'wage_`i'  //save space for Stata
//gen out_`gender'wage_`i'= (sim_part_`gender'wage_`i'-part_`gender'wage_`i'==-1) if  temp_choicehh==1  //dummy of switching from positive hrs to 0 hrs due to an increase of gross wage

//female partner participation
gen sp_part_`gender'wage_`i'=(temp_pred_sp_lhw>0) if  temp_choicehh==1  //dummy of participation (positive working hours) 
gen sp_sim_part_`gender'wage_`i'=(temp_pred_sp_lhw_`gender'wage>0) if  temp_choicehh==1  //simulated dummy of participation (positive working hours)
gen sp_in_`gender'wage_`i'= (sp_sim_part_`gender'wage_`i'-sp_part_`gender'wage_`i'==1) if  temp_choicehh==1  //dummy of switching from 0 hrs to positive hrs due to an increase of gross wage
drop sp_sim_part_`gender'wage_`i' sp_part_`gender'wage_`i'  //save space for Stata
//gen sp_out_`gender'wage_`i'= (sp_sim_part_`gender'wage_`i'-sp_part_`gender'wage_`i'==-1) if  temp_choicehh==1  //dummy of switching from positive hrs to 0 hrs due to an increase of gross wage


}  //loop end for random draw

*Elastisities 
order hrs_elas_`gender'wage_*, last 
egen mean_hrs_elas_`gender'wage=rmean(hrs_elas_`gender'wage_1-hrs_elas_`gender'wage_$n_draws) if  temp_choicehh==1 & sample_couples==1  // male partners' own wage and cross wage hours elasticity (for each obs)

order sp_hrs_elas_`gender'wage_*, last 
egen sp_mean_hrs_elas_`gender'wage=rmean(sp_hrs_elas_`gender'wage_1-sp_hrs_elas_`gender'wage_$n_draws) if  temp_choicehh==1 & sample_couples==1  // male partners' own wage and cross wage hours elasticity (for each obs)

su mean_hrs_elas_`gender'wage if  temp_choicehh==1 & sample_couples==1,d  //summary of ale partners' own wage and cross wage hours elasticity across observations
su sp_mean_hrs_elas_`gender'wage if  temp_choicehh==1 & sample_couples==1,d  //summary of ale partners' own wage and cross wage hours elasticity across observations

}  //loop end for gender

// FI adaptation (2026-11-20, tiinasav): the own-wage elasticities of the
// summary table from expected hours, weighted by dwt (fi_ls_elast.ado):
// the woman's hours (sp_lhw) with the woman's wage x 1.1 (sim_flag 10) and
// the man's hours (lhw) with the man's (sim_flag 11). The draws above
// still make the graphs.
tempvar fi_xb
gen double `fi_xb' = cond(sim_flag == 10, de_pred_utility_0wage, de_pred_utility) if inlist(sim_flag, 0, 10)
fi_ls_elast, xb(`fi_xb') case(temp_idorigperson2) base(sim_flag == 0 & sample_couples == 1) sim(sim_flag == 10) hours(sp_lhw) weight(dwt) factor(${ls_elast_wage_factor})
local fi_el_f = r(el)
replace `fi_xb' = cond(sim_flag == 11, de_pred_utility_1wage, de_pred_utility) if inlist(sim_flag, 0, 11)
replace `fi_xb' = . if sim_flag == 10
fi_ls_elast, xb(`fi_xb') case(temp_idorigperson2) base(sim_flag == 0 & sample_couples == 1) sim(sim_flag == 11) hours(lhw) weight(dwt) factor(${ls_elast_wage_factor})
local fi_el_m = r(el)
drop `fi_xb'


/////////////////////////////////////////
//graph of elasticity for both genders //
/////////////////////////////////////////
twoway (histogram mean_hrs_elas_0wage if temp_choicehh==1 & sample_couples==1 ,  color(green) ) ///
	   (histogram mean_hrs_elas_1wage if temp_choicehh==1 & sample_couples==1, ///
		    fcolor(none) lcolor(black)), legend(order(1 "female" 2 "male" )) ///
		   subtitle("Hours elasticity")
fi_graph_export "$results_ls/couples/hrs_elas_couples.png", as(png) replace // FI adaptation (2026-09-29, tiinasav): FUSE-safe fi_graph_export



///////////////////////////////
//histogram of du/dc, du/dlei//
///////////////////////////////
histogram dU_c if temp_choicehh==1,  fcolor(none) lcolor(black) subtitle("MU wrt income for couples")
		   fi_graph_export "$results_ls/couples/dUdc_couple.png", as(png) replace // FI adaptation (2026-09-29, tiinasav): FUSE-safe fi_graph_export

twoway (histogram dU_lei_female if temp_choicehh==1 ,  color(green) ) ///
		   (histogram dU_lei_male if dgn==1 & temp_choicehh==1, ///
		    fcolor(none) lcolor(black)), legend(order(1 "female in couple" 2 "male in couple" )) ///
		   subtitle("MU wrt leisure")
		   fi_graph_export "$results_ls/couples/dUdlei_couple.png", as(png) replace // FI adaptation (2026-09-29, tiinasav): FUSE-safe fi_graph_export
	   
	   
su dU_c  dU_lei_female dU_lei_male if e(sample) & temp_choicehh==1
su dU2_c dU2_lei_female dU2_lei_male if e(sample) & temp_choicehh==1


///////////////////
//Income deciles //
///////////////////
xtile dec_hhcon = hhcon if sample_couples==1 &temp_choicehh==1, nq(10)  //create decile variable
//own wage elasticity by decile
graph box mean_hrs_elas_1wage sp_mean_hrs_elas_0wage if temp_choicehh==1, ytitle(own wage elasticity) over(dec_hhcon) note("Income decile" ///
"Lines indicate upper adjacent value, 75th percentile, median, 25th percentile, lower adjacent value.") ///
subtitle("Couples, both LS flexible") legend(order(1 "male partner" 2 "female partner" )) 
//graph export own_wage_elas.png, as(png) replace
fi_graph_export "$results_ls/couples/wage_elas_couples.png", as(png) replace // FI adaptation (2026-09-29, tiinasav): FUSE-safe fi_graph_export

//cross wage elasticity by decile
graph box mean_hrs_elas_0wage sp_mean_hrs_elas_1wage, ytitle(cross wage elasticity) over(dec_hhcon) ///
subtitle("cross wage elasticity by income decile") legend(order(1 "male partner" 2 "female partner" ))
fi_graph_export "$results_ls/couples/cross_wage_elas.png", as(png) replace // FI adaptation (2026-09-29, tiinasav): FUSE-safe fi_graph_export

		
///////////////////
///summary stats //
///////////////////
*percent of obs with posititive marginal utilities  
foreach i in dU_c  dU_lei_male dU_lei_female{
gen `i'_positive=(`i'>0)
su `i'_positive if e(sample) & temp_choicehh==1
}
*percent of obs with negative marginal utilities  
foreach i in dU_c dU_lei_male dU_lei_female  {
cap drop `i'_negative
gen `i'_negative=(`i'<0)
sum `i'_negative if sample==1 & temp_choicehh==1 
} 

/////////////////////////////////////////////		
//output to Excel file with summary stats ///
/////////////////////////////////////////////
// FI adaptation (2026-09-30, tiinasav): sheet() without replace - 4a-4d write different rows of one shared summary table (4a rows 3-4, 4d row 5, 4c rows 6-7, 4b row 8 and so on), and PL's sheet(, replace) in every script cleared the rows of the scripts run before it, leaving only 4d's after a full run. 4a, run first, still starts the sheet afresh. PL: sheet(${sheet}, replace)
putexcel set "${summary_table}", sheet(${sheet}) modify	   

putexcel A2=("Wage elasticities of hours of work")
putexcel A6=("Couples both LS flexible, women")
putexcel A7=("Couples both LS flexible, men")
// FI adaptation (2026-11-20, tiinasav): the own-wage elasticities from
// expected hours, weighted (fi_ls_elast above); the shares and means below
// weighted by dwt ([pw = dwt]) - PL: unweighted means of the draws, the
// women's row mean_hrs_elas_0wage (the man's hours with the woman's wage)
putexcel B6=(`fi_el_f')
putexcel B7=(`fi_el_m')

putexcel A9=("% obs with negative marginal utility wrt income")
putexcel A13=("Couples both LS flexible, men and women")
mean dU_c_negative [pw = dwt] if sample==1 & temp_choicehh==1 
putexcel B13=matrix(e(b)')

putexcel A15=("% obs with negative marginal utility wrt leisure")
putexcel A19=("Couples, male partner")
putexcel A20=("Couples, female partner")
mean dU_lei_male_negative [pw = dwt] if sample==1 & temp_choicehh==1 
putexcel B19=matrix(e(b)')
mean dU_lei_female_negative [pw = dwt] if sample==1 & temp_choicehh==1 
putexcel B20=matrix(e(b)')


*log likelihood 
putexcel A22=("Log likelihood")
putexcel A26=("Couples both LS flexible, men and women")
qui mean ll if sample==1 
putexcel B26=matrix(e(b)')


//obs vs predicted wages fit 
putexcel A28=("Mean hours")

putexcel A38=("Couples both LS flexible, men")
putexcel A39=("observed")
putexcel A40=("predicted")
// FI adaptation (2026-11-20, tiinasav): observed hours of the estimation
// sample only - PL: temp_choicehh==1 also took the appended rows
qui mean lhw [pw = dwt] if temp_choicehh==1 & sim_flag==0 & sample_couples==1
putexcel B39=matrix(e(b)')
qui mean lhw [pw = dwt] if pred_choicehh2==1
putexcel B40=matrix(e(b)')

putexcel A41=("Couples both LS flexible, women")
putexcel A42=("observed")
putexcel A43=("predicted")
qui mean sp_lhw [pw = dwt] if temp_choicehh==1 & sim_flag==0 & sample_couples==1
putexcel B42=matrix(e(b)')
qui mean sp_lhw [pw = dwt] if pred_choicehh2==1
putexcel B43=matrix(e(b)')


log close


