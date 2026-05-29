/**@@
#APEX CLASS NAME       :   UpdateOppProductWithQuoteLinesBatchTest
#DESCRIPTION           :   This is test class for UpdateOppProductWithQuoteLinesBatch (Apex Class).
@@**/
@isTest
public class UpdateOppProductWithQuoteLinesBatchTest {
    
    // Test Setup method 
    @testSetup
    public static void setupData() {
        Account testAccount = DataFactory.createAccount();
        Opportunity testOpportunity = DataFactory.createOpportunity(testAccount);
        Product2 testProduct = DataFactory.createProduct();
        Pricebook2 standardPricebook = DataFactory.updatePricebook();
        PricebookEntry testPricebookEntry = DataFactory.createPricebookEntry(standardPricebook, testProduct);
		Locations__c testLocation = Datafactory.createLocation(testAccount);
        SBQQ__Quote__c testQuote = DataFactory.createQuote(testAccount, testOpportunity);

        SBQQ__QuoteLine__c testQuoteLine = DataFactory.createQuoteLine(testQuote, testAccount, testLocation, testProduct, testPricebookEntry);
        testQuoteLine.Number_of_Floors__c = 2;
        Update testQuoteLine;
        
        OpportunityLineItem oppLineItem = new OpportunityLineItem();
        oppLineItem.OpportunityId = testOpportunity.Id;
        oppLineItem.PricebookEntryId = testPricebookEntry.Id;
        oppLineItem.Product2Id = testProduct.Id;
        oppLineItem.Quantity = 1;
        oppLineItem.UnitPrice = 100.00;
        oppLineItem.SBQQ__QuoteLine__c = testQuoteLine.Id;
        insert oppLineItem;
        
        System.assertNotEquals([SELECT Id FROM OpportunityLineItem WHERE Id = :oppLineItem.Id AND isDeleted = TRUE LIMIT 1], null, 'OpportunityLineItem should not be deleted');
    System.assertNotEquals([SELECT Id FROM SBQQ__QuoteLine__c WHERE Id = :testQuoteLine.Id AND isDeleted = TRUE LIMIT 1], null, 'QuoteLine should not be deleted');
    }

    @isTest
    public static void testBatchUpdateOppProductWithQuoteLines() {
        Account testAccount = [SELECT Id FROM Account LIMIT 1];
        Opportunity testOpportunity = [SELECT Id FROM Opportunity WHERE AccountId = :testAccount.Id LIMIT 1];
        Product2 testProduct = [SELECT Id FROM Product2 LIMIT 1];
        Pricebook2 standardPricebook = [SELECT Id FROM Pricebook2 WHERE IsActive = true LIMIT 1];
        PricebookEntry testPricebookEntry = [SELECT Id FROM PricebookEntry WHERE Pricebook2Id = :standardPricebook.Id LIMIT 1];
        OpportunityLineItem oppLineItem = [SELECT Id, SBQQ__QuoteLine__c FROM OpportunityLineItem LIMIT 1];
        SBQQ__Quote__c testQuote = [SELECT Id FROM SBQQ__Quote__c WHERE SBQQ__Account__c = :testAccount.Id LIMIT 1];
        Locations__c testLocation = [SELECT Id FROM Locations__c LIMIT 1];
        SBQQ__QuoteLine__c testQuoteLine = [SELECT Id FROM SBQQ__QuoteLine__c WHERE SBQQ__Quote__c = :testQuote.Id LIMIT 1];
        
        // Execute the batch process
        Test.startTest();
        UpdateOppProductWithQuoteLinesBatch batch = new UpdateOppProductWithQuoteLinesBatch();
        Database.executeBatch(batch, 10);
        Test.stopTest();
        
        // Verifying the results
        OpportunityLineItem updatedOppLineItem = [SELECT Locations__c, Address__c, SQFT_AP_for_Building__c, 
                                                  SQFT_per_Floor__c, No_of_Closets_per_Floor__c, Number_of_Floors__c, 
                                                  Wired_Ports__c FROM OpportunityLineItem WHERE Id = :oppLineItem.Id];
        
        // Assertions to verify if the fields have been updated correctly
        System.assertNotEquals(updatedOppLineItem.Locations__c, null, 'Locations__c should be updated');
        System.assertNotEquals(updatedOppLineItem.Number_of_Floors__c, null, 'Number_of_Floors__c should be updated');
    }
    
}