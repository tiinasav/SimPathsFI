# EUROMOD FI: producing the donor data

This page describes how SimPathsFI's tax-benefit **donor data** is made with EUROMOD's Finnish (FI) policy system: setting up the environment, getting the model, running it, and placing the files.

The donor data is not the starting population. The donors provide the tax-benefit calculation (`DonorPerson`, `TaxEvaluation`, Mahalanobis matching). The simulated population comes from the EU-SILC pipeline (see [INPUT_PROCESSING.md](INPUT_PROCESSING.md)).

A folder outside the repository is written as the name of the setting that holds it, for example `<SIMPATHSFI_EUROMOD_OUT>/output_<dataset>/`. README, ["Your own paths"](README.md#your-own-paths), lists the settings.

---

## 1. Overview

A run needs three parts. Only one of them comes with the pip install:

| Part | Where from | Platform |
|---|---|---|
| Calculation engine | in the `euromod` pip package (`euromod/libs/*.dll`) | .NET Standard 2.0, so it runs on Linux with Mono |
| Model tree (`XMLParam/`) | JRC's public model release, downloaded separately | XML, the same on every platform; it is unzipped, not installed |
| Input data (`Input/*.txt`) | EU-SILC-based microdata (Eurostat licence), or the training data shipped with the release | tab-delimited text |

The model package's note **"Prerequisites: Windows 7 or later" concerns EUROMOD's user interface, not the model package or the connector.** The engine's DLLs target .NET Standard 2.0, which works on every platform. The `euromod` package is published for Linux as well as Windows (checked for version 0.2.11 on 23 December 2026).

The result is 15 files, `fi_2011_std.txt` … `fi_2025_std.txt`. `input/FI/EUROMODpolicySchedule.xlsx` lists the years 2011–2024 of them (see section 7).

---

## 2. Environment: the EUROMOD connector from R

### Your own paths

The repository holds no machine-specific paths. Everyone sets their own once, in files that are never committed. README, ["Your own paths"](README.md#your-own-paths), lists every setting and what reads it.

- **Stata:** copy `input_processing/00A_master_conditions_FI_template.do` to `input_processing/00A_master_conditions_FI.do`, removing `_template` from the name of the copy, and replace the example paths under YOUR OWN PATHS at the top of the copy. Run the copy, never the template. The copy is never committed. `eusilcpanel_loop.do` and `process_total_population_csv.do` use the same globals, so run 00A first in the same Stata session. The template says what each global is.
- **R:** put the environment variables in `~/.Renviron`. R reads this file when it starts, so restart R after a change. Use absolute paths.
- **Python and the shell:** put the same variables in `~/.bashrc` (`export NAME=value`), or give the Python scripts the model folder as an argument (`--model-path`).

An example `~/.Renviron` (put in your own paths):

```
SIMPATHSFI_REPO=/path/to/SimPathsFI
SIMPATHSFI_EUROMOD_MODEL=/path/to/EUROMOD_RELEASES_J2.54+
SIMPATHSFI_EUROMOD_OUT=/path/to/euromod_runs
SIMPATHSFI_PYTHON=/path/to/python
```

`SIMPATHSFI_PYTHON` is the Python program that has the `euromod` package. Stata's globals `em_python` and `em_models` hold the same paths as `SIMPATHSFI_PYTHON` and `SIMPATHSFI_EUROMOD_MODEL`.

### The connector

```r
library(reticulate)
use_python(Sys.getenv("SIMPATHSFI_PYTHON"), required = TRUE)
py_install("euromod==0.2.11", pip = TRUE)
em <- import("euromod", convert = FALSE)
```

The scripts use `euromod` 0.2.11. The newest version on PyPI in December 2026 is 0.5.1.

Install the .NET runtime from conda-forge (`mono` or `dotnet-runtime`), **not from the anaconda channel**. On Linux, `pythonnet` uses Mono unless `PYTHONNET_RUNTIME=coreclr` is set.

### Four pitfalls

1. **`use_python()` holds for one R session only.** Run it before the first Python call, and again after every restart of R. Otherwise reticulate starts another Python, and `import("euromod")` fails with `ModuleNotFoundError` although the package is installed. A lasting fix: put `Sys.setenv(RETICULATE_PYTHON = Sys.getenv("SIMPATHSFI_PYTHON"))` in the project's `.Rprofile`.
2. **`convert = FALSE` is needed in practice.** `load_data()` stores the dataset's path and name in the `attrs` field of the pandas DataFrame, and `run()` reads them from there. Automatic conversion to R loses `attrs`.
3. **An integer index is `0L`, not `0`.** The container's `__getitem__` tests `type(arg) == int`. R's `0` reaches Python as a decimal number, and the result is silently `None`, with no error. Better to use names: `fi$systems["FI_2021"]`.
4. **Columns that are not numeric disappear without a warning.** `run()` does `data.select_dtypes(['number'])`. Check `ncol()` before and after.

Pitfalls 2–4 were checked against the source code of `euromod` 0.2.11 on 23 December 2026.

---

## 3. Getting and unzipping the model

Download: `https://euromod-web.jrc.ec.europa.eu/download-euromod`, sections "Model" and "Input microdata". The `euromod` package's own description points to the same page.

```bash
unzip -q latest_public_model_release.zip -d <local folder>
find <local folder> -maxdepth 3 -type d -name XMLParam
```

`MODEL_PATH` is the **parent folder** of `XMLParam`, for example `<local folder>/EUROMOD_RELEASES_J2.54+`. The same path goes into the environment variable `SIMPATHSFI_EUROMOD_MODEL` and into Stata's global `em_models` (section 2). The documentation writes it as `<em_models>`.

```
<em_models>/
├── XMLParam/
│   ├── Countries/FI/   ← FI.xml, FI_DataConfig.xml, FI.png
│   └── Config/
├── Input/              ← <CC>_training_data.txt for each country, and the DRD documents
└── Output/
```

Unzip to a **local disk, not a network drive.** The connector writes to `Output/`. If the release has no `Extensions.xml`, `Model()` also converts the project to the EM3 format and writes an `EM3Translation` folder inside the project.

> **Note.** The conversion collects its errors in a list that the connector neither reads nor prints. If the conversion fails in part, nothing says so. The fault shows only later, as missing systems. After the conversion, check that `mod$countries` lists the countries.

---

## 4. What the FI model contains

```r
MODEL_PATH <- Sys.getenv("SIMPATHSFI_EUROMOD_MODEL")
mod <- em$Model(MODEL_PATH)          # the first call does the EM3 conversion and takes minutes
fi  <- mod$countries["FI"]
fi$systems
fi$datasets
```

Release J2.54+ has the systems `FI_2007` … `FI_2026`. So it has all of `FI_2011` … `FI_2024`, which SimPathsFI needs.

### Datasets by system

Each (system, dataset) pair is defined separately in the model's data configuration. Check them like this:

```r
for (v in 2011:2024) {
  s <- fi$systems[paste0("FI_", v)]
  pairs <- iterate(s$datasets, function(d)
    sprintf("%s[bestMatch=%s]", py_to_r(d$name), py_to_r(d$bestMatch)))
  cat(sprintf("FI_%d: %s\n", v, paste(pairs, collapse = ", ")))
}
```

| Dataset | Defined for | Note |
|---|---|---|
| `FI_training_data` | **all 14 systems** | `bestMatch=no`, but configured; enough to test the whole chain |
| `FI_2021_b1_2015_03_e2` | only `FI_2020`, `FI_2021`, `FI_2022` | real EU-SILC data; other pairs need not be added (see below) |
| `FI_<year>_hhot` | by system | artificial households of the Hypothetical Household Tool, not real microdata |

**Pairs need not be added (user's observation, September 2026).** The connector also runs a system on a dataset that is not defined as its pair. For example, FI_2011 was run to the end on `FI_2021_b1_2015_03_e2` and wrote `fi_2011_std.txt`. The years 2011–2019 and 2023–2024 were made this way, with no change to the model, and 2025 is made the same way. The run prints warnings about uprating, for example "uprated with default factor" and "parts of yse do not sum up". They do not stop the run.

EUROMOD's user interface shows only best-match datasets by default. That is why `FI_training_data` does not show there until the filter is removed. The connector does not filter at all.

> **Clarification, 28 September 2026:** the table above covers only the datasets that matter for the donor run. The model's FI configuration also registers other real microdata (below). Registration does not mean the data file is on disk: the real input data is downloaded separately ("Input microdata"). The labour supply pipeline needs `FI_2022_b1_2015_03_e2.txt` in `<em_models>/Input/` (00A's `file_input`; `test_id_match_euromod_panel_FI.do`, not in the preliminary version, read it on 28 September 2026). The FI team also has `FI_2024_b1_2015_03_e2.txt` there.

### Registered FI datasets (checked 28 September 2026)

```bash
"$SIMPATHSFI_PYTHON" - <<'EOF'
import os
from euromod import Model
mod = Model(os.environ["SIMPATHSFI_EUROMOD_MODEL"])
fi = mod.countries["FI"]
for d in fi.datasets:
    print(d)
EOF
```

Real microdata (`yearCollection` = year of collection, `yearInc` = reference year of the incomes). There are also `FI_training_data` and the artificial `FI_<year>_hhot` for 2009–2026.

| Dataset | Collected | Incomes |
|---|---|---|
| `FI_2008_a3` | 2008 | 2007 |
| `FI_2010_a2`, `FI_2010_a2_2010_03_e1` | 2010 | 2009 |
| `FI_2012_a3` | 2012 | 2011 |
| `FI_2014_a3` | 2014 | 2013 |
| `FI_2015_a3`, `FI_2015_a3_2015_03_e2` | 2015 | 2014 |
| `FI_2016_a3` | 2016 | 2015 |
| `FI_2017_a2` | 2017 | 2016 |
| `FI_2018_a1` | 2018 | 2017 |
| `FI_2019_a1`, `FI_2019_a1_2015_03_e2` | 2019 | 2018 |
| `FI_2020_b1_2015_03_e2` | 2020 | 2019 |
| `FI_2021_b1_2015_03_e2` | 2021 | 2020 |
| `FI_2022_b1_2015_03_e2` | 2022 | 2021 |
| `FI_2024_b1_2015_03_e2` | 2024 | 2023 |

There is no dataset collected in 2023.

**The suffix `_2015_03_e2`.** It marks a dataset into which household consumption from the Household Budget Survey (HBS) 2015 has been imputed, for simulating indirect taxes.
- EUROMOD's country report (Finland 2022–2025) describes dataset `FI_2024_b1_2015_03_e2` this way.
- The extension's `xs*` variables (COICOP categories) and other `x` variables (`xhc`, `xmp`, `xpp` etc.) also appear in the output files.
- The persons, the ids and the EU-SILC-based variables are the same as in the base dataset (e.g. `FI_2022_b1`). EUROMOD's data descriptions (DRD) exist for both, e.g. `DRD_FI_2022_b1.xls` and `DRD_FI_2022_b1_2015_03_e2.xls`.
- The suffix appears only in datasets with `readXVariables = yes` and `coicopVersion = 2003`.
- The meaning of the codes `03` and `e2` has not been confirmed. `e2` is probably the extension's version (compare `FI_2010_a2_2010_03_e1`, which is based on HBS 2010).

The labour supply pipeline uses the extended version, because only it is registered in the model. It does not use the consumption variables. The FI team's `<em_models>/Input/` also has the dataset's full-year copy `FI_2022_b1_2015_03_e2_fy.txt`. `input_processing/labour_supply/do-files_FI/donors_fullyear_FI.do` writes it, and the donors are run on it (section 7).

Real datasets by system, 2019–2026 (`*` = best match; without the `hhot` datasets; every system also has `FI_training_data`, `FI_2010_a2_2010_03_e1` and `FI_2015_a3_2015_03_e2`):

| System | Other datasets defined for it |
|---|---|
| `FI_2019` | `FI_2017_a2`, `FI_2018_a1`, `FI_2019_a1`, `FI_2019_a1_2015_03_e2`, `FI_2020_b1_2015_03_e2`* |
| `FI_2020` | `FI_2018_a1`, `FI_2019_a1`, `FI_2019_a1_2015_03_e2`, `FI_2020_b1_2015_03_e2`, `FI_2021_b1_2015_03_e2`* |
| `FI_2021` | `FI_2019_a1`, `FI_2019_a1_2015_03_e2`, `FI_2020_b1_2015_03_e2`, `FI_2021_b1_2015_03_e2`, `FI_2022_b1_2015_03_e2`* |
| `FI_2022` | `FI_2020_b1_2015_03_e2`, `FI_2021_b1_2015_03_e2`, `FI_2022_b1_2015_03_e2`* |
| `FI_2023` | `FI_2022_b1_2015_03_e2`, `FI_2024_b1_2015_03_e2`* |
| `FI_2024` | `FI_2022_b1_2015_03_e2`, `FI_2024_b1_2015_03_e2`* |
| `FI_2025` | `FI_2024_b1_2015_03_e2`* |
| `FI_2026` | `FI_2024_b1_2015_03_e2`* |

So EUROMOD's best match is the dataset whose income year is the system's year. If there is none, it is the latest one before it: `FI_2022` → `FI_2022_b1`, since there is no dataset collected in 2023; `FI_2024`–`FI_2026` → `FI_2024_b1`.

The new pipeline of regression 11 uses `FI_2022_b1_2015_03_e2` with system `FI_2021` (`00A_master_conditions_FI.do`: `file_input`, `policy_year`). This is the user's decision of 28 September 2026, because the 2024 dataset is not yet complete.

---

## 5. The donor run

### Why every year is run on the same dataset

`TaxDonorDataParser.constructAggregateTaxDonorPopulationCSVfile` combines the yearly files **column by column, by row position**, not by id. It reads the variables that do not depend on the policy from the first file only, and the policy-dependent ones from each file. So row *i* must be the same person in every file. The same method checks this from the number of rows and stops the run:

```
ERROR - the EUROMOD policy scenario textfile <name>.txt has N rows, which is not the same number as at least one other EUROMOD .txt file!  All files must have the same number of rows (each row corresponds to a different person / agent)!
```

EUROMOD's own practice is the opposite: each policy year is run on its own best-match dataset, so the number of rows varies. SimPaths' donor structure needs a fixed population, so that the effect of a policy change is not mixed with a change in the population.

### The run

The script `tools/euromod_donor_run_FI.R` makes the donor set. Its configuration section at the top sets:
- the dataset, `DATASET` (default `FI_2022_b1_2015_03_e2`);
- the years, `YEARS` (default 2011–2025);
- the input file, `INPUT_FILE` (default the dataset's full-year copy, `<em_models>/Input/<DATASET>_fy.txt`; `NA` = EUROMOD's own dataset);
- `OVERWRITE` (default `FALSE`: the script stops if the output folder already has a file for a year);
- the paths, from the environment variables (section 2).

The script first checks that the model has the systems, and stops if one is missing. It lists the years for which the dataset is not defined as a pair, and runs them all the same (section 4). It then runs the years, checks the number of rows and the columns of every file in the output folder, and prints the next steps in SimPaths. Its core:

```r
DATASET <- "FI_training_data"                # or "FI_2022_b1_2015_03_e2" for the real run
OUT     <- file.path(Sys.getenv("SIMPATHSFI_EUROMOD_OUT"), paste0("output_", DATASET))
dir.create(OUT, showWarnings = FALSE)

data <- fi$load_data(DATASET)                # the same dataset for every year

for (v in 2011:2024) {
  fi$systems[paste0("FI_", v)]$run(data, DATASET, outputpath = OUT, verbose = FALSE)
}
```

The output folder is named after the input: `output_<DATASET>` for EUROMOD's own dataset, and `output_<file name without .txt>` for an input file. The real set's folder is therefore `<SIMPATHSFI_EUROMOD_OUT>/output_FI_2022_b1_2015_03_e2_fy/`. This is not cosmetic. The file names come from the system's name (`fi_2011_std.txt`), so two sets run on different datasets cannot be told apart by their files: only the folder name tells which is which. Naming the folder after the input also keeps a new run from overwriting an old one.

The file names come from EUROMOD's standard output function (`Output_Std`) and are in **lower case**: `fi_2011_std.txt` … `fi_2025_std.txt`. `input/FI/EUROMODpolicySchedule.xlsx` is written to match them, as is PL's own schedule. Linux is case-sensitive, so the names must match exactly.

Check:

```r
f <- list.files(OUT, pattern = "^fi_[0-9]{4}_std\\.txt$", full.names = TRUE)
table(sapply(f, function(x) length(readLines(x))))   # a single value
```

---

## 6. Post-processing: missing columns

The output made from the training data lacks `dct` (the country code). It is required also in training mode (`TaxDonorParserTraining.DONOR_STATIC_VARIABLES_TRAINING`). Add it as text, so that the number formats stay as they are:

```bash
cd "$SIMPATHSFI_EUROMOD_OUT/output_FI_training_data"
for f in fi_20{11..24}_std.txt; do
  awk -F'\t' -v OFS='\t' 'NR==1{print $0,"dct"; next} {print $0,4}' "$f" > "tmp_$f" && mv "tmp_$f" "$f"
done
```

`dct = 4` is Finland's EUROMOD country code (`Country.java`).

### Region variable: `drgn1` vs `drgn2`

In EUROMOD's FI donor data, `drgn1` (NUTS1) is 1 for all of mainland Finland, so it has no regional variation. The real division into four NUTS2 regions (FI19, FI1B, FI1C, FI1D) is in `drgn2`. Java takes the variable's name by country, from `Country.getRegionVariableName()`.

| Mode | Region column |
|---|---|
| `-t true` (training) | not read at all; neither is needed |
| without `-t` (real data) | `drgn2` must be there (a missing column is not reported at once; the run fails later); `drgn1` is no longer needed |

> **Name clash:** on the Stata side, `02_create_variables_FI.do` builds a variable called `drgn1` from EU-SILC, which holds the same four NUTS2 regions. So the same name means different things in the donor file and in the model's starting population.

---

## 7. Placing the files

Copy the finished donor files into the repository folder `<path_repo_FI>`. SimPaths reads them from `input/FI/EUROMODoutput/` in the folder where it runs. The files are licensed data and are never committed. **The training set:**

```
<path_repo_FI>/input/FI/EUROMODoutput/training/
```

```bash
DEST="$SIMPATHSFI_REPO/input/FI/EUROMODoutput/training"
mkdir -p "$DEST"
cp "$SIMPATHSFI_EUROMOD_OUT"/output_FI_training_data/fi_20{11..24}_std.txt "$DEST/"
ls "$DEST" | wc -l      # 14
```

The real (licensed) donor set goes one level up, instead of `training/`:

```
<path_repo_FI>/input/FI/EUROMODoutput/
```

`Parameters.getEuromodOutputDirectory()` chooses between the two by the `-t` flag.

**Which files are read** (checked in `SimPathsStart.java` and `Parameters.java` on 1 December 2026, and again on 23 December 2026). The donors are always built from the rows of `input/FI/EUROMODpolicySchedule.xlsx` that have a start year. A row without a start year is left out.
- **Setup without the GUI (`-Setup`):** the schedule is read as it is.
- **The GUI's start window:** the schedule table shows every `.txt` file in the folder, except those ending in `_EMHeader.txt`. Files already in the schedule get their years from it. New files stay empty, and so are left out, unless a year is written for them. The table is saved as the schedule.
- **The option `--rewrite-policy-schedule`:** the schedule is rewritten from every `.txt` file in the folder, and the start year is taken from the file name. Extra files are therefore included, and `TaxDonorDataParser` stops the setup because the numbers of rows differ.

So keep only one dataset's yearly files in the folder.

**The current real donor set (checked 16 December 2026):**
- dataset `FI_2022_b1_2015_03_e2` (EU-SILC, collected 2022, incomes 2021), run on its full-year copy `FI_2022_b1_2015_03_e2_fy`, which `donors_fullyear_FI.do` writes;
- 15 files `fi_2011_std.txt` … `fi_2025_std.txt`, dated 7 December 2026;
- every file has 21 567 lines: the header and 21 566 persons;
- `EUROMODpolicySchedule.xlsx` lists only 2011–2024, so the setup does not include `fi_2025_std.txt` until the schedule has a row for it;
- the version of the code used for the run was not recorded. `donors_fullyear_FI.do` was changed again on 7–8 December 2026, so it has not been checked whether the files were made with the current rules.

The previous set was run on 14 September 2026 on dataset `FI_2021_b1_2015_03_e2` (EU-SILC, collected 2021, incomes 2020): 14 files `fi_2011_std.txt` … `fi_2024_std.txt`, 22 360 persons, output folder `<SIMPATHSFI_EUROMOD_OUT>/output_FI_2021_b1_2015_03_e2/`.

On 1 December 2026, `<path_repo_FI>/input/FI/EUROMODoutput/` also had five older files dated 27 August 2026: `fi_2007_std.txt` – `fi_2009_std.txt`, `FI_2010_std.txt` and `FI_2025_std.txt`. Their numbers of rows differ from the set: 26 482 (2007–2008), 27 010 (2009–2010) and 21 057 (2025). So each was run on its own year's dataset. The schedule does not list them, and the GUI does not include them without a start year. `--rewrite-policy-schedule` would include them, though, so they should be moved out of the folder (section 8). On 16 December 2026, `<SIMPATHSFI_BUILD>/input/FI/EUROMODoutput/` no longer had `fi_2007_std.txt` – `fi_2009_std.txt`; the upper-case `FI_2010_std.txt` and `FI_2025_std.txt` were not checked.

Neither dataset **goes to GitHub**: see README, ["Data access and sharing"](README.md#data-access-and-sharing).

---

## 8. Status and open items

| Item | Status |
|---|---|
| Connector installed and working from R | done |
| EUROMOD model J2.54+ unzipped | done |
| Training donors for 14 years, the same number of rows (7 483) | done |
| Adding the `dct` column | to do after the run |
| `input/FI/EUROMODpolicySchedule.xlsx` matches the file names | done |
| **Real donor set** | done 7 December 2026: the full-year copy of `FI_2022_b1_2015_03_e2`, 15 files (2011–2025), 21 566 persons (section 7) |
| Year 2025 into `EUROMODpolicySchedule.xlsx` | to do: the schedule has only 2011–2024 |
| Setup run | done; simulations start in 2011 |
| Old files run on other datasets in `<path_repo_FI>/input/FI/EUROMODoutput/` (2007–2010, 2025) | to move out of `input/`: `--rewrite-policy-schedule` would include them, and the GUI shows them in the schedule table |

An earlier donor collection on the project's group drive **cannot be used as it is**. The numbers of rows of its 19 files vary by year (25 371 … 27 143), because each policy year was run on its own best-match dataset. The files must be made again on one common dataset.

---

## 9. Housing allowance and social assistance in system FI_2021

*Recorded 15 October 2026.* Source: `em_unemp_vars_FI.py --policies '^(bho|bsa)'` (the user's run of 15 October 2026, model J2.54+; the script is not in the preliminary version). Amounts are monthly unless stated otherwise. The description was made for the labour supply pipeline, that is, for how the benefits change between the hours alternatives.

### General housing allowance (`bho00_fi`)

- **Unit:** the household (`tu_household_fi`). The tenure types `amrtn01` = 1, 2 and 3 are eligible.
- **Accepted housing costs:**
  - tenants: the rent `xhcrt`
  - owners: the maintenance charges `xhcot`, minus normative water (19 € per person) and heating (41 € + 14 € for each further person, a little more in municipality group 4); plus 73 % of the mortgage interest (`xhcmomi`) and normative upkeep of 97 / 117 / 147 / 174 € (1–4 persons) + 53 € for each further person
- **Maximum costs** (1–4 persons, and an extra amount for each further person):
  - `drgn2` = 2: the mean of municipality groups 1 and 2, e.g. for 1 person (520 + 503) / 2 ≈ 512 €
  - others: the mean of groups 3 and 4, e.g. for 1 person (399 + 352) / 2 ≈ 376 €
  - owners have partial caps: 30 % and 70 % of the maximum costs (functions 18–20)
- **Income** (`il_bho00`) is gross income:
  - earnings `ils_earns`
  - `kfb`, `ypp`, `ypr`, `ypt`
  - pensions `poa00`, `pdi00`, `psu`
  - the simulated unemployment benefits `bunct_s`, `bunnc_s`, `bunmt_s`, and `bunot`
  - other benefits: `bhl`, `bma`/`bma_s`, `bfapl_s`, `bpa_s`, `bcc_s`, `pmmtu_s`
- **Earned income deduction** per person: min(`yem` + `yse`, 300 €).
- **Basic deductible** = 0.42 × (income − earned income deduction − 606 − 100 × adults − 224 × children), at least 0. If the result is 10 € or less, the basic deductible is 0.
- **Allowance** = 0.80 × (accepted costs − basic deductible). It is paid if it is over 15 € and the household does not receive the pensioners' housing allowance.
- **Marginal effect:** each euro of earnings above 300 € lowers the allowance by 0.8 × 0.42 = 0.336 €. Each euro of unemployment benefit lowers it by the same 0.336 €, from the first euro.

### Pensioners' housing allowance (`bhope_fi`)

- **Who:** a person who has an old-age or disability pension and `liwmy` = 0, or who receives a survivor's pension (`psu`) or `pmmtu_s`.
- **Allowance:** 85 % of (housing costs − 618.73 €/year).
- **Income reduction:** the part of income above a limit is deducted at 41.3 %. The limit is e.g. 9 334 €/year for a person living alone.
- **Income** as in the general housing allowance, but the study grant `bed00_s` is included too.

### Basic social assistance (`bsa00_fi`)

- **Unit:** the family (`tu_family18_fi`).
- **Basic amount:** 504.06 € × a factor:
  - living alone 1.00; single parent 1.14
  - other adult 0.85; person aged 18 or over living with their parents 0.73
  - children aged 10–17 0.70, under 10 0.63
  - the second child's share is reduced by 5 %, the third and later children's by 10 %
- **Housing costs** `xhc`, capped by household size and region:
  - `drgn2` = 2: 669 / 812 / 935 / 1 027 € + 118 € for each further person
  - others: 498 / 613 / 712 / 788 € + 98 €
- **Income** (`il_bsa00`) is net income:
  - taxable earned and capital income (`il_tinnaty`, `il_tiniyty`; this includes taxable benefits such as unemployment benefits) minus taxes and social insurance contributions
  - plus `bho00_s`, `bhope_s`, child benefit `bch_s`, `yiynt`, `bedot`, `bfaot`, and the observed `bsaot` and `bhoot` from the input data
- **Protected part:** 20 % of net earnings, at most 150 € per person. However, *all* taxes and contributions are deducted from work income (`il_tinnatywk`). So for people who also have other income, the protected part is a little smaller than the law's.
- **Assistance** = max(0, basic amount + housing costs + protected part + children's excess income − net income).
- **Marginal effect:** each euro of net income lowers the assistance by 1 €. For earnings the effect is about 0.80 €, given the protected part (at most 150 €).
- **Open question:** the constant `$bsa00_BTA_rate` = 0.71 is defined in function 18, but its use (probably a take-up adjustment) does not show in the output. To be checked from the list `bho_bsa_vars_off.csv`.

### What this means for the labour supply models L1–L7

- **Extra work raises the disposable income of a person on social assistance only a little.** When hours rise from 0 to 17, about 80 % of the net earnings is lost in lower social assistance. A fall in the housing allowance is made up in social assistance, because the housing allowance counts as income there.
- **Unemployment benefit partly replaces the other benefits.** At 0 hours, each euro of unemployment benefit lowers the housing allowance by 0.336 € and social assistance by its full net amount.
- **The adjusted unemployment allowance goes into both benefits,** because both are computed from the simulated `bun*_s` variables in the same run.
- **Housing costs come from the input data** (`xhc`, `xhcrt`, `xhcot`, `xhcmomi`) and are the same in every hours alternative.
