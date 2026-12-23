package simpaths.model.taxes;

public enum MatchFeature {
    Age,
    Adults,
    Children,
    Employment,
    Disability,
    CareProvision,
    Income,
    DualIncome,
    Childcare,
    // FI adaptation (2026-12-15, tiinasav): age class of the youngest child in the benefit unit (0, 1-2, 3 or older or
    // none), used only when Parameters.DONOR_MATCH_CHILD_AGE_0_1 is true (otherwise the feature has a single category
    // and the keys are unchanged)
    ChildAge01,
    Final,
}
