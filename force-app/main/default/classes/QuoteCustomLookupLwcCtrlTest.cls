/**@@
#APEX CLASS NAME       :   QuoteCustomLookupLwcCtrlTest
#DESCRIPTION           :   This is test class for QuoteCustomLookupLwcCtrl (Apex Class).
@@**/
@isTest
public class QuoteCustomLookupLwcCtrlTest {
	 /**
     * Create Test data
     */
    @TestSetup
    static void setupTestData() {
        // Create a test Account
        Account ac =  Datafactory.createAccount();
        
        // Create a test Contact
        Contact con =  Datafactory.createContact(ac);
        
        // Create a test Opportunity
        Opportunity opp =  Datafactory.createOpportunity(ac);
        
        Locations__c testLocation = Datafactory.createLocation(ac);
        // Create a test Quote
        SBQQ__Quote__c quote =  Datafactory.createQuote(ac, opp);
    }
    
    /**
     * Test Scenario: Verify fetchLookupData method - Positive scenario
     */
    @isTest
    static void testfetchLookupDataPositive() {
        SBQQ__Quote__c testQuote = [Select Id, SBQQ__Opportunity2__c from SBQQ__Quote__c LIMIT 1];
        
        Test.startTest();
        List<sObject> result = QuoteCustomLookupLwcCtrl.fetchLookupData('test', 'Opportunity',testQuote.SBQQ__Opportunity2__c, true );
        Test.stopTest();
        
        System.assertNotEquals(null, result);
    }
    /**
     * Test Scenario: Verify fetchLookupData method - Positive scenario
     */
    @isTest
    static void testfetchLookupDataPositiveV1() {
        Account testAccount = [Select Id from Account LIMIT 1];
        
        Test.startTest();
        List<sObject> result = QuoteCustomLookupLwcCtrl.fetchLookupData('test', 'Contact', testAccount.Id, true );
        Test.stopTest();
        
        System.assertNotEquals(null, result);
    }
    
    /**
     * Test Scenario: Verify fetchLookupData method - Positive scenario
     */
    @isTest
    static void testfetchLookupDataPositiveV2() {
        
        Test.startTest();
        List<sObject> result = QuoteCustomLookupLwcCtrl.fetchLookupData('test', 'Pricebook2', 'test', true );
        Test.stopTest();
        
        System.assertNotEquals(null, result);
    }
    
    /**
     * Test Scenario: Verify fetchLookupData method - Negative scenario
     */
    @isTest
    static void testfetchLookupDataNegative() {
        SBQQ__Quote__c testQuote = [Select Id from SBQQ__Quote__c LIMIT 1];
        
        Test.startTest();
        List<sObject> result = QuoteCustomLookupLwcCtrl.fetchLookupData('test', 'test','test', false);
        Test.stopTest();
        
        System.assertEquals(null, result);
    }
    /**
     * Test Scenario: Verify fetchLookupData method - Positive scenario
     */
    @isTest
    static void testfetchDefaultRecordPositive() {
        SBQQ__Quote__c testQuote = [Select Id from SBQQ__Quote__c LIMIT 1];
        
        Test.startTest();
        sObject result = QuoteCustomLookupLwcCtrl.fetchDefaultRecord(testQuote.Id, 'SBQQ__Quote__c');
        Test.stopTest();
        
        System.assertNotEquals(null, result);
    }
    
    /**
     * Test Scenario: Verify fetchLookupData method - Negative scenario
     */
    @isTest
    static void testfetchDefaultRecordNegative() {
        SBQQ__Quote__c testQuote = [Select Id from SBQQ__Quote__c LIMIT 1];
        
        Test.startTest();
        sObject result = QuoteCustomLookupLwcCtrl.fetchDefaultRecord(testQuote.Id, 'test');
        Test.stopTest();
        
        System.assertEquals(null, result);
    }
}