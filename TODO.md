# TODO

Avoimet harkittavat muutokset ja tarkistukset. Kun kohta on tehty, poista se
täältä ja kirjaa muutos `CHANGES_TO_CODE.md`:hen.

## Regressiot

### U1: opiskelun päävaikutus

*Kirjattu 2026-09-25.*

`Ded` lisätty 2026-09-25 (merkintä 506). Harkitse vielä `Ded_Dag`ia, jotta `Ded_Dag_sq`:lla on myös lineaarinen termi. Huom.: vanhempien luona asuneilta nuorilta ei juuri havaita parisuhteen aloituksia (todennäköisesti paneelipoistuma), mikä koskee myös P1:tä - selvitä.

### 01B: sanaston korjaukset

*Kirjattu 2026-09-25.*

`01B_reg_education_summary_FI.do`: E1a:n `Ded_L1` ei ole "disability indicator" vaan viime vuoden opiskelu; E1b:n `Les_c3`:n vertailuryhmä on `Employed`, ei `Student`.

### Yhdistetyt vertailuryhmät ja pienet puutteet

*Kirjattu 2026-09-25.*

Yhdistetyt vertailuryhmät tarkistettu 2026-09-25 (`REGRESSIOTARKISTUS_FI.md`): useimmat ovat nimellisiä ja samat kuin PL:ssä, eikä korjattavaa ole. `Y2021` H2:sta: Stata pudotti, jätetään. E1a:n `Y2021`: ks. kohta "Vuositermit kaikissa malleissa". `Dnc02` U2:ssa: Stata pudotti (liian vähän havaintoja), tarkistustaulukossa oma rivi. Jäljellä: tarkista, laskeeko Java palkan työssäkäyvälle opiskelijalle (W1:n otoksesta Na on rajattu pois).

### Vuositermit kaikissa malleissa

*Kirjattu 2026-10-01.*

Tutkitaan ennen validoinnin toteutusta (ks. validointisuunnitelma, vaihe 0).

- ~~**Tuloregression vuosidummyt:**~~ **Korjattu 8.10.2026 (merkintä 649).** `09_reg_income_FI.do` vertaa nyt `stm`:ää nelinumeroiseen vuoteen (`stm == <vuosi>`), ja skripti pysähtyy, jos jokin vuosidummy on nolla kaikilla. Tarkista seuraavan 09-ajon jälkeen, että I1a:n ja I1b:n `Y2020`/`Y2021` ovat `reg_income.xlsx`:ssä ja että konvergenssi- ja near-singularity-tarkistukset menevät läpi. PL:n ja SimPathsEU:n `develop`-haaran sama virhe jää ennalleen.
- **Taustaa (1.10.2026):** SimPathsEU:n alkuperäinen käytäntö oli `Y2020`/`Y2021` lähes kaikissa malleissa. PL:n uudelleenestimointi 26.1.2026 (commit `7612534`) valitsi vuodet malleittain ilman kirjattua syytä (ks. `REGRESSIOTARKISTUS_FI.md`). Tarkista FI:n aineistolla vuosittaiset poikkeamat trendistä (esim. havaittu vs. ennustettu osuus vuosittain) erityisesti malleissa, joista COVID-dummyt poistettiin: E1, P1, U1, U2, F1 ja R1a.
- **Kaikkien mallien vuositermit:** käydään läpi, onko trendin, trendin neliön ja poikkeusvuosien dummyjen käyttö perusteltu ja yhtenäinen. Esimerkiksi W1:ssä on dummyt ilman trendiä. Lähtötaulukko on validointisuunnitelmassa.
- **E1a `Y2021`:** syy selvisi 1.10.2026 ajosta. E1a:n estimointiotoksessa ei ole yhtään vuoden 2021 havaintoa, ja vuosina 2019–2020 havaintoja on vain 567 ja 274 (muina vuosina noin 1000–1300). Otosehto vaatii, että henkilö oli edellisenä vuonna opiskelija (`l.les_c4 == 2`). Todennäköisesti vuoden 2020 `les_c4` tai paneelin vuosiketju katkeaa vuoden 2021 SILC-muutoksen kohdalla. Selvitä `02_create_variables_FI.do`:sta `les_c4`:n jakauma vuosittain ja viiveen saatavuus 2019–2021.
- **`Y2020`/`Y2021` lisätty 1.10.2026 kaikkiin malleihin, joista ne puuttuivat** (E1a, E1b, E2a, P1, U1, U2, F1, R1a, R1b). Ajon jälkeen tarkista jokaisesta mallista:
  - pudottiko Stata dummyja
  - menevätkö konvergenssi- ja near-singularity-tarkistukset läpi
  - löytyvätkö dummyt Excelistä (E2a: `Y2020_` tai `Y2020_Low`/`_Medium` autofitin mukaan)

  Vie sitten uudet `reg_*.xlsx`-tiedostot repoon.
- **Loppuvuosien dummyt:** P1:n `Y2016`/`Y2018` ja R1b:n `Y2022`/`Y2023` poistettiin 1.10.2026. Aja regressiot ja katso kunkin summary-raportin osio "Year-by-year fit (time-trend check)". Jos jonkin mallin viimeiset vuodet (2022–2023) poikkeavat systemaattisesti samaan suuntaan, harkitse dummya. Huom: E1a:ssa (`Y2022`, `Y2023`) ja E2a:ssa (`Y2022`) loppuvuosien dummyt ovat yhä mukana, joten niiden testaamiseksi dummyt on ensin poistettava.
- **H1 `Y2020`/`Y2021`:** lisätty kokeeksi 2026-10-01 (merkintä 572). Tarkista ajon jälkeen, että gologit2 konvergoi, near-singularity-tarkistus menee läpi, ja Excelin rivit ovat `Y2020_` ja `Y2021_`. Lisäksi tarkistetaan, miten Java käsittelee dummyt simulaatiovuosina.

### W1: `InverseMillsRatio` puuttuu FI:n palkkayhtälöistä

*Kirjattu 2026-10-01.*

`input/FI/reg_wages.xlsx`:n W1fa-, W1ma-, W1fb- ja W1mb-arkeista puuttuu `InverseMillsRatio`, vaikka se on PL:n tiedostossa ja `08_reg_wages_FI.do` pyytää `mills`-yhtälön (`heckman_extract("lwage_hour mills", …)`). Ilman sitä Javan palkkaennusteessa ei ole valikoitumiskorjausta.
- Tarkista seuraavassa ajossa `e(b)`:n sarakeotsikot (`mata: st_matrixcolstripe("e(b)")`): onko yhtälön nimi `mills` vai jokin muu (esim. `/mills`)?
- Tarkista myös, onko käytössä oleva Excel tuoreesta ajosta.
- **2026-11-24: syy löytyi ja koodi korjattiin** (`CHANGES_TO_CODE.md` 814). Testiajon tulosteessa yhtälön nimi on `/mills`, ja `heckman_extract()` poistaa nyt alun vinoviivan. `add_wage08_FI.do` laskee Millsin suhteen Javan tapaan. Jäljellä:
  - aja `08_reg_wages_FI.do` ja tarkista, että W1-välilehdillä on `InverseMillsRatio`-rivi ja sen kovarianssit;
  - kopioi uusi `reg_wages.xlsx` (ja `reg_employmentSelection.xlsx`) kansioon `input/FI/`;
  - aja työn tarjonnan putki uudelleen, koska vaihtoehtojen palkka muuttuu.

### W1: 08 estimoi palkkayhtälöt myös täydennetyillä palkoilla

`02_create_variables_FI.do` täydentää työssä olleen puuttuvan tuntipalkan kahdella tavalla:

- naapuriaallon palkka korotettuna, tai edellisen vuoden ansiot tämän vuoden tunneilla (`flag_wage_imp_panel`);
- satunnaisen luovuttajan palkka samasta ikäryhmästä, alueesta, sukupuolesta ja vuodesta (hot deck, `flag_wage_hotdeck`).

`08_reg_wages_FI.do` (kuten PL:n 08) käyttää näitä kuin havaittuja palkkoja. Käyttäjän testiajossa 24.11.2026 vain 93 828 palkkahavainnolla 138 448:sta (68 %) oli seuraava aalto, jonka tulosta palkka lasketaan. Muut ovat täydennettyjä.

Hot deck -palkka ei riipu henkilön tunneista eikä muista selittäjistä. Se voi siksi kasvattaa sigmaa ja heikentää osa-aika- ja pitkien tuntien kertoimia. Tämä kytkeytyy alimman desiilin ja pt/ot-erojen ongelmaan.

- **Seuraava askel:** testiversio, joka estimoi vain havaituilla palkoilla (täydennetyt jätetään pois molemmista vaiheista). Verrataan sigmaa, pt/ot-kertoimia ja StatFin-vertailua (`diag_08_ot_test_FI.do`, ei alustavassa versiossa). Määrät näkyvät jo testin lokissa ja raportin osiossa 2.

### W1: Javan osa-aikakerroin `Pt` voi tulla palkkaan kahdesti (Java, ei korjata ilman erillistä päätöstä)

*Kirjattu 2026-10-07.*

- **Kokoaikainen palkka:** `Person.updateFullTimeHourlyEarnings()` laskee "kokoaikaisen" tuntipalkan W1-yhtälöistä. Silloin `Pt` tulee henkilön sen hetkisestä tuntiluokasta (`Person.java:3556`).
  - Laskenta tehdään ennen työn tarjonnan valintaa (`UpdatePotentialHourlyEarnings`, `SimPathsModel.java:522`), joten luokka on edellisen vuoden.
  - Jos henkilö oli edellisenä vuonna luokassa FI_1, hänen kokoaikaiseen palkkaansa sisältyy jo `Pt`-kerroin.
- **Kerroin toiseen kertaan:** `getHourlyWageRate(hours)` lisää osa-aikarajan (`MIN_HOURS_FULL_TIME_EMPLOYED`, FI:ssä 35 h 12.10.2026 alkaen) alittaville vaihtoehdoille saman kertoimen vielä kerran (`Person.java:4949–4968`).
  - Samalla henkilön 37 ja 50 tunnin vaihtoehtojen palkoissa on osa-aikakerroin mukana.
- **Mahdollinen korjaus:** laske kokoaikainen palkka niin, että `Pt` = 0.
- **Tarkista ensin, onko sama koodi SimPathsEU:n `develop`-haarassa.**
- **Ajoitus:** korjataan samassa yhteydessä kuin ekvivalenssiskaalan `firstAdult`-virhe, eli validoinnin, työn tarjonnan ja SimPathsEU-haaraksi muuttamisen jälkeen.
- **Tarkistettu 2026-12-23:** SimPathsEU korjasi tämän (`668f82f`, 23.11.2026). `Pt` on W1-palkassa 0, ja `getHourlyWageRate` lisää osa-aikavaikutuksen tunneille 1–`MAX_HOURS_PART_TIME`. Korjaus tulee forkin mukana, kun FI:n `parameters.xlsx`:ään lisätään `MAX_HOURS_PART_TIME` = 34 (`FORK_MIGRATION.md`, "Upstreamin muutokset, joihin FI:n pitää sopeutua forkissa"). Myös ekvivalenssiasteikon `firstAdult`-virhe on korjattu upstreamissa (`b8e69f2`, 2.11.2026; muutos-Sheet, välilehti "EU:n muutokset", rivi U31).

### Statistics2: brittiläinen kalibrointitilasto, pohdi päivitystä (Java)

*Kirjattu 2026-10-12.*

`Statistics2` (`src/main/java/simpaths/data/statistics/Statistics2.java`) on simulaation tulostilasto, jonka `SimPathsCollector` kirjoittaa joka vuosi tiedostoon `Statistics2.csv` (oletuksena päällä, `persistStatistics2 = true`). Simulaatio ja FI:n validointiskriptit eivät käytä sitä, joten virheet näkyvät vain tulosteessa.

**Korjattu 2026-10-12 (merkinnät 652 ja 653), tuntirajat:**
- **Kokoaikaraja:** `>` → `>=` (rivi 636), kuten muussa koodissa (`Person.java:3557` ja `4951`, `BenefitUnit`, `Expectations`). Tasan 35 tuntia on nyt kokoaikaista. Rajaa ei muutettu 34:ksi, koska silloin muu koodi pitäisi 34 tuntia kokoaikaisena, vaikka se kuuluu luokkaan 1–34 h (käyttäjän päätös 2026-10-12).
- **Osa-aikaraja:** `> 1.0` → `> 0.0`. Tasan 1 tunti on nyt osa-aikaa eikä "ei töissä".

**Jäljellä, pohditaan päivitystä (käyttäjän päätös 2026-10-12: ei vielä muuteta):**
- **Brittiläiset tavoitearvot:** luokka on UK SimPathsin vanha kalibrointitilasto aikariippuvalle optimoinnille ("update calibration statistics as differences to target moments", rivit noin 715–730). Seuraavat sarakkeet ovat erotuksia UKHLS 2019 -tavoitearvoista eivätkä Suomen arvoja:
  - `work_none_*`
  - kulutus
  - käytettävissä oleva tulo (`aadisposableIncome*`)
  - `ctlRatio`

  Kulutus ja `ctlRatio` perustuvat lisäksi optimointimoduulin kulutukseen, ja moduuli on FI:ssä pois päältä. Muut sarakkeet ovat yleisiä kuvailevia tilastoja ja käyttökelpoisia: parisuhde, lapset, terveys, työkyvyttömyys, koko- ja osa-aikaosuudet, tulot ja varallisuus.
- **UK ja EU:** nykyisessä UK SimPathsissa (centreformicrosimulation/simpaths, b649c69) Statistics2:ta ei enää ole, vaan sen tilalla ovat erilliset luokat `AgeBandAggregates`, `LabourStatistics`, `WealthIncomeStatistics` ym. SimPathsEU:ssa (`main` dc16975, `develop` 1dab801) luokka on ollut ensimmäisestä commitista (28c48fd, 7.7.2025) alkaen. EU tuottaa sen jokaisessa ajossa brittiläisine tavoitearvoineen, mutta mikään EU-repon osa ei lue sitä.
- **Vaihtoehdot päivitykselle:**
  1. poista brittiläiset tavoitearvot tai korvaa ne FI:n EU-SILC-luvuilla
  2. ota käyttöön UK:n uudemmat tilastoluokat
  3. kytke tilasto pois FI:n ajoista (`persistStatistics2: false`)
- **Ajoitus:** SimPathsEU-forkkiin siirtymisen yhteydessä (`FORK_MIGRATION.md`). Tuntirajojen korjauksen ja tavoitearvojen havainnon voi tarjota myös SimPathsEU:lle.
- **Tarkistettu 2026-12-22 (SimPathsEU `develop` 2f6b6c3):** SimPathsEU teki saman kuin UK. Se poisti `Statistics2`:n ja jakoi tulostilastot aihealueittain (`43e716a`, 24.8.2026), ja brittiläiset tavoitearvot (`labNoWork*`, `x*Avg`, `xToLeisureRatio`, `statYDisp*Avg`) poistettiin. Vaihtoehto 2 toteutuu siis forkin mukana itsestään. Jäljelle jää tuntirajojen korjaus: sama koodi on nyt `AgeBandAggregates.java`:n riveillä 99–101 vanhassa muodossa (`>` ja `> 1.0`), ja korjaus tehdään sinne (Java-muutos, sovitaan ensin). Tulostiedostojen uudet nimet: `FORK_MIGRATION.md`, osio "Upstreamin muutokset, joihin FI:n pitää sopeutua forkissa".
- **Tarkennettu 2026-12-23:** kokoaikaraja ei ole koodissa vaan `input/FI/parameters.xlsx`:ssä (`MIN_HOURS_FULL_TIME_EMPLOYED` = 35, merkintä 651), joten `AgeBandAggregates` saa sen itsestään. Koodiin muutetaan vain vertailut: rivi 99 `>` → `>=` ja rivi 101 `> 1.0` → `>= Parameters.MIN_HOURS_EMPLOYED`. Ehdotettu sanamuoto on muutos-Sheetin riveillä M42–M43.

### Työn tarjonta: PL:n Heckman-palkka ja terveyden täydennysmalli pois FI:n putkesta

*Kirjattu 2026-10-12.*

- **Päätös (käyttäjä 2026-10-12):** FI:ssä ei käytännössä käytetä PL:n LS-putken Heckman-palkkamalleja eikä terveyden täydennysmallia. Ne poistetaan lopullisessa versiossa, ja yhdessä, koska ne riippuvat toisistaan (ks. alla).
- **Nyt:** skripti 1 (`1-input and output data-std model.do`) estimoi yhä PL:n matala- ja normaalipalkkamallit ja laskee niistä palkan. `add_wage08_FI.do` korvaa sen 08:n W1-palkalla (`ls_wage_source = "08"`) ja jättää Heckman-palkan vertailuksi muuttujaan `yivwg_heck`.
  - **Tarkistus (2026-10-12):** `add_wage08_FI.do` pysähtyy, jos joltakulta työn tarjonnan otoksessa puuttuu 08:n palkka. Heckman-palkka ei siis voi sekoittua estimointiotokseen.
  - **Terveys ei vaikuta tuloksiin:** hyötymalleissa L1–L7 ei ole terveyttä, ja 08-palkka ottaa terveyden 08:n omasta aineistosta (02:n täydennykset mukana). LS-putken täydennetty terveys päätyy vain Heckman-palkkaan.
  - **Miksi poistetaan yhdessä:** täydennysmalli täyttää terveyden lähinnä alle 16-vuotiaille (paneelissa −9) ja muutamalle täsmätyn kotitalouden aikuiselle, joka puuttuu paneelin aallosta. Heckman-koodi laskee palkkaennusteen kaikille terveysdummyjen avulla ja tarkistaa `assert yivwg != .` (skripti 1, rivi 3662). Jos täydennysmalli poistettaisiin yksin, tarkistus pysäyttäisi ajon.
- **Poistettavat:**
  - **Heckman:** skriptin 1 Heckman-mallit, palkkojen yhdistely ja `reg_wages.xlsx`-vienti (W1/M1/W2/M2) sekä `assert yivwg != .`
  - **Terveys, skripti 1:** täydennysmalli (rivit noin 599–641), terveyden lähderaportointi (noin 643–700) ja terveysdummyt `temp_dhe_*` (noin 1415)
  - **Terveys, 2a ja 2b:** dummyt `temp_dhe_*` ja niiden vapaa-aikayhdysvaikutukset (`$lx`). Lopulliset hyötymallit 4a–4d eivät käytä niitä.
  - **`add_original_SILC_vars.do`:** terveysosuus
  - **00A:** `ls_wage_source` ja sen haara `heckman`, `ls_heck_se_flag` (FI master-elast.do tarkistaa sen) sekä `ls_small_cell`, jota mikään ei enää lue: sen ainoa käyttäjä oli 11B:n poistettu palkkaryhmätaulukko (2026-10-12)
  - **Diagnostiikka:** Heckman-palkkaa 08-palkkaan vertaavat skriptit (`ls_wage08_compare_FI.do`, `ls_4a_wage08_test_FI.do`). 11B:stä Heckman- ja terveysosiot poistettiin jo 2026-10-12 (CHANGES_TO_CODE.md 654); skriptin 1 diag-tiedostot, joita 11B ei enää lue (`diag_11_ls_heckman_*`, `diag_11_ls_dhe_by_source_FI.dta`, `diag_11_ls_wagegroup_cells_FI.dta`), poistuvat koodin mukana. 11B lukee yhä `diag_11_ls_dhe_source_FI.dta`:n paneelilinkin taulukkoon: korvaa se linkkitiedostolla, kun terveysosuus poistetaan.
  - **Aikuisten lasten ketju** (`1-input and output data-dropped sample.do`) lukee palkan tiedostosta `afterheckman`: tarkista, ettei se riipu poistettavista muuttujista.
- **Säilytetään:** paneelilinkki (henkilötunnus EUROMOD ↔ paneeli) ja paneelista puuttuvien kotitalouksien pudotus (`ls_drop_unmatched_hh`). 08-palkka ja sen kattavuustarkistus tarvitsevat niitä. Nyt linkki syntyy terveystiedoston (`temp_dhe.dta`) liitoksesta, joten se on korvattava pelkällä tunnistetiedostolla.
- **README:** päivitä `labour_supply/README.md`:n tiekartta (rivi 2: terveyden täydennysmalli ei enää ole käytössä oleva malli; uusi rivi 2b `add_wage08_FI.do`). FI:n tiekartta- ja tietovirtadiat päivitettiin 2026-10-12.

### Työn tarjonta: yrittäjätulon jako ansio- ja pääomatulo-osuuteen (`yse00`/`yse01`) tuntivaihtoehdoissa

*Kirjattu 2026-10-13. Vaihtoehtoa ei ole vielä päätetty.*

- **Nyt (merkintä 665):** `fi_yse_parts.ado` jakaa kunkin tuntivaihtoehdon yrittäjätulon (`yivwg × fi_pt × tunnit × 4.3`) osiin `yse00` (ansiotulo-osuus) ja `yse01` (pääomatulo-osuus) henkilön havaittujen osuuksien suhteessa. Joustoajot (3a, 3b ja aikuisten lasten 3) kertovat molemmat osat kertoimella `ls_elast_wage_factor`. 0 tunnin vaihtoehdossa molemmat osat ovat 0. Käyttäjän päätös 2026-10-13: tämä yksinkertainen ratkaisu on käytössä nyt, ja sitä parannetaan myöhemmin.
- **Miksi jaolla on väliä:** EUROMOD FI ei laske jakoa itse, vaan verottaa osat sellaisinaan:
  - `yse00` ansiotulona: progressiivinen vero ja YEL/MYEL-maksu
  - `yse01` pääomatulona: 30/34 %, ei YEL-maksua

  Hyötymalli estimoidaan siitä, miten nettotulo muuttuu tuntivaihtoehdosta toiseen, joten jako vaikuttaa tulon kertoimiin.
- **Suhteellisen jaon ongelma:** verolaissa pääomatulo-osuus on 20 % (vaatimuksesta 10 %) yrityksen nettovarallisuudesta edellisen verovuoden lopussa, kuitenkin enintään koko tulos. Se ei riipu tämän vuoden tunneista, joten lisätuntien tuoma tulos on ansiotuloa. Suhteellinen jako verottaa osan siitä pääomatulona. Esimerkissä havaittu tulo 37 tunnilla on 1 000 + 2 000 €/kk, ja kokonaistulo on skaalattu tunneilla:

  | Viikkotunnit | Kokonaistulo | Suhteellinen: `yse01` / `yse00` | Sääntö (ii): `yse01` / `yse00` |
  |---|---|---|---|
  | 0 | 0 | 0 / 0 | 0 / 0 |
  | 17 | 1 378 | 459 / 919 | 1 000 / 378 |
  | 37 | 3 000 | 1 000 / 2 000 | 1 000 / 2 000 |
  | 50 | 4 054 | 1 351 / 2 703 | 1 000 / 3 054 |

  Seuraukset: nettotulon muutos tuntien mukana vääristyy. Politiikkasimulaatioissa pääomatuloveron muutos vaikuttaisi yrittäjän kannustimeen tehdä tunteja, vaikka todellisuudessa lisätuntien tuloon vaikuttavat vain ansiotulovero ja YEL.
- **Vaihtoehdot (ei päätetty):**
  1. **Suhteellinen jako** (nykyinen).
  2. **Jakosääntö (ii):** `yse01` = pienempi luvuista havaittu `yse01` ja vaihtoehdon kokonaistulo, `yse00` = loput. Joustoajoissa korotus menee vain `yse00`:aan. Muutos on yksi rivi `fi_yse_parts.ado`:ssa sekä joustoskriptien kertolaskut.
- **Tarkistettavaa ennen päätöstä:**
  - Kuinka suuri osa yrittäjien tulosta on `yse01`:ssä. Jos osuus on useimmilla pieni, tapojen ero on pieni. Voidaan lisätä `diagnostics/ls_yse_methods_FI.do`:hon.
  - Kuinka monella on `yse00` = 0 ja `yse01` > 0. Heillä pääomatulo-osuus on osunut ylärajaansa, eikä 20 % nettovarallisuudesta näy datasta. Sääntö (ii) aliarvioi heidän pääomatulo-osuutensa suuremmilla tunneilla.
  - `yse01` sisältää myös tunneista riippumattomia eriä, esimerkiksi metsätalouden pääomatulon. EUROMODin syötteessä niitä ei voi erottaa, ja molemmat tavat nollaavat ne 0 tunnilla.
  - Tappiot: jos osat ovat erimerkkisiä, suhteellisen jaon osuudet voivat olla yli 1 tai negatiivisia. Sääntö (ii) tarvitsee negatiivisille osille oman käsittelyn, esimerkiksi `max(0, ·)` kuten FI.xml.
- **Tiedostot:** `do-files_FI/ADO/fi_yse_parts.ado` sekä joustoskriptit 3a, 3b ja aikuisten lasten 3.

### Työn tarjonta: soviteltu päiväraha EUROMODissa ja sen vaikutus muihin etuuksiin

*Kirjattu 2026-10-15.*

Soviteltu päiväraha vaikuttaa myös asumistukeen, toimeentulotukeen ja veroihin. Käyttäjä on kysynyt kollegalta 15.10., pitäisikö sovittelu toteuttaa muokkaamalla EUROMODin muuttujia tai mallia. Päätös tehdään vastauksen jälkeen.

- **Nykyinen toteutus** (haara `claude/vigilant-brown-8bwppx`, `ls_unemp_alt` = 2, CHANGES 682):
  - Sovittelu lasketaan Statassa (`fi_ls_unemp_adj.ado`). 17 tunnin rivien ansio- ja peruspäivärahan saantikuukaudet kerrotaan soviteltavalla osuudella.
  - EUROMOD laskee etuuden (`bunct_s`, `bunnc_s`) toisessa ajossa näillä kuukausilla.
  - Asumistuki, toimeentulotuki ja verot lasketaan simuloiduista määristä, joten soviteltu etuus vaikuttaa niihin jo nyt. EUROMODin summat ovat vuoden keskiarvoja, ja kuukausien skaalaus antaa saman keskiarvon kuin soviteltu etuus koko vuodelta.
- **Tarkistettava ennen päätöstä:** lukeeko jokin muu politiikka simuloituja saantikuukausia (`bunctmy_s`, `bunncmy_s`, `bunmtmy_s`). Jos lukee, kuukausien skaalaus näkyisi sille osa-aikaisena etuutena eikä sovitteluna. Tarkistus: `em_var_readers_FI.py --output ... bunctmy_s bunncmy_s bunmtmy_s bunmy` (skripti ei alustavassa versiossa).
- **Työmarkkinatuki:** nyt EUROMODin tarveharkinta vähentää sitä ansioilla (75 % yli 311 €/kk) eikä sovittelun säännöllä (50 % yli suojaosan). Sama kysymys koskee tätä.
- **Jos sovittelu viedään EUROMODiin**, sen parametrit (00A:n `ls_sov_*_YYYY`) siirtyvät malliin, ja Stata-osuus (`fi_ls_unemp_level.ado`, `fi_ls_unemp_adj.ado`, skriptien 1 ja aikuiset lapset 1 toinen EUROMOD-ajo) poistuu.

### I1a/I1b ja muut SILC-tulot: tulovuotta (t−1) ei ole kohdistettu

*Kirjattu 2026-10-08.*

**Taustaa.** EU-SILC kysyy tulot edelliseltä kalenterivuodelta. Aallon t tulot ovat siis vuoden t−1 tuloja.

**Palkkatulo on kohdistettu oikein**, eikä sitä tarvitse muuttaa:
- tuntipalkka lasketaan seuraavan aallon ansioista (`obs_earnings_hourly = f.yplgrs_mnth/(lhw*4.33)`, `02_create_variables_FI.do:4877`);
- kuukausipalkka rakennetaan siitä uudelleen (`yplgrs = obs_earnings_hourly * lhw * 4.33`, rivi 5115);
- palkka deflatoidaan tulovuoden CPI:llä.

**Pääomatuloa ei ole kohdistettu:**
- Aallon t `ypncp` lasketaan saman aallon muuttujista `hy080g + hy110g + hy040g + hy090g`: ne jaetaan aikuisten määrällä ja muutetaan kuukausitasolle (rivit 5194–5195). Tulo on siis vuoden t−1 tuloa, mutta se on merkitty vuodelle t.
- Deflatointi tehdään haastatteluvuoden CPI:llä eikä tulovuoden (rivi 5344). Reaaliarvo jää yhden vuoden inflaation verran liian pieneksi; vuonna 2022 ero oli noin 7 %.
- Sama koskee muita SILC-tuloja: `ypnoab` (yksityiset eläkkeet), `ydisp`, `ypnb` sekä niistä johdettua tuloviidennestä `ydses_c5`.

**Vaikutus I1a- ja I1b-malleihin** (`09_reg_income_FI.do`):
- Selitettävä pääomatulo on vuodelta t−1.
- `l.Ypncp` ja `l2.Ypncp` ovat todellisuudessa vuosilta t−2 ja t−3. Pysyvyyskerroin on kuitenkin oikein, koska kahden peräkkäisen `ypncp`:n väli on edelleen vuosi.
- `l.Yplgrs_dv` on samalta vuodelta kuin selitettävä tulo, vaikka malli ja Java tulkitsevat sen edellisen vuoden palkaksi.
- Ikä, kotitaloustyyppi ja alue ovat vuoden myöhässä tulosta.
- Java simuloi pääomatulon joka vuosi I1a:lla ja I1b:llä (`Person.updateNonLabourIncome`, `Person.java:1598–1641`). Simuloitu pääomatulo vaikuttaa käytettävissä olevaan tuloon donorihaun kautta.
- Työn tarjonnan putki ei käytä I1:tä, joten hyötymallit L1–L7 eivät muutu.

**Korjausvaihtoehdot:**
1. **Pelkkä deflatointi:** `ypncp`, `ypnoab`, `ydisp` ja `ypnb` deflatoidaan tulovuoden CPI:llä (`cpi_<t−1>`). Muutos on pieni ja riskitön, mutta ajoitus jää ennalleen.
2. **Täysi kohdistus palkan tapaan:** aallon t pääomatulo otetaan seuraavasta aallosta (`f.`).
   - Pääomatulo on kotitaloustason tieto, ja seuraavan aallon kotitalous ja aikuisten määrä voivat olla eri.
   - Jokaisen henkilön viimeinen aalto jää ilman arvoa (4-vuotinen paneeli), joten se on täydennettävä tai pudotettava.
   - Jos `ydses_c5` korjataan samalla, muutos vaikuttaa myös malleihin, joissa se on selittäjänä (E1a, F1, H1 ym.).

**Ehdotus:** vaihtoehto 1 aikaisintaan seuraavan aineistoputken ajon yhteydessä. Vaihtoehto 2 tutkitaan validoinnin yhteydessä; validointisuunnitelmassa on sama tulovuosikysymys, ja SILC-puoli siirretään tulovuoteen. Kumpikin vaihtoehto muuttaa tiedostoa `02_create_variables_FI.do`, joten aineistoputki ja kaikki regressiot on ajettava uudelleen.

**SimPathsEU:n tilanne:** korjausta ei ole main-haarassa (9.7.2026), develop-haarassa (8.9.2026) eikä uusimmissa työhaaroissa (`AB_ES_UID_construction_files`, `AB_ES_and_PL_validation_plot_files`, `AB_update_UID_do_files`; 23.9.–1.10.2026).
- PL: `02_create_variables_PL.do:3627, 3773`.
- Espanjan uusi putki on kopioinut saman rakenteen (`02_create_variables_ES.do:4065, 4223`).
- Myös 09:n vuosidummyvirhe (FI:ssä korjattu, merkintä 649) on yhä kaikissa SimPathsEU:n haaroissa (`09_reg_income_PL.do:79`).
- Kannattaa ilmoittaa SimPathsEU:n ylläpitäjille issuena, koska molemmat koskevat kaikkia maita.

### H1 (koettu terveys): tarkista, että Java lataa uuden H1:n

*Kirjattu 2026-09-25.*

Uusi `input/FI/reg_health.xlsx` (H1:ssä `Ded_` ja tuloviidennekset Q2–Q5, merkinnät 497 ja 501) on viety mallin syötteeksi. Sen H1-nimet tarkistettiin `GeneralisedOrderedRegression`in sääntöjä ja `Person.DoublesVariables`-luetteloa vasten. Varsinaista Java-ajoa ei voitu tehdä pilviympäristössä, koska Mavenin JAS-mine-riippuvuudet eivät latautuneet.

- Tee Linuxilla lyhyt ajo, esim. `java -jar singlerun.jar -c FI -s 2021 -g false`, ja varmista, ettei `Parameters.loadParameters()` kaadu H1:n latauksessa ("Failed to allocate all supplied regressors").
- Tarkista, että koetun terveyden jakauma pysyy järkevänä ensimmäisinä simulaatiovuosina.

### H1b (laajennettu terveysmoduuli): taloudellisen ahdingon osuus työllisyyssiirtymien vaikutuksesta

*Kirjattu 2026-12-10.*

Skriptin 14 H1b:ssä (gologit2, merkinnät 918–923) FinancialDistress on samassa mallissa kuin UnemployedToEmployed ja EmployedToUnemployed. Siirtymien kertoimet ovat siksi suoria vaikutuksia, kun ahdinko pidetään vakiona. Ei ole estimoitu, kuinka suuri osa siirtymien kokonaisvaikutuksesta terveyteen kulkee ahdingon kautta.

- **Ehdotus:** vertailumalli, joka on H1b ilman `FinancialDistress_F`- ja `FinancialDistress_M`-termejä H1b:n omalla otoksella. Kokonaisvaikutus on vertailumallin kerroin, suora vaikutus H1b:n kerroin, ja niiden erotus on ahdingon kautta kulkeva osa. Vain raporttiin (14B), ei `reg_health_extended.xlsx`:ään.
- **Simulaatiolle** H1b:n nykyinen muoto on oikea. Java laskisi ahdingon erikseen FD-mallilla (12), ja työpaikan menetys vaikuttaa siihen tuntien ja tulojen kautta.
- **Taustaa:** sama vertailu tehtiin vanhalle reghdfe-mallille (H1b_noFD, haara `claude/h1-regression-income-quantile-8kt989`, 29.10.2026). Sitä ei ajettu, ja 4.11.2026 uudistus poisti mallin, johon se nojasi. Haara poistettiin mergeämättä 10.12.2026.

### Työn tarjonta: `liwmy` = 0 voi avata eläkkeensaajan asumistuen 0 tunnin vaihtoehdossa

*Kirjattu 2026-10-15.*

`fi_ls_unemp_alt.ado` asettaa `liwmy` = 0 sääntöjen 2–4 riveille, joilla tunteja on 0 (haara `claude/vigilant-brown-8bwppx`). EUROMODin `bhope_fi` myöntää eläkkeensaajan asumistuen, kun henkilöllä on vanhuus- tai työkyvyttömyyseläkettä (`poa00`, `pdi00`) ja `liwmy` = 0 (ks. `EUROMOD_FI.md`, osio 9). Henkilö, jolla on syötteessä esimerkiksi osatyökyvyttömyyseläke, voi siksi saada 0 tunnilla eläkkeensaajan asumistukea, vaikka ei saanut sitä ennen muutosta.

- Tarkista määrä skriptin 1 aineistosta: `count if (pdi00 > 0 | poa00 > 0) & temp_ub_rule >= 2 & lhw == 0`.
- Jos tapauksia on, vaihtoehdot ovat: jätetään `liwmy` näiltä havaituksi, tai hyväksytään vaikutus (eläkkeensaaja ilman työtä on oikeutettu tukeen).

### Työn tarjonta: hyötymallin tulot ovat simuloinnissa eri hintatasossa kuin estimoinnissa (Java)

*Kirjattu 2026-12-23 (upstreamin Java-committien läpikäynti, muutos-Sheet U15).*

- **Ero:** FI:n työn tarjonnan hyötymallit on estimoitu vuoden 2021 hinnoissa. EUROMOD-järjestelmä on `FI_2021` (`00A`, `policy_year`), ja `add_wage08_FI.do` muuntaa palkan vuoden 2021 hintoihin. Java antaa tulotermit (`IncomeDiv100`, `IncomeSqDiv10000`, `*Leisure_IncomeDiv100`) vuoden 2015 hinnoissa (`getDisposableIncomeMonthlyUpratedToBasePriceYear`, `BASE_PRICE_YEAR` = 2015).
- **Vaikutus:** simuloinnin tulot ovat noin 6 % pienemmät kuin estimoinnissa (FI:n `time_series_factor.xlsx`, inflation: 2021 106,12, 2015 100).
- **Korjaus forkissa:** upstream kertoo tulotermit kertoimella, jonka vuosi luetaan avaimesta `LABOUR_SUPPLY_ESTIMATION_PRICE_YEAR` (`fe7f03a`). FI:n `parameters.xlsx`:ään lisätään arvo 2021. Ilman sitä oletus 2023 kertoisi tulot luvulla 1,187.
- **Jos työn tarjonta estimoidaan toisen vuoden järjestelmällä,** avaimen arvo päivitetään samalla.
- Nykyiseen FI:n Javaan ei tehdä muutosta, koska korjaus tulee forkin mukana.

### F1: syntyvyyden `FertilityRate` alueittain

*Kirjattu 2026-11-27.*

Java antaa simuloinnissa F1:n `FertilityRate`-arvon henkilön alueen mukaan (`Person.java:2911`, `Parameters.calculateFertilityRatesFromProjections`; 2011: FI19 58,5, FI1B 52,6, FI1C 52,1, FI1D 62,5), mutta `04_reg_fertility_FI.do` estimoi mallin koko maan vuosittaisella luvulla (00D, `CHANGES_TO_CODE.md` merkintä 849). Alue-ero vaikuttaa simuloinnissa kertoimen kautta ilman estimoitua perustetta.

- Kun uusi F1 on käytössä, vertaa simuloitua syntyvyyttä alueittain (syntyneet / 18–49-vuotiaat naiset) `align_popProjections.xlsx`:n lukuihin.
- Jos alueittainen vinouma on selvä: 00D laskee alue × vuosi -taulukon omalle välilehdelleen, ja 04 yhdistää sen vuoden ja alueen (`drgn1`) mukaan.
- **Tarkistettu 2026-12-23:** SimPathsEU korjasi tämän (`00935fd`, 23.11.2026). Java käyttää F1:ssä nyt koko maan sarjaa kuten FI:n 04. Korjaus tulee forkin mukana, ja kohdan voi poistaa sen jälkeen (muutos-Sheet, välilehti "EU:n muutokset", rivi U42).

### E1a/E1b: koulun päättämisen ikäraja vuosittaiseksi aikasarjaksi (Java)

*Kirjattu 2026-12-10. Idea haarasta `claude/finnish-activity-report-gl0g0p` (7.7.2026).*

**Tila 22.12.2026 (CHANGES 1042): Stata tehty, Java odottaa.** Vuosittainen raja on tiedostossa `input/FI/scenario_minAgeLeaveEducation.xlsx` (välilehti `Min_age_leave_education`, sarakkeet `Year`, `Value`): 16 vuoteen 2020, 17 vuonna 2021 ja 18 vuodesta 2022 (Finlex: perusopetuslaki 628/1998 25 § ja oppivelvollisuuslaki 1214/2020). `01_reg_education_FI.do` lukee sen haastatteluvuoden mukaan muuttujaksi `edu_min_leave_age`, ja E1a:n, E1b:n ja E2:n otosehdot (00A) alkavat siitä. Java käyttää yhä vakiota 16, joten simulaatio päästää 16–17-vuotiaat koulusta myös vuodesta 2021 alkaen. Statan `age_leave_school` 16 jää 02:n käyttöön (alle sen koodataan opiskelijaksi).

**Javan muutos, ehdotus 22.12.2026 (CHANGES 1043): SimPathsEU:n eläkeiän mallin mukaan.** EU ei ole tehnyt koulun päättämisikää vuosittaiseksi (main 24236fc ja develop 2f6b6c3: vakio 16 samoissa kuudessa kohdassa). Eläkeiän EU lukee omalla luokallaan `StatePensionAgeSchedule` tiedostosta `state_pension_age.xlsx`, ja se poisti samalla `FixedRetirementAge`-aikasarjan. Siksi koulun päättämisikää ei tehdä `TimeSeriesVariable`ksi, vaan:
- uusi FI:n tiedosto `MinAgeToLeaveEducationSchedule.java` `StatePensionAgeSchedule`n pohjalta: lukee välilehden `Min_age_leave_education` (sarakkeet `Year`, `Value`), tarkistaa vuodet peräkkäin ja iät kokonaislukuina väliltä 10–25; viimeisen vuoden jälkeen viimeinen ikä, ensimmäistä aiempi vuosi on virhe;
- `Parameters.loadCountrySpecificParameters` lataa sen, jos maalla on tiedosto, ja `Parameters.getMinAgeToLeaveEducation(year)` on ainoa hakumetodi. Maa, jolla tiedostoa ei ole, käyttää `MIN_AGE_TO_LEAVE_EDUCATION`ia (`parameters.xlsx`);
- käyttökohdat: `Person.java` (kopiokonstruktori kolmesti ja `inSchool`) ja `InSchoolAlignment.java` (kahdesti, vuoden raja luetaan konstruktorissa);
- testit: uusi `MinAgeToLeaveEducationScheduleTest` ja `PersonTest`iin hakumetodin oletusarvo sekä testi 17-vuotiaasta, kun vuoden raja on 18.

Ehdotus on käännetty ja testattu erillisessä kopiossa (PersonTest, SimPathsStartTest ja uusi testi läpi). `.java`-tiedostoihin ei ole koskettu. Muutos-Sheetin rivi M130.

**Käyttäjän päätös 22.12.2026: jätetään suunnitelmaksi.** Muutos tehdään vasta SimPathsEU:n forkin luomisen jälkeen omassa kehityshaarassa (esim. `tiina/feature-min-age-leave-education` forkin `develop`ista), ks. `FORK_MIGRATION.md`, "Julkistamisen jälkeen". Sanamuoto hyväksytään silloin ennen `.java`-muutosta. Siihen asti simulaatio käyttää rajaa 16 kaikkina vuosina, vaikka E1a:n, E1b:n ja E2a:n otokset alkavat vuoden rajasta.

Koulun päättämisen ikäraja on yksi vakio kaikille maille ja vuosille: `Parameters.MIN_AGE_TO_LEAVE_EDUCATION = 16` (`Parameters.java:172`) ja Statan `age_leave_school` 16 (`00A_master_conditions_FI.do`). Java käyttää sitä `Person.java`:ssa (rivit 355, 374, 383, 1374) ja `InSchoolAlignment.java`:ssa (rivit 53, 94). Suomessa oppivelvollisuus laajeni syksyllä 2021 18 ikävuoteen (ks. `README.md`, "Known gaps / TODO for the FI adaptation").

- **Aloitusvuoteen perustuva valinta ei riitä.** Esimerkiksi "raja 18, jos `startYear` ≥ 2021, muuten 16" valitsee yhden rajan koko ajolle. `startYear` kertoo vain, mistä vuodesta lähtöväestö on, eikä sitä, mikä sääntö on voimassa myöhempinä simuloituina vuosina. Ajo, joka alkaa ennen vuotta 2021 ja jatkuu sen yli, saisi väärän rajan osalle vuosista.
- **Ehdotus:** raja vaihtuu kalenterivuoden mukaan ja luetaan simuloitavan vuoden mukaan (`model.getYear()`), kuten eläkeikä. Toteutustapa on yllä (EU:n `StatePensionAgeSchedule`n malli); alkuperäinen ajatus oli `TimeSeriesVariable` kuten `FixedRetirementAge` (`Person.java:376`), jonka EU on sittemmin poistanut.
- **Huomioitavaa:**
  - Laajennus koskee syntymävuosiluokkia (vuonna 2005 tai myöhemmin syntyneet), joten raja nousee vuosittaisessa sarjassa porrastetusti. Arvot tarkistettu Finlexistä 22.12.2026.
  - Java-raja ja E1a:n, E1b:n ja E2a:n otosraja on pidettävä yhtäpitävinä, jotta simulaation raja vastaa otosta, jolla mallit on estimoitu. Otosraja tulee nyt Excelistä, ei `age_leave_school`ista.
  - Java-muutos: sovitaan sanamuoto ennen toteutusta.

### Määräaikaisuus (PL140/PL141): ei jatketa (käyttäjän päätös 2026-12-11)

*Kirjattu 2026-12-10, suljettu 2026-12-11.*

Testattiin, onko määräaikaisuus yhteydessä koettuun terveyteen tai elämäntyytyväisyyteen ja toisiko se jotain lisää SimPathsin malleihin H1 ja DLS1. Käyttäjän päätös 2026-12-11: asiaa ei tutkita enempää. Testiskripti `diag_fixedterm_health_FI.do` poistettiin (CHANGES 1039); sen viimeinen versio on git-historiassa (commit 94bd625, CHANGES 969–976, 1037–1038).

**Tulokset (ajo 11.12.2026, vuosi 2021 pois):**
- Määräaikaisilla on poikkileikkauksessa heikompi koettu terveys ja matalampi elämäntyytyväisyys. Terveyden yhteys häviää, kun tuloviidennes ja osa-aikaisuus vakioidaan. Tyytyväisyyden yhteys pienenee, mutta säilyy (−0,18 pistettä).
- Kiinteiden vaikutusten malleissa, viivästetyssä mallissa ja siirtymämalleissa ei ole vakaata yhteyttä. Naisten ja miesten välillä ei ole eroa.
- H1 + määräaikaisuus: kerroin −0,08 (p 0,11), sovitus ei muutu. DLS1 + määräaikaisuus: −0,18 pistettä (p 0,056), R2 nousee 0,002.

**Aineisto-ongelmat, jos PL140/PL141:tä käytetään myöhemmin:**
- **Vuosi 2021:** julkaisujen 2022–2024 vuoden 2021 PL141-koodit ovat käänteiset julkaisuun 2021 nähden (11 ↔ 21, 12 ↔ 22). Saman henkilön koodi oli käänteinen 98,7 %:lla (julkaisu 2022) ja 98,4 %:lla (julkaisu 2023). Pooled-aineistossa vuoden 2021 määräaikaisten osuus on siksi 73 % (oikein noin 12 %). Virheestä ei ole ilmoitettu Tilastokeskukselle tai Eurostatille.
- **Vuodet 2018–2020:** PL140 ja PL040 puuttuvat suurelta osalta (69 %, 44 % ja 21 % vuoden 2017 tasosta), koska julkaisuissa 2021 ja myöhemmin näitä muuttujia ei ole. Sama aukko kuin pl031:ssä (`01B_fix_pl031_gap_FI.do`).
- Vuoden 2022 imputoiduista PL141-arvoista (n 102) 51 % on määräaikaisia, haastatteluarvoista 11,6 %.
- `02_create_variables_FI.do`:n PL141-diagnostiikkarivien (2737–2738) kommenttien luvut on kopioitu PL:n tiedostosta, eivät ole FI:n lukuja.

### Parametrinen parinmuodostus (10): ensimmäisen paneeliaallon parit lasketaan uusiksi

*Kirjattu 2026-12-11.*

`10_parametric_matching_process_FI.do` laskee parinmuodostuksen parametrit (`scenario_parametricMatching.xlsx`) miehistä, joilla `newMarriage == 1`. PL:ltä muuttamatta peritty ehto `(l.idpartner <= 0 | l.idpartner >= .)` on tosi myös silloin, kun henkilöllä ei ole riviä edellisessä aallossa. Koska kiertopaneelissa kenelläkään ei ole riviä ennen ensimmäistä aaltoaan, jokainen pari lasketaan ensimmäisessä aallossaan "uudeksi", vaikka se olisi asunut yhdessä vuosia.

- 10B:n osio "New partnerships or first panel wave" näyttää parametrit erikseen kahdelle ryhmälle: niille, joiden edellinen aalto on havaittu (parisuhde alkanut aaltojen välillä), ja niille, joiden ei ole. Samassa raportissa on vertailu Tilastokeskuksen vihittyjen ikäeroon (StatFin 121m). Ehtoa ei ole muutettu.
- **Päätettävä ajon jälkeen:** rajataanko otos niihin, joiden edellinen aalto on havaittu (`newm_prevobs == 1`)? Rajaus muuttaa `scenario_parametricMatching.xlsx`:n parametreja. Uusi tiedosto otetaan käyttöön `CLAUDE.md`:n luovutuskäytännön mukaan ("Deployed Input Excels").
- Tarkista samalla, käytetäänkö samaa ehtoa muualla, esim. U1:n otoksessa (`03_reg_partnership_FI.do`).

## Analyysityökalut

### R-skripteistä yhtenäinen SimPaths-analyysityökalupakki

*Kirjattu 2026-12-10.*

Repossa on useita erillisiä R-skriptejä, jotka lukevat osin samoja tiedostoja ja tekevät samantyyppisiä raportteja. Suunnitellaan niistä yksi yhtenäinen työkalupakki.

| Skripti | Mitä tekee |
|---|---|
| `analysis/SimPathsR/` (R-paketti `simpathr`, merkintä 963; ei alustavassa versiossa) | lukee ajon tulos-CSV:t ja piirtää kuvia; HTML-raportti yhdestä ajosta ja usean ajon vertailu. Tehty kesäkuussa 2026, ei kokeiltu FI-ajon tuloksilla |
| `tools/simpaths_run_diagnostics.R` (ei alustavassa versiossa) | yhden ajon diagnostiikka `Person.csv`:stä ja `BenefitUnit.csv`:stä: väestön tulot ja lähdöt vuosittain, tukiyksiköiden rakenne, ikäpyramidit, ajon asetukset ja syöte-Excelit `input/FI/VERSIONS.md`:tä (ei alustavassa versiossa) vasten |
| `tools/euromod_donor_run_FI.R` | EUROMOD-ajo donoriaineistoksi (`fi_<vuosi>_std.txt`) |
| `tools/euromod_donor_compare_FI.R` (ei alustavassa versiossa) | kahden donoriaineiston vertailu (koko vuoden kopio vs. EUROMODin oma aineisto) |
| `input_processing/labour_supply/do-files_FI/diagnostics/ls_hours_donor_panel_compare_FI.R` (ei alustavassa versiossa) | donorien viikkotunnit verrattuna paneeliin toiminta-aseman, sukupuolen ja ikäryhmän mukaan |
| `analysis/paaasiallinen_toiminta/` (ei alustavassa versiossa) | StatFin 115c -raportti (R Markdown) ja sen renderöinti väliaikaishakemistossa |

- **Päällekkäisyys:** `simpathr` ja `simpaths_run_diagnostics.R` lukevat molemmat ajon tulos-CSV:t. Ajon tiedostojen luku, ajon asetusten ja syöte-Excelien versioiden tarkistus sekä R Markdownin renderöinti kannattaa kirjoittaa kerran.
- **Suunniteltavaa:**
  - yksi R-paketti (esim. `simpathr` laajennettuna) vai paketti ja erilliset ajoskriptit: EUROMOD-ajo tuottaa syötteitä eikä analysoi, joten se voi jäädä erilleen;
  - paketin paikka (`analysis/` vai `tools/`) ja asennus Linux-palvelimelle;
  - yhteiset värit ja merkinnät regressioraporttien käytännön mukaan (merkitsevyysvärit, ulkoisen vertailun violetti);
  - suhde Statan validointiin (`validation/`), ettei sama tarkistus tule tehdyksi kahdesti.

## SimPathsEU:lle kerrottavaa

### PL:n väkiluvut 05:ssä: vuosi 2024 kymmenkertainen

*Kirjattu 2026-12-23 (käyttäjän pyyntö).*

SimPathsEU:n `input_processing/data_construction/UID_construction/PL/05_drop_hholds_slice_and_refactoring_PL.do` (`main` `24236fc`, `develop` `2f6b6c3`) skaalaa painot vuosittain Puolan väkilukuun. Vuoden 2024 luku on kymmenkertainen.

Luvut verrattiin 23.12.2026 Eurostatin taulukkoon `demo_pjan` (geo=PL, sex=T, age=TOTAL, unit=NR; päivitetty 10.12.2026):

| Vuosi | SimPathsEU | Eurostat | Huomio |
|---|---|---|---|
| 2024 (rivi 121) | 367 620 970 | 36 620 970 | ylimääräinen 7; lisätty `0a7013c`:ssä 27.11.2026 |
| 2022 | 37 073 357 | 36 889 761 | sama luku kuin vuonna 2021; oli jo pohjassa `e36727f` |
| 2010 | 38 095 352 | 38 022 869 | lisätty `0a7013c`:ssä; Eurostatissa sarjakatko (b), joten luku voi olla vanhemmasta versiosta |

- Muut vuodet (2011–2021 ja 2023) täsmäävät.
- Skripti korvaa painon `dwt` taajuuspainolla `dwtfq = round(dwt * multiplier)`, jossa `multiplier` on väkiluku jaettuna otoksen painojen summalla. Vuoden 2024 painot ovat siis kymmenkertaiset ja vuoden 2022 painot noin 0,5 % liian suuret.
- **Ei vaikuta FI:hin.** FI:n väkiluvut ovat `00A`:n globaaleissa `fi_pop_YYYY`. Ne tarkistettiin samana päivänä Eurostatia vastaan: kaikki 21 vuotta (2005–2025) täsmäävät.
- **Tehtävä:** kerro SimPathsEU:lle, esim. issuena upstreamin repoon. FI ei muokkaa PL:n tiedostoja (`CLAUDE.md`).

### PL:n työn tarjonnan hintavuosi: `LABOUR_SUPPLY_ESTIMATION_PRICE_YEAR` = 2023

*Kirjattu 2026-12-23 (upstreamin Java-committien läpikäynti, muutos-Sheet U15).*

SimPathsEU:n Java kertoo työn tarjonnan hyötymallin tulotermit estimoinnin hintavuoteen (`fe7f03a`, 9.10.2026). Upstreamin `input/PL/parameters.xlsx` antaa PL:lle vuoden 2023 (`main` `24236fc`).

- PL:n `PL master-elast.do` (`main`) käyttää kuitenkin aineistoa `PL_2019_b3` ja järjestelmää `PL_2018`. Jos PL:n estimaatit ovat vuoden 2018 hinnoissa, PL:n tulot kerrotaan 1,435:llä (PL:n `time_series_factor.xlsx`, inflation: 2023 143,5, 2015 100), kun oikea kerroin olisi 1,026 (2018: 102,6).
- PL:n estimaatit päivitettiin `4c5fe0c`:ssä (2.12.2026). Sen do-tiedostoja ei tarkistettu, joten upstream on voinut muuttaa hintavuoden.
- **Ei vaikuta FI:hin,** jos FI:n `parameters.xlsx`:ään lisätään oma arvo 2021 (`FORK_MIGRATION.md`).
- **Tehtävä:** kysy SimPathsEU:lta, mikä PL:n estimointien hintavuosi on.
