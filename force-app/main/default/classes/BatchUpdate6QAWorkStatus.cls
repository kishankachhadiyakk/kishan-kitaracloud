public class BatchUpdate6QAWorkStatus implements Database.Batchable<SObject> {
    
    public Database.QueryLocator start(Database.BatchableContext BC) {
        return Database.getQueryLocator(
            'SELECT Id, X6Sense_Segment_Name__c, Is_6QA_Work_Status__c FROM Account'
        );
    }
    
    public void execute(Database.BatchableContext BC, List<SObject> scope) {
        List<Account> accounts = new List<Account>();
        for (SObject s : scope) {
            accounts.add((Account) s);
        }
        
        // Call AccountUtil method to handle the business logic
        AccountUtil.update6QAWorkStatus(accounts);
    }
    
    public void finish(Database.BatchableContext BC) {
    }
}