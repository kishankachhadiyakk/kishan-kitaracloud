/**@@
#APEX CLASS NAME  : NileCustomerOrderFormController
#DESCRIPTION      : VF Standard Controller extension for Channel Customer Order Form PDF generation
@@**/
public without sharing class NileCustomerOrderFormController {
    public SBQQ__Quote__c quote                          { get; set; }
    //public List<Child_Quote_Line__c> childQuoteLines      { get; set; }
    public List<ChildQuoteLineWrapper> childQuoteLines { get; set; }
    public List<Location_Child_Quote_Line__c> locationChildLines   { get; set; }
    public Boolean showDraftBackground                   { get; private set; }
    public List<LocationGroup> locationGroups { get; set; }
    
    public NileCustomerOrderFormController(ApexPages.StandardController stdController) {
        String quoteId = stdController.getId();
        loadData(quoteId);
        showDraftBackground = (quote.ApprovalStatus__c != 'Approved');
    }
    
    // ---------------------------------------------------------------
    // Data loader
    // ---------------------------------------------------------------
    private void loadData(String quoteId) {
        
        quote = [
            SELECT  Id,
            Name,
            SBQQ__BillingStreet__c,
            SBQQ__BillingCity__c,
            SBQQ__BillingState__c,
            SBQQ__BillingPostalCode__c,
            SBQQ__BillingCountry__c,
            // Sales rep
            SBQQ__SalesRep__r.Name,
            SBQQ__SalesRep__r.Email,
            SBQQ__SalesRep__r.Phone,
            // Dates
            SBQQ__ExpirationDate__c,
            SBQQ__StartDate__c,
            SBQQ__EndDate__c,
            // Billing / shipping
            SBQQ__BillingName__c,
            Billing_Address_PdF__c,
            SBQQ__ShippingName__c,
            Shipping_Address_PdF__c,
            // Contacts
            SBQQ__PrimaryContact__r.Name,
            SBQQ__PrimaryContact__r.Email,
            SBQQ__PrimaryContact__r.Phone,
            Main_Contact__r.Name,
            Main_Contact__r.Email,
            Main_Contact__r.Phone,
            Partner_Contact__r.Name,
            Partner_Contact__r.Email,
            Partner_Contact__r.Phone,
            // Subscription terms
            Payment_Methods__c,
            SBQQ__PaymentTerms__c,
            PO_Number__c,
            SBQQ__BillingFrequency__c,
            SBQQ__RenewalTerm__c,
            SBQQ__SubscriptionTerm__c,
            // Totals
            Total_Recurring__c,
            Total_One_Time__c,
            Total_Contract__c,
            Shipping_Cost__c,
            Total_Payments__c,
            // Partner / approval
            ApprovalStatus__c,
            Partner_Name_Formula__c,
            Signer__r.Name,
            Signer__r.Title,
            SBQQ__Opportunity2__r.Name,
            SBQQ__Opportunity2__r.Partner_Account__c,
            SBQQ__Account__c,
            SBQQ__Account__r.Name,
            Total_ACV__c,First_Payment__c,
            Override_Pricing_Calculator__c,
            NWA1000__c, NWA1100__c, NWA1050__c,
            NSW100__c,  NSW200__c,  NSW250__c,
            NSW1000__c, NSW1500__c,
            NHE1000__c, NHE2000__c,
            NSE1000__c
            FROM    SBQQ__Quote__c
            WHERE   Id = :quoteId
            LIMIT   1
        ];
        
        // Summary-of-services lines  (Child_Quote_Lines__r relationship)
        List<Child_Quote_Line__c> rawLines = [
            SELECT  Id,
            Description__c,
            Quantity__c,
            Duration__c,
            Duration_New__c,
            Start_Date__c,
            End_Date__c,
            Recurrence__c,
            Recurrent1__c,
            Net_Fees_2_Decimal_Places__c,
            Quote_Line__c,
            Quote_Line__r.ACV_Price__c,
            Quote_Line__r.TCV_Price__c,
            Recurrence_New__c
            FROM Child_Quote_Line__c
            WHERE Quote__c = :quoteId AND Product_Family__c != 'Shipping'
            ORDER BY Createddate ASC
        ];
        
        childQuoteLines = new List<ChildQuoteLineWrapper>();
        
        for (Child_Quote_Line__c line : rawLines) {
            childQuoteLines.add(
                new ChildQuoteLineWrapper(line)
            );
        }
        
        // Location detail lines  (Location_Child_Quote_Lines__r relationship)
        locationChildLines = [
            SELECT  Id,
            Name,
            Location__c,
            Location_Address__c,
            Location__r.Address__Street__s,
            Location__r.Address__City__s,
            Location__r.Address__StateCode__s,
            Location__r.Address__PostalCode__s,
            Location__r.Address__CountryCode__s,
            Description__c,
            Quantity__c,
            Sq_ft_per_Floor__c,
            Start_Date__c,
            End_Date__c,
            Quote_Line__c,
            Location__r.Building_Type__c,
            Location__r.Sq_ft_per_Floor__c,
            Location__r.Number_of_Floors__c,
            Location__r.Number_of_Closets_per_floor__c,
            Location__r.Wired_ports_per_floor__c
            FROM    Location_Child_Quote_Line__c
            WHERE   Quote__c = :quoteId AND Quote_Line__r.SBQQ__ProductFamily__c = 'Nile Access Service'
            ORDER BY Location__c, Sort_Order__c ASC NULLS LAST 
        ];
        
        Set<Id> parentQLIds = new Set<Id>();
        
        for(Location_Child_Quote_Line__c loc : locationChildLines){
            
            if(loc.Quote_Line__c != null){
                parentQLIds.add(loc.Quote_Line__c);
            }
        }
        
        Map<Id, List<SBQQ__QuoteLine__c>> childQLMap =
            new Map<Id, List<SBQQ__QuoteLine__c>>();
        
        for(SBQQ__QuoteLine__c ql : [
            
            SELECT  Id,
            SBQQ__RequiredBy__c,
            SBQQ__ProductCode__c,
            SBQQ__Quantity__c
            
            FROM SBQQ__QuoteLine__c
            
            WHERE SBQQ__RequiredBy__c IN :parentQLIds
        ]){
            
            if(!childQLMap.containsKey(ql.SBQQ__RequiredBy__c)){
                
                childQLMap.put(
                    ql.SBQQ__RequiredBy__c,
                    new List<SBQQ__QuoteLine__c>()
                );
            }
            
            childQLMap
                .get(ql.SBQQ__RequiredBy__c)
                .add(ql);
        }
        
        Map<Id, LocationGroup> mapGroup = new Map<Id, LocationGroup>();
        
        for (Location_Child_Quote_Line__c loc : locationChildLines) {
            
            Id key = loc.Location__c;
            
            if (!mapGroup.containsKey(key)) {
                mapGroup.put(key, new LocationGroup(loc.Location_Address__c));
            }
            
            LocationGroup grp = mapGroup.get(key);
            
            Boolean isFirst = grp.rows.isEmpty();
            
            grp.rows.add(new LocationRowWrapper(loc, isFirst, childQLMap.get(loc.Quote_Line__c)));
        }
        
        // ✅ Reorder: within each group, move BOM row to last position
        for (LocationGroup grp : mapGroup.values()) {
            
            LocationRowWrapper bomRow = null;
            List<LocationRowWrapper> nonBomRows = new List<LocationRowWrapper>();
            
            for (LocationRowWrapper wrapItem : grp.rows) {
                if (!wrapItem.customBomLines.isEmpty()) {
                    bomRow = wrapItem;
                } else {
                    nonBomRows.add(wrapItem);
                }
            }
            
            // Rebuild rows: non-BOM first, BOM last
            grp.rows = nonBomRows;
            if (bomRow != null) {
                grp.rows.add(bomRow);
            }
            
            // ✅ Re-apply isFirst flags after reorder
            for (Integer i = 0; i < grp.rows.size(); i++) {
                grp.rows[i].isFirst = (i == 0);
            }
            
            grp.rowSpan = grp.rows.size();
        }
        
        locationGroups = new List<LocationGroup>();
        for (LocationGroup grp : mapGroup.values()) {
            locationGroups.add(grp);
        }
    }
    
    // ---------------------------------------------------------------
    // Helpers used in the VF page
    // ---------------------------------------------------------------
    public String getFileName() {
        return 'Nile_Customer_Order_Form_'
            + quote.Name.replaceAll('[^a-zA-Z0-9]', '_')
            + '.pdf';
    }
    
    public String logoUrl {
        get {
            return URL.getOrgDomainUrl().toExternalForm() + '/resource/Nile_Logo_New';
        }
    }
    
    public String logoBase64 {
        get {
            Blob b = [
                SELECT Body
                FROM   StaticResource
                WHERE  Name = 'Nile_Logo_New'
                LIMIT  1
            ].Body;
            return EncodingUtil.base64Encode(b);
        }
    }
    
    public Boolean getHasMultipleLocations() {
        Set<Id> locationIds = new Set<Id>();
        
        for (Location_Child_Quote_Line__c loc : locationChildLines) {
            if (loc.Location__c != null) {
                locationIds.add(loc.Location__c);
            }
        }
        
        return locationIds.size() > 1;
    }
    
    public String getFirstLocationAddress() {
        if (locationChildLines == null || locationChildLines.isEmpty()) return '';
        
        Location_Child_Quote_Line__c first = locationChildLines[0];
        
        List<String> lines = new List<String>();
        
        String street  = first.Location__r.Address__Street__s;
        String city    = first.Location__r.Address__City__s;
        String state   = first.Location__r.Address__StateCode__s;
        String postal  = first.Location__r.Address__PostalCode__s;
        String country = first.Location__r.Address__CountryCode__s;
        
        // Street
        if (!String.isBlank(street)) {
            lines.add(street);
        }
        
        // City, State Postal
        String cityStatePostal = '';
        if (!String.isBlank(city)) {
            cityStatePostal += city;
        }
        if (!String.isBlank(state)) {
            cityStatePostal +=
                (cityStatePostal != '' ? ', ' : '')
                + getFullStateName(state);
        }
        if (!String.isBlank(postal)) {
            cityStatePostal +=
                (cityStatePostal != '' ? ' ' : '')
                + postal;
        }
        if (!String.isBlank(cityStatePostal)) {
            lines.add(cityStatePostal);
        }
        
        // Country
        if (!String.isBlank(country)) {
            lines.add(getFullCountryName(country));
        }
        
        return String.join(lines, '<br/>');
    }
    
    
    public String getFormattedBillingAddress() {
        List<String> lines = new List<String>();
        
        // Street
        if (!String.isBlank(quote.SBQQ__BillingStreet__c)) {
            lines.add(quote.SBQQ__BillingStreet__c);
        }
        
        // City, State Postal
        String cityStatePostal = '';
        if (!String.isBlank(quote.SBQQ__BillingCity__c)) {
            cityStatePostal += quote.SBQQ__BillingCity__c;
        }
        if (!String.isBlank(quote.SBQQ__BillingState__c)) {
            cityStatePostal +=
                (cityStatePostal != '' ? ', ' : '')
                + getFullStateName(quote.SBQQ__BillingState__c);
        }
        if (!String.isBlank(quote.SBQQ__BillingPostalCode__c)) {
            cityStatePostal +=
                (cityStatePostal != '' ? ' ' : '')
                + quote.SBQQ__BillingPostalCode__c;
        }
        if (!String.isBlank(cityStatePostal)) {
            lines.add(cityStatePostal);
        }
        
        // Country
        if (!String.isBlank(quote.SBQQ__BillingCountry__c)) {
            lines.add(getFullCountryName(quote.SBQQ__BillingCountry__c));
        }
        
        return String.join(lines, '<br/>');
    }
    
    // ─── Cache (loaded once per transaction) ────────────────────────────────────
    private static Map<String, String> stateAbbrToFullMap;   // 'NY' → 'New York'
    private static Set<String>         stateFullNameSet;      // 'new york', 'california' …
    private static Map<String, String> countryAbbrToFullMap; // 'US' → 'United States'
    private static Set<String>         countryFullNameSet;    // 'united states', …
    private static Map<String,String> PRODUCT_LABELS = getProductLabels();
    
    private static Map<String,String> getProductLabels() {
        
        Map<String,String> productLabels = new Map<String,String>();
        
        for (CPQ_Quote__mdt rec : [
            SELECT ProductCode__c,
            BOM_Label__c
            FROM CPQ_Quote__mdt
            WHERE IsActive__c = true
            AND Is_Used_for_BOM__c = true
        ]) {
            productLabels.put(
                rec.ProductCode__c,
                rec.BOM_Label__c
            );
        }
        
        return productLabels;
    }
    
    private static void loadStateMappings() {
        if (stateAbbrToFullMap != null) return;
        
        stateAbbrToFullMap = new Map<String, String>();
        stateFullNameSet   = new Set<String>();
        
        for (State_Map__mdt rec : [
            SELECT Input__c, Correct_Abbreviation__c
            FROM   State_Map__mdt
            WHERE  Input__c != NULL
            AND    Correct_Abbreviation__c != NULL
        ]) {
            stateAbbrToFullMap.put(rec.Correct_Abbreviation__c.toUpperCase().trim(), rec.Input__c);
            stateFullNameSet.add(rec.Input__c.toLowerCase().trim());
        }
    }
    
    private static void loadCountryMappings() {
        if (countryAbbrToFullMap != null) return;
        
        countryAbbrToFullMap = new Map<String, String>();
        countryFullNameSet   = new Set<String>();
        
        for (Country_Mapping__mdt rec : [
            SELECT Input__c, Correct_Abbreviation__c
            FROM   Country_Mapping__mdt
            WHERE  Input__c != NULL
            AND    Correct_Abbreviation__c != NULL
        ]) {
            countryAbbrToFullMap.put(rec.Correct_Abbreviation__c.toUpperCase().trim(), rec.Input__c);
            countryFullNameSet.add(rec.Input__c.toLowerCase().trim());
        }
    }
    
    public static String getFullStateName(String stateValue) {
        if (String.isBlank(stateValue)) return stateValue;
        
        loadStateMappings();
        
        String trimmed = stateValue.trim();
        
        // Already a full name → return as-is
        if (stateFullNameSet.contains(trimmed.toLowerCase())) {
            return trimmed;
        }
        
        // Abbreviation → look up full name
        String fullName = stateAbbrToFullMap.get(trimmed.toUpperCase());
        return fullName != null ? fullName : trimmed; // fallback to original
    }
    
    public static String getFullCountryName(String countryValue) {
        if (String.isBlank(countryValue)) return countryValue;
        
        loadCountryMappings();
        
        String trimmed = countryValue.trim();
        
        // Already a full name → return as-is
        if (countryFullNameSet.contains(trimmed.toLowerCase())) {
            return trimmed;
        }
        
        // Abbreviation → look up full name
        String fullName = countryAbbrToFullMap.get(trimmed.toUpperCase());
        return fullName != null ? fullName : trimmed; // fallback to original
    }
    
    // Returns today formatted as M/d/yyyy  (same pattern used in existing VF)
    public String getTodayFormatted() {
        return Datetime.now().format('MMM dd, yyyy');
    }
    
    public Boolean getHasSDAPProduct() {
        
        return [
            SELECT COUNT()
            FROM SBQQ__QuoteLine__c
            WHERE SBQQ__Quote__c = :quote.Id
            AND SBQQ__ProductCode__c = 'NSD-SDAP'
        ] > 0;
    }
    
    public class LocationGroup {
        public String address { get; set; }
        public List<LocationRowWrapper> rows { get; set; }
        public Integer rowSpan { get; set; }
        
        public LocationGroup(String addr) {
            this.address = addr;
            this.rows = new List<LocationRowWrapper>();
            this.rowSpan = 0;
        }
    }
    
    public class LocationRowWrapper {
        public Location_Child_Quote_Line__c row { get; set; }
        public Boolean isFirst { get; set; }
        public List<String> customBomLines { get; set; }
        
        // ✅ NEW
        public String formattedAddress { get; set; }
        
        public LocationRowWrapper(
            Location_Child_Quote_Line__c r,
            Boolean firstFlag,
            List<SBQQ__QuoteLine__c> childLines
        ) {
            this.row = r;
            this.isFirst = firstFlag;
            customBomLines = new List<String>();
            
            if(childLines != null){
                
                for(SBQQ__QuoteLine__c ql : childLines){
                    
                    Decimal qty = ql.SBQQ__Quantity__c;
                    
                    if(qty != null && qty > 0){
                        
                        String label =
                            PRODUCT_LABELS.get(
                                ql.SBQQ__ProductCode__c
                            );
                        
                        if(label != null){
                            
                            customBomLines.add(
                                label + '|' + String.valueOf(
                                    Integer.valueOf(qty)
                                )
                            );
                        }
                    }
                }
            }
            
            // ✅ Build formatted address
            List<String> lines = new List<String>();
            
            String street = r.Location__r.Address__Street__s;
            String city = r.Location__r.Address__City__s;
            String state = r.Location__r.Address__StateCode__s;
            String postal = r.Location__r.Address__PostalCode__s;
            String country = r.Location__r.Address__CountryCode__s;
            
            // Street
            if (!String.isBlank(street)) {
                lines.add(street);
            }
            
            // City, State Postal
            String cityStatePostal = '';
            
            if (!String.isBlank(city)) {
                cityStatePostal += city;
            }
            
            if (!String.isBlank(state)) {
                cityStatePostal +=
                    (cityStatePostal != '' ? ', ' : '')
                    + NileCustomerOrderFormController.getFullStateName(state);
            }
            
            if (!String.isBlank(postal)) {
                cityStatePostal +=
                    (cityStatePostal != '' ? ' ' : '')
                    + postal;
            }
            
            if (!String.isBlank(cityStatePostal)) {
                lines.add(cityStatePostal);
            }
            
            // Country
            if (!String.isBlank(country)) {
                lines.add(NileCustomerOrderFormController.getFullCountryName(country));
            }
            
            formattedAddress = String.join(lines, '<br/>');
        }
    }
    
    public class ChildQuoteLineWrapper {
        
        public Child_Quote_Line__c line { get; set; }
        public Date calculatedEndDate { get; set; }
        
        public ChildQuoteLineWrapper(Child_Quote_Line__c l) {
            
            this.line = l;
            
            if (l != null && l.Duration__c != 'One-Time' && l.Start_Date__c != null && l.Duration_New__c != null) {
                
                Integer months = Integer.valueOf(String.valueOf(l.Duration_New__c));
                
                this.calculatedEndDate = l.Start_Date__c.addMonths(months).addDays(-1);
                
            } else {
                
                this.calculatedEndDate = l.End_Date__c;
            }
        }
    }
}