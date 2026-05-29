/**@@
#APEX CLASS NAME       :   QuoteFieldSectionControllerTest
#DESCRIPTION           :   This is test class for QuoteFieldSectionController (Apex Class).
@@**/
@isTest
private class QuoteFieldSectionControllerTest {

    @testSetup
    static void setupData() {
        // Create test Account and Opportunity 
        Account testAccount = DataFactory.createAccount();
        Contact testContact = DataFactory.createContact(testAccount);
        Locations__c loc = DataFactory.createLocation(testAccount);

        Opportunity opp = DataFactory.createOpportunity(testAccount);
        SBQQ__Quote__c quote = DataFactory.createQuote(testAccount, opp);

    }

    @isTest
    static void testGetQuoteFieldSetFields_ValidFieldSet() {
        String fieldSetName = 'Customer_Fields';
        SBQQ__Quote__c quote = [SELECT Id FROM SBQQ__Quote__c LIMIT 1];

        Test.startTest();
        List<QuoteFieldSectionController.FieldDetail> results =
            QuoteFieldSectionController.getquoteFieldSetFields(fieldSetName, quote.Id);
        Test.stopTest();

        System.assertNotEquals(null, results, 'Results should not be null');
        System.assert(results.size() >= 0, 'Returned list should not be null');
    }

    @isTest
    static void testGetQuoteFieldSetFields_InvalidFieldSet() {
        SBQQ__Quote__c quote = [SELECT Id FROM SBQQ__Quote__c LIMIT 1];

        Test.startTest();
        List<QuoteFieldSectionController.FieldDetail> results =
            QuoteFieldSectionController.getquoteFieldSetFields('Invalid_Fields', quote.Id);
        Test.stopTest();

        System.assertNotEquals(null, results, 'Even if field set is invalid, result should not be null');
        System.assertEquals(0, results.size(), 'Should return empty list for invalid field set');
    }

    @isTest
    static void testGetQuoteFieldSetFields_ExceptionHandling() {
        // Pass null ID to simulate error
        Test.startTest();
        List<QuoteFieldSectionController.FieldDetail> results =
            QuoteFieldSectionController.getquoteFieldSetFields('Customer_Fields', null);
        Test.stopTest();

        // Should catch exception and return null
        System.assertEquals(null, results, 'Should return null on exception');
    }
}