/*******************************************************************************
* PROJECT:          SimPathsFI
* DO-FILE NAME:     pred_hist_FI.do
* DESCRIPTION:      Draws the histogram of a model's predicted values from
*                    the estimation sample its estimation script saved
*                    (<model>_sample.dta), for the summary report.
* COUNTRY:          Finland
* AUTHORS:          Tiina Sävilammi
* LAST UPDATE:      December 2026 TS
********************************************************************************
* NOTES:
*       FI adaptation (2026-12-10, tiinasav): new, at the user's request. The
*       histograms of the predicted values were drawn in the estimation
*       scripts (0X), so a summary report (0XB) run on its own showed the
*       figures of the last estimation run, drawn with the code of that
*       time. The reports now draw them with this file from the sample file
*       the estimation script saves, which holds the same predictions and
*       sample flag. Nothing is re-estimated.
*
*       USAGE:
*           do "$dir_scripts/pred_hist_FI.do" "<sample>" "<var>" "<if>" ///
*               "<title>" "<xtitle>" "<bin width>" "<png>" ["<observed var>"]
*       <sample>        file name in $dir_reg_data without .dta (H1_sample)
*       <var>           the predicted variable (p, p1, pred_hourly_wage)
*       <if>            the sample condition (in_sample == 1)
*       <bin width>     histogram width(), "" for Stata's default
*       <png>           file name under $dir_reg_out/graphs/
*       <observed var>  optional: the observed values (discrete) and the
*                       prediction as two overlaid histograms (DLS1)
*       No argument may contain a comma: "do" reads a comma as the start of
*       options, even inside quotes.
*
*       The old figure is removed first, so a missing sample file leaves no
*       old figure in the report. The data in memory is saved to a tempfile
*       and read back (not preserve/restore), so the file can be called while
*       the caller has data preserved.
*******************************************************************************/

args sfile pvar cond ttl xttl bw png ovar

local ph_hadvars = 0
quietly describe, short
if r(k) > 0 {
    local ph_hadvars = 1
    tempfile ph_keep
    quietly save `ph_keep', emptyok
}

local ph_out "$dir_reg_out/graphs/`png'"
capture confirm file "`ph_out'"
if _rc == 0 shell rm "`ph_out'"

capture confirm file "$dir_reg_data/`sfile'.dta"
if _rc != 0 {
    display as text "pred_hist_FI.do: `sfile'.dta not found - `png' not drawn."
}
else {
    use "$dir_reg_data/`sfile'", clear
    local ph_w ""
    if "`bw'" != "" local ph_w "width(`bw')"
    if "`ovar'" == "" {
        capture quietly histogram `pvar' if `cond', title("`ttl'") xtitle("`xttl'") `ph_w' name(ph_hist, replace)
    }
    else {
        capture twoway (histogram `ovar' if `cond', discrete fraction color("219 234 254") lcolor("42 120 214")) ///
            (histogram `pvar' if `cond', `ph_w' fraction color(none) lcolor("220 38 38")), ///
            legend(order(1 "Observed" 2 "Prediction") position(6)) ///
            title("`ttl'") xtitle("`xttl'") ytitle("Fraction") graphregion(color(white)) name(ph_hist, replace)
    }
    if _rc != 0 {
        display as text "pred_hist_FI.do: histogram of `pvar' in `sfile' failed (rc " _rc ") - `png' not drawn."
    }
    else {
        capture graph export "`ph_out'", replace width(900)
        if _rc != 0 {
            shell rm "`ph_out'"
            graph export "`ph_out'", replace width(900)
        }
        capture graph drop ph_hist
    }
}

if `ph_hadvars' == 1 use `ph_keep', clear
else clear
