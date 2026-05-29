/**@@
#APEX CLASS NAME       :   UpdateProductCodeBatchTest
#DESCRIPTION           :   This is test class for UpdateProductCodeBatch (Apex Class).
@@**/
@isTest
public class UpdateProductCodeBatchTest {

    @testSetup
    public static void setupTestData() {
        Account testAccount = DataFactory.createAccount();
        Product2 testProduct = DataFactory.createProduct();
        Pricebook2 standardPricebook = DataFactory.updatePricebook();
        PricebookEntry standardPricebookEntry = DataFactory.createPricebookEntry(standardPricebook, testProduct);
        Locations__c testLocation = DataFactory.createLocation(testAccount);
        Opportunity testOpportunity = DataFactory.createOpportunity(testAccount);
        SBQQ__Quote__c testQuote = DataFactory.createQuote(testAccount, testOpportunity);
        DataFactory.createQuoteLine(testQuote, testAccount, testLocation, testProduct, standardPricebookEntry);
    }

    @isTest
    public static void testBatchUpdate() {

        Test.startTest();
        
        UpdateProductCodeBatch batch = new UpdateProductCodeBatch();
        Database.executeBatch(batch, 5); 
        
        Test.stopTest();

        List<SBQQ__QuoteLine__c> updatedQuoteLines = [SELECT Product_Code_Custom__c, SBQQ__ProductCode__c 
                                                      FROM SBQQ__QuoteLine__c];

        for (SBQQ__QuoteLine__c quoteLine : updatedQuoteLines) {
            System.assertEquals(quoteLine.SBQQ__ProductCode__c, quoteLine.Product_Code_Custom__c,'The Product_Code_Custom__c should be updated to match the SBQQ__ProductCode__c');
        }
    }
}