public class LocationsUtil {
    
     @InvocableMethod(label='Update Quote Lines from Location' description='Updates related Quote Lines with Location field values')
    public static void updateQuoteLines(List<Id> locationIds) {
        if (locationIds == null || locationIds.isEmpty()) {
            return;
        }

        // Query Location fields
        List<Locations__c> locations = [
            SELECT Id,
                   Sq_ft_per_Floor__c,
                   Number_of_Floors__c,
                   Number_of_Closets_per_floor__c,
                   Wired_ports_per_floor__c,
                   Address__CountryCode__s
            FROM Locations__c
            WHERE Id IN :locationIds
        ];

        // Map for quick lookup
        Map<Id, Locations__c> locMap = new Map<Id, Locations__c>(locations);

        // Query related Quote Lines
        List<SBQQ__QuoteLine__c> quoteLines = [
            SELECT Id,
                   Locations__c,
                   Sqft_per_floor__c,
                   No_of_Closets_per_Floor__c,
                   Number_of_Floors__c,
                   Wired_Ports__c,
                   SQFT_AP_for_Building__c
            FROM SBQQ__QuoteLine__c
            WHERE Locations__c IN :locationIds
        ];

        // Prepare for update
        List<SBQQ__QuoteLine__c> linesToUpdate = new List<SBQQ__QuoteLine__c>();

        for (SBQQ__QuoteLine__c ql : quoteLines) {
            Locations__c loc = locMap.get(ql.Locations__c);
            if (loc != null) {
                ql.Sqft_per_floor__c = loc.Sq_ft_per_Floor__c;
                ql.Number_of_Floors__c = loc.Number_of_Floors__c;
                ql.No_of_Closets_per_Floor__c = loc.Number_of_Closets_per_floor__c;
                ql.Wired_Ports__c = loc.Wired_ports_per_floor__c;
                ql.SQFT_AP_for_Building__c = loc.Sq_ft_per_Floor__c * loc.Number_of_Floors__c; 
                linesToUpdate.add(ql);
            }
        }

        if (!linesToUpdate.isEmpty()) {
            update linesToUpdate;
        }
    }

}