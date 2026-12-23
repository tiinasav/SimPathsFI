*! fi_ls_elast - wage elasticity of expected hours from a conditional logit
* FI adaptation (2026-11-20, tiinasav): no PL counterpart. 4a-4d estimate
* the wage elasticity with random draws: each draw adds an extreme value
* error to the deterministic utility and takes the alternative with the
* highest utility, once with the observed income and once with the income
* of the wage x ls_elast_wage_factor (rows appended from 3a / 3b / adult
* children 3, sim_flag > 0). The errors of the two sets are drawn
* separately, so the draws add noise (CHANGES_TO_CODE.md, 703). This
* program computes the elasticity the way the L1-L7 script of
* 2026-11 did (user decision 2026-11-20: 4a-4d follow that model):
*   - choice probabilities from the linear prediction, within each case
*     and set (observed income / wage x factor) separately;
*   - expected hours of a case = sum over its alternatives of probability
*     x hours, in both sets;
*   - weighted means over the cases that have every alternative in both
*     sets (aweight, the estimation weight);
*   - elasticity = (mean with the higher wage / mean with the observed
*     wage - 1) / (factor - 1).
* Usage:
*   fi_ls_elast, xb(varname) case(varname) base(condition) sim(condition)
*       hours(varname) weight(varname) factor(#)
* xb is the linear prediction on both sets (the caller predicts each set
* separately: asclogit's predict needs unique alternatives within a case);
* base and sim are the conditions of the two sets' rows, e.g.
* base(sim_flag == 0 & sample_0 == 1) sim(sim_flag == 1 & dgn == 0).
* Returns r(el), r(eh) (mean expected hours, observed wage), r(ehs) (with
* the higher wage) and r(N) (cases used).
program define fi_ls_elast, rclass
    version 14
    syntax, xb(varname) case(varname) base(string) sim(string) hours(varname) weight(varname) factor(real)
    if `factor' == 1 {
        display as error "fi_ls_elast: factor() must differ from 1."
        exit 198
    }
    tempvar set m e s p eh nalt ehb ehs nb ns w1 tag
    quietly {
        gen byte `set' = 1 if (`base')
        replace `set' = 2 if (`sim') & missing(`set')
        replace `set' = . if missing(`xb')
        bysort `case' `set': egen double `m' = max(`xb') if !missing(`set')
        gen double `e' = exp(`xb' - `m') if !missing(`set')
        by `case' `set': egen double `s' = total(`e') if !missing(`set')
        gen double `p' = `e' / `s' if !missing(`set')
        by `case' `set': egen double `eh' = total(`p' * `hours') if !missing(`set')
        by `case' `set': egen long `nalt' = count(`xb') if !missing(`set')
        bysort `case': egen double `ehb' = max(cond(`set' == 1, `eh', .))
        by `case': egen double `ehs' = max(cond(`set' == 2, `eh', .))
        by `case': egen long `nb' = max(cond(`set' == 1, `nalt', .))
        by `case': egen long `ns' = max(cond(`set' == 2, `nalt', .))
        by `case': egen double `w1' = max(cond(`set' == 1, `weight', .))
        egen byte `tag' = tag(`case') if `set' == 1
        local ok "`tag' == 1 & !missing(`ehb', `ehs', `w1') & `nb' == `ns'"
        summarize `ehb' [aw = `w1'] if `ok', meanonly
        local mb = r(mean)
        local n = r(N)
        summarize `ehs' [aw = `w1'] if `ok', meanonly
        local ms = r(mean)
    }
    if `n' == 0 | missing(`mb') | `mb' == 0 {
        display as error "fi_ls_elast: no case with both sets of alternatives (base: `base'; sim: `sim') - elasticity not computed."
        return scalar el = .
        return scalar eh = .
        return scalar ehs = .
        return scalar N = 0
        exit
    }
    local el = ((`ms' / `mb') - 1) / (`factor' - 1)
    display as text "fi_ls_elast: `n' cases, expected hours " %6.3f `mb' " -> " %6.3f `ms' ", elasticity " %6.3f `el'
    return scalar el = `el'
    return scalar eh = `mb'
    return scalar ehs = `ms'
    return scalar N = `n'
end
