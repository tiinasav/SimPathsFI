# Changes to the code

This document records every change made to the SimPathsFI repository, with its date. The newest change comes first.

This public fork started on 23 December 2026. The entries 1–1056 on the earlier development work (4 June – 23 December 2026) are in the private archive `tiinasav/SimPathsFIPrivate`. References in code comments and documents to entries numbered 1056 or lower point there. A summary for researchers of what SimPathsFI changed in SimPathsEU, and why, is in [CHANGES_FI_EU.md](CHANGES_FI_EU.md).

---

## 2026-12-23 (1076)

**README: the greeting at the end of the top notice is now "Happy holidays!" (user request 2026-12-23).**

- The greeting is no longer tied to one religion. The notice's first line now ends "… The update work continues in January 2027. Happy holidays!"

---

## 2026-12-23 (1075)

**README: a Christmas greeting at the end of the notice at the top (user request 2026-12-23).**

- The notice's first line now ends "… The update work continues in January 2027. Merry Christmas!"

---

## 2026-12-23 (1074)

**README and `CLAUDE.md`: the fork's branches as SimPathsEU's forking instructions leave them (user's question 2026-12-23).**

- SimPathsEU's README asks a fork to copy all branches ("Untick the `Copy only the main branch` box"), and step 3 of `FORK_MIGRATION.md` does so. The fork therefore also has SimPathsEU's other branches, such as `IT-initial-version` and `mainEU_archive`.
  - README's table of branches has a row for them, and `CLAUDE.md` says that they stay SimPathsEU's: never commit to them or delete them.
  - README's row for `main` and `develop` also says what they become after the January 2027 merge (entry 1069).
- SimPathsEU's README also asks forks to sync with SimPathsEU from time to time. README and `CLAUDE.md` now say that GitHub's "Sync fork" is not used on a branch that holds FI's work: `fi-preliminary`, and after the January merge also `develop` and `main`. It would merge SimPathsEU's changes without review, and its "Discard commits" choice would delete FI's commits. Until January, `main` and `develop` may be synced.
- README still said that a new branch's name starts with its founder's first name, a rule that entry 1068 removed from `CLAUDE.md`. The sentence now gives the rule of entry 1068: short, clear names and titles, and the founder in the first commit message.

---

## 2026-12-23 (1073)

**Shortening `CLAUDE.md`'s section "Read-Only-Save Workaround" waits for January (user decision 2026-12-23).**

- The task was added to the list of tasks after publication in `FORK_MIGRATION.md`. The rules and the code examples stay; the long descriptions of past incidents are shortened.

---

## 2026-12-23 (1072)

**The change log is now in English (user decision 2026-12-23).**

- The introduction and the entries 1057–1071 were translated from Finnish. The working language of the project is English (`CLAUDE.md`, "Working Language and Style"; entry 1068).
- Entry 1057 now gives the right number of FI's new files in the first commit: 183. The Finnish entry said 199, but the commit had 200 before the files of entries 1062 and 1071 were left out of it.
- `CHANGES_FI_EU.md` now says that only the archive's earlier entries are in Finnish.
- The other Finnish documents are translated in January 2027: `FORK_MIGRATION.md`, `TODO.md`, `INPUT_PROCESSING.md`, `SIMPATHSEU_MODEL_GENERAL.md` and the labour supply README. The task was added to the list of tasks after publication in `FORK_MIGRATION.md`.

---

## 2026-12-23 (1071)

**`input/FI/VERSIONS.md` is left out of the preliminary version (user decision 2026-12-23).**

- The register's history points to commits, branches and log entries 1–1056 of the private archive, which are not in the fork. The register starts again in the fork at the first handover in January 2027, after the regressions are re-estimated. The old register stays in the archive.
- The file is not in the fork's history either: it was removed from every commit before the push, as were the scripts of entry 1062.
- Updated mentions:
  - `CHANGES_FI_EU.md`: instead of the link, it says that the register is in the archive for now and starts again in this repository in January 2027. The sentence "Every change … is in CHANGES_TO_CODE.md" now says that the log starts on 23 December 2026 and that earlier entries are in the archive.
  - `CLAUDE.md`: the row in the documentation table and the start of the section "Deployed Input Excels".
  - `FORK_MIGRATION.md`: the description of the preliminary fork and the list of tasks after publication.
  - `TODO.md`: two mentions.
- No script reads the file.

---

## 2026-12-23 (1070)

**README: the notice at the top also says "Under construction" (user's question 2026-12-23).**

- The notice box under the title now starts "**Under construction: this is a preliminary version. The update work continues in January 2027.**" The Finnish line reads "*Keskeneräinen, alustava versio. Päivitystyö jatkuu tammikuussa 2027.*"

---

## 2026-12-23 (1069)

**Development branch and open branches: rules in `CLAUDE.md` (user decision 2026-12-23).**

- Development branch: from the January 2027 merge on, `develop` is FI's development branch. Development work is pushed there, and finished work is moved from `develop` to `main`. Until then FI's work is on `fi-preliminary`. Upstream and the branch list of `CLAUDE.md` use the same name, and the January plan merges `fi-preliminary` into `develop`.
- Open branches: at the start of a new conversation, and whenever branches matter for the task (before a merge, a push or a deletion), Claude lists the open branches that lack the latest work on the development branch. `main`, `develop` and the branches copied from upstream are left out. For each branch Claude gives its founder and the commits the development branch lacks, and asks the user what to do with it.
- Section "Git Workflow Notes": a branch is deleted once it is contained in `develop` or `main` (before January, in `fi-preliminary`).
- `FORK_MIGRATION.md`: the same development-branch model in the January plan.
- Before this, `CLAUDE.md` had no rule to ask about open branches at the start of a new conversation.

---

## 2026-12-23 (1068)

**`CLAUDE.md`: working language and style in a section of their own; shorter branch rules (user decisions 2026-12-23).**

- The section "Labour supply terminology" was removed. A new section "Working Language and Style", placed before "Documentation Structure", replaces it: the working language of the project is English, and sentences should suit a scientific project but be clear and simple.
- The section "Branch names show their founder" is now "Branches and commits":
  - The rule that the name of a branch you create starts with its founder's first name was removed. Branches are usually the branches of Claude Code sessions (`claude/<words>-<id>`), whose names are not chosen.
  - The founder is written in the branch's first commit message (`Branch founder: Tiina Sävilammi`), as before.
  - New rule: short, clear names and titles for branches and commits.
- The example name `jussi/feature-education-validation` in step 7 of `FORK_MIGRATION.md` stayed: it is the plan for one branch made by hand, not a general rule.

---

## 2026-12-23 (1067)

**`CLAUDE.md`: a redundant sentence removed from the section "Labour supply terminology" (user request 2026-12-23).**

- The sentence forbade one Finnish word for the labour supply samples. The next sentence, which named the samples, already covered it.

---

## 2026-12-23 (1066)

**`CLAUDE.md`: the section "Known build issue" shortened (user request 2026-12-23).**

- The issue concerns only a copy on a GVFS/SMB network share, so most users need to know little about it. The section now gives the symptom, the cause in one sentence and what to do: build from a copy whose path has no colon, or skip test compilation (`-Dmaven.test.skip=true`). `pom.xml` is not changed.
- The long description of the cause is in the private archive's `CLAUDE.md`.
- The section title stayed the same, so the reference to it in "Environment Topology" still works.

---

## 2026-12-23 (1065)

**`CLAUDE.md`: the GUI run added to "Build and Run" (user request 2026-12-23).**

- New command `java -jar singlerun.jar -c FI -s 2021 -g true` after the setup commands.
- The comment says that the GUI run does not use `-Setup`: with it, the program only builds the input database and exits before the GUI opens (`SimPathsStart.main`: `setupOnly` → "Setup complete, exiting.").
- The comment also says that the GUI run uses the database, country and start year of the last setup (`input/DatabaseCountryYear.xlsx`), so the setup is run first.

---

## 2026-12-23 (1064)

**Two Java comments back to upstream's wording, and a neutral description of the Linux server in `CLAUDE.md` (user decisions 2026-12-23).**

- `Person.java` (line 1359) and `SimPathsModel.java` (line 503): `// Documentation: diagram "SimPathsFI education module - MR2"` is now `"SimPathsEU education module - MR2"`, as upstream has it. The diagram is in upstream's documentation, and the private repository's rename had changed its name (see 1063). Only comments changed.
- `CLAUDE.md`, section "Environment Topology": the sentence "GitHub sync is not permitted on the Linux server for security reasons" is now "The Linux server has no GitHub access". The old sentence described the employer's security policy. The words "the security constraint" later in the section are now "it keeps the licensed data out of git".
- Only Jussi's first name appears in the fork (user decision: the first name may appear, the surname may not).
- **Check:** the Maven build and the tests pass.

---

## 2026-12-23 (1063)

**Checks before publication: a side effect of the rename reverted in `01_key_function_income_thresholds_from_EUROMOD_2018.do`.**

- The script's fallback path was still `/Users/pineapple/IdeaProjects/SimPathsFI_APR`. The private repository's rename SimPathsEU → SimPathsFI had changed an upstream researcher's machine path. The line is now upstream's (`SimPathsEU_APR`). By `FORK_MIGRATION.md`, side effects of the rename are not brought into the fork.
- The same side effect is in two Java comments, in `Person.java` and `SimPathsModel.java`: `// Documentation: diagram "SimPathsFI education module - MR2"` (upstream: `SimPathsEU`). They were not changed here, because Java is not touched without the user's permission. Entry 1064 changed them.
- Other checks, with no changes:
  - The author of the fork's commits is `Claude <noreply@anthropic.com>`. The commit messages hold no internal names or paths.
  - The tracked files hold no THL server names, user name, internal folders or email addresses. The only machine paths are upstream's own, in PL files.
  - There is no licensed data: `input/FI/` has no EUROMOD or starting population files. The data files FI added are public StatFin, Eurostat and ETK extracts in `input_processing/source_data_external/`. The files over 2 MB are upstream's PL training data.

---

## 2026-12-23 (1062)

**16 diagnostic and helper scripts left out of the preliminary version (user decision 2026-12-23: "16").**

- Left out:
  - in `input_processing/`: `check_audit_fixes_FI.do`, `diag_activity_sources_FI.do`, `diag_donor_disability_FI.do` and `diag_partner_conflict_FI.do`;
  - `diag_retirement_2018_FI.do` (data construction) and `diag_08_ot_test_FI.do` (regressions);
  - from labour supply: `test_id_match_euromod_panel_FI.do`, `em_unemp_vars_FI.py`, `em_var_readers_FI.py` and five diagnostics in `diagnostics/` that are run by hand;
  - `tools/euromod_donor_compare_FI.R` and `tools/simpaths_run_diagnostics.R`.
- The six diagnostics that the labour supply master runs, and whose results the 11B report shows, stay.
- The files are in the private archive, not in the fork's history: they were left out of the first commit before the push. They are reviewed in January, and the ones needed are brought from the archive. `FORK_MIGRATION.md` lists them with a proposal for each, in the section on the work after publication.
- No script in the fork stops because they are missing:
  - the master runs the id test only if its file exists (entry 1060);
  - 11B shows a note where a result is missing.
- Their mentions in the documents now say "not in the preliminary version" (in Finnish documents "ei alustavassa versiossa"): README (also the notice at the top), `CHANGES_FI_EU.md`, `EUROMOD_FI.md`, `CLAUDE.md`, `TODO.md`, the labour supply README and a comment in `.gitignore`. Code comments were not changed.
- In `TODO.md`'s table of R tools, the same note was also added to the rows of the `analysis/` folder. The folder had already stayed in the archive.
- **Check:** the links in the documents work. The mentions without a note are in the change log, in the plans of `FORK_MIGRATION.md` and in code comments.

---

## 2026-12-23 (1061)

**00A is now a template, `00A_master_conditions_FI_template.do`. Everyone runs their own copy of it, which holds their own paths (user decision 2026-12-23).**

- The repository has `input_processing/00A_master_conditions_FI_template.do`. A new part at its start, YOUR OWN PATHS, holds six path globals with example values (`/path/to/…`).
- The user copies the template to `00A_master_conditions_FI.do` and writes their own paths into the copy. `_template` is removed from the copy's name before it is run. The copy is in `.gitignore`.
  - The instructions are in the template's header, in README's section "Your own paths", in section 2 of `EUROMOD_FI.md` and in `INPUT_PROCESSING.md`.
  - The copy is not updated when the template changes. After a `git pull`, the copy is made again.
- Paths are no longer read from the file `simpathsfi_paths_FI.do` in Stata's PERSONAL folder (entry 1056 of the private archive). Its template `simpathsfi_paths_FI_TEMPLATE.do` was removed.
- 00A stops if:
  - `path_repo_FI` does not lead to the repository;
  - there is no own copy, that is, the template itself was run;
  - `dir_ind` is empty or still the example value.
- `eusilcpanel_loop.do` and `process_total_population_csv.do` now take their paths from 00A's globals, so the copy of 00A is run first in the same session. They and `01B_fix_pl031_gap_FI.do` stop if a path is missing or still the example value.
- Comments were updated in the scripts 00C and 00D.
- Documentation: README, `EUROMOD_FI.md`, `INPUT_PROCESSING.md`, `CLAUDE.md` and `FORK_MIGRATION.md`. Where a document gives 00A's path in the repository, the path is now the template's (README, `CHANGES_FI_EU.md` twice, the labour supply README and `source_data_external/partnership/README.md`). The bare name `00A_master_conditions_FI.do` stayed, since the own copy has that name. Added to the January steps:
  - the private repository's 00A left in the Linux network folder is replaced with a copy of the template;
  - the copy is added to the `/XF` list of `sync_to_linux.bat`.
- **Check:** `git check-ignore` leaves the copy out and takes the template in. No tracked file matches the rules. The links in the documents work. Not run in Stata.

---

## 2026-12-23 (1060)

**`FI master-elast.do`: the id test is run only if its file exists (user request 2026-12-23).**

- The master ran `test_id_match_euromod_panel_FI.do` with a plain `do`, so the labour supply run stopped if the file was missing. Now the test can be left out of the fork's minimal version.
- Only a missing file is skipped (`capture confirm file`). `capture noisily` would also have swallowed the test's own stop.
  - The test stops the run (`exit 459`) if health would be merged from the wrong panel wave. This still works.
- If the file is missing, the master prints a warning. Then one must check by hand that 00A's `file_input` and `ls_health_panel_year` belong together.
- Not run in Stata. The structure `if _rc == 0 command` / `else command` is the same as elsewhere in the pipeline.

---

## 2026-12-23 (1059)

**`.gitignore`: the pipeline's output folders and FI's donor population kept out of commits (user request 2026-12-23).**

- FI's Stata pipeline writes its output inside the repository: the folders `input_processing/data/`, `input_processing/log/`, `input_processing/graphs/` and `input_processing/regression_estimates/FI/FI/`, and the reports `input_processing/*.html` and `input_processing/flag_descriptives.xlsx`.
  - Some of these folders hold person-level EU-SILC or EUROMOD data, for example `FI_pooled_ipop.dta`, `diag_flat_income_persons.dta` and the folder `data/euromod_ls`.
  - No rule kept them out of a commit if the pipeline was run in a git clone. Now they are in `.gitignore`.
- Also added:
  - `reports/`, where `tools/simpaths_run_diagnostics.R` (not in the preliminary version) writes its reports;
  - `input/tax_donor_population_FI.csv`, which the setup run writes from the EUROMOD donor files. Upstream already leaves out the same files of the other countries.
- The alignment targets `input/FI/alignment_targets_*.xlsx`, written by the scripts in `input/FI/DoFilesTargets/`, are not in the rules. They are input files in use.
- **Check:**
  - `git check-ignore` with example paths: the rules match every output folder, but no script and no input file in `input/FI/`.
  - No tracked file matches the rules: `git ls-files -ci --exclude-standard` is empty.

---

## 2026-12-23 (1058)

**`EUROMOD_FI.md` in English and checked. Paths are written the same way in all documents (user request 2026-12-23).**

- **`EUROMOD_FI.md` was translated into English.** The section numbers 1–9 and the numbers of the pitfalls in section 2 stayed, because script comments refer to them. The check corrected:
  - `TaxDonorDataParser.java:510` was replaced with the method name `constructAggregateTaxDonorPopulationCSVfile`, because the line number was out of date (the check is now on line 516). The error message is now given in full;
  - `tools/euromod_donor_run_FI.R`: the output folder is named after the input file (the right set is `output_FI_2022_b1_2015_03_e2_fy`), not after the dataset. The script does not stop on system–dataset pairs: it lists the years without a pair and runs them anyway. It stops if a system is missing from the model or a year's file is already in the folder (`OVERWRITE`);
  - references to log entries 937–943 of the private archive were removed;
  - machine paths (`/home/<user>/…`, `~/EUROMOD/malli`, reticulate's miniconda path), the name of the group drive's folder, the build mirror's path and a run identifier were removed. The folders are now given as the names of settings;
  - the `.Rprofile` tip reads Python's path from the environment variable `SIMPATHSFI_PYTHON`;
  - the reference to `CLAUDE.md`'s "Data access" was replaced with README's section "Data access and sharing".
  - Confirmed correct from the source code of `euromod` 0.2.11: pitfalls 2–4, the EM3 conversion's error list, which the connector does not read, and the target of the DLL files, .NET Standard 2.0 (the package is also published for Linux). Confirmed correct from the Java code: the donor files are joined by row position, `dct` in training mode, FI's `drgn2`, `getEuromodOutputDirectory`, and how the schedule is read with `-Setup`, in the GUI and with `--rewrite-policy-schedule`. Also checked: the schedule's years 2011–2024, 00A's `file_input`, `policy_year` and `don_fy_suffix`, and the readers of the environment variables.
  - The EUROMOD model's own details (systems, datasets and the parameters of section 9) could not be checked without the model. They stay as dated observations.
  - Added: on Linux `pythonnet` uses Mono unless `PYTHONNET_RUNTIME=coreclr` is set; the latest version on PyPI in December 2026 is 0.5.1.
- **Paths in documents:**
  - README's section "Your own paths" is now the only list of path settings. Its table gives the folder, the Stata global, the environment variable and the readers.
  - The section also gives the notation: a path inside the repository is written from the repository root (`input/FI/EUROMODoutput/`), a folder outside it as the setting's name in angle brackets (`<path_eusilc_csv_FI>/<country>/<year>/`, `<SIMPATHSFI_EUROMOD_OUT>/output_<dataset>/`), and code examples in their own language's syntax.
  - README's Data sources table (`$SIMPATHSFI_…` → `<SIMPATHSFI_…>`, the group drive's folder name removed), `INPUT_PROCESSING.md` and the comment in the paths template `simpathsfi_paths_FI_TEMPLATE.do` follow it.
  - A rule "Paths in documentation" was added to `CLAUDE.md`, and one example path was replaced with a description in words.

---

## 2026-12-23 (1057)

**Preliminary public fork: FI's work on SimPathsEU's base `e36727f`, on the branch `fi-preliminary` (user decision 2026-12-23).** The update work continues in January 2027, when the branch is merged with SimPathsEU's latest code (`FORK_MIGRATION.md`).

- **Content:** the private archive's state `31ed117` (entry 1056), placed on SimPathsEU's commit `e36727f`. This is the same base that FI's work started from on 4 June 2026.
  - FI's own new files (183).
  - FI's real changes to upstream's files (30): `.github/workflows/SimPathsBuild.yml`, `.gitignore`, `CLAUDE.md`, `README.md`, the variable codebook, `input/DatabaseCountryYear.xlsx`, `input/system_bu_names.xlsx`, `input_processing/01_key_function_income_thresholds_from_EUROMOD_2018.do` and 22 Java files (FI's country-specific changes, see `CHANGES_FI_EU.md`).
  - The 16 scripts of entry 1062 and `input/FI/VERSIONS.md` (entry 1071) were left out of this commit before the push.
- **Not brought in (user decisions 2026-12-23):**
  - the earlier `CHANGES_TO_CODE.md`, `input_processing/labour_supply/arkisto/`, the manuscript's supplementary tables `documentation/manuscript/` and their build script `tools/build_ls_supplementary_tables.py`;
  - from `input_processing/data_preprocessing/`: GESIS's 80 yearly scripts (`yearly_files/`), GESIS's original `eusilcpanel_2020.ado`, the one-off helper `tmp_edit_dofiles.py` and the ready population file `totalpopulation_2006_2024.dta`. `eusilcpanel_loop.do` does not need them: it reads the CSV files directly, and `process_total_population_csv.do` makes the population file from Eurostat's TSV in the repository;
  - UK SimPaths' parameter files in `input_processing/regression_estimates/FI/reference_GB/`. Models 12–14 are in. Without these files, the reports 12B and 13B skip the FI–UK comparison chart and say so;
  - FI's working documentation in `documentation/` (104 files: `REGRESSIOTARKISTUS_FI.md`, `TERVEYSMALLIT_FI.md` and figures) and the tools that make the figures, `tools/figures/` (12). Upstream's own four files stayed in `documentation/`. FI's row stayed on the variable codebook's sheet `Country Specific Vars`;
  - all of `analysis/` (22 files: the R package SimPathsR and the StatFin 115c report). SimPathsEU has no `analysis/` folder.
- **Not brought in, because they are other countries' files:** the copies of PL's labour supply scripts in `input_processing/labour_supply/do-files/` and `input_processing/data_construction/FI/07_version_comparison_PL.do`. A note at the top of `input_processing/labour_supply/README.md` says where PL's originals are.
- **Kept as upstream's versions:**
  - 17 files that the renaming of FI's folders changed only as a side effect: EL's, HU's and IT's `01_employment_shares_initpopdata.do`, PL's `DoFilesTargets` scripts (7), `90_cleaning_excel_inputs.do`, `93_generate_lag_structure_full.do`, PL's two master scripts, the two PL masters of the validation, and the integration test `RunSimPathsIntegrationTest.java`;
  - `pom.xml`, without THL's internal Maven repository (the build works without it);
  - 34 files that differed from the base only in their line endings.
- **Related changes:** the globals `path_eusilc_dta_FI` and `path_gesis_logs_FI`, which only GESIS's yearly scripts used, were removed from the paths template. 00A's register of globals, `INPUT_PROCESSING.md`, README's Data sources table, `EUROMOD_FI.md` and the header of `wb_coef_section_FI.do` were updated to match. In `INPUT_PROCESSING.md`, an out-of-date directory tree and a mention of hard-coded paths in the population script were also corrected. README's links to the regression review, to the `analysis/` folder and to StatFin 115c were removed, and README's notice at the top says that these are in the private archive. A figure and a mention of its generator were removed from the labour supply README.
- **README:** a notice at the top about the preliminary version (the update work continues in January 2027). The section "GitHub workflow" describes the fork's branches. The "Subpages" table says that the log's earlier entries are in the archive.
- **CLAUDE.md:** the fork's branches (`fi-preliminary` as the default branch, `main` and `develop` as SimPathsEU's own until January). Branches with private history are never pushed to this repository. Also where log entries 1–1056 are.
- **Checks:**
  - `mvn -B clean package` with tests: BUILD SUCCESS, 26 tests, 0 errors (OpenJDK 21, target Java 19).
  - The branch holds no user name, server paths, THL server names or secrets.
  - The data files are public statistics (StatFin, Eurostat, ETK) or the model's aggregate input files (`input/FI/*.xlsx`). There is no EU-SILC or EUROMOD microdata, and no FI training data.
