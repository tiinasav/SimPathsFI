********************************************************************************
* PROJECT:              SimPathsFI
* DO-FILE NAME:         process_total_population_csv.do
* DESCRIPTION:          Converts Eurostat's population totals (demo_pjan, TSV)
*                       to totalpopulation_2006_2024.dta, which
*                       eusilcpanel_loop.do reads.
********************************************************************************
* AUTHORS:              Tiina Sävilammi
* LAST UPDATE:          December 2026 TS
********************************************************************************

/*
Select Geopolitical entity - the desired individual countries. Time - the desired years. No filter for age or sex class.
Download total populations by country from https://ec.europa.eu/eurostat/databrowser/view/demo_pjan/default/table?lang=en in csv format. 
The first column is in format freq,unit,age,sex,geo. The next columns contain total population for each selected year.
*/


* FI adaptation (2026-12-23, tiinasav): the folder of the two files is the
* global path_totalpop_FI of simpathsfi_paths_FI.do, a local file outside the
* repository (template input_processing/simpathsfi_paths_FI_TEMPLATE.do).
capture findfile simpathsfi_paths_FI.do
if _rc != 0 {
    display as error "process_total_population_csv.do: simpathsfi_paths_FI.do not found on the ado-path."
    display as error "Copy input_processing/simpathsfi_paths_FI_TEMPLATE.do to your Stata PERSONAL folder (see -sysdir-), name the copy simpathsfi_paths_FI.do and fill in your paths."
    exit 601
}
run "`r(fn)'"
if "${path_totalpop_FI}" == "" {
    display as error "process_total_population_csv.do: global path_totalpop_FI is empty in simpathsfi_paths_FI.do."
    exit 198
}

/* open CSV */
import delimited using "${path_totalpop_FI}/eurostat_totalpopulation_by_country.tsv", delimiters(tab) clear
describe

/* name year columns */
rename (v1 v2 v3 v4 v5 v6 v7 v8 v9 v10 v11 v12 v13 v14 v15 v16 v17 v18 v19 v20 v21 v22) ///
       (keyvar y2005 y2006 y2007 y2008 y2009 y2010 y2011 y2012 y2013 y2014 y2015 y2016 y2017 y2018 y2019 y2020 y2021 y2022 y2023 y2024 y2025)

/* separate country codes from the 1st keyvar-column which is comma-separated */
split keyvar, parse(",")
rename keyvar5 country
drop keyvar keyvar1 keyvar2 keyvar3 keyvar4

/* subset countries further if needed */
keep if inlist(country, "EL", "ES", "FI", "HU", "IT", "PL", "SE")

/* reshape from wide to long format */
reshape long y, i(country) j(year)
rename y pop

/* clean the flags and missing values */
replace pop = strtrim(pop)
replace pop = subinstr(pop, "b", "", .)
replace pop = subinstr(pop, "e", "", .)
replace pop = subinstr(pop, "p", "", .)
replace pop = "." if pop == ":"

destring pop, replace

/* subset years if needed (here 2006-2024) */
keep if year >= 2006 & year <= 2024
drop if pop == .

/* final check */
tab country year if pop != .

/* save the data */
save "${path_totalpop_FI}/totalpopulation_2006_2024.dta", replace
