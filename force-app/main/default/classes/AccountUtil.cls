/**@@
#APEX CLASS NAME  : AccountUtil	
Test Class		  : AccountUtilTest
#DESCRIPTION      : This Util class used to call Comman Method 
@@**/ 
public class AccountUtil { 
    /**
     * Updates the Is_6QA_Work_Status__c field based on X6Sense_Segment_Name__c
     * @param accounts List of Account records to process
     * This Method Used in BatchUpdate6QAWorkStatus
     */
    public static void update6QAWorkStatus(List<Account> accounts) {
        List<Account> accountsToUpdate = new List<Account>();
        
        try {
            for (Account acc : accounts) {
                if (acc.X6Sense_Segment_Name__c != null && acc.X6Sense_Segment_Name__c.contains('Unworked 6QAs')) {
                    acc.Is_6QA_Work_Status__c = false;
                } else {
                    acc.Is_6QA_Work_Status__c = true;
                }
                accountsToUpdate.add(acc);
            }
            
            if (!accountsToUpdate.isEmpty()) {
                update accountsToUpdate;
            }
        } catch (Exception e) {
            NileException.logException(e);
            System.debug('Error in AccountUtil.update6QAWorkStatus: ' + e.getMessage());
        }
    }
    
    /**
     * Given a list of Accounts, find the nearest Contract_Renewal_Date__c 
     * from related Opportunities and return Accounts with updated 
     * Next_Renewal_Date__c.
     * This Method Used in AccountNextRenewalBatch
     */
    public static List<Account> getAccountsWithNextRenewal(List<Account> accList) {
        try {
            if (accList == null || accList.isEmpty()) {
                return new List<Account>();
            }
            
            Set<Id> accountIds = new Set<Id>();
            for (Account acc : accList) {
                accountIds.add(acc.Id);
            }
            
            // Map to hold earliest renewal date per Account
            Map<Id, Date> accToNextRenewal = new Map<Id, Date>();
            Date sDate = Date.Today();
            List<Opportunity> opps = [
                SELECT Id, AccountId, Contract_Renewal_Date__c
                FROM Opportunity
                WHERE AccountId IN :accountIds
                AND IsClosed = TRUE 
                AND IsWon = TRUE
                AND Type != 'POC'
                AND Type != 'Downgrade'
                AND Contract_Renewal_Date__c >= :Date.today()
                ORDER BY Contract_Renewal_Date__c ASC
            ];
            
            for (Opportunity opp : opps) {
                if (!accToNextRenewal.containsKey(opp.AccountId)) {
                    accToNextRenewal.put(opp.AccountId, opp.Contract_Renewal_Date__c);
                }
            }
            
            // Prepare Accounts to update
            List<Account> updates = new List<Account>();
            for (Account acc : accList) {
                if (accToNextRenewal.containsKey(acc.Id)) {
                    updates.add(new Account(
                        Id = acc.Id,
                        Next_Renewal_Date__c = accToNextRenewal.get(acc.Id)
                    ));
                }
            }
            
            return updates;
        } catch (Exception e) { NileException.logException(e); return new List<Account>();
        }
    }
}