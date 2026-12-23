# partnership/ — marriages by age and sex (StatFin 121m)

**File:** `121m_avioliiton_solmineet_ika_2006-2025.csv`

**Source:** Tilastokeskus StatFin, `ssaaty/121m.px` — "Avioliiton solmineet iän (1-v.) ja aikaisemman siviilisäädyn mukaan, 2006-2025". Fetched 2026-12-11 through the PxWeb API (table updated 2026-05-07).

**Query:** all years and ages; Aikaisempi siviilisääty = `SSS` (total); Tiedot = `vm21_1` (men marrying, spouse of the other sex) and `vm21_2` (women marrying, spouse of the other sex). Columns: `vuosi`, `ika` (the table's age code: `SSS` total, `0-15`, single years `016`–`079`, `80-`), `miehet_puoliso_eri_sukupuolta`, `naiset_puoliso_eri_sukupuolta`.

**Feeds:** `statfin_marr_age_m_YYYY` and `statfin_marr_age_f_YYYY` in `input_processing/00A_master_conditions_FI_template.do`: the mean age of the men and women marrying in year YYYY, over single years of age, with the open classes `0-15` and `80-` counted as 15 and 82. The partner matching report (`regression_estimates/FI/10B_parametric_matching_process_summary_FI.do`) compares their difference with the mean age gap of the newly matched partners in EU-SILC.

**Caveats:**
- In an opposite-sex couple, the husbands' mean age minus the wives' mean age is the mean age gap within the couples. Here it is not exact: the table counts residents of Finland, so a marriage with a spouse living abroad has only one of the two, and the numbers of men and women differ by 1–5 %.
- Marriages only. The EU-SILC partnerships of script 10 are co-residential unions, mostly cohabitations.
