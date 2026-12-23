package simpaths.model.taxes;

import simpaths.data.Parameters;
import simpaths.model.decisions.DecisionParams;
import simpaths.model.enums.Gender;
import simpaths.model.enums.UpratingCase;

import java.util.Arrays;
import java.util.HashMap;
import java.util.Map;

import static simpaths.data.Parameters.KEY_FUNCTION_HU2_LO_INCOME;
import static simpaths.data.Parameters.KEY_FUNCTION_HU2_HI_INCOME;
import static simpaths.data.Parameters.KEY_FUNCTION_HU2_MID_AGE;
import static simpaths.data.Parameters.KEY_FUNCTION_HU2_INCOME_REF_YEAR;


/**
 *
 * CLASS TO MANAGE ONE SPECIFICATION FOR EVALUATING DONOR KEYS USED TO IMPUTE TAX AND BENEFIT PAYMENTS
 *
 */
public class KeyFunctionHU2 implements IKeyFunction {


    /**
     * ATTRIBUTES
     */
    private final int MID_AGE = KEY_FUNCTION_HU2_MID_AGE;
    private final int INCOME_REF_YEAR = KEY_FUNCTION_HU2_INCOME_REF_YEAR;
    private final double LO_INCOME = KEY_FUNCTION_HU2_LO_INCOME;
    private final double HI_INCOME = KEY_FUNCTION_HU2_HI_INCOME;


    /**
     * CONSTRUCTORS
     */
    public KeyFunctionHU2() {}


    /**
     * METHOD TO EVALUATE DONOR KEYS FOR COARSE EXACT MATCHING
     * @param simYear simulated year
     * @param priceYear year of prices used to measure financial statistics
     * @param age simulated age
     * @param numberMembersOver17 family members aged 18+
     * @param numberChildrenUnder5 family members under age 5
     * @param numberChildren5To9 family members aged 5 to 9
     * @param numberChildren10To17 family members aged 10 to 17
     * @param hoursWorkedPerWeekMan employment hours per week of adult male
     * @param hoursWorkedPerWeekWoman employment hours per week of adult female
     * @param dlltsdMan disability status of man
     * @param dlltsdWoman disability status of woman
     * @param careProvision indicator that at least one member of household provides social care
     * @param originalIncomePerWeek original income per week of family (possibly negative)
     * @param numberChildrenAged0 family members aged 0 (used only when Parameters.DONOR_MATCH_CHILD_AGE_0_1 is true)
     * @param numberChildrenAged1To2 family members aged 1 or 2 (used only when Parameters.DONOR_MATCH_CHILD_AGE_0_1 is true)
     * @return Integer list of keys, ordered from most fine (0) to most coarse (2)
     */
    // FI adaptation (2026-12-15, tiinasav): two new parameters at the end, numberChildrenAged0 and numberChildrenAged1To2
    public Integer[] evaluateKeys(int simYear, int priceYear, int age, Gender dgn, int numberMembersOver17, int numberChildrenUnder5, int numberChildren5To9,
                                  int numberChildren10To17, double hoursWorkedPerWeekMan, double hoursWorkedPerWeekWoman, int dlltsdMan, int dlltsdWoman,
                                  int careProvision, double originalIncomePerWeek, double secondIncomePerWeek, double childcareCostPerWeek,
                                  int numberChildrenAged0, int numberChildrenAged1To2) {

        // initialise working variables
        int spa = Parameters.getStatePensionAge(simYear, dgn);
        Map<MatchFeature, Map<Integer, Integer>> taxdbCounter = getTaxdbCounter();
        Map<MatchFeature, Map<Integer, Integer>> units = new HashMap<>();
        Integer[] result = new Integer[Parameters.TAXDB_REGIMES];
        Map<Integer, Integer> localMap;

        // discretise hours worked variables
        int partTimeEmployed = 0, fullTimeEmployed = 0;
        if (hoursWorkedPerWeekMan >= DecisionParams.PARTTIME_HOURS_WEEKLY) {
            fullTimeEmployed += 1;
        } else if (hoursWorkedPerWeekMan > DecisionParams.MIN_WORK_HOURS_WEEKLY) {
            partTimeEmployed += 1;
        }
        if (hoursWorkedPerWeekWoman >= DecisionParams.PARTTIME_HOURS_WEEKLY) {
            fullTimeEmployed += 1;
        } else if (hoursWorkedPerWeekWoman > DecisionParams.MIN_WORK_HOURS_WEEKLY) {
            partTimeEmployed += 1;
        }

        //------------------------------------------------------
        // evaluate characteristic-specific steps
        //------------------------------------------------------

        // age
        localMap = new HashMap<>();
        if (age >= spa) {
            localMap.put(0,2);
            localMap.put(1,2);
            localMap.put(2,2);
            localMap.put(3,1);
            localMap.put(4,1);
            localMap.put(5,0);
        } else if (age >= MID_AGE) {
            localMap.put(0,1);
            localMap.put(1,1);
            localMap.put(2,1);
            localMap.put(3,0);
            localMap.put(4,0);
            localMap.put(5,0);
        } else {
            localMap.put(0,0);
            localMap.put(1,0);
            localMap.put(2,0);
            localMap.put(3,0);
            localMap.put(4,0);
            localMap.put(5,0);
        }
        units.put(MatchFeature.Age, localMap);

        // adults
        localMap = new HashMap<>();
        if (numberMembersOver17 > 1) {
            localMap.put(0,1);
            localMap.put(1,1);
            localMap.put(2,1);
            localMap.put(3,1);
            localMap.put(4,1);
            localMap.put(5,0);
        } else {
            localMap.put(0,0);
            localMap.put(1,0);
            localMap.put(2,0);
            localMap.put(3,0);
            localMap.put(4,0);
            localMap.put(5,0);
        }
        units.put(MatchFeature.Adults, localMap);

        // children
        localMap = new HashMap<>();
        if ( age < spa ) {
            localMap.put(0, Math.min(numberChildrenUnder5,2) + 3 * Math.min(numberChildren5To9,2) + 9 * Math.min(numberChildren10To17,1));
            localMap.put(1, Math.min(numberChildrenUnder5,2) + 3 * Math.min(numberChildren5To9,2) + 9 * Math.min(numberChildren10To17,1));
            localMap.put(2, Math.min(numberChildrenUnder5,2) + 3 * Math.min(numberChildren5To9,2) + 9 * Math.min(numberChildren10To17,1));
            localMap.put(3, Math.min(numberChildrenUnder5,2) + 3 * Math.min(numberChildren5To9 + numberChildren10To17,2));
            localMap.put(4, Math.min(numberChildrenUnder5 + numberChildren5To9 + numberChildren10To17,3));
            localMap.put(5, Math.min(numberChildrenUnder5 + numberChildren5To9 + numberChildren10To17,3));
        } else {
            localMap.put(0, 0);
            localMap.put(1, 0);
            localMap.put(2, 0);
            localMap.put(3, 0);
            localMap.put(4, 0);
            localMap.put(5,0);
        }
        units.put(MatchFeature.Children, localMap);

        // employment
        localMap = new HashMap<>();
        if (partTimeEmployed + fullTimeEmployed == 0) {
            // no employment
            localMap.put(0,0);
            localMap.put(1,0);
            localMap.put(2,0);
            localMap.put(3,0);
            localMap.put(4,0);
            localMap.put(5,0);
        } else if ( fullTimeEmployed == 0 ){
            // only part-time employed
            localMap.put(0,1);
            localMap.put(1,1);
            localMap.put(2,1);
            localMap.put(3,1);
            localMap.put(4,0);
            localMap.put(5,0);
        } else if ( partTimeEmployed + fullTimeEmployed == 1 ){
            // one full-time employed
            localMap.put(0,2);
            localMap.put(1,2);
            localMap.put(2,2);
            localMap.put(3,1);
            localMap.put(4,0);
            localMap.put(5,0);
        } else if ( partTimeEmployed == 1 & fullTimeEmployed == 1 ){
            // one full-time and one part-time employed
            localMap.put(0,3);
            localMap.put(1,3);
            localMap.put(2,3);
            localMap.put(3,2);
            localMap.put(4,0);
            localMap.put(5,0);
        } else {
            // two full-time employed
            localMap.put(0,4);
            localMap.put(1,4);
            localMap.put(2,4);
            localMap.put(3,2);
            localMap.put(4,0);
            localMap.put(5,0);
        }
        units.put(MatchFeature.Employment, localMap);

        // long-term sick and disabled
        localMap = new HashMap<>();
        // FI adaptation (2026-12-17, tiinasav): disability is in the key exactly when Parameters.DONOR_MATCH_DISABILITY is true,
        // at Setup and in the simulation alike (was !Parameters.flagSuppressSocialCareCosts, which is false at Setup and true
        // in the simulation, so the donors had disability in their keys and the simulated benefit units did not)
        if ((dlltsdMan > 0 || dlltsdWoman > 0) && Parameters.DONOR_MATCH_DISABILITY) {
            // one adult disabled and one able-bodied
            localMap.put(0,1);
            localMap.put(1,1);
            localMap.put(2,0);
            localMap.put(3,0);
            localMap.put(4,0);
            localMap.put(5,0);
        } else {
            // no disabled
            localMap.put(0,0);
            localMap.put(1,0);
            localMap.put(2,0);
            localMap.put(3,0);
            localMap.put(4,0);
            localMap.put(5,0);
        }
        units.put(MatchFeature.Disability, localMap);

        // social care provision
        localMap = new HashMap<>();
        if (careProvision > 0 && !Parameters.flagSuppressSocialCareCosts) {
            localMap.put(0,1);
            localMap.put(1,1);
            localMap.put(2,1);
            localMap.put(3,0);
            localMap.put(4,0);
            localMap.put(5,0);
        } else {
            localMap.put(0,0);
            localMap.put(1,0);
            localMap.put(2,0);
            localMap.put(3,0);
            localMap.put(4,0);
            localMap.put(5,0);
        }
        units.put(MatchFeature.CareProvision, localMap);

        // original income
        localMap = new HashMap<>();
        double originalIncomePerWeekAdjusted = originalIncomePerWeek * Parameters.getTimeSeriesIndex(INCOME_REF_YEAR, UpratingCase.TaxDonor) /
                Parameters.getTimeSeriesIndex(priceYear, UpratingCase.TaxDonor);
        if (originalIncomePerWeekAdjusted < -LO_INCOME) {
            // substantial negative income
            localMap.put(0,0);
            localMap.put(1,0);
            localMap.put(2,0);
            localMap.put(3,0);
            localMap.put(4,0);
            localMap.put(5,0);
        } else if (originalIncomePerWeekAdjusted < LO_INCOME) {
            // low income
            localMap.put(0,1);
            localMap.put(1,1);
            localMap.put(2,0);
            localMap.put(3,0);
            localMap.put(4,0);
            localMap.put(5,0);
        } else if ( originalIncomePerWeekAdjusted < HI_INCOME ) {
            // mid income
            localMap.put(0,2);
            localMap.put(1,2);
            localMap.put(2,1);
            localMap.put(3,1);
            localMap.put(4,1);
            localMap.put(5,0);
        } else {
            // high income
            localMap.put(0,3);
            localMap.put(1,3);
            localMap.put(2,2);
            localMap.put(3,1);
            localMap.put(4,1);
            localMap.put(5,0);
        }
        units.put(MatchFeature.Income, localMap);

        // second income
        localMap = new HashMap<>();
        if (secondIncomePerWeek > 0.01) {
            localMap.put(0,1);
            localMap.put(1,0);
            localMap.put(2,0);
            localMap.put(3,0);
            localMap.put(4,0);
            localMap.put(5,0);
        } else {
            localMap.put(0,0);
            localMap.put(1,0);
            localMap.put(2,0);
            localMap.put(3,0);
            localMap.put(4,0);
            localMap.put(5,0);
        }
        units.put(MatchFeature.DualIncome, localMap);

        // childcare costs
        localMap = new HashMap<>();
        if (childcareCostPerWeek > 0.01) {
            localMap.put(0,1);
            localMap.put(1,0);
            localMap.put(2,0);
            localMap.put(3,0);
            localMap.put(4,0);
            localMap.put(5,0);
        } else {
            localMap.put(0,0);
            localMap.put(1,0);
            localMap.put(2,0);
            localMap.put(3,0);
            localMap.put(4,0);
            localMap.put(5,0);
        }
        units.put(MatchFeature.Childcare, localMap);

        // FI adaptation (2026-12-15, tiinasav): age of the youngest child (Parameters.DONOR_MATCH_CHILD_AGE_0_1).
        // Category 1 = youngest child aged 0 (parental leave), 2 = youngest child aged 1-2 (home care allowance), 0 = youngest
        // child aged 3 or older, or no children, in regimes 0-4.
        // Regime 5 ignores the feature, so the last fallback pool stays as large as before. As with the children
        // feature, the category is 0 from state pension age on. With the switch off the category is always 0 and the
        // keys are unchanged.
        int childAge01 = 0;
        if (Parameters.DONOR_MATCH_CHILD_AGE_0_1 && age < spa) {
            childAge01 = (numberChildrenAged0 > 0) ? 1 : ((numberChildrenAged1To2 > 0) ? 2 : 0);
        }
        localMap = new HashMap<>();
        localMap.put(0,childAge01);
        localMap.put(1,childAge01);
        localMap.put(2,childAge01);
        localMap.put(3,childAge01);
        localMap.put(4,childAge01);
        localMap.put(5,0);
        units.put(MatchFeature.ChildAge01, localMap);

        //------------------------------------------------------
        // compile results
        //------------------------------------------------------
        for (int ii=0; ii<Parameters.TAXDB_REGIMES; ii++) {
            int index=0;
            for (MatchFeature feature : MatchFeature.values()) {
                if (units.containsKey(feature)) {

                    Integer aa = units.get(feature).get(ii);
                    Integer bb = taxdbCounter.get(feature).get(ii);
                    if (aa==null || bb==null)
                        throw new RuntimeException("problem evaluating key function");
                    index += units.get(feature).get(ii) * taxdbCounter.get(feature).get(ii);
                }
            }
            result[ii] = index;
        }

        // return
        return result;
    }

    public int getMatchFeatureIndex(MatchFeature feature, int taxDBRegime, int keyValue) {

        Map<MatchFeature, Map<Integer, Integer>> taxdbCounter = getTaxdbCounter();
        int keyLocal = keyValue;
        for (int ii = MatchFeature.values().length-1; ii>=0; ii--) {

            MatchFeature featureHere = MatchFeature.values()[ii];
            try {
                int size = taxdbCounter.get(featureHere).get(taxDBRegime);
                int index = keyLocal / size;
                if (feature.equals(featureHere))
                    return index;
                else
                    keyLocal -= index * size;
            } catch (Exception e) {
                System.out.println("Issue retrieving feature" + featureHere + "for regime " + taxDBRegime);
                e.printStackTrace();
            }
        }
        throw new RuntimeException("failed to identify match feature for indexing");
    }


    /**
     * METHOD TO INDICATE IF TAX UNIT IS MEMBER OF 'LOW INCOME' CATEGORY FOR DATABASE MATCHING
     */
    public boolean[] isLowIncome(Integer[] keys) {

        boolean[] lowIncome = new boolean[Parameters.TAXDB_REGIMES];
        for (int regime=0; regime<Parameters.TAXDB_REGIMES; regime++) {

            int index = getMatchFeatureIndex(MatchFeature.Income, regime, keys[regime]);
            lowIncome[regime] = (regime <= 1 && index == 1) || (regime > 1 && index == 0);
        }
        return lowIncome;
    }


    /**
     * WORKER METHOD TO CALL OR INITIALISE THE COUNTER MAPPING FOR DONOR KEYS
     * @return taxdbCounter populated as implied by current matching function
     */
    public Map<MatchFeature, Map<Integer, Integer>> getTaxdbCounter() {

        Map<MatchFeature, Map<Integer, Integer>> taxdbCounter = Parameters.getTaxdbCounter();
        if (taxdbCounter.isEmpty()) {

            // initialise working variables
            Map<Integer,Integer> mapLocal;
            int[] ptsLocal;

            // initialise starting values
            ptsLocal = new int[Parameters.TAXDB_REGIMES];
            Arrays.fill(ptsLocal, 1);
            mapLocal = new HashMap<>();
            for ( int ii=0; ii<Parameters.TAXDB_REGIMES; ii++) {
                mapLocal.put(ii,1);
            }

            // age
            mapLocal = updateMap(mapLocal, ptsLocal);
            taxdbCounter.put(MatchFeature.Age,mapLocal);
            ptsLocal = new int[]{3,3,3,2,2,1}; // this defines the number of age alternatives considered for each donor key set

            // number of adults
            mapLocal = updateMap(mapLocal, ptsLocal);
            taxdbCounter.put(MatchFeature.Adults,mapLocal);
            ptsLocal = new int[]{2,2,2,2,2,1};

            // number of children
            mapLocal = updateMap(mapLocal, ptsLocal);
            taxdbCounter.put(MatchFeature.Children,mapLocal);
            ptsLocal = new int[]{18,18,18,9,4,4};

            // employment status
            mapLocal = updateMap(mapLocal, ptsLocal);
            taxdbCounter.put(MatchFeature.Employment,mapLocal);
            ptsLocal = new int[]{5,5,5,3,1,1};

            // disability status
            mapLocal = updateMap(mapLocal, ptsLocal);
            taxdbCounter.put(MatchFeature.Disability,mapLocal);
            ptsLocal = new int[]{2,2,1,1,1,1};

            // care provision
            mapLocal = updateMap(mapLocal, ptsLocal);
            taxdbCounter.put(MatchFeature.CareProvision,mapLocal);
            ptsLocal = new int[]{2,2,2,1,1,1};

            // original income
            mapLocal = updateMap(mapLocal, ptsLocal);
            taxdbCounter.put(MatchFeature.Income,mapLocal);
            ptsLocal = new int[]{4,4,3,2,2,1};

            // dual income
            mapLocal = updateMap(mapLocal, ptsLocal);
            taxdbCounter.put(MatchFeature.DualIncome,mapLocal);
            ptsLocal = new int[]{2,1,1,1,1,1};

            // childcare
            mapLocal = updateMap(mapLocal, ptsLocal);
            taxdbCounter.put(MatchFeature.Childcare,mapLocal);
            ptsLocal = new int[]{2,1,1,1,1,1};

            // FI adaptation (2026-12-15, tiinasav): age of the youngest child (0, 1-2, 3 or older or none). Three categories in
            // regimes 0-4 when Parameters.DONOR_MATCH_CHILD_AGE_0_1 is true, otherwise one category, which leaves the
            // keys as they were
            mapLocal = updateMap(mapLocal, ptsLocal);
            taxdbCounter.put(MatchFeature.ChildAge01,mapLocal);
            ptsLocal = (Parameters.DONOR_MATCH_CHILD_AGE_0_1) ? new int[]{3,3,3,3,3,1} : new int[]{1,1,1,1,1,1};

            // total size
            mapLocal = updateMap(mapLocal, ptsLocal);
            taxdbCounter.put(MatchFeature.Final,mapLocal);

            Parameters.setTaxdbCounter(taxdbCounter);
        }

        // FI adaptation (2026-12-07, tiinasav): the counter is built once and cached in Parameters. Stop if it was built
        // with another value of DONOR_MATCH_CHILD_AGE_0_1 than the current one (e.g. before parameters.xlsx was read)
        int childAge01Categories = taxdbCounter.get(MatchFeature.Final).get(0) / taxdbCounter.get(MatchFeature.ChildAge01).get(0);
        if (childAge01Categories != ((Parameters.DONOR_MATCH_CHILD_AGE_0_1) ? 3 : 1))
            throw new RuntimeException("donor key counter does not match DONOR_MATCH_CHILD_AGE_0_1 = " + Parameters.DONOR_MATCH_CHILD_AGE_0_1);

        return taxdbCounter;
    }

    /**
     * WORKER METHOD TO INCREMENT THE STEP EVALUATION FOR taxdbCounter
     * @param mapPrev the immediately preceding step
     * @param ptsPrev the immediately preceding points to increment step to current state
     * @return the updated step evaluation
     */
    private Map<Integer, Integer> updateMap(Map<Integer,Integer> mapPrev, int[] ptsPrev) {

        Map<Integer, Integer> mapHere = new HashMap<>();
        for ( int ii=0; ii<Parameters.TAXDB_REGIMES; ii++) {
            int val = mapPrev.get(ii) * ptsPrev[ii];
            mapHere.put(ii,val);
        }
        return mapHere;
    }
}
