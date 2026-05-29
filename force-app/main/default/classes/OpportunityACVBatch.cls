/**
 * @@
 * #APEX CLASS NAME       : OpportunityACVBatch
 * #DESCRIPTION           : Batch Apex class to recalculate and update Stored ACV values on Opportunity records. Executes in bulk using Database.Batchable
 *                          and delegates business logic to OpportunityUtil.
 * #Created By            : Rahul Gelani
 * #Created Date          :
 * @@
 */
public class OpportunityACVBatch implements Database.Batchable<SObject>, Database.Stateful {

    public Database.QueryLocator start(Database.BatchableContext bc) {
        // Fetch only opportunities where update is needed
        return Database.getQueryLocator(
            'SELECT Id, Annual_Contract_Value__c, Stored_ACV__c,Initiated_By__c,StageName FROM Opportunity'
        );
    }

    public void execute(Database.BatchableContext bc, List<Opportunity> scope) {
        // Call util logic
        OpportunityUtil.updateStoredACV(scope);
    }

    public void finish(Database.BatchableContext bc) {
        System.debug('Batch completed: OpportunityACVBatch');
    }
}