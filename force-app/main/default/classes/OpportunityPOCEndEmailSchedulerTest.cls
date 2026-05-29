/**@@
#APEX CLASS NAME       :   OpportunityPOCEndEmailSchedulerTest
#DESCRIPTION           :   This is test class for OpportunityPOCEndEmailScheduler (Apex Class).
@@**/
@isTest
public class OpportunityPOCEndEmailSchedulerTest {
	@TestSetup
    static void setupTestData() {
        // Create test account
        Account ac = Datafactory.createAccount();
        
        // Create a test Location
        Locations__c loc = Datafactory.createLocation(ac);
        
        // Create test contact
        Contact con =  Datafactory.createContact(ac);
        
        // Create a test Opportunity
        Opportunity opp =  Datafactory.createOpportunity(ac);
        
        // Create a test Quote
        SBQQ__Quote__c quote =  Datafactory.createQuote(ac, opp);
        
        // Create a test Pricebook2
        Pricebook2 standardPricebook = DataFactory.updatePricebook();
        
        // Create a test Product2
        Product2 testProduct = DataFactory.createProduct();
        
        // Create a test PricebookEntry
        PricebookEntry standardPricebookEntry = DataFactory.createPricebookEntry(standardPricebook, testProduct);
        
        // Create a test QuoteLine
        SBQQ__QuoteLine__c testQuoteLine = DataFactory.createQuoteLine(quote, ac, loc, testProduct, standardPricebookEntry);           
        
    }
    
    @isTest
    static void testSchedulerExecutes() {
        Date pocEnddate = Date.today().addDays(14);
        Opportunity opp = [Select Id, Name from Opportunity Limit 1];
        opp.POC_End_Date__c = pocEnddate;
        update opp;
        Test.startTest();
        // Schedule the job
        String jobId = System.schedule(
            'TestPOCEmailJobIgnore',
            '0 0 12 * * ?', // every day at 12:00
            new OpportunityPOCEndEmailScheduler()
        );
        Test.stopTest(); // executes the scheduled class
       
        // Assert job scheduled
        CronTrigger ct = [
            SELECT Id, CronJobDetail.Name, State
            FROM CronTrigger
            WHERE Id = :jobId
        ];
        System.assertEquals('TestPOCEmailJobIgnore', ct.CronJobDetail.Name);
        System.assertEquals('WAITING', ct.State); // or 'COMPLETE' depending on timing in test
    }
}