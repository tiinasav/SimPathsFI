# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

**SimPathsFI** is a Finnish adaptation of [SimPathsEU](https://github.com/simpaths/SimPathsEU), a JAS-mine-based dynamic microsimulation model that projects individual and household life course events (career, family, health, finances). The original SimPathsEU covers four EU countries (EL, IT, HU, PL). This project — started 4 June 2026 — adapts SimPaths for Finland (FI).

The longer-term research goal is to study the effects of taxation and social benefits on population health. To support this, we plan to integrate an expanded health module into SimPathsFI, modelled after the health module in the UK version of SimPaths ([SimPathsUK](https://github.com/centreformicrosimulation/SimPaths)). This would allow simulation of health trajectories alongside economic life course events, enabling analysis of how fiscal policy affects health outcomes.

**SimPathsEU and SimPathsUK are two separate repositories, and they number their regression scripts differently.** SimPathsUK is the one carrying the health-module estimation scripts (`11_reg_financial_distress.do`, `12_reg_health_mental.do`, `13_reg_health_wellbeing.do`); SimPathsEU is this project's own upstream. Note that "regression 11" means labour supply in SimPathsEU but financial distress in SimPathsUK — always state which repository is meant when referring to a script by number.

- **Tax and benefit system** — EUROMOD's FI policy system replaces the original country-specific policies
- **Population structure and starting population** — Finnish EU-SILC microdata replaces the original input data
- **Behavioural parameters** — labour supply, fertility, mortality, and health transition parameters estimated from Finnish data

The adaptation requires adding a `Country.FI` enumeration, integrating Finnish EUROMOD donor data, providing a Finnish EU-SILC starting population, and replacing country-specific regression parameters.

**Data access**: Input data (Finnish EU-SILC, EUROMOD FI output) is not freely shareable due to Eurostat and EUROMOD licence restrictions. Training data is for development only; FI's training data will later be shareable with the repository. To obtain the real data, consult Eurostat. See README.md, "Data access and sharing".

**EUROMOD FI status**: EUROMOD's Finland policy system has been obtained, and the yearly donor output files (`FI_yyyy_std.txt`, one per policy/system year) have been saved on our own secure Linux server. These still need to be placed under `input/FI/EUROMODoutput/` and registered via `EUROMODpolicySchedule.xlsx` (see `SimPathsStart.java`'s database-setup flow) before the FI input database can be built.

## Build and Run

Requires **Java 19** and **Maven**.

```bash
# Build both JARs (output: singlerun.jar, multirun.jar in project root)
mvn clean package

# Run setup phase (creates input population database, no simulation)
# FI target (once Country.FI is implemented):
java -jar singlerun.jar -c FI -s 2021 -g false -Setup
# Original example (IT):
java -jar singlerun.jar -c IT -s 2017 -g false -Setup

# Run one simulation in the GUI (needs a display). No -Setup here: with -Setup the
# program only builds the input database and exits before the GUI opens. The GUI run
# uses the database and the country and start year of the last setup
# (input/DatabaseCountryYear.xlsx), so run the setup first.
java -jar singlerun.jar -c FI -s 2021 -g true

# Run multi-run simulation
java -jar multirun.jar -r 100 -p 50000 -n 20 -s 2017 -e 2020 -g false -f

# Run tests
mvn test

# Run a single test class
mvn test -Dtest=SimPathsStartTest
```

CLI help: `java -jar singlerun.jar -h` or `java -jar multirun.jar -h`

### Key CLI flags

- `-c <CC>` country code — original: `EL`, `IT`, `HU`, `PL`; this project adds `FI`; `-s` start year; `-e` end year; `-p` population size; `-g true|false` show GUI.
- `-t true|false` (`--training`) — use the training-data subset under `input/<CC>/InitialPopulations/training/` and `EUROMODoutput/training/` (uses `TaxDonorParserTraining`). On `multirun.jar` this **overrides** `parameter_args.trainingFlag` from the YAML config.
- `singlerun.jar -Setup` — setup phase only (build the H2 input DB, no simulation). Multi-run equivalent is `-DBSetup`.
- `multirun.jar -r <seed>` random seed, `-n <N>` max runs, `-f` output to file, `-config <file.yml>` custom config (default `config/default.yml`).
- **Training auto-detect**: if `-t` is omitted and `input/<CC>/InitialPopulations/*.csv` is empty, `Parameters.trainingFlag` is flipped to `true` automatically and a notice is printed to stdout (`SimPathsStart.java:363-368, 520-525`). To diagnose which mode is active at runtime, look for either `Training-data flag set explicitly via CLI: -t ...` or `auto-switching to training data` in the console output.

### Known build issue: `mvn clean package` on a GVFS/SMB-mounted checkout

A real run on a checkout living under a GVFS-mounted SMB share (`~/.gvfs/smb-share:domain=...,server=...,share=...`) fails at the `maven-compiler-plugin:testCompile` step with dozens of `cannot find symbol` / `package ... does not exist` errors, naming essentially every class the test sources import (`Person`, `SimPathsModel`, `Innovations`, `BenefitUnit`, `EducationLevel`, `Parameters`, `ManagerRegressions`, `RegressionName`, and the `simpaths.model`/`simpaths.model.enums` packages themselves) — even though the immediately preceding `compile` goal reports `Compiling 200 source files to .../target/classes` with **no errors**. The failure is **100% deterministic**: the exact same 21 errors reproduce identically across repeated runs, including with `-DskipTests` (which does not help - see below).

This is not a source-code defect (verified: every failing symbol/package genuinely exists at the expected path, and the failing test files' imports are correct) and not a repeat of the separate "invalid target release: 19" issue (a JDK-version mismatch, see the Java 19 requirement above, which produces a different, single, early error).

**Confirmed root cause: a literal colon in the GVFS mount's own directory name collides with the Unix classpath separator.** GNOME's `gvfsd-smb` names the mounted directory itself `smb-share:domain=DOMAIN,server=...,share=...,user=...` — note the colon right after `smb-share`. `compile` never needs to read back `target/classes`, so it's unaffected. But `testCompile` does: `maven-compiler-plugin` builds the test classpath by joining `target/classes`'s full absolute path together with every dependency jar's path into one `File.pathSeparator`-joined (`:` on Linux) string, then passes it as `javac`'s `-classpath` argument (this happens identically whether compilation is forked or in-process - the underlying `plexus-compiler-javac`/`javac` classpath parser always treats `-classpath`'s value as a `:`-joined list, splitting on every colon it finds). Since the real path to `target/classes` itself *contains* a colon, javac's parser splits it into two bogus fragments right there, and neither resolves to the real directory - so every class the main sources just produced becomes unresolvable to the test compiler, while dependency jars from the (colon-free) local `~/.m2` cache still resolve fine, which is exactly the pattern observed (JUnit/Mockito imports are never the ones reported missing). This also explains the 100% reproducibility - it is a structural string-parsing collision, not a timing race.

- **`-DskipTests` does NOT help.** It skips *running* tests (the `test` phase) but still runs `test-compile` - which is exactly the step that fails. A real run confirmed this: `mvn clean package -DskipTests` still logged `Compiling 5 source files to .../target/test-classes` and hit the identical 21 errors.
- **Immediate unblock**: skip test *compilation* itself with `-Dmaven.test.skip=true` (this is honored by `maven-compiler-plugin`'s `testCompile` goal directly, so the goal never runs and the colon-corrupted classpath is never built):
  ```bash
  mvn clean package -Dmaven.test.skip=true
  ```
- **Durable fix**: build from any path that does not contain a colon - i.e. not the GVFS auto-mounted path. A plain local `git clone` into an ordinary local home directory works; run `mvn clean package` there (tests included, no need for `-Dmaven.test.skip`). Editing source on the GVFS-mounted checkout is still fine; only the directory the Maven build actually runs *in* (specifically, wherever `target/` ends up) needs to be colon-free.
- Do **not** try to fix this by editing `pom.xml` test-compile ordering, forking the compiler, or adding artificial delays between phases - none of those touch the actual cause (a colon inside one classpath entry's own path), and it is an environment characteristic, not a project misconfiguration.

## Architecture

### Entity Hierarchy

**Household → BenefitUnit → Person** (all JPA entities persisted in H2 at `input/input.mv.db`)

- `Person` — individual agent; tracks age, gender, education, employment, health, wages, disability, family links
- `BenefitUnit` — tax/benefit assessment unit; tracks wealth, income, childcare costs, poverty status
- `Household` — container grouping benefit units from the same origin household

### Key Packages

| Package | Role |
|---------|------|
| `simpaths.experiment` | Entry points: `SimPathsStart` (single run), `SimPathsMultiRun` (batch), `SimPathsCollector` (output), `SimPathsObserver` (GUI) |
| `simpaths.model` | Core agents (`Person`, `BenefitUnit`, `Household`) and simulation manager `SimPathsModel` |
| `simpaths.model.decisions` | Dynamic stochastic optimization — consumption/labour/savings via CES utility, grids, expectations |
| `simpaths.model.taxes` | EUROMOD donor population matching for tax/benefit imputation (`DonorPerson`, `TaxEvaluation`) |
| `simpaths.model.enums` | All enumerations (`Country`, `Region`, `Gender`, `Education`, `ActivityStatus`, etc.) |
| `simpaths.data` | Global parameters (`Parameters` static config), regression managers, Mahalanobis distance matching |
| `simpaths.data.startingpop` | Parses and persists the initial EU-SILC population |
| `simpaths.data.filters` | Alignment target filters for demographics and economics |
| `simpaths.data.statistics` | Output statistics collection (Gini, poverty, employment rates) |

### Simulation Flow

1. **Setup**: `SimPathsStart` loads input population into H2 database
2. **Build**: `SimPathsModel.buildObjects()` instantiates agents from DB
3. **Annual event loop** fires transitions: demographics (partnerships, births, deaths, retirement) → labour market → tax/benefit evaluation → health/disability
4. **Alignment**: Mahalanobis-distance resampling adjusts distributions to match targets (YAML configs in `config/alignment_*.yml`)
5. **Collection**: `SimPathsCollector` exports CSV statistics and optional DB snapshots to timestamped `output/` subdirectories

### Data Inputs

- `input/input.mv.db` — H2 database with processed EU-SILC starting population
- `input/[COUNTRY]/InitialPopulations/` — actual starting-population CSVs; `…/training/` holds the shipped training subset
- `input/[COUNTRY]/EUROMODoutput/` — EUROMOD donor CSVs; `…/training/` holds the training subset
- `input/[COUNTRY]/` — country-specific Excel parameter files (e.g. `EUROMODpolicySchedule.xlsx`)
- `input/DatabaseCountryYear.xlsx` — Cross-country/year index
- `config/default.yml` — Default multi-run parameters (population size, year range, run count)
- `config/alignment_*.yml` — Staged alignment configurations
- `config/test_create_database.yml`, `config/test_run.yml` — Configs used by the integration test

### Repository layout (beyond `src/`)

- `scripts/` — shell wrappers for batch multi-runs (`run_alignment_multiruns.sh`, `run_multiruns-alignPopOFF.sh`, `run_TEST_multiruns.sh`, …)
- `input_processing/` — Stata do-files that prepare model inputs upstream of the Java pipeline (master conditions, regression-estimate cleaning, lag-structure generation)
  - **Never write to the raw EU-SILC/GESIS release CSVs** (e.g. the `csv_path` tree read by `eusilcpanel_loop.do` and by fix-up scripts like `01B_fix_pl031_gap_FI.do`). These are read-only source data. Scripts may only read from them; all writes go to derived/output paths (`$dir_data`, `$dir_long_eusilc`, etc.), never back into the raw release folders.
  - **`input_processing/data_preprocessing/eusilcpanel_loop.do` is Tiina Sävilammi's own script** (user decision 2026-12-21). She refactored GESIS's `eusilcpanel_2020` (Borst/Wirth) into this looped version for SimPathsFI; it builds FI's `MasterD/H/R/P.dta`. It is not part of SimPathsEU or of the GESIS release, and PL's masters were not built with it: they come from GESIS's original set-up scripts. Do not call it upstream code, and do not assume PL's data went through its logic (e.g. its per-release `drpout_year` prefix in `upid`/`uhid`). A session on 2026-12-21 got this wrong.
- `tools/generate_simpaths_eu_variable_codebook.py` — variable codebook generator
- `validation/` — Stata validation against EU-SILC/EUROMOD targets
- `documentation/` — supplementary documentation
- `output/` — timestamped simulation outputs (created at runtime)

### Tax/Benefit Imputation

Uses a donor population approach: simulated persons are matched to EUROMOD-processed donors using Mahalanobis distance. Key classes: `DonorTaxImputation`, `TaxEvaluation`, `MatchIndices`.

### Decisions Module

Solves dynamic stochastic problems over a discretised state space (`Grid`, `Grids`, `States`, `Axis`). `ExpectationsFactory` constructs transition expectations; `CESUtility` evaluates utility. Results are stored in grid files loaded at startup.

## Testing

JUnit 5 + Mockito. Tests in `src/test/java/simpaths/`:

- `experiment/SimPathsStartTest` — CLI argument parsing, country validation
- `experiment/SimPathsMultiRunTest` — Multi-run configuration
- `experiment/PersonTest` — Person entity logic
- `data/MahalanobisDistanceTest` — Statistical matching
- `integrationtest/RunSimPathsIntegrationTest` — End-to-end run using `config/test_create_database.yml` + `config/test_run.yml`

## Java Code Changes

Never write or edit any Java code (`src/main/java/`), including comment lines, without discussing it with the user first. Always confirm the change and its wording before touching a `.java` file.

Comments are allowed to wrap across multiple lines.

## Documentation Structure

The repository uses the following Markdown documentation pages:

| File | Purpose |
|---|---|
| `README.md` | Front page: project overview, GitHub workflow, repository layout, table of contents |
| `SIMPATHSEU_MODEL_GENERAL.md` | SimPathsEU model: Mermaid diagrams (class, sequence, flowchart), country-specific file map |
| `INPUT_PROCESSING.md` | EU-SILC input pipeline: eusilcpanel_loop.do, population weights, GESIS script variable differences by year |
| `EUROMOD_FI.md` | EUROMOD FI donor pipeline: the euromod connector from R, obtaining the JRC model, the batch run, where the output files go |
| `FORK_MIGRATION.md` | Plan for moving to a real fork of SimPathsEU: the rename, what goes into the fork and what stays at upstream's version, and the script to re-measure that split |
| `CLAUDE.md` | Instructions for Claude Code: architecture, build, testing, branch conventions |
| `CHANGES_TO_CODE.md` | Chronological log of all code changes with dates. This public fork's log starts at entry 1057 (2026-12-23); entries 1–1056 are in the private archive `tiinasav/SimPathsFIPrivate`, so a reference to an entry numbered up to 1056 (in this file or in code comments) points there |
| `CHANGES_FI_EU.md` | For researchers, in plain English with short sentences: what SimPathsFI changed in SimPathsEU and why, by area, and which SimPathsEU changes made after FI's base FI takes |
| `input/FI/VERSIONS.md` | Register of the Excel files in `input/FI/` that the user handed over: the version in use (md5, source run and settings, CHANGES entry), candidates waiting, and the history |

When making code changes, always add an entry to `CHANGES_TO_CODE.md` with the date and a brief description.

Whenever making a code change, also check whether it requires updating other documentation (e.g. `documentation/SimPathsEU_Variable_Codebook.xlsx`, `SIMPATHSEU_MODEL_GENERAL.md`, `README.md`). If so, show the user the planned documentation change and ask before making it.

When modifying a Stata do-file, add **Tiina Sävilammi** to the `* AUTHORS:` line (as the last name) if she is not already listed, and update `* LAST UPDATE:` to the current month and year.

When the development phase advances, update the **Development phase** line at the top of `README.md` to reflect the current focus.

**Paths in documentation (user decision 2026-12-23).** Every Markdown document writes paths the way README's "Your own paths" section says: a path inside the repository from the repository's root (`input/FI/EUROMODoutput/`); a folder outside it as the name of the setting that holds it, in angle brackets, followed by the path inside it (`<path_repo_FI>/input/FI/EUROMODoutput/`, `<SIMPATHSFI_EUROMOD_OUT>/output_<dataset>/`), using the Stata global's name when the folder has both a global and an environment variable; code examples in their own language's syntax. Never a path that exists only on someone's machine (a user's home folder, a server or network-drive path); the team's Windows workstation folders under "Environment Topology" below are the one exception, with `<user>` in place of the user name. A new setting goes into that section's table in the same change.

`README.md`'s **"Data sources"** table lists every external dataset the model is fed by (StatFin/Eurostat extracts, EU-SILC, EUROMOD), with each one's GitHub location or — for EU-SILC/EUROMOD, which are never committed due to licence restrictions — its place on the server where documented, written as the setting that holds the folder (`<path_eusilc_csv_FI>/...`, `<SIMPATHSFI_EUROMOD_OUT>/...`), never as a literal machine path. Keep this table current: when a new external data source is introduced, an existing one moves or is archived (e.g. added to `input_processing/source_data_external/`), or a previously-undocumented server path becomes known, update the table in the same change. This is a standing maintenance obligation, not a one-off task.

## Branch Conventions

- `main` — stable release
- `develop` — integration
- `feature/name` — new features
- `bugfix/issue-number-description` — bug fixes
- `experimental/description` — exploratory work
- `docs/topic` — documentation

### Labour supply terminology (user decision 2026-11-05)

In Finnish text, never use the word *sinkku*. The labour supply samples are: **puolisottomat** (L1/L2, `temp_singles_indep`, no partner), **pariskunnat, joissa vain toinen on joustava** (L4/L5, `temp_singles_dep`, the partner cannot choose hours), **pariskunnat, joissa molemmat ovat joustavia** (L3, `temp_couples`) and **aikuiset lapset** (L6/L7). The PL-inherited variable, file and sheet names (`temp_singles`, `singles_dep_wage1`, `SingleDep_Females`) stay as they are.

### Branches of this public fork (user decision 2026-12-23)

- This repository is the public fork of `simpaths/SimPathsEU`. Its default branch is `fi-preliminary`: FI's work on SimPathsEU's base `e36727f`. `main` and `develop` are SimPathsEU's own until FI's work is merged with SimPathsEU's latest code (planned for January 2027, see `FORK_MIGRATION.md`).
- The development history before 2026-12-23, with its branches (e.g. `claude/zen-brahmagupta-xj3rcu`), is in the private archive `tiinasav/SimPathsFIPrivate`. **Never push a branch that contains that history to this repository**, and never add the archive as a remote here: a push would publish the history the archive keeps private. A Claude Code session working on an archive branch pushes only to the archive.
- Jussi's branch `claude/dazzling-planck-i94vlj` is in the archive. It is recreated here as a branch of its own after the January merge (`FORK_MIGRATION.md`, step 7).

### Branch names show their founder (user decision 2026-12-10)

Two people develop this repository: Tiina Sävilammi and Jussi. A branch's name must show whose it is, so that nobody merges, rebases or deletes someone else's work by mistake.

- **A branch you create** (a test branch, `experimental/…`, `feature/…`) starts with its founder's first name: `tiina/experimental-fam-leave`, `jussi/feature-education-validation`.
- **A branch whose name a Claude Code session is given** (`claude/<words>-<id>`) cannot be named this way. Keep working on the branch you were given, and write the founder in the first commit message on it: `Branch founder: Tiina Sävilammi`.
- **Never push to, merge, rebase or delete another person's branch** without the user's explicit permission. `claude/dazzling-planck-i94vlj` (in the private archive) is Jussi's.
- When listing branches, give each one's founder, read from its name or its first commit message. If it is not known, ask instead of guessing: all commits are authored "Claude", so git does not tell.

## Deployed Input Excels: Register in `input/FI/VERSIONS.md` (user decision 2026-12-02)

An Excel file that the user hands over to be put into `input/FI/` (a `reg_*.xlsx`, `scenario_*.xlsx` or any other model input) is, by the user's decision, the best version available at that time: the user evaluates the run before handing the file over. Keep a record of every such handover in `input/FI/VERSIONS.md`.

- **Deploy it byte for byte** under the name Java reads (e.g. the user's `reg_labourSupplyUtility_ajo_A.xlsx` becomes `input/FI/reg_labourSupplyUtility.xlsx`). Never edit, regenerate or reassemble it, whether from an HTML report, another run's files or anything else.
- **Check it against the version it replaces before committing:**
  - sheet names, REGRESSOR rows and covariance headers: any change must match what Java reads (see "Regressor Naming Conventions for JAS-mine");
  - covariance blocks symmetric and positive definite;
  - no formulas, no missing values;
  - `tools/xlsx_poi_zipcheck.py`.

  If a check fails, tell the user instead of deploying.
- **Update the register in the same commit:**
  - the file's row under "Nykytila" (date in use from, first 8 characters of `md5sum`, source script or run with its key settings and the user's file name, CHANGES entry);
  - a line under "Historia" saying what it replaced.

  Add the CHANGES entry as usual. The commit hash is not known before the commit; `git log -- input/FI/<file>` finds it.
- **Inspection files and pending candidates are not deployments.** Do not deploy or record as in use a file the user sends only for inspection, e.g. a partial run, or a candidate that waits for something, such as run B's child terms waiting for the Java change. A waiting candidate goes under "Odottaa".
- **Only a new user handover replaces a file.** Never replace or "restore" a file in `input/FI/` with anything other than a new version the user hands over, without asking first. That rules out an older git version, a PL file and an output found on the server.
- **Answer version questions from the register.** When asked which version is in use, read `input/FI/VERSIONS.md` and confirm the md5 against the file itself.
- **Deploy through git, not by hand on Linux.** `sync_to_linux.bat` overwrites the network folder's `input/FI/` with the git version, so a file copied by hand on Linux only lasts until the next sync.

## Git Workflow Notes

Whenever you commit and push file changes to a branch, always give the user
the exact `git pull` (or `git fetch` + `git checkout`) command they need to
run locally to sync that branch, so they don't have to ask for it. Verify
which command is actually correct against the real repo state (check
whether the push was a plain fast-forward or a history rewrite) rather than
defaulting to a generic `git pull` — a stale/generic answer is worse than
no answer, since it can fail confusingly or silently diverge.

- **Plain push** (fast-forward, no rebase/force involved): `git pull origin <branch>` is enough.
- **After a rebase or any force-push** (history rewritten - e.g. reordering commits onto a different base branch): a plain `git pull` will fail or create a spurious merge. Tell the user to run:
  ```bash
  git fetch origin
  git checkout <branch>
  git status   # confirm no local uncommitted changes worth keeping first
  git reset --hard origin/<branch>
  ```
  and explicitly flag that this discards any local-only commits/changes on that branch — ask first if you're not sure the user has none.

Always communicate clearly to the user when you:
- Create a new branch (state the branch name and why)
- Merge a branch into `main` (state what is being merged)
- Delete a branch (state which branch and confirm it has been merged)

When a branch is to be deleted, first check that it is fully contained in `main`, then give the user the exact commands to run in the Windows clone (`C:\Users\<user>\SimPathsFI\SimPathsFI`): `git checkout main`, `git push origin --delete <branch>` for the GitHub branch, `git branch -d <branch>` for the local one (`-d`, not `-D`, so that git refuses an unmerged branch) and `git fetch --prune`. A Claude Code session cannot delete branches itself.

## Environment Topology: Windows Clone, Linux Mount, Build Mirror

The Linux server has no GitHub access, so the repository reaches Linux by copy, never by `git`. Work lives in three places and changes flow one way:

```
GitHub ──git──▶ Windows clone ──sync_to_linux.bat──▶ Linux network folder ──sync_fi_build.sh──▶ Linux build mirror
```

| Location | What it is | A git repo? |
|---|---|---|
| Windows clone (`C:\Users\<user>\SimPathsFI\SimPathsFI\`) | the only git working copy — every `pull`, `commit` and `push` happens here. `M:\SimPathsFI\sync_to_linux.bat` copies it from there to the Linux network folder | yes |
| network folder (Stata `path_repo_FI`, R `SIMPATHSFI_REPO`) | network-mounted checkout on the Linux server; also holds the licensed data that is never committed | no |
| build mirror (R `SIMPATHSFI_BUILD`) | local mirror of the network folder, kept in sync by `sync_fi_build.sh` in the mirror's parent folder; this is where `mvn` and the built JARs actually run | no |

### Consequences for how to give instructions

- **Never tell the user to run `git pull`, `git push`, `git checkout` or any other git command on Linux.** Every git instruction applies to the Windows clone. After pushing a branch, the route to a runnable Linux copy is: pull on Windows → rsync to the Linux network folder → run `sync_fi_build.sh`.
- **The Windows → Linux hop must never mirror-delete.** That hop is `M:\SimPathsFI\sync_to_linux.bat`, which robocopies `C:\Users\<user>\SimPathsFI\SimPathsFI` to `M:\SimPathsFI\SimPathsFI` (the same folder Linux sees as the network folder above). As written it uses `/E` with `/XD`/`/XF` exclusions and **no `/MIR` and no `/PURGE`**, so it only adds and updates — the licensed data (`input/FI/EUROMODoutput/*.txt`, `input/FI/InitialPopulations/*.csv`), which is gitignored and therefore absent on the Windows side, is left untouched. Keep it that way: a purging copy would erase that data from Linux with no way to restore it from git. In rsync terms the same rule is no `--delete`, and dry-run first with `-avn`. Re-check this whenever the script is edited.
- **The script excludes directories named `training`** (`/XD ... training ...`), along with `.git`, `.github`, `.idea`, `.vscode`, build output (`output`, `target`, `classes`, `databases`), the Stata working trees (`input_processing\data`, `\log`, `\graphs`) and the H2 database files. A bare directory name in `/XD` matches at any depth, so this covers `input/<CC>/EUROMODoutput/training/` and `input/<CC>/InitialPopulations/training/` too: **training subsets committed on the Windows side do not reach Linux through this script.** Whichever way this is resolved, do not assume a training file present in git is also present on the Linux server — check, or copy it across deliberately.
- Robocopy `/E` overwrites destination files that differ, so the network folder is a copy target, not a workplace: edit source only in the Windows clone, or the next sync silently reverts the change.
- **Treat the build mirror as disposable.** Anything generated there and worth keeping — `output/` run results, `target/`, `singlerun.jar`/`multirun.jar`, `input/input.mv.db` — must be copied out before the next sync, since a mirroring sync can remove whatever the source does not have. Never edit source files in the build mirror: the next sync overwrites them and the change never reaches git.
- Running Maven on the local mirror rather than directly on the mount also sidesteps the two mount-related failure modes documented elsewhere in this file: the classpath-colon collision under "Known build issue", and the read-only-save failures under "Read-Only-Save Workaround".
- The repo has no `.gitattributes`, so line endings are not normalised. If the Windows clone is checked out with `core.autocrlf=true`, files arrive on Linux with CRLF; `scripts/*.sh` then fails on its own shebang (`#!/bin/bash\r`). Check with `file scripts/run_alignment_multiruns.sh` and strip with `sed -i 's/\r$//'` when this happens.

### What may and may not be committed

`.gitignore` already encodes the split, and it keeps the licensed data out of git:

| Data | Path | Committed |
|---|---|---|
| Training donors | `input/<CC>/EUROMODoutput/training/*.txt` | **yes** — explicitly un-ignored (`.gitignore` line 204); PL ships 15 files |
| Training starting population | `input/<CC>/InitialPopulations/training/*.csv` | **yes** — PL ships 13 files |
| Real donors | `input/<CC>/EUROMODoutput/*.txt` | no |
| Real starting population | `input/<CC>/InitialPopulations/*.csv` | no |

Training subsets belong in git so a run is reproducible from the repository alone. Note the gap flagged above: `sync_to_linux.bat` currently excludes `training` directories, so committing a training file does not by itself put it on the Linux server. Real EU-SILC/EUROMOD data stays on Linux only and never enters a commit.

## Stata Do-File Comment Convention

When adapting an existing country's do-file (e.g. PL) for Finland (FI), mark **every deviation** from the original with an inline English comment in this format:

```stata
// FI adaptation (YYYY-MM-DD, tiinasav): <explanation of what changed and why>
```

Apply this convention whenever:
- A parameter or global is changed for Finland (country code, age thresholds, paths, year range)
- A command is modified (e.g. `drop` → `cap drop` because FI masters are pre-cleaned)
- A block of code is added that has no equivalent in the PL original
- A block is removed or commented out

Do **not** add the tag for purely cosmetic reformatting. Use English for all new comments in `input_processing/` do-files regardless of the surrounding language.

**Never modify Poland's (PL) do-files** (e.g. `input_processing/data_construction/PL/*.do`). PL is another country's existing, out-of-scope codebase — read it freely for reference/comparison (e.g. to check whether a bug found in FI's code also exists in PL's), but do not edit it, even to fix an identical bug found there. Document such findings in commit messages/`CHANGES_TO_CODE.md` instead of patching PL's files.

### Other countries' files and upstream changes to FI scripts' bases (user decision 2026-12-22)

- **Do not copy other countries' files into FI's tree either.** They belong to SimPathsEU (upstream). Read them from upstream's own path. The PL labour supply copies in `input_processing/labour_supply/do-files/` are the only exception, and they are not taken into the fork (`FORK_MIGRATION.md`).
- **Git never brings upstream's changes into FI's scripts.** A merge of upstream updates only upstream's own files, such as PL's scripts. Upstream changes to the PL script that an FI script was adapted from must be read and carried over by hand.
- **Every FI script adapted from an upstream script carries two header lines:**
  - `Based on:` the upstream path and commit it was copied from. This never changes (`e36727f` for data construction, regressions and `00A`; `1dab801` for labour supply).
  - `Upstream changes reviewed through:` the upstream commit up to which every change to that base has been reviewed and decided. Add it only once all changes are decided; the next review starts from it.
- **Classify each upstream change:** a bug fix (check whether FI's script has the same bug and, if so, fix it now); a model or method change (the user decides; accepted ones are made in the fork on their own branch, since they change estimates); code structure or tidying (no action: FI need not follow upstream's code structure); or FI already has its own solution (note it).
- **Record the decisions** in `CHANGES_FI_EU.md`, in each area's section "Changes in SimPathsEU since our base". The backlog and its status are in `FORK_MIGRATION.md`, section "Muiden maiden tiedostot ja upstreamin muutokset FI:n skriptien pohjiin".

## Read-Only-Save Workaround

This pipeline runs against a FUSE-mounted filesystem where a file can end up marked read-only after certain prior operations (e.g. a `merge using`), which then makes `, replace` fail on a perfectly normal save — not because anything is actually wrong with the run. This affects every `.do` tree in this repo, not just `data_construction/FI` — it has also hit `regression_estimates/FI` (see below). Every `save`, `export delimited`, and `postfile` must use the same two-step pattern, canonically demonstrated in `04_reweight_FI.do`:

1. **Try the normal command first**, wrapped in `capture` (or `capture quietly` to also suppress the routine "file … saved" note).
2. **Only if that fails** (`if _rc != 0`), `shell rm` the file and retry the same command once.

```stata
capture quietly save "$dir_data/some_file.dta", replace
if _rc != 0 {
    shell rm "$dir_data/some_file.dta"
    quietly save "$dir_data/some_file.dta", replace
}
```

For `export delimited`, apply the identical shape (`capture quietly export delimited using "...", replace` / `if _rc != 0 { shell rm ...; quietly export delimited using "...", replace }`). For `postfile`, which opens its output file immediately rather than accepting a save-time `capture`/retry the same way, wrap the whole `postfile` call in `capture` instead of pre-emptively deleting the file:

```stata
capture postfile `handle' ... using "$dir_data/some_file.dta", replace
if _rc != 0 {
    shell rm "$dir_data/some_file.dta"
    postfile `handle' ... using "$dir_data/some_file.dta", replace
}
```

`log using "...", replace` hits the identical problem (confirmed by a real run failing on `input_processing/regression_estimates/FI/01_reg_education_FI.do`'s own `log using` line with r(608) "file ... is read-only") and takes the same `capture`+retry shape as `save`:

```stata
capture log using "$dir_log/some_file.log", replace
if _rc != 0 {
    shell rm "$dir_log/some_file.log"
    log using "$dir_log/some_file.log", replace
}
```

**Do not** pre-emptively `shell rm` (or `capture confirm file` + conditional `shell rm`) before a save/export/postfile/log using "just in case" — every command in this family already handles `replace` on a normal, writable existing file correctly. Deleting first means `replace` always finds nothing to replace, which prints its own harmless-but-noisy "(file … not found)" note on *every* run instead of only when the read-only workaround is actually needed, and gives no signal that anything unusual happened. Only fall back to `shell rm` when the first attempt's own `_rc` says it failed.

**Exception - `outreg2`:** the community `outreg2` package (used throughout `regression_estimates/FI/01-09`) does not follow the rule above. It maintains its own internal working file with the *same basename as, but a different extension from* (always `.txt`), whatever file you name in its own `using` clause - e.g. `outreg2 ... using "$dir_raw_results/education/E1a.doc", replace` hit r(608) "file .../E1a.txt is read-only" on a real run, even though the command only names `E1a.doc`. `outreg2` doesn't expose a `capture`-then-retry hook on this internal file the way `save`/`log using` do, so the fix is the opposite of the rule above: pre-emptively clear *both* the named file and its same-basename `.txt` companion immediately before every `outreg2` call.

**First attempt (superseded) - `capture confirm file` + `shell rm` before the call.** This was tried first and did not work: a re-run, confirmed pulled, hit the identical r(608) on `E1a.txt` again. Root cause: this FUSE mount can re-lock a file immediately after a *first* write closes it, blocking a *second* write to the same path within the same session (the same failure mode already diagnosed in this codebase's postclose saga - see `CHANGES_TO_CODE.md`). `outreg2` evidently writes its own `.txt` companion more than once per call (a draft pass, then a final pass) - clearing the file *before* the call starts can't help, because the second write happens to a file `outreg2` itself just created moments earlier in the *same* call. (Note in passing: the very first attempt at this pre-call clear used Stata's own `cap erase`, which is also wrong regardless of the timing issue - `erase` is subject to the same OS-level read-only block as `save`, and fails silently under `cap`; `shell rm` is what actually removes locked files on this mount, so any pre-clear must use `shell rm`, never `erase`.)

**Working fix - have `outreg2` write to a local (non-FUSE) `/tmp` path, then copy the finished file to the real destination.** Repeated writes within one session are not affected on local disk, so `outreg2` can safely draft-then-finalize its `.doc`/`.txt` pair there. Only the single, final copy touches the FUSE-mounted destination - and a single write to a path is exactly what the ordinary `capture confirm file` + `shell rm` clear (used everywhere else in this section) already handles reliably:

```stata
local tmp_e1a "/tmp/simpathsfi_outreg2_E1a"
capture confirm file "`tmp_e1a'.doc"
if _rc == 0 shell rm "`tmp_e1a'.doc"
capture confirm file "`tmp_e1a'.txt"
if _rc == 0 shell rm "`tmp_e1a'.txt"
outreg2 stats(coef se pval) using "`tmp_e1a'.doc", replace ...

capture confirm file "$dir_raw_results/education/E1a.doc"
if _rc == 0 shell rm "$dir_raw_results/education/E1a.doc"
shell cp "`tmp_e1a'.doc" "$dir_raw_results/education/E1a.doc"
```

This is scoped narrowly to `outreg2`'s own internal file - it does not license routing `save`/`export delimited`/`postfile`/`log using` output through `/tmp`, which the rule above still governs (those commands' own `replace` already handles a normal, writable existing file correctly on the FUSE mount directly).

## Comments Must Not Contain Literal Comment-Delimiter Sequences

A real run of `05B_reg_health_summary_FI.do` hit `unexpected end of file r(612)` at the physical end of the file, with everything preceding it under `set trace on` appearing to echo and execute normally. The actual cause was **not** a FUSE issue, not an unbalanced quote or brace, and not the trailing `index_FI.do` refresh step (all three were investigated and ruled out first) - it was an ordinary one-line `*` comment:

```stata
* A/B (equation/variable-name label columns from raw_results/*/*.xlsx)
```

Stata does **not** skip scanning a `*`-comment line's own text for `/* ... */` block-comment delimiters - it only skips *executing* the line as a command. The wildcard path text above contains the two-character sequence `/*` twice in a row ("result**s/*/*.**xlsx"). Scanned left-to-right, that reads as two block-comment *opens* with no `*/` *close* in between, so **everything from that "comment" line to the physical end of the file becomes commented-out and unexecuted** - despite `do`-file echo still displaying that text (as raw, wrapped `>` continuation lines, never a new numbered command prompt - that echo/no-new-prompt pattern is itself the diagnostic signature if this happens again). Stata then throws `unexpected end of file r(612)` once real EOF arrives with the block comment still open, and the error location gives no hint that the actual defect is many lines earlier.

**Rule: before writing any Stata comment - including an ordinary one-line `*` or `//` comment, not just a `/* */` block comment - check its text for a literal `/*` or `*/` character sequence, however it arises** (a wildcard glob like `dir/*/*.ext`, a code snippet being quoted, a smiley, pasted shell output, etc.). If the text needs that sequence, rephrase it - e.g. use `<placeholder>` notation instead of a shell-style wildcard glob (`raw_results/<model>/<file>.xlsx`, not `raw_results/*/*.xlsx`), or insert a space/word between the characters so they no longer read as a single token.

When debugging a mysterious `unexpected end of file r(612)` (or any "the parser thinks something is still open" symptom) that resists a manual brace/quote balance check: grep the file for `/\*|\*/` and check every hit, including ones inside lines that already start with `*` or `//` and look like ordinary comments - do not dismiss a hit just because "the whole line is already a comment anyway" (see `CHANGES_TO_CODE.md`, entry 185, for the full incident). A `set trace on` run of the real file is the fastest way to localize this: the exact line where numbered command prompts (`37.`, `38.`, ...) stop appearing and every subsequent line instead prints only as wrapped `>` continuation text is the line where the runaway comment (or other unclosed construct) began.

## Stata Local Macro Names: At Most 31 Characters

A local macro's name can have at most **31 characters**. Stata stores a local internally with a leading underscore, so it counts against the general 32-character name limit. A longer name stops the do-file with `r(198)` and a message that shows the name **with the leading underscore**, e.g. `_h_tp_A_V0_S0_W1_U1_L1_vapaa_kalt invalid name`. That underscore is the diagnostic signature of this error. Globals, variables, scalars and matrices can have 32 characters.

This bites whenever a local's name is built from parts, such as `local h_tp_`r'_`m'_`t'` (run × model × test): the name is fine with the short values that happen to be tried first and fails with a longer one. A real run of `labour_supply/L1_L7_FI/02_yhteenveto_html_FI.do` stopped this way on 2026-11-13 (`h_tp_A_V0_S0_W1_U1_L1_vapaa_kalt`, 32 characters; see `CHANGES_TO_CODE.md`, entry 748).

**Rule: before writing a local whose name is built from macro parts, count its length with the longest value each part can take**, not with the example at hand. For example, a run name like `C_V1c_S1_W1_U2` has 14 characters, a group `L3m` 3, and a variant name can grow (`V1b`, `V0u`). If the worst case is over 31, or leaves little room for a later, longer value:

- Shorten the fixed parts in the name to a short code (`vapaa_kalt_m` → `vkm`), and keep the full names in the data and the report text.
- Or key the local by a position number instead of the name (`: list posof "`r'" in h_runs`).
- Name the code in a comment next to where it is built, so the lookups elsewhere build it the same way.

## Stata Comparisons: Check Missing Values Explicitly (user decision 2026-12-21)

In Stata a system missing value (`.`, and `.a`-`.z`) is **larger than every number**. So `x > c`, `x >= c`, `x != c`, `!(x < c)` and `!inlist(x, ...)` are all **true** when `x` is missing, and `cond(x > c, a, b)` returns `a`. A `replace`, `keep`, `drop`, `assert`, `count` or `gen y = (...)` with such a condition then changes, keeps or counts the rows with a missing value, with no error and no warning.

A real run of `02_create_variables_FI.do` stopped on 2026-12-21 at `assert obs_earnings_hourly == 0 if les_c4 != 1 & les_c4 > 0` with 11 contradictions. The rows were nearly empty (only `idperson` and `swv`): `les_c4` was missing, so `les_c4 > 0` was true. The line before it, `replace yplgrs = 0 if ... & yplgrs > 0`, had "changed" the same 11 missing values. The rows themselves came from a `merge 1:m` followed by a bare `drop _m`, which had added a row for every using-only id (see `CHANGES_TO_CODE.md`, entry 1011).

**Rule: in every comparison, decide what a missing value should do, and write it out.**

- **`>`, `>=` and `!=` let missing values in.** Add `& !missing(x)` when they should be out: `if x > 0 & !missing(x)`, `if les_c4 != 1 & !missing(les_c4)`. `inrange(x, a, b)` is false for missing `x`, provided `b` is not itself missing.
- **`<` and `<=` leave missing values out.** Add `| missing(x)` only if missing values should be in.
- **`-9` codes.** The pipeline recodes many unknowns to `-9`. For a `-9` code the risk is the opposite: `<`, `<=` and `!=` let it in (`dag < 50` treats an unknown age as young). Exclude it explicitly (`x != -9`, `x >= 0`), and check whether the script has already turned `-9` back into `.` (e.g. `recode ... (-9=.)` in the regression scripts) before choosing which form to write.
- **Lags and leads.** `l.x`, `f.x`, `x[_n-1]` and `x[_n+1]` are missing at the first or last observation and at panel gaps, so `l.les_c4 != 4` is true there. In an estimation `if`, check whether the regression drops those rows anyway because a regressor is missing.
- **Dummies.** `gen y = (x > c)` gives `y = 1` for missing `x`, and `gen y = (x == c)` gives `y = 0`. If `y` should be missing too, add `if !missing(x)`.
- **Merges.** After a merge, handle `_merge == 2` explicitly (`keep(master match)`, or `drop if _merge == 2` with a `count` before it). A bare `drop _merge` keeps the using-only rows as new, nearly empty observations, which is how the 2026-12-21 rows were created.
- **When an `assert` fails**, `list` a few offending rows, including the variables in the condition, before deciding on a fix. A missing value in the condition is a common cause, and listing the rows shows it at once.

## EU-SILC Raw Ids Are Unique Only Within a Panel (user decision 2026-12-21)

A raw household id (`db030`/`hb030`/`rb040`, the part of `uhid` after its 7-character prefix) or a raw person id (`rb030`/`pb030`, `pid`) identifies a household or person **only within one panel**: one rotation group's 4 years, i.e. the rotation group and the drop-out year in the prefix (`FI` + rotation group + drop-out year). The same raw id is used for different households:

- **by other rotation groups in the same years.** In 2012–2013 rotation groups 1 (`FI12013`) and 3 (`FI32015`) share raw ids;
- **by the same rotation group in a later panel.** Raw household id 1000900 is three different households: `FI12013` (2012–2013, a couple born 1988 and 1989), `FI32015` (2012, born 1934 and 1960) and `FI12025` (2022–2024, born 1958 and 1955).

This is why `eusilcpanel_loop.do` puts the rotation group and the drop-out year into `upid`, `uhid` and `urtgrp`. A household and its members belong to one panel for all their years, and a rotation group has one panel in a year.

**Rule: never match, deduplicate or link households or persons on a raw id alone.** Use `upid`/`uhid` (or `idperson`/`idhh` from 02). Two rows with the same raw id in the same year are the same household or person only if they share the rotation group. Two rows in different years are the same only if they share the panel (the same prefix). A matching birth year and sex across panels is a coincidence, not evidence.

Fixes 266, 1007 and 1024 assumed otherwise. They merged different households of rotation groups 1 and 3 whenever a member's birth year and sex happened to agree, and a run stopped in 03 on a benefit unit with two adult women (see `CHANGES_TO_CODE.md`, entries 1026–1029). `01_prepare_pooled_data_FI.do` now compares rows only within a rotation group. Its id checks 7 and 8 stop the run if a `uhid` or `upid` spans more than its panel's 4 years, or if a raw id has two copies in one year and rotation group. `check_audit_fixes_FI.do` A19 repeats them on the 01 output and on `FI_pooled_ipop.dta` (the script is not in the preliminary public version; it is in the private archive until January 2027).

## Parameters Belong in 00A_master_conditions_FI.do

**In the repository this file is `input_processing/00A_master_conditions_FI_template.do`** (user decision 2026-12-23). Each user runs their own copy, `input_processing/00A_master_conditions_FI.do`, which is in `.gitignore` and holds their paths under YOUR OWN PATHS at the top. Wherever this file names `00A_master_conditions_FI.do` as a file to read or edit, use the template. Never commit the copy, and never write real paths into the template. After a change to the template, tell the user that their copy must be made again from the template.

Any parametrisable value used by the `data_construction/FI/*.do` pipeline — a country-specific constant, a year-indexed series, an age threshold, a source figure that could change on a future update — is defined as a `global` in `input_processing/00A_master_conditions_FI.do`, **not** hardcoded inline in the script that consumes it. This keeps every tunable value in one place instead of scattered across pipeline stages, and matches the file's own existing "country-specific settings checklist" at its top.

- **Year-indexed series** follow the established `<name>_YYYY` pattern already used for `cpi_YYYY` and `avg_wage_YYYY` — e.g. `fi_pop_2011`, `fi_pop_2012`, … A consuming script reads them via a `forvalues` loop and `${<name>_\`yr''}` (nested macro: `` `yr' `` expands to the year first, forming e.g. `fi_pop_2011`, which `${...}` then resolves) — see `05_drop_hholds_slice_and_refactoring_FI.do`'s FREQUENCY WEIGHTS section for a worked example, including an `if "${<name>_\`yr''}" == ""` check per year so a missing value fails with a clear message naming the culprit, rather than silently substituting an empty string. Use this same string-emptiness test, not `confirm global` — a real run showed `confirm global` reporting a global as undefined even though the same global's value printed correctly via `display` right after in the same session, so it is not a reliable existence check for globals in this codebase.
- Document the **source** of the figure (e.g. "Eurostat demo_pjan, freq=A, unit=NR, age=TOTAL, sex=T, geo=FI" or "Tilastokeskus StatFin tjt/11py.px") directly above the globals, plus a one-line note on when/how to extend the series for a later year or a different country.
- If a needed figure can't be fetched or verified directly (e.g. this environment's network policy blocks the source), do not guess a plausible-looking number. Leave it as a clearly-flagged placeholder and have the consuming script hard-stop with an explicit error until a real, sourced value is filled in — consistent with this pipeline's existing convention of failing clearly rather than silently guessing (see any of the `02B`/`03B`/`04B`/`05B` summary scripts' own required-globals checks for the same pattern applied to configuration, not data).
- Every script in `data_construction/FI/` that depends on globals set upstream (by `00A_master_conditions_FI.do` or `00_master_data_set_construction_FI.do`) should check for them explicitly at its own top and stop with a clear, named error if any are missing — don't assume a prior script already ran in the same Stata session. See `03_create_benefit_units_FI.do`'s or `05_drop_hholds_slice_and_refactoring_FI.do`'s own `missing_globals` check for the pattern to copy.

### Global names must be unique project-wide

Stata globals live for the whole session, so a global set by one script is seen by every script run after it in the same session. Two scripts using one name for different things would silently overwrite each other's values. This applies to every FI script, not only `data_construction/FI/`: data construction, regressions, the labour supply pipeline and validation.

- **Before adding a new script, or a new global to an existing one, check that each global name it sets is unique.** Check it against `00A_master_conditions_FI.do` (both its own `global` definitions and its closing **"REGISTER OF GLOBALS SET OUTSIDE THIS FILE"** block) and against the repository (`grep` for `global <name>` and `$<name>`/`${<name>}`, excluding PL's own files).
- If the name is already taken for something else, choose another name. An existing global may be reused only when it means exactly the same thing.
- A global that a script sets outside 00A (a derived path, a working list, a run-time timer) goes into the register in the same change, with the script that sets it. The register exists so that 00A plus that one block lists every global in use and no collision is possible.
- Labour supply settings use the names of PL's `master-elast.do` (`em_models`, `file_input`, `policy_year`, `impmethod`, `max_lhw`, …) and are defined directly in 00A's block "LABOUR SUPPLY PIPELINE - PL master-elast.do NAMES" (user decision 2026-10-05); the machine-specific paths among them, `em_models` and `em_python`, are set under the same names under YOUR OWN PATHS at the top of 00A (2026-12-23), so FI's labour supply scripts stay line-by-line comparable with PL's. Do not add a second, 00A-only alias for a name a PL script already uses.

## Excel Formula Conventions (Generated/Hand-Built Input Files)

Applies to any `.xlsx` input file that contains formulas rather than pure hardcoded values (e.g. `input/FI/projections_mortality.xlsx`), whether built by a script or edited directly in Excel/LibreOffice.

- **Always pass the explicit exact-match argument to `MATCH`/`VLOOKUP`/`HLOOKUP`** — `MATCH(value, range, 0)`, `VLOOKUP(value, range, col, FALSE)` — never omit it. Omitting it defaults to approximate match (assumes the lookup range is sorted ascending), which can silently return a wrong value instead of a clear error the moment the range stops being contiguous, sorted, or gains an out-of-range lookup — exactly the kind of edit a later "reusability/extensibility" pass is likely to make. A real review of `projections_mortality.xlsx` found this omitted for 33 of 86 year columns in one lookup sheet (inconsistently — later columns had it, earlier ones didn't); it happened to still return the intended result given that day's data, which is precisely why it went unnoticed and is not a safe thing to rely on.
- When forcing a recalculation pass with headless LibreOffice (`soffice --headless --convert-to xlsx ...`, required after any script/`openpyxl` edit — see `input_processing/projections_mortality_FI/README.md`), verify the specific sheet(s) actually read by Java report **zero** formula errors. A staging/helper sheet reporting `#N/A` outside its own source's coverage can be entirely by design (e.g. this project's `ObsMortalityByGenderAgeYear`/`PredMortalityByGenderAgeYear` split) — check what the *final* sheet Java reads resolves to, not just the raw per-workbook error count.
- Never write a literal error-code string (e.g. `#N/A`, `#REF!`) into a plain documentation/comment cell, even to describe expected behavior in prose — a naive error scanner (checking whether an error code is a *substring* of a cell's value, rather than the cell's actual type) will false-positive on it. Say "not-available" or similar instead.
- **Editing even a single plain-text cell with `openpyxl` (default/formula mode, not `data_only=True`) and saving wipes every formula's cached value in the whole workbook**, not just the cell you touched — `openpyxl` never carries cached results forward on save, load-in-formula-mode or not. A one-line text edit to a documentation sheet is enough to silently blank out every number a downstream reader (Apache POI's `ExcelAssistant` included) would see. Re-run the LibreOffice recalculation pass after *any* `openpyxl` save, however small the edit, and re-verify before shipping — don't assume "I only changed a comment" is safe.

## Regressor Naming Conventions for JAS-mine

Applies to every regressor name written into a `reg_*.xlsx` sheet's `REGRESSOR` column (and its matching horizontal covariance-column header - the two must be byte-identical for the same row, per the "Regression Summary Report Design System" covariance-matrix layout below) that Java is meant to read via `Parameters.loadParameters()`.

The exact naming rule depends on which Java regression class the model is built with in `Parameters.java` - check that first, never guess:

- **`GeneralisedOrderedRegression`** (currently: H1 in `reg_health.xlsx`, E2a in `reg_education.xlsx` - any `gologit2`/proportional-odds ordinal model with more than two outcome categories) is read by `RegressionUtils.populateMultinomialCoefficientMap` (JAS-mine-core, `src/main/java/microsim/statistics/regression/RegressionUtils.java` in `jasmineRepo/JAS-mine-core` on GitHub - confirmed by reading that method directly, 2026-09-16). It allocates every regressor name by exactly one of two rules, tried in this order:
  1. **Varies by category** (a "free" regressor, not proportional-odds-constrained): one row per category the model actually estimates a threshold for, named `<base>_<CategoryName>`, where `<CategoryName>` is the exact `toString()` of the outcome enum constant (`EducationLevel.Low` -> `Low`, so `Dag_Low`; `Dhe.Poor` -> `Poor`, so `Dag_Poor`). **Never** write a row for the top/omitted category (`High` for `EducationLevel`, `Excellent` for `Dhe`) - gologit2 never estimates a threshold for it, and Java never looks for one.
  2. **Shared across every category** (a `pl()`-constrained/proportional-odds regressor, one coefficient for the whole model): exactly one row, and its name must end in a **bare trailing underscore with nothing after it** - `Dgn_`, `Year_transformed_`. This trailing underscore is the *only* signal `populateMultinomialCoefficientMap` uses to recognise a shared regressor (it is a literal `key.endsWith("_")` check, nothing smarter) - Java then strips exactly that one trailing character to get the name it actually looks up.

  A name matching **neither** rule (no suffix at all, or a suffix that isn't a valid category name) is silently never allocated, and construction throws `RuntimeException("Failed to allocate all supplied regressors in multinomial remapping.")` - a message that does not name the offending regressor. There is no other way to find it than reading the sheet's own header row directly and checking every name against the two rules above.

  **Consequence for a shared regressor that also needs to be equation-specific** (e.g. `Year_transformed` needs its own centered-year value per equation, so `Person.DoublesVariables` defines `Year_transformed_E1a`/`_E1b`/`_E2a` as distinct constants, none of them shared with plain `Year_transformed`): insert the equation qualifier **before** the trailing underscore, never by removing it - `Year_transformed_E2a_`, **not** `Year_transformed_E2a`. Stripping the trailing underscore to match the Java constant's own literal name (which has none) breaks rule 2 above and produces exactly the "Failed to allocate" exception - a real, confirmed incident on 2026-09-16 (see `CHANGES_TO_CODE.md`), fixed by restoring the trailing underscore.

- **Every other regression class** (`BinomialRegression`, `LinearRegression` - E1a, E1b, H2, U1, U2, F1, HO1, R1a, R1b, I1a, I1b, W1·· and all others) has no category/threshold structure at all - a single flat coefficient vector, no multinomial remapping step. Each regressor name must match a `Person.DoublesVariables` (or the relevant enum for that model) constant **exactly**, byte-for-byte, with **no** trailing underscore ever added - there is nothing here to strip it back off.

Practical checklist before deploying any renamed or new regressor:
1. Find the model's own construction line in `Parameters.java` (e.g. `regEducationE2a = new GeneralisedOrderedRegression(...)`) to know which of the two rule-sets above applies.
2. Find the exact constant name and its switch-case in `Person.java` (`DoublesVariables` for continuous covariates) - never assume a name, read it.
3. Apply the matching rule above precisely - a `GeneralisedOrderedRegression` model's shared regressor gets the Java constant name plus one trailing underscore; every other case gets the Java constant name exactly, nothing added or removed.
4. Verify by opening the deployed `.xlsx` directly (`openpyxl`, or equivalent) and checking the actual header row text - do not trust that a Stata rename block produced what you intended without reading the byte-for-byte result.

## Validation

Stata do-files in `validation/` compare simulated output against EU-SILC and EUROMOD targets.

## Data Diagnostics Report

`input_processing/data_construction/FI/02B_panel_summary_FI.do` produces `panel_summary_FI.html`, a self-contained HTML/CSS report on the EU-SILC panel (household/person counts, NUTS coverage, family relations, age structure, diagnostic graphs). It depends on `02_create_variables_FI.do` having been run first:

- Tables are built from `diag_*.dta` files that `02_create_variables_FI.do` saves to `$dir_data` (e.g. `diag_family_by_year.dta`, `diag_age_groups_by_year.dta`, `diag_age_topcoding_raw_by_year.dta`).
- Table 14 tracks age (`dag`) at three pipeline stages, each from its own `diag_*.dta` file: `diag_age_topcoding_raw_by_year.dta` (stage 1, raw value *before* any cap — checks whether the pipeline's own age cap, `$age_max_topcode`, set per country in `00A_master_conditions_FI.do` — 80 for FI, 78 in the PL original — reflects genuine top-coding in the FI source or is inherited PL code), `diag_age_groups_by_year.dta` (stage 2, *after* the cap but before SHARE-informed re-imputation), and `diag_age_groups_final_by_year.dta` (stage 3, *after* SHARE re-imputation, the partner age-gap adjustments, and the final 100-age cap — the `dag` value actually used downstream). Do not assume future age-related diagnostics should be captured post-cap without checking which stage is intended.
- The "Diagnostic graphs" section **links** (`<img src="...">`) rather than embeds the `.png` files `02_create_variables_FI.do` exports to `$dir_graphs` — the HTML file is not fully portable on its own; keep it alongside the graphs directory when sharing it, otherwise the images show broken.
- Image `src` paths are **relative** (`graphs/...`), not the absolute `$dir_graphs` path — this is deliberate: `$dir_graphs` is always `$dir_work/graphs` and the HTML is always written to `$dir_work`, so a relative path resolves regardless of OS or how the folder is mounted (e.g. an absolute Linux path to the graphs folder doesn't resolve in a Windows browser even when opened via a mapped drive letter, but `graphs/x.png` does as long as the two folders stay siblings).

## External Benchmark Colour

Figures taken from outside the pipeline for comparison (Statistics Finland, Eurostat, Kela or any other external source) get one distinguishing colour wherever they appear, so a reader never mistakes them for the model's own data (user decision 2026-10-19):

| Use | Colour |
|---|---|
| HTML report: column header (`th.ext`) | `#6d28d9` |
| HTML report: data cell (`td.ext`) | background `#f5f3ff`, text `#5b21b6` |
| HTML report: source badge (`src-badge src-ext`) | text `#5b21b6`, background `#ede9fe` |
| Charts and slides: external series or values | `#7C3AED` |

The external values themselves belong in `00A_master_conditions_FI.do` as sourced globals (see "Parameters Belong in 00A"), e.g. `statfin_med_dispinc_YYYY`, `statfin_pov60_YYYY`. EU-SILC income refers to the year before the survey year, so an income benchmark for survey year t is the external figure for year t−1.

## Diagram Design System

All SVG diagrams in this project (e.g. `simpaths_mvc_architecture.svg`) use a consistent colour palette. When creating or editing diagrams, maintain these colours:

| Element | Fill | Stroke | Notes |
|---|---|---|---|
| MVC column background (Controller/Model/Observer) | `#f3f4f6` / `#e9eaeb` / `#f9fafb` | `#9ca3af` | Greyscale; column header `#374151` |
| SimPaths class | `#f97316` | `#c2410c` | Orange, white text |
| JAS-mine abstract class | `#16a34a` | `#15803d` | Green fill; `«abstract»` label `#bbf7d0` |
| JAS-mine interface / helper structure | `#f0fdf4` | `#16a34a` solid | Light green fill, solid border (no dash) |
| JPA `@Entity` agent | `#fbbf24` | `#d97706` | Amber; dark text `#7c2d12` |
| **extends** arrow | — | `#374151` solid | Dark grey, filled triangle arrowhead |
| **implements** arrow | — | `#6b7280` dashed `5,3` | Grey dashed line, filled triangle arrowhead |

## Regression Summary Report Design System

Every `input_processing/regression_estimates/FI/0XB_reg_*_summary_FI.do` report (the HTML summaries `0X_reg_*_FI.do` calls at its own end - `education_summary_FI.html`, `wages_summary_FI.html`, etc.) that shows a per-regressor coefficient table follows the shared convention below. Apply it exactly, whether adding this treatment to a model that doesn't have it yet or editing one that does. `08B_reg_wages_summary_FI.do` is the reference implementation for all of it - read its own "Explanatory variables and outcome (effect sizes)" section end to end before building or editing any part of this in another file.

### Color convention (significance and sign)

Every table, bar chart, and comparison-chart point in these reports is coloured by the SAME rule: blue for a significant positive effect, red for a significant negative one, grey (or no highlight) otherwise. Significance is |z| > 1.96 for a model read from a point-estimate+VCV sheet (no p-value available - see "FI-vs-PL comparison chart" below), or P < 0.05 for a model with a real p-value column (from `r(table)`). Colour is always keyed on **FI's own** coefficient/z/p - PL's own figures (in the comparison chart) are for comparison only, never for colouring.

| Use | Significant positive | Significant negative | Not significant |
|---|---|---|---|
| Table row highlight (`tr.sig-pos` / `tr.sig-neg`, background only, no border) | `#dbeafe` | `#fee2e2` | none (no row class) |
| `graph hbar` bar fill / border colour | `219 234 254` / `42 120 214` | `254 226 226` / `220 38 38` | `229 231 235` / `156 163 175` |
| Comparison-chart point fill (inline SVG) | `#2a78d6` | `#dc2626` | `#9ca3af` |

### External validation colour

A comparison of the model or its data with an **external** source (Statistics Finland/StatFin, Eurostat, Kela, register statistics: anything not produced by this pipeline) is styled the same way in every `0XB_..._summary_FI.do` report (user decision 2026-11-24), so a reader sees at a glance which figures are checked against an outside source. Violet is reserved for this; it is not used for anything else, and it does not clash with the significance colours (blue/red), the warnings (amber) or the "best" rows (green).

| Element | CSS | Colour |
|---|---|---|
| Section box | `div.extval` | background `#f5f3ff`, border `1px solid #ddd6fe`, left border `5px solid #7c3aed`, radius 8px |
| Label at the start of the heading or paragraph | `span.extval-badge` with the text **External validation** | white on `#7c3aed`, pill-shaped |
| Table header of an external column | `th.ext` | `#6d28d9` |
| Table cell of an external figure | `td.extr` | `#ede9fe`, right-aligned |
| External figure clearly off (the section states the threshold, e.g. ratio outside 0.9-1.1) | `td.extflag` | `#c4b5fd`, bold `#3b0764` |
| External series in a Stata chart | `lcolor("124 58 237")`, dashed (`lpattern(dash)`) | `#7c3aed` |
| External point / line in an inline SVG chart | `fill` / `stroke` `#7c3aed` | |

- Copy the four CSS lines from `08B_reg_wages_summary_FI.do` (search for "External validation colour"), and use them unchanged.
- A whole section that is an external validation goes in a `div class=extval` with the badge in its heading (`08B`'s "Statistics Finland" section). A single external table or a few external columns inside another section use the badge and `th.ext`/`td.extr` only (`11B`'s StatFin low-tail table and hours-class medians).
- Name the source table and its year in the section's text (e.g. "StatFin 15ax, Palkkarakenne 2024"), and keep the source extract in `input_processing/source_data_external/` with its row in README's "Data sources" table, as for any external data.
- An internal check (observed vs. predicted in the estimation sample, the year-fit diagnostic, FI vs. PL) is not an external validation and does not use violet.

### Required charts, per model equation

Every regressor table - each model's own outcome equation, and for a two-equation model (heckman's own wage + selection equations), EACH equation separately - gets, in this order:

1. The coefficient/SE/z (or coefficient/SE/t-or-z/P-value/95% CI, for a model with a real `r(table)` dump) table, rows highlighted per the convention above.
2. A `graph hbar` chart of that same table's own coefficients, one bar per regressor, coloured per the convention above (copy the exact `graph hbar` call from `01B_reg_education_summary_FI.do`'s own "predictor summary chart" or `08B_reg_wages_summary_FI.do`'s own bar-chart block, not written from scratch).
3. An FI-vs-PL comparison chart (z or t, whichever the table itself reports) - see its own section below.
4. Where the outcome variable has one, a chart of the model's own predicted-value distribution - see "Predicted-outcome distribution" below.

### FI-vs-PL comparison chart (z or t)

Read `08B_reg_wages_summary_FI.do`'s own "FI vs PL z-value comparison chart" section (search that file for it) before building this for another model - it is the reference implementation, not a summary of it. Two things about it are load-bearing, not stylistic - get them right before anything else:

- **Always source both countries' own numbers from the `reg_<model>.xlsx` point-estimate+VCV sheet - never from a richer `r(table)`/`raw_results/` dump, even when the model's own table (item 1 above) uses one.** `reg_<model>.xlsx` (FI's own, freshly written this run, and PL's real deployed `input/PL/reg_<model>.xlsx`) is the file SimPaths itself actually reads downstream - it is the one guaranteed to exist, in a consistent point-estimate+VCV layout, for both countries alike. A `raw_results/` dump is this pipeline's own internal diagnostic, built and named differently per model family (some have one, most don't - see entry 338's own note on why 08 never did), so it is never a safe basis for a cross-country comparison even where it happens to be richer for one side's own table.
- **This chart must be interactive: inline SVG, one `<title>` per point, so a reader sees that regressor's own name by hovering the point with the mouse - never a static image.** Write it with `file write`, straight into the report's own HTML, never as a `graph export` PNG embedded with `<img src=...>` - an `<img>`-loaded SVG (or a PNG) has no interactivity at all, and a hover tooltip is the entire point of building this chart this way rather than as an ordinary `graph hbar`/`twoway` image.

The rest of the implementation:

- Always imports FI's own `reg_<model>.xlsx` sheet fresh for this chart (even where the model's own table above already imported the same sheet - keeps the shape identical across every model rather than special-casing whichever one's table happens to have it in memory) and PL's own `input/PL/reg_<model>.xlsx` fresh - resolved via `$dir_scripts/../../../input/PL/reg_<model>.xlsx`, never `$dir_reg_out`, since the PL file is not this run's own output.
- Regressor pairs are matched **automatically**, by exact string equality between FI's own cleaned regressor name (as `heckman_extract()`, or the equivalent cleanup for that model's own estimator, writes it onto FI's own `reg_<model>.xlsx` sheet) and PL's own name on its own `reg_<model>.xlsx` sheet - no hand-typed per-model pair list (superseded 2026-09-08; the project briefly required hand-mapping, see CHANGES_TO_CODE.md entries 351-358, before automatic matching replaced it). Both countries' own label-cleanup code already produces identical strings whenever a regressor genuinely corresponds to the same thing; a naming-convention mismatch, a threshold-cardinality mismatch (e.g. one country's `gologit2` constrains a variable to a single proportional-odds coefficient while the other varies it per category), or a country-only regressor simply fails to match and falls out to the unmatched-detection caption below - this also means region dummies never need special-casing (FI's own `drgn1`-based names and PL's own `PL4`/`PL5`/... codes never coincide, so they are excluded by the same general mechanism, not a hardcoded region list).
- Implement the match with Stata's own `merge`, not a hand-rolled loop: import FI's sheet, compute each row's own z, keep `(name, z_fi)` and save to a tempfile; import PL's sheet, compute z the same way, keep `(name, z_pl)`; `merge 1:1 name using` the FI tempfile - `_merge==3` is the matched (plotted) set, `_merge==2`/`_merge==1` are the FI-only/PL-only unmatched sets, read directly via `levelsof name if _merge==2, local(...) clean` (no manual loop needed for the caption either).
- Point tooltips show each side's own **raw** regressor name (the matched `name` value) - never a hand-written display phrase.
- Exactly two kinds of hand-authored exception are allowed, both only when confirmed from actual source code (never guessed) and both commented in place explaining why:
  1. **A cross-vocabulary alias** - rename both sides' own name to one shared canonical string before matching, when the same coefficient is genuinely named differently by each country's own script (e.g. FI's own `Lambda` - heckman twostep's own internal name for its inverse-Mills-ratio correction term, equation `mills` row `lambda` - versus PL's own hand-typed `InverseMillsRatio` for the identical term; see `08B_reg_wages_summary_FI.do`'s own wage-equation block). Without this, a genuinely valid pair is silently lost to the unmatched lists (a false negative, not a wrong comparison) - rare enough that each instance is worth naming explicitly.
  2. **A denylist entry** - block one specific name from matching even though it is identical on both sides, when the identical label hides a genuinely different construction (e.g. `07B_reg_retirement_summary_FI.do`'s own `Dag_sq`: FI's own is built from age centered on the retirement-eligibility threshold, `Dag_c^2`, a real fix for near-collinearity - see that script's own header note - while PL's own `Dag_sq` is built from raw age; automatic string matching cannot tell the two apart). Force such a pair out of the plotted set (and report it under BOTH sides' own unmatched list, since it exists - just untrustworthy - on both) rather than showing a misleading comparison point.
- z (or t) = coefficient / SE, both read from the SAME `reg_<model>.xlsx` sheet - SE is the square root of that regressor's own variance, the diagonal of the covariance block on that sheet (own-variance for data row `i` is at column `i+1` - see the comment above the diagonal-column computation in `08B_reg_wages_summary_FI.do`).
- Axes are symmetric-log transformed, `sign(z)*log10(1+abs(z))`, because a handful of z-values can reach the hundreds (e.g. lagged employment status) while most sit under 15 - a linear axis would flatten everything else into the origin. Ticks sit at the transformed position of round z-values (0, 1, 2, 5, 10, 20, 50, 100, 200) but are labelled with the original, untransformed number.
- No background grid. A dashed 1:1 reference line (y=x - since both axes share the same transform and range, this is exactly the plot box's own bottom-left-to-top-right diagonal, no per-point computation needed). Dotted reference lines at 0 and at +/-1.96 (the same symmetric-log position as a z=1.96 tick) on both axes.
- Point colour follows the significance convention above, keyed on FI's own z/t.

### Predicted-outcome distribution

Most `0X_reg_XXX_FI.do` scripts already `predict` their own continuous or probability outcome and `graph export` a histogram of it (search that script for "predicted") - the corresponding `0XB_..._summary_FI.do` report already embeds it, and that existing chart is item 4 for that model; nothing further is needed. For a two-equation model (heckman's own wage + selection equations), the wage equation's own existing predicted-value histogram serves as this chart for **both** equations - do not build a separate predicted-probability/predicted-share chart for the selection stage. There is currently no model in this pipeline that needs a genuinely new predicted-value chart built from scratch; if one is ever added, note that doing so would mean computing it inside the estimation script (which holds the real sample), not the summary report, and would carry a different risk profile from editing the report script alone.
