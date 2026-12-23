*! fi_ls_ub_year - legislation year of the labour supply unemployment benefit rules
* FI adaptation (2026-10-15, tiinasav): no PL counterpart (user decision
* 2026-10-15: the rules by legislation year). 00A_master_conditions_FI.do
* keeps the rules fi_ls_unemp_alt.ado and fi_ls_unemp_adj.ado apply as
* <name>_YYYY (block UNEMPLOYMENT BENEFIT RULES BY POLICY YEAR). This
* program takes YYYY from policy_year (FI_2021 gives 2021), checks that
* each listed rule has a value for that year and returns the year in
* r(year), so a policy year without its own rules stops the run with the
* missing global's name instead of using another year's rules.
* Usage: fi_ls_ub_year name1 name2 ...   (names without _YYYY)
program define fi_ls_ub_year, rclass
    version 14
    syntax namelist
    local fi_yr = substr("${policy_year}", 4, .)
    capture confirm integer number `fi_yr'
    if _rc != 0 {
        display as error "fi_ls_ub_year: policy_year (${policy_year}) does not end in a year after FI_ - run 00A_master_conditions_FI.do first."
        exit 198
    }
    local fi_miss ""
    foreach g of local namelist {
        if trim("${`g'_`fi_yr'}") == "" local fi_miss "`fi_miss' `g'_`fi_yr'"
    }
    if "`fi_miss'" != "" {
        display as error "fi_ls_ub_year: global(s) not set in 00A_master_conditions_FI.do for policy year `fi_yr':`fi_miss'."
        display as error "Add them to 00A's block UNEMPLOYMENT BENEFIT RULES BY POLICY YEAR (copy the _2021 lines and fill in that year's values from their sources)."
        exit 198
    }
    return local year "`fi_yr'"
end
