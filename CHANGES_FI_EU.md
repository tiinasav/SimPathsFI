# SimPathsFI: what we changed in SimPathsEU

SimPathsFI is SimPathsEU adapted for Finland. This page lists what we changed and why.
It is written for researchers who know SimPaths or a similar microsimulation model.

**Status:** in progress. The labour supply section is written. For the regressions and the data construction, SimPathsEU's changes are reviewed. Other sections will follow.

**Our base.** We started from SimPathsEU commit `e36727f` (13 May 2026). The labour supply
scripts were not in that version. We took them later from SimPathsEU `develop`, commit
`1dab801` (8 September 2026).

**How each section is built:**
- *What FI changed:* our changes to the SimPathsEU files and scripts, and our new files.
- *Changes in SimPathsEU since our base:* what SimPathsEU has changed since then, and
  whether we take the change.

**Where to find more detail:**
- Every change in a Stata script is marked in the code with a comment:
  `// FI adaptation (date, author): ...`.
- Settings are in one file: `input_processing/00A_master_conditions_FI_template.do`. Everyone runs their own copy of it,
  `00A_master_conditions_FI.do`, which also holds their own paths (README, "Your own paths").
- Every change from 23 December 2026 on, with its date, is in [CHANGES_TO_CODE.md](CHANGES_TO_CODE.md).
  Earlier entries, in Finnish, are in the private development archive.
- The register of which run produced each input file in `input/FI/` is kept in the private archive
  for now. It starts again in this repository in January 2027.

## Contents

1. [Labour supply estimation (regression 11)](#1-labour-supply-estimation-regression-11)
2. [Regression estimates (regressions 1–10)](#2-regression-estimates-regressions-110): SimPathsEU's changes reviewed; FI's own changes to be written
3. [Data construction (starting population and estimation panel)](#3-data-construction-starting-population-and-estimation-panel): SimPathsEU's changes reviewed; FI's own changes to be written
4. Model code (Java): to be written
5. Input files: to be written

---

## 1. Labour supply estimation (regression 11)

### 1.1 Overview

- The labour supply model has seven utility models (L1–L7), one per household type.
  Each model is a conditional logit (`asclogit`) over weekly hours.
- Our scripts are in `input_processing/labour_supply/do-files_FI/`. They have the same
  folders and file names as the Polish (PL) scripts. The master script is
  `FI master-elast.do`.
- Each script started as a copy of the PL script with the same name.
- The result is `input/FI/reg_labourSupplyUtility.xlsx`. It has the same seven sheets as
  PL's file. The version in use dates from 10 December 2026.

| Model | Sheet | Household type |
|---|---|---|
| L1 | `Single_female` | woman without a partner |
| L2 | `Single_male` | man without a partner |
| L3 | `Couples` | couple, both partners choose their hours |
| L4 | `SingleDep_Females` | couple, only the woman chooses her hours |
| L5 | `SingleDep_Males` | couple, only the man chooses his hours |
| L6 | `SingleAC_Females` | adult daughter living with her parents |
| L7 | `SingleAC_Males` | adult son living with his parents |

### 1.2 What FI changed

#### Data and tax-benefit model

- **EUROMOD data and system.** We use EUROMOD's Finnish input data `FI_2022_b1_2015_03_e2`.
  It was collected in 2022, and its incomes are from 2021. The tax-benefit system is
  `FI_2021`. PL uses `PL_2019_b3` and `PL_2018`.
- **Running EUROMOD.** We run EUROMOD on Linux with EUROMOD's Python package
  (`run_euromod_fi.py`). PL calls EUROMOD's Windows program from Stata.
- **Health.** We take self-rated health from the SimPaths estimation panel (wave 2022).
  We link the two data sets by person id. A test script checks the link
  (`test_id_match_euromod_panel_FI.do`, not in the preliminary version).
- **Households without a link.** We drop the EUROMOD households that have no member in the
  panel wave (416 households in 2022).
- **Åland.** We drop households in Åland. Åland is not one of the model's regions.
- **One wage method.** PL runs every step twice, once for each wage imputation method. We run
  only the method the model uses (predicted wage for everyone).

#### Hours

- **Hours brackets.** We use the hours categories of the Java model for Finland: 1–34,
  35–40 and 41 or more hours a week. The representative hours are 17, 37 and 50. PL uses
  1–39, 40 and 41 or more hours.
- **Imputed hours.** EUROMOD's data imputes hours from earnings when a person reports no
  hours at the interview. We set these imputed hours to 0 when the person said at the
  interview that they were not employed. The starting population uses the same rule.
- **35+ hours term.** The utility term for long hours (`Hrs_40plus`) covers the second and
  third brackets, that is 35 hours or more. In PL it means 40 hours or more. The Java model
  for Finland uses the same 35-hour limit.

#### Wages

- **Wages from SimPaths' own wage equations.** The wage in each hours alternative comes from
  the SimPaths wage equations (`08_reg_wages_FI.do`, `input/FI/reg_wages.xlsx`). It is
  computed the same way as in the Java model (`add_wage08_FI.do`). So the utility models
  use the same wage as the simulation. PL uses the wage from its own Heckman model. We keep
  that wage for comparison only.
- **Low-wage group.** The Heckman model, which we keep for comparison, has a low-wage group.
  Its threshold is the 10th percentile of the observed hourly wage of the employed.
- **Outliers.** Hourly wages outside the 1st and 99th percentiles are set to those
  percentiles (winsorised).

#### Samples

These are our own sample rules. PL does not have them.

- **L1/L2:** we drop households where anyone else lives with the adult than their children
  under 18. These people are modelled in L6/L7 instead. Otherwise L1/L2 would include adult
  children whose household income includes their parents' income.
- **Student grant:** we drop people who received a student grant in the income year. In L3
  we drop the couple.
- **Pension and part-time work:** we drop people who have a pension and work 1–34 hours.
  In L3 we drop the couple.
- **Self-employed:** we drop people whose self-employment income was larger than their wage
  income in the income year. In L3 we drop the couple.
- **L6/L7:** we drop inactive persons (mainly conscripts).
- **Other market income:** we drop people whose other market income is below the 1st or
  above the 99th percentile. These incomes do not change with hours, but a few very large
  values could decide the income coefficients.
- **Couples:** when a rule drops one partner of an L3 couple, we drop the couple. Otherwise
  the other partner would keep a household income that misses part of the income. In the
  benefit rules, other countries drop only the recipient.

#### Benefits in the hours alternatives

Each hours alternative is a copy of the observed person with new hours and earnings. The
benefits are copied too, so every country has to correct them.

- **Benefits by type.** Like PL, we sort the benefits that EUROMOD does not compute into three
  groups:
  - set to 0 in every alternative: sickness allowance, other unemployment benefits, adult
    education allowance, supplementary social assistance, other housing allowances;
  - kept as observed in every alternative: family benefits and pensions;
  - the recipient is dropped: student grant.
- **Family leave is for the whole year or not at all.** The hours choice in SimPaths covers
  the whole year.
  - At more than 0 hours there is no parental allowance and no home care allowance.
  - At 0 hours an observed recipient gets the parental allowance for their observed months.
    For the rest of the year a parent of a child aged 1–2 gets the home care allowance.
    EUROMOD computes its amount.
  - Nobody is dropped because of family leave.
- **Unemployment benefit only at 0 hours.** The benefit depends on the person's status in the
  previous panel wave:
  - employed and a member of an unemployment fund: earnings-related allowance;
  - employed and not a member: basic allowance;
  - not employed: labour market subsidy, means-tested by EUROMOD.

  Fund membership is observed for people who received the earnings-related or the basic
  allowance. For others it is drawn from a logit model. The earnings base is the wage
  income per month worked in the previous wave. There is no adjusted (part-time) allowance, because EUROMOD's
  `FI_2021` system does not compute it.
- **Compared with other countries.** UK removes the unemployment benefit in all alternatives.
  PL keeps the observed benefit in all alternatives. FI is the only country that sets
  EUROMOD's benefit inputs separately for each hours alternative.

#### Utility models

- **Base alternative.** The base alternative of every model is 0 hours.
- **Child terms.** L3 has three extra terms: the woman's leisure times a youngest child aged
  0, 1 or 2. L1 and L4 have too few mothers of young children to estimate them. So we copy
  L3's terms to the sheets of L1 and L4 (`4e-child terms to L1 and L4_FI.do`). Without them,
  L1 predicted that 87 % and L4 that 47 % of the mothers of a baby work. The observed shares
  were 0 % and 3 %. The Java model reads these terms as
  `FemaleLeisure_YoungestChild0`–`2`.
- **Checks.** Each estimation script checks the number of coefficients it writes.

#### New scripts with no PL counterpart

- `add_wage08_FI.do`: wages for the hours alternatives from the SimPaths wage equations.
- `4e-child terms to L1 and L4_FI.do`: copies L3's child terms to L1 and L4.
- `donors_fullyear_FI.do`: a copy of EUROMOD's input data in which the people who choose
  their hours work the whole year or not at all, as in the hours alternatives. EUROMOD is
  run on it, and the output replaces the SimPaths tax-benefit donor files.
- `test_id_match_euromod_panel_FI.do`: tests the id link between EUROMOD's data and the
  panel. Not in the preliminary version.
- `diagnostics/`: checks only. They do not change the results.
- `11B_reg_labour_supply_summary_FI.do`: an HTML report on the whole pipeline.

### 1.3 Changes in SimPathsEU since our base

SimPathsEU moved the PL scripts to `input_processing/labour_supply/PL/do-files/`
(21 October 2026). It updated them on 14 December 2026 (commit `1167c36`). Our scripts are
based on the version before that update. We have not taken any of the changes yet.

| SimPathsEU change | FI |
|---|---|
| Upper age limit 45 for adult children | not decided |
| Hours below 6 count as 0 hours | not decided |
| Checks on labour income, hours and employment status: contradictory records corrected, zero-income workers kept for wage imputation, households dropped if an employed person reports 0 hours | not decided. FI has its own rules for imputed hours (see "Hours"). |
| Part-time employment bug fixed: part-time is now 25 hours or less, as in the panel | not needed. FI uses its own part-time definition, 1–34 hours, in the labour supply scripts, the wage equations and the Java model. |
| Hourly wages winsorised at the 1st and 99th percentiles | FI already does this (see "Wages"). |
| Minimum wage floor for Poland | not relevant. Finland has no statutory minimum wage. |
| New step that predicts a panel EU-SILC hourly wage | not reviewed yet |
| Representative hours 30, 40 and 50; 10 draws for the elasticities; headers and settings moved to the master script | no effect on FI's estimates |

---

## 2. Regression estimates (regressions 1–10)

Our scripts are in `input_processing/regression_estimates/FI/`. Each one is based on the PL
script with the same number in SimPathsEU commit `e36727f`. They estimate education (E),
leaving the parental home (P), partnership (U), fertility (F), health (H), home ownership
(HO), retirement (R), wages (W) and income (I), and they set the parameters for matching
(script 10). Each script writes the `reg_*.xlsx` file that the Java model reads.

### 2.1 What FI changed

To be written.

### 2.2 Changes in SimPathsEU since our base

Reviewed on 22 December 2026, against SimPathsEU `main` commit `24236fc` (21 December 2026).

SimPathsEU changed the PL regression scripts once since our base: on 27 November 2026
(commit `0a7013c`). The commit did four things:
- It moved the code that writes the Excel sheets into one shared program,
  `process_regression`. This is a change in code structure only.
- It saves each workbook under the name the Java model reads, such as `reg_education.xlsx`.
- It adds a dummy for 2024, because the PL data now run to 2024.
- It changes five models. We list them below.

| SimPathsEU change | Kind | FI |
|---|---|---|
| Shared program for writing the Excel sheets | code structure | no action. Our scripts write the same layout. |
| Workbooks saved under the names Java reads | code structure | FI already does this. |
| Dummy for the year 2024 | data | not relevant yet. FI's estimation data end in 2023. We will add our own year dummies when we add 2024 and 2025. |
| **R1a, R1b:** the lagged "not employed" dummy now has the same meaning as in Java | bug fix | **FI had the same bug. Fixed on 22 December 2026.** See below. |
| **I (income):** the pension income bands were wrong: band 5 was always empty | bug fix | FI already fixed this (21 December 2026). SimPathsEU removed the table instead. |
| **W1 (wages):** part-time is now 35 hours or less, not 25 | model | not needed. FI uses its own part-time definition, 1–34 hours (see section 1). |
| **W1 (wages):** regressors are built with the names Java reads | code structure | no effect. The equations are the same. |
| **P1 (leaving the parental home):** only ages 18–45 are estimated. Java gets a matching upper age, 45. | model | not decided. This is the same decision as the age limit 45 for adult children in labour supply (section 1.3). |
| **E1a (staying in education):** the household's income quintile is replaced by the parents' income quintile. Java gets new variables for it. | model | not decided. Needs a change to the Java model. |
| **U2 (ending a partnership):** the length of the partnership is dropped. For own education, "low" becomes the reference group, and the "not known" group is dropped. | model | not decided. |
| **R1b (retiring, with a partner):** age squared is dropped. The partner's pension-age indicators are now lagged by one year. Java gets the lagged variables. | model | not decided. FI already handles the age terms in its own way: it centres age at the pension age, because age and age squared were nearly collinear. The lagged partner indicators need a change to the Java model. |
| Other models (E1b, E2, F1, H1, H2, HO1, I, W1) and the matching script | – | no change other than the 2024 dummy and the shared program. |

**The bug fixed in R1a and R1b.** The models use a dummy for being "not employed" in the
previous year. The PL script built it from a variable that is 1 for students and for the not
employed, and missing for the retired. Java uses a different rule: 1 for the not employed and
the retired, 0 for students. So the estimates and the simulation used different variables.
The same was true of the interaction between this dummy and reaching the pension age.
We now build the dummy as Java does. Few people are affected: students aged 50 or over, and
people who were retired in the previous year but not in the current year. The estimates
change once script 07 is run again.

SimPathsEU fixed the same mismatch in a different way. For the main dummy, it changed the
Stata script, as we did. For the interaction, it changed Java to match the old Stata
variable. Our fix needs no change to Java.

**Still to decide:** the four model changes marked "not decided" above. Accepted changes
will be made in the fork, each on its own branch, because they change the estimates and the
Java model. When all four are decided, each regression script gets the header line
`Upstream changes reviewed through: 24236fc`.

---

## 3. Data construction (starting population and estimation panel)

Our scripts are in `input_processing/data_construction/FI/`. They build the estimation panel
and the starting populations from the EU-SILC panel.

| Script | What it does |
|---|---|
| `00_master_data_set_construction_FI.do` | runs the other scripts |
| `01_prepare_pooled_data_FI.do` | pools the yearly EU-SILC files |
| `02_create_variables_FI.do` | creates the model's variables |
| `03_create_benefit_units_FI.do` | splits households into benefit units |
| `04_reweight_FI.do` | adjusts the weights for the dropped households |
| `05_drop_hholds_slice_and_refactoring_FI.do` | writes the starting populations |
| `06_check_yearly_data_FI.do` | checks the yearly data |

- Each script is based on the PL script with the same number in SimPathsEU commit `e36727f`.
- So is the settings file `input_processing/00A_master_conditions_FI_template.do`. Its base is
  `00_master_conditions_PL.do`.
- Most scripts have an HTML report, `0XB_..._summary_FI.do`.
- The EU-SILC panel itself is built by `input_processing/data_preprocessing/eusilcpanel_loop.do`.
  This script is our own: a looped version of the GESIS set-up scripts (`eusilcpanel_2020`, by
  Borst and Wirth). PL's data were built with the original GESIS scripts.

### 3.1 What FI changed

To be written.

### 3.2 Changes in SimPathsEU since our base

Reviewed on 22 December 2026, against SimPathsEU `main` commit `24236fc` (21 December 2026).

SimPathsEU changed these scripts twice:
- **8 July 2026.** The master script got new paths. SimPathsEU added its own scripts that
  build the EU-SILC panel (`input_processing/data_construction/SILC_panel_construction/`), and
  the PL scripts moved to `input_processing/data_construction/UID_construction/PL/`.
- **27 November 2026** (commit `0a7013c`). This is where the content changed. The PL data now
  run to 2024 and come from SimPathsEU's own panel. Script 03 was rewritten. A new script,
  `07_check_plots_PL.do`, draws check plots.

| Script | SimPathsEU change | Kind | FI |
|---|---|---|---|
| `00A` | Last simulation year is 2024 | data | not relevant yet. FI's last simulation year is 2023, and FI's models are estimated on 2010–2023 (see `00A`). |
| `00A` | Leaving the parental home (P1) is estimated only up to age 45 | model | not decided. This is the same decision as the age limit 45 in sections 1.3 and 2.2. |
| `00` | New paths, package installs and the new script 07 | code structure | no action. |
| `01` | Reads SimPathsEU's own panel for 2005–2024 | data | not relevant. FI builds its panel with its own script (see above). |
| `01` | The labels of four household variables are set before the last save. They were lost before. | bug fix | FI already sets them before its last save. |
| `02` | **Hours:** a run of missing waves is filled back from the next observed wave. Before, only one wave was filled. | bug fix | **FI had the same bug. Fixed on 22 December 2026.** On 21 December FI had already removed a step that flagged rows by chance. |
| `02` | **Wages, panel rules:** three bugs (see below) | bug fix | **FI had the same bugs. Fixed on 22 December 2026.** |
| `02` | **Wages, hot-deck:** all ages from 60 up are in one age band. Before, the employed aged 80 or more had their own bands, and a band without donors left the wage missing. | bug fix | **FI had the same bug. Fixed on 22 December 2026.** |
| `02` | **Education:** where the model's prediction was missing, the person got high education | bug fix | **FI had the same bug. Fixed on 22 December 2026.** Such a person now keeps an unknown education (-9). If the person is an adult, script 03 drops the household. |
| `02` | **Disability benefit dummy:** net benefits were never counted, because one variable was listed twice | bug fix | FI had the same bug. Fixed on 22 December 2026. No effect on results: the dummy is not used later. |
| `02` | The widow rule reads the previous year with a time-series lag | code structure | no action. The result is the same, because the rule applies only when the previous year exists. |
| `02` | A second hot-deck round for wages, and a check that every employed person has a wage | method | not decided. Check A21 in `input_processing/check_audit_fixes_FI.do` (not in the preliminary version) shows how many employed people have no wage. |
| `02` | An income total is missing when one of its parts is missing | data | no effect. FI's income parts are never missing. |
| `02` | The interview year is set to the survey year where the two differ | data | no effect. In FI they differ only in 2006, a year FI does not use. |
| `02` | Age: new top-coding and imputation of the oldest ages. The partner's age is rewritten to match. | data | FI has its own rules. It caps age at 80 and imputes older ages with SHARE data, with its own rules for the partners' age gap. |
| `02` | Partner variables are set to missing for persons below the partnership age (18) | data | not decided. FI sets only the partnership status and the partnership dummy. |
| `02` | Unemployment is defined from the activity status variables `rb210` and `rb211` | model | not decided. SimPathsEU's script 05 writes it as `labUnempFlag`, but SimPathsEU's Java does not read it yet. |
| `02` | The employed with 0–5 hours a week are recoded as not employed | model | not decided. This is the same decision as "hours below 6 count as 0" in section 1.3. |
| `02` | An employed person cannot be long-term sick or unemployed | model | not decided. FI has its own rules for disability and work. |
| `02` | Pension age: a person stays eligible once eligible, and the first eligible year comes from the birth year | data | FI keeps its own rule: a person has reached pension age when their age is at least that year's pension age, from a table in `00A`. The table has the same ages that FI's Java reads from `scenario_retirementAgeFixed.xlsx`. |
| `02` | Work history is imputed where it is unknown (hot-deck) | data | not decided. In FI an unknown work history reaches Java as missing, and Java then gives 1 year if the person is employed, otherwise 0. FI's labour supply utilities use work history. Check B10 shows how many people this concerns. |
| `02` | Private pension income is set to 0, as in Java | data | not decided. Java sets this income to 0 in the simulation, but FI's data keep it. In Finland the variable (`py080g`) covers only voluntary private pension plans, so the effect is small. |
| `02` | The adult-child flag is 0 above age 45 | model | not decided. This is the same decision as the age limit 45. |
| `02` | New variables for SimPathsEU's Java: region of birth, partner's education and labour status, and others | data | at the fork. Of these, SimPathsEU's Java reads only `demPartnerFirstYearFlag`, and it fills the column with "missing" when the file lacks it. |
| `02` | Data for 2024: price index, average wage, year loops | data | not relevant yet. |
| `03` | Rewritten in new sections. PL's hard-coded household ids are removed. | code structure | no action. |
| `03` | A child in a household with no adult moves to a parent's household | – | FI already has the same rule (29 July 2026). |
| `03` | An orphan is assigned to the household adult whose age gap to the orphan is closest to 20 years, within 15–50 years | method | not decided. FI uses PL's earlier version of the rule, with the age gap set in `00A`. |
| `03` | Orphans aged 0 are dropped as well | bug fix | open in FI. Check B4 shows how many there are. |
| `03` | Teenage parents: other members over 12 are removed from their benefit unit, and the parent's partner link is removed | data | not decided. |
| `03` | Persons below the partnership age lose their partner links and partnership variables. The length of a partnership is recomputed from the panel. | data | not decided. |
| `03` | A partner below the partnership age (aged 17 in PL's data) is dropped with their household. Before, their age was set to 18. | data | not decided. FI still sets the age to 18. |
| `03` | The household type, the children counts and the equivalence scale are recomputed after the benefit units are built | consistency | to check. FI recomputes the children counts in 03 but not the household type. Check B11 shows how many rows disagree. |
| `03` | New drop rules: missing sex and other missing variables, and missing or negative incomes | data | not decided. FI's income rules look for -9, which does not occur: FI's incomes are never missing. FI keeps negative incomes. |
| `04` | Missing values of some continuous variables are no longer set to 0 | data | not decided. FI keeps the rule. At the fork, check how SimPathsEU's Java reads these variables. |
| `04` | The rows are sorted before a household's region is taken | code structure | no effect. All members of a household have the same region. |
| `05` | Population totals renamed; 2010 and 2024 added | data | FI uses its own totals from Statistics Finland (`00A`). SimPathsEU's 2024 total for Poland has one digit too many (367,620,970). This does not affect FI. |
| `05` | The income quintile is recomputed for benefit units, with weights | model | not decided. Java computes the quintile for benefit units. FI's data compute it for households, without weights. |
| `05` | New columns for SimPathsEU's Java | data | at the fork (see the row on new variables under `02`). |
| `06` | Checks for the new variables | checks | no action. FI has its own checks in 06 and in the HTML reports. |
| `07` (new) | Check plots | checks | not taken. FI has its own HTML reports. |

**The wage bugs fixed in 02.** When an employed person has no observed wage, script 02 first
looks for one in the panel. There are three rules: last year's wage, next year's wage, and last
year's earnings divided by this year's hours. Each is adjusted for the growth of average real
wages. PL's script had three bugs, and FI's script had them too:
- The next-year rule used the growth factor of the wrong year.
- The rules took the person's previous or next row without checking that it was the previous or
  next year. After a gap year, a wage came from two years away, but was adjusted for one year.
- The third rule did not require positive earnings, positive hours or employment. In our data
  this changed no wage: script 02 sets negative earnings to zero before the rules, and people
  who are not in work already have a wage of zero. The new conditions only make this explicit.

SimPathsEU fixed all three on 27 November 2026, and we fixed them on 22 December 2026. The rules
now run one at a time: first last year's wage for all years, then next year's wage, then
earnings and hours. A run of years without a wage is filled from the nearest observed wage.

**Effect of the 22 December fixes.** They change hours, wages and education in the estimation
panel and the starting populations. Data construction 02–05 and the regressions must be run
again. `input_processing/check_audit_fixes_FI.do` (not in the preliminary version) checks the fixes (A2, A20–A22) and gives the
sizes needed for three open decisions (B4, B10, B11).

**Still to decide:** the changes marked "not decided" or "to check" above. Several are the same
decisions as in sections 1 and 2 (the age limit 45, hours below 6). Accepted changes will be
made in the fork, each on its own branch. When all are decided, each data construction script
and `00A` get the header line `Upstream changes reviewed through: 24236fc`.
