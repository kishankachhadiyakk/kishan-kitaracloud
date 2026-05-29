/**@@
#APEX CLASS NAME       :   UpdatePOCStatusBatchTest
#DESCRIPTION           :   This is test class for UpdatePOCStatusBatch (Apex Class).
@@**/
@isTest
public class UpdatePOCStatusBatchTest {
	 @testSetup
    static void setupTestData() {
        Account testAccount1 = DataFactory.createAccount();
        
        Locations__c loc = DataFactory.createLocation(testAccount1);
        
        Date today = Date.today();
        
        // Create Opportunities
        Opportunity testOpportunity1 = DataFactory.createOpportunity(testAccount1);
        testOpportunity1.POC_End_Date__c = system.today();
        testOpportunity1.CloseDate = system.today();
        testOpportunity1.Type = 'POC';
        update testOpportunity1;
    }
    
    @isTest
    static void testBatchExecution() {
        List<Opportunity> lstopp = [SELECT Id FROM Opportunity WHERE POC_End_Date__c = :Date.today()];
        Test.startTest();
        Database.executeBatch(new UpdatePOCStatusBatch(), 200);
        Test.stopTest();
        
        // Query Accounts again
        List<Opportunity> oops = [SELECT Id, PoC_Form__c FROM Opportunity Limit 1];
       
    }
    
    @isTest
    static void testScheduler() {
        Test.startTest();
        String cron = '0 0 2 * * ?';
        System.schedule('Test opportunity update POC Status', cron, new UpdatePOCStatusScheduler());
        Test.stopTest();
        
        // Just assert scheduler was invoked
        CronTrigger ct = [SELECT Id, CronExpression, TimesTriggered, NextFireTime 
                          FROM CronTrigger WHERE CronJobDetail.Name = 'Test opportunity update POC Status' LIMIT 1];
        System.assertEquals('0 0 2 * * ?', ct.CronExpression, 'Scheduler cron mismatch');
    }
}