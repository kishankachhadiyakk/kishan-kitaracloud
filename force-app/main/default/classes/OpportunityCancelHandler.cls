public with sharing class OpportunityCancelHandler {
    @AuraEnabled
    public static void revertOpportunityStage(Id recordId) {
        try {
            if (recordId == null) {
                throw new AuraHandledException('Invalid Opportunity Id.');
            }

            Opportunity opp = [SELECT Id, StageName FROM Opportunity WHERE Id = :recordId LIMIT 1];

            OpportunityFieldHistory oldStageHistory = [
                SELECT OldValue, NewValue
                FROM OpportunityFieldHistory
                WHERE Field = 'StageName'
                AND OpportunityId = :recordId
                ORDER BY CreatedDate DESC
                LIMIT 1
            ];

            if (oldStageHistory != null && oldStageHistory.OldValue != null) {
                opp.StageName = String.valueOf(oldStageHistory.OldValue);
                update opp;
            }
        } catch (Exception e) {
            System.debug('Error: ' + e.getMessage());
            throw new AuraHandledException('An error occurred while reverting the opportunity stage.');
        }
    }
}