/**@@
#APEX CLASS NAME       :   AccountUtilTest
#DESCRIPTION           :   This is test class for AccountUtil (Apex Class).
@@**/
@isTest
public class AccountUtilTest {
	 @TestSetup
    static void makeData() {
        // Create test Account
        Account testAccount = DataFactory.createAccount();
        testAccount.X6Sense_Segment_Name__c = 'Unworked 6QAs - Segment A';
        update testAccount;        
        
        Locations__c loc = DataFactory.createLocation(testAccount);
        
        Opportunity testOpportunity1 = DataFactory.createOpportunity(testAccount);
        
        List<SBQQ__Quote__c> lstQuote = new List<SBQQ__Quote__c>();
        SBQQ__Quote__c quote1 = DataFactory.createQuote(testAccount, testOpportunity1);
        quote1.SBQQ__Primary__c = false;
		lstQuote.add(quote1);
        
        update lstQuote;
        
        testOpportunity1.Type = 'New Business';
        testOpportunity1.Contract_Date__c = Date.Today();
        testOpportunity1.Number_of_Months__c = 1;
        testOpportunity1.StageName = 'Closed Won';
        update testOpportunity1;
    }
    
    @isTest
    static void testBatchExecution_BatchUpdate6QAWorkStatus() {
        // Create test Accounts
        List<Account> testAccounts = [Select Id, X6Sense_Segment_Name__c From Account];

        Test.startTest();
        BatchUpdate6QAWorkStatus batch = new BatchUpdate6QAWorkStatus();
        Database.executeBatch(batch, 1);
        Test.stopTest();

        // Fetch updated accounts
        List<Account> updatedAccounts = [
            SELECT Id, X6Sense_Segment_Name__c, Is_6QA_Work_Status__c
            FROM Account
            WHERE Id IN :testAccounts
        ];

        // Assertions
        for (Account acc : updatedAccounts) {
            if (acc.X6Sense_Segment_Name__c.contains('Unworked 6QAs')) {
                System.assertEquals(false, acc.Is_6QA_Work_Status__c, 'Should be marked false for unworked 6QAs');
            } else {
                System.assertEquals(true, acc.Is_6QA_Work_Status__c, 'Should be marked true otherwise');
            }
        }
    }
    
    @isTest
    static void test_getAccountsWithNextRenewal() {
        List<Account> lstAcc = [SELECT Id FROM Account WHERE Id IN 
			(SELECT AccountId FROM Opportunity WHERE IsClosed = TRUE AND IsWon = TRUE AND Type != 'POC' 
			AND Contract_Renewal_Date__c >= :Date.today())];
        Test.startTest();
        AccountUtil.getAccountsWithNextRenewal(lstAcc);
        Test.stopTest();      
    }
    
    @isTest
    static void test_getAccountsWithNextRenewalEmptyList() {
        
        Test.startTest();
        AccountUtil.getAccountsWithNextRenewal(new List<Account>());
        Test.stopTest();      
    }
   
}