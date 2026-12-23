*! fi_em_import - EUROMOD output file with the work history liwwh in years
* FI adaptation (2026-11-11, tiinasav): no PL counterpart. The other half
* of fi_em_export.ado: EUROMOD reads and writes liwwh in months (its data
* requirement document), the Stata side of the labour supply pipeline uses
* years (script 1). Imports EUROMOD's output file as
*     import delimited "file.txt", clear
* and, if the output has liwwh, divides it by 12, so the files after it
* (individuals_output_wage, the elasticity files) keep the years as before.
* Usage:
*     fi_em_import "file.txt"
program define fi_em_import
    version 14
    syntax anything(name=fname id="filename")
    import delimited `fname', clear
    capture confirm variable liwwh
    if _rc == 0 quietly replace liwwh = liwwh / 12
end
