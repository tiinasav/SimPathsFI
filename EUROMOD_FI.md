# EUROMOD FI — donoriaineiston tuotanto

Tämä sivu kuvaa, miten SimPathsFI:n vero- ja etuuslaskennan **donoriaineisto** tuotetaan EUROMODin FI-politiikkajärjestelmästä: ympäristön pystytys, mallin hankinta, ajo ja tiedostojen sijoitus repositoryyn.

Donoriaineisto on eri asia kuin lähtöväestö. Donorit vastaavat vero- ja etuuslaskennasta (`DonorPerson`, `TaxEvaluation`, Mahalanobis-täsmäytys); simuloitava väestö tulee erikseen EU-SILC-putkesta (ks. [INPUT_PROCESSING.md](INPUT_PROCESSING.md)).

---

## 1. Kokonaiskuva

Ajaminen vaatii kolme osaa, joista vain yksi tulee pip-asennuksen mukana:

| Osa | Mistä | Alusta |
|---|---|---|
| Laskentamoottori | `euromod`-pip-paketin mukana (`euromod/libs/*.dll`) | .NET Standard 2.0 → toimii Linuxilla monon kautta |
| Mallipuu (`XMLParam/`) | JRC:n julkinen malliversio, ladataan erikseen | alustariippumatonta XML:ää, ei asenneta vaan puretaan |
| Syöttöaineisto (`Input/*.txt`) | EU-SILC-pohjainen mikroaineisto (Eurostat-lisenssi) tai julkaisun mukana tuleva harjoitusdata | tab-eroteltu tekstitiedosto |

Mallipaketin ohjeen **"Prerequisites: Windows 7 or later" koskee EUROMODin käyttöliittymäohjelmaa, ei mallipakettia eikä konnektoria.** Moottorin DLL:t on käännetty .NET Standard 2.0:lle, joka on nimenomaan alustariippumaton kohde.

Lopputuote on 15 tiedostoa `fi_2011_std.txt` … `fi_2025_std.txt`. `input/FI/EUROMODpolicySchedule.xlsx` listaa niistä vuodet 2011–2024 (ks. kohta 7).

---

## 2. Ympäristö: EUROMOD-konnektori R:stä

### Omat polut

Repositoriossa ei ole kenenkään koneen polkuja (2026-12-23). Jokainen asettaa omansa kerran, repositorion ulkopuolelle:

- **Stata:** kopioi `input_processing/simpathsfi_paths_FI_TEMPLATE.do` Statan PERSONAL-kansioon nimellä `simpathsfi_paths_FI.do` (kansion näkee Statan komennolla `sysdir`; Linuxilla yleensä `~/ado/personal/`) ja täytä polut. `00A_master_conditions_FI.do`, `eusilcpanel_loop.do` ja `process_total_population_csv.do` lukevat sen. Malli kertoo, mitä kukin globaali on.
- **R:** ympäristömuuttujat tiedostoon `~/.Renviron`. R lukee sen käynnistyessään, joten käynnistä R uudelleen muutoksen jälkeen. Käytä absoluuttisia polkuja.
- **Python ja komentorivi:** samat muuttujat tiedostoon `~/.bashrc` (`export NIMI=arvo`), tai anna Python-skripteille polku argumenttina (`--model-path`).

| Muuttuja | Mikä | Kuka lukee |
|---|---|---|
| `SIMPATHSFI_REPO` | repositorion kansio (`input/` ja `input_processing/` ovat siinä) | `tools/euromod_donor_compare_FI.R`, `tools/simpaths_run_diagnostics.R`, `ls_hours_donor_panel_compare_FI.R`, `tools/euromod_donor_run_FI.R` (loppujen tarkistukset) |
| `SIMPATHSFI_BUILD` | kansio, jossa malli käännetään ja ajetaan (`output/` on siinä); tyhjä = `SIMPATHSFI_REPO` | `tools/simpaths_run_diagnostics.R` |
| `SIMPATHSFI_EUROMOD_MODEL` | EUROMOD-mallin kansio, `XMLParam/`-hakemiston emokansio (kohta 3) | `tools/euromod_donor_run_FI.R`, `em_unemp_vars_FI.py`, `em_var_readers_FI.py` |
| `SIMPATHSFI_EUROMOD_OUT` | EUROMOD-ajojen tuloskansioiden emokansio | `tools/euromod_donor_run_FI.R`, `tools/euromod_donor_compare_FI.R` |
| `SIMPATHSFI_PYTHON` | Python, jossa on `euromod`-paketti | `tools/euromod_donor_run_FI.R` |

Esimerkki tiedostosta `~/.Renviron` (vaihda omat polkusi):

```
SIMPATHSFI_REPO=/home/<käyttäjä>/SimPathsFI
SIMPATHSFI_EUROMOD_MODEL=/home/<käyttäjä>/EUROMOD/malli/EUROMOD_RELEASES_J2.54+
SIMPATHSFI_EUROMOD_OUT=/home/<käyttäjä>/EUROMOD
SIMPATHSFI_PYTHON=/home/<käyttäjä>/.local/share/r-miniconda/envs/r-reticulate/bin/python
```

Statan `em_python` ja `em_models` ovat samat polut kuin `SIMPATHSFI_PYTHON` ja `SIMPATHSFI_EUROMOD_MODEL`.

### Konnektori

```r
library(reticulate)
use_python(Sys.getenv("SIMPATHSFI_PYTHON"), required = TRUE)
py_install("euromod==0.2.11", pip = TRUE)
em <- import("euromod", convert = FALSE)
```

Runtime asennetaan conda-forgesta (`mono` tai `dotnet-runtime`), **ei anaconda-kanavasta**.

### Neljä sudenkuoppaa

1. **`use_python()` on session-kohtainen.** Se on ajettava ennen ensimmäistä Python-kutsua, joka tapauksessa uudelleen R:n uudelleenkäynnistyksen jälkeen. Muuten reticulate alustaa jonkin muun Pythonin ja `import("euromod")` kaatuu `ModuleNotFoundError`-virheeseen, vaikka paketti on asennettu. Pysyvä ratkaisu: `Sys.setenv(RETICULATE_PYTHON = "...")` projektin `.Rprofile`-tiedostoon.
2. **`convert = FALSE` on käytännössä pakollinen.** `load_data()` tallentaa aineiston polun ja tunnisteen pandas-DataFramen `attrs`-kenttään, ja `run()` lukee ne sieltä. Automaattinen R-muunnos hävittää `attrs`-kentän.
3. **Kokonaislukuindeksi on `0L`, ei `0`.** Containerin `__getitem__` testaa `type(arg) == int`; R:n `0` menee Pythoniin liukulukuna, jolloin paluuarvo on hiljaisesti `NULL` — ei virhettä. Käytä mieluummin nimiä: `fi$systems["FI_2021"]`.
4. **Ei-numeeriset sarakkeet katoavat ilman varoitusta.** `run()` tekee `data.select_dtypes(['number'])`. Tarkista `ncol()` ennen ja jälkeen.

---

## 3. Mallin hankinta ja purkaminen

Lataus: `https://euromod-web.jrc.ec.europa.eu/download-euromod`, osiot "Model" ja "Input microdata".

```bash
unzip -q latest_public_model_release.zip -d ~/EUROMOD/malli
find ~/EUROMOD/malli -maxdepth 3 -type d -name XMLParam
```

`MODEL_PATH` on `XMLParam`-hakemiston **emokansio**, esim. `~/EUROMOD/malli/EUROMOD_RELEASES_J2.54+`. Sama polku menee ympäristömuuttujaan `SIMPATHSFI_EUROMOD_MODEL` ja Statan globaaliin `em_models` (kohta 2).

```
<MODEL_PATH>/
├── XMLParam/
│   ├── Countries/FI/   ← FI.xml, FI_DataConfig.xml, FI.png
│   └── Config/
├── Input/              ← <CC>_training_data.txt jokaiselle maalle + DRD-dokumentit
└── Output/
```

Pura **paikalliselle levylle, älä verkkolevylle**: konnektori kirjoittaa `Output/`-hakemistoon, ja jos julkaisusta puuttuu `Extensions.xml`, `Model()` muuntaa projektin EM3-formaattiin ja kirjoittaa `EM3Translation`-hakemiston projektin sisään.

> **Huom.** Muunnos kerää virheensä listaan, jota konnektori ei lue eikä tulosta. Jos muunnos epäonnistuu osittain, siitä ei tule ilmoitusta — vika näkyy vasta myöhemmin puuttuvina systeemeinä. Tarkista muunnoksen jälkeen, että `mod$countries` listaa maat.

---

## 4. FI-mallin sisältö

```r
MODEL_PATH <- Sys.getenv("SIMPATHSFI_EUROMOD_MODEL")
mod <- em$Model(MODEL_PATH)          # ensimmäinen kutsu tekee EM3-muunnoksen, kestää minuutteja
fi  <- mod$countries["FI"]
fi$systems
fi$datasets
```

Julkaisu J2.54+ sisältää systeemit `FI_2007` … `FI_2026`, eli SimPathsFI:n tarvitsemat `FI_2011` … `FI_2024` kokonaan.

### Aineistojen saatavuus systeemeittäin

Jokainen (systeemi, aineisto) -pari on erikseen määriteltävä mallin data-konfiguraatiossa. Tarkista näin:

```r
for (v in 2011:2024) {
  s <- fi$systems[paste0("FI_", v)]
  rivit <- iterate(s$datasets, function(d)
    sprintf("%s[bestMatch=%s]", py_to_r(d$name), py_to_r(d$bestMatch)))
  cat(sprintf("FI_%d: %s\n", v, paste(rivit, collapse = ", ")))
}
```

| Aineisto | Saatavuus | Huomio |
|---|---|---|
| `FI_training_data` | **kaikki 14 systeemiä** | `bestMatch=no`, mutta konfiguroitu — riittää koko putken testaamiseen |
| `FI_2021_b1_2015_03_e2` | vain `FI_2020`, `FI_2021`, `FI_2022` | oikea EU-SILC-aineisto; muita pareja ei tarvitse lisätä (ks. alla) |
| `FI_<vuosi>_hhot` | systeemikohtainen | Hypothetical Household Toolin keinotekoiset kotitaloudet, ei oikeaa mikroaineistoa |

**Pareja ei tarvitse lisätä (käyttäjän havainto syyskuussa 2026):** konnektori ajaa järjestelmän myös aineistolla, jota ei ole määritelty sille pariksi. Esimerkiksi FI_2011 ajettiin aineistolla `FI_2021_b1_2015_03_e2` loppuun, ja se kirjoitti `fi_2011_std.txt`:n. Näin tehtiin vuodet 2011–2019 ja 2023–2024 ilman muutoksia malliin, ja vuosi 2025 tehdään samoin. Ajo tulostaa korotusta koskevia varoituksia, esimerkiksi "uprated with default factor" ja "parts of yse do not sum up". Ne eivät estä ajoa.

Käyttöliittymä suodattaa oletuksena vain best match -aineistoihin, minkä vuoksi `FI_training_data` ei näy siellä ilman suodatuksen poistoa. Konnektori ei suodata lainkaan.

> **Tarkennus 2026-09-28:** yllä oleva taulukko kattaa vain donoriajon kannalta keskeiset aineistot. Mallin FI-konfiguraatioon on rekisteröity myös muita oikeita mikroaineistoja (alla). Rekisteröinti ei tarkoita, että aineistotiedosto on levyllä: oikeat syöteaineistot ladataan erikseen ("Input microdata"). Palvelimella on vahvistetusti `FI_2024_b1_2015_03_e2.txt` ja `FI_2022_b1_2015_03_e2.txt` (`Input/`; jälkimmäisen luki `input_processing/labour_supply/test_id_match_euromod_panel_FI.do` 2026-09-28).

### Rekisteröidyt FI-aineistot (tarkistettu 2026-09-28)

```bash
"$SIMPATHSFI_PYTHON" - <<'EOF'
import os
from euromod import Model
mod = Model(os.environ["SIMPATHSFI_EUROMOD_MODEL"])
fi = mod.countries["FI"]
for d in fi.datasets:
    print(d)
EOF
```

Oikeat mikroaineistot (`yearCollection` = keruuvuosi, `yearInc` = tulojen viitevuosi); lisäksi `FI_training_data` ja keinotekoiset `FI_<vuosi>_hhot` 2009–2026:

| Aineisto | Keruuvuosi | Tulovuosi |
|---|---|---|
| `FI_2008_a3` | 2008 | 2007 |
| `FI_2010_a2`, `FI_2010_a2_2010_03_e1` | 2010 | 2009 |
| `FI_2012_a3` | 2012 | 2011 |
| `FI_2014_a3` | 2014 | 2013 |
| `FI_2015_a3`, `FI_2015_a3_2015_03_e2` | 2015 | 2014 |
| `FI_2016_a3` | 2016 | 2015 |
| `FI_2017_a2` | 2017 | 2016 |
| `FI_2018_a1` | 2018 | 2017 |
| `FI_2019_a1`, `FI_2019_a1_2015_03_e2` | 2019 | 2018 |
| `FI_2020_b1_2015_03_e2` | 2020 | 2019 |
| `FI_2021_b1_2015_03_e2` | 2021 | 2020 |
| `FI_2022_b1_2015_03_e2` | 2022 | 2021 |
| `FI_2024_b1_2015_03_e2` | 2024 | 2023 |

Keruuvuoden 2023 aineistoa ei ole. Nimen loppuosa `_2015_03_e2` tarkoittaa aineistoa, johon on imputoitu kotitalouksien kulutusmenot kulutustutkimuksesta (HBS) 2015 välillisten verojen simulointia varten. EUROMODin maaraportti (Suomi 2022–2025) kuvaa näin aineiston FI_2024_b1_2015_03_e2, ja laajennuksen `xs*`-muuttujat (COICOP-luokat) sekä muut `x`-muuttujat (`xhc`, `xmp`, `xpp` jne.) näkyvät myös tulostiedostoissa. Henkilöt, tunnisteet ja EU-SILC-pohjaiset muuttujat ovat samat kuin perusaineistossa (esim. `FI_2022_b1`); EUROMODin tietokuvauksia (DRD) on kummallekin oma, esim. `DRD_FI_2022_b1.xls` ja `DRD_FI_2022_b1_2015_03_e2.xls`. Loppuosa esiintyy vain aineistoissa, joilla `readXVariables = yes` ja `coicopVersion = 2003`. Koodien `03` ja `e2` merkitystä ei ole vahvistettu; `e2` on todennäköisesti laajennuksen versio (vrt. `FI_2010_a2_2010_03_e1`, jonka pohjana on HBS 2010). Työn tarjonnan putki käyttää laajennettua versiota, koska vain se on rekisteröity malliin; kulutusmuuttujia se ei käytä. Palvelimen `Input/`-kansiossa on lisäksi sen koko vuoden kopio `FI_2022_b1_2015_03_e2_fy.txt`, jonka `input_processing/labour_supply/do-files_FI/donors_fullyear_FI.do` kirjoittaa ja jolla donorit ajetaan (CHANGES 937).

Oikeat aineistot järjestelmittäin 2019–2026 (`*` = bestMatch; ilman `hhot`-aineistoja; kaikissa lisäksi `FI_training_data`, `FI_2010_a2_2010_03_e1` ja `FI_2015_a3_2015_03_e2`):

| Järjestelmä | Muut liitetyt aineistot |
|---|---|
| `FI_2019` | `FI_2017_a2`, `FI_2018_a1`, `FI_2019_a1`, `FI_2019_a1_2015_03_e2`, `FI_2020_b1_2015_03_e2`* |
| `FI_2020` | `FI_2018_a1`, `FI_2019_a1`, `FI_2019_a1_2015_03_e2`, `FI_2020_b1_2015_03_e2`, `FI_2021_b1_2015_03_e2`* |
| `FI_2021` | `FI_2019_a1`, `FI_2019_a1_2015_03_e2`, `FI_2020_b1_2015_03_e2`, `FI_2021_b1_2015_03_e2`, `FI_2022_b1_2015_03_e2`* |
| `FI_2022` | `FI_2020_b1_2015_03_e2`, `FI_2021_b1_2015_03_e2`, `FI_2022_b1_2015_03_e2`* |
| `FI_2023` | `FI_2022_b1_2015_03_e2`, `FI_2024_b1_2015_03_e2`* |
| `FI_2024` | `FI_2022_b1_2015_03_e2`, `FI_2024_b1_2015_03_e2`* |
| `FI_2025` | `FI_2024_b1_2015_03_e2`* |
| `FI_2026` | `FI_2024_b1_2015_03_e2`* |

EUROMODin bestMatch on siis se aineisto, jonka tulovuosi on järjestelmän vuosi; jos sellaista ei ole, uusin sitä edeltävä (`FI_2022` → `FI_2022_b1`, koska keruuvuoden 2023 aineistoa ei ole; `FI_2024`–`FI_2026` → `FI_2024_b1`). Regression 11 uusi putki käyttää `FI_2022_b1_2015_03_e2` + `FI_2021` (`00A_master_conditions_FI.do`: `file_input`, `policy_year`; käyttäjän päätös 2026-09-28, koska 2024-aineisto on vielä keskeneräinen).

---

## 5. Donoriajo

### Miksi kaikki vuodet ajetaan samalla aineistolla

`TaxDonorDataParser.constructAggregateTaxDonorPopulationCSVfile` yhdistää vuositiedostot **sarakkeittain rivipositiona**, ei id:n perusteella: politiikasta riippumattomat muuttujat luetaan vain ensimmäisestä tiedostosta, politiikkariippuvaiset jokaisesta erikseen. Rivin *i* on siis oltava sama henkilö joka tiedostossa. `TaxDonorDataParser.java:510` tarkistaa tämän rivimäärästä ja keskeyttää ajon:

```
ERROR - the EUROMOD policy scenario textfile <nimi>.txt has N rows, which is not the
same number as at least one other EUROMOD .txt file!
```

EUROMODin oma käytäntö on päinvastainen: jokainen politiikkavuosi ajetaan sen omalla best match -aineistolla, jolloin rivimäärät vaihtelevat. SimPathsin donorirakenne vaatii kiinteän väestön, jotta politiikkamuutoksen vaikutus erottuu väestön muutoksesta.

### Ajo

Valmis skripti: `tools/euromod_donor_run_FI.R` (2026-12-01). Sen alussa on asetusosio: aineisto (`DATASET`, oletuksena `FI_2022_b1_2015_03_e2`), vuodet (`YEARS`, oletuksena 2011–2025), syötetiedosto (`INPUT_FILE`, oletuksena aineiston koko vuoden kopio `_fy`) ja polut (ympäristömuuttujista, kohta 2). Skripti ensin tarkistaa, että järjestelmä–aineisto-parit on määritelty. Sitten se ajaa vuodet, tarkistaa kansion kaikkien tiedostojen rivimäärät ja sarakkeet ja tulostaa SimPathsin jatkovaiheet. Alla on sen ydin:

```r
DATASET <- "FI_training_data"                # tai "FI_2022_b1_2015_03_e2" oikealle ajolle (skripti lukee sen _fy-kopion)
OUT     <- file.path(Sys.getenv("SIMPATHSFI_EUROMOD_OUT"), paste0("output_", DATASET))
dir.create(OUT, showWarnings = FALSE)

data <- fi$load_data(DATASET)                # sama aineisto kaikille vuosille

for (v in 2011:2024) {
  fi$systems[paste0("FI_", v)]$run(data, DATASET, outputpath = OUT, verbose = FALSE)
}
```

Tuloshakemisto nimetään aineiston mukaan ja polku johdetaan samasta muuttujasta. Tämä ei ole kosmetiikkaa: tiedostonimet tulevat systeemin nimestä (`fi_2011_std.txt`), joten kahdella eri aineistolla ajettua settiä ei voi erottaa toisistaan tiedostotasolla — vain hakemiston nimi kertoo kumpi on kumpi. Polun johtaminen `DATASET`-muuttujasta estää myös sen, että uusi ajo kirjoittuisi vanhan päälle.

Tiedostonimet tulevat EUROMODin standardi-outputfunktiosta (`Output_Std`) ja ovat **pieniä kirjaimia**: `fi_2011_std.txt` … `fi_2024_std.txt`. `input/FI/EUROMODpolicySchedule.xlsx` on kirjoitettu vastaamaan tätä, samoin kuin PL:n oma aikataulu. Linux on kirjainkokoherkkä, joten nimien on täsmättävä tarkalleen.

Tarkistus:

```r
f <- list.files(OUT, pattern = "^fi_[0-9]{4}_std\\.txt$", full.names = TRUE)
table(sapply(f, function(x) length(readLines(x))))   # yksi ainoa arvo
```

---

## 6. Jälkikäsittely: puuttuvat sarakkeet

Harjoitusdatasta tuotetusta outputista puuttuu `dct` (maakoodi), joka on pakollinen myös harjoitustilassa (`TaxDonorParserTraining.DONOR_STATIC_VARIABLES_TRAINING`). Lisää se tekstitasolla, jolloin lukuformaatit säilyvät muuttumattomina:

```bash
cd "$SIMPATHSFI_EUROMOD_OUT/output_FI_training_data"
for f in fi_20{11..24}_std.txt; do
  awk -F'\t' -v OFS='\t' 'NR==1{print $0,"dct"; next} {print $0,4}' "$f" > "tmp_$f" && mv "tmp_$f" "$f"
done
```

`dct = 4` on Suomen EUROMOD-maakoodi (`Country.java`).

### Aluemuuttuja: `drgn1` vs. `drgn2`

EUROMODin FI-donoriaineistossa `drgn1` (NUTS1) saa koko Manner-Suomelle arvon 1 eikä sisällä alueellista vaihtelua; aito nelitasoinen NUTS2-jako (FI19, FI1B, FI1C, FI1D) on `drgn2`:ssa. Java lukee tämän maakohtaisesti `Country.getRegionVariableName()`-getteristä.

| Ajotapa | Aluesarake |
|---|---|
| `-t true` (harjoitus) | ei lueta lainkaan — kumpikaan ei tarvita |
| ilman `-t` (oikea) | `drgn2` on pakollinen; `drgn1` ei enää tarvita |

> **Nimitörmäys:** Stata-puolen `02_create_variables_FI.do` rakentaa EU-SILC:stä muuttujan nimeltä `drgn1`, joka kuitenkin sisältää samat neljä NUTS2-aluetta. Sama nimi tarkoittaa siis eri asiaa donoritiedostossa kuin mallin lähtöväestössä.

---

## 7. Tiedostojen sijoitus

Valmiit donoritiedostot siirretään Linux-palvelimen koodikansioon. **Harjoitussetti:**

```
$SIMPATHSFI_REPO/input/FI/EUROMODoutput/training/
```

```bash
DEST="$SIMPATHSFI_REPO/input/FI/EUROMODoutput/training"
mkdir -p "$DEST"
cp "$SIMPATHSFI_EUROMOD_OUT"/output_FI_training_data/fi_20{11..24}_std.txt "$DEST/"
ls "$DEST" | wc -l      # 14
```

Oikea (lisensoitu) donorisetti menee vastaavasti yhtä tasoa ylemmäs, `training/`-hakemiston sijaan:

```
$SIMPATHSFI_REPO/input/FI/EUROMODoutput/
```

`Parameters.getEuromodOutputDirectory()` valitsee näiden välillä `-t`-lipun perusteella.

**Mitkä tiedostot luetaan (tarkistettu `SimPathsStart.java`:sta ja `Parameters.java`:sta 2026-12-01):** donorit rakennetaan aina niistä `input/FI/EUROMODpolicySchedule.xlsx`:n riveistä, joilla on aloitusvuosi. Rivi ilman aloitusvuotta jätetään pois.
- **Setup ilman GUI:ta (`-Setup`):** aikataulu luetaan sellaisenaan.
- **GUI:n aloitusikkuna:** aikataulutaulukossa näkyvät hakemiston kaikki `.txt`-tiedostot (paitsi `_EMHeader.txt`-päätteiset). Aikataulussa jo olevat saavat sieltä vuotensa, uudet jäävät tyhjiksi ja siis pois, ellei niille kirjoiteta vuotta. Taulukko tallennetaan aikatauluksi.
- **Valitsin `--rewrite-policy-schedule`:** aikataulu kirjoitetaan uudelleen hakemiston kaikista `.txt`-tiedostoista, ja aloitusvuosi otetaan tiedostonimestä. Ylimääräiset tiedostot tulevat siis mukaan, ja `TaxDonorDataParser` keskeyttää Setupin erisuuruisten rivimäärien takia.

Siksi hakemistossa kannattaa pitää vain saman aineiston vuositiedostot.

**Nykyinen oikea donorisetti (tarkistettu 16.12.2026):**
- aineisto `FI_2022_b1_2015_03_e2` (EU-SILC, keruu 2022, tulot 2021), ajettu sen koko vuoden kopiolla `FI_2022_b1_2015_03_e2_fy` (CHANGES 937);
- 15 tiedostoa `fi_2011_std.txt` … `fi_2025_std.txt`, muokattu 7.12.2026 klo 11.23 (ajon 20261215140355 diagnostiikkaraportti);
- jokaisessa tiedostossa on 21 567 riviä, eli otsikko ja 21 566 henkilöä (`wc -l` 16.12.2026 build-peilissä `$SIMPATHSFI_BUILD/input/FI/EUROMODoutput/`);
- `EUROMODpolicySchedule.xlsx` listaa vain vuodet 2011–2024, joten Setup ei ota `fi_2025_std.txt`:tä mukaan, ennen kuin aikatauluun lisätään sen rivi;
- ajon koodiversiota ei ole kirjattu: `donors_fullyear_FI.do`:ta muutettiin vielä 7.–8.12. (CHANGES 938, 939 ja 943), joten on tarkistamatta, tehtiinkö tiedostot nykyisillä säännöillä.

Edellinen setti ajettiin 14.9.2026 aineistolla `FI_2021_b1_2015_03_e2` (EU-SILC, keruu 2021, tulot 2020): 14 tiedostoa `fi_2011_std.txt` … `fi_2024_std.txt`, 22 360 henkilöä, tuloskansio `$SIMPATHSFI_EUROMOD_OUT/output_FI_2021_b1_2015_03_e2/`.

Kansiossa oli 1.12.2026 lisäksi viisi vanhempaa tiedostoa 27.8.2026: `fi_2007`–`fi_2009_std.txt`, `FI_2010_std.txt` ja `FI_2025_std.txt`. Niiden rivimäärät poikkeavat setistä: 26 482 (2007–2008), 27 010 (2009–2010) ja 21 057 (2025). Ne on siis ajettu kunkin vuoden omalla aineistolla, todennäköisesti ryhmälevyn kokoelmasta. Aikataulu ei listaa niitä, eikä GUI ota niitä mukaan ilman aloitusvuotta. `--rewrite-policy-schedule` kuitenkin ottaisi, joten ne kannattaa siirtää pois kansiosta (ks. kohta 8). Build-peilin kansiossa ei 16.12.2026 ollut tiedostoja `fi_2007`–`fi_2009_std.txt`; isokirjaimisia `FI_2010_std.txt` ja `FI_2025_std.txt` ei tarkistettu.

Kumpaakaan aineistoa **ei viedä GitHubiin** — ks. `CLAUDE.md`:n "Data access".

---

## 8. Nykytila ja avoimet asiat

| Asia | Tila |
|---|---|
| Konnektori asennettu ja toimii R:stä | valmis |
| EUROMOD-malli J2.54+ purettu | valmis |
| Harjoitusdonorit 14 vuodelle, identtinen rivimäärä (7 483) | valmis |
| `dct`-sarakkeen lisäys | tehtävä ajon jälkeen |
| `input/FI/EUROMODpolicySchedule.xlsx` vastaa tiedostonimiä | valmis |
| **Oikea donorisetti** | valmis 7.12.2026: `FI_2022_b1_2015_03_e2`:n koko vuoden kopio, 15 tiedostoa (2011–2025), 21 566 henkilöä (kohta 7) |
| Vuosi 2025 `EUROMODpolicySchedule.xlsx`:ään | tehtävä: aikataulussa on vain 2011–2024 |
| Setup-ajo | ajettu; simulaatiot alkavat vuodesta 2011 |
| Vanhat, muilla aineistoilla ajetut tiedostot `input/FI/EUROMODoutput/`-kansiossa (2007–2010, 2025) | siirrettävä pois verkkokansiosta `input`-hakemiston ulkopuolelle: `--rewrite-policy-schedule` ottaisi ne mukaan, ja GUI näyttää ne aikataulutaulukossa |

Ryhmälevyllä oleva valmis donorikokoelma (kansio `EUROMOD data/output datat/`) **ei kelpaa sellaisenaan**: sen 19 tiedoston rivimäärät vaihtelevat vuosittain (25 371 … 27 143), koska jokainen politiikkavuosi on ajettu omalla best match -aineistollaan. Ne on tuotettava uudelleen yhdellä yhteisellä aineistolla.

---

## 9. Asumistuki ja toimeentulotuki FI_2021-järjestelmässä

*Kirjattu 2026-10-15.* Lähde: `em_unemp_vars_FI.py --policies '^(bho|bsa)'` (käyttäjän ajo 15.10., malli J2.54+). Euromäärät ovat kuukausitasolla, ellei toisin mainita. Kuvaus on tehty työn tarjonnan putken tarpeisiin, eli siihen, miten tuet muuttuvat tuntivaihtoehtojen välillä.

### Yleinen asumistuki (`bho00_fi`)

- **Yksikkö** on kotitalous (`tu_household_fi`). Tukeen ovat oikeutettuja hallintamuodot `amrtn01` = 1, 2 ja 3.
- **Hyväksyttävät asumismenot:**
  - vuokralaiset: vuokra `xhcrt`
  - omistajat: hoitokulut `xhcot` miinus normatiivinen vesi (19 € henkilöä kohden) ja lämmitys (41 € + 14 € jokaista lisähenkilöä kohden, kuntaryhmässä 4 hieman enemmän), lisäksi 73 % asuntolainan koroista (`xhcmomi`) ja normatiivinen ylläpito 97 / 117 / 147 / 174 € (1–4 henkeä) + 53 € jokaista seuraavaa henkeä kohden
- **Enimmäismenot** (1–4 henkeä, ja lisäsumma jokaista seuraavaa henkeä kohden):
  - `drgn2` = 2: kuntaryhmien 1 ja 2 keskiarvo, esim. 1 henkeä (520 + 503) / 2 ≈ 512 €
  - muut: ryhmien 3 ja 4 keskiarvo, esim. 1 henkeä (399 + 352) / 2 ≈ 376 €
  - omistajilla osittaiset katot: 30 % ja 70 % enimmäismenoista (funktiot 18–20)
- **Tulot** (`il_bho00`) ovat bruttotuloja:
  - ansiot `ils_earns`
  - `kfb`, `ypp`, `ypr`, `ypt`
  - eläkkeet `poa00`, `pdi00`, `psu`
  - simuloidut työttömyysetuudet `bunct_s`, `bunnc_s`, `bunmt_s` sekä `bunot`
  - muut etuudet: `bhl`, `bma`/`bma_s`, `bfapl_s`, `bpa_s`, `bcc_s`, `pmmtu_s`
- **Ansiotulovähennys** henkilöä kohden: min(`yem` + `yse`, 300 €).
- **Perusomavastuu** = 0,42 × (tulot − ansiotulovähennys − 606 − 100 × aikuiset − 224 × lapset), vähintään 0. Jos tulos on enintään 10 €, perusomavastuu on 0.
- **Tuki** = 0,80 × (hyväksyttävät menot − perusomavastuu). Tuki maksetaan, jos se on yli 15 € eikä kotitalous saa eläkkeensaajan asumistukea.
- **Marginaalivaikutus:** ansioeuro 300 euron jälkeen pienentää tukea 0,8 × 0,42 = 0,336 €, ja työttömyysetuuseuro samoin 0,336 € heti ensimmäisestä eurosta.

### Eläkkeensaajan asumistuki (`bhope_fi`)

- **Kenelle:** henkilöllä on vanhuus- tai työkyvyttömyyseläkettä ja `liwmy` = 0, tai hän saa leskeneläkettä (`psu`) tai `pmmtu_s`:ää.
- **Tuki** on 85 % (asumismenot − 618,73 €/v).
- **Tulovähennys:** tuloista rajan ylittävä osa vähennetään 41,3 %:n kertoimella. Raja on esim. 9 334 €/v yksin asuvalla.
- **Tulokäsite** on sama kuin yleisessä asumistuessa, mutta mukana on myös opintotuki `bed00_s`.

### Perustoimeentulotuki (`bsa00_fi`)

- **Yksikkö** on perhe (`tu_family18_fi`).
- **Perusosa** on 504,06 € × kerroin:
  - yksin asuva 1,00; yksinhuoltaja 1,14
  - muu aikuinen 0,85; vanhempien luona asuva 18 vuotta täyttänyt 0,73
  - lapset: 10–17-vuotias 0,70, alle 10-vuotias 0,63
  - toisen lapsen osuudesta vähennetään 5 %, kolmannen ja sitä seuraavien 10 %
- **Asumismenot** `xhc`, katto koon ja alueen mukaan:
  - `drgn2` = 2: 669 / 812 / 935 / 1 027 € + 118 € jokaista lisähenkeä kohden
  - muut: 498 / 613 / 712 / 788 € + 98 €
- **Tulot** (`il_bsa00`) ovat nettotuloja:
  - veronalaiset ansio- ja pääomatulot (`il_tinnaty`, `il_tiniyty`; myös veronalaiset etuudet, kuten työttömyysetuudet) miinus verot ja sosiaalivakuutusmaksut
  - lisäksi `bho00_s`, `bhope_s`, lapsilisä `bch_s`, `yiynt`, `bedot`, `bfaot` sekä syötteen havaitut `bsaot` ja `bhoot`
- **Etuoikeutettu osa:** 20 % nettoansioista, enintään 150 € henkilöä kohden. Työtulosta (`il_tinnatywk`) vähennetään kuitenkin *kaikki* verot ja maksut, joten muitakin tuloja saavilla suojattu osuus jää hieman lain mukaista pienemmäksi.
- **Tuki** = max(0, perusosa + asumismenot + etuoikeutettu osa + lasten ylimenevät tulot − nettotulot).
- **Marginaalivaikutus:** nettotuloeuro pienentää tukea 1 €. Ansioilla vaikutus on noin 0,80 €, kun suojattu osa (enintään 150 €) otetaan huomioon.
- **Avoin kysymys:** vakio `$bsa00_BTA_rate` = 0,71 on määritelty funktiossa 18, mutta sen käyttö (todennäköisesti käyttöasteen säätö) ei näy tulosteessa. Tarkistetaan listasta `bho_bsa_vars_off.csv`.

### Merkitys työn tarjonnan malleille L1–L7

- **Toimeentulotuen saajan lisätyö nostaa käytettävissä olevaa tuloa vähän.** Kun tunnit nousevat 0:sta 17:ään, nettoansioista menee noin 80 % toimeentulotukeen. Asumistuen pieneneminen korvautuu toimeentulotuessa, koska asumistuki lasketaan siinä tuloksi.
- **Työttömyysetuus syrjäyttää osittain muut tuet.** 0 tunnin työttömyysetuus pienentää asumistukea 0,336 € euroa kohden ja toimeentulotukea koko nettomäärän verran.
- **Soviteltu päiväraha menee molempiin tukiin,** koska ne laskevat simuloiduista `bun*_s`-muuttujista samassa ajossa.
- **Asumismenot tulevat syötteestä** (`xhc`, `xhcrt`, `xhcot`, `xhcmomi`) ja ovat samat kaikissa tuntivaihtoehdoissa.
