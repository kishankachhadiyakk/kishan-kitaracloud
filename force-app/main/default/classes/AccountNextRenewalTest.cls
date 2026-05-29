/**@@
#APEX CLASS NAME  : AccountNextRenewalTest	
#DESCRIPTION      : This is Test class for AccountNextRenewalBatch and AccountNextRenewalScheduler class
@@**/
@isTest
public class AccountNextRenewalTest {
    
    @testSetup
    static void setupTestData() {
        Account testAccount1 = DataFactory.createAccount();
        
        Locations__c loc = DataFactory.createLocation(testAccount1);
        
        Date today = Date.today();
        
        // Create Opportunities
        Opportunity testOpportunity1 = DataFactory.createOpportunity(testAccount1);
        /*Opportunity testOpportunity2 = DataFactory.createOpportunity(testAccount1);
        Opportunity testOpportunity3 = DataFactory.createOpportunity(testAccount1);*/
        
        //Create CPQ Quote
        List<SBQQ__Quote__c> lstQuote = new List<SBQQ__Quote__c>();
        SBQQ__Quote__c quote1 = DataFactory.createQuote(testAccount1, testOpportunity1);
        quote1.SBQQ__Primary__c = false;
		lstQuote.add(quote1);
        /*SBQQ__Quote__c quote2 = DataFactory.createQuote(testAccount1, testOpportunity2);
        quote2.SBQQ__Primary__c = false;
        lstQuote.add(quote2);
        SBQQ__Quote__c quote3 = DataFactory.createQuote(testAccount1, testOpportunity3);
        quote3.SBQQ__Primary__c = false;
        lstQuote.add(quote3);*/
        update lstQuote;
        
        testOpportunity1.Type = 'New Business';
        testOpportunity1.Contract_Date__c = Date.Today();
        testOpportunity1.Number_of_Months__c = 1;
        testOpportunity1.StageName = 'Closed Won';
        
        /*testOpportunity1.Type = 'New Business';
        testOpportunity1.Contract_Date__c = Date.Today().addMonths(1);
        testOpportunity1.Number_of_Months__c = 1;
        testOpportunity1.StageName = 'Closed Won';
        
        testOpportunity1.Type = 'New Business';
        testOpportunity1.Contract_Date__c = Date.Today().addDays(15);
        testOpportunity1.Number_of_Months__c = 1;
        testOpportunity1.StageName = 'Closed Won';*/
        update testOpportunity1;
    }
    
    @isTest
    static void testBatchExecution() {
        List<Account> lstAcc = [SELECT Id FROM Account WHERE Id IN 
			(SELECT AccountId FROM Opportunity WHERE IsClosed = TRUE AND IsWon = TRUE AND Type != 'POC' 
			AND Contract_Renewal_Date__c >= :Date.today())];
        system.debug(lstAcc+'lstAcc===');
        Test.startTest();
        Database.executeBatch(new AccountNextRenewalBatch(), 200);
        Test.stopTest();
        
        // Query Accounts again
        List<Account> accs = [SELECT Id, Next_Renewal_Date__c FROM Account ORDER BY Name];
       
    }
    
    @isTest
    static void testScheduler() {
        Test.startTest();
        String cron = '0 0 2 * * ?';
        System.schedule('Test Account Renewal Job', cron, new AccountNextRenewalScheduler());
        Test.stopTest();
        
        // Just assert scheduler was invoked 
        CronTrigger ct = [SELECT Id, CronExpression, TimesTriggered, NextFireTime 
                          FROM CronTrigger WHERE CronJobDetail.Name = 'Test Account Renewal Job' LIMIT 1];
        System.assertEquals('0 0 2 * * ?', ct.CronExpression, 'Scheduler cron mismatch');
    }
}