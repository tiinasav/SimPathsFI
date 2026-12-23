# Siirtyminen SimPathsEU:n forkkiin

**Tila:** toteutetaan kahdessa osassa (käyttäjän päätös 2026-12-23): alustava julkinen fork
23.12.2026 ja yhdistäminen upstreamin uusimpaan versioon tammikuussa 2027 (ks. "Vaiheet").
**Päätetty:** 2026-09-15.
**Päivitetty:** 2026-12-22: uusi mittaus, koeyhdistäminen, upstreamin muutokset joihin FI:n
pitää sopeutua, rästin tila ja julkistamista edeltävät tarkistukset. 2026-12-23: kaksi osaa,
vanhan osoitteen vaara, forkkiin tulemattomat tiedostot ja polkujen parametrisointi.

SimPathsEU:n README ohjeistaa forkkaamaan repositoryn. Näin ei tehty alun perin, koska
keskeneräistä työtä ei haluttu julkiseksi repoksi — julkisen repon fork on aina julkinen,
eikä forkin näkyvyyttä voi rajoittaa alkuperäistä tiukemmaksi. Päätös oli perusteltu.
Kun ensimmäinen toimiva FI-versio on käsillä, siirrytään aitoon forkkiin.

Aito fork tarvitaan kahdesta syystä: `git merge upstream/develop` toimii natiivisti
(nykyisillä repoilla ei ole yhteistä historiaa, joten merge ei onnistu lainkaan), ja
GitHub hyväksyy pull requestin vain saman fork-verkoston sisältä.

---

## Valittu tapa: uusi fork, nykyinen repo yksityiseksi arkistoksi

Harkittiin myös nykyisen 609 commitin historian juurruttamista forkin päälle
(`git replace --graft` + `git filter-repo`). Se olisi teknisesti mahdollista, koska
haarautumispiste tunnetaan tarkasti — **upstreamin commit `e36727f` (2026-05-13)**, jonka
kanssa SimPathsFI:n `Initial commit` `a9b7aa7` on tavu tavulta identtinen rivinvaihtoja
lukuun ottamatta. Tästä kuitenkin luovuttiin: se julkaisisi koko keskeneräisen
työhistorian, mikä on juuri se asia jota alun perin vältettiin.

Nykyinen repo jää yksityiseksi ja säilyttää täyden historian. **Sitä ei poisteta** — se on
ainoa paikka jossa ne commitit ovat.

---

## Vaiheet

**Kaksi osaa (käyttäjän päätös 2026-12-23).**

- **Alustava fork, 23.12.2026.** FI:n työ tuodaan forkkiin upstreamin pohjan `e36727f`
  päälle haaraksi `fi-preliminary`, josta tehdään forkin oletushaara. Forkin `main` ja
  `develop` pysyvät upstreamin omina. README kertoo heti alussa, että versio on alustava
  ja päivitystyö jatkuu tammikuussa 2027.
- **Yhdistäminen, tammikuu 2027.** `fi-preliminary` yhdistetään forkin `develop`iin, Javan
  ristiriidat ratkaistaan muutos-Sheetin päätösten mukaan, ja oletushaara vaihdetaan
  yhdistettyyn haaraan.
- **Kehityshaara yhdistämisestä alkaen** (käyttäjän päätös 2026-12-23). `develop` on FI:n
  kehityshaara: kehitystyö pusketaan sinne, ja valmis työ siirretään `develop`ista `main`iin.
  Uuden keskustelun alussa kysytään, mitä tehdään avoimille haaroille, joista puuttuu
  viimeisin kehitys (`CLAUDE.md`, "Branches and commits").

Järjestys on merkitsevä. GitHub ohjaa vanhan nimen uuteen uudelleennimeämisen jälkeen,
**mutta ohjaus lakkaa toimimasta sillä hetkellä kun jokin toinen repo ottaa vanhan nimen.**
Kun fork nimetään `SimPathsFI`:ksi, vanha URL osoittaa siihen eikä arkistoon. Koska
omistamme molemmat, oikeudet eivät estä mitään: vanhalla osoitteella varustettu klooni
juttelisi huomaamatta väärälle repolle.

**Vaara: forkin luomisen jälkeen vanha osoite osoittaa julkiseen forkkiin.** GitHubin
repojen nimissä isot ja pienet kirjaimet ovat samoja, joten myös `tiinasav/simpathsfi`
osoittaa forkkiin. Klooni, jonka `origin` on yhä vanha osoite, puskisi yksityisen
historian julkiseksi.

- Kaikki yksityisen repon commitit ja puskut tehdään ennen uudelleennimeämistä.
- Windows-kloonin `origin` päivitetään heti uudelleennimeämisen jälkeen (vaihe 2).
- Jussille kerrotaan ennen uudelleennimeämistä. Hän päivittää oman klooninsa `origin`in
  samalla komennolla eikä puske vanhaan osoitteeseen.
- Claude Code -istuntojen haarat, kuten `claude/zen-brahmagupta-xj3rcu`, sisältävät
  yksityisen historian. Niitä ei koskaan pusketa forkkiin. Forkkiin pusketaan vain
  `fi-preliminary` ja myöhemmin forkissa tehdyt haarat.

1. **Nimeä yksityinen repo uudelleen**: `tiinasav/SimPathsFI` → `tiinasav/SimPathsFIPrivate`
   (Settings → General → Repository name). Issuet, PR:t ja asetukset seuraavat mukana.

2. **Päivitä Windows-kloonin `origin` heti perään** — ennen vaihetta 3. Windows-klooni on
   ainoa git-työkopio, joten yksi komento riittää:
   ```
   git remote set-url origin https://github.com/tiinasav/SimPathsFIPrivate
   git remote -v
   ```

3. **Forkkaa `simpaths/SimPathsEU`.** Ota rasti pois kohdasta *"Copy only the main branch"*
   (`develop` tarvitaan, se on haara jolta työ haarautuu) ja aseta repositoryn nimeksi
   `SimPathsFI` suoraan fork-ikkunassa.

4. **Kytke Issues päälle uudessa forkissa.** Forkeissa ne ovat oletuksena pois päältä, ja
   sekä `README.md` että `CLAUDE.md` ohjaavat data-pyynnöt GitHub-issueihin.

5. **Windows-hakemistot** (tammikuussa, kun työ siirtyy forkkiin): `sync_to_linux.bat`
   robocopioi kiinteästä polusta `C:\Users\<käyttäjä>\SimPathsFI\SimPathsFI`. Jotta
   skriptiä ei tarvitse muuttaa, nimeä nykyinen hakemisto esim.
   `C:\Users\<käyttäjä>\SimPathsFI-private-archive\` ja kloonaa uusi fork alkuperäiseen
   polkuun. Yksityinen arkisto ei tarvitse paikallista kloonia lainkaan.
   - **00A:n oma kopio** (käyttäjän päätös 2026-12-23): forkissa on vain malli
     `input_processing/00A_master_conditions_FI_template.do`. Linuxin verkkokansioon jää
     yksityisestä reposta vanha `00A_master_conditions_FI.do`, koska `sync_to_linux.bat` ei
     poista mitään. Korvaa se kopiolla mallista ja kirjoita omat polut kohtaan YOUR OWN PATHS.
     Poista kopion nimestä `_template` ennen ajoa.
   - Lisää `00A_master_conditions_FI.do` `sync_to_linux.bat`:n `/XF`-listaan. Muuten
     Windowsin kloonissa mahdollisesti oleva kopio kirjoittaisi Linuxin kopion päälle.

6. **Tuo FI-työ forkkiin** alla olevan periaatteen mukaan. FI:n tiedostot ovat tässä
   vaiheessa jo upstreamin kansiorakenteessa (ks. "Kansiorakenne: FI:n kansiot upstreamin
   muotoon"). Muiden maiden tiedostoja ei tuoda (ks. "Muiden maiden tiedostot ja upstreamin
   muutokset FI:n skriptien pohjiin").

   **Alustava fork (23.12.2026):**
   - Tee forkissa haara `fi-preliminary` FI:n pohjasta `e36727f`. Kopioi sille tuotavat
     tiedostot: FI:n omat uudet tiedostot ja FI:n aidot muutokset upstreamin tiedostoihin
     (ks. "Mitattu luokittelu"). Pidä rivinvaihdot samoina kuin pohjassa, jottei koko
     tiedosto näytä muuttuneelta.
   - Yksityiseen arkistoon jäävät (käyttäjän päätös 2026-12-23): `CHANGES_TO_CODE.md`
     (forkissa alkaa uusi loki, joka viittaa arkistoon), `input_processing/labour_supply/arkisto/`,
     käsikirjoituksen liitetaulukot `documentation/manuscript/` ja niiden build-skripti
     `tools/build_ls_supplementary_tables.py`. Forkkiin eivät tule myöskään PL:n kopiot
     `input_processing/labour_supply/do-files/` ja `07_version_comparison_PL.do` (ks. "Muiden
     maiden tiedostot ...").
   - Lisäksi arkistoon jäivät (käyttäjän päätökset 2026-12-23): kansiosta
     `input_processing/data_preprocessing/` GESISin 80 vuosiskriptiä (`yearly_files/`),
     `eusilcpanel_2020.ado`, `tmp_edit_dofiles.py` ja `totalpopulation_2006_2024.dta`, sekä
     UK SimPathsin parametritiedostot `input_processing/regression_estimates/FI/reference_GB/`,
     FI:n tiedostot `documentation/`-kansiosta (upstreamin omat neljä jäivät), `tools/figures/` ja
     `analysis/`. Jos arkistosta tuodaan myöhemmin muutoksia forkkiin, nämä jätetään edelleen pois.
   - Alustavasta versiosta jätettiin pois myös 16 diagnostiikka- ja apuskriptiä (käyttäjän
     päätös 2026-12-23). Ne käydään läpi tammikuussa: lista ja ehdotukset ovat kohdassa
     "Julkistamisen jälkeen".
   - Myös `input/FI/VERSIONS.md` jätettiin pois (käyttäjän päätös 2026-12-23). Sen historia
     viittaa arkiston committeihin, haaroihin ja muutoslokin merkintöihin 1–1056.
   - Pohjan versioina pidetään 17 tiedostoa, joita FI:n kansioiden nimenmuutos muutti vain
     sivuvaikutuksena (EL:n, HU:n, IT:n ja PL:n do-tiedostot, validoinnin PL-masterit,
     integraatiotesti), sekä `pom.xml` ilman THL:n Maven-repoa (build toimii ilman sitä).
   - Sisäiset polut parametrisoitiin ennen julkistamista (ks. "Ennen julkistamista
     tarkistettavaa").
   - `mvn clean package` testeineen ennen puskua. Forkkiin pusketaan vain `fi-preliminary`.
   - Aseta `fi-preliminary` forkin oletushaaraksi (Settings → General → Default branch).

   **Yhdistäminen (tammikuu 2027):**
   - Yhdistä `fi-preliminary` `develop`iin (`git merge`). Koska haaran pohja on `e36727f`, git yhdistää
     kolmesta versiosta: kun FI ja upstream ovat muuttaneet samaa tiedostoa eri kohdista,
     molempien muutokset säilyvät. Vain päällekkäiset kohdat jäävät ratkaistaviksi. Jos FI:n
     tiedostot kopioitaisiin suoraan `develop`in päälle, FI:n versio kumoaisi hiljaa
     upstreamin muutokset niihin.
   - Koeyhdistämisessä 2026-12-22 ristiriitoja jäi 22 tiedostoon, niistä 15 Java-tiedostoon
     (ks. "Koeyhdistäminen 2026-12-22").
   - Java-tiedostojen ristiriitojen ratkaisut ovat Java-muutoksia, joten ne sovitaan
     käyttäjän kanssa (`CLAUDE.md`).
   - Ennen jatkamista: `mvn clean package` testeineen, sitten Linuxilla FI:n Setup ja lyhyt
     ajo.
   - Sen jälkeen tehdään FI:n puolen sopeutukset (ks. "Upstreamin muutokset, joihin FI:n
     pitää sopeutua forkissa").
   - Vaihda forkin oletushaara yhdistettyyn haaraan ja päivitä README:n alun huomautus.
   - Polkujen ajotesti, kun Stata on taas käytössä: 00A:n oma kopio (mallista
     `00A_master_conditions_FI_template.do`) ja `eusilcpanel_loop.do`.

7. **Siirrä Jussin haara `claude/dazzling-planck-i94vlj` forkkiin omana haaranaan**
   (käyttäjän päätös 2026-12-22). Haara on Jussin, joten kerro hänelle ennen siirtoa.
   - Nimi kertoo perustajan, esim. `jussi/feature-education-validation`. Haara tehdään
     forkin `develop`ista tammikuun yhdistämisen jälkeen.
   - Sisältö: kaksi committia, `22e615a` (7.12.) ja `b41752a` (8.12.):
     - validointiskripti `04_02b_plot_education_by_age_statfin_FI.do`;
     - StatFinin taulukko 12bq kansiossa
       `input_processing/source_data_external/education_attainment/`;
     - rivit README:n "Data sources" -taulukkoon ja tiedostoon
       `source_data_external/README.md`;
     - CHANGES-merkinnät 736–737.
   - Haara lähti 4.11. tilanteesta (`7851fe6`), joten committeja ei voi siirtää
     sellaisinaan. Ne tehdään uudelleen forkin pohjalle:
     - uudet tiedostot siirtyvät sellaisinaan;
     - README-rivit lisätään käsin;
     - CHANGES-numerot 736–737 ovat nykyisessä repossa muussa käytössä, joten merkinnät
       numeroidaan uudelleen.
   - Upstream on siirtänyt simulaation validoinnin kansioon
     `validation/02_simulation_validation_graphs/<maa>/do_files/` (tarkistettu 2026-12-22,
     `main` `24236fc`). Skriptin paikka forkissa päätetään sen mukaan.
   - Julkiseen repoon sopivuus tarkistettu 2026-12-22: skriptissä ei ole sisäisiä polkuja
     eikä palvelinnimiä, ja taulukko on julkista StatFin-dataa.
   - Alkuperäinen haara jää yksityiseen arkistoon.

---

## Periaate: vain aidot FI-muutokset tuodaan

Forkissa upstreamin tiedostot ovat valmiina — niitä ei committoida eikä poisteta. Poisto
olisi itsessään poikkeama, joka konfliktoisi joka kerta kun upstream koskee tiedostoon.

> **Tuo forkkiin vain ne tiedostot, joissa FI:llä on aito sisältömuutos.
> Kaikki muut jäävät upstreamin versioon koskemattomina, tavu tavulta.**

Tämä ratkaisee rivinvaihto-ongelman itsestään: FI:n LF-versio ei koskaan ylikirjoita
upstreamin CRLF-versiota, eikä pysyvää koko tiedoston kokoista eroa synny.

### PL:n ja validoinnin do-tiedostot jätetään alkuperäiseen muotoonsa

Käyttäjän päätös 2026-09-15: PL:n do-tiedostot jätetään sellaisiksi kuin ne upstreamissa
ovat, rivinvaihdoista riippumatta, koska **niitä ei käytetä Suomen implementaatiossa**.
Sama koskee `validation/02_simulation_validation/do_files/`-puuta. (Upstream on sittemmin
siirtänyt sen kansioon `validation/02_simulation_validation_graphs/<maa>/do_files/`.)

Huomaa kuitenkin, ettei tätä pidä yleistää koko `input/PL/`-hakemistoon: FI:n omat
regressioraportit (`0XB_reg_*_summary_FI.do`) **lukevat PL:n käytössä olevia
`input/PL/reg_<model>.xlsx`-työkirjoja** FI-vs-PL-vertailukuvaajia varten. Ne ovat
Excel-tiedostoja eivätkä do-tiedostoja, ja ne tulevat forkin mukana muuttumattomina —
mutta `input/PL/` ei siis ole käyttämätön hakemisto.

---

## Mitattu luokittelu

**Mittaushetki 2026-12-22. FI `c655488` (`claude/zen-brahmagupta-xj3rcu`) vs. SimPathsEU
`develop` `2f6b6c3` (19.12.2026). Yhteinen lähtökohta `e36727f`.** Upstreamin `main`
(`24236fc`, 21.12.2026) on sama kuin `develop` yhtä yhdistämiscommittia lukuun ottamatta.
Luvut muuttuvat molempien puolten kehittyessä — **aja mittaus uudelleen ennen muuttoa**
(skripti alla).

| | 15.9.2026 | 22.12.2026 |
|---|---|---|
| Yhteisiä polkuja | 485 | 372 |
| — identtisiä (sama blob) | 420 | 260 |
| — eroaa vain rivinvaihdoista | 27 | 0 |
| — eroaa oikeasti sisällöltä | 38 | 112 |
| Vain FI:ssä | 196 | 567 |
| Vain upstreamissa | 18 | 733 |

Syyskuun mittaus: FI `5c354c9` vs. `develop` `1dab801`.

Luvut muuttuivat enimmäkseen upstreamin takia. Upstream on siirtänyt maakohtaiset skriptit
muotoon `<aihe>/<maa>/`, lisännyt Espanjan (ES) ja jakanut tulostilastot uusiin luokkiin.
Siirretty tiedosto näkyy nyt kahdesti: "vain FI:ssä" vanhassa paikassa ja "vain upstreamissa"
uudessa. Myös syyskuun 27 rivinvaihtoeroa poistuivat näin: upstream on siirtänyt tai muuttanut
ne tiedostot.

### Vain FI:ssä (567)

- **464 FI:n omaa uutta tiedostoa.** Ne tuodaan forkkiin, paitsi:
  - työn tarjonnan PL-kopiot (20 tiedostoa, `input_processing/labour_supply/do-files/`);
  - `input_processing/data_construction/FI/07_version_comparison_PL.do`, joka on upstreamin
    PL-tiedoston identtinen kopio;
  - mahdollisesti `input_processing/labour_supply/arkisto/` (18 tiedostoa, ks.
    kansiotaulukko).
- **103 pohjan tiedostoa, jotka upstream on sittemmin siirtänyt tai poistanut.** FI:llä ne ovat
  yhä vanhassa paikassa. Forkissa ne ovat upstreamin uusissa paikoissa, eikä FI:n kopioita
  tuoda. FI on muuttanut näistä 14:ää:
  - **12 pelkkää nimenvaihdon sivuvahinkoa** (`dfbb4f8`, ks. alla): 7 tiedostoa kansiosta
    `input/PL/DoFilesTargets/`, `90_cleaning_excel_inputs.do`,
    `93_generate_lag_structure_full.do`, `data_construction/PL/00_master_data_set_construction_PL.do`,
    `validation/02_simulation_validation/do_files/00_master_simulation_validation_PL.do` ja
    `RunSimPathsIntegrationTest.java` (kommentti). Ei tuoda.
  - **2 aitoa FI-muutosta.** Ne tehdään forkissa uudelleen upstreamin uuteen paikkaan:
    - `input_processing/01_key_function_income_thresholds_from_EUROMOD_2018.do`: FI lisättiin
      4.12.2026. Upstream siirsi skriptin kansioon `input_processing/key_function_thresholds/`
      ja muutti sen polkuja (`8e12f03`, 21.10.2026).
    - `src/main/java/simpaths/data/statistics/Statistics2.java`: FI:n korjaus 12.10.2026
      (CHANGES 652–653). Kokoaikatyö alkaa rajasta (`>=`, oli `>`), ja osa-aikatyötä on yli 0
      tuntia (oli yli 1). Upstream poisti luokan, kun se jakoi tulostilastot aihealueittain
      (`43e716a`, 24.8.2026). Sama koodi on nyt tiedostossa `AgeBandAggregates.java` (rivit
      99–101), yhä vanhassa muodossa. Korjaus tehdään sinne. Se on Java-muutos, joten se
      sovitaan ensin käyttäjän kanssa. Ks. myös `TODO.md`, kohta "Statistics2".

Nimenvaihto `dfbb4f8` ("Rename SimPathsEU to SimPathsFI throughout the project") ajoi korvauksen
koko puuhun ja osui myös muiden tutkijoiden omiin konepolkuihin (`/Users/pineapple/…`,
`/Users/ashleyburdett/…`). Ne polut eivät osoita minnekään kenenkään koneella. Mukana on PL:n
do-tiedostoja, eli sama, minkä `CLAUDE.md` kieltää ("Never modify Poland's do-files").
Sivuvahinko, ei tahallinen muokkaus. **Näitä tiedostoja ei tuoda forkkiin**, jolloin asia
korjaantuu itsestään.

### Oikeasti eroavat (112)

**7 — vain FI on muuttanut.**
- 4 nimenvaihdon sivuvahinkoa: EL:n, HU:n ja IT:n `DoFilesTargets/01_employment_shares_initpopdata.do`
  ja `validation/01_estimate_validation/do_files/00_master_estimate_validation_PL.do`. Ei tuoda.
- 3 aitoa FI-työtä: `ComboBoxCountry.java`, `taxes/DonorKeys.java` ja
  `taxes/DonorTaxImputation.java` (vammaisuus donoriavaimessa, `46c238a`).

**78 — vain upstream on muuttanut.** Jätetään upstreamin versioon. Joukossa on 22
Java-tiedostoa, PL:n regressiot ja syötteet sekä `00_master_conditions_PL.do`. FI ei ole
muuttanut näitä vaan on jäljessä. **Jos FI:n versio vietäisiin forkkiin, se kumoaisi hiljaa
upstreamin muutokset.**

**27 — molemmat ovat muuttaneet** (syyskuussa 5):
- `input_processing/regression_estimates/PL/00_master_regression_estimates_PL.do`: FI:n
  puolella vain nimenvaihto. Otetaan upstreamin versio.
- `pom.xml`: FI:n ainoa muutos on THL:n sisäinen Maven-repositorio `thl.repo`. Käyttäjä päätti
  14.12.2026 poistaa sen forkin yhdistämisessä, ja build toimi Linuxilla ilman sitä
  (CHANGES 978–979). Otetaan upstreamin versio.
- `.github/workflows/SimPathsBuild.yml`: FI poisti JAR-tiedostojen tallennuksen (käyttäjän
  päätös, CHANGES 958). Tuodaan.
- `.gitignore`, `README.md` ja `CLAUDE.md`: tuodaan. README ja CLAUDE.md ovat FI:llä kokonaan
  omat dokumentit, joten niiden ristiriidat ratkaistaan FI:n hyväksi. Upstreamin muutoksista
  siirretään käsin se, mikä koskee myös FI:tä (esim. ajo-ohjeet).
- 3 Excel-tiedostoa: `documentation/SimPathsEU_Variable_Codebook.xlsx`,
  `input/DatabaseCountryYear.xlsx` ja `input/system_bu_names.xlsx`. Git ei yhdistä
  binääritiedostoja. Pohjaksi otetaan upstreamin versio, ja FI:n rivit ja sarakkeet lisätään
  siihen käsin.
- 18 Java-tiedostoa: `Parameters`, `SimPathsStart`, `SimPathsMultiRun`, `SimPathsModel`,
  `Person`, `BenefitUnit`, `TaxEvaluation`, enumit `Country`, `Labour` ja `Region`,
  `taxes`-paketin `IKeyFunction`, `KeyFunction`, `KeyFunctionHU2` ja `MatchFeature` sekä
  `taxes/database`-paketin `MatchIndices`, `MatchIndicesSet`, `TaxDonorDataParser` ja
  `TaxDonorParserTraining`.

**Netto forkkiin: 443 FI:n omaa uutta tiedostoa (464, joista pois 20 PL-kopiota ja
`07_version_comparison_PL.do`; luvussa on mukana arkiston 18 tiedostoa, joista päätetään
erikseen) ja aidot muutokset 29 upstreamin tiedostoon** (25 "molemmat"-tiedostoa ilman PL:n do-tiedostoa ja `pom.xml`:ää, 3
"vain FI" -Javaa ja avainfunktioskripti). `Statistics2.java`:n korjaus tehdään uuteen luokkaan.

### Koeyhdistäminen 2026-12-22

Vaiheen 6 tapa kokeiltiin scratch-kloonissa: haara `e36727f`:stä, jolle FI:n aidot muutokset
upstreamin tiedostoihin, yhdistettynä `develop`iin `2f6b6c3`. Mukana 30 tiedostoa: 25
"molemmat"-tiedostoa (ilman PL:n do-tiedostoa ja `pom.xml`:ää), 3 "vain FI" -Javaa,
avainfunktioskripti ja `Statistics2.java`.

- **8 yhdistyi itsestään:** `SimPathsBuild.yml`, `Region.java`, `MatchFeature.java`,
  `MatchIndices.java`, `TaxDonorParserTraining.java` ja 3 "vain FI" -Javaa.
- **22 ristiriitaa:**
  - 14 Java-tiedostoa, yhteensä 35 kohtaa: `BenefitUnit` 9, `Parameters` 7, `Person` 3,
    `TaxEvaluation` 3, `SimPathsStart` 2, `KeyFunctionHU2` 2 ja `TaxDonorDataParser` 2 sekä
    yksi kohta tiedostoissa `SimPathsMultiRun`, `SimPathsModel`, `Country`, `Labour`,
    `IKeyFunction`, `KeyFunction` ja `MatchIndicesSet`;
  - `Statistics2.java`: upstream poisti, FI muutti (ks. yllä);
  - `README.md` (2 kohtaa), `CLAUDE.md` (5), `.gitignore` (2) ja avainfunktioskripti (5);
  - 3 Excel-tiedostoa.
- Siisti yhdistyminen ei takaa, että koodi kääntyy ja toimii oikein. Sen kertovat vasta
  käännös, testit ja Linux-ajo.
- Git löysi avainfunktioskriptin siirron itse ja vei FI:n muutokset uuteen paikkaan.
  Ristiriidat syntyivät, koska upstream lisäsi Espanjan samoihin kohtiin, joihin FI lisäsi
  Suomen, ja muutti samoja polkurivejä. Ratkaisussa pidetään molemmat maat.

---

## Tiedostot, joita upstream vaatii jokaiselta maalta

Upstream on mittauksen jälkeen alkanut lukea maakohtaisia syötetiedostoja, joita FI:llä ei
ole. Forkissa FI tarvitsee omansa, tai ajo pysähtyy heti alussa. Mittausskripti ei paljasta
näitä: se vertaa polkuja, ja tällainen tiedosto puuttuu vain FI:n kansiosta.

- **`input/FI/state_pension_age.xlsx`** (tarkistettu 2026-12-22, SimPathsEU `main` `24236fc`
  ja `develop` `2f6b6c3`).
  - Upstreamin `Parameters.loadCountrySpecificParameters` lataa sen jokaiselta maalta luokalla
    `StatePensionAgeSchedule` ja pysähtyy, jos tiedostoa ei ole. Metodi ajetaan sekä Setupissa
    että simulaation alussa.
  - Upstream poisti samalla `FixedRetirementAge`-aikasarjan, jolla FI lukee eläkeiän nyt
    (`input/FI/scenario_retirementAgeFixed.xlsx`, välilehti `Retirement_age`).
  - Muoto: välilehti `State_pension_age`, sarakkeet `year`, `Male` ja `Female`, vuodet
    peräkkäin ilman aukkoja, iät kokonaislukuina väliltä 50–75. `Info`-välilehti kertoo lähteen
    ja pyöristyssäännön (kokonaiset vuodet alaspäin pyöristettyinä, samat kuin maan
    estimoinnissa).
  - FI:n `scenario_retirementAgeFixed.xlsx`:ssä on samat sarakkeet, vuodet 2010–2085
    peräkkäin, kokonaisluvut 63–69, ei kaavoja. Tiedoston voi siis tehdä siitä: arvot
    sellaisenaan, välilehti nimetään uudelleen ja Info kirjoitetaan upstreamin muotoon.
    Tarkistetaan ennen sitä, että FI:n iät noudattavat samaa pyöristyssääntöä kuin FI:n
    eläkemallin estimointi.
  - Uusi Excel kirjataan `input/FI/VERSIONS.md`:hen.
- **`input/<maa>/silc_lhw_distribution.xlsx` ei ole pakollinen** (tarkistettu 2026-12-22,
  `develop` `2f6b6c3`). Upstream lukee sen vain maille, jotka on lueteltu
  `Parameters.SILC_LHW_DISTRIBUTION_COUNTRIES`:ssä (nyt ES ja PL). Ks. seuraava osio.

---

## Upstreamin muutokset, joihin FI:n pitää sopeutua forkissa

Lisätty 2026-12-22 (upstreamin `develop` `2f6b6c3`). Nämä tulevat forkin mukana upstreamin
koodissa. Mittausskripti ei näytä niitä, koska FI ei ole muuttanut kyseisiä tiedostoja.

- **Tulostiedostojen nimet** (`43e716a`, 24.8.2026). Upstream jakoi Javan tulostilastot
  aihealueittain:

  | Ennen | Nyt |
  |---|---|
  | `Statistics1.csv` | `WealthIncomeStatistics.csv` |
  | `Statistics21.csv` | `DemographicStatistics.csv`, `HealthStatistics.csv`, `LabourStatistics.csv` ja osin `WealthIncomeStatistics.csv` |
  | `EmploymentStatistics1.csv` | `LabourStatistics.csv` |
  | `HealthStatistics1.csv` | `HealthByGender.csv` |
  | `AlignmentAdjustmentFactors1.csv` | `AlignmentStatistics.csv` |

  - Samalla poistettiin brittiläiset kalibrointitilastot (`labNoWork*`, `x*Avg`,
    `xToLeisureRatio`, `statYDisp*Avg`), ja `statYLab*Avg` on nyt
    `statYLabWeeklyPerWorker*Avg`.
  - FI:n R-paketti `analysis/SimPathsR` lukee vanhoja nimiä (`R/read.R`, `R/tidy.R`,
    `R/plot_demographics.R`, `README.md` ja `KAYTTOOHJE.md`). Se päivitetään forkin jälkeen.
  - `TODO.md`:n kohta "Statistics2" ratkeaa samalla: brittiläiset tavoitearvot poistuvat
    upstreamin mukana. Jäljelle jää tuntirajojen korjaus (ks. "Mitattu luokittelu").
- **Integraatiotesti maittain** (`f0b8177`, 21.8.2026). Upstreamilla on nyt
  `RunSimPathsPLIntegrationTest` ja `RunSimPathsESIntegrationTest` yhteisen luokan
  `SimPathsIntegrationTestBase` päällä, ja odotetut tulokset ovat kansioissa
  `expected_training_<maa>/`. FI:lle tehdään oma testi, kun FI:n harjoitusaineisto on repossa.
  Testi on Java-koodia, joten se sovitaan käyttäjän kanssa.
- **Tunnit EU-SILCin jakaumasta** (`8d9d34d`, 28.10.2026, luokka `SilcHoursDistribution`).
  Kun `USE_SILC_LHW_DISTRIBUTION` on päällä, toteutuneet tunnit arvotaan tuntiluokan sisältä
  EU-SILCin havaitusta jakaumasta (`input/<maa>/silc_lhw_distribution.xlsx`). Vain maille ES ja
  PL, joten FI ei tarvitse tiedostoa. Käyttöönotto FI:lle on mallipäätös, ja se tehdään
  forkissa omassa haarassa.
- **Alkupopulaation uusi sarake `demPartnerFirstYearFlag`** (Statan `new_rel`). Upstreamin
  Java lukee sen. Jos sarake puuttuu, `DataParser` lisää sen arvolla −9, joten FI:n nykyiset
  alkupopulaatiot toimivat. Upstreamin 05:n muut uudet sarakkeet eivät ole vielä upstreamin
  Javan käytössä. Kirjoittaako FI:n 05 sarakkeen, päätetään `CHANGES_FI_EU.md`:n osiossa 3.2.
- **Puuttuvat arvot 04:ssä.** Upstreamin 04 ei enää muuta joidenkin jatkuvien muuttujien
  puuttuvia arvoja nolliksi, FI:n 04 muuttaa. Forkissa tarkistetaan, miten upstreamin Java
  lukee näiden sarakkeiden −9:n ja tyhjän arvon.
- **Donorien aluesarake.** Upstreamin `DONOR_STATIC_VARIABLES` sisältää yhä `drgn1`:n. FI
  poisti sen ja lukee alueen maakohtaisesti (`Country.getRegionVariableName()`, ks.
  `EUROMOD_FI.md`). Tämä ratkaistaan `Parameters.java`:n yhdistämisessä.
- **Eläkeikä** tulee tiedostosta `state_pension_age.xlsx` (ks. edellinen osio).
- **Tuntirajat ovat nyt maakohtaisia parametreja** (lisätty 2026-12-23; upstreamin `84dd47a`
  20.10., `668f82f` 23.11. ja `ff04017` 9.12.2026). Java lukee ne maan `parameters.xlsx`:stä
  samaan tapaan kuin FI:n kokoaikarajan 35 nyt (merkintä 651). FI:n tiedostosta puuttuu kaksi:
  - `MAX_HOURS_PART_TIME` = 34. W1-palkkayhtälöiden osa-aikavaikutus annetaan tunneille 1–34,
    kuten FI:n 08:n `pt`. Jos arvo puuttuu, oletus on 35, ja tasan 35 tuntia saa
    osa-aikavaikutuksen. Virhe ei näy missään.
  - `MIN_HOURS_EMPLOYED` = 1, koska FI:n ensimmäinen tuntiluokka alkaa 1 tunnista. Jos arvo
    puuttuu, oletus on 6, ja `Parameters.checkLabourBandLimits` pysäyttää ajon alussa. Setup
    muuttaa myös ei-työllisiksi työlliset, joilla on vähemmän tunteja
    (`DataParser.marginalEmploymentRecode`). Arvo muuttuu, jos "alle 6 tuntia ei ole työtä"
    -päätös (`CHANGES_FI_EU.md`) koskee myös FI:tä.

  Lisäksi:
  - **`Labour.java`:** tuntiluokkien rajat ovat upstreamissa lukuja, koska enum voi latautua
    ennen kuin `parameters.xlsx` luetaan. FI:n `CATEGORY_FI_3` käyttää nyt kenttää
    `Parameters.MAX_LABOUR_HOURS_IN_WEEK`. Forkissa tehdään käyttäjän päätöksen mukaan
    (22.12., Muutoskohdat M94): ylin luokka saa ylärajaksi −1, jonka `getMaxHours` muuttaa
    arvoksi `MAX_LABOUR_HOURS_IN_WEEK` käyttöhetkellä, ja `checkLabourBandLimits` hyväksyy
    avoimen ylärajan. FI:n luokkien tunnisteet ovat 61–63, koska ES käyttää tunnisteita 51–55.
  - **`AgeBandAggregates.java`, rivit 99 ja 101:** FI:n `Statistics2`-korjaus tehdään uudelleen
    (Muutoskohdat M42–M43, ehdotettu sanamuoto Ehdotus-sarakkeessa). Kokoaikaraja tulee
    `parameters.xlsx`:stä, joten koodiin muutetaan vain vertailut.
  - **`668f82f` korjaa `TODO.md`:n kohdan "W1: Javan osa-aikakerroin `Pt` voi tulla palkkaan
    kahdesti":** `Pt` on W1-palkassa 0, ja `getHourlyWageRate` lisää osa-aikavaikutuksen
    vaihtoehdon tunneille. Samalla viivästetty palkka `labWageHrlyL1` on nyt edellisen vuoden
    toteutunut palkka, kuten Statan `l.lwage_hour`. Molemmat tulevat forkin mukana, kun
    `MAX_HOURS_PART_TIME` on FI:n tiedostossa.

- **Kaikki upstreamin Java-commitit on käyty läpi** (2026-12-23): 54 committia, joissa FI:n
  pohjan `e36727f` jälkeen muuttui `src/main/java`, mainin committiin `24236fc` asti. Jokainen
  on muutos-Sheetin välilehdellä **"EU:n muutokset"** (rivit U1–U54): mitä upstream muutti,
  vaikutus FI:hin ja mitä FI:n pitää tehdä forkissa.

  | Vaikutus FI:hin | Committeja |
  |---|---|
  | Vaatii toimia | 20 |
  | Hyöty: korjaa virheen, joka on myös FI:n koodissa (tulokset muuttuvat) | 13 |
  | Ei vaikuta | 21 |

  Välilehden sarake **Päätetty jo** kertoo, millä Muutoskohtien tai Excel-solujen rivillä asia on
  jo päätetty, ja sarake **Kommentoitavaa**, mitä rivillä on vielä päätettävää (11 riviä).
  Saman asian päätös tehdään vain yhdessä paikassa: FI:n omien muutosten rivit Muutoskohdissa
  ja Excel-soluissa, upstreamin uudet asiat EU-välilehdellä.

  Yllä olevaa listaa täydentävät nämä. Osa oli jo päätetty Sheetissä; se on merkitty kohtaan.
  - **Työn tarjonnan tulojen hintavuosi (U15, `fe7f03a`).** Upstream kertoo hyötymallin
    tulotermit kertoimella, joka muuntaa simuloinnin vuoden 2015 hinnat estimoinnin
    hintavuoteen. Vuosi luetaan avaimesta `LABOUR_SUPPLY_ESTIMATION_PRICE_YEAR`, jonka
    oletus on 2023. FI:n estimaatit ovat vuoden 2021 hinnoissa (`policy_year` `FI_2021`), joten
    FI:n `parameters.xlsx`:ään lisätään `LABOUR_SUPPLY_ESTIMATION_PRICE_YEAR` = 2021. Ilman
    avainta tulot kerrottaisiin luvulla 1,187, avaimella 1,061. FI:n nykyisessä Javassa
    kerrointa ei ole, joten tulot ovat simuloinnissa jo nyt noin 6 % pienemmät kuin
    estimoinnissa (`TODO.md`). Avaimen lisäys päätettiin 22.12. (Excel-solut 7, Muutoskohdat
    M60a); uutta on arvo 2021 ja nykyisen mallin ero.
  - **Sosiaalihuollon moduulin poisto kumoaa FI:n vammaisuustäsmäyksen hiljaa (U38,
    `7c77ec6`).** Upstreamin `taxWrapper` asettaa vammaisuuden aina nollaksi, ja
    `KeyFunctionHU2` käyttää vakiota `MATCH_ON_DISABILITY = false`. Forkissa pidetään FI:n
    versio (merkintä 999). Muuten simuloiduilla yksiköillä ei ole vammaisuutta, vaikka
    donoreiden avaimissa on, eikä siitä tule virheilmoitusta. Lisäksi FI:n lapsi-ikäparametrit
    lisätään upstreamin jäljelle jäävään `TaxEvaluation`-konstruktoriin. Päätetty jo 16.12.
    (Muutoskohdat M52 ja M110).
  - **Hoiva poistui donoriavaimesta (U39, `1a3f6df`).** Samat allekirjoitukset, joihin FI lisäsi
    lapsi-ikäparametrit (`IKeyFunction`, `KeyFunction`, `KeyFunctionHU2`, `TaxEvaluation`,
    `TaxDonorDataParser`, `MatchIndicesSet`). FI:n muutokset tehdään uusiin allekirjoituksiin,
    ja Setup ajetaan uudelleen, koska avainten numerointi muuttuu. Päätetty jo 22.12.
    (Muutoskohdat M53–M58, M84–M89, M103, M105–M106, M109, M119, M126 ja M128).
  - **Eläköitymisen kohdistustavoite mitataan 50 vuotta täyttäneistä (U41, `7c6f3f0`).** FI:n
    `01_retirement_targets_initpopdataFI.do` laskee osuuden kaikista. Skriptiin lisätään
    rajaus `MIN_AGE_TO_RETIRE` (50), ja `alignment_targets_retirement.xlsx` tehdään uudelleen.
    Muuten eläkekohdistus painaisi eläkeläisten osuuden liian alas.
  - **Kotoa muutto vain 18–45-vuotiaille (U8, `840cf52`).** Javan oletukset tulevat voimaan,
    koska FI:n `parameters.xlsx`:ssä ei ole avaimia `MIN_AGE_LEAVE_PH` ja
    `MAX_AGE_ADULT_CHILD`. FI:n P1 on estimoitu ilman ylärajaa. Ikärajan 45 päätös
    (`CHANGES_FI_EU.md`) koskee siis myös Javaa.
  - **Kaksi regressoria on lisätty sekä FI:ssä että upstreamissa** (`Ded_Dehsp_c4_Low_L1`, U5;
    `Dehsp_c4_Na_L1`, U46). Yhdistämisessä kumpikin pidetään vain kerran, muuten koodi ei
    käänny.
  - **GUI-ajon maantunnistus siirtyi metodiin `loadRecordedCountryAndYear` (U53, `f1652ca`).**
    FI-haara siirretään sinne. Muuten GUI-ajo pysähtyy virheeseen "Country not recognised".
    Päätös (M47–M48, OK sellaisenaan) ei muutu, vain paikka.
  - **Upstreamin korjaukset, jotka muuttavat FI:n tuloksia** (Hyöty-rivit): ekvivalenssiasteikko
    (`b8e69f2`), seitsemän regressorin määritelmä (`00935fd`, mm. U2:n `New_rel_L1` ja F1:n
    `FertilityRate`), tuloviidennekset (`5d47abd`, `71717f7`), viiveet henkilölle (`33137ee`,
    `14e3812`, `70ffeff`), `Elig_pen_L1_Sp` ja lasten ikäraja 17 (`55aa60b`), valinnan
    arviointi edustavilla tunneilla (`1101d44`) ja satunnaissiemenet (`bd8aade`). Forkin
    jälkeisiä tuloksia ei siksi voi verrata suoraan nykyisiin. Vertailuun tarvitaan
    ajo ennen forkkia ja heti sen jälkeen samoilla asetuksilla.

---

## Kansiorakenne: FI:n kansiot upstreamin muotoon

Lisätty 2026-12-22 (käyttäjän pyyntö). Upstream järjestää maakohtaiset skriptit nyt muotoon
`<aihe>/<maa>/`, esim. `labour_supply/PL/do-files/` (siirretty 21.10.2026),
`alignment_targets/PL/` (21.10.2026) ja `validation/02_simulation_validation_graphs/PL/`.
FI:n kansiot ovat vielä vanhassa muodossa. Polut eivät törmää, mutta forkissa FI:n tiedostot
olisivat eri paikoissa kuin muiden maiden.

**Milloin:** nykyisessä repossa juuri ennen vaihetta 1, omana committinaan, ei vasta
forkissa. Siirto voidaan silloin testata Linuxilla oikealla datalla ennen kuin forkin muut
muutokset (upstreamin uusi koodi) tulevat mukaan. Forkiin tiedostot tuodaan sitten valmiiksi
oikeisiin polkuihin.

### 1. Tarkistus

Upstreamin rakenne muuttuu, joten alla oleva taulukko tarkistetaan uudelleen juuri ennen
siirtoa:

```bash
git ls-tree -d -r --name-only upstream/develop input_processing validation
```

Taulukko on tehty upstreamin `main`in `24236fc` (21.12.2026) rakenteesta.

| FI nyt | Forkissa | Upstreamin vastine | Avoinna |
|---|---|---|---|
| `input_processing/data_construction/FI/` | `input_processing/data_construction/UID_construction/FI/` | `UID_construction/PL/` | – |
| `input_processing/regression_estimates/FI/` | ennallaan | `regression_estimates/PL/` | – |
| `input_processing/labour_supply/do-files_FI/` | `input_processing/labour_supply/FI/do-files/` | `labour_supply/PL/do-files/` | – |
| `input_processing/labour_supply/`:n FI-tiedostot (`test_id_match_euromod_panel_FI.do`, `run_euromod_fi.py`, `em_*_FI.py`, `README.md`) | `input_processing/labour_supply/FI/` | – | – |
| `input_processing/labour_supply/arkisto/` | `input_processing/labour_supply/FI/arkisto/` tai ei forkkiin | – | jäätkö arkiston yksityiseen repoon? |
| `input_processing/labour_supply/do-files/` (PL:n kopiot) | ei tuoda | `labour_supply/PL/do-files/` | – |
| `input/FI/DoFilesTargets/*.do` | `input_processing/alignment_targets/FI/` | `alignment_targets/PL/` | – |
| `00C_generate_time_series_factor_FI.do`, `00D_generate_projections_fertility_FI.do`, `projections_mortality_FI/` | `input_processing/time_series/FI/do_files/` | `time_series/PL/do_files/` (inflaatio, hedelmällisyys, kuolleisuus, väestöennuste, palkkakasvu) | – |
| `input_processing/data_preprocessing/` (`eusilcpanel_loop.do` ja vuositiedostot) | `input_processing/data_construction/SILC_panel_construction/FI/` | `SILC_panel_construction/2005_2023_panel/do_files/` (GESISin skriptit, ei maakohtainen) | alikansion nimi |
| `00A_master_conditions_FI.do` | `input_processing/`:n juuri, kuten nyt | `00_master_conditions_PL.do` juuressa | nimetäänkö `00_master_conditions_FI.do`:ksi? Nimi esiintyy lähes kaikissa skripteissä ja dokumenteissa. |
| `input_processing/`:n juuren `diag_*_FI.do` ja `check_audit_fixes_FI.do` | `input_processing/data_construction/UID_construction/FI/` (tai sen alikansio) | – | paikka |
| `input_processing/source_data_external/` | ennallaan | – | – |
| `input_processing/data_construction/FI/07_version_comparison_PL.do` | ei tuoda | `UID_construction/PL/07_version_comparison_PL.do` | identtinen kopio upstreamin PL-tiedostosta; `06_check_yearly_data_FI.do`:n kommentti viittaa siihen |
| `input_processing/`:n juuren upstream-tiedostot (`00_master_conditions_PL.do`, `01_key_function_income_thresholds_from_EUROMOD_2018.do`, `90_cleaning_excel_inputs.do`, `93_generate_lag_structure_full.do`, `key_function_income_thresholds_2018.xlsx`, `reg_estimates_PL_Cleaned/`, `reg_estimates_PL_toClean/`) | ei tuoda: tulevat upstreamilta sen nykyisiin paikkoihin | mm. `key_function_thresholds/` | FI:n muutos avainfunktioskriptiin tehdään uudelleen (ks. "Mitattu luokittelu") |
| FI:n validointi (ei vielä päähaarassa; Jussin skripti vaiheessa 7) | `validation/02_simulation_validation_graphs/FI/do_files/` | `.../PL/do_files/` | – |
| `tools/`, `documentation/` | ennallaan | – | – |

### 2. Muokkaus

1. Siirrot `git mv`:llä yhdessä commitissa, jossa ei ole muita muutoksia. Silloin
   `git log --follow` seuraa tiedostoja, ja commit-viesti listaa siirrot.
2. Polut päivitetään toisessa commitissa:
   - 00A:n polkuglobaalit: ainakin `dir_do` (`data_construction/FI`) ja `em_script`
     (`labour_supply/run_euromod_fi.py`). `dir_data`, `dir_scripts` ja `dir_reg_out` eivät
     muutu, koska `regression_estimates/FI/` pysyy paikallaan;
   - masterskriptien `do`-kutsut ja suhteelliset polut, esim. raporttien
     `$dir_scripts/../../../input/PL/...`;
   - Python-, R- ja muut työkalut, jotka viittaavat kansioihin (2026-12-22: 8 tiedostoa);
   - dokumentit (README:n hakemistopuu, CLAUDE.md, INPUT_PROCESSING.md, EUROMOD_FI.md,
     `labour_supply/README.md`, `CHANGES_FI_EU.md`). `CHANGES_TO_CODE.md`:n vanhoja
     merkintöjä ei muuteta: ne ovat historiaa.
3. Vanhat polut haetaan, ja jokainen osuma käydään läpi:
   ```bash
   git grep -n -E 'data_construction/FI|do-files_FI|data_preprocessing|DoFilesTargets|projections_mortality_FI|00C_generate|00D_generate' -- . ':!CHANGES_TO_CODE.md'
   ```
   2026-12-22 osumia oli noin 300 rivillä noin 100 tiedostossa.
4. **Linux:** `sync_to_linux.bat` ei poista mitään, joten vanhat kansiot jäävät verkkokansioon
   ja build-peiliin uusien rinnalle. Ne poistetaan käsin siirron jälkeen. Ennen poistoa
   tarkistetaan, ettei niissä ole dataa tai tuloksia: työdata on `input_processing/data/`ssa
   ja regressioiden tulokset `regression_estimates/FI/FI/`:ssa, eivätkä ne siirry. Samalla
   tarkistetaan, poistaako `sync_fi_build.sh` build-peilistä tiedostot, joita lähteessä ei
   ole.
5. **Testi:** ajetaan Linuxilla `00A`, aineistonrakennuksen ja regressioiden masterien alut
   (globaalien tarkistukset) sekä työn tarjonnan master `ls_debug_share`-osajoukolla. Vasta
   sitten edetään vaiheeseen 1.

---

## Muiden maiden tiedostot ja upstreamin muutokset FI:n skriptien pohjiin

Käyttäjän päätös 2026-12-22.

**Muiden maiden tiedostot kuuluvat upstreamille.** FI ei muokkaa, kopioi eikä tuo forkkiin
muiden maiden tiedostoja. Ne tulevat forkkiin upstreamin nykyisinä versioina, ja FI lukee ne
upstreamin polusta. Työn tarjonnan PL-skriptien kopiot (`input_processing/labour_supply/do-files/`)
ovat ainoa poikkeus: ne haettiin, koska FI:n pohjassa ei ollut näitä skriptejä. Niitä ei
tuoda forkkiin. FI:n skriptit eivät aja niitä; kolme kommenttia viittaa niihin, ja ne
päivitetään osoittamaan upstreamin polkuun ja committiin.

**Git ei tuo upstreamin muutoksia FI:n skripteihin.** `git merge upstream/develop` päivittää
vain upstreamin omat tiedostot, kuten PL:n skriptit. FI:n skriptit ovat eri tiedostoja, joten
upstreamin muutokset niiden pohjiin luetaan ja tuodaan käsin. Tämä koskee sekä jo kertynyttä
rästiä että tulevia muutoksia.

**Jokaisen upstreamin skriptistä tehdyn FI-skriptin otsakkeessa on kaksi tietoa:**
- `Based on:` upstreamin polku ja commit, josta skripti kopioitiin. Ei muutu koskaan.
  Aineistonrakennuksen, regressioiden ja `00A`:n pohja on `e36727f`, työn tarjonnan `1dab801`.
- `Upstream changes reviewed through:` upstreamin commit, johon asti kaikki muutokset pohjaan
  on käyty läpi ja niistä on päätetty. Seuraava läpikäynti alkaa tästä. Ilman tätä tietoa
  hylätyt muutokset tulisivat joka kerta uudelleen vastaan. Tieto lisätään vasta, kun
  kaikista muutoksista on päätetty.

**Jokainen upstreamin muutos luokitellaan:**
- **Virheen korjaus:** tarkistetaan, onko FI:n skriptissä sama virhe. Jos on, se korjataan
  heti.
- **Mallin tai menetelmän muutos:** käyttäjä päättää. Hyväksytyt toteutetaan forkissa omassa
  haarassa, koska ne muuttavat estimaatteja ja vaativat uuden ajon ja luovutuksen.
- **Koodin rakenne tai siistiminen:** ei toimenpiteitä. FI:n ei tarvitse seurata upstreamin
  koodirakennetta.
- **FI:llä on jo oma ratkaisu:** merkitään.

Päätökset kirjataan [CHANGES_FI_EU.md](CHANGES_FI_EU.md):hen kunkin alueen osioon "Changes
in SimPathsEU since our base".

**Rästi** (tilanne 2026-12-22, upstreamin `main` `24236fc`). Käydään läpi ennen forkkia, alue
kerrallaan. Kaikki neljä aluetta on nyt käyty läpi. Upstreamissa ei ole näihin pohjiin uusia
muutoksia käytyjen committien jälkeen (`main` `24236fc` ja `develop` `2f6b6c3`, tarkistettu
22.12.2026):

| Alue | FI-skriptejä | Upstreamin muutokset pohjan jälkeen | Tila |
|---|---|---|---|
| Työn tarjonta | 13 | 14.12.2026 (`1167c36`) | käyty läpi paitsi uusi palkan imputointivaihe; kolme päätöstä avoinna |
| Regressiot 00–10 | 11 | 27.11.2026 (`0a7013c`) | käyty läpi 22.12.2026; yksi virhe korjattu, neljä mallimuutosta päättämättä |
| `00A` (pohja `00_master_conditions_PL.do`) | 1 | 27.11.2026 (`0a7013c`) | käyty läpi 22.12.2026; viimeinen simulointivuosi 2024 ei vielä ajankohtainen, P1:n ikäraja 45 päättämättä (sama päätös kuin työn tarjonnassa ja regressioissa) |
| Aineistonrakennus 00–06 | 7 | 8.7. ja 27.11.2026 (`0a7013c`) | käyty läpi 22.12.2026; viisi virhettä korjattu 02:ssa (aja 02 alkaen uudelleen), noin 20 data- ja mallimuutosta päättämättä |

Päättämättömät muutokset on listattu `CHANGES_FI_EU.md`:ssä alueittain. Monet ovat yhteisiä
päätöksiä: esimerkiksi ikäraja 45 koskee työn tarjontaa, regressioita, `00A`:ta ja 02:ta, ja
"alle 6 tunnin työ ei ole työtä" sekä työn tarjontaa että 02:ta.

**Otsakerivit puuttuvat vielä.** Yhdessäkään FI-skriptissä ei ole vielä rivejä `Based on:` ja
`Upstream changes reviewed through:` (tarkistettu 2026-12-22). `Based on:` voidaan lisätä
heti kaikkiin 32 skriptiin (työn tarjonta 13, regressiot 11, aineistonrakennus 7 ja `00A`).
`Upstream changes reviewed through:` lisätään alue kerrallaan, kun alueen kaikista muutoksista
on päätetty.

---

## Ennen julkistamista tarkistettavaa

- **Lisensoitu data: puhdas.** Koko historia käyty läpi 2026-09-15: yhtään FI:n EU-SILC- tai
  EUROMOD-tiedostoa ei ole koskaan committattu, missään haarassa. Ainoat datatiedostot ovat
  PL:n training-aineistot, jotka ovat jo julkisia upstreamissa.
- **Sisäinen infrastruktuuri: parametrisoitu 2026-12-23** (käyttäjän päätös 2026-12-23).
  Ennen sitä 110 seurattua tiedostoa sisälsi palvelinpolkuja tai käyttäjätunnuksen: 95
  do-tiedostoa (80 EU-SILCin vuositiedostoa, `eusilcpanel_loop.do`,
  `process_total_population_csv.do`, 00A:n viisi polkua ym.), 8 markdown-tiedostoa, 4 R- ja
  2 Python-tiedostoa.
  - Stata lukee polut 00A:n omasta kopiosta `00A_master_conditions_FI.do`, jota ei commitoida
    (`.gitignore`). Repossa on malli `input_processing/00A_master_conditions_FI_template.do`
    esimerkkipoluin (käyttäjän päätös 2026-12-23; aiemmin samana päivänä polut luettiin
    Statan PERSONAL-kansion tiedostosta `simpathsfi_paths_FI.do`).
  - R ja Python lukevat polut ympäristömuuttujista (`EUROMOD_FI.md`, kohta 2).
  - Dokumenteissa polut ovat asetusten niminä (merkintätapa ja asetusten taulukko: README, "Your own paths").
  - Tarkistus: kun globaalien ja muuttujien tilalle sijoitetaan nykyiset arvot, jokainen
    polku on merkki merkiltä sama kuin ennen. Statan ajotesti tehdään tammikuussa.
  - THL:n palvelinnimiä on vain `CHANGES_TO_CODE.md`:ssä ja
    `pom.xml`:ssä. Kumpikaan ei tule forkkiin FI:n versiona.
- **`CHANGES_TO_CODE.md` jää yksityiseen arkistoon** (käyttäjän päätös 2026-12-23). Siinä on
  yli 1 000 merkintää keskeneräisen työn historiasta, eli juuri siitä, jonka julkaisemisesta
  luovuttiin (ks. "Valittu tapa"). Forkissa alkaa uusi loki, jonka alussa kerrotaan, että
  aiemmat merkinnät ovat arkistossa `tiinasav/SimPathsFIPrivate`. Tutkijoille suunnattu
  yhteenveto on `CHANGES_FI_EU.md`:ssä. Koodin kommenttien viittaukset merkintöjen
  numeroihin (53 tiedostoa) osoittavat siis arkiston lokiin.
- **Lisenssi** on jo EUPL-1.2, sama kuin upstreamilla.
- **Nimitörmäykset**: tarkistettu 2026-09-15, `tiinasav/SimPathsEU`- tai
  `tiinasav/SimPathsFIPrivate`-nimistä repoa ei ole.

---

## Julkistamisen jälkeen

- **Koulun päättämisikä vuosittain Javassa** (käyttäjän päätös 2026-12-22).
  - Tehdään forkin luomisen jälkeen omassa kehityshaarassa, esim.
    `tiina/feature-min-age-leave-education`, joka haarautuu forkin `develop`ista.
  - Suunnitelma: `TODO.md`, kohta "E1a/E1b: koulun päättämisen ikäraja vuosittaiseksi
    aikasarjaksi (Java)", ja muutos-Sheetin rivi M130. Toteutus seuraa upstreamin
    `StatePensionAgeSchedule`a: uusi luokka `MinAgeToLeaveEducationSchedule`, hakumetodi
    `Parameters.getMinAgeToLeaveEducation(year)` ja kuusi käyttökohtaa.
  - Ehdotus kirjoitettiin ja testattiin nykyisen repon Javaan. Forkissa uusi luokka ja sen
    testi käyvät sellaisinaan, mutta `Person.java`:n kopiokonstruktorin kohta tehdään
    upstreamin versioon: siinä eläkeikä luetaan `reachedStatePensionAge`lla, ei
    `FixedRetirementAge`lla.
  - Siihen asti simulaatio käyttää rajaa 16 kaikkina vuosina, vaikka E1a:n, E1b:n ja E2a:n
    otokset alkavat vuoden rajasta (16 vuoteen 2020, 17 vuonna 2021, 18 vuodesta 2022).
- **Kokonaiset EU-SILC-vuodet 2024 ja 2025** (käyttäjän päätös 2026-12-21).
  - Nykyisessä aineistossa vuosi 2024 on vajaa: aineisto ladattiin ennen
    kuin koko vuosi 2024 oli toimitettu EU-SILCiin. Esimerkiksi 21 612:sta
    vuoden 2024 henkilöstä 7 166:lta puuttuu kotitalous kotitalousrekisteristä
    (D-tiedosto).
  - Siksi 2024 kulkee aineistonrakennuksen 01–05 läpi, mutta se ei ole
    regressioissa eikä simulaatiossa. Regressiot käyttävät vuosia
    `first_sim_year − 1`–`last_sim_year` (2010–2023) ja alkupopulaatiot vuosia
    `first_sim_year`–`last_sim_year` (2011–2023). Perustelu on
    `00A_master_conditions_FI.do`:ssa `last_data_year`-globaalin jälkeen.
  - Julkistamisen jälkeen aineisto vaihdetaan julkaisuun, jossa vuodet 2024
    ja 2025 ovat kokonaisia. Silloin:
    - ajetaan `eusilcpanel_loop.do` uudella julkaisulla ja aineistonrakennus
      01–05 uudelleen;
    - nostetaan 00A:ssa `last_data_year` ja `last_sim_year` ja lisätään
      vuosisarjoihin puuttuvat vuodet (`fi_pop_YYYY`, `cpi_YYYY`,
      `avg_wage_YYYY` ym.);
    - päätetään `last_sim_year`, kun tiedetään, mitä viimeinen vuosi antaa:
      EU-SILCin tulot koskevat haastattelua edeltävää vuotta, joten
      viimeisen vuoden havaittu palkka puuttuu ja se imputoidaan;
    - estimoidaan regressiot uudelleen ja tuodaan uudet `reg_*.xlsx`-tiedostot
      `input/FI/VERSIONS.md`:n luovutusmenettelyllä;
    - EUROMODin vuoden 2025 luovuttajat (`fi_2025_std.txt`) ovat jo
      olemassa; lisätään vuosi 2025 `EUROMODpolicySchedule.xlsx`:ään.
- **Alustavasta versiosta pois jätetyt skriptit** (käyttäjän päätös 2026-12-23).
  - Alustavaan versioon otettiin skriptit, joita SimPathsin ajo, aineistonrakennus,
    regressiot, työn tarjonta tai niiden raportit tarvitsevat. Alla olevat 16 ovat
    diagnostiikkoja ja apuskriptejä, joita mikään forkin skripti ei tarvitse.
  - Ne ovat yksityisessä arkistossa (`tiinasav/SimPathsFIPrivate`) ja Linuxin
    verkkokansiossa, josta `sync_to_linux.bat` ei poista mitään. Forkin historiassa niitä ei
    ole, joten tarpeelliset tuodaan arkistosta.
  - Arkiston versioissa polkukommentit ovat muutosta 1061 edeltäviä. `diag_activity_sources_FI.do`
    ja `diag_retirement_2018_FI.do` mainitsevat tiedoston `simpathsfi_paths_FI.do`; vaihda
    maininnat muotoon "YOUR OWN PATHS in 00A", kuten muutos 1061 teki muille skripteille.
  - Forkin dokumenteissa niiden maininnoissa lukee "not in the preliminary version" tai
    "ei alustavassa versiossa". Koodin kommentit ja 11B-raportin teksti voivat yhä mainita
    niitä ilman merkintää.
  - Työn tarjonnan master ajaa tunnistetestin vain, jos sen tiedosto on olemassa
    (muutos 1060). Kuusi masterin ajamaa diagnostiikkaa ovat forkissa, koska 11B-raportti
    näyttää niiden tulokset.

  | Skripti | Mitä tekee | Ehdotus tammikuuhun |
  |---|---|---|
  | `input_processing/check_audit_fixes_FI.do` | Tarkistaa 21.–22.12.2026 korjaukset tallennetuista tuloksista (A1–A22) ja antaa avoimien päätösten koot (B1–B11). | Tuodaan. Statan ajotestin tarkistuslista: muutoksen 1049 korjauksia ei ole vielä ajettu. `CHANGES_FI_EU.md` viittaa siihen avoimissa päätöksissä (A21, B4, B10, B11). Voidaan poistaa, kun tarkistukset menevät läpi ja päätökset on tehty. |
  | `input_processing/diag_donor_disability_FI.do` | Eroavatko vammaistalouksien tulot muista donoreista samassa täsmäytyssolussa; imputointikoe Javan säännöillä. | Tuodaan. Peruste Java-muutokselle (donorhaun indeksikorjaus, vammaisuus donoravaimessa) ja käsikirjoituksen liitetaulukolle "Donor disability". Upstreamin mainissa (`24236fc`) sama hakuvirhe on yhä. Päivitettävä: lukee tiedostoa `scenario_retirementAgeFixed.xlsx`, jonka upstream poisti. |
  | `input_processing/diag_activity_sources_FI.do` | Toimintatilan lähteet `pl030`/`pl031`/`pl032` ja `rb210`/`rb211` vuosittain; Tilastokeskuksen luokittelumuutos ja työkyvyttömyysetuus. | Tuodaan, kun vuodet 2024–2025 lisätään. Muutoksen 1008 sääntö perustuu sen taulukoihin 6, 7 ja 9. |
  | `input_processing/diag_partner_conflict_FI.do` | Kotitaloudet, joiden saman vuoden kopiot ovat eri mieltä puolisoista (21.12.2026 pysähdys 03:ssa). | Ei tuoda (ehdotus). Korjauksen jälkeen ajo eteni regressioihin asti. 01:n tunnistetarkistukset 7–8 ja 03:n oma tarkistus pysäyttävät ajon, jos tilanne toistuu. |
  | `input_processing/labour_supply/test_id_match_euromod_panel_FI.do` | Tunnistetesti: EUROMOD-aineiston henkilöt paneelin aallolla `ls_health_panel_year`. | Käydään läpi. Ilman sitä mikään ei tarkista, että `file_input` ja `ls_health_panel_year` kuuluvat yhteen. |
  | `input_processing/labour_supply/em_unemp_vars_FI.py`, `em_var_readers_FI.py` | Mitä muuttujia ja vakioita EUROMODin politiikat lukevat (`EUROMOD_FI.md`, kohta 9). | Käydään läpi. |
  | `input_processing/labour_supply/do-files_FI/diagnostics/`: `ls_child_terms_L1L4_FI.do`, `ls_hours_definition_compare_FI.do`, `ls_hours_donor_panel_compare_FI.R`, `ls_selfreport_status_FI.do`, `ls_sim_benefits_by_model_FI.do` | Käsin ajettavat työn tarjonnan diagnostiikat. | Käydään läpi. |
  | `input_processing/data_construction/FI/diag_retirement_2018_FI.do` | Onko eläkkeelle siirtymisten piikki 2018 aineistonrakennuksen tuote. | Käydään läpi. |
  | `input_processing/regression_estimates/FI/diag_08_ot_test_FI.do` | Palkkayhtälöiden pitkien tuntien testi ja vertailu StatFinin tuntiansioihin 2021; oma raportti `wages_ot_test_FI.html`. | Käydään läpi. 00A:n globaalit `w08_sf2021_*` ovat sitä varten. |
  | `tools/euromod_donor_compare_FI.R` | Kahden donoriaineiston vertailu. | Käydään läpi. |
  | `tools/simpaths_run_diagnostics.R` | Yhden SimPaths-ajon diagnostiikka tulos-CSV:istä. | Käydään läpi. Lukee 00A:ta nimellä `00A_master_conditions_FI.do`, eli käyttäjän omaa kopiota. Vain se lukee ympäristömuuttujaa `SIMPATHSFI_BUILD`. |

- **`input/FI/VERSIONS.md`** jätettiin pois alustavasta versiosta (käyttäjän päätös 2026-12-23).
  Kun regressiot on estimoitu uudelleen ja uudet Excelit tuodaan, rekisteri aloitetaan forkissa
  uudelleen (`CLAUDE.md`, "Deployed Input Excels"). Vanha rekisteri ja sen historia jäävät arkistoon.
- **Suomenkieliset dokumentit englanniksi** (käyttäjän päätös 2026-12-23). Projektin työkieli on
  englanti (`CLAUDE.md`, "Working Language and Style"). Muutosloki käännettiin jo ennen
  julkistamista (muutos 1072). Tammikuussa käännetään `FORK_MIGRATION.md`, `TODO.md`,
  `INPUT_PROCESSING.md`, `SIMPATHSEU_MODEL_GENERAL.md` ja `input_processing/labour_supply/README.md`.
- **`CLAUDE.md`:n osio "Read-Only-Save Workaround" lyhennetään** (käyttäjän päätös 2026-12-23).
  Säännöt ja koodiesimerkit jäävät. Tapausten pitkät kuvaukset lyhennetään.

---

## Mittauksen toistaminen

Aja tämä ennen muuttoa ja päivitä yllä olevat luvut. Vaatii kloonin upstreamista ja
FI-repon commitin haettuna samaan klooniin refiksi `refs/fi/head`.

```bash
git clone https://github.com/simpaths/SimPathsEU eu && cd eu
git fetch origin develop:refs/eu/develop
git fetch --depth 1 /polku/SimPathsFI <haara>:refs/fi/head
python3 - <<'PY'
import subprocess
R="."; EU="refs/eu/develop"; FI="refs/fi/head"; BASE="e36727f"
def tree(rev):
    d={}
    for line in subprocess.run(["git","-C",R,"ls-tree","-r",rev],capture_output=True,text=True).stdout.splitlines():
        meta,path=line.split("\t",1); d[path]=meta.split()[2]
    return d
eu,fi,base=tree(EU),tree(FI),tree(BASE)
cache={}
def n(s):
    if s not in cache:
        cache[s]=subprocess.run(["git","-C",R,"cat-file","blob",s],capture_output=True).stdout.replace(b"\r\n",b"\n")
    return cache[s]
ident=[];eol=[];real=[]
for p in sorted(set(eu)&set(fi)):
    if eu[p]==fi[p]: ident.append(p)
    elif n(eu[p])==n(fi[p]): eol.append(p)
    else: real.append(p)
print(f"identtisia {len(ident)} | vain rivinvaihdot {len(eol)} | oikeasti eroaa {len(real)}")
print(f"vain FI:ssa {len(set(fi)-set(eu))} | vain EU:ssa {len(set(eu)-set(fi))}")
for p in real:
    if p not in base: print("  EI POHJASSA        ",p); continue
    f,e = n(fi[p])!=n(base[p]), n(eu[p])!=n(base[p])
    print(f"  {'MOLEMMAT' if f and e else 'VAIN FI ' if f else 'VAIN EU ':<19}",p)
# pohjan tiedostot, jotka upstream on siirtänyt tai poistanut ja joita FI on muuttanut
for p in sorted((set(fi)-set(eu)) & set(base)):
    if n(fi[p])!=n(base[p]): print("  SIIRRETTY/POISTETTU ",p)
PY
```

Jokainen `VAIN FI`-, `MOLEMMAT`- ja `SIIRRETTY/POISTETTU`-rivi tarkistetaan: onko FI:n muutos
aito vai pelkkä nimenvaihdon sivuvahinko (`git diff e36727f refs/fi/head -- <polku>`).
`SIIRRETTY/POISTETTU`-tiedoston uusi paikka löytyy tiedoston nimellä:
`git ls-tree -r --name-only refs/eu/develop | grep <nimi>`.

**Koeyhdistäminen.** Kirjoita tiedostoon `carry.txt` FI:n aidosti muuttamat upstreamin
tiedostot, yksi polku riville (vanhassa paikassa; git löytää siirrot itse). Sitten:

```bash
git worktree add --detach ../koe e36727f
python3 - ../koe carry.txt <<'PY'
import subprocess, sys, os
WT, LST = sys.argv[1], sys.argv[2]
def show(rev, p):
    r = subprocess.run(["git","show",f"{rev}:{p}"], capture_output=True)
    return r.stdout if r.returncode == 0 else None
for p in [l.strip() for l in open(LST) if l.strip()]:
    fi, base = show("refs/fi/head", p), show("e36727f", p)
    lf = fi.replace(b"\r\n", b"\n")
    crlf = base is not None and base.count(b"\r\n") > base.count(b"\n") / 2
    out = fi if b"\0" in fi[:8000] else (lf.replace(b"\n", b"\r\n") if crlf else lf)
    d = os.path.join(WT, p); os.makedirs(os.path.dirname(d) or ".", exist_ok=True)
    open(d, "wb").write(out)
PY
cd ../koe && git add -A && git commit -q -m "koe: FI:n muutokset" && git merge --no-commit refs/eu/develop
git diff --name-only --diff-filter=U
git merge --abort && cd ../eu && git worktree remove --force ../koe
```

Rivinvaihdot asetetaan pohjan mukaan, jottei koko tiedosto näytä muuttuneelta.

`e36727f` on pysyvä haarautumispiste eikä vanhene, joten se kelpaa lähtökohdaksi
myöhemminkin.
