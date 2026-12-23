# retirement — Finnish Centre for Pensions (ETK) retirement statistics

## Files

| File | What it is |
|---|---|
| `elsi_k01_laji_20261002-114725.csv` | Raw extract as downloaded by tiinasav on 2026-10-02 from the ETK statistical database (tilastot.etk.fi), table "Työ- ja kansaneläkkeelle siirtyneet eläkelajeittain" (`elsi_k01_laji`). Persons resident in Finland ("Suomessa asuvat") who started an earnings-related or national pension, by year (2003–2025) and pension type, all ages, both sexes. Tab-separated, Windows-1252 encoding, CRLF line ends; `-` = zero, `..` = not available. Not edited. |
| `etk_new_retirees_FI.csv` | Derived from the raw file (one row per year, comma-separated, UTF-8), read by `regression_estimates/FI/07B_reg_retirement_summary_FI.do`. `-` and `..` counted as 0. |

## Columns of `etk_new_retirees_FI.csv`

| Column | Built from (ETK pension type) |
|---|---|
| `etk_own_excl_parttime` | "Omaeläke (pl. osa-aikaeläke ja ositt. varh. vanhuuseläke)" + "Osittainen varhennettu vanhuuseläke" = all own pensions except part-time pension (user decision 2026-10-02: part-time pension recipients left out) |
| `etk_own_excl_parttime_ppe` | "Omaeläke (pl. osa-aikaeläke ja ositt. varh. vanhuuseläke)" = also without the partial early old-age pension (available from 2017) |
| `etk_partial_early_oldage` | "Osittainen varhennettu vanhuuseläke" |
| `etk_oldage` | "Vanhuuseläke (pl. ositt. varh. vanhuuseläke)" |
| `etk_disability` | "Työkyvyttömyyseläke" |

## Use

`07B_reg_retirement_summary_FI.do` draws `etk_own_excl_parttime` (solid)
and `etk_own_excl_parttime_ppe` (dashed), in thousands, on a right-hand
axis over the "Retirement transition rate by year (drtren)" bars - an
external validation series. ETK gives counts, the bars a rate (share of the
at-risk population), so only the year-to-year pattern is comparable, not the
level. EU-SILC retirement is self-reported (`pl031` = retired); ETK counts
pensions started.

To update: download the same table again (all years, "Suomessa asuvat",
"Kaikki ikäluokat", "Molemmat sukupuolet", all pension types), keep the raw
file here under its own name, and rebuild `etk_new_retirees_FI.csv` the same
way.
