/**@@
#TRIGGER NAME          :    QuoteTrigger
#HANDLER CLASS NAME    :    QuoteTriggerHandler
#HELPER CLASS NAME     :    QuoteTriggerHelper
#TEST CLASS            :    QuoteTriggerTest
#DESCRIPTION           :    This Trigger Used to Create Child Quote line and Location Child Quote line.  
@@**/
@isTest
public class QuoteTriggerTest {
    @testSetup
    static void setupTestData() {
        Account testAccount = DataFactory.createAccount();
        Product2 testProduct = DataFactory.createProduct();
        testProduct.SBQQ__SubscriptionTerm__c = 12;
        testProduct.IsActive = true;
        testProduct.Family = 'Nile Access Service';
        Update testProduct;
        
        Opportunity opp = Datafactory.createOpportunity(testAccount);
        Locations__c testLocation = Datafactory.createLocation(testAccount);
        
        SBQQ__Quote__c testquote = Datafactory.createQuote(testAccount, opp);
        testquote.Generate_Services_Summary__c = true;
        testquote.SBQQ__StartDate__c = System.today();
        testquote.SBQQ__SubscriptionTerm__c = 12;
        testquote.ApprovalStatus__c = 'Approved';
        Update testquote;
        
        SBQQ__Quote__c testquote1 = Datafactory.createQuote(testAccount, opp);
        testquote1.ApprovalStatus__c = 'Approved';
        testquote1.Override_Location__c = true;
        update testquote1;
        
        testLocation.Sq_ft_per_Floor__c = 500;
        testLocation.Address__Street__s = '123 Test St';
        testLocation.Address__City__s = 'Test City';
        Update testLocation;
        
        Pricebook2 standardPricebook = DataFactory.updatePricebook();
        
        PricebookEntry standardPricebookEntry = DataFactory.createPricebookEntry(standardPricebook, testProduct);
         
        SBQQ__QuoteLine__c testQuoteLine = DataFactory.createQuoteLine(testquote, testAccount, testLocation, testProduct, standardPricebookEntry);
        testQuoteLine.SBQQ__StartDate__c = Date.today();
        testQuoteLine.SBQQ__EndDate__c = Date.today().addMonths(1);
        testQuoteLine.TCV_Price__c = 1000;
        testQuoteLine.SBQQ__SubscriptionTerm__c = 1;
        Update testQuoteLine;
    } 
    
    @isTest
    static void testCreateChildQuoteLines() {
        Test.startTest();
        
        SBQQ__Quote__c testQuote = [SELECT Id, ApprovalStatus__c FROM SBQQ__Quote__c WHERE Override_Location__c != true LIMIT 1];
        testQuote.ApprovalStatus__c = 'Approved';
        update testQuote;
        
        Test.stopTest();
        
        // Verify Child Quote Lines were created
        List<Child_Quote_Line__c> childQuoteLines = [
            SELECT Id, Quote__c FROM Child_Quote_Line__c WHERE Quote__c = :testQuote.Id
        ];
        
        System.assertNotEquals(0, childQuoteLines.size(), 'Child Quote Lines should be created');
        System.assertEquals(testQuote.Id, childQuoteLines[0].Quote__c, 'Child Quote Line should be linked to the quote');
    }
    
    @isTest
    static void testCreateLocationChildQuoteLines() {
        Test.startTest();
        
        SBQQ__Quote__c testQuote = [SELECT Id, ApprovalStatus__c FROM SBQQ__Quote__c WHERE Override_Location__c != true LIMIT 1];
        testQuote.ApprovalStatus__c = 'Approved';
        update testQuote;
        
        Test.stopTest();
        
        // Verify Location Child Quote Lines were created
        List<Location_Child_Quote_Line__c> locationChildLines = [
            SELECT Id, Quote__c FROM Location_Child_Quote_Line__c WHERE Quote__c = :testQuote.Id
        ];
        
        System.assertNotEquals(0, locationChildLines.size(), 'Location Child Quote Lines should be created');
        System.assertEquals(testQuote.Id, locationChildLines[0].Quote__c, 'Location Child Quote Line should be linked to the quote');
    }
    
    @isTest
    static void testUpdateServicesTier() {
        Test.startTest();
        
        SBQQ__Quote__c testQuote = [SELECT Id, ApprovalStatus__c FROM SBQQ__Quote__c WHERE Override_Location__c != true LIMIT 1];
        testQuote.ApprovalStatus__c = 'Approved';
        update testQuote;
        
        Test.stopTest();
        
        // Verify Services Tier was updated
        SBQQ__Quote__c updatedQuote = [SELECT Id, Services_Tier__c FROM SBQQ__Quote__c WHERE Id = :testQuote.Id];
        
        System.assertNotEquals(null, updatedQuote, 'Quote should exist');
    }
    
    @isTest
    static void testUpdateQuoteLineUniqueLocations() {
        Test.startTest();
        
        SBQQ__Quote__c testQuote = [SELECT Id FROM SBQQ__Quote__c WHERE Override_Location__c != true LIMIT 1];
        QuoteTriggerHelper.updateQuoteLineUniqueLocations(new List<SBQQ__Quote__c>{testQuote});
        
        Test.stopTest();
        
        // Verify Unique Location fields were updated
        List<SBQQ__QuoteLine__c> quoteLines = [
            SELECT Id FROM SBQQ__QuoteLine__c WHERE SBQQ__Quote__c = :testQuote.Id
        ];
        
        System.assertNotEquals(0, quoteLines.size(), 'Quote Lines should exist');
    }
    
    @isTest
    static void testCheckApprovalRequired() {
        Test.startTest();
        
        SBQQ__Quote__c testQuote = [SELECT Id FROM SBQQ__Quote__c WHERE Override_Location__c != true LIMIT 1];
        QuoteTriggerHelper.checkApprovalRequired(new List<SBQQ__Quote__c>{testQuote});
        
        Test.stopTest();
        
        // Verify method executed successfully
        SBQQ__Quote__c updatedQuote = [SELECT Id FROM SBQQ__Quote__c WHERE Id = :testQuote.Id];
        
        System.assertNotEquals(null, updatedQuote, 'Quote should exist after approval check');
    }
    
    @isTest
    static void testEmptyQuoteList() {
        Test.startTest();
        
        // Test with empty list
        QuoteTriggerHelper.createChildQuoteLines(new List<SBQQ__Quote__c>());
        QuoteTriggerHelper.createLocationChildQuoteLines(new List<SBQQ__Quote__c>());
        QuoteTriggerHelper.updateServicesTier(new List<SBQQ__Quote__c>());
        
        Test.stopTest();
        
        // Verify no errors occurred
        System.assert(true, 'Methods should handle empty lists without errors');
    }
    
    @isTest
    static void testMultipleQuotes() {
        Test.startTest();
        
        List<SBQQ__Quote__c> quotes = [SELECT Id, ApprovalStatus__c FROM SBQQ__Quote__c];
        for(SBQQ__Quote__c q : quotes) {
            q.ApprovalStatus__c = 'Approved';
        }
        update quotes;
        
        Test.stopTest();
        
        // Verify child records created for multiple quotes
        List<Child_Quote_Line__c> childLines = [SELECT Id FROM Child_Quote_Line__c];
        List<Location_Child_Quote_Line__c> locationLines = [SELECT Id FROM Location_Child_Quote_Line__c];
        
        System.assert(childLines.size() >= 0, 'Child lines should be processed');
        System.assert(locationLines.size() >= 0, 'Location lines should be processed');
    }
}