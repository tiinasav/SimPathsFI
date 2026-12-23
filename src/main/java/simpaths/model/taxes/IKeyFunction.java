package simpaths.model.taxes;

import simpaths.model.enums.Gender;

import java.util.Map;

public interface IKeyFunction {
    Integer[] evaluateKeys(int simYear, int priceYear, int age, Gender dgn, int numberMembersOver17, int numberChildrenUnder5, int numberChildren5To9,
                           int numberChildren10To17, double hoursWorkedPerWeekMan, double hoursWorkedPerWeekWoman, int dlltsdMan, int dlltsdWoman,
                           int careProvision, double originalIncomePerWeek, double secondIncomePerWeek, double childcareCostPerWeek,
                           int numberChildrenAged0, int numberChildrenAged1To2);   // FI adaptation (2026-12-15, tiinasav): children aged 0 and 1-2 added
    int getMatchFeatureIndex(MatchFeature feature, int taxDBRegime, int keyValue);
    boolean[] isLowIncome(Integer[] keys);
    Map<MatchFeature, Map<Integer, Integer>> getTaxdbCounter();
}
