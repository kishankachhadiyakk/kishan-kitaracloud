/**@@
#APEX CLASS NAME  : AccountNextRenewalBatch	
Test Class		  : AccountNextRenewalTest
#DESCRIPTION      : This is batch class to update Next_Renewal_Date in Account to nearest Contract_Renewal_Date 
@@**/ 
public class AccountNextRenewalBatch implements Database.Batchable<SObject>, Database.Stateful {
    
    public Database.QueryLocator start(Database.BatchableContext bc) {
        // Process Accounts only where Opportunities exist with relevant criteria
        return Database.getQueryLocator([
            SELECT Id FROM Account WHERE Id IN 
			(SELECT AccountId FROM Opportunity WHERE IsClosed = TRUE AND IsWon = TRUE AND Type != 'POC' AND Type != 'Downgrade'
			AND Contract_Renewal_Date__c >= :Date.today())
        ]);
    }
    
    public void execute(Database.BatchableContext bc, List<Account> accList) {
        try {
            List<Account> updates = AccountUtil.getAccountsWithNextRenewal(accList);
            if (!updates.isEmpty()) {
                update updates;
            }
        } catch (Exception ex) {
            NileException.logException(ex);
        }
    }
    
    public void finish(Database.BatchableContext bc) {
        System.debug('Batch finished - Next Renewal Dates updated.');
    }
}