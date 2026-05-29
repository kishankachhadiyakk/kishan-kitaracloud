/**@@
#APEX CLASS NAME  : OpportunityPOCRequestEmailInvoker
#DESCRIPTION      : This Apex Class used call OpportunityUtils class method
@@**/ 
public with sharing class OpportunityPOCRequestEmailInvoker {
	@InvocableMethod(label='Send POC Request Emails' description='Send emails for POC opportunities')
    public static void sendEmails(List<Id> oppIds) {
        try{
            if (oppIds == null || oppIds.isEmpty()){
                return;
            } 
            
            List<Opportunity> opps = [
                SELECT Id, Name, Type, OwnerId, AccountId, SA__c
                FROM Opportunity
                WHERE Id IN :oppIds
            ];
            system.debug(opps+'opps===');
            if (!opps.isEmpty()){
                OpportunityUtil.sendPOCRequestEmails(opps);
            } 
            
        } catch(exception ex){ NileException.logException(ex, oppIds[0]);
        }
    }
}