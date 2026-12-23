# Input processing — esikäsittelyputki

Tämä sivu kuvaa `input_processing/`-hakemiston skriptit, niiden tarkoituksen ja ajojärjestyksen. Tärkein kokonaisuus on GESIS EU-SILC -paneelidatan esikäsittely, joka tuottaa SimPathsFI:n lähtöväestön pohjaksi tarvittavat master-tiedostot.

---

## Hakemistorakenne

```
input_processing/
├── data_preprocessing/
│   ├── eusilcpanel_loop.do                 # Pääskripti: rakentaa masterD/H/R/P.dta (ks. alla)
│   └── process_total_population_csv.do     # Apuskripti: valmistelee painoskaalauksen väestötiedot
└── source_data_external/
    └── eurostat_total_population/
        └── eurostat_totalpopulation_by_country.tsv   # Eurostatin väestödatan lähdetiedosto
```

Skriptit tallentavat tuloksensa repon ulkopuolelle: väestötiedoston `totalpopulation_2006_2024.dta` kansioon `<path_totalpop_FI>/` ja masterit kansioon `<dir_ind>/eusilc_panel/`. Kansiot asetetaan 00A:n omassa kopiossa `00A_master_conditions_FI.do` kohdassa YOUR OWN PATHS. Kopio tehdään mallista `input_processing/00A_master_conditions_FI_template.do`, ja kopion nimestä poistetaan `_template` ennen ajoa. Asetukset ja polkujen merkintätapa: README, ["Your own paths"](README.md#your-own-paths).

---

## Ajojärjestys

1. **`process_total_population_csv.do`** — aja kerran. Lukee `eurostat_totalpopulation_by_country.tsv`:n ja tallentaa `totalpopulation_2006_2024.dta`:n.
2. **`eusilcpanel_loop.do`** — pääskripti. Lukee CSV-raakadatan suoraan, rakentaa ja tallentaa `masterD.dta`, `masterH.dta`, `masterR.dta`, `masterP.dta`.

---

## eusilcpanel_loop.do

### Yleiskuvaus

`eusilcpanel_loop.do` on pääskripti, joka korvaa aiemman `eusilcpanel_2024.ado`-lähestymistavan. Se lukee EU-SILC:n CSV-tiedostot suoraan vuosi kerrallaan ilman erillistä GESIS-muunnosvaihetta, rakentaa kaikki neljä master-tiedostoa (`masterD`, `masterH`, `masterR`, `masterP`) ja skaalaa painot Eurostatin väestöaineistoon.

### Konfigurointi (tiedoston alussa)

Polut ovat globaaleja, jotka asetetaan 00A:n omassa kopiossa `00A_master_conditions_FI.do` kohdassa YOUR OWN PATHS (malli `input_processing/00A_master_conditions_FI_template.do`, ks. README, ["Your own paths"](README.md#your-own-paths)). Aja kopio ensin samassa Stata-istunnossa. Skripti pysähtyy, jos jokin kolmesta globaalista puuttuu tai on yhä esimerkkiarvo. `out_path` on sama kansio, jonka `00A_master_conditions_FI.do` lukee nimellä `dir_long_eusilc`.

```stata
local csv_path "${path_eusilc_csv_FI}"
local out_path "${dir_ind}/eusilc_panel"
local pop_path "${path_totalpop_FI}/totalpopulation_2006_2024.dta"
local minloopyear 2006
local maxloopyear 2024
```

- **`csv_path`** — hakemisto, josta CSV-tiedostot löytyvät rakenteella `csv_path/MAA/VUOSI/UDB_lMAA2VVtyyppi.csv`
- **`out_path`** — hakemisto, johon master-tiedostot tallennetaan
- **`pop_path`** — `process_total_population_csv.do`:n tuottama väestötiedosto
- **`minloopyear`/`maxloopyear`** — käsiteltävä vuosiväli

### Käsiteltävät maat

```
EL  ES  FI  HU  IT  PL  SE
```

Huom: Kreikka käyttää tiedostonimissä tunnusta `GR` vuoteen 2008 saakka — skripti hoitaa tämän muunnoksen automaattisesti.

### Toimintalogiikka

Skripti käy jokaisen neljän tiedostotyypin (D, H, R, P) läpi erillisessä vaiheessa. D-vaihe ajetaan ensin, koska H/R/P-tiedostot liitetään D-tiedoston tuottamiin tunnisteisiin (`uhid`, `urtgrp`, `upid`).

#### Muuttujien käsittely vuosien välillä

Jokainen vuosi ladataan erikseen ja liitetään edellisiin `append using ..., force`-komennolla. `import delimited, asdouble` lukee **kaikki CSV:n sarakkeet automaattisesti** — skriptissä erikseen mainitut muuttujat ovat vain niitä, joille tarvitaan erityiskäsittely (tyyppimuunnos tai tunnisteen rakentaminen). Kaikki muut muuttujat kulkevat läpi koskemattomina.

`force`-optio sallii eri muuttujajoukot eri vuosina: jos muuttuja puuttuu jostakin vuodesta, Stata lisää sen automaattisesti puuttuvana (`.` tai `""`) niille havainnoille. Tämä hoitaa EU-SILC:n vuosittaiset rakennemuutokset automaattisesti:

- **Muuttuja ilmestyy myöhempänä vuotena** (esim. PB230 lisätty 2021): aiempien vuosien havainnot saavat puuttuvan arvon, myöhempien vuosien havainnot oikean arvon.
- **Muuttuja häviää myöhempänä vuotena** (esim. PL020 poistettu 2013): aiempien vuosien havainnot säilyttävät arvon, myöhempien vuosien havainnot saavat puuttuvan arvon.

Silmukka kulkee laskevassa järjestyksessä (`maxloopyear` → `minloopyear`), joten uudemmat vuodet lisätään ensin ja vanhemmat liitetään perään.

Ainoa poikkeus: `cap drop` -listat masterien siivouksessa poistavat eksplisiittisesti joitain D-tiedoston organisointimuuttujia, jotka ovat kopioituneet H/R/P-mastereihin mergen kautta mutta joita ei tarvita lopullisessa datassa (esim. `db010`, `db020`, `nrtgrp*`, `merge*`).

#### Pakolliset muuttujat — paneelirakenne

Seuraavat muuttujat ovat välttämättömiä tunnisteiden muodostamiseksi. Ne kaikki ovat läsnä koko tarkastelujakson ajan (2006–2024). Niille ei käytetä `cap`-kaappauksia, koska puuttuminen tarkoittaisi datavauriota.

| Muuttuja | Tiedostotyyppi | Käyttö |
|----------|---------------|--------|
| `DB010` / `db010` | D | Vuosi (`year`) |
| `DB020` / `db020` | D | Maakoodi (`country`); `cap tostring` koska teoriassa voi tulla numeerisena |
| `DB030` / `db030` | D | Kotitaloustunnus (`hid`); `tostring` ilman `cap` |
| `DB075` / `db075` | D | Kiertoryhmä (`rotation_group`); käytetään `uhid`/`urtgrp`-tunnisteiden rakentamiseen |
| `DB040` / `db040` | D | Aluekoodi (NUTS); `cap tostring` — voi olla numeerinen tai puuttua |
| `HB010` / `hb010` | H | Vuosi |
| `HB020` / `hb020` | H | Maakoodi; `cap tostring` |
| `HB030` / `hb030` | H | Kotitaloustunnus; `tostring` ilman `cap` |
| `RB010` / `rb010` | R | Vuosi |
| `RB020` / `rb020` | R | Maakoodi; `cap tostring` (maatunnus aina string, cap on varotoimenpide) |
| `RB030` / `rb030` | R | Henkilötunnus (`pid`); `tostring` ilman `cap` |
| `RB040` / `rb040` | R | Kotitaloustunnus; `tostring` ilman `cap` |
| `PB010` / `pb010` | P | Vuosi |
| `PB020` / `pb020` | P | Maakoodi; `cap tostring` |
| `PB030` / `pb030` | P | Henkilötunnus; `tostring` ilman `cap` |

#### Nimetyt tostring/destring-muuttujat — vuosien väliset muutokset

Seuraavien muuttujien tyyppi tai olemassaolo vaihtelee vuosittain. `cap tostring` / `cap destring` hoitaa kaikki kolme tapausta hiljaisesti: (1) muuttuja on numeerinen → muutetaan stringiksi, (2) muuttuja on jo string → ei tehdä mitään, (3) muuttujaa ei ole → ei tehdä mitään, ja myöhempi `append ..., force` lisää sen puuttuvana.

| Muuttuja | Tiedostotyyppi | Läsnä | Komento | Syy |
|----------|---------------|-------|---------|-----|
| `DB040` | D | koko jakso | `cap tostring` | NUTS-koodi; voi tulla numeerisena joissakin maissa |
| `HB020` | H | koko jakso | `cap tostring` | varotoimenpide |
| `RB245` | R | koko jakso | `cap tostring` | NUTS-koodi tai vastaava; tyyppi vaihtelee |
| `RB250` | R | koko jakso | `cap tostring` | haastattelutapa; voi tulla numeerisena |
| `PB230` | P | 2021→ | `cap tostring` | syntymämaa; ei ole pre-2021 tiedostoissa |
| `PB240` | P | 2021→ | `cap tostring` | kansalaisuusmaa; ei ole pre-2021 tiedostoissa |
| `PY092G_F`–`PY143G_F` | P | 2021→ | `cap destring` | tulokomponenttien lippumuuttujat; ei ole pre-2021 tiedostoissa; `cap` estää kaatumisen |

#### D-tiedostot (Household register)

1. Iteroidaan vuodet `maxloopyear` → `minloopyear` (laskevasti).
2. Kullekin vuodelle: ladataan kaikkien maiden CSV-tiedostot, yhdistetään (`append`), muodostetaan kotitaloustunniste `uhid = country + rotation_group + drpout_year + hid` ja kiertogrouptunniste `urtgrp`.
3. **Ankkurivuosi** (`maxloopyear`): kaikki kiertogroups hyväksytään sellaisenaan, tallennetaan `masterD`:ksi.
4. **Ei-ankkurivuodet**: päällekkäiset kotitaloudet (jotka esiintyvät jo myöhemmässä julkaisussa) poistetaan kahdessa vaiheessa:
   - Merge edelliseen vuoteen → `keep if _merge == 1` (ei ole myöhemmässä)
   - Urtgrp-tarkistukset kahteen seuraavaan vuoteen (N+2, N+3)
5. Yhdistetään `masterD`:hen (`merge 1:1 year uhid`).

#### H-tiedostot (Household data)

- Sama vuosisilmukka kuin D:llä.
- Liitetään D-tiedoston `dfile{loopyear}`-tunnisteisiin (`merge 1:1 year country hid`), jotta vain paneelikotitaloudet säilyvät.
- Yhdistetään `masterH`:hen vuosi kerrallaan (`merge 1:1 year uhid`).

#### R-tiedostot (Personal register)

- Muodostetaan yksilötunniste `upid = suhid + pid` (suhid on uhid:n 7 ensimmäistä merkkiä).
- Liitetään D-tiedoston `dfile{loopyear}`-tunnisteisiin (`merge m:1 year country hid`).
- Yhdistetään erissä (3 erää) muistiongelmien välttämiseksi.

#### P-tiedostot (Personal data)

- Liitetään R-tiedoston `rfile{loopyear}`-tunnisteisiin (`merge 1:m year country pid`) kotitalous- ja yksilötunnisteiden saamiseksi.
- Yhdistetään samalla erä-logiikalla kuin R.

#### Painojen skaalaus

Sekä R- että P-master-tiedostoille skaalataan painot vertaamalla kiertogrouppien painosummia koko maan väestösummaan:

```
rscale = wgroup / wcountry
rb060s = rscale × rb060     # R-tiedoston painotettu paino
pb080s = pscale × pb080     # P-tiedoston painotettu paino
```

Viittausväestö: `totalpopulation_2006_2024.dta` (lähde: Eurostat `demo_pjan`).

### Tulostiedostot

| Tiedosto | Sisältö |
|----------|---------|
| `masterD.dta` | Kotitalousrekisteri, paneelirakenne-muuttujat, `yrelease` |
| `masterH.dta` | Kotitalousdata (HH/HS/HY-muuttujat), liitetty D:hen |
| `masterR.dta` | Henkilörekisteri, skaalatut painot (`rb060s`, `rb064s`) |
| `masterP.dta` | Henkilödata, skaalatut painot (`pb080s`) |

---

## process_total_population_csv.do

Apuskripti, joka valmistelee `totalpopulation_2006_2024.dta`:n painoskaalauksen käyttöön.

**Lähde:** Eurostat `demo_pjan` -taulukko (populaatio vuoden alussa, ikä kaikki, sukupuoli kaikki).  
Lataa osoitteesta: `https://ec.europa.eu/eurostat/databrowser/view/demo_pjan/default/table`  
Tallenna TSV-muodossa nimellä `eurostat_totalpopulation_by_country.tsv`.

**Toiminta:**
1. Lukee TSV-tiedoston, nimeää vuosisarakkeet (`y2005`–`y2025`)
2. Erottelee maatunnisteen pilkkuerotetusta avaimesta (`keyvar5 → country`)
3. Suodattaa maat: EL, ES, FI, HU, IT, PL, SE
4. Muotoilee leveästä pitkään (`reshape long`)
5. Siivoaa Eurostatin lippumerkit (`b`, `e`, `p`)
6. Rajaa vuodet 2006–2024, tallentaa `totalpopulation_2006_2024.dta`

**Konfigurointi:** skripti lukee TSV:n kansiosta `<path_totalpop_FI>/` ja tallentaa `.dta`:n samaan kansioon. Kansio asetetaan 00A:n omassa kopiossa kohdassa YOUR OWN PATHS, ja kopio ajetaan ensin samassa Stata-istunnossa. TSV:n kopio on repossa kansiossa `input_processing/source_data_external/eurostat_total_population/`.

---

## GESIS-vuosiskriptit

GESISin 80 alkuperäistä setup-skriptiä (2005–2024 × D/H/R/P) eivät ole tässä repossa. `eusilcpanel_loop.do` lukee CSV-tiedostot suoraan, eikä se tarvitse niitä. Skriptit saa GESISiltä: https://www.gesis.org/en/missy/materials/EU-SILC/setups.

Alla on niiden vuosien väliset erot, koska ne kuvaavat EU-SILCin rakenteen muutoksia.

---

## GESIS-skriptien rakenteelliset erot vuosittain

### D-tiedosto — Household register

| Muuttuja | 2005–13 | 2014–18 | 2019–21 | 2022–24 |
|----------|:-------:|:-------:|:-------:|:-------:|
| DB090 (cross-sekt. paino) | ✓ | — | — | — |
| DB095 (pitkittäispaino) | — | ✓ | ✓ | ✓ |
| DB050 (primääristratum, vain CH) | — | — | ✓ | ✓ |
| DB076 (haastatteluaalto) | — | — | — | ✓ |

| Vuosi | Muutos |
|-------|--------|
| **2014** | `DB090` → `DB095`: painomuuttuja vaihtuu poikkileikkaus- → pitkittäispainoksi |
| **2019** | `DB050` lisätään (primääristratum, vain Sveitsi); `replace DB040=""` saa lisäehdon `if DB040==" "` |
| **2022** | `DB076` lisätään (haastatteluaallon numero) |
| **2024** | `DB040`-selite uudistuu: NUTS1/NUTS2-yhdistelmä, FI-koodimuunnos FI20→FI1B |

---

### R-tiedosto — Personal register: 2021-uudistus

**Poistetut 2021:**

| Muuttuja | Selite |
|----------|--------|
| `RB070` | Syntymäkvartaali |
| `RB140`, `RB150` | Kotitaloudesta poistumisen kvartaali ja vuosi |
| `RB160` | Kotitaloudessa vietettyjen kuukausien lkm. tulokausien aikana |
| `RB170` | Pääasiallinen toimintastatus tulokausien aikana |
| `RB180`, `RB190` | Kotitalouteen muuton kvartaali ja vuosi |
| `RB210` | Perustoimintastatus |
| `RB260` | Haastattelutyyppi |
| `RB270` | Sijaisvastaajan henkilötunnus |

**Lisätyt 2021:**

| Muuttuja | Selite |
|----------|--------|
| `RB032` | Järjestysnumero kotitaloudessa |
| `RB065`, `RB066` | Pitkittäispaino (5 v ja 6 v kesto) |
| `RB081`, `RB082` | Ikä tulokauden lopussa / haastatteluhetkellä |
| `RB211` | Pääasiallinen toimintastatus (itse ilmoitettu) |
| `RB280` | Syntymämaa |
| `RB285` | Asuinmaassa asuttu aika täysinä vuosina |
| `RB290` | Pääasiallisen kansalaisuuden maa |

---

### H-tiedosto — Household data: 2021-uudistus

Tulomuuttujien imputointisufiksi muuttuu `_I` → `_IF` vuodesta 2021 alkaen.

**Poistetut 2021:** `HB080`, `HB090`, `HH031`, `HH040`, `HH061`, `HH081`, `HH091`, `HS070`, `HS080`, `HS100`, `HS130`, `HS140`, kaikki `HY*_I`-muuttujat.

**Lisätyt 2021:** `HB110`–`HB130` (kotitaloustyyppi/koko/haastattelutapa), `HI010`–`HI040` (tulomuutos, syy, odotukset), `HS022` (alennetut energiakustannukset), `HY121G/N`, `HY051`–`HY054G_IF`, kaikki `HY*_IF`-muuttujat.

---

### P-tiedosto — Personal data: inkrementaaliset ja 2021-uudistus

| Vuosi | Muutos |
|-------|--------|
| **2009** | `PL031` ja `PL211A`–`PL211L` lisätään |
| **2010** | `PL051` lisätään |
| **2013** | `PL020`, `PL025` poistetaan |
| **2021** | `PE040`→`PE041`; `PL040`→`PL040A`/`B`; `PL051`→`PL051A`/`B`; `PY*_I`→`PY*_IF`; uudet `PL032`, `PL141`, `PL145`, `PL271`, `PB205`, `PB230`, `PB240`, `PB270`, `PW010`, `PW191`, `PY091`–`PY094G_IF` |

---

## Maaluettelot vuosittain (GESIS-skriptit, D-tiedosto)

| Vuosi | Maat | Huomiot |
|-------|------|---------|
| 2005 | AT BE EE EL ES FI FR IE IS IT LU NO SE | D/H muokattu manuaalisesti — alkuperäinen joukko suurempi |
| 2006 | + CY CZ DK HU LT LV NL PL PT SI SK UK | UK liittyy |
| 2007 | + BG | Bulgaria |
| 2008 | + RO | Romania |
| 2009 | + MT | Malta |
| 2011 | + HR | Kroatia |
| 2014 | + CH RS | Sveitsi ja Serbia |
| 2018 | + DE | Saksa |
| 2019 | (UK) | Brexit — UK kommentoitu pois |
| 2020 | (DE) (UK) | Saksa kommentoitu pois |
| 2021 | (DE) (IS) (UK) | Islanti kommentoitu pois |
| 2022 | (DE) (IS) (UK) | — |
| 2023 | + DE, (IS) (LU) (UK) | Saksa takaisin; Luxemburg kommentoitu |
| 2024 | + LU, (IS) (UK) | Luxemburg takaisin |
