public with sharing class ContractUtil {

    @AuraEnabled(cacheable=true)
    public static List<Contract> getAmendedContractsForAccount(Id accountId) {
        return [
            SELECT Id, ContractNumber
            FROM Contract
            WHERE AccountId = :accountId
              AND Amendment_Complete__c = true
              AND EndDate_Updated_After_Amendment__c = false
            WITH SECURITY_ENFORCED
        ];
    }

    @AuraEnabled(cacheable=true)
    public static List<Contract> getAmendedContractsForOpportunity(Id opportunityId) {
        // Opportunity → Order(s) → Contract(s)
        // Collect all Order Ids linked to this Opportunity
        Set<Id> orderIds = new Set<Id>();
        for (Order ord : [
            SELECT Id
            FROM Order
            WHERE OpportunityId = :opportunityId
            WITH SECURITY_ENFORCED
        ]) {
            orderIds.add(ord.Id);
        }

        if (orderIds.isEmpty()) return new List<Contract>();

        // Return all amended contracts linked to those orders directly
        return [
            SELECT Id, ContractNumber
            FROM Contract
            WHERE SBQQ__Order__c IN :orderIds
              AND Amendment_Complete__c = true
              AND EndDate_Updated_After_Amendment__c = false
            WITH SECURITY_ENFORCED
        ];
    }
}