*! fi_em_export - EUROMOD input file with the work history liwwh in months
* FI adaptation (2026-11-11, tiinasav): no PL counterpart (user request
* 2026-11-11: check whether the work history should be in years or
* months). EUROMOD's data requirement document of the input data
* (DRD_FI_2022_b1_2015_03_e2: liwwh = pl200 * 12, "Work history (length of
* time in months)") and its work condition (UB_QperMin 6 months against
* liwwh, CHANGES_TO_CODE.md entry 680) read liwwh in months. Script 1
* (PL's line, "replace liwwh = liwwh / 12") turns it into years for the
* Stata side: the wage equations, the work history terms of the labour
* supply models (Java's years in employment) and fi_ls_unemp_alt.ado
* (liwwh * 12). Until 2026-11-11 the EUROMOD input got the years.
* This program exports the data in memory as fi_export_delimited does, with
* liwwh x 12 in the exported file only: the data in memory stay in years.
* fi_em_import.ado turns the liwwh of EUROMOD's output back into years.
* Usage, as fi_export_delimited:
*     fi_em_export "file.txt", replace nolabel delim(tab)
program define fi_em_export
    version 14
    syntax anything(name=fname id="filename") [, *]
    capture confirm variable liwwh
    if _rc != 0 {
        fi_export_delimited `fname', `options'
        exit
    }
    preserve
    quietly replace liwwh = liwwh * 12
    fi_export_delimited `fname', `options'
    restore
end
