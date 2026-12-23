package simpaths.model.enums;

public enum Country {

    EL("Greece", 7, "drgn1"),
    IT("Italy", 9, "drgn1"),
    HU("Hungary", 17, "drgn1"),
    PL("Poland", 18, "drgn1"),
    FI("Finland", 4, "drgn2");
	
	//EUROMOD country codes for all EU countries
//	Country	dct
//	AT	1
//	BE	2
//	DK	3
//	FI	4
//	FR	5
//	DE	6
//	EL	7
//	IE	8
//	IT	9
//	LU	10
//	NL	11
//	PT	12
//	ES	13
//	SE	14
//	UK	15
//	EE	16
//	HU	17
//	PL	18
//	SI	19
//	BG	20
//	CZ	21
//	CY	22
//	LV	23
//	LT	24
//	MT	25
//	RO	26
//	SK	27

	
	private final String countryName;
	private final int euromodCountryCode;		//The number that EUROMOD uses to represent a country (the variable 'dct')
	// Region is read from the EUROMOD NUTS-level column (NUTS1 or NUTS2) that carries this country's Region
	// values: drgn1 (NUTS1) for other currently implemented countries, drgn2 (NUTS2) for Finland.
	private final String regionVariableName;
	
	private Country(String countryName, int euromodCountryCode, String regionVariableName)
    {
        this.countryName = countryName;
        this.euromodCountryCode = euromodCountryCode;
        this.regionVariableName = regionVariableName;
    }

    public String getRegionVariableName()
    {
        return regionVariableName;
    }

    public String getCountryName()
    {
        return countryName;
    }
    
    public static Country getCountryFromNameString(String country) {
    	for(Country c: Country.values()) {
    		if(country.equals(c.getCountryName())) {
    			return c;
    		}
    	}
    	throw new IllegalArgumentException("ERROR - no such country name!");
    }
    
    /**
     * @return the number representing the EUROMOD variable dct, the country variable in EUROMOD
     */
    public int getEuromodCountryCode() {
    	return euromodCountryCode;
    }
    
}
