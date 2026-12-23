# source_data_external — raw StatFin/Eurostat extracts

This folder is the single, shared home for raw extracts from public
statistical sources (Statistics Finland's StatFin database, Eurostat) that
feed the `input_processing/` pipeline or its hand-maintained Excel input
files. Each subfolder is one topic; a topic's own README (or the README of
the Excel file / script it feeds, or the source comment in
`00A_master_conditions_FI.do` for a hand-transcribed global) documents
exactly which table, filter and query date each file corresponds to.

This convention consolidates what used to be several separate
`source_data/` folders scattered per topic (e.g.
`projections_mortality_FI/source_data/`) into one place, so all external
source provenance lives in one predictable location.

StatFin and Eurostat extracts are public/open data, unlike the EU-SILC
microdata and EUROMOD donor output covered by the licence restriction noted
in `CLAUDE.md` — so, unlike those, these raw extracts are committed here as
a provenance record. Nothing in the Java model or the Stata pipeline reads
these files programmatically by this path unless the topic's own
documentation says otherwise — most of these feed a hand-transcribed
`global` value in `00A_master_conditions_FI.do`, not a live script read.
They exist so that, months later, it's possible to tell exactly what a
derived number (a projection sheet, a set of regression globals, …) was
actually based on.

## Subfolders

| Subfolder | Table | Feeds | Status |
|---|---|---|---|
| `mortality/` | StatFin 12ag, 11re; Eurostat proj_25naasmr | `input/FI/projections_mortality.xlsx` (see `input_processing/projections_mortality_FI/README.md`) | complete |
| `eurostat_total_population/` | Eurostat demo_pjan | `input_processing/data_preprocessing/process_total_population_csv.do` (total population by country, EL/ES/FI/HU/IT/PL/SE) — note: that script currently reads from an absolute mount path, not from this repo copy; this file is a provenance/reference copy only | complete |
| `age_imputation/` | StatFin 11rd | `age_impute_meanlog_*`/`age_impute_sdlog_*` globals in `00A_master_conditions_FI.do`, used in `02_create_variables_FI.do` for topcoded-age imputation | complete |
| `hicp/` | Eurostat prc_hicp_aind | `cpi_YYYY` globals in `00A_master_conditions_FI.do` | complete |
| `wages/` | StatFin 11py; StatFin 15b4 (hourly earnings p10 / median by sex, 2024); StatFin 14uu (earnings level index 2021-2024) | `avg_wage_YYYY` globals in `00A_master_conditions_FI.do`; 15b4 and 14uu: `ls_wage_ref_*` and `ati_YYYY` globals in 00A, the Statistics Finland comparison in the low-tail table of the labour supply report (`11B_reg_labour_supply_summary_FI.do`) | complete |
| `fertility/` | StatFin 12du | `tfr_YYYY` globals in `00A_master_conditions_FI.do`, feeds `00D_generate_projections_fertility_FI.do` → `input/FI/projections_fertility.xlsx` | complete |
| `sex_ratio_at_birth/` | StatFin 12dp | `PROB_NEWBORN_IS_MALE` in `input/FI/parameters.xlsx` (read directly by `Person.java` at simulation runtime - no `00A_master_conditions_FI.do` global involved, unlike the other rows above) | complete |
| `gdp/` | StatFin QNA 132h (quarterly) | `gdp_YYYY` globals in `00A_master_conditions_FI.do` (annual = sum of the year's 4 quarters), feeds `00C_generate_time_series_factor_FI.do` → `input/FI/time_series_factor.xlsx` | complete, but **temporary** — see below |
| `population_projections/` | StatFin 11re, 14wx (region rows FI19/FI1B/FI1C/FI1D) | `input/FI/align_popProjections.xlsx` | complete |
| `retirement/` | ETK (Eläketurvakeskus) elsi_k01_laji, new retirees by pension type | read directly by `regression_estimates/FI/07B_reg_retirement_summary_FI.do` (external validation lines on the drtren chart) - see `retirement/README.md` | complete |
| `partnership/` | StatFin 121m (marriages by age and sex) | `statfin_marr_age_m_YYYY`/`statfin_marr_age_f_YYYY` globals in `00A_master_conditions_FI.do`, the Statistics Finland comparison of the age gap in `regression_estimates/FI/10B_parametric_matching_process_summary_FI.do` - see `partnership/README.md` | complete |

## Still missing / not archived here

- **StatFin `vtp_pxt_11sf.px`** ("Bruttokansantuote ja -tulo sekä tarjonta ja
  kysyntä", annual national accounts). `gdp_YYYY` in
  `00A_master_conditions_FI.do` was documented as a *temporary* stand-in
  computed from the quarterly QNA table 132h (archived in `gdp/` above)
  instead, because 11sf "currently errors for the user". User confirmed
  (2026-08-20) that using 132h in place of 11sf is fine for now - not the
  same table as 132h though, so if 11sf ever does become reachable, still
  worth switching `gdp_YYYY` over to its own real/reference-year-price
  series and checking the two vintages agree (quarterly first releases can
  be revised by the time annual figures are finalised) - just no longer
  urgent.
- **StatFin 115c** ("Väestö pääasiallisen toiminnan, iän ja vuoden mukaan").
  Used only by a side analysis (`analysis/paaasiallinen_toiminta/`), which is
  kept in the private development archive for now, so the extract is not in
  this repository either.
