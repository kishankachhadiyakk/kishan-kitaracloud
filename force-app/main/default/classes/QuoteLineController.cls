public with sharing class QuoteLineController {

    @AuraEnabled(cacheable=true)
    public static List<SBQQ__QuoteLine__c> getQuoteLines(Id quoteId) {
        return [
            SELECT 
                Id,
                Name,
                SBQQ__Quote__c,
            	SBQQ__Quote__r.Name,
                SBQQ__Product__r.Name,
                SBQQ__Quantity__c,
                SBQQ__StartDate__c,
                SBQQ__EndDate__c,
                SBQQ__EffectiveSubscriptionTerm__c,
                Locations__c,
                Locations__r.Name,
                Account__c,
                Duration_New__c,
                Duration__c,
                AP_Density__c,
                Building_Name__c,
                Sqft_per_floor__c,
                Number_of_Floors__c,
                No_of_Closets_per_Floor__c,
                TCV_Price__c,
                ACV_Price__c,
                NSB_Model__c,
                Service_Type__c,
                Building_Type__c,
                SQFT_AP_for_Building__c,
                Wireless_AP_Tunnels__c,
                Wired_Ports__c,
                AP_Indoor_Count__c,
                AP_Indoor6E_Count__c,
                AP_Outdoor_Count__c,
                Headend_Count__c,
                Sensor_Count__c,
                AS_NSW_200__c,
                AS_NSW_250__c,
                AS_NSW_1000__c,
                SBQQ__AdditionalDiscount__c,
                SBQQ__Quote__r.SBQQ__Account__r.Name,
                CreatedDate,
                LastModifiedDate
            FROM SBQQ__QuoteLine__c
            WHERE SBQQ__Quote__c = :quoteId
              AND SBQQ__ProductFamily__c = 'Nile Access Service'
            ORDER BY Locations__r.Name, CreatedDate DESC
        ];
    }

    @AuraEnabled(cacheable=true)
    public static String getUserProfileName() {
        return [SELECT Name FROM Profile WHERE Id = :UserInfo.getProfileId() LIMIT 1].Name;
    }
}