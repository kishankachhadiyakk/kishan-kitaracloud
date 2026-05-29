/**@@
#APEX CLASS NAME       :   OpportunityPOCRequestEmailInvokerTest
#DESCRIPTION           :   This is test class for OpportunityPOCRequestEmailInvoker (Apex Class).
@@**/
@isTest
public class OpportunityPOCRequestEmailInvokerTest {
	/*
     * Test Setup
     */
    @testSetup
    static void setupTestData() {
     	// Create test Account
    	Account testAccount = DataFactory.createAccount();
        testAccount.Potential_ACV_Of_Account__c = 50000;
        update testAccount;
		
         // Create test Location
        Locations__c loc = DataFactory.createLocation(testAccount);
        
        // Create test Opportunity
        Opportunity testOpp = DataFactory.createOpportunity(testAccount);
    }
    @isTest
    static void test_sendEmails() {
        OpportunityUtil.clearCache();

        Opportunity opp = [Select Id,StageName From Opportunity Limit 1];
		List<Id> oppIds = new List<Id>();
        oppIds.add(opp.Id);
        Test.startTest();
       	OpportunityPOCRequestEmailInvoker.sendEmails(oppIds);
        Test.stopTest();

    }
    
    @isTest
    static void testNull_sendEmails() {
        OpportunityUtil.clearCache();

		List<Id> oppIds = new List<Id>();
        Test.startTest();
       	OpportunityPOCRequestEmailInvoker.sendEmails(oppIds);
        Test.stopTest();
    }
    
    @IsTest
    static void testSendEmailsWithInvalidId() {
        // This ensures the catch block is executed
        Test.startTest();
        OpportunityPOCRequestEmailInvoker.sendEmails(new List<Id>{'001000000000000AAA'});
        Test.stopTest();
    }
}