# Koodiin tehdyt muutokset

Tähän dokumenttiin kirjataan kaikki SimPathsFI-repositoryyn tehdyt muutokset päivämäärineen. Muutokset kirjataan uusimmasta vanhimpaan.

Tämä julkinen fork alkoi 23.12.2026. Sitä edeltävän kehitystyön merkinnät 1–1056 (4.6.–23.12.2026) ovat yksityisessä arkistossa `tiinasav/SimPathsFIPrivate`. Koodin kommenttien ja dokumenttien viittaukset merkintöihin, joiden numero on enintään 1056, osoittavat sinne. Tutkijoille suunnattu yhteenveto siitä, mitä SimPathsFI on muuttanut SimPathsEU:ssa ja miksi, on tiedostossa [CHANGES_FI_EU.md](CHANGES_FI_EU.md).

---

## 2026-12-23 (1071)

**`input/FI/VERSIONS.md` jätettiin pois alustavasta versiosta (käyttäjän päätös 23.12.2026).**

- Rekisterin historia viittaa yksityisen arkiston committeihin, haaroihin ja muutoslokin merkintöihin 1–1056, joita forkissa ei ole. Rekisteri aloitetaan forkissa uudelleen tammikuun ensimmäisessä luovutuksessa, kun regressiot on estimoitu uudelleen. Vanha rekisteri jää arkistoon.
- Maininnat päivitettiin:
  - `CHANGES_FI_EU.md`: linkin tilalla kerrotaan, että rekisteri on toistaiseksi arkistossa ja alkaa tässä repossa uudelleen tammikuussa 2027. Samalla lause "Every change … is in CHANGES_TO_CODE.md" kertoo nyt, että loki alkaa 23.12.2026 ja aiemmat merkinnät ovat arkistossa.
  - `CLAUDE.md`: dokumenttitaulukon rivi ja osion "Deployed Input Excels" alku.
  - `FORK_MIGRATION.md`: alustavan forkin kuvaus ja tammikuun lista.
  - `TODO.md`: kaksi mainintaa.
- Mikään skripti ei lue tiedostoa.

---

## 2026-12-23 (1070)

**README: alun huomautus sanoo myös "Under construction" (käyttäjän kysymys 23.12.2026).**

- Huomautuslaatikko otsikon alla alkaa nyt "**Under construction: this is a preliminary version. The update work continues in January 2027.**" Suomenkielinen rivi on "*Keskeneräinen, alustava versio. Päivitystyö jatkuu tammikuussa 2027.*"

---

## 2026-12-23 (1069)

**Kehityshaara ja avoimet haarat: ohjeet `CLAUDE.md`:hen (käyttäjän päätös 23.12.2026).**

- Kehityshaara: tammikuun 2027 yhdistämisestä alkaen `develop` on FI:n kehityshaara. Kehitystyö pusketaan sinne, ja valmis työ siirretään `develop`ista `main`iin. Siihen asti FI:n työ on haarassa `fi-preliminary`. Nimi `develop` on sama kuin upstreamissa ja `CLAUDE.md`:n haaraluettelossa, ja tammikuun suunnitelma yhdistää `fi-preliminary`n juuri siihen.
- Avoimet haarat: uuden keskustelun alussa ja aina, kun haaroilla on tehtävän kannalta merkitystä (ennen yhdistämistä, puskua tai poistoa), Claude listaa avoimet haarat, joista puuttuu kehityshaaran viimeisin kehitys. Listasta jätetään pois `main`, `develop` ja upstreamista kopioidut haarat. Jokaisesta kerrotaan perustaja ja commitit, jotka kehityshaarasta puuttuvat, ja käyttäjältä kysytään, mitä haaralle tehdään.
- Osio "Git Workflow Notes": haara poistetaan, kun se sisältyy `develop`iin tai `main`iin (ennen tammikuuta `fi-preliminary`hin).
- `FORK_MIGRATION.md`: sama kehityshaaran malli tammikuun suunnitelmaan.
- `CLAUDE.md`:ssä ei ollut aiemmin ohjetta kysyä avoimista haaroista uuden keskustelun alussa.

---

## 2026-12-23 (1068)

**`CLAUDE.md`: työkieli ja tyyli omaksi osiokseen, haaraohjeet lyhyemmiksi (käyttäjän päätökset 23.12.2026).**

- Osio "Labour supply terminology" poistettiin kokonaan. Sen tilalla on ennen osiota "Documentation Structure" uusi osio "Working Language and Style": projektin työkieli on englanti, ja lauseiden pitää sopia tieteelliseen projektiin mutta olla selkeitä ja yksinkertaisia.
- Osio "Branch names show their founder" on nyt "Branches and commits":
  - Poistettiin ohje, jonka mukaan itse tehdyn haaran nimi alkaa perustajan etunimellä. Haarat ovat yleensä Claude Code -istuntojen haaroja (`claude/<words>-<id>`), joiden nimeä ei valita.
  - Perustaja kirjoitetaan haaran ensimmäiseen commit-viestiin (`Branch founder: Tiina Sävilammi`), kuten ennenkin.
  - Uusi ohje: haaroille ja commiteille lyhyet ja selkeät nimet ja otsikot.
- `FORK_MIGRATION.md`:n vaiheen 7 esimerkkinimi `jussi/feature-education-validation` jäi ennalleen: se on suunnitelma yhdelle käsin tehtävälle haaralle, ei yleinen sääntö.

---

## 2026-12-23 (1067)

**`CLAUDE.md`: osiosta "Labour supply terminology" poistettu lause "In Finnish text, never use the word *sinkku*" (käyttäjän pyyntö 23.12.2026).**

- Saman asian kertoo jo seuraava lause, joka nimeää otokset: puolisottomat, pariskunnat, joissa vain toinen on joustava, pariskunnat, joissa molemmat ovat joustavia, ja aikuiset lapset.

---

## 2026-12-23 (1066)

**`CLAUDE.md`: osio "Known build issue" lyhennetty (käyttäjän pyyntö 23.12.2026).**

- Virhe koskee vain GVFS/SMB-verkkolevyllä olevaa kopiota, joten useimpien käyttäjien ei tarvitse tietää siitä enempää. Osiossa on nyt oire, syy yhdellä lauseella ja ohjeet: rakenna kopiosta, jonka polussa ei ole kaksoispistettä, tai ohita testien käännös (`-Dmaven.test.skip=true`); `pom.xml`:ää ei muuteta.
- Pitkä kuvaus syystä on yksityisen arkiston `CLAUDE.md`:ssä.
- Osion otsikko pysyi samana, joten "Environment Topology" -osion viittaus siihen toimii.

---

## 2026-12-23 (1065)

**`CLAUDE.md`: GUI-ajo Build and Run -osioon (käyttäjän pyyntö 23.12.2026).**

- Uusi komento `java -jar singlerun.jar -c FI -s 2021 -g true` setup-komentojen jälkeen.
- Kommentti kertoo, ettei GUI-ajossa käytetä parametria `-Setup`: sen kanssa ohjelma vain rakentaa syöttötietokannan ja lopettaa ennen kuin GUI avautuu (`SimPathsStart.main`: `setupOnly` → "Setup complete, exiting.").
- Kommentti kertoo myös, että GUI-ajo käyttää viimeisimmän setupin tietokantaa sekä maata ja alkuvuotta (`input/DatabaseCountryYear.xlsx`), joten setup ajetaan ensin.

---

## 2026-12-23 (1064)

**Kaksi Java-kommenttia upstreamin muotoon, ja `CLAUDE.md` kuvaa Linux-palvelimen neutraalisti (käyttäjän päätökset 23.12.2026).**

- `Person.java` (rivi 1359) ja `SimPathsModel.java` (rivi 503): `// Documentation: diagram "SimPathsFI education module - MR2"` on nyt `"SimPathsEU education module - MR2"` kuten upstreamissa. Kaavio on upstreamin dokumentaatiossa, ja yksityisen repon nimenvaihto oli muuttanut sen nimen (ks. 1063). Muutos koskee vain kommentteja.
- `CLAUDE.md`, osio "Environment Topology": lause "GitHub sync is not permitted on the Linux server for security reasons" on nyt "The Linux server has no GitHub access". Vanha lause kertoi työnantajan tietoturvakäytännöstä. Osion kohta "the security constraint" on nyt "it keeps the licensed data out of git".
- Jussista forkissa on vain etunimi (käyttäjän päätös: etunimi saa näkyä, sukunimi ei).
- **Tarkistus:** Maven-build ja testit menevät läpi.

---

## 2026-12-23 (1063)

**Julkistamista edeltävät tarkistukset: nimenvaihdon sivuvaikutus palautettu `01_key_function_income_thresholds_from_EUROMOD_2018.do`:ssa.**

- Skriptin varapolku oli yhä `/Users/pineapple/IdeaProjects/SimPathsFI_APR`. Yksityisen repon nimenvaihto SimPathsEU → SimPathsFI oli muuttanut upstreamin tutkijan konepolun. Rivi on nyt upstreamin muodossa (`SimPathsEU_APR`). `FORK_MIGRATION.md`:n mukaan nimenvaihdon sivuvaikutuksia ei tuoda forkkiin.
- Sama sivuvaikutus on kahdessa Java-kommentissa: `Person.java` ja `SimPathsModel.java`, `// Documentation: diagram "SimPathsFI education module - MR2"` (upstreamissa `SimPathsEU`). Niitä ei muutettu, koska Javaan ei kosketa ilman käyttäjän lupaa.
- Muut tarkistukset, ei muutoksia:
  - Forkin commitien tekijä on `Claude <noreply@anthropic.com>`. Commit-viesteissä ei ole sisäisiä nimiä tai polkuja.
  - Seuratuissa tiedostoissa ei ole THL:n palvelinnimiä, käyttäjätunnusta, sisäisiä kansioita eikä sähköpostiosoitteita. Ainoat konepolut ovat upstreamin omia PL-tiedostoissa.
  - Lisensoitua dataa ei ole: `input/FI/`:ssä ei ole EUROMOD- eikä alkupopulaatiotiedostoja. FI:n lisäämät datatiedostot ovat julkisia StatFin-, Eurostat- ja ETK-otteita kansiossa `input_processing/source_data_external/`. Yli 2 Mt:n tiedostot ovat upstreamin PL-harjoitusaineistoa.

---

## 2026-12-23 (1062)

**Alustavasta versiosta jätettiin pois 16 diagnostiikka- ja apuskriptiä (käyttäjän päätös 23.12.2026: "16").**

- Pois jätettiin:
  - `input_processing/`: `check_audit_fixes_FI.do`, `diag_activity_sources_FI.do`, `diag_donor_disability_FI.do` ja `diag_partner_conflict_FI.do`;
  - `diag_retirement_2018_FI.do` (aineistonrakennus) ja `diag_08_ot_test_FI.do` (regressiot);
  - työn tarjonnasta `test_id_match_euromod_panel_FI.do`, `em_unemp_vars_FI.py`, `em_var_readers_FI.py` ja viisi käsin ajettavaa diagnostiikkaa kansiosta `diagnostics/`;
  - `tools/euromod_donor_compare_FI.R` ja `tools/simpaths_run_diagnostics.R`.
- Mukana pysyvät kuusi diagnostiikkaa, jotka työn tarjonnan master ajaa ja joiden tulokset 11B-raportti näyttää.
- Tiedostot ovat yksityisessä arkistossa, eivät forkin historiassa: ne jätettiin pois jo ensimmäisestä commitista ennen puskua. Ne käydään läpi tammikuussa, ja tarpeelliset tuodaan arkistosta. Lista ja ehdotus jokaiselle on `FORK_MIGRATION.md`:ssä, kohdassa "Julkistamisen jälkeen".
- Mikään forkin skripti ei pysähdy niiden puuttumiseen:
  - master ajaa tunnistetestin vain, jos tiedosto on olemassa (muutos 1060);
  - 11B näyttää puuttuvan tuloksen kohdalla huomautuksen.
- Dokumenttien mainintoihin lisättiin "not in the preliminary version" tai "ei alustavassa versiossa": README (myös alun huomautus), `CHANGES_FI_EU.md`, `EUROMOD_FI.md`, `CLAUDE.md`, `TODO.md`, työn tarjonnan README ja `.gitignore`n kommentti. Koodin kommentteja ei muutettu.
- `TODO.md`:n R-työkalujen taulukossa sama merkintä lisättiin myös kansion `analysis/` riveille. Kansio jäi arkistoon jo aiemmin.
- **Tarkistus:** dokumenttien linkit toimivat. Merkinnättä jääneet maininnat ovat muutoslokissa, `FORK_MIGRATION.md`:n suunnitelmissa ja koodin kommenteissa.

---

## 2026-12-23 (1061)

**00A on nyt malli `00A_master_conditions_FI_template.do`. Jokainen ajaa siitä tekemäänsä omaa kopiota, jossa ovat omat polut (käyttäjän päätös 23.12.2026).**

- Repossa on `input_processing/00A_master_conditions_FI_template.do`. Sen alussa on uusi kohta YOUR OWN PATHS, jossa kuusi polkuglobaalia on esimerkkiarvoin (`/path/to/…`).
- Käyttäjä kopioi mallin nimelle `00A_master_conditions_FI.do` ja kirjoittaa kopioon omat polkunsa. Kopion nimestä poistetaan `_template` ennen ajoa. Kopio on `.gitignore`ssa.
  - Ohjeet ovat mallin otsikossa, README:n kohdassa "Your own paths", `EUROMOD_FI.md`:n kohdassa 2 ja `INPUT_PROCESSING.md`:ssä.
  - Kopio ei päivity, kun malli muuttuu. `git pull`in jälkeen kopio tehdään uudelleen.
- Polkuja ei enää lueta Statan PERSONAL-kansion tiedostosta `simpathsfi_paths_FI.do` (yksityisen arkiston merkintä 1056). Sen malli `simpathsfi_paths_FI_TEMPLATE.do` poistettiin.
- 00A pysähtyy, jos:
  - `path_repo_FI` ei vie repoon;
  - omaa kopiota ei ole, eli malli ajettiin sellaisenaan;
  - `dir_ind` on tyhjä tai yhä esimerkkiarvo.
- `eusilcpanel_loop.do` ja `process_total_population_csv.do` saavat polut nyt 00A:n globaaleista, joten 00A:n kopio ajetaan ensin samassa istunnossa. Ne ja `01B_fix_pl031_gap_FI.do` pysähtyvät, jos polku puuttuu tai on yhä esimerkkiarvo.
- Kommentit päivitettiin skripteihin 00C ja 00D.
- Dokumentaatio: README, `EUROMOD_FI.md`, `INPUT_PROCESSING.md`, `CLAUDE.md` ja `FORK_MIGRATION.md`. Kun dokumentti antaa 00A:lle polun repossa, polku on nyt mallin (README, `CHANGES_FI_EU.md` kahdesti, työn tarjonnan README ja `source_data_external/partnership/README.md`). Pelkkä nimi `00A_master_conditions_FI.do` jäi ennalleen, koska oma kopio on sen niminen. Tammikuun vaiheisiin lisättiin:
  - Linuxin verkkokansioon jäänyt yksityisen repon 00A korvataan kopiolla mallista;
  - kopio lisätään `sync_to_linux.bat`:n `/XF`-listaan.
- **Tarkistus:** `git check-ignore` jättää kopion pois ja ottaa mallin mukaan. Yksikään seurattu tiedosto ei osu sääntöihin. Dokumenttien linkit toimivat. Ei ajettu Statalla.

---

## 2026-12-23 (1060)

**`FI master-elast.do`: tunnistetesti ajetaan vain, jos sen tiedosto on olemassa (käyttäjän pyyntö 23.12.2026).**

- Master ajoi `test_id_match_euromod_panel_FI.do`:n tavallisella `do`-komennolla, joten työn tarjonnan ajo pysähtyi, jos tiedosto puuttui. Nyt testin voi jättää pois forkin minimaaliversiosta.
- Vain puuttuva tiedosto ohitetaan (`capture confirm file`). `capture noisily` olisi niellyt myös testin oman pysäytyksen.
  - Testi pysäyttää ajon (`exit 459`), jos terveys yhdistettäisiin väärältä paneeliaallolta. Tämä toimii edelleen.
- Jos tiedosto puuttuu, master tulostaa varoituksen. Silloin on tarkistettava käsin, että 00A:n `file_input` ja `ls_health_panel_year` kuuluvat yhteen.
- Ei ajettu Statalla. Rakenne `if _rc == 0 komento` / `else komento` on sama kuin muualla putkessa.

---

## 2026-12-23 (1059)

**`.gitignore`: putken tuloskansiot ja FI:n donoripopulaatio pois commiteista (käyttäjän pyyntö 23.12.2026).**

- FI:n Stata-putki kirjoittaa tuloksensa repon sisälle. Kansiot ovat `input_processing/data/`, `input_processing/log/`, `input_processing/graphs/` ja `input_processing/regression_estimates/FI/FI/`, ja raportit `input_processing/*.html` ja `input_processing/flag_descriptives.xlsx`.
  - Osassa kansioista on henkilötason EU-SILC- tai EUROMOD-aineistoa, esimerkiksi `FI_pooled_ipop.dta`, `diag_flat_income_persons.dta` ja kansio `data/euromod_ls`.
  - Mikään sääntö ei estänyt niitä päätymästä committiin, jos putki ajetaan git-kloonissa. Nyt ne ovat `.gitignore`ssa.
- Samaan lisättiin:
  - `reports/`, jonne `tools/simpaths_run_diagnostics.R` kirjoittaa raporttinsa;
  - `input/tax_donor_population_FI.csv`, jonka setup-ajo kirjoittaa EUROMOD-donoritiedostoista. Upstream jättää muiden maiden vastaavat tiedostot jo pois.
- Kohdistustavoitteet `input/FI/alignment_targets_*.xlsx`, joita `input/FI/DoFilesTargets/`-skriptit kirjoittavat, eivät ole säännöissä. Ne ovat käyttöön otettuja syöttötiedostoja.
- **Tarkistus:**
  - `git check-ignore` esimerkkipoluilla: säännöt osuvat jokaiseen tuloskansioon, mutta eivät skripteihin eivätkä `input/FI/`:n syöttötiedostoihin.
  - Yksikään seurattu tiedosto ei osu sääntöihin: `git ls-files -ci --exclude-standard` on tyhjä.

---

## 2026-12-23 (1058)

**`EUROMOD_FI.md` englanniksi ja tarkistettuna. Polut kirjoitetaan kaikissa dokumenteissa samalla tavalla (käyttäjän pyyntö 23.12.2026).**

- **`EUROMOD_FI.md` käännettiin englanniksi.** Kohtien numerot 1–9 ja kohdan 2 sudenkuoppien numerot pysyivät, koska skriptien kommentit viittaavat niihin. Tarkistuksessa korjattiin:
  - `TaxDonorDataParser.java:510` korvattiin menetelmän nimellä `constructAggregateTaxDonorPopulationCSVfile`, koska rivinumero oli vanhentunut (tarkistus on nyt rivillä 516). Virheilmoitus on nyt kokonaan;
  - `tools/euromod_donor_run_FI.R`: tuloskansio nimetään syötetiedoston mukaan (oikea setti `output_FI_2022_b1_2015_03_e2_fy`), ei aineiston. Skripti ei tarkista järjestelmä–aineisto-pareja pysähtyäkseen: se luettelee parittomat vuodet ja ajaa ne silti. Se pysähtyy, jos järjestelmä puuttuu mallista tai vuoden tiedosto on jo kansiossa (`OVERWRITE`);
  - viittaukset yksityisen arkiston lokimerkintöihin 937–943 poistettiin;
  - koneiden polut (`/home/<käyttäjä>/…`, `~/EUROMOD/malli`, reticulaten miniconda-polku), ryhmälevyn kansion nimi, build-peilin polku ja ajon tunniste poistettiin. Kansiot ovat nyt asetusten niminä;
  - `.Rprofile`-vinkki lukee Pythonin polun ympäristömuuttujasta `SIMPATHSFI_PYTHON`;
  - viittaus `CLAUDE.md`:n kohtaan "Data access" korvattiin README:n osiolla "Data access and sharing".
  - Oikeiksi todettiin `euromod` 0.2.11:n lähdekoodista sudenkuopat 2–4, EM3-muunnoksen virhelista, jota konnektori ei lue, ja DLL-tiedostojen kohde .NET Standard 2.0 (paketti on julkaistu myös Linuxille). Java-koodista todettiin oikeiksi donoritiedostojen yhdistäminen rivin paikan mukaan, `dct` harjoitustilassa, FI:n `drgn2`, `getEuromodOutputDirectory` sekä aikataulun luku `-Setup`issa, GUI:ssa ja valitsimella `--rewrite-policy-schedule`. Lisäksi tarkistettiin aikataulun vuodet 2011–2024, 00A:n `file_input`, `policy_year` ja `don_fy_suffix` sekä ympäristömuuttujien lukijat.
  - EUROMOD-mallin omia tietoja (järjestelmät, aineistot ja kohdan 9 parametrit) ei voitu tarkistaa ilman mallia. Ne jäivät päivättyinä havaintoina.
  - Lisättiin: `pythonnet` käyttää Linuxilla Monoa, ellei `PYTHONNET_RUNTIME=coreclr` ole asetettu; PyPI:n uusin versio joulukuussa 2026 on 0.5.1.
- **Polut dokumenteissa:**
  - README:n osio "Your own paths" on nyt ainoa luettelo polkuasetuksista. Sen taulukko kertoo kansion, Statan globaalin, ympäristömuuttujan ja lukijat.
  - Osio kertoo myös merkintätavan: repon sisäinen polku kirjoitetaan repon juuresta (`input/FI/EUROMODoutput/`), repon ulkopuolinen kansio asetuksen nimenä kulmasuluissa (`<path_eusilc_csv_FI>/<country>/<year>/`, `<SIMPATHSFI_EUROMOD_OUT>/output_<dataset>/`) ja koodiesimerkit oman kielensä syntaksilla.
  - README:n Data sources -taulukko (`$SIMPATHSFI_…` → `<SIMPATHSFI_…>`, ryhmälevyn kansion nimi pois), `INPUT_PROCESSING.md` ja polkujen mallin `simpathsfi_paths_FI_TEMPLATE.do` kommentti noudattavat sitä.
  - `CLAUDE.md`:hen lisättiin sääntö "Paths in documentation", ja yksi esimerkkipolku korvattiin sanallisella kuvauksella.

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
