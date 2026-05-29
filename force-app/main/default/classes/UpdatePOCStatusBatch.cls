/**@@
#APEX CLASS NAME  : UpdatePOCStatusBatch	
Test Class		  : UpdatePOCStatusBatchTest
#DESCRIPTION      : This is batch class to update PoC_Form__c in Opportunity to completed if POC End Date is today's Date.  
@@**/ 
public class UpdatePOCStatusBatch implements Database.Batchable<SObject> {
    
    public Database.QueryLocator start(Database.BatchableContext bc) {
        return Database.getQueryLocator([
            SELECT Id, POC_End_Date__c, PoC_Form__c
            FROM Opportunity
            WHERE POC_End_Date__c = :Date.today()
            AND PoC_Form__c != 'Completed' AND Type = 'POC'
        ]);
    }
    
    public void execute(Database.BatchableContext bc, List<Opportunity> scope) {
            OpportunityUtil.updatePOCStatus(scope);
    }
    
    public void finish(Database.BatchableContext bc) {
    }
}