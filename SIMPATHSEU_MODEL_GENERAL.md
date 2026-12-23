# SimPathsEU-mallin yleiskuvaus

Tässä dokumentissa kuvataan SimPathsEU-mallin rakenne, koodin kaaviot sekä maakohtaiset tiedostot. SimPathsFI perustuu tähän malliin — kaikki alla oleva koskee alkuperäistä EU-mallia, joka on FI-adaptaation lähtöpiste.

Alkuperäisen mallin lähdekoodi: [SimPathsEU](https://github.com/simpaths/SimPathsEU)  
Koko SimPaths-dokumentaatio: [simpaths.github.io/SimPaths](https://simpaths.github.io/SimPaths/)

---

## Luokkakaavio

```mermaid
classDiagram
    direction TB

    class SimPathsStart {
        +main(String[])
        +runGUIdialog()
        +runGUIlessSetup(int)
    }
    SimPathsStart ..|> ExperimentBuilder

    class SimPathsModel {
        +Country country
        +int popSize
        +int startYear / endYear
        +boolean alignPopulation
        +boolean alignFertility
        +boolean alignEmployment
        +Set~Person~ persons
        +Set~BenefitUnit~ benefitUnits
        +Set~Household~ households
        +buildObjects()
        +buildSchedule()
        +onEvent(Enum)
    }
    SimPathsModel --|> AbstractSimulationManager
    SimPathsModel ..|> EventListener
    SimPathsModel "1" o-- "many" Household
    SimPathsModel "1" o-- "1" SimPathsCollector

    class SimPathsCollector {
        +boolean exportToCSV
        +boolean persistPersons
        +boolean persistBenefitUnits
        +boolean calculateGiniCoefficients
    }
    SimPathsCollector --|> AbstractSimulationCollectorManager
    SimPathsCollector ..|> EventListener

    class Household {
        +PanelEntityKey key
        +Long idHhOriginal
        +resetWeights(double)
        +removeBenefitUnit(BenefitUnit)
    }
    Household ..|> EventListener
    Household "1" *-- "many" BenefitUnit : @OneToMany

    class BenefitUnit {
        +PanelEntityKey key
        +Region demRgn
        +Dhhtp_c4 demCompHhC4
        +Double wealthLiqValue
        +Double yDispMonth
        +Integer yPvrtyFlag
        +Match taxDbMatch
        +updateLabourChoices()
        +calculateEquivalisedDisposableIncomeYearly()
    }
    BenefitUnit ..|> EventListener
    BenefitUnit "1" *-- "many" Person : @OneToMany
    BenefitUnit --> TaxEvaluation : uses

    class Person {
        +PanelEntityKey key
        +int demAge
        +Gender demMaleFlag
        +Education eduHighestC4
        +Les_c4 labC4
        +Double labWageHrly
        +Indicator healthDsblLongtermFlag
        +SocialCareProvision careProvidedFlag
        +Double statSIndex
        +fertility()
        +considerRetirement()
        +disability()
        +cohabitation()
        +inSchool()
    }
    Person ..|> EventListener

    class TaxEvaluation {
        +DonorTaxImputation imputedTransfers
        +KeyFunction keyFunction
        +DonorKeys keys
        +Match match
        +evaluateImputedTaxes(...)
    }
    TaxEvaluation "1" *-- "1" DonorTaxImputation

    class DonorTaxImputation {
        +DonorKeys keys
        +double disposableIncomePerWeek
        +double benefitsReceivedPerWeek
        +double grossIncomePerWeek
        +getDisposableIncomePerMonth()
        +getBenefitsReceivedPerMonth()
    }

    class CESUtility {
        +EPSILON = 0.34
        +GAMMA = 2.0
        +DELTA = 0.98
        +ZETA0 = 17.0
        +ANNUAL_CONSUMPTION_NORMALISATION = 15600
    }
    CESUtility ..|> IEvaluation

    class Parameters {
        <<static config>>
    }

    classDef simPaths fill:#f97316,stroke:#c2410c,color:#ffffff
    classDef jasAbstract fill:#16a34a,stroke:#15803d,color:#ffffff
    classDef jasInterface fill:#f0fdf4,stroke:#16a34a,color:#166534
    classDef jpaEntity fill:#fbbf24,stroke:#d97706,color:#7c2d12

    class SimPathsStart simPaths
    class SimPathsModel simPaths
    class SimPathsCollector simPaths
    class TaxEvaluation simPaths
    class DonorTaxImputation simPaths
    class CESUtility simPaths
    class Parameters simPaths
    class AbstractSimulationManager jasAbstract
    class AbstractSimulationCollectorManager jasAbstract
    class ExperimentBuilder jasInterface
    class EventListener jasInterface
    class IEvaluation jasInterface
    class Person jpaEntity
    class BenefitUnit jpaEntity
    class Household jpaEntity
```

*Värit: oranssi `#f97316` = SimPaths-luokka · vihreä `#16a34a` = JAS-mine abstrakti luokka · vaalea vihreä `#f0fdf4` = JAS-mine rajapinta · keltainen `#fbbf24` = JPA @Entity -agentti*

---

## Sekvenssikaavio: headless-simulaation suoritus (SimPathsStart.java:158–187)

```mermaid
sequenceDiagram
    box rgb(255,237,213) SimPaths
    participant main as SimPathsStart.main()
    end
    box rgb(220,252,231) JAS-mine
    participant engine as SimulationEngine (JAS-mine)
    end
    box rgb(255,237,213) SimPaths
    participant model as SimPathsModel
    participant collector as SimPathsCollector
    end

    main->>main: parseCommandLineArgs()
    main->>main: lue maa/vuosi (DatabaseCountryYear.xlsx)
    alt -Setup -lippu
        main->>main: runGUIlessSetup() — rakenna H2-kanta, lopeta
    else normaali ajo
        main->>engine: setExperimentBuilder(SimPathsStart)
        main->>engine: setup()
        engine->>main: buildExperiment()
        main->>model: new SimPathsModel(country, startYear)
        main->>collector: new SimPathsCollector(model)
        main->>engine: addSimulationManager(model, collector)
        main->>engine: startSimulation() [runHeadlessSimulation sisältä]
        activate engine
        engine->>engine: buildModels()
        activate engine
        engine->>model: buildObjects()
        note over model: Parameters.loadParameters()<br/>year = startYear<br/>createInitialPopulationDataStructures()<br/>— Person + BenefitUnit -oliot H2:sta<br/>labourMarket = new LabourMarket()<br/>scalingFactor = popSizeBaseYear / persons.size()
        engine->>model: buildSchedule()
        note over model: aikatauluttaa tapahtumat<br/>startYear → endYear<br/>SystemEvent.End @ endYear+1
        deactivate engine
        loop vuosittainen tapahtumasilmukka (startYear → endYear)
            engine->>model: onEvent() → yearlySchedule
            note over model: Person.Processes: Aging → ConsiderRetirement →<br/>InSchool/LeavingSchool → Health →<br/>UpdatePotentialHourlyEarnings → Cohabitation →<br/>PartnershipDissolution/UnionMatching → Fertility/GiveBirth →<br/>ProjectEquivConsumption → ConsiderMortality<br/>BenefitUnit.Processes: Homeownership → ReceivesBenefits →<br/>CalculateChangeInEDI<br/>SimPathsModel.Processes: LabourMarketAndIncomeUpdate
            engine->>collector: onEvent(...)<br/>tilastot, CSV-vienti
        end
        deactivate engine
        engine-->>main: SystemEventType.End → latch vapautuu
        main->>engine: quit()
    end
```

*Värit: oranssi tausta `#ffedd5` = SimPaths-osapuolet · vihreä tausta `#dcfce7` = JAS-mine SimulationEngine*

---

## Vuokaavio: vuosittainen tapahtumasilmukka

```mermaid
flowchart TD
    A([java -jar singlerun.jar]) --> B[SimPathsStart.main]
    B --> C[engine.setup\nbuildExperiment: luo SimPathsModel + SimPathsCollector]
    C --> D[runHeadlessSimulation\nkäynnistää moottorin asynkronisesti]

    D --> E

    subgraph INIT ["Ensimmäinen vuosi + kaikki vuodet"]
        E[StartYear\nUpdateParameters\nGarbageCollection]
        E --> F[BenefitUnit.Update\nPerson.Update]
    end

    F --> G

    subgraph YEARLY ["Vuosittainen tapahtumasilmukka (startYear → endYear)"]
        G[Person.Aging]
        G --> H[RetirementAlignment\nConsiderRetirement]
        H --> I[InSchoolAlignment\nInSchool / LeavingSchool\nEducationLevelAlignment]
        I --> J[BenefitUnit.Homeownership]
        J --> K[DisabilityAlignment\nPerson.Health]
        K --> L[UpdatePotentialHourlyEarnings]
        L --> M[CohabitationAlignment\nCohabitation\nPartnershipDissolution\nUnionMatching]
        M --> N[FertilityAlignment\nFertility / GiveBirth]
        N --> O[LabourMarketAndIncomeUpdate]
        O --> P[BenefitUnit.ReceivesBenefits\nEUROMOD donor matching]
        P --> Q[ProjectEquivConsumption\nCalculateChangeInEDI]
        Q --> R[ConsiderMortality\nPopulationAlignment]
        R --> S[CheckForImperfectTaxDBMatches\nUpdateOutputVariables\nEndYear\nUpdateYear]
    end

    S -->|seuraava vuosi| G
    S -->|endYear+1| T([SystemEventType.End\nCountDownLatch vapautuu\nengine.quit])
    T --> U[(output/ CSV-tiedostot)]

    classDef simPaths fill:#f97316,stroke:#c2410c,color:#ffffff
    classDef jasEngine fill:#16a34a,stroke:#15803d,color:#ffffff
    classDef jpaEntity fill:#fbbf24,stroke:#d97706,color:#7c2d12
    classDef terminal fill:#374151,stroke:#1f2937,color:#ffffff

    class A,T,U terminal
    class B,E,H,I,K,L,M,N,O,Q,R,S simPaths
    class C,D jasEngine
    class F,G,J,P jpaEntity
```

*Värit: oranssi `#f97316` = SimPaths-metodi · vihreä `#16a34a` = JAS-mine engine · keltainen `#fbbf24` = agenttikutsu (Person / BenefitUnit) · harmaa `#374151` = alku- ja loppusolmu*

---

## Regressioiden nimenresoluutio: Stata → JAS-mine

Jokainen regressiomalli (`input_processing/regression_estimates/FI/0X_reg_*_FI.do`) kirjoittaa siivotut kertoimensa `reg_<malli>.xlsx`-tiedostoon, jonka SimPaths lukee ajon aikana. Muuttujien nimien täsmäävyys `reg_<malli>.xlsx`:n ja Javan `Person.DoublesVariables`-enumin välillä ei ole SimPathsin oman koodin erikseen valvoma - itse nimen resoluutio (merkkijono → enum-vakio) tapahtuu kokonaan JAS-mine-kirjaston geneerisessä koodissa. Alla oleva kaavio näyttää koko polun sekä kolme mahdollista virhetilannetta niiden todellisessa kohdassa.

![Regressioiden nimenresoluutio: Stata → JAS-mine](simpaths_regression_pipeline.svg)

*Värit noudattavat tämän dokumentin ja `simpaths_jasmine_mco_architecture.svg`:n yhteistä väripalettia: oranssi = SimPathsin oma koodi, vihreä = JAS-mine-kirjasto, keltainen = JPA `@Entity` (Person), punainen/keltainen laatikko = virhetilanne.*

---

## Maakohtaiset tiedostot

Alkuperäinen SimPathsEU-malli tukee neljää maata: EL (Kreikka), IT (Italia), HU (Unkari) ja PL (Puola). SimPathsFI lisää viidennen: FI (Suomi).

### `input/` — syötedata

Jokaisella maalla on oma hakemisto `input/<CC>/`. Tällä hetkellä repositoryssä on neljän EU-maan data; FI-hakemisto luodaan FI-adaptaation edetessä.

| Hakemisto | Maa | Tiedostoja | Huomio |
|---|---|---|---|
| `input/EL/` | Kreikka | 25 | Perusrakenne: parametrit, regressiot, kohdentamistaulukot |
| `input/IT/` | Italia | 25 | Identtinen rakenne kuin EL |
| `input/HU/` | Unkari | 25 | Identtinen rakenne kuin EL |
| `input/PL/` | Puola | 63 | Laajin: sisältää harjoitusdatan (InitialPopulations + EUROMODoutput) |
| `input/DatabaseCountryYear.xlsx` | Kaikki maat | 1 | Kaikkien maiden vuosi-indeksi; FI-rivi lisättävä |

EL, IT ja HU ovat rakenteeltaan identtiset (25 tiedostoa/maa). PL on laajempi: sisältää lisäksi kohdentamistavoitteita, 15 vuotta EUROMOD-donordataa (`pl_2010–2024_std.txt`) sekä alkuväestödataa (`population_initial_PL_2011–2023.csv`).

#### Perusrakenne (EL, IT, HU, PL)

```
input/<CC>/
├── EUROMODpolicySchedule.xlsx        # EUROMOD-politiikkakalenteri
├── parameters.xlsx                   # Mallin parametrit
├── policy parameters.xlsx            # Politiikkaparametrit
├── columns_number_parameters.xlsx
├── time_series_factor.xlsx
├── align_educLevel.xlsx              # Koulutustason kohdentaminen
├── align_popProjections.xlsx         # Väestöennuste-kohdentaminen
├── alignment_targets_employment.xlsx # Työllisyystavoitteet
├── projections_fertility.xlsx        # Hedelmällisyysennuste
├── projections_mortality.xlsx        # Kuolleisuusennuste
├── scenario_parametricMatching.xlsx  # Skenaario: parametrinen sovitus
├── scenario_retirementAgeFixed.xlsx  # Skenaario: kiinteä eläkeikä
├── reg_RMSE.xlsx                     # Regressioiden RMSE
├── reg_education.xlsx                # Koulutusregressio
├── reg_employmentSelection.xlsx      # Työllisyyden valintaregressio
├── reg_fertility.xlsx                # Hedelmällisyysregressio
├── reg_health.xlsx                   # Terveyden regressio
├── reg_home_ownership.xlsx           # Omistusasumisregressio
├── reg_income.xlsx                   # Tuloregressio
├── reg_labourSupplyUtility.xlsx      # Työtarjonnan hyötyfunktio
├── reg_leaveParentalHome.xlsx        # Kotoa muuttamisen regressio
├── reg_partnership.xlsx              # Parisuhteen regressio
├── reg_retirement.xlsx               # Eläköitymisregressio
├── reg_wages.xlsx                    # Palkkaregressio
└── DoFilesTargets/
    └── 01_employment_shares_initpopdata.do
```

#### PL-laajennukset

```
input/PL/
├── ... (kaikki yllä olevat) ...
├── alignment_adjustment_factors.xlsx
├── alignment_targets_disability.xlsx
├── alignment_targets_inSchool.xlsx
├── alignment_targets_partnered_share.xlsx
├── alignment_targets_retirement.xlsx
├── social_care_parameters.xlsx
├── DoFilesTargets/
│   ├── 01_retirement_targets_initpopdataEU.do
│   ├── 02_inSchool_targets_initpopdataEU.do
│   ├── 03_disability_targets_initpopdataEU.do
│   ├── 04_partnership_targets_initpopEU.do
│   ├── 05_employment_targets_initpopEU.do
│   ├── 91_plot_targets_from_xlsx.do
│   └── 92_compare_old_new_targets.do
├── EUROMODoutput/training/
│   └── pl_2010_std.txt … pl_2024_std.txt   (15 tiedostoa)
└── InitialPopulations/training/
    └── population_initial_PL_2011.csv … population_initial_PL_2023.csv   (13 tiedostoa)
```

---

### `input_processing/` — datan esikäsittely

Kaikki skriptit ovat tällä hetkellä Puola-kohtaisia. Muille maille (EL, IT, HU) vastaavia skriptejä ei ole repositoryssä.

| Hakemisto / tiedosto | Maa | Tiedostoja | Tarkoitus |
|---|---|---|---|
| `data_construction/PL/` | Puola | 10 | EU-SILC-datan rakentaminen ja muuttujien luonti |
| `regression_estimates/PL/` | Puola | 13 | Regressioestimaattien laskenta Statalla |
| `reg_estimates_PL_Cleaned/` | Puola | 13 | Siivotut regressiotulokset (Excel) |
| `reg_estimates_PL_toClean/` | Puola | 13 | Siivottavat raakatulokset (Excel) |
| `00_master_conditions_PL.do` | Puola | 1 | Master-skripti |
| `90_cleaning_excel_inputs.do` | Geneerinen | 1 | Excel-syötteiden siivous |
| `93_generate_lag_structure_full.do` | Geneerinen | 1 | Lag-rakenteen generointi |
| `01_key_function_income_thresholds_from_EUROMOD_2018.do` | Monikansallinen | 1 | EUROMOD-tulokynnykset |

---

### `validation/` — validointi

Kaikki 32 skriptiä ovat Puola-kohtaisia (`*_PL.do`). FI-validointiskriptit luodaan FI-adaptaation edetessä.

| Hakemisto | Tiedostoja | Tarkoitus |
|---|---|---|
| `01_estimate_validation/do_files/` | 10 | Regressioestimaattien validointi PL-dataa vasten |
| `02_simulation_validation/do_files/` | 22 | Simulaatiotulosten validointi EU-SILC/EUROMOD-tavoitteita vasten |

---

### `documentation/` — dokumentaatio

| Tiedosto | Maa / kattavuus | Huomio |
|---|---|---|
| `SimPathsEU_Variable_Codebook.xlsx` | EU-maat | Muuttujien koodakirja |
| `SimPathsEU_Schedule.xlsx` | EU-projekti | Projektin aikatauludokumentti |
| `SimPaths_Stata_Parameters.xlsx` | Geneerinen | Parametrimäärittelyt |
| `SimPaths_lag_structure_full_PL.xlsx` | Puola | PL-kohtainen lag-rakenne |

---

### `config/` — konfiguraatiot

YAML-konfiguraatiot ovat pääosin geneerisiä (maa annetaan ajoaikaisesti `-c`-parametrilla). Poikkeuksena testikonfiguraatiot:

| Tiedosto | Maa | Huomio |
|---|---|---|
| `default.yml` | Geneerinen | Oletusparametrit moniajoille |
| `alignment_*.yml` (11 kpl) | Geneerinen | Kohdentamisvaiheet |
| `test_run.yml` | **Puola** | `countryString: "Poland"` — integraatiotesti |
| `test_create_database.yml` | **Puola** | `countryString: "Poland"` — integraatiotesti |

---

### `src/test/` — testit

| Polku | Maa | Huomio |
|---|---|---|
| `integrationtest/RunSimPathsIntegrationTest.java` | Puola | Ajaa PL-harjoitusdatalla |
| `integrationtest/expected_training/` (6 csv) | Puola | Integraatiotestin odotetut tulokset |
| Muut testitiedostot | Geneerinen | Yksikkö- ja yhdistelmätestit |

---

### Java-koodi — `Country`-enum

`simpaths.model.enums.Country` määrittelee tuetut maat. Tällä hetkellä:

| Arvo | Maa | `dct` | Aluemuuttuja |
|---|---|---|---|
| `EL` | Kreikka | 7 | `drgn1` (NUTS1) |
| `IT` | Italia | 9 | `drgn1` (NUTS1) |
| `HU` | Unkari | 17 | `drgn1` (NUTS1) |
| `PL` | Puola | 18 | `drgn1` (NUTS1) |
| `FI` | Suomi | 4 | `drgn2` (NUTS2) |

Maavalinta tehdään ajoaikaisesti `-c <CC>`-parametrilla, eikä Java-koodissa ole kovakoodattuja maakohtaisia polkuja.

Enum kantaa maakohtaiset vakiot: EUROMOD-maakoodin `dct` sekä sen EUROMOD-sarakkeen nimen, josta maan aluekoodi luetaan (`getRegionVariableName()`). Suomessa se on `drgn2`, koska EUROMODin FI-donoriaineistossa `drgn1` saa koko Manner-Suomelle arvon 1 eikä sisällä alueellista vaihtelua — aito nelitasoinen NUTS2-jako (FI19, FI1B, FI1C, FI1D) on `drgn2`:ssa. `TaxDonorDataParser` liittää tämän sarakkeen donorisarakkeisiin samalla tavalla kuin maakohtaisen etuusyksikkömuuttujan, joten uuden maan lisääminen ei vaadi maakohtaista haarautumista parsijaan.

**Huom. nimitörmäys:** Stata-puolen `input_processing/data_construction/FI/02_create_variables_FI.do` rakentaa EU-SILC:stä muuttujan nimeltä `drgn1`, joka kuitenkin sisältää samat neljä NUTS2-aluetta. Sama nimi tarkoittaa siis eri asiaa riippuen siitä, puhutaanko EUROMODin donoritiedostosta vai mallin omasta lähtöväestöstä.

---

### FI-adaptaation tarvitsemat uudet tiedostot

FI-adaptaation edetessä repositoryyyn lisätään:

- `input/FI/` — Suomen parametrit, regressiot ja kohdentamistaulukot (rakenne kuten EL/IT/HU/PL)
- `input/FI/InitialPopulations/training/` — EU-SILC-pohjainen harjoitusväestö
- `input/FI/EUROMODoutput/training/` — EUROMOD FI -donordata
- `input_processing/data_construction/FI/` — Datan rakentamisskriptit
- `input_processing/regression_estimates/FI/` — Regressioestimaattien laskentaskriptit
- `validation/01_estimate_validation/do_files/*_FI.do` — Estimaattien validointi
- `validation/02_simulation_validation/do_files/` — Simulaation validointi FI-tavoitteita vasten

---

## Moduulivertailu: SimPathsFI · SimPathsIT · SimPathsGB

**Milloin tehty:**
- **21.9.2026:** alkuperäinen vertailu (haara `claude/compassionate-sagan-ngg3sb`). Kolme lähdepuuta luettiin rinnakkain: `SimPathsFI` (tämä repo), `simpaths/SimPathsEU` `develop` (`1dab801`) ja `centreformicrosimulation/SimPaths` `develop` (`b42a2fa`, UK/GB).
- **10.12.2026:** FI:n tila päivitetty tämän repon koodista ja skripteistä 12–14. SimPathsEU:ta ja UK-mallia ei luettu uudelleen, joten IT- ja GB-sarakkeet ovat 21.9.2026 tilanne.

### Tiivistelmä: FI UK-mallin moduulijaon mukaan (10.12.2026)

Taulukko käy läpi UK SimPathsin moduulijaon mukaisen moduulikuvan kaksitoista moduulia ja kertoo, mikä niistä on Suomen mallissa.

| UK:n moduuli | Alamoduuli | FI (10.12.2026) |
|---|---|---|
| Ikääntyminen | Ikääntyminen, eläköityminen | käytössä (R1a, R1b) |
| Koulutus | Opiskelijastatus, koulutustaso | käytössä (E1a, E1b, E2a) |
| Asuminen | Kotoa muutto | käytössä (P1), FI:ssä osa ikääntymistä |
| | Asunnon omistus | käytössä (HO1) |
| Fyysinen terveys | Itsearvioitu terveys, pitkäaikaissairaus | käytössä (H1, H2). Lisäksi H1b altistuksineen (skripti 14, `reg_health_extended.xlsx`), jota Java ei lue |
| Perhe | Parisuhde, hedelmällisyys | käytössä (U1, U2, F1) |
| Sosiaalihuolto | Hoivan saanti ja antaminen | ei: kertoimia ei ole, `projectSocialCare = false` |
| Työmarkkinat | Työttömyys | ei omaa mallia: ei-työllisyys tulee työn tarjonnan 0 tunnin valinnasta |
| | Työn tarjonta ja palkka | käytössä (L1–L7, W1) |
| Verot ja tulot | Verot ja etuudet, käytettävissä olevat tulot | käytössä (EUROMOD-donorit) |
| Kulutus | Kulutus ja säästö | osittain: ekvivalentti kulutus lasketaan, mutta säästöpäätöstä (intertemporaalinen optimointi) ei ajeta |
| | Tulojen muutos | osittain: Javassa on muuttuja (`RealIncomeChange`), mutta mikään FI-malli ei käytä sitä |
| Mielenterveys | Taloudellinen ahdinko | estimoitu Statalla (skripti 12, `reg_financial_distress.xlsx`), Java ei lue |
| | GHQ-12 (HM1, HM2) | ei: EU-SILC:ssä ei ole GHQ-12:ta |
| Hyvinvointi | SF-12 MCS ja PCS | ei: EU-SILC:ssä ei ole SF-12:ta |
| | Elämäntyytyväisyys | estimoitu Statalla (skripti 13, DLS1 ja DLS2, `reg_health_wellbeing.xlsx`), Java ei lue |
| Vuoden loppu | Kuolleisuus, väestön kohdistus | käytössä |
| | EQ-5D | ei: EU-SILC:ssä ei ole EQ-5D:tä |

### SimPathsIT ei ole oma koodipohja

`SimPathsIT` on SimPathsEU:n italialainen parametrointi, ei erillinen repo. IT ja FI ajavat saman moduulijoukon: vuosisilmukan prosessit (`buildSchedule()`) ovat samat. Ero on parametreissa ja muutamassa maakohtaisessa koodihaarassa:

- `Country`-enum: EUROMOD-maakoodi `dct` ja aluemuuttujan nimi (FI:llä `drgn2`, muilla `drgn1`).
- `Labour.java`: työtuntiluokat maittain (FI: 1–34, 35–40 ja 41+ tuntia).
- `BenefitUnit.java`: työn tarjonnan hyötyfunktion muuttujat maittain.
- `Parameters.setMapBounds()`: vertailualue, josta väestöprojektioiden vuosi- ja ikäväli luetaan (FI: FI19).

21.9.2026 vertailussa kirjattiin, ettei mallilogiikassa olisi maakohtaisia haaroja lainkaan. Se piti paikkansa moduulijoukosta mutta ei koodista: kolme jälkimmäistä haaraa olivat EU:ssa jo silloin (EL, HU, IT ja PL), ja FI lisättiin niihin.

### Moduulit kolmessa mallissa

Sarake "GB" kertoo, onko vastaava prosessi ajoitettu UK-mallin `buildSchedule()`:ssa (21.9.2026).

| Moduuli | Regressiot (FI/IT) | FI / IT | GB | Huomio |
|---|---|---|---|---|
| **Henkilön prosessit** | | | | |
| Demografia | P1 · R1a · R1b | kyllä | kyllä | GB:ssä kotoa muutto on oma prosessinsa (`ConsiderLeavingHome`), FI/IT:ssä osa ikääntymistä |
| Koulutus | E1a · E1b · E2a | kyllä | kyllä | GB nimeää kolmannen `E2`, FI/IT `E2a` |
| Terveys | H1 · H2 | kyllä | kyllä | FI estimoi lisäksi H1b:n (skripti 14), jota Java ei lue |
| Parisuhde ja lapset | W1mb/W1ma/W1fb/W1fa · U1 · U2 · F1 | kyllä | kyllä | GB:n palkkamallit `WagesMalesE/NE`, `WagesFemalesE/NE`; GB:llä lisäksi `FertilityF1b` |
| Asuminen | HO1 | kyllä | kyllä | |
| Työn tarjonta | 7 × asclogit | kyllä | kyllä | |
| Tulot ja kulutus | I1a · I1b | kyllä | kyllä | |
| Kuolleisuus | `projections_mortality.xlsx` | kyllä | kyllä | |
| **Tukiyksikön (BenefitUnit) prosessit** | | | | |
| Vuoden alku ja loppu | — | kyllä | kyllä | GB:llä `UpdateDemographics`, FI/IT:llä `BenefitUnit.UpdateOutputVariables`: sama tehtävä (`dhhtp_c4`), eri nimi |
| Verot ja etuudet | EUROMOD-donorit | kyllä | kyllä | |
| Tulojen aggregointi | — | kyllä | kyllä | |
| Etuudet ja köyhyys | — | kyllä | kyllä | |
| Hoivakulut | C1a · C1b | **ei toimi** | kyllä | ks. alla |

### GB:llä on, FI/IT:llä ei

GB-sarakkeet ovat 21.9.2026 tilanne, FI-sarake 10.12.2026.

| GB-moduuli | Prosessit | GB:n regressiotiedosto | FI (10.12.2026) |
|---|---|---|---|
| Mielenterveys | `HealthMentalHM1`, `HealthMentalHM2`, `HealthMentalHM1Case`, `HealthMentalHM2Case` | `reg_health_mental.xlsx` | ei: EU-SILC:ssä ei ole GHQ-12:ta |
| Hyvinvointi | `HealthMCS1/2`, `HealthPCS1/2`, `LifeSatisfaction1/2` | `reg_health_wellbeing.xlsx` | elämäntyytyväisyys estimoitu (skripti 13), Java ei lue; MCS ja PCS ei (EU-SILC:ssä ei ole SF-12:ta) |
| Terveyshyöty | `HealthEQ5D` | `reg_eq5d.xlsx` | ei: EU-SILC:ssä ei ole EQ-5D:tä |
| Sosiaalihoiva | `SocialCareReceipt`, `SocialCareProvision` | `reg_socialcare.xlsx` | ei |
| Työttömyys | `Unemployment` | `reg_unemployment.xlsx` (U1a–U1d) | ei omaa mallia |
| Kotoa muutto omana prosessina | `ConsiderLeavingHome` | `reg_leave_parental_home.xlsx` | P1 osana ikääntymistä |
| Taloudellinen ahdinko | `FinancialDistress` | `reg_financial_distress.xlsx` | estimoitu (skripti 12), Java ei lue |
| Elinkaaritulo | `ReviseLifetimeIncome` | `reg_lifetime_incomes.xlsx` | ei |
| Covid-19-työtarjonta | (LabourMarket-haara) | `reg_labourCovid19.xlsx` | ei |
| Intertemporaalinen optimointi | `RationalOptimisation`, `UpdateWealth`, `UpdateStates`, `ProjectDiscretionaryConsumption` | — (päätösgridit) | koodi on, mutta sitä ei ajoiteta (`enableIntertemporalOptimisations = false`) |

### FI/IT:llä on, GB:llä ei (21.9.2026)

| Moduuli | Missä | Huomio |
|---|---|---|
| `RetirementAlignment` | `RetirementAlignment.java` | eläköitymisen kohdentaminen omana prosessinaan |
| `DisabilityAlignment` | `DisabilityAlignment.java` | työkyvyttömyyden kohdentaminen |
| `ActivityAlignment`, `ActivityAlignmentMacroShock` | omat luokkansa | työllisyyskohdennuksen EU-toteutus. GB:llä työllisyyskohdennus on `LabourMarket`in sisällä samoilla seitsemällä alaryhmällä, mutta ilman makrosokkia |

### Hoivakulut: koodissa, mutta ei ajettavissa

`BenefitUnit.updateChildcareCostPerWeek()` kutsuu `Parameters.getRegChildcareC1a()`:ta ja `getRegChildcareC1b()`:tä (`BenefitUnit.java:4875, 4878`), ja kentät `regChildcareC1a`/`C1b` on määritelty (`Parameters.java:797–798`). Niille ei kuitenkaan koskaan sijoiteta mitään: latausriviä ei ole, eikä yksikään maa toimita `reg_childcarecost.xlsx`-tiedostoa. GB lataa molemmat (21.9.2026). Sama koskee sosiaalihoivan kertoimia.

Jos `projectFormalChildcare` (oletus `false`, `SimPathsModel.java:210`) kytkettäisiin päälle, seurauksena olisi `NullPointerException`.

### IT:n ja FI:n erot parametreissa (10.12.2026)

| | IT | FI |
|---|---|---|
| Aluemuuttuja | `drgn1` (NUTS1): North, South_Islands | `drgn2` (NUTS2), 4 aluetta |
| Työtuntiluokat (asclogit) | K = 4, sukupuolittain eri rajat | K = 3, rajat 34 ja 40 h, samat molemmille sukupuolille |
| Kohdentamistavoitteet | `alignment_targets_employment.xlsx` | lisäksi `alignment_targets_{disability,inSchool,partnered_share,retirement}.xlsx` ja `alignment_adjustment_factors.xlsx` |
| `reg_*.xlsx` | 12 tiedostoa | samat 12 (kotoa muuton tiedosto on `reg_leave_parental_home.xlsx`, IT:llä `reg_leaveParentalHome.xlsx`) ja lisäksi `reg_health_extended.xlsx`, jota Java ei lue. Skriptien 12 ja 13 tiedostot eivät ole `input/FI/`:ssä |

IT:n työtuntiluokitus ja aluejako on dokumentoitu CeMPA Working Paper 8/25:ssä (SimPathsIT, luku 5.10, liitetaulukot A27–A34). FI:n valinnat ovat `input_processing/labour_supply/`-putkessa ja `00A_master_conditions_FI.do`:ssa (`fi_hrs_cat_cutoffs`).
