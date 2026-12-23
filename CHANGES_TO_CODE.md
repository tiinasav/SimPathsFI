# Koodiin tehdyt muutokset

Tähän dokumenttiin kirjataan kaikki SimPathsFI-repositoryyn tehdyt muutokset päivämäärineen. Muutokset kirjataan uusimmasta vanhimpaan.

Tämä julkinen fork alkoi 23.12.2026. Sitä edeltävän kehitystyön merkinnät 1–1056 (4.6.–23.12.2026) ovat yksityisessä arkistossa `tiinasav/SimPathsFIPrivate`. Koodin kommenttien ja dokumenttien viittaukset merkintöihin, joiden numero on enintään 1056, osoittavat sinne. Tutkijoille suunnattu yhteenveto siitä, mitä SimPathsFI on muuttanut SimPathsEU:ssa ja miksi, on tiedostossa [CHANGES_FI_EU.md](CHANGES_FI_EU.md).

---

## 2026-12-23 (1057)

**Alustava julkinen fork: FI:n työ SimPathsEU:n pohjan `e36727f` päälle haaraan `fi-preliminary` (käyttäjän päätös 23.12.2026).** Päivitystyö jatkuu tammikuussa 2027, jolloin haara yhdistetään SimPathsEU:n uusimpaan koodiin (`FORK_MIGRATION.md`).

- **Sisältö:** yksityisen arkiston tila `31ed117` (merkintä 1056) siirrettynä SimPathsEU:n commitin `e36727f` päälle. Tämä on sama pohja, jolta FI:n työ alkoi 4.6.2026.
  - FI:n omat uudet tiedostot (199).
  - FI:n aidot muutokset upstreamin tiedostoihin (30): `.github/workflows/SimPathsBuild.yml`, `.gitignore`, `CLAUDE.md`, `README.md`, muuttujakoodikirja, `input/DatabaseCountryYear.xlsx`, `input/system_bu_names.xlsx`, `input_processing/01_key_function_income_thresholds_from_EUROMOD_2018.do` ja 22 Java-tiedostoa (FI:n maakohtaiset muutokset, ks. `CHANGES_FI_EU.md`).
- **Ei tuotu (käyttäjän päätökset 23.12.2026):**
  - aiempi `CHANGES_TO_CODE.md`, `input_processing/labour_supply/arkisto/`, käsikirjoituksen liitetaulukot `documentation/manuscript/` ja niiden build-skripti `tools/build_ls_supplementary_tables.py`;
  - kansiosta `input_processing/data_preprocessing/`: GESISin 80 vuosiskriptiä (`yearly_files/`), GESISin alkuperäinen `eusilcpanel_2020.ado`, kertakäyttöinen apuskripti `tmp_edit_dofiles.py` ja valmis väestötiedosto `totalpopulation_2006_2024.dta`. `eusilcpanel_loop.do` ei tarvitse niitä: se lukee CSV-tiedostot suoraan, ja väestötiedoston tekee `process_total_population_csv.do` repossa olevasta Eurostatin TSV:stä;
  - UK SimPathsin parametritiedostot `input_processing/regression_estimates/FI/reference_GB/`. Mallit 12–14 ovat mukana. Ilman näitä tiedostoja raportit 12B ja 13B ohittavat FI–UK-vertailukuvan ja kertovat siitä raportissa;
  - FI:n työdokumentaatio `documentation/`-kansiosta (104 tiedostoa: `REGRESSIOTARKISTUS_FI.md`, `TERVEYSMALLIT_FI.md` ja kuvat) ja kuvat tekevät työkalut `tools/figures/` (12). Upstreamin omat neljä tiedostoa jäivät `documentation/`-kansioon. Muuttujakoodikirjaan jäi FI:n rivi välilehdelle `Country Specific Vars`;
  - `analysis/` kokonaan (22 tiedostoa: R-paketti SimPathsR ja StatFin 115c -raportti). SimPathsEU:ssa ei ole `analysis/`-kansiota.
- **Ei tuotu, koska ne ovat muiden maiden tiedostoja:** PL:n työn tarjonnan skriptien kopiot `input_processing/labour_supply/do-files/` ja `input_processing/data_construction/FI/07_version_comparison_PL.do`. `input_processing/labour_supply/README.md`:n alkuun lisättiin huomautus, mistä PL:n alkuperäiset löytyvät.
- **Upstreamin versioina pysyivät:**
  - 17 tiedostoa, joita FI:n kansioiden nimenmuutos muutti vain sivuvaikutuksena: EL:n, HU:n ja IT:n `01_employment_shares_initpopdata.do`, PL:n `DoFilesTargets`-skriptit (7), `90_cleaning_excel_inputs.do`, `93_generate_lag_structure_full.do`, PL:n kaksi master-skriptiä, validoinnin kaksi PL-masteria ja integraatiotesti `RunSimPathsIntegrationTest.java`;
  - `pom.xml` ilman THL:n sisäistä Maven-repoa (build toimii ilman sitä);
  - 34 tiedostoa, jotka erosivat pohjasta vain rivinvaihdoiltaan.
- **Vastaavat muutokset:** polkujen mallista poistettiin globaalit `path_eusilc_dta_FI` ja `path_gesis_logs_FI`, joita vain GESISin vuosiskriptit käyttivät. 00A:n globaalirekisteri, `INPUT_PROCESSING.md`, `README.md`:n Data sources -taulukko, `EUROMOD_FI.md` ja `wb_coef_section_FI.do`:n otsikko päivitettiin vastaamaan. `INPUT_PROCESSING.md`:stä korjattiin samalla vanhentunut hakemistopuu ja maininta väestöskriptin kovakoodatuista poluista. README:n linkit regressiotarkistukseen, `analysis/`-kansioon ja StatFin 115c:hen poistettiin, ja README:n alun huomautus kertoo, että nämä ovat yksityisessä arkistossa. Työn tarjonnan README:stä poistettiin kuva ja maininta sen generaattorista.
- **README:** alkuun huomautus alustavasta versiosta (päivitystyö jatkuu tammikuussa 2027). Osio "GitHub workflow" kuvaa forkin haarat. "Subpages"-taulukossa kerrotaan, että lokin aiemmat merkinnät ovat arkistossa.
- **CLAUDE.md:** forkin haarat (`fi-preliminary` oletushaarana, `main` ja `develop` SimPathsEU:n omina tammikuuhun asti). Yksityisen historian haaroja ei koskaan pusketa tähän repoon. Lisäksi lokin merkintöjen 1–1056 sijainti.
- **Tarkistukset:**
  - `mvn -B clean package` testeineen: BUILD SUCCESS, 26 testiä, 0 virhettä (OpenJDK 21, kohde Java 19).
  - Haarassa ei ole käyttäjätunnusta, palvelinpolkuja, THL:n palvelinnimiä eikä salaisuuksia.
  - Datatiedostot ovat julkisia tilastoja (StatFin, Eurostat, ETK) tai mallin aggregaattitason syöttötiedostoja (`input/FI/*.xlsx`). EU-SILC- ja EUROMOD-mikrodataa ei ole, eikä FI:n harjoitusaineistoa.
