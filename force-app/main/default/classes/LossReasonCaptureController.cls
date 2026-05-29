/**

@name LossReasonCaptureController
@description This Apex class is used to manage Opportunity Loss Reason details when stage is changed to Closed Lost
*/
public with sharing class LossReasonCaptureController {
/**

@description Checks if the Opportunity's current stage is "Closed Lost"
@param recordId The Id of the Opportunity record
@return Boolean True if the stage is "Closed Lost", false otherwise
*/
@AuraEnabled(cacheable=false)
public static Boolean checkIfClosedLostStage(Id recordId) {
    try {
        if (recordId == null) {
            return false;
        }

        Opportunity opp = [
            SELECT Id, StageName, Loss_Reason__c, Loss_Reason_More_Details__c
            FROM Opportunity
            WHERE Id = :recordId
            LIMIT 1
        ];

        if (opp.StageName != 'Closed Lost') {
            return false;
        }

        // Fetch the StageName history entries
        List<OpportunityFieldHistory> historyList = [
            SELECT Field, OldValue, NewValue, CreatedDate
            FROM OpportunityFieldHistory
            WHERE OpportunityId = :recordId
              AND Field = 'StageName'
            ORDER BY CreatedDate DESC
        ];

        // Cutoff date for popup logic
        Date cutoffDate = Date.newInstance(2025, 5, 29);
        Date closedLostChangeDate = null;

        // Find the most recent change to Closed Lost
        for (OpportunityFieldHistory hist : historyList) {
            if (String.valueOf(hist.NewValue) == 'Closed Lost') {
                closedLostChangeDate = hist.CreatedDate.date();
                break;
            }
        }

        // If no Closed Lost history found or before cutoff, skip
        if (closedLostChangeDate == null || closedLostChangeDate < cutoffDate) {
            return false;
        }

        Boolean isExcludedReason = opp.Loss_Reason__c == 'Duplicate Opportunity' || 
                                   opp.Loss_Reason__c == 'Inherited From Previous AE - No Notes';
        Boolean hasDetails = !String.isBlank(opp.Loss_Reason_More_Details__c);

        Boolean shouldPopup = !isExcludedReason && !hasDetails;

        System.debug('closedLostChangeDate: ' + closedLostChangeDate);
        System.debug('shouldPopup: ' + shouldPopup);

        return shouldPopup;

    } catch (Exception e) {
        System.debug('Error in checkIfClosedLostStage: ' + e.getMessage());
        NileException.logException(e);
        return false;
    }
}



/**

@description Updates the Loss Reason More Details field on an Opportunity
@param opportunityId The Id of the Opportunity record
@param lossReasonDetails The text to update the Loss Reason More Details field with
@return Boolean True if update was successful, false otherwise
*/
@AuraEnabled
public static Boolean updateLossReasonDetails(Id opportunityId, String lossReasonDetails) {
 Opportunity opp = [SELECT Id, StageName, Loss_Reason_More_Details__c 
                   FROM Opportunity 
                   WHERE Id = :opportunityId 
                   LIMIT 1];
 
 // Update Loss Reason More Details field
 opp.Loss_Reason_More_Details__c = lossReasonDetails;
 
 update opp;
 System.debug('Opportunity updated with loss reason details: ' + lossReasonDetails);
 
 return true;

}

/**

@description Reverts the Opportunity stage to its previous value
@param opportunityId The Id of the Opportunity record
@return void

@AuraEnabled
public static void revertOpportunityStage(Id opportunityId) {
try {
if (opportunityId == null) {
throw new AuraHandledException('Invalid Opportunity Id.');
}
 Opportunity opp = [SELECT Id, StageName 
                   FROM Opportunity 
                   WHERE Id = :opportunityId 
                   LIMIT 1];
 
 // Query the opportunity field history to get the previous stage value
 List<OpportunityFieldHistory> stageHistory = [
     SELECT OldValue, NewValue
     FROM OpportunityFieldHistory
     WHERE Field = 'StageName'
     AND OpportunityId = :opportunityId
     ORDER BY CreatedDate DESC
     LIMIT 1
 ];
 
 if (!stageHistory.isEmpty() && stageHistory[0].OldValue != null) {
     opp.StageName = String.valueOf(stageHistory[0].OldValue);
     update opp;
     System.debug('Opportunity stage reverted to: ' + opp.StageName);
 } else {
     System.debug('No previous stage found, unable to revert.');
     throw new AuraHandledException('No previous stage found, unable to revert.');
 }
} catch (Exception e) {
System.debug('Error reverting opportunity stage: ' + e.getMessage());
throw new AuraHandledException('An error occurred while reverting the opportunity stage: ' + e.getMessage());
}
}*/
}