/**@@
#APEX CLASS NAME  : detectAutoLaunchController
#DESCRIPTION      : This Apex class used to Check Opportunity's Welcome Email and Potencial ACV is Null
@@**/
public with sharing class detectAutoLaunchController {
    /**@@
        #Method Name   : getAcvOrWelEmailIsNull
        #DESCRIPTION   : This method is used to Check Opportunity's Welcome Email and Potencial ACV is Null
        #Paramaters    : OpportunityId (Id)
        #Return Type   : boolean
    @@**/
    @AuraEnabled(cacheable=false)
    public static boolean getAcvOrWelEmailIsNull(Id recordId) {
        if (recordId == null) {
            return false;
        }
        try {
            List<Opportunity> opps = [SELECT Id, Account.Potential_ACV_Of_Account__c, Welcome_Email_Contact__c,CreatedDate 
                                      FROM Opportunity 
                                      WHERE Id = :recordId 
                                      LIMIT 1];
            if (!opps.isEmpty()) {
                Opportunity opp = opps[0];
                boolean acvIsNull = opp.Account == null || opp.Account.Potential_ACV_Of_Account__c == null;
                boolean welcomeEmailIsNull = opp.Welcome_Email_Contact__c == null;
                
                Date thresholdDate = Date.newInstance(2024, 3, 1);
                
                // Extract only the Date part of CreatedDate
                Date createdDateOnly = opp.CreatedDate.date();
                
                // Check if CreatedDate is after or on the threshold date (March 1, 2025)
                boolean createdDateIsAfterThreshold = createdDateOnly >= thresholdDate;
                
                
                boolean result = (acvIsNull || welcomeEmailIsNull) && createdDateIsAfterThreshold;
                return result;
            } else {
                return false;
            }
        } catch (Exception e) {NileException.logException(e);return false;
                              }//End of catch
    }//End of Method
    
    /**@@
        #Method Name   : checkOpportunityStage
        #DESCRIPTION   : This method is used to Check Opportunity Stage
        #Paramaters    : OpportunityId (Id)
        #Return Type   : boolean
    @@**/
    @AuraEnabled(cacheable=false)
    public static boolean checkOpportunityStage(Id recordId) {
        try{
            List<Opportunity> opps = [SELECT Id, StageName FROM Opportunity  WHERE Id = :recordId  LIMIT 1];
            if(!opps.isEmpty() && (opps[0].StageName == 'Proposing'|| opps[0].StageName == 'Finalize')) {
                return true;
            } else {
                return false;
            }
        } catch (Exception e) {NileException.logException(e);return false;
        }//End of catch
    }
    
    @AuraEnabled
    public static void revertOpportunityStage(Id opportunityId) {
        try {
            if (opportunityId == null) {
                throw new AuraHandledException('Invalid Opportunity Id.');
            }

            Opportunity opp = [SELECT Id, StageName FROM Opportunity WHERE Id = :opportunityId LIMIT 1];

            OpportunityFieldHistory oldStageHistory = [
                SELECT OldValue, NewValue
                FROM OpportunityFieldHistory
                WHERE Field = 'StageName'
                AND OpportunityId = :opportunityId
                ORDER BY CreatedDate DESC
                LIMIT 1
            ];

            if (oldStageHistory != null && oldStageHistory.OldValue != null) {
                opp.StageName = String.valueOf(oldStageHistory.OldValue);
                update opp;
                System.debug('Opportunity updated to: ' + opp.StageName);
            }
        } catch (Exception e) {
            System.debug('Error: ' + e.getMessage());
            throw new AuraHandledException('An error occurred while reverting the opportunity stage.');
        }
    }
}