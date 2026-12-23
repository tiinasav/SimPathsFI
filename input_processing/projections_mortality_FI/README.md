# projections_mortality.xlsx (FI) — sources and maintenance

`input/FI/projections_mortality.xlsx` is read by `simpaths.data.Parameters`
(`Parameters.loadCoefficients`, sheet `MortalityByGenderAgeYear`) and exposed
via `Parameters.getMortalityProbability(gender, age, year)`. Unlike the
regression-estimate Excel files, this file has **no generator anywhere in the
`input_processing/` Stata pipeline, for any country** (EL/IT/HU/PL included —
see `CHANGES_TO_CODE.md`, entry "Drop the country-suffix straggler..."). It is
hand-authored / externally sourced for every country in this codebase.

**The workbook is maintained directly in Excel/LibreOffice, by hand — there is
no build script.** The actual mortality-rate calculation happens inside the
workbook itself, as ordinary Excel formulas, referencing three raw
source-data sheets that are pasted in and updated by hand.
`input/FI/projections_mortality.xlsx` contains seven sheets:

| Sheet | Role |
|---|---|
| `Interpreting the tables` | documentation (sources, method, sheet list, known limitations) |
| `StatFin_12ag_Kuolleet` | raw deaths, pivoted to Gender/Age rows × year columns, 1980–2025, plus a `Key` (`=Gender&Age`) lookup column |
| `StatFin_11re_Vaesto` | raw population (`KOKO MAA`), pivoted the same way, 1972–2025, plus `Key` |
| `Eurostat_proj25_ASMR_FI` | raw EUROPOP2025 baseline age-specific mortality rate, geo=FI, same Gender/Age-row shape, plus `Key` |
| `ObsMortalityByGenderAgeYear` | StatFin-observed rate per Gender/Age/year, via `VLOOKUP` on `Key`; evaluates to `#N/A` for any year after 2025 (StatFin has none) |
| `PredMortalityByGenderAgeYear` | Eurostat-projected rate per Gender/Age/year, via `VLOOKUP` on `Key`; evaluates to `#N/A` for any year before 2025 (Eurostat's extract starts there) |
| `MortalityByGenderAgeYear` | **the sheet `simpaths.data.Parameters` actually reads** — computed as `=IF(ISNA(Obs...), Pred..., Obs...)` per cell, then **pasted as plain values** (see "Important" below for why). **No `Key` column** (see the second "Important" note below) |

Pasting a refreshed StatFin/Eurostat export over a raw sheet updates
`ObsMortalityByGenderAgeYear`/`PredMortalityByGenderAgeYear` automatically
once Excel/LibreOffice recalculates (which happens on every edit by default —
only worth checking if calculation mode has been set to Manual) — but
**`MortalityByGenderAgeYear` itself does not update automatically**; see the
"Important" note immediately below. Extending the year range means adding
columns consistently to all three raw sheets, `ObsMortalityByGenderAgeYear`,
`PredMortalityByGenderAgeYear` and `MortalityByGenderAgeYear` (documented on
the "Interpreting the tables" sheet itself, and see "Updating with fresh
source data" below).

**Important — `MortalityByGenderAgeYear` must hold plain values, not live
formulas, once this file is copied into `input/<CC>/`.** Computing it with a
live `=IF(ISNA(...), ..., ...)` formula (mirroring
`ObsMortalityByGenderAgeYear`/`PredMortalityByGenderAgeYear`) is intentional
and stays — it's what keeps the calculation transparent and reproducible for
adapting this file to another country later (see "Move the mortality-rate
calculation into Excel formulas (out of Python), at the user's request" in
`CHANGES_TO_CODE.md`). What that entry got wrong was a side assumption: it
asserted "Apache POI's `ExcelAssistant`... reads cached values" from a
formula cell, without checking that against `ExcelAssistant`'s own source.
That's false: `simpaths.data.Parameters` loads this sheet via JAS-mine-core's
`ExcelAssistant.loadCoefficientMap`, whose cell reader
(`ExcelAssistant.getCellValue`, in the separate `jasmineRepo/JAS-mine-core`
dependency, not this repository) only handles Apache POI's
`CellType.STRING`/`NUMERIC`/`BOOLEAN` — a formula cell's type is always
`CellType.FORMULA`, regardless of whatever cached numeric result Excel/
LibreOffice shows when you open the file, so it falls through to `null` every
time, for every gender/age/year. A live run confirmed this: a formula-driven
`MortalityByGenderAgeYear` reproduces the exact crash
`IllegalAccessError: ERROR - problem evaluating mortality probability for
year: 2011, age: 6 and gender Male` (`Parameters.getMortalityProbability`)
for literally any lookup, not just this one cell — it only *looked*
cell-specific because the simulation throws on the very first mortality
check it performs.

**So: keep computing this sheet with live formulas while editing it, but
before copying the file into `input/<CC>/`, convert `MortalityByGenderAgeYear`'s
formulas to plain values** — select its data range, Copy, then Paste Special
→ Values Only, over itself, and check (e.g. Find & Select → Go To Special →
Formulas) that zero formulas remain. This is now spelled out directly on the
workbook's own "Interpreting the tables" sheet (a bold `IMPORTANT` line near
the top, plus a note on the `MortalityByGenderAgeYear` row of the sheet list)
so it isn't only written down here. The one-off fix applied 2026-09-16 did
this same conversion for the version already in `input/FI/` (a surgical XML
edit removing only the `<f>` elements from that sheet's worksheet part,
leaving the cached `<v>` values and every other sheet in the workbook
byte-for-byte untouched — matching how the EL/IT/HU/PL
`projections_mortality.xlsx` files already store this same sheet: verified,
PL's own `MortalityByGenderAgeYear` is 100% plain values, 0 formulas).

There is deliberately **no automated conversion script** for this step —
paste-special in Excel/LibreOffice is the current, manual workflow. The
workbook's own "Interpreting the tables" sheet carries an open `TODO` on
whether a Stata script under `input_processing/` should do this conversion
automatically instead; that's an open question, not yet decided.

**Important — the column position must be conserved for Java (never add a `Key` column to `MortalityByGenderAgeYear`).**
`simpaths.data.Parameters.loadCoefficientMap(..., "MortalityByGenderAgeYear", 2)`
reads this one sheet's first 2 columns, *by position*, as the row keys
(Gender, Age) — confirmed against `Parameters.getPopulationProjections()`'s
equivalent 3-key usage of `align_popProjections.xlsx`, and matching the
EL/IT/HU/PL `projections_mortality.xlsx` files exactly. A first pass at this
redesign added a `Key` column here too (for consistency with the other
sheets) and it silently shifted Gender/Age out of the positions Java expects
— every mortality lookup would have broken at runtime. The `Key` column is a
convenience for `VLOOKUP` *within Excel* on the other six sheets only; Java
never reads any of them.

## Sources

- **Historical rates (1980–2025)**: Statistics Finland (Tilastokeskus), StatFin
  database, https://pxdata.stat.fi/PxWeb/pxweb/fi/StatFin/
  - `../source_data_external/mortality/12ag_kuolleet_ika_sukupuoli_1980-2025.csv`
    — table **12ag**, "Kuolleet iän (1-v.) ja sukupuolen mukaan, 1980-2025"
    (deaths by single year of age and sex)
  - `../source_data_external/mortality/11re_vaesto_ika_sukupuoli_1972-2025.csv`
    — table **11re**, "Väestö iän (1-v.) ja sukupuolen mukaan alueittain,
    1972-2025" (population by single year of age and sex; only the
    `KOKO MAA` / whole-country rows are used)
- **Projected rates (2026–2065)**: Eurostat, EUROPOP2025 population
  projections, baseline scenario, dataset **proj_25naasmr** ("Age specific
  mortality rates, by projection scenario, sex, age, geo and year"),
  https://ec.europa.eu/eurostat/databrowser/product/view/proj_25naasmr
  - `../source_data_external/mortality/eurostat_proj_25naasmr_FI.tsv` —
    geo=FI rows only, filtered from the user's full multi-country custom
    extract (`projection=BSL`, `unit=NR`)

Both sources are public/open data (StatFin and Eurostat open licences), unlike
the EU-SILC microdata and EUROMOD donor output covered by the licence
restriction noted in `CLAUDE.md` — so, unlike those, the raw extracts are
committed here as a provenance record of what was pasted into the workbook.
`../source_data_external/mortality/` (part of the shared
`input_processing/source_data_external/` folder for all StatFin/Eurostat
extracts used across this pipeline — see that folder's own README) is
documentation, not an input to any script — nothing reads it programmatically.
When a raw sheet in the workbook is updated with a fresh extract, replace the
matching file under `../source_data_external/mortality/` too, so the two stay
in sync as a paper trail of what the current numbers are actually based on.

## Method (as implemented by the Excel formulas)

- Historical central death rate `mx(age, sex, year) = Deaths(age, sex, year) /
  midyear-population(age, sex, year)`, where midyear population is
  approximated as the average of the population on 31 Dec of the current year
  and 31 Dec of the previous year (StatFin only publishes year-end stocks, so
  1979 population is needed as the base for the 1980 rate — hence `11re`
  starting in 1972, well before `12ag`'s 1980 start). Implemented on
  `ObsMortalityByGenderAgeYear`: `VLOOKUP` the row's `Key` (e.g. `Female0`)
  into `StatFin_12ag_Kuolleet` for the deaths, `VLOOKUP` the same `Key` into
  `StatFin_11re_Vaesto` twice (year and year−1) for the two population
  stocks, using `MATCH(year, header_row, 0)` (exact match) to pick the right
  year column each time.
- Projected rate = Eurostat's published baseline age-specific mortality
  probability × 100,000 (Eurostat reports these as decimal probabilities,
  e.g. `0.000240`; the sheet stores deaths-per-100,000 to match the
  convention already used in the EL/IT/HU/PL files, which
  `Parameters.getMortalityProbability()` divides by 100,000). Implemented on
  `PredMortalityByGenderAgeYear`: `VLOOKUP` the row's `Key` into
  `Eurostat_proj25_ASMR_FI`, `MATCH(year, header_row, 0)` for the year column.
- Age 100 represents the open interval "100 and over" in all three raw
  sources (StatFin's `"100 -"` row/column, Eurostat's `Y_GE100`); all three
  raw sheets and both staging sheets normalise this to plain numeric age 100
  when built, so `Key` is always e.g. `Female100`, consistently across sheets.
- `ObsMortalityByGenderAgeYear` and `PredMortalityByGenderAgeYear` both span
  the *full* 1980–2065 year range (not just their own source's range) —
  outside their own source's coverage, the `MATCH` on the year header finds
  nothing and the cell is `#N/A` by construction. `MortalityByGenderAgeYear`
  is computed per cell as `=IF(ISNA(Obs), Pred, Obs)` and then baked to a
  plain value (see "Important" above), so 1980–2025 always comes from StatFin
  and 2026–2065 always comes from Eurostat, with **no smoothing at the
  2025/2026 join** — see the "Interpreting the tables" sheet in the output
  file and the session notes in `CHANGES_TO_CODE.md` for the size of that
  discontinuity (largest at age 0, where Eurostat's baseline runs noticeably
  higher than the last few observed StatFin years).
  `ObsMortalityByGenderAgeYear`/`PredMortalityByGenderAgeYear` will therefore
  always show `#N/A` outside their own source's range — that is by design,
  not a defect; `MortalityByGenderAgeYear` itself must always show zero
  errors (and, per the "Important" note above, zero formulas).
- Rows beyond 2065 (the last year in the Eurostat extract) are not
  extrapolated here; `Parameters.getMortalityProbability()` clamps to the
  nearest boundary year, so a run extending past 2065 continues to use the
  2065 rates.

## Updating with fresh source data

1. Fetch the refreshed extract from StatFin (tables 12ag/11re) or Eurostat
   (proj_25naasmr, `projection=BSL`, `unit=NR`, `geo=FI`).
2. Paste it directly into the matching raw sheet
   (`StatFin_12ag_Kuolleet`/`StatFin_11re_Vaesto`/`Eurostat_proj25_ASMR_FI`),
   keeping the existing `Key`/`Gender`/`Age` column layout and the header row
   of year values — only the data columns change. Adding *new* years (either
   extending 2065 forward, or extending 2025/1980 if StatFin/Eurostat ever
   revise their own coverage) means adding the same new year columns, in the
   same positions, to `ObsMortalityByGenderAgeYear`,
   `PredMortalityByGenderAgeYear` and `MortalityByGenderAgeYear` as well —
   the three output sheets do not pick up new columns automatically, only
   new *values* in existing ones.
3. Save. Excel/LibreOffice recalculates on every edit by default; if
   calculation mode has been set to Manual, force one with F9. Check
   `MortalityByGenderAgeYear` specifically has zero formula errors at this
   point — see `CLAUDE.md`'s "Excel Formula Conventions" section for the
   general rules this file follows (always exact-match `MATCH`/`VLOOKUP`,
   check the Java-facing sheet specifically, don't write literal error-code
   strings into documentation cells).
4. **Bake `MortalityByGenderAgeYear` back to plain values before committing**
   (select the sheet's data range, copy, paste special → values only, over
   itself) — see the "Important" note above for why a live formula in this
   one sheet makes every mortality lookup fail at runtime even though the
   workbook looks correct in Excel/LibreOffice. Re-check zero formula errors
   *and* zero remaining formulas (e.g. Excel's Go To Special → Formulas, or
   `python3 -c "import openpyxl; ..."` counting `cell.data_type=='f'`) after
   pasting values, since a partial paste leaves some cells as formulas.
5. Replace the corresponding file under `../source_data_external/mortality/`
   with the fresh extract, so it stays a true record of what the workbook's
   numbers are currently based on (see "Sources" above).

(Step 4 is manual by design — see the "Important" note above for the open
`TODO` on whether a Stata script should ever automate it instead.)
