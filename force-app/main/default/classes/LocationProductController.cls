public with sharing class LocationProductController {
    
    @AuraEnabled(cacheable=true)
    public static List<SBQQ__QuoteLine__c> getQuoteLineItems(Id opportunityId) {
        List<Id> quoteIds = new List<Id>();
        for (SBQQ__Quote__c q : [SELECT Id FROM SBQQ__Quote__c WHERE SBQQ__Opportunity2__c = :opportunityId AND SBQQ__Primary__c = true]) {
            quoteIds.add(q.Id);
        }
        
        if (quoteIds.isEmpty()) {
            return new List<SBQQ__QuoteLine__c>();
        }
        
        return [
            SELECT Id, SBQQ__Quote__c, SBQQ__Product__c, SBQQ__ProductName__c, SBQQ__Quantity__c, Locations__c,Location_Name__c,SBQQ__ProductCode__c
            FROM SBQQ__QuoteLine__c
            WHERE SBQQ__Quote__c IN :quoteIds
            ORDER BY Locations__c, SBQQ__ProductName__c
        ];
    }
}