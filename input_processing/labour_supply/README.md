# labour_supply — regression 11:n (työn tarjonta) alkuperäiset PL-skriptit

> **Julkinen fork (2026-12-23):** tässä repositoriossa ei ole alla kuvattua `do-files/`-kopiota, koska muiden maiden tiedostoja ei kopioida FI:n puuhun. Lue PL:n alkuperäiset skriptit SimPathsEU:sta: commitissa `1dab801` polulla `input_processing/labour_supply/do-files/`, upstreamin `main`issa nykyään polulla `input_processing/labour_supply/PL/do-files/`.

Tämän hakemiston `do-files/`-puu on **muuttamaton kopio SimPathsEU:n `develop`-haarasta**.
Tiedostoja ei ole adaptoitu Suomelle eikä niihin ole lisätty
`// FI adaptation (...)` -merkintöjä — ne ovat PL-originaaleja samaan tapaan kuin
`input_processing/regression_estimates/PL/` ja `data_construction/PL/`.

| | |
|---|---|
| Lähde | https://github.com/simpaths/SimPathsEU, haara `develop` |
| Polku lähteessä | `input_processing/labour_supply/do-files/` |
| Commit | `1dab801` (merge PR #198 `dariaple/LS-do-files`, 2026-09-08) |
| Sisältö lisätty upstreamiin | `494a207` 2026-09-03 + `05db31c` 2026-09-07 |
| Noudettu tähän repoon | 2026-09-15 |

Nämä kolme committia ovat **kaikki** muutokset, joita SimPathsEU:n `develop`-haaraan on
tehty 2026-07-09 jälkeen. Toisin sanoen upstreamin viime viikkojen aktiviteetti koskee
kokonaisuudessaan regressiota 11.

## Suhde FI-skriptiin

`input_processing/regression_estimates/FI/11_reg_labour_supply_FI.do` kirjoitettiin
tyhjästä siinä uskossa, ettei millään maalla ole työn tarjonnan estimointiskriptiä
(skriptin oma NOTES-lohko sanoo tämän suoraan). Oletus piti paikkansa silloin:
`regression_estimates/PL/` sisältää yhä vain skriptit 01–10 + 99-nimeämiskorjaukset.
PL:n työn tarjonnan estimointi asuu tässä erillisessä `labour_supply/`-puussa, joka
julkaistiin vasta 2026-09-03.

FI-skriptiä **ei ole poistettu eikä korvattu** tässä yhteydessä — sen PARTS A–B
(hakemistot, tuntiluokittelu, dynaaminen regressorinimien generointi ja
kerroin+kovarianssimatriisin vienti) on kirjoitettu FI:n omien, käyttäjän kanssa
sovittujen ratkaisujen varaan, ja PL-originaali on kovakoodattu PL:n neljään
tuntivaihtoehtoon ja PL:n EUROMOD-polkuihin. Korvaus vs. yhdistäminen on oma
päätöksensä; ks. CHANGES_TO_CODE.md 2026-09-15 (402).

**Päivitys 2026-09-30:** vanha `11_reg_labour_supply_FI.do` on poistettu käyttäjän
pyynnöstä, koska uusi putki (`do-files_FI/`) toimii. Regressio 11 estimoidaan nyt vain
sillä, ja `11B_reg_labour_supply_summary_FI.do` on uuden putken raportti.

## Ajojärjestys (`PL master-elast.do`)

`PL master-elast.do` on masterskripti. Se asettaa globaalit ja ajaa:

1. `std singles and couples data preparation/1-input and output data-std model.do`
   — Heckman-palkkaimputointi, laajennus työn tarjonnan vaihtoehtoihin, EUROMOD-ajo
2. `.../2a-singles sample-std model.do`, `.../2b-couples sample-std model.do` — otokset
3. `.../3a-EM single wage elasticity-std model.do`, `.../3b-EM couple …` — EUROMOD-ajo
   10 % korotetulla bruttopalkalla joustoja varten
4. `adult children data preparation/1…3` — sama kotoa pois muuttamattomille aikuisille lapsille
5. `model specifications/4a…4d-… - final.do` — `asclogit`-estimointi ja Excel-vienti

Masterin lohko riveillä 191–560 (mallispesifikaatiot `v1`–`v22`) on kommentoitu pois,
eikä niitä tiedostoja ole repossa. Ainoa aktiivinen estimointilohko on `LS_final`, joka
ajaa neljä `- final.do`-tiedostoa — ne ovat täsmälleen ne neljä, jotka repo sisältää.

## Excel-vienti

`4a–4d … - final.do` kirjoittavat yhteen työkirjaan `reg_labourSupplyUtility_PL` tasan ne
7 arkkia, jotka `Parameters.java` odottaa: `Single_female`, `Single_male`,
`SingleDep_Females`, `SingleDep_Males`, `SingleAC_Females`, `SingleAC_Males`, `Couples`.
Kukin arkki on kerroinvektori + `e(V)` (`putexcel C2 = matrix(results)`), eli sama
REGRESSOR | COEFFICIENT | kovarianssisarakkeet -muoto kuin muissa `reg_*.xlsx`-tiedostoissa.

## EUROMOD-ajo

Skriptit ajavat EUROMODin **Statan `shell`-komennolla, EUROMODin omalla
`EM_ExecutableCaller.exe`-ohjelmalla** — ei Python- eikä R-connectorilla. Kutsu on
identtinen kaikissa kuudessa kohdassa:

```stata
global em_exe "C:\Program Files\EUROMOD\Executable\EM_ExecutableCaller.exe"
...
shell "${em_exe}" -emPath "${em_models}" -sys PL_2018 -data PL_2019_b3 -forceOutputInEuro
```

Kaikki kuusi kutsukohtaa:

| Tiedosto | Rivi |
|---|---|
| `std …/1-input and output data-std model.do` | 3737 |
| `std …/3a-EM single wage elasticity-std model.do` | 51 |
| `std …/3b-EM couple wage elasticity-std model.do` | 49 |
| `adult children …/1-input and output data-dropped sample.do` | 818 |
| `adult children …/3-EM single wage elasticity-adult_ch.do` | 50 |

Ajokäytäntö, joka skripteistä käy ilmi:

- **Vaihtoehdot pinotaan yhteen syötetiedostoon, ei ajeta ajoa per vaihtoehto.** Jokainen
  kotitalous monistetaan `$n_choices` (yksi joustava aikuinen) tai `$n_choices^2` (kaksi joustavaa) riviksi ennen
  vientiä, ja jokainen vaihtoehto saa oman tekotunnisteensa kaavalla
  `id * 100 + m*10 + f` (skriptin oma kommentti: *"fake id to cheat EUROMOD"*, rivi 3329)
  kaikille viidelle id-muuttujalle `idhh idperson idpartner idfather idmother`.
  EUROMOD näkee siis yhden ison "väestön", jossa sama kotitalous esiintyy kerran kutakin
  tuntivaihtoehtoa kohti, ja yksi ajo tuottaa kaikkien vaihtoehtojen käytettävissä olevat
  tulot kerralla (`temp_alt_n` / `temp_alt_nsq`, tarkistukset riveillä 3430–3431).
  Alkuperäiset tunnisteet säilytetään `temp_idorig*`-muuttujissa estimointia varten.
- Ajo tehdään kahdesti, kerran kummallakin palkkaimputointimenetelmällä
  (`wage1` = ennustettu palkka kaikille, `wage2` = ennustettu vain ei-työllisille).
  Mallissa käytetään vain `wage1`:tä. FI:ssä ajo tehdään 7.10.2026 alkaen vain
  00A:n `impmethod`-asetuksen mukaisella menetelmällä, mikä puolittaa skriptien 1–3
  ja aikuisten lasten skriptien 1–3 EUROMOD-ajot.
- Syöte kirjoitetaan `export delimited "$em_input\$file_input.txt", nolabel delim(tab)`,
  ja `temp*`-alkuiset muuttujat pudotetaan ensin (EUROMODin konventio). `*_f`-päätteiset
  muuttujat pudotetaan heti alussa, koska ne sotkisivat vaihtoehdot.
- Edellinen tulostiedosto poistetaan (`capture erase`) ennen ajoa, jottei epäonnistunut
  ajo jätä vanhaa tulosta luettavaksi.
- Joustoajossa bruttotulomuuttujat korotetaan 10 %:lla (`yivwg`, `yempj`, `yemtj`,
  `yseag`, `ysebs`) ja otos supistetaan `temp_alt_n==1`:een EUROMOD-kuorman vuoksi.
- **Yksi asetus on tehtävä käsin EUROMODin käyttöliittymässä**, ei skriptistä:
  `1-input and output data-std model.do:3733` toteaa, että PL:n syöte on kansallisessa
  valuutassa mutta tuloksen halutaan olevan euroissa, ja että tämä on muutettava
  manuaalisesti mallin asetuksista. FI:llä molemmat ovat euroja, joten tämä kohta ei
  koske Suomea; `-forceOutputInEuro`-lippu on silti syytä säilyttää.
- Luettava tulosmuuttuja on `ils_dispy` (käytettävissä oleva tulo), joka summataan
  kotitaloustasolle (`bysort idhh: egen hhcon = sum(ils_dispy)`).

Skripteissä **ei** ole ohjeita EUROMODin ajamiseen Python- tai R-connectorilla, eikä
mitään mainintaa `-config`-tiedostoista, EM-versiosta muuten kuin polun kautta
(`EUROMOD_RELEASES_I6.39+`) tai ajosta muualla kuin Windowsilla.

---

## FI-versio: `do-files_FI/` (regressio 11, uusi putki)

2026-09-28 alkaen regressio 11 rakennetaan sovittamalla yllä kuvatut PL-skriptit Suomelle
**tiedosto kerrallaan** kansiossa `do-files_FI/` (samat alikansiot ja tiedostonimet kuin
PL:llä, master `FI master-elast.do`). Jokainen poikkeama PL:stä on merkitty
`// FI adaptation (...)` -kommentilla, ja lähtötaso on oma commitinsa (`a600d19`), joten
`git diff a600d19 -- <tiedosto>` näyttää täsmälleen FI-muutokset. Vanha
`regression_estimates/FI/11_reg_labour_supply_FI.do` poistettiin 2026-09-30, ja
`11B_...summary_FI.do` raportoi nyt vain uutta putkea.

Polut: `$local_data` = `$dir_reg_data/labour_supply`, `$results` =
`$dir_reg_out/labour_supply`, `$results_wi` = `$results/wage imputation`, `$results_ls` =
`$results/LS_final` (kaikki `FI master-elast.do`:ssa). Välitiedostot (`.dta`) menevät
`$local_data`:an, ellei toisin mainita.

| Vaihe / skripti | Kuvaus | Input | Output | Java-luokat, joihin kytkeytyy | Tila |
|---|---|---|---|---|---|
| `input_processing/00A_master_conditions_FI_template.do` (työn tarjonnan osio; ajetaan omana kopiona `00A_master_conditions_FI.do`) | Kaikki FI-parametrit: tuntiluokkarajat `fi_hrs_cat_cutoffs` (34 40), alueluettelo `drgn1_lvl1..4` + nimet (FI19, FI1B, FI1C, FI1D), EUROMODin aluemuuttuja `ls_em_region_var` (drgn2), EUROMOD-syöteaineisto `file_input` (`FI_2022_b1_2015_03_e2`: keruu 2022, tulot 2021; 2024-aineisto on vielä keskeneräinen eikä keruuvuoden 2023 aineistoa ole, käyttäjän päätös 2026-09-28) ja järjestelmä `policy_year` (FI_2021, tulovuosi 2021, PL:n käytäntö ja EUROMODin bestMatch), paneeliaalto `ls_health_panel_year`, jolta terveys yhdistetään tunnisteilla (2022 = aineiston keruuvuosi), matalapalkkarajan `ls_lowwage_threshold` (tyhjä: `ls_lowwage_pctile`, työllisten havaitun tuntipalkan 10. persentiili, käyttäjän päätös 2026-09-30), syöteaineistosta otettujen (EUROMODin laskemattomien) etuuksien listat `fi_ls_ben_b1/b2/b3`, debug-osajoukko `ls_debug_share` (osuus kotitalouksista, 1 = koko aineisto), Heckman-tarkistusten keskivirheraja `ls_heck_se_flag`, `11B`:n ristiintaulukoiden pienen solun raja `ls_small_cell` (10), kytkin `ls_drop_unmatched_hh` (1 = pudotetaan EUROMODin kotitaloudet, joilla ei ole yhtään jäsentä paneelin aallossa), palkkaimputoinnin tapa `impmethod`, viikkotuntien katto `max_lhw`, Javan tuntimaksimi `max_hours_java`, aikuisen lapsen määritelmä (`ls_adult_child_min_age`, `ls_adult_child_parent_gap`), iäkkään puolison raja `ls_elderly_partner_age`, tuntipalkan poikkeavien arvojen rajat `ls_wage_pctile_low/high` (1 / 99) ja käsittely `ls_wage_trim` (0 = winsorointi; 1 = trimmaus, jossa rajojen ulkopuolisen työllisen koko kotitalous poistetaan), tunnistetestin asetukset `ls_idtest_*`, eläkeiät, EUROMOD-polut (`em_*`); ikärajoina käytetään 00A:n yhteisiä globaaleja (`age_becomes_semi_responsible`, `age_form_partnership`, `age_max_dep_child`, `age_seek_employment`, `age_force_retire`, `age_max_topcode`) | – | Stata-globaalit | `Labour.java` (CATEGORY_FI_1–3 = samat rajat), `Region.java`/`Country.java` (aluekoodit, `drgn2`), `BenefitUnit.java` (Hrs_40plus-sääntö) – pidettävä käsin synkronissa | sovitettu |
| `FI master-elast.do` | PL:n masterin FI-versio: vaaditut globaalit ja SSC-komennot tarkistetaan, PL:n globaalit asetetaan FI:n arvoista, tuntiluokat ja edustavat tunnit (17 / 37 / 50 = Javan luokkakeskipisteet), aineisto ja politiikkajärjestelmä 00A:sta (FI_2022_b1_2015_03_e2, FI_2021), debug-osajoukko (`ls_debug_share`, 00A; arvon on oltava välillä (0, 1]), Info-välilehdet, ajaa alla olevat skriptit PL:n järjestyksessä | 00A:n globaalit; EUROMODin FI-syöteaineisto `${em_models}/Input/${file_input}.txt` (olemassaolo tarkistetaan) | `$results/reg_labourSupplyUtility_FI.xlsx` (Info), `$results_wi/reg_wages.xlsx` ja `reg_employment_selection.xlsx` (Info) | `Labour.getHours()` (diskreetin tilan tunnit), `Parameters.MAX_LABOUR_HOURS_IN_WEEK` (60) | sovitettu |
| `../test_id_match_euromod_panel_FI.do` (ajetaan masterista ennen skriptiä 1, jos tiedosto on olemassa; ei alustavassa versiossa) | Tunnistetesti: yhdistää EUROMOD-aineiston (`file_input`) henkilö- ja kotitaloustunnisteet paneelin aaltoon `ls_health_panel_year` ja sen naapuriaaltoihin ja tarkistaa, että osumat ovat samoja ihmisiä (sukupuoli, ikä, alue, kotitalouden koko). Pysäyttää ajon, jos paras osuma ei ole aalto `ls_health_panel_year` | EUROMOD-syöteaineisto; `$dir_input_data/FI_pooled_ipop.dta` | `$dir_reg_log/test_id_match_euromod_panel_FI.log`; `$dir_reg_data/diag_11_id_match_euromod_panel_FI.dta` (`11B`-raporttiin); ajaa `11B_reg_labour_supply_summary_FI.do`:n | – | valmis (ajettu 2026-09-28: aalto 2022, 20 551 / 20 585 osumaa) |
| `add_original_SILC_vars.do` | Terveys (`dhe`) SimPaths-paneelin aallolta `swv == ls_health_panel_year` (2022; skripti pysähtyy, jos aalto ei ole EUROMOD-aineiston keruuvuosi) EUROMOD-tunnisteella: EU-SILC:n `rb030` = EUROMODin `idperson` saadaan paneelin `idperson`in (GESISin `upid`) lopusta; testi `../test_id_match_euromod_panel_FI.do` (ei alustavassa versiossa) vahvisti yhteyden (vuosi 2022: 20 551 / 20 585 paneelin henkilöä, kaikilla sama sukupuoli ja sopiva ikä). Mukana paneelin merkintä `flag_dhe_imp` (Suomen EU-SILC:ssä PH010 kysytään yhdeltä valitulta henkilöltä kotitaloutta kohti; muille paneelin oma imputointi) | `$dir_input_data/FI_pooled_ipop.dta` (data_construction/FI) | `temp_dhe.dta` (`idperson`, `dhe`, `fi_dhe_imp`) | – (Javan terveysmalli tulee `05_reg_health_FI.do`:sta) | sovitettu |
| `std …/1-input and output data-std model.do` | EUROMOD-syöteaineiston tuonti ja tarkistukset, Ahvenanmaan (ei 00A:n alueluettelossa) kotitalouksien pudotus, lapsimuuttujat, alueet 00A:sta, terveys paneelista tunnisteella, jonka jälkeen pudotetaan kotitaloudet, jotka löytyvät vain EUROMODista (`ls_drop_unmatched_hh`; 2022: 416 kotitaloutta) (PL:n täydennysmalli puuttuville estimoidaan vain haastatelluilla), työhistoria, tuntiluokat, havaittu tuntipalkka, otokset (puolisottomat, pariskunnat joissa vain toinen on joustava, pariskunnat joissa molemmat ovat joustavia, ei-joustavat), Heckman-palkkayhtälöt (kaikki; matala-/normaalipalkkaiset × sukupuoli), palkkaimputointi `yivwg`, "puhtaat" kotitaloudet, työn tarjonnan vaihtoehdot (4 yhdelle joustavalle aikuiselle, 16 kahdelle) tekotunnisteilla `id*100+m*10+f`, vaihtoehtokohtaiset ansiot, etuusoletukset, EUROMOD-ajot (wage1, wage2) | EUROMOD-syöteaineisto; `temp_dhe.dta` | `beforeheckman`, `afterheckman`, `beforeReshape`, `full_info`, `temp_file`, `individuals`, `individuals_wage1/2`, `individuals_output_wage1/2` (EUROMODin tulos, `ils_dispy`); `$results_wi`: `reg_wages.xlsx` (W1, M1, W2, M2), `reg_employment_selection.xlsx` (-sel), `reg_RMSE_wages.xlsx` (FI), `wage.xlsx`, `wage_eV.xlsx`, `heckman_*.ster/.tex/.csv`, kuvat; `$dir_reg_data/diag_11_ls_dhe_source_FI.dta` (terveystieto lähteittäin) `diag_11_ls_heckman_samples/cells/coefs_FI.dta` (Heckman-otokset, luokat ja liputetut kertoimet, `fi_heckman_diag.ado`), `diag_11_ls_hours_by_edu_FI.dta` (viikkotunnit tunnin tarkkuudella sukupuolen ja koulutuksen mukaan) ja `diag_11_ls_benefits_FI.dta` ja `diag_11_ls_benefit_sim_FI.dta` (etuus- ja eläkemuuttujat: saajat, laskeeko EUROMOD arvon vai otetaanko havaittu arvo syöteaineistosta, luokka), `diag_11_ls_wagegroup_cells_FI.dta` (terveys, koulutus ja alue sukupuolen ja palkkaryhmän mukaan), kaikki `11B`-raporttiin | Ei suoraan: Javan palkka- ja työllisyysvalintayhtälöt tulevat `08_reg_wages_FI.do`:sta (`Parameters.java`: `reg_wages.xlsx`, `reg_employmentSelection.xlsx`); EUROMOD-järjestelmä vastaa simulaation verodonoreja (`TaxDonorDataParser.java`) | sovitettu; ajettu koko aineistolla EUROMOD-ajoineen (2026-09-29) |
| `std …/2a-singles sample-std model.do` | Yhden joustavan aikuisen estimointiotos: EUROMOD-tulos + taustamuuttujat, kulutus `hhcon` (`ils_dispy`), vapaa-aika, tuntidummyt (40h: `Hrs_40plus` = luokka 2 tai 3 eli ≥ 35 h, päätös 2026-09-28), `liwwh`, kiinteän kustannuksen ja vapaa-ajan interaktiot, alue- ja terveysdummyt; jako puolisottomiin ja pariskuntiin, joissa vain toinen on joustava | `individuals_output_wage1/2`, `temp_file` | `singles_indep_wage1/2`, `singles_dep_wage1/2`, `singles_wage1/2` | `BenefitUnit.Regressors` (samat muuttujat simulaatiossa), `Person.java` | sovitettu (2026-09-29: aluedummyt skriptin 1 FI-alueista, globaalien tarkistus, FUSE-turvalliset tallennukset); asumismuodon `amrtn`-koodit ovat PL:n ja tarkistamatta (vain interaktioissa, joita 4a–4d eivät käytä) |
| `std …/2b-couples sample-std model.do` | Parien otos: puolisoiden tiedot yhdelle riville (16 vaihtoehtoa / kotitalous), samaa sukupuolta olevat parit pudotetaan (PL) | `individuals_output_wage1/2`, `temp_file` | `IT_sp_output_wage1/2`, `couples_wage1/2` | `BenefitUnit.Regressors` (parin muuttujat) | sovitettu (2026-09-29: kuten 2a, lisäksi puolison alueinteraktiot, FI:n koulutusryhmien selitteet ja vaihtoehtojen tuntiselitteet FI:n edustavista tunneista) |
| `std …/3a-EM single wage elasticity-std model.do` | EUROMOD-ajo yhdelle joustavalle aikuiselle bruttopalkka +10 % (joustojen validointi) | `individuals_wage1/2`, `temp_file`, `singles_wage1/2` | `sim_110_individuals_output_wage*`, `sim_singles_indep/dep_110_individuals_output_wage*` | – (vain validointi) | sovitettu (2026-09-29): +10 % `yem`/`yse`:hen, `fi_run_euromod`, FUSE-turvalliset tallennukset |
| `std …/3b-EM couple wage elasticity-std model.do` | Sama pareille, erikseen miehen ja naisen palkka +10 % | `individuals_wage1/2`, `temp_file`, `couples_wage1/2` | `sim_couples_110male/female_output_wage*` | – (vain validointi) | sovitettu (2026-09-29): kuten 3a |
| `adult children …/1-input and output data-dropped sample.do` | Std-otoksesta pudonneet aikuiset lapset omiksi kotitalouksikseen, samaa sukupuolta olevien parien "virtuaalinen sukupuoli", vaihtoehdot, EUROMOD-ajo | `beforeReshape`, `afterheckman` | `*-dropped_sample`-tiedostot, mm. `individuals_output_wage1/2-dropped_sample` | Otos vastaa simulaation aikuisen lapsen määritelmää (`OccupancyExtended.Male_AC/Female_AC`) | sovitettu (2026-09-29): kuten skripti 1 |
| `adult children …/2-singles sample-dropped sample.do` | Aikuisten lasten estimointiotos (kuten 2a) | `individuals_output_wage*-dropped_sample`, `temp_file-dropped_sample` | `singles_indep/dep_wage*-dropped_sample`, `singles_wage*-dropped_sample` | `BenefitUnit.Regressors` | sovitettu (2026-09-29): tuntidummyt, aluelista, globaalien tarkistus ja tallennukset FI:n |
| `adult children …/3-EM single wage elasticity-adult_ch.do` | EUROMOD-ajo +10 % aikuisille lapsille | `individuals_wage*-dropped_sample` ym. | `sim_*_110_*-dropped_sample` | – (vain validointi) | sovitettu (2026-09-29): kuten 3a, lisäksi oma lokitiedosto |
| `model specifications/4a-singles_indep_elast-std model - final.do` | `asclogit`-hyötymalli puolisottomille sukupuolittain; kertoimet + e(V) Exceliin; sovitteen ja joustojen kuvat, yhteenvetotaulukko | `singles_indep_wage1`, `sim_singles_indep_110_…` | `reg_labourSupplyUtility_FI.xlsx`: `Single_female`, `Single_male`; `$results_ls/singles-ind/`; `summary_table.xlsx` | `Parameters.java` (lukee välilehdet → `coeffLabourSupplyUtility*`), `BenefitUnit.java` (vaihtoehtojen hyöty), `SimPathsModel.java` (aktiivisuuskohdistus muuttaa `Hrs_40plus_*`/`AlignmentFixedCost*`-kertoimia) | sovitettu (2026-09-29): FI:n työkirja, `basealternative(0)`, kertoimien määrän tarkistus, FUSE-turvalliset kirjoitukset |
| `model specifications/4b-singles_dep_elast-std model - final.do` | Sama pariskunnille, joissa vain toinen on joustava | `singles_dep_wage1`, `sim_singles_dep_110_…` | `SingleDep_Females`, `SingleDep_Males`; `$results_ls/singles-dep/` | kuten 4a (`OccupancyExtended.*_With_Dependent`) | sovitettu (2026-09-29): FI:n työkirja, `basealternative(0)`, kertoimien määrän tarkistus, FUSE-turvalliset kirjoitukset |
| `model specifications/4c-couples elast-std model - final.do` | Parien hyötymalli (16 vaihtoehtoa) | `couples_wage1`, `sim_couples_110male/female_…` | `Couples`; `$results_ls/couples/` | kuten 4a (`OccupancyExtended.Couple`) | sovitettu (2026-09-29): FI:n työkirja, `basealternative(0)`, kertoimien määrän tarkistus, FUSE-turvalliset kirjoitukset |
| `model specifications/4d-singles_indep_elast-adult_ch - final.do` | Aikuisten lasten hyötymalli | `singles_indep_wage1-dropped_sample`, `sim_…-dropped_sample` | `SingleAC_Females`, `SingleAC_Males`; `$results_ls/singles-adch/` | kuten 4a (`OccupancyExtended.*_AC`) | sovitettu (2026-09-29): FI:n työkirja, `basealternative(0)`, kertoimien määrän tarkistus, FUSE-turvalliset kirjoitukset |
| `ADO/` | PL:n apurit (`add_partner/mother/father_variables*`), FUSE-turvalliset tallennuskääreet (`fi_save`, `fi_export_delimited`, `fi_log_using`, `fi_graph_export`, `fi_esttab`, `fi_estimates_save`), `fi_run_euromod` (EUROMOD-ajo), `fi_heckman_cols` (skriptin 1 Excel-sarakkeet ja -nimet), `fi_excelcol` (sarakenumero Excel-kirjaimiksi; korvaa SSC:n `excelcol`in, joka kaatui Linux-palvelimella), `fi_heckman_diag` (Heckman-otosten tarkistukset `11B`-raporttiin) | – | – | – | sovitettu |
| `../run_euromod_fi.py` | EUROMOD-ajo Linuxilla `euromod`-Python-paketilla (PL: `EM_ExecutableCaller.exe`) | vaihtoehtoaineisto (`$em_input`) | EUROMODin tulos (`$em_output/fi_2021_std.txt`) | – | valmis |
| Käyttöönotto (tekemättä) | `reg_labourSupplyUtility_FI.xlsx` → `input/FI/reg_labourSupplyUtility.xlsx`; masterin kytkentä `00_master_regression_estimates_FI.do`:hon | – | – | `Parameters.resolveCountryFile()` lukee `input/FI/`-kansiosta | tekemättä |

### Viikkotunnit ja tulot: haastatteluhetki ja tulovuosi

- **EUROMOD-syötteen viikkotunnit** (`lhw` = PL060 + PL100) ovat sekoitus haastatteluhetken (2022) ja tulovuoden (2021) tunteja. Kun haastatteluhetken tunnit puuttuvat mutta tulovuonna oli ansioita, aineisto imputoi tunnit tulovuoden ansioista (`lhw_f` = 4). Tulot ovat aina tulovuodelta.
- **FI nollaa imputoidut tunnit** niiltä, jotka ilmoittivat paneelin samassa haastattelussa, etteivät ole työllisiä (`ls_lhw_selfrep 1`, `CHANGES_TO_CODE.md` merkintä 863). Sääntö on skriptissä 1 ja donoritiedostossa `donors_fullyear_FI.do`. Se korjasi aikuisten lasten (L6/L7) tulon rajahyödyn positiiviseksi (merkintä 947).

### Etuusoletukset ja otoksen rajaukset: FI verrattuna muihin maihin (tilanne 2026-11-20)

Kaikkien maiden skripti 1 rakentaa tuntivaihtoehdot samoin. Vaihtoehdoittain vaihtelevat vain tunnisteet, `lhw`, `yem`, `yse` ja `temp_choicehh` (`reshapevbles`). Kaikki muu kopioidaan havaitusta tietueesta jokaiseen vaihtoehtoon (`merge m:1 temp_idorigperson2 using full_info`): etuudet, saantikuukaudet, `les`, `liwmy` ja `lunmy`. Maat eroavat vain siinä, miten ne korjaavat etuudet kopioinnin jälkeen.

PL:n skriptin luokittelu, joka on yhteinen kaikille maille:

| Luokka | Etuus | Käsittely |
|---|---|---|
| 2(A) | EUROMOD laskee | ei korjausta, mutta syötteet on asetettava vaihtoehdoittain oikein |
| 2(B1) | syötteestä, sopii yhteen työn kanssa, riippuu ansioista tai tunneista | 0 kaikissa vaihtoehdoissa |
| 2(B2) | syötteestä, ei sovi yhteen työn kanssa, ei riipu ansioista | havaittu määrä kaikissa vaihtoehdoissa (tarkistus) |
| 2(B3) | syötteestä, ei sovi yhteen työn kanssa, saadaan havaitusti | henkilö pudotetaan |

Maiden ratkaisut:

| | UK | IT | HU | PL | FI |
|---|---|---|---|---|---|
| **Työttömyysetuus** | `les=5`, `bunct=0` kaikille joustaville: ei etuutta missään vaihtoehdossa | saajat pudotetaan (B3: `bunct01`, `bunct02`, `bunst`, `yunsv`) | ei korjausta | ei korjausta (UK:n rivit kommentoitu pois): EUROMOD PL laskee etuuden muuttumattomista syötteistä, joten havaittu saaja saa sen kaikilla tunneilla ja havaittu työllinen ei millään | `fi_ls_unemp_alt.ado`: ks. alla |
| **Äitiys- ja vanhempainetuudet** | saajat pudotetaan (`bmaer`, `bmana`) | saajat pudotetaan (`bmals`, `bmase`) | EUROMOD laskee | 0 (B1: `bma`, `bcc`) | koko vuosi tai ei lainkaan (`fi_ls_family_alt.ado`): ks. alla |
| **Muut B1** | `bot` | `bsa00`, `bsa01` | – | `bchunlp`, `ysv` | `bhl00`, `bunot`, `bedot`, `bsaot`, `bhoot` |
| **B2** | ei tarkistettu | ei tarkistettu | ei tarkistettu | `bed`, `bsaot` | `bfaot`, `poa00`, `psu`, `poaca`, `pdida`, `pdica`, `pdi00` |
| **B3** | opinto- ja vammaisetuudet ym. | työttömyysetuudet | – | `pdi00`, `pdinw` | `bed00` (tulovuoden opintoraha): saaja pudotetaan, joustavasta pariskunnasta molemmat |

FI:n B-listat ovat 00A:ssa (`fi_ls_ben_b1`, `fi_ls_ben_b2`, `fi_ls_ben_b3`). Käyttäjän päätökset:
- **B1 (0 kaikissa vaihtoehdoissa):**
  - sairauspäiväraha `bhl00` ja muut työttömyysetuudet `bunot`;
  - `bedot` (esim. aikuiskoulutustuki), `bsaot` (täydentävä ja ehkäisevä toimeentulotuki) ja `bhoot` (muut asumistuet), kaikki 13.11.2026: ne vähenevät ansioiden mukaan.
- **B2 (havaittu määrä kaikissa vaihtoehdoissa):** perhe- ja eläke-etuudet. `pdi00` (työkyvyttömyyseläke ja kuntoutustuki) siirrettiin B3:sta B2:een 16.11.2026: joustavista on jo rajattu pois itsensä eläkeläisiksi tai työkyvyttömiksi ilmoittavat (les 4 ja 8).
- **B3 (saaja pudotetaan):** `bed00` 20.11.2026. Joustavista rajataan pois itsensä opiskelijoiksi ilmoittavat (les 6), mutta tieto on haastatteluhetkeltä (2022) ja opintoraha tulovuodelta (2021). Siksi otokseen jäi opintorahan saajia, jotka saivat 0 tunnilla työmarkkinatuen ja menettivät opintorahan. Ei-joustavaa opiskelijapuolisoa (L4/L5) ei tarkisteta: hänen havaittu opintorahansa on sama kaikissa vaihtoehdoissa, koska se ei riipu puolison tuloista.

Huomioita:
- **UK:n ja IT:n ehto `lhw == 0`:** se viittaa tässä vaiheessa vaihtoehdon tunteihin. Saajalta putoavat siis 0 tunnin rivit, ja sen jälkeinen rakennetarkistus poistaa koko henkilön. Käytännössä UK ja IT pudottavat kaikki saajat.
- **PL:n B3-rivi:** `drop if pdi00>0 | pdinw>0 & (...)` pudottaa operaattorien sidontajärjestyksen vuoksi myös ei-joustavat `pdi00`-saajat. FI:n rivi noudattaa PL:n kommentissa kuvattua sääntöä.
- **Puolison pudotus:** muut maat pudottavat B3:ssa vain saajan. FI pudottaa myös joustavan pariskunnan toisen puolison (sama `temp_idorighh`). Muuten puolisolle jäisi kotitalous, jonka tuloista pudotetun osuus puuttuu.
- **Pariskunta, jossa vain toinen on joustava** (L4/L5): `fi_ls_ben_b3_cpl` pudottaa koko pariskunnan, kun jompikumpi saa listan etuutta. Lista on tyhjä.

**FI:n perhe-etuudet** (`fi_ls_family_alt.ado`; saajat otokseen 2026-11-10, koko vuoden sääntö käyttäjän päätöksellä 2026-12-08). Perhevapaa on koko vuoden tai ei lainkaan, koska SimPathsin tuntivalinta koskee koko vuotta. Säännöt koskevat vain joustavia, jokaisessa tuntivaihtoehdossa:
- **Tunnit yli 0:** ei vanhempainpäivärahaa eikä kotihoidon tukea. Ansiot ovat koko vuodelta.
- **0 tuntia:** havaittu vanhempainpäivärahan saaja saa havaitun summan omille kuukausilleen (`bmamy`, jonka aineisto imputoi nuorimman lapsen syntymäkuukaudesta). Kotihoidon tuki on loppuvuodelta (12 − `bmamy` kuukautta) 1–2-vuotiaan lapsen vanhemmalle, yhdelle kotitaloutta kohden. EUROMOD laskee sen määrän (`ls_fam_bcc_base`, `ls_fam_flag_eur`).
- Ketään ei pudoteta perhevapaan takia. Donoreissa (`donors_fullyear_FI.do`) on sama sääntö.

**FI:n työttömyysetuudet** (`fi_ls_unemp_alt.ado`). Oletukset 00A:ssa: `ls_unemp_alt 1`, `ls_ub_elig_lag 1`, `ls_ub_lag_kind full`, `ls_ub_lag_wc 0`, `ls_ub_lag_wage prev`, `ls_ub_member 1` (käyttäjän päätös 2026-11-20, valittu malli). Oikeus etuuteen 0 tunnilla määräytyy kaikille joustaville edellisen paneeliaallon toimintatilasta (`l1_les_c4`, `add_original_SILC_vars.do`:ssa `temp_l1_emp`).

| Tunnit | Edellisessä aallossa työllinen, työttömyyskassan jäsen | Edellisessä aallossa työllinen, ei jäsen | Edellisessä aallossa ei työllinen |
|---|---|---|---|
| 0 h | ansiopäiväraha 8,81 kk (12 kk − 5 päivän omavastuuaika − 90 päivän karenssi) (sääntö 5) | peruspäiväraha 8,81 kk (sääntö 9) | työmarkkinatuki 12 kk, EUROMODin tarveharkinta (sääntö 6) |
| 17 / 37 / 50 h | ei etuutta | ei etuutta | ei etuutta |

- **Palkkaperuste** (`yempv`): edellisen aallon palkansaajatulo työkuukautta kohden (paneelin `l1_ypl_ub_mnth`, aallossa 2022 vuoden 2020 tulo). Jos se puuttuu tai on 0, käytetään kokoaikavaihtoehdon ansiota, joka skaalataan edelliseen vuoteen ansiotasoindeksillä (`ati_YYYY`).
- **Kassan jäsenyys:** tulovuonna ansiopäivärahaa saanut on jäsen ja peruspäivärahaa saanut ei. Muiden jäsenyys arvotaan logit-mallin todennäköisyydellä, ja mallin selittäjät ovat ikäryhmä, koulutus ja edellisen aallon palkkakvartiili.
- **Työssäoloehto:** sitä ei tarkisteta (`ls_ub_lag_wc 0`). Edellisen aallon työllisyys riittää.
- **Puuttuva tieto:** jos henkilö ei ollut edellisessä aallossa (uusi rotaatioryhmä tai poistuma), hänen tilansa arvotaan logit-mallin todennäköisyydellä. Selittäjät ovat koulutus, alue ja sukupuoli.
- **Soviteltua päivärahaa ei ole:** EUROMOD FI_2021 ei laske sitä. Putken oma likiarvo on yhä käytettävissä arvolla `ls_unemp_alt 2`.
- **Rajoitukset:**
  - Edellisen aallon opiskelija (`l1_les_c4 == 2`) saa säännön 6 työmarkkinatuen.
  - Pitkäaikaistyötön, jonka ansiopäiväraha jatkuu, saa työmarkkinatuen.
  - Kaikkien oletetaan ottavan etuus vastaan.
- **Aiemmat versiot:**
  - `ls_ub_elig_lag 0` palauttaa saman vuoden havaintoihin perustuvat säännöt 2–4. Viimeinen commit ennen edellisen aallon tilaa on `4bebe9c`.
  - Niiden kanssa `ls_ub_employed 1` antoi havaitulle työlliselle etuuden 0 tunnilla. Tällöin tulon rajahyöty oli negatiivinen lähes kaikilla, koska työssäoloehto luettiin saman vuoden ansioista ja etuus meni juuri työn valinneille (ajot 15.–16.10.2026).

Ero muihin maihin:
- **UK** poistaa työttömyysetuuden kaikilta.
- **PL** jättää havaitun etuuden kaikkiin vaihtoehtoihin.
- **FI** antaa etuuden vain 0 tunnin vaihtoehtoon edellisen aallon tilan mukaan. FI on ainoa maa, joka asettaa EUROMODin syötteet (etuusmäärät, saantikuukaudet, `lunmy`, `liwmy`) tuntivaihtoehdoittain.

**Kaikki FI:n otosrajaukset** järjestyksessä (asetukset 00A:ssa):

| Vaihe | Rajaus | Ketä koskee | Pudotetaan |
|---|---|---|---|
| skripti 1 | Ahvenanmaa (ei 00A:n alueluettelossa) | kaikki | kotitalous |
| skripti 1 | kotitalous vain EUROMODissa, ei paneelin aallossa (`ls_drop_unmatched_hh 1`) | kaikki | kotitalous |
| skripti 1 | joustavat: työikäiset, eivät opiskelijoita, eläkeläisiä tai työkyvyttömiä (les ≠ 6, 4, 8) | kaikki | muut ovat ei-joustavia (0 tuntia) |
| skripti 1 | puolisottoman kotitaloudessa muita kuin hän ja hänen alle 18-vuotiaat lapsensa (`ls_l12_drop_others 1`) | L1/L2 | kotitalous |
| skripti 1 | B3: tulovuoden opintoraha `bed00 > 0` | L1–L7 | saaja; L3:sta pari |
| skripti 1 | eläke (`fi_ls_pens_pt`: `pdi00`, `poa00`) ja havaitut tunnit 1–34 | L1–L7 | saaja; L3:sta pari |
| 2a, 2b, aikuiset lapset 2 | kotitalouden tulo ≤ 0 jossain vaihtoehdossa (`min_hhcon`) | L1–L7 | tapaus |
| 4a–4d | yrittäjät (`temp_se`: yrittäjätulo yli palkkatulon tulovuonna) | L1–L7 | henkilö; L3:sta pari |
| 4d | inaktiiviset (les 7, lähinnä varusmiehet) | L6/L7 | henkilö |
| 4a–4d | muut markkinatulot (`ils_origy − ils_earns`) alle p1 tai yli p99 (`ls_othinc_pctile_low/high`, `fi_ls_othinc_trim.ado`) | L1–L7 | henkilö; L3:sta pari |

Huomioita:
- **Muiden markkinatulojen mittari** lasketaan havaitusta vaihtoehdosta sen kotitalouden summana, jonka tulo on mallin tulo: L3:ssa molemmat puolisot, L4/L5:ssä myös ei-joustava puoliso. L6/L7:ssä mitataan vain aikuisen lapsen oma tulo.
- **Persentiilit** painotetaan dwt:llä ja lasketaan erikseen sukupuolittain. L3:n parit ovat yhdessä.
- **Syy** (käyttäjän päätös 2026-11-20): kahden lapsen L1-naisten muiden markkinatulojen keskiarvo oli noin 10 000 € kuussa. Nämä tulot eivät vaihtele tuntien mukaan, mutta muutama hyvin suuri summa voi määrätä tulo²- ja vapaa-aika × tulo -kertoimet.

### Tiekartta

Tila 2026-10-06. Yksi rivi kutakin skriptiä kohden siinä järjestyksessä, jossa
`FI master-elast.do` ne ajaa. `11B`-raportin (`labour_supply_summary_FI.html`)
ensimmäinen osio on sama tiekartta samoilla riveillä, ja raportti tarkistaa lisäksi
kunkin rivin avaintiedoston olemassaolon viimeisimmän ajon jäljiltä. Kun vaihe
etenee, päivitä tila molempiin: tämä kaavio ja taulukko sekä `11B`:n tiekarttaosion
rivimuuttujat (`rm_date`, `rm_now`, `st`/`nx`).

```mermaid
flowchart TD
    R0["0 FI master-elast.do"]:::done
    R1["1 Tunnistetesti<br/>EUROMOD vs. paneeli"]:::done
    R2["2 Skripti 1: aineisto, Heckman,<br/>palkat, EUROMOD-ajot"]:::done
    R2a["2a Terveys paneelista<br/>add_original_SILC_vars.do"]:::done
    R2b["2b 11B välitilaan"]:::done
    R3["3 Otokset: yksi joustava 2a"]:::done
    R4["4 Otokset: parit 2b"]:::done
    R5["5 Joustoajo yksi joustava 3a"]:::done
    R6["6 Joustoajo parit 3b"]:::done
    R7["7 Aikuiset lapset 1:<br/>aineisto, EUROMOD"]:::done
    R8["8 Aikuiset lapset 2:<br/>otos"]:::done
    R9["9 Aikuiset lapset 3:<br/>joustoajo"]:::done
    R10["10 4a puolisottomat"]:::review
    R11["11 4b pariskunnat, vain<br/>toinen joustava"]:::review
    R12["12 4c parit"]:::review
    R13["13 4d aikuiset lapset"]:::review
    R14["14 Tulokerroindiagnostiikka"]:::now
    R15["15 11B lopuksi<br/>labour_supply_summary_FI.html"]:::new
    G["reg_labourSupplyUtility_FI.xlsx<br/>(käyttöönotto: input/FI/)"]:::goal
    R0 --> R1 --> R2 --> R2b
    R2 --> R2a
    R2b --> R3 --> R4 --> R5 --> R6 --> R7 --> R8 --> R9
    R9 --> R10 --> R11 --> R12 --> R13 --> R14 --> R15
    R10 & R11 & R12 & R13 --> G
    classDef done fill:#dcfce7,stroke:#166534,color:#14532d
    classDef review fill:#fef3c7,stroke:#b45309,color:#78350f
    classDef now fill:#fef3c7,stroke:#b45309,color:#78350f,stroke-width:3px
    classDef new fill:#dbeafe,stroke:#1e40af,color:#1e3a8a
    classDef goal fill:#f3f4f6,stroke:#111827,color:#111827,stroke-width:3px
```

Värit: vihreä = valmis tai ajettu; keltainen = ajettu, tulokset tarkistettavana;
keltainen paksulla reunalla = työn alla nyt; sininen = uusi tai muutettu, ajamatta;
paksu musta reuna = putken lopputulos, jonka Java lukee. Aikuisten lasten ketju (7–9)
lukee skriptin 1 tiedostoja (`beforeReshape`, `afterheckman`), ei skriptien 2a–3b
tiedostoja, mutta master ajaa skriptit tässä järjestyksessä.

Tiedostot ilman kansiota ovat kansiossa `$local_data` (`$dir_reg_data/labour_supply`),
`diag_11_*` kansiossa `$dir_reg_data` ja xlsx-tiedostot sekä `LS_final` kansiossa
`$results` (`$dir_reg_out/labour_supply`). Tiedostonimien `wage1`/`wage2` vastaa 00A:n
asetusta `impmethod` (1 = kaikille ennustettu palkka, käytössä; 2 = ennustettu palkka
vain ei-työssäkäyville). Skriptit 1–3 tekevät vain valitun menetelmän tiedostot, joten
menetelmän vaihtaminen vaatii skriptien 1–3 uuden ajon.

| # | Skripti | Mitä tekee | Tuottaa | Tila | Seuraava askel |
|---|---|---|---|---|---|
| 0 | `FI master-elast.do` | Tarkistaa 00A:n globaalit, johtaa polut ja tuntiluokat ja ajaa kaikki alla olevat järjestyksessä. | `reg_labourSupplyUtility_FI.xlsx`, aluksi pelkkä Info-välilehti | valmis | – |
| 1 | `../test_id_match_euromod_panel_FI.do` (ei alustavassa versiossa) | Testaa, löytyvätkö EUROMODin syöteaineiston henkilöt SimPaths-paneelista tunnisteiden perusteella. | `diag_11_id_match_euromod_panel_FI.dta` ja 11B-raportti | valmis (2022: 20 551 / 20 585 osumaa) | – |
| 2 | `std …/1-input and output data-std model.do` | Tekee yhden ja kahden joustavan aikuisen perusaineiston: terveys paneelista henkilötunnisteella (noin rivit 555–597; EUROMOD-kotitaloudet, joiden yhtään jäsentä ei löydy paneelin aallosta, pudotetaan, `ls_drop_unmatched_hh`, 2022: 416 kotitaloutta; jäljelle jääville puuttuva terveys, lähinnä lapset, täydennetään PL:n täydennysmallilla, joka estimoidaan vain haastatelluilla vastaajilla, noin rivit 599–641), Heckman-palkkayhtälöt, palkkojen imputointi ja tuntivaihtoehtojen aineisto. 7.10.2026 alkaen tuntivaihtoehtojen palkka tulee kuitenkin SimPathsin omista palkkayhtälöistä (`08_reg_wages_FI.do`, `input/FI/reg_wages.xlsx`) samalla tavalla kuin Java sen laskee (`add_wage08_FI.do`, 00A:n `ls_wage_source = "08"`); Heckman-palkka jää vertailuksi muuttujaan `yivwg_heck`. Yhden ja kahden joustavan aikuisen (std-otos) tuntivaihtoehtojen rivit syntyvät tässä (noin rivit 3995–4180); aikuiset lapset tunnistetaan täällä (`temp_adultchildflag`, noin rivi 749), mutta he putoavat std-otoksesta ennen tätä, ja heidän rivinsä tehdään vasta rivillä 7. Ensin jokaiselle std-otoksen henkilölle sarakkeet `lhw_mf`, `yem_mf`, `yse_mf` ja `temp_choicehh_mf` kaikille 4 × 4 yhdistelmälle (m = miehen, f = naisen tuntiluokka), sitten `reshape long` (rivi 4135) yhdeksi riviksi per yhdistelmä; yhdeltä joustavalta pudotetaan puolison yhdistelmät, joten hänelle jää 4 riviä ja parin kummallekin 16. Jokainen rivi saa tekotunnisteen `id*100+m*10+f`, jotta EUROMOD laskee sen omana kotitaloutenaan. Ajaa EUROMODin kaikille riveille kerralla. | `individuals_wage1/2.dta`, `individuals_output_wage1/2.dta` ja `full_info.dta`, sekä raporttia varten useita `diag_11_ls_*.dta`-tiedostoja | ajettu (2026-10-05) | Matalapalkkaraja p10 ja vetosuhteisiin perustuva paino käytössä. Tarkistettava: `temp_lnwage` lasketaan edustavista tunneista (17 / 37 / 50 h), `temp_obs_wage` ilmoitetuista. |
| 2a | ↳ `add_original_SILC_vars.do` (skripti 1 kutsuu) | Poimii itse arvioidun terveyden SimPaths-paneelin aallosta henkilötunnisteineen; skripti 1 liittää sen EUROMOD-aineistoon. | `temp_dhe.dta` | valmis | – |
| 2b | ↳ 11B (master kutsuu skriptin 1 jälkeen) | Päivittää raportin välitilaan. | `labour_supply_summary_FI.html` | valmis | – |
| 3 | `std …/2a-singles sample-std model.do` | Rajaa yhden joustavan aikuisen estimointiotokset (puolisottomat ja pariskunnat, joissa vain toinen on joustava) ja muodostaa hyötyfunktion muuttujat (tulo, vapaa-aika, niiden yhdysvaikutus, `hrs_40plus`, työkokemus). | `singles_indep_wage1/2.dta`, `singles_dep_wage1/2.dta`, `singles_wage1/2.dta` | ajettu | – |
| 4 | `std …/2b-couples sample-std model.do` | Sama pareille, joissa molemmat puolisot voivat valita työtuntinsa (4 × 4 tuntiyhdistelmää). | `couples_wage1/2.dta` | ajettu | – |
| 5 | `std …/3a-EM single wage elasticity-std model.do` | Ajaa EUROMODin yhdelle joustavalle aikuiselle 10 % korkeammalla bruttopalkalla joustolaskelmia varten. | `sim_singles_indep/dep_110_individuals_output_wage1/2.dta` | ajettu | – |
| 6 | `std …/3b-EM couple wage elasticity-std model.do` | Sama pareille, kummankin puolison palkka erikseen. | `sim_couples_110male/female_output_wage1/2.dta` | ajettu | – |
| 7 | `adult children …/1-input and output data-dropped sample.do` | Ottaa std-otoksesta pudonneet henkilöt (`afterheckman` miinus `beforeReshape`), erottaa heidät omiksi kotitalouksikseen, luo heille tuntivaihtoehtojen rivit samoin kuin skripti 1 (`reshape long`, rivi 507) ja ajaa EUROMODin. | `individuals_output_wage1/2-dropped_sample.dta` | ajettu | – |
| 8 | `adult children …/2-singles sample-dropped sample.do` | Aikuisten lasten estimointiotos ja hyötyfunktion muuttujat. | `singles_indep_wage1/2-dropped_sample.dta` | ajettu | – |
| 9 | `adult children …/3-EM single wage elasticity-adult_ch.do` | EUROMOD-ajo aikuisille lapsille +10 % palkalla. | `sim_singles_indep_110_individuals_output_wage1/2-dropped_sample.dta` | ajettu | – |
| 10 | `model specifications/4a-singles_indep_elast…` | Hyötymalli (asclogit) puolisottomille, naisille ja miehille erikseen, sekä joustot ja rajahyödyt. | Välilehdet `Single_female` ja `Single_male`; `summary_table.xlsx`:n rivit; kuvat kansiossa `LS_final/singles-ind` | ajettu, tulokset tarkistettavana | Tulokertoimet lähellä nollaa eivätkä merkitseviä; tulon rajahyöty negatiivinen kaikilla puolisottomilla, miesten jousto negatiivinen. |
| 11 | `model specifications/4b-singles_dep_elast…` | Hyötymalli pariskunnille, joissa vain toinen on joustava (puoliso ei voi valita työtuntejaan). Naiset ja miehet ovat samassa mallissa. | Välilehdet `SingleDep_Females` ja `SingleDep_Males`; `summary_table.xlsx`:n rivit; kuvat kansiossa `LS_final/singles-dep` | ajettu, tulokset tarkistettavana | Tulokerroin lähellä nollaa; rajahyöty negatiivinen 79 %:lla. |
| 12 | `model specifications/4c-couples elast…` | Parien yhteinen hyötymalli sekä omat ja ristijoustot. | Välilehti `Couples`; `couple_sum.xlsx`, `couple_sum2.xlsx`; kuvat kansiossa `LS_final/couples` | ajettu, tulokset tarkistettavana | Tulokerroin lähellä nollaa; rajahyöty negatiivinen 90 %:lla. Vapaa-ajan rajahyötyyn lisätty puolison vapaa-ajan termi (2026-10-06, ajamatta). |
| 13 | `model specifications/4d-singles_indep_elast-adult_ch…` | Hyötymalli aikuisille lapsille. Naiset ja miehet ovat samassa mallissa, mutta kummallakin on oma 35+ tunnin termi. | Välilehdet `SingleAC_Females` ja `SingleAC_Males`; `summary_table.xlsx`:n rivit; kuvat kansiossa `LS_final/singles-adch` | ajettu, tulokset tarkistettavana | Tulokerroin merkitsevästi negatiivinen (−0,52); jousto negatiivinen. |
| 14 | `diagnostics/4a_diag_income_coefficients_FI.do`, `diagnostics/ls_flat_income_diag_FI.do`, `diagnostics/ls_income_by_alt_box_FI.do`, `diagnostics/ls_wage_by_hours_box_FI.do`, `diagnostics/ls_mu_by_income_FI.do`, `diagnostics/ls_wage08_compare_FI.do` | Pelkkää diagnostiikkaa. 4a: estimoi 4a:n mallin neljänä versiona, laskee tulon rajahyödyn ja vertaa PL:n kertoimiin. Tasainen tulo: etsii estimointiotoksista henkilöt, joiden kotitalouden tulo ei nouse yhdessäkään työvaihtoehdossa nollatunteja korkeammaksi, ja näyttää, missä vaiheessa ansioiden lisäys katoaa (oma `yem + yse`, EUROMODin `ils_earns`, `ils_dispy`, etuudet, verot). Laatikkokuviot: kuukausitulot tuntivaihtoehdoittain, työllisyystyypeittäin (palkansaaja, yrittäjä, ei työssä) ja tulolajeittain kunkin hyötymallin otoksesta. Palkka valittujen tuntien mukaan: kertooko imputoitu palkka, kuka tekee oikeasti pitkää päivää (verrattuna havaittuun palkkaan). Rajahyöty: tulon rajahyöty tulotason (persentiilit 5–96) ja työtuntitason (osa-, koko- ja ylityöaika) mukaan, laskettuna hyötymallin tulotermeistä; normaalitunneilla sen pitäisi olla suunnilleen positiivinen. Palkkatesti: skriptin 1 imputoitu palkka verrattuna 08_reg_wages_FI.do:n samana vuonna havaittuun ja ennustettuun palkkaan (ajetaan käsin). | `diag_11_ls_4a_variants_FI.dta`; `diag_11_ls_flat_income_FI.dta` (henkilötaso `diag_flat_income_persons.dta` local_datassa); `graphs/ls_income_box_<L1–L7>_FI.png`, `graphs/ls_wage_hours_box_<L1–L7>_FI.png`, `graphs/ls_mu_income_<L1–L7>_FI.png`, `diag_11_ls_wage08_FI.dta`, `graphs/ls_wage08_compare_FI.png` | 4a ajettu (5.10. ja 6.10.: mikään versio ei korjaa tulokertoimia, eikä myöskään `impmethod = 2`); tasainen tulo ajettu 6.10. (kaikki tasaisen tulon henkilöt ovat yrittäjiä); laatikkokuviot ajettu 6.10.; rajahyötykuvat **uusi, ajamatta ← nyt** | Laatikkokuvioiden ajo; yrittäjätulon korjaus skriptissä 1. |
| 15 | `11B_reg_labour_supply_summary_FI.do` (lopussa) | Kokoaa koko ketjun raportiksi: palkat, otokset, etuudet, Java-yhteensopivuus, mallitarkistukset, tulovaihtelu, diagnostiikka ja kertoimet. | `labour_supply_summary_FI.html` | uusi, ajamatta | Tarkistuksen jälkeen käyttöönotto: `reg_labourSupplyUtility_FI.xlsx` → `input/FI/reg_labourSupplyUtility.xlsx` (kansiossa on nyt paikkamerkkitiedosto PL:n kertoimin). |

Javaan menee vain `reg_labourSupplyUtility_FI.xlsx`; kaikki muut tiedostot ovat
välivaiheita tai diagnostiikkaa. Se on putken keskeinen tulos: seitsemän hyötymallia
L1–L7, yksi välilehti kutakin kotitaloustyyppiä kohden.

| Malli | Välilehti | Skripti | Kotitaloustyyppi | Java (`OccupancyExtended`) |
|---|---|---|---|---|
| L1 | `Single_female` | 4a | puolisoton nainen | `Single_Female` |
| L2 | `Single_male` | 4a | puolisoton mies | `Single_Male` |
| L3 | `Couples` | 4c | pari, molemmat joustavat | `Couple` |
| L4 | `SingleDep_Females` | 4b | pari, vain nainen joustaa | `Female_With_Dependent` |
| L5 | `SingleDep_Males` | 4b | pari, vain mies joustaa | `Male_With_Dependent` |
| L6 | `SingleAC_Females` | 4d | vanhempien luona asuva aikuinen lapsi, nainen | `Female_AC` |
| L7 | `SingleAC_Males` | 4d | sama, mies | `Male_AC` |

**Työn tarjonnan hyötymalli (rivit 10–13).** Koko putki on olemassa tätä mallia varten.
Siinä on seitsemän `asclogit`-mallia viikkotuntien valinnasta, yksi kutakin
kotitaloustyyppiä kohden: `Single_female`, `Single_male`, `SingleDep_Females`,
`SingleDep_Males`, `Couples`, `SingleAC_Females`, `SingleAC_Males`. Hyötyä
selittävät kotitalouden käytettävissä olevat tulot ja niiden neliö (EUROMODin
laskemat jokaiselle tuntivaihtoehdolle), vapaa-aika ja sen neliö, tulojen ja vapaa-ajan
interaktio (pareilla myös puolisoiden vapaa-aikojen interaktio), yli 40 tunnin dummy
ja työhistoria tuntiluokittain. Koulutusta, aluetta tai terveyttä PL:n lopullisissa
malleissa ei ole.

Simulaatiossa `Parameters.java` lukee seitsemän välilehteä tiedostosta
`input/FI/reg_labourSupplyUtility.xlsx`. `BenefitUnit.java` pisteyttää jokaisen
tuntivaihtoehdon kotitalouden tyyppiä vastaavalla mallilla (`getScore`,
`BenefitUnit.Regressors`) ja muuntaa pisteet logit-valintatodennäköisyyksiksi.
`BenefitUnit.java`:n FI-haara (lisätty 2026-09-04) odottaa PL:n regressorinimiä
kolmella tuntiluokalla (K = 3). `input/FI/`-kansiossa on nyt vanhan, poistetun
putken ajalta paikkamerkkitiedosto, jonka kertoimet ovat PL:n.

### Testaus osajoukolla ja koko aineistolla

1. **Osajoukko:** `ls_debug_share` (00A) rajaa skriptissä 1 heti tuonnin jälkeen
   aineiston osuuteen kotitalouksista. Kotitaloudet pidetään kokonaisina, joten puoliso-
   ja vanhempilinkit säilyvät. Ne otetaan tasaisesti idhh-järjestyksessä (0.5 = joka
   toinen) ilman satunnaisarvontaa, joten osajoukko on joka ajossa sama. Kaikki myöhemmät
   skriptit (2a–3b, aikuiset lapset, 4a–4d) lukevat skriptin 1 tiedostoja, joten koko
   ketju ajetaan samalla osajoukolla ilman muita asetuksia. 2026-09-21 alkaen rajaus oli
   2000 ensimmäistä kotitaloutta (`ls_debug_max_hh`). Se jätti Heckman-otokset liian
   pieniksi (W1: 169 naista), ja 2026-09-29 rajaus vaihdettiin puoleen aineistosta.
2. **Koko aineisto:** `ls_debug_share` = 1. Asetettu 2026-09-29 käyttäjän pyynnöstä,
   jotta nähdään, aiheuttavatko pienet terveys- ja koulutusluokat yhä ongelmia
   Heckman-otoksissa.
3. **Käyttöönotto** (tiekartan rivin 15 jälkeen) ja `11B`-raportti uuden tiedoston pohjalta.
