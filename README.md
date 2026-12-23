# SimPathsFI

> [!IMPORTANT]
> **Under construction: this is a preliminary version. The update work continues in January 2027. Merry Christmas!**
>
> - This branch, `fi-preliminary`, is a first public snapshot of the Finnish adaptation. It is built on SimPathsEU commit `e36727f` (13 May 2026).
> - It does not yet include SimPathsEU's later changes. Merging them, with the Java changes the merge needs, is planned for January 2027.
> - Estimates, input files and code are still under review and will change, so results from this version are preliminary.
> - The fork's `main` and `develop` branches are still SimPathsEU's own.
> - The development history before this snapshot is kept in a private archive. The public change log, [CHANGES_TO_CODE.md](CHANGES_TO_CODE.md), starts from this snapshot.
> - FI's working documentation (the regression review and the figures in `documentation/`, and the tools in `tools/figures/` that build the figures), side analyses (`analysis/`), some reference files and 16 diagnostic and helper scripts are also kept in the private archive for now. Code comments that mention them point there. The documents mark the scripts "not in the preliminary version"; they are reviewed in January 2027.
>
> *Keskeneräinen, alustava versio. Päivitystyö jatkuu tammikuussa 2027.*

SimPathsFI is the Finnish adaptation of the [SimPathsEU](https://github.com/simpaths/SimPathsEU) model. The project started on 4 June 2026. The model is built on the JAS-mine simulation platform and projects life course events of individuals and households (career, family, health, finances).

Full SimPaths documentation: [simpaths.github.io/SimPaths](https://simpaths.github.io/SimPaths/)

**Existing model:** the repository holds the full SimPathsEU source code, which supports four EU countries (EL, IT, HU, PL). The code contains a dynamic microsimulation engine for population life course events (ageing, education, partnership, fertility, health, disability, retirement, labour supply, income and wealth). The tax and benefit system is modelled with a EUROMOD donor population matched by Mahalanobis distance. The model parameters (regression estimates, alignment targets, population projections) are read from country-specific Excel files in `input/<CC>/`.

**Development phase:** the FI adaptation is in progress. `Country.FI` (`dct` 4) has been added, `input/FI/` holds the country-specific parameter Excels, and reading the region code has been generalised into a country-specific enum property (FI reads the NUTS2-level variable `drgn2`, the other countries the NUTS1-level `drgn1`). The EUROMOD FI donors (`fi_2011_std.txt` … `fi_2024_std.txt`, dataset `FI_2021_b1_2015_03_e2`) are in `input/FI/EUROMODoutput/`, and the simulation runs with the FI starting population from 2011. In parallel, a new labour supply pipeline (regression 11) adapts SimPathsEU's PL scripts to Finland one file at a time. Its stages and status are in the roadmap ([`input_processing/labour_supply/README.md` → Tiekartta](input_processing/labour_supply/README.md#tiekartta)) and in the first section of the `11B` report. Regression models 01–09 have been reviewed. Next comes model validation: customising the validation code for Finland, before which the year terms of the regressions are examined (`TODO.md`).

---

## Subpages

| Page | Contents |
|---|---|
| [SIMPATHSEU_MODEL_GENERAL.md](SIMPATHSEU_MODEL_GENERAL.md) | Structure of the SimPathsEU code, class diagrams and flowcharts, country-specific files, module comparison FI · IT · GB |
| [INPUT_PROCESSING.md](INPUT_PROCESSING.md) | EU-SILC pre-processing pipeline: eusilcpanel_loop.do, population data, variable differences between the GESIS scripts |
| [EUROMOD_FI.md](EUROMOD_FI.md) | Producing the EUROMOD FI donor data: the connector from R, obtaining the model, the run, where the files go |
| [FORK_MIGRATION.md](FORK_MIGRATION.md) | Plan for moving to a fork of SimPathsEU: the rename, what goes into the fork and what stays at upstream's version |
| [CHANGES_FI_EU.md](CHANGES_FI_EU.md) | What SimPathsFI changed in SimPathsEU and why, for researchers; and which later SimPathsEU changes FI takes (in progress: labour supply written) |
| [CLAUDE.md](CLAUDE.md) | Instructions for the Claude Code assistant: architecture, build, testing, conventions |
| [CHANGES_TO_CODE.md](CHANGES_TO_CODE.md) | Changes made to the code, with dates, from the public snapshot on (earlier entries are in the private development archive) |

---

## Model selection in the regression models

Summary of FI's regression review. The full review, with the exact names of the terms and the table of year terms, is in the private development archive for now.

The explanatory variables were chosen by hand. The starting point is SimPathsEU's (PL) specification, and FI's changes are recorded in `CHANGES_TO_CODE.md`. The estimation commands have two built-in selection processes:

1. **Stata's automatic drop** (all models). Stata drops a term if it is collinear with the others or predicts the outcome perfectly. Probit and logit also drop the observations whose outcome the term predicts perfectly. A dropped term is missing from `input/FI/reg_*.xlsx`, so Java does not use it. The result can change when the data are updated.
2. **gologit2's `autofit`** (E2a, H1). For each explanatory variable it tests with a Wald test (p < 0.05) whether the coefficient can be constrained to be the same for all categories. Autofit does not remove variables; it only chooses the structure of the coefficients.

| Model | Estimator | Built-in selection | Result in FI | Further information: FI changes made by hand |
|---|---|---|---|---|
| E1a remaining in education | probit | drop | `Y2021` dropped (reason not yet found) | none |
| E1b returning to education | probit | drop | nothing dropped | none |
| E2a education level | gologit2 | autofit on every run + drop | `Dgn` got a common coefficient (PL: by category) | none |
| P1 leaving the parental home | probit | drop | nothing dropped | none |
| U1 partnership formation | probit | drop | `Ded_Dnc_L1`, `Ded_Dnc02_L1` dropped | `Ded` (previously `Deh_c4_Na`), students in Q3–Q5 excluded from the sample, `Ded × Q3–Q5` removed |
| U2 partnership dissolution | probit | drop | `Dnc02_L1` and education groups with no dissolutions | none |
| F1 fertility | probit | drop | `Ded_Dcpst_Single`, `Ded_Dhe_VeryGood` dropped | `Ded_Dag_sq` removed |
| H1 self-rated health | gologit2 | autofit run once, then a fixed `pl()` list + drop | the structure chosen by autofit is frozen in 00A, because re-estimation did not converge | `Ded`, income quintiles Q3–Q5 and `Y2020`/`Y2021` added to the `pl()` list by hand; `Ded_Dag_sq` removed |
| H2 long-term illness | probit | drop | `Y2021` dropped | none |
| HO1 home ownership | probit | drop | nothing dropped | `Ded` (previously `Deh_c4_Na`) |
| R1a retirement, single | probit | drop | nothing dropped | age centred on the pension age limit; `Post2015` removed |
| R1b retirement, couples | probit | drop | nothing dropped | age centred on the pension age limit |
| W1 wages (4 models) | Heckman two-step | drop | nothing dropped | none; the identifying variables of the selection equation chosen by hand (PL) |
| I1a receiving capital income | logit | drop | `Y2020`, `Y2021` dropped (`stm` error, TODO) | `Ded × health` removed because of quasi-separation |
| I1b amount of capital income | OLS | drop | `Y2020`, `Y2021` dropped (`stm` error, TODO) | none |
| 11 labour supply | `asclogit` (7 utility models) | – | see [`input_processing/labour_supply/README.md`](input_processing/labour_supply/README.md) | new pipeline in progress |

### Year terms

Notation: trend = `Year_transformed` (year − 2000), trend² = its square, `Yxxxx` = a dummy for one year.

| Model | Estimation command | In FI's Excel (used by Java) | Recorded reason |
|---|---|---|---|
| E1a | trend, **Y2020**, Y2021 | trend, Y2022, Y2023 | PL's choice 1/2026 (previously Y2020/Y2021); PL's Y2022/Y2023 removed 2.10.2026; the drop of Y2021 to be investigated |
| E1b | trend, trend², **Y2020**, Y2021 | trend, trend², Y2021 | not recorded, inherited from PL |
| E2a | trend, trend², **Y2020, Y2021** | trend, trend², Y2022 | PL's Y2022 removed 1.10.2026 (no reason recorded); the need is checked with `diag_year_fit_FI.do` |
| P1 | trend, trend², **Y2020, Y2021** | trend, trend², Y2016, Y2018 | PL's Y2016/Y2018 removed 1.10.2026 (PL's choice 1/2026 with no recorded reason) |
| U1, U2 | trend, **Y2020, Y2021** | trend | Y2020/Y2021 added 1.10.2026 |
| F1 | trend, trend², **Y2020, Y2021** | trend, trend² | Y2020/Y2021 added 1.10.2026 |
| H1 | trend, trend², Y2020, Y2021 | trend, trend² (new run not yet done) | Y2020/Y2021 added 1.10.2026: the COVID years and the 2021 EU-SILC break (register-based activity status) |
| H2 | trend, Y2020, Y2021 | trend, Y2020 | not recorded, inherited from PL; the drop of Y2021 accepted |
| HO1 | trend, Y2020, Y2021 | same | not recorded, inherited from PL |
| R1a | trend, **Y2020, Y2021** | trend | `Post2015` removed: it modelled Poland's pension age reform |
| R1b | trend, **Y2020, Y2021** | trend, Y2022, Y2023 | PL's Y2022/Y2023 removed 1.10.2026; the need for end-year terms is checked with `diag_year_fit_FI.do` |
| W1 and the selection equations | Y2020, Y2021 (no trend; real wage growth in the wage equation) | same | not recorded, inherited from PL |
| I1a, I1b | trend, Y2020, Y2021 | trend | the dummies are dropped because of the `stm` error (TODO) |

**1.10.2026:** `Y2020` and `Y2021` were added to every model that did not have them (E1a, E1b, E2a, P1, U1, U2, F1, R1a, R1b; H1 already earlier). This restores SimPathsEU's original COVID practice. The terms in bold have been added to the estimation command, but they appear in the Excel only after a Linux run. I1a's and I1b's dummies are already in the command, but they are dropped because of the `stm` error (TODO). At the same time PL's `Y2016`/`Y2018` in P1 and `Y2022`/`Y2023` in R1b were removed. The other year terms are inherited from PL.

**Diagnostics:** every regression's summary report (`01B`–`07B`, `09B`) has a section "Year-by-year fit (time-trend check)". It compares the model's observed and predicted level by year in the estimation sample and shows the difference with a 95 % confidence interval, as a chart and a table. The computation is done by `diag_year_fit_FI.do`, which each `0XB` summary calls just before the section, so a summary run on its own shows a current result; the section and its figure (inline SVG, one row per outcome category, colour keys below) are written by `diag_year_fit_section_FI.do`. Years that already have their own dummy in the model are drawn as yellow diamonds. They fit almost exactly by construction, so they are not flagged. The check is the first stage of validating the regressions and is described as part of the validation process (validation plan, stage 2). If the last years deviate in the same direction, that is a reason for, for example, `Y2022`/`Y2023` dummies. A year that already has its own dummy fits almost perfectly by construction, so the dummy being tested must be removed before the check.

**Where the year terms come from:**
- In SimPathsEU's original specification almost all models had the COVID dummies `Y2020`/`Y2021`. This is still the case for EL, HU, IT and the old PL.
- PL's re-estimation on 26.1.2026 (SimPathsEU commit `7612534`) chose the year terms model by model. It removed the COVID dummies from E1, P1, U1, U2, F1 and R1a and added `Y2016`/`Y2018` to P1 and `Y2022`/`Y2023` to R1b. No reason was recorded.
- The end-year dummies (2022/2023) probably work together with Java's trend freeze: the trend stops at 2023, and the deviation of the last years does not carry on into the projection.
- FI's year terms are examined with FI's own data before validation (`TODO.md`).

Open issues:
- **W1:** `InverseMillsRatio` is missing from FI's `reg_wages.xlsx`.
- **H1:** the new run with year dummies has not been done.

Both are in `TODO.md`.

---

## Known gaps / TODO for the FI adaptation

These were found while studying the effect of the start and end year parameters (`-s`/`-e`) on the simulation. All of them come from year limits and thresholds being hard-coded as shared constants (for the EL/IT/HU/PL data) rather than separated by country. They must be checked or fixed once the Finnish data and alignment targets have been built:

- **No validation of the `-s`/`-e` parameters**: nothing prevents `endYear < startYear` (`SimPathsStart.java`, `SimPathsMultiRun.java`). If `startYear` is earlier than the oldest year in the database, the likely result is an unclear SQL error "table not found" instead of a clean error message.
- **`Parameters.MIN_START_YEAR`/`MAX_START_YEAR`** (2011–2020 with real data, 2011–2023 with training data): if `startYear` exceeds `MAX_START_YEAR`, the model silently loads the population of the latest available year and rescales the money amounts. There is no error, but the user may not notice that the requested year was not actually loaded.
- **End years of the alignment targets** (`Parameters.java`): `EMPLOYMENT_ALIGNMENT_END_YEAR=2023`, `IN_SCHOOL_ALIGNMENT_END_YEAR=2023`, `PARTNERSHIP_ALIGNMENT_END_YEAR=2023`, `FERTILITY_ALIGNMENT_END_YEAR=2040`. For simulated years after these, the employment, schooling and partnership alignments stop having an effect (the last correction factor is frozen). The model carries on with purely regression-based, uncalibrated results, without an error message.
- **`Parameters.MIN_AGE_TO_LEAVE_EDUCATION = 16`** (and the corresponding Stata `age_leave_school`): one shared constant for all countries, with no country switch. In Finland almost everyone under 18 has in practice been a student since about 2005 (and by law since 2021). This constant must be decided and set for FI separately and kept in line with `age_leave_school` in `input_processing/00A_master_conditions_FI_template.do`, so that Java's hard age limit matches the sample on which the E1a/E1b/E2 regressions are estimated. A proposal to make the limit a yearly time series is in `TODO.md`.
- **`yPensPersGrossMonth` is always hard-coded to zero** (`Person.java`, `updateNonLabourIncome()`, line 1607: `pensionIncLevel = 0.`) when `enableIntertemporalOptimisations=false` (the default). The AMOUNT of pension income is therefore not really modelled in an FI run at the moment; only the DECISION to retire (`labToRetire`, `considerRetirement()`/`retire()`, the R1a/R1b regression, lines 947–951) is. To be checked or implemented if the level of pension income is to be part of the simulation.

---

## Naming of regressors: what Java expects vs. what FI/PL write

The `reg_<model>.xlsx`/`reg_employmentSelection.xlsx` files written by the `input_processing/regression_estimates/FI/0X_reg_*_FI.do` scripts are not just diagnostics. They are the same files that SimPaths' Java code (`ManagerRegressions`/`Parameters`) reads in the simulation run, matching each row's `REGRESSOR` name directly to the `Person.DoublesVariables` enum (`src/main/java/simpaths/model/Person.java`) by string comparison. A wrong name typically does not crash visibly: it silently fails to match.

The whole mechanism (Stata → `reg_<model>.xlsx` → SimPaths' own routing → the JAS-mine library's generic name resolution → `Person.getDoubleValue()`) is shown in the diagram [`simpaths_regression_pipeline.svg`](simpaths_regression_pipeline.svg) (see also the section "Regressioiden nimenresoluutio: Stata → JAS-mine" in `SIMPATHSEU_MODEL_GENERAL.md`).

This table was first compiled from a review on 2026-09-08 (see `CHANGES_TO_CODE.md`, entry 362, and entry 361 on the earlier comparison-chart work) and updated on 2026-09-09 after a fuller review of all 11 models (entry 372):

### Retirement (R1a/R1b) and Education (E1a/E1b/E2a): same name, several equations

The trend variable `Year_transformed` is estimated separately on every sheet, but Java wants a value of ITS OWN for each equation:

| Equation | Java (`Person.DoublesVariables`) | FI's own raw export (before the fix) | Status |
|---|---|---|---|
| R1a | `Year_transformed_R1a` | `Year_transformed` (the same on every sheet) | **Fixed** - since 2026-09-15 the renaming is at the end of `07_reg_retirement_FI.do` itself (previously a separate `99_` script) |
| R1b | `Year_transformed_R1b` | `Year_transformed` | **Fixed** (same) |
| E1a | `Year_transformed_E1a` | `Year_transformed` | **Fixed** - since 2026-09-15 the renaming is at the end of `01_reg_education_FI.do` itself (previously a separate `99_` script) |
| E1b | `Year_transformed_E1b` / `Year_transformed_sq_E1b` | `Year_transformed` / `Year_transformed_sq` | **Fixed** (same) |
| E2a | `Year_transformed_E2a` / `Year_transformed_sq_E2a` (one shared value, not by threshold) | `Year_transformed_` / `Year_transformed_sq_` (gologit2's own naming of an `autofit`-shared coefficient, with a trailing underscore) | **Fixed 2026-09-15** - the old prefix-based naming produced `Year_transformed_E2a_`, which Java does not know; the trailing underscore is now removed, see the note below |

**Important finding**: Poland's own `input/PL/reg_retirement.xlsx`, still in use, has plain `"Year_transformed"` on the R1a and R1b sheets - the same bug found in FI already exists in production on the PL side. We do not fix PL's files (CLAUDE.md's own rule), but this confirms that the risk is not hypothetical. The E2a sheet of `input/PL/reg_education.xlsx` also showed an unclear `"Year_transformed_"` form (an underscore but no threshold identifier). **This was investigated to the end on 2026-09-15**: FI's and PL's E2a sheets both carry exactly the same trailing underscore (`Year_transformed_`, `Year_transformed_sq_`), so the form comes from the shared export code, not from the FI adaptation. The ported prefix replacement turned it into `Year_transformed_E2a_`, which matches no `Person.DoublesVariables` constant - so E2a's renaming would not have worked as such. The integrated block of `01_reg_education_FI.do` now removes the trailing underscore when the source name has no equation identifier, and excludes `_sq_` names from the prefix pass so that the result does not depend on the writing order.

### Wages (W1fa/W1ma/W1fb/W1mb, both the wage and the selection equation): raw Stata names

Unlike the other 8 models, `08_reg_wages_FI.do` runs the `heckman` commands directly with raw, un-renamed Stata syntax. Fixed directly in the helper function `heckman_extract()` (affects all 8 call sites):

| FI's raw name (before) | Java / PL name (after) | Source used to confirm |
|---|---|---|
| `Dagsq` | `Dag_sq` | plain variable, PL's own spelling |
| `2.deh_c4` / `3.deh_c4` | `Deh_c4_Medium` / `Deh_c4_Low` | the `deh_c4` value label of `02_create_variables_FI.do` (1=high/base, 2=medium, 3=low) |
| `2.deh_c4#c.dag` / `3.deh_c4#c.dag` | `Deh_c4_Medium_Dag` / `Deh_c4_Low_Dag` | same |
| `2.dhe` … `5.dhe` | `Dhe_Fair` / `Good` / `VeryGood` / `Excellent` | the `dhe` value label (1=Poor/base .. 5=Excellent) |
| `2.drgn1` / `3.drgn1` / `4.drgn1` | `FI1B` / `FI1C` / `FI1D` | the `drgn1` value label (1=FI19/base, 2=FI1B, 3=FI1C, 4=FI1D) — now through the globals of `00A_master_conditions_FI.do` (`$drgn1_lvl2`/`_name` etc.), not hard-coded |
| `2.L1les_c3` / `3.L1les_c3` | `Les_c3_Student_L1` / `Les_c3_NotEmployed_L1` | the `l1_les_c3` value label (1=Employed/base, 2=Student, 3=Not employed) |
| `1.pt` | `Pt` | plain binary variable |
| `real_wage_growth` | `RealWageGrowth` | plain variable, PL's PascalCase spelling |
| `L.lwage_hour` | `L1_log_hourly_wage` | PL's own hand-typed name |
| `1L.mar` / `1L.child` | `Dcpst_Partnered_L1` / `D_Children_L1` | PL's own hand-typed name |
| `lambda` | `InverseMillsRatio` | heckman two-step's own internal name vs. PL's hand-typed name |
| `0b*`/`1b*` base-level rows (e.g. `0bL_child`, `1b_deh_c4`) | *(not written at all)* | now dropped with a `b!=0` filter, as models 01-07/09 already do |

All these pairs have been confirmed directly from this project's own source code (value labels, PL's own `var_list`) - not guessed. The FI-vs-PL comparison chart of `08B_reg_wages_summary_FI.do` no longer needs a separate Lambda/InverseMillsRatio alias, because both sides now write the same name directly.

### The other 7 models (01, 02, 03, 04, 06, 07, 09) and H2: the drgn1 region variable had been left unfixed

The review of 2026-09-08 (entry 362) wrongly called these "already correct". That held for EVERY OTHER regressor (each category level is split into its own 0/1 variable, already named compatibly with Java, e.g. `Deh_c4_Medium`, `Dhhtp_c8_2`, before the `probit`/`gologit2` command, and each file's own `nonzero_b_flag` cleanup block drops the base-level rows and turns the `L.` prefix into an `_L1` suffix), but the review did not check the `drgn1` region variable separately. `drgn1` is used in all these 7 models as a direct, un-renamed Stata factor variable (`$regions = "i.drgn1"`), and the shared cleanup block (`usubinstr(...,"1.","",1)`) removes only the level-1 prefix. Levels 2/3/4 were left unfixed, so the raw `2.drgn1`/`3.drgn1`/`4.drgn1` ended up in the Excel, matching no name in the Java enum.

The same fix as in H1 (05) and wages (08) was added on 2026-09-09 (see `CHANGES_TO_CODE.md` entry 372) to all 7 files (13 insertion points). The mapping (`2=FI1B`/`3=FI1C`/`4=FI1D`) is now centralised in `00A_master_conditions_FI.do` as globals (`$drgn1_lvl2`, `$drgn1_lvl2_name` etc. for levels 3 and 4), no longer hard-coded separately in nine files - H1's and wages' own previously hard-coded places were also updated to refer to the same globals.

The threshold-specific names of the H1 gologit2 model (`Year_transformed_Poor` etc.) come automatically from gologit2's own naming practice and need no separate fix script.

**2026-09-09 update - confirmed directly from JAS-mine's source code** (github.com/jasmineRepo/JAS-mine-core; see `CHANGES_TO_CODE.md` entry 373): `RegressionUtils.populateMultinomialCoefficientMap()` - used by ALL ordinal/multi-category models, that is both H1 and E2a - requires EVERY regressor name to end either in `"_" + <the threshold's own enum name>` (e.g. `"_Poor"`) OR in a bare trailing `"_"` (meaning "the same coefficient at all thresholds" - proportional odds/pl()). If NEITHER, the whole load fails with an uncaught `RuntimeException`. **The trailing underscore (`Dgn_`, `Year_transformed_`) is therefore not an error - it is a marker Java itself requires**, contrary to what was first thought. Only the name left AFTER removing the underscore (per `LinearRegression.computeScore()`) is looked up with `Enum.valueOf(DoublesVariables.class, ...)`. If it does not match, the `IllegalArgumentException` is caught at a higher level, printed to `System.err`, and the coefficient is silently set to zero (the run does not crash) - this now confirms from the source code what the project had earlier only assumed about the behaviour of a wrong name.

**Fixed 2026-09-09**: E2a in `01_reg_education_FI.do` (gologit2 `autofit`) uses a different, threshold-specific suffix mechanism to build the labels (`varnames_no_bl :+ "_" :+ (catnames_no_bl :* (unique_flag ...))`). A real run showed that `autofit` left level 2 of drgn1 (FI1B) threshold-specific (`2.drgn1_Low`/`2.drgn1_Medium`) and levels 3/4 (FI1C/FI1D) as well as `Dgn` shared (`3.drgn1_`/`4.drgn1_`/`Dgn_`). `Dgn_` was already correct (`Dgn` matches the enum after the underscore is removed), but drgn1's numeric prefix was not. Fixed by adding three `regexr()` calls that map ONLY the prefix (`^2\.drgn1_` → `FI1B_` etc.) and leave the remaining `"_"`/`"_<threshold>"` structure untouched - see `CHANGES_TO_CODE.md` entry 373.

---

## Copying input files to `input/` (by hand, not yet automated)

The `input_processing/` pipeline does not yet write anything directly to `input/FI/`. Its outputs stay in `input_processing/`'s own subfolders, and moving them to `input/FI/` is at the moment a temporary manual step:

- **Regression parameters** (`reg_education.xlsx`, `reg_health.xlsx`, `reg_partnership.xlsx` etc. — SimPaths' Java reads these from `input/FI/` on every run): produced by `input_processing/regression_estimates/FI/00_master_regression_estimates_FI.do`, saved in `input_processing/regression_estimates/FI/FI/` (`$dir_do`; the double "FI" because the folder and the country code happen to be the same string) → **copy by hand** to `input/FI/`.
- **Yearly starting population CSVs** (`population_initial_FI_<year>.csv` — Java reads these in the `-Setup` phase to build the H2 database): produced by the yearly slicing loop of `input_processing/data_construction/FI/05_drop_hholds_slice_and_refactoring_FI.do`, saved in `input_processing/data/refactored/` → **copy by hand** to `input/FI/InitialPopulations/` (or its `training/` subfolder if training data is used).
- **`projections_mortality.xlsx`**: unlike `time_series_factor.xlsx` and `projections_fertility.xlsx` (each of which has its own `00C_.../00D_...generate_*_FI.do` script that writes directly to `input/FI/`), there is no generating script for this file in the `input_processing/` pipeline — neither for FI nor for the original EL/IT/HU/PL countries. The file is made by hand or from an outside source separately for each country; it is not an output of the EU-SILC regression pipeline. **For FI it has now been compiled** — see `input_processing/projections_mortality_FI/` (Python script + Statistics Finland StatFin and Eurostat EUROPOP2025 source data); the file is already copied to `input/FI/projections_mortality.xlsx`.

**Note 1:** `05_drop_hholds_slice_and_refactoring_FI.do` is now linked into the run order of `00_master_data_set_construction_FI.do` (as are 01B-04 and 06) — the whole 01-06 chain runs automatically from the master after a confirmed deployment.

**Note 2 — check before copying:** `SIMPATHSEU_MODEL_GENERAL.md` mentions the file name `reg_leaveParentalHome.xlsx`, but the Java code (`Parameters.java`) reads it as `reg_leave_parental_home.xlsx` (with underscores) - make sure which name is actually right before copying this file, so that Java does not look for the wrong name.

---

## Data access and sharing

The model's input data (Finnish EU-SILC microdata, EUROMOD FI input data and output) are **not freely shareable** under the Eurostat and EUROMOD licence terms. This covers both the raw data read by the `input_processing/` pipeline (the GESIS/EU-SILC release files) and the input files derived from them in `input/FI/InitialPopulations/` and `input/FI/EUROMODoutput/`.

- **Training data** (`input/<CC>/InitialPopulations/training/`, `input/<CC>/EUROMODoutput/training/`) is for development only. FI's training data will later be shareable with the repository; at the moment only PL's training data is in the repository.
- **Real data** (outside the training directories) does not belong in this repository: it must not be added here, copied out of its environment or passed on. It is kept on the Linux server only.
- To obtain the real data, consult Eurostat.
- The licence terms also cover results derived from the data insofar as they could reveal individual-level information: publish aggregated results only.

### Your own paths

The repository holds no machine-specific paths. Everyone sets their own once, in files that are never committed:

- **Stata:** the repository holds `input_processing/00A_master_conditions_FI_template.do`, which has example paths. Before you run anything:
  1. Copy it to `input_processing/00A_master_conditions_FI.do`: **remove `_template` from the name of the copy before you run it.** Keep the template itself, because git would see a renamed template as deleted.
  2. In the copy, replace the example paths under **YOUR OWN PATHS**, at the top of the file, with your own folders.
  3. Run the copy, never the template. The template stops with an error.

  The copy is in `.gitignore`, so it is never committed. Never write your own paths into the template, because the template is committed. The copy does not change when the template does: after a `git pull` that changes the template, copy it again and write your paths again.

  Every script run after 00A in the same Stata session has these globals, `eusilcpanel_loop.do` and `process_total_population_csv.do` included. 00A builds the folders inside the repository from `path_repo_FI` (`dir_data`, `dir_reg_out` and so on).
- **R, Python and the shell:** environment variables, in `~/.Renviron` for R and in `~/.bashrc` for the shell. See [EUROMOD_FI.md](EUROMOD_FI.md), section 2.

| Folder or program | Stata global (YOUR OWN PATHS in 00A) | Environment variable | Read by |
|---|---|---|---|
| This repository (holds `input/` and `input_processing/`) | `path_repo_FI` | `SIMPATHSFI_REPO` | 00A and the Stata scripts run after it; the R scripts in `tools/`; `ls_hours_donor_panel_compare_FI.R` (not in the preliminary version) |
| Where SimPaths is built and run (holds `output/`); empty = the repository | – | `SIMPATHSFI_BUILD` | `tools/simpaths_run_diagnostics.R` (not in the preliminary version) |
| A working folder outside the repository; the EU-SILC panel is built in its subfolder `eusilc_panel/` | `dir_ind` | – | 00A, `eusilcpanel_loop.do` |
| The EU-SILC longitudinal release, CSV files in `<country>/<year>/`; read only | `path_eusilc_csv_FI` | – | `eusilcpanel_loop.do` |
| Eurostat's population totals (`demo_pjan`) | `path_totalpop_FI` | – | `process_total_population_csv.do`, `eusilcpanel_loop.do` |
| The EUROMOD model, the parent folder of `XMLParam/` | `em_models` | `SIMPATHSFI_EUROMOD_MODEL` | `FI master-elast.do` (labour supply); `tools/euromod_donor_run_FI.R`; `em_unemp_vars_FI.py` and `em_var_readers_FI.py` (not in the preliminary version) |
| The parent folder of the EUROMOD donor runs' output folders | – | `SIMPATHSFI_EUROMOD_OUT` | `tools/euromod_donor_run_FI.R`; `tools/euromod_donor_compare_FI.R` (not in the preliminary version) |
| The Python program that has the `euromod` package | `em_python` | `SIMPATHSFI_PYTHON` | `FI master-elast.do`; `tools/euromod_donor_run_FI.R` |

Where a folder has both a Stata global and an environment variable, give both the same value.

**How the documentation writes paths.** A path inside the repository is written from the repository's root, for example `input/FI/EUROMODoutput/`. A folder outside the repository is written as the name of the setting that holds it, in angle brackets, followed by the path inside it: `<path_eusilc_csv_FI>/<country>/<year>/`, `<SIMPATHSFI_EUROMOD_OUT>/output_<dataset>/`. If the folder has both a Stata global and an environment variable, the global's name is used. Code examples use their own language: `${path_repo_FI}` in Stata, `Sys.getenv("SIMPATHSFI_REPO")` in R, `"$SIMPATHSFI_REPO"` in the shell.

---

## Data sources

Table of all external datasets used to feed the model: StatFin/Eurostat extracts (open data, stored on GitHub for provenance), and EU-SILC and EUROMOD (licensed/confidential microdata, **not on GitHub** — see "Data access and sharing" above).

The last column gives a licensed file's place on the server as the setting that holds the folder, not as a literal path: the repository holds no machine-specific paths. `<name>` is one of the settings in ["Your own paths"](#your-own-paths) above.

| Dataset | Description | Coverage (years) | GitHub location | Server location |
|---|---|---|---|---|
| EU-SILC (raw, longitudinal) | UDB modules (D/H/P/R) delivered by Eurostat/GESIS, yearly, `ver_2025_release2` | 2005–2024 (`first_data_year`–`last_data_year`, `00A_master_conditions_FI.do`); regressions and simulation currently limited to 2010–2023 (`first_sim_year` − 1 to `last_sim_year`) | not on GitHub (prohibited by the EU-SILC licence) | Eurostat/GESIS delivery (raw CSV): `<path_eusilc_csv_FI>/<country>/<year>/` |
| EUROMOD FI (donor output) | Tax-benefit donor data produced by EUROMOD's FI policy system, used in the `TaxEvaluation`/`DonorPerson` matching. See [EUROMOD_FI.md](EUROMOD_FI.md) | 2011–2025 (files); `EUROMODpolicySchedule.xlsx` lists 2011–2024 | not on GitHub (EUROMOD licence); target directories `input/FI/EUROMODoutput/{,training/}` | Real set (full-year copy `FI_2022_b1_2015_03_e2_fy` of dataset `FI_2022_b1_2015_03_e2`, files dated 7.12.2026, 21 566 persons): in `<path_repo_FI>/input/FI/EUROMODoutput/`; `tools/euromod_donor_run_FI.R` names its output folder after the input file (`<SIMPATHSFI_EUROMOD_OUT>/output_FI_2022_b1_2015_03_e2_fy/`, not checked). Previous real set (dataset `FI_2021_b1_2015_03_e2`, run 14.9.2026): `<SIMPATHSFI_EUROMOD_OUT>/output_FI_2021_b1_2015_03_e2/`. Training set (run from the training data shipped with the model): `<path_repo_FI>/input/FI/EUROMODoutput/training/`. Earlier collection run with a dataset that changes by year (not usable as donors, see EUROMOD_FI.md, section 8): on the project's group drive |
| EUROMOD FI (input data) | EUROMOD's FI input microdata `FI_2022_b1_2015_03_e2`; the new pipeline of regression 11 (`input_processing/labour_supply/do-files_FI/`) builds the labour supply alternatives from it and runs them with system FI_2021 (user decision 2026-09-28: the 2024 dataset is not yet complete, and there is no dataset for collection year 2023). Other datasets registered in the model's FI configuration: [EUROMOD_FI.md](EUROMOD_FI.md) section 4 | collection 2022, income 2021 (`file_input`, `policy_year`, `00A_master_conditions_FI.do`) | not on GitHub (EUROMOD licence) | `<em_models>/Input/FI_2022_b1_2015_03_e2.txt` (read by a test run 2026-09-28); the same folder also has `FI_2024_b1_2015_03_e2.txt` |
| EUROMOD model (JRC) | EUROMOD's public model release `EUROMOD_RELEASES_J2.54+`: FI's policy rules (`XMLParam/Countries/FI/`) and the training data shipped with the model, `FI_training_data.txt` | systems FI_2007–FI_2026 | not on GitHub (JRC terms of use) | `<em_models>/` |
| StatFin 12ag (deaths) | Mortality, age × sex | 1980–2025 | `input_processing/source_data_external/mortality/` | — (open data) |
| StatFin 11re (population, for the mortality projection) | Population, age × sex (denominator of mx) | 1972–2025 | `input_processing/source_data_external/mortality/` | — |
| Eurostat proj_25naasmr | EUROPOP2025 projection, baseline scenario | 2026–2065 (projection) | `input_processing/source_data_external/mortality/` | — |
| Eurostat demo_pjan | Population by country (EL/ES/FI/HU/IT/PL/SE) | in the file 2005–2025; in use (`process_total_population_csv.do`) 2006–2024 | `input_processing/source_data_external/eurostat_total_population/` | — |
| StatFin 11rd | Population by single year of age (age imputation) | file rows 2006–2025; imputation parameters computed pooled over 2006–2024 | `input_processing/source_data_external/age_imputation/` | — |
| Eurostat prc_hicp_aind | Harmonised index of consumer prices (HICP/CPI) | 2005–2025 | `input_processing/source_data_external/hicp/` | — |
| StatFin 11py | Wage income, mean, ages 18–64 | 2005–2024 | `input_processing/source_data_external/wages/` | — |
| StatFin 15b4 and 14uu | Employees' hourly earnings, 1st decile and median by sex (structure of earnings, 2024), and the index of wage and salary earnings that scales them to the income year of the EUROMOD data; the reference for the low end of the observed hourly wage in the labour supply report (11B). The index of wage and salary earnings also scales the wage base of the earnings-related unemployment allowance in L1–L7 variants V1b and V1c to the previous year when the previous year's wage is missing | 2024 (15b4), 2020–2024 (14uu), fetched 2.10.2026 (year 2020: 11.11.2026) | `input_processing/source_data_external/wages/` | — |
| StatFin 15ax | Employees' hourly earnings, 1st decile, median and 9th decile by working time (full-time, part-time) and sex (structure of earnings). In the labour supply report (11B) the reference for the observed and hypothetical hourly wage by hours class: part-time for the 1–34 hour class and full-time for 35+ hours, scaled to the income year with the index of wage and salary earnings (14uu) | 2024, fetched 23.11.2026 | `input_processing/source_data_external/wages/` | — |
| StatFin 13rq and 13rr (StatFin_Passiivi, 2021) | Employees' hourly earnings in 2021, 1st decile, median and mean: all, full-time and part-time (13rq), and men and women (13rr), structure of earnings. The external reference for the long-hours test of the wage equations (08) (`diag_08_ot_test_FI.do`, not in the preliminary version) for income year 2021, without index conversion; 00A's `w08_sf2021_*` | 2021, fetched 24.11.2026 | `input_processing/source_data_external/wages/` | — |
| StatFin 12du | Total fertility rate | 2006–2025 | `input_processing/source_data_external/fertility/` | — |
| StatFin 12dp | Live births, sex × mother's age (5-year groups) | 2004–2024 | `input_processing/source_data_external/sex_ratio_at_birth/` | — |
| StatFin 121m | Men and women marrying a spouse of the other sex, by single year of age (mean age of husbands and wives); the external reference for the age gap of newly matched partners in the partner matching report (`10B_parametric_matching_process_summary_FI.do`); 00A's `statfin_marr_age_m_YYYY`/`statfin_marr_age_f_YYYY` | 2006–2025, fetched 11.12.2026 | `input_processing/source_data_external/partnership/` | — |
| StatFin QNA 132h | GDP, quarterly (used in place of `11sf`) | 2005Q1–2026Q1 | `input_processing/source_data_external/gdp/` | — |
| StatFin `vtp_pxt_11sf` | GDP, annual national accounts | not applicable (not archived — never successfully fetched, `132h` suffices for now, see `00A_master_conditions_FI.do`) | not archived | — |
| ETK elsi_k01_laji | New recipients of earnings-related and national pensions by pension type, residents of Finland, all ages; external reference series for 07B's drtren chart (partial pensions excluded) | 2003–2025 (fetched 2.10.2026) | `input_processing/source_data_external/retirement/` | — |
| StatFin 11re/14wx (by region) | Population and population projection, age × sex × NUTS2 region (FI19/FI1B/FI1C/FI1D), feeds `align_popProjections.xlsx` | 2004–2045 | `input_processing/source_data_external/population_projections/` | — |

More detailed documentation of each StatFin/Eurostat source: `input_processing/source_data_external/README.md`.

---

## GitHub workflow

This repository is a fork of [simpaths/SimPathsEU](https://github.com/simpaths/SimPathsEU).

| Branch | What it holds |
|---|---|
| `fi-preliminary` (default) | the Finnish adaptation on SimPathsEU commit `e36727f` (13 May 2026) |
| `main`, `develop` | SimPathsEU's own branches, unchanged until the FI work is merged with SimPathsEU's latest code (planned for January 2027). From then on, `develop` is FI's development branch and `main` holds finished work. |
| other branches | SimPathsEU's own branches, copied when the fork was made, as SimPathsEU's README asks. They are not used for FI's work. |

Give branches and commits short, clear names and titles. The first commit message on a new branch names its founder (see [CLAUDE.md](CLAUDE.md), "Branch Conventions").

### Normal update flow (cmd in the working folder)

```bash
git status                          # see what has changed
git add file1.txt file2.txt         # add the changed files (or git add -A for all at once)
git commit -m "Descriptive message"
git pull origin <branch>            # fetch any changes first
git push origin <branch>
```

### SimPathsEU's changes

```bash
git remote add upstream https://github.com/simpaths/SimPathsEU   # once
git fetch upstream
```

How SimPathsEU's changes are brought into the FI work is described in [FORK_MIGRATION.md](FORK_MIGRATION.md) (in Finnish).

Do not use GitHub's **Sync fork** button on a branch that holds FI's work (`fi-preliminary`; after the January 2027 merge also `develop` and `main`). SimPathsEU's changes are merged into FI's work by hand, after review. Until January, `main` and `develop` can be synced with SimPathsEU, as its README advises.

---

## Repository structure

```
SimPathsFI/
├── src/                   # Java source (main + tests)
├── input/                 # H2 DB + per-country starting populations and EUROMOD outputs
│   └── <CC>/InitialPopulations/{,training/}
│   └── <CC>/EUROMODoutput/{,training/}
├── input_processing/      # Stata do-files that prepare regression estimates and inputs
├── config/                # YAML configs (default.yml, alignment_*.yml, test_*.yml)
├── scripts/               # Bash wrappers for batch multi-run scenarios
├── validation/            # Stata validation against EU-SILC / EUROMOD targets
├── documentation/         # Supplementary documentation
├── output/                # Simulation outputs (created at runtime)
├── pom.xml
├── README.md
├── SIMPATHSEU_MODEL_GENERAL.md
├── CHANGES_FI_EU.md
├── CLAUDE.md
└── CHANGES_TO_CODE.md
```
