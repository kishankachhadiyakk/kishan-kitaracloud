public with sharing class OpportunityUpdateController {
    @AuraEnabled
    public static void updateOpportunity(Id recordId, String acvValue, String welcomeEmail) {
        try {
            Opportunity opp = [SELECT Id, Account.Potential_ACV_Of_Account__c, Welcome_Email_Contact__c 
                               FROM Opportunity WHERE Id = :recordId LIMIT 1];

            if (opp != null) {
                if (opp.Account != null) {
                    opp.Account.Potential_ACV_Of_Account__c = Decimal.valueOf(acvValue);
                }
                opp.Welcome_Email_Contact__c = welcomeEmail;
                update opp;
            }
        } catch (Exception e) {
            throw new AuraHandledException('Error updating Opportunity: ' + e.getMessage());
        }
    }
}