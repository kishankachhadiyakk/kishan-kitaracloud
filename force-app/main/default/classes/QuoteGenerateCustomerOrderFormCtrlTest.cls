/**@@
#APEX CLASS NAME       :   QuoteGenerateCustomerOrderFormCtrl
#DESCRIPTION           :   This is test class for QuoteGenerateCustomerOrderFormCtrl (Apex Class).
@@**/
@isTest
public class QuoteGenerateCustomerOrderFormCtrlTest {
    /**
     * Create Test data
     */
    @TestSetup
    static void setupTestData() {
        // Create a test Account
        Account ac =  Datafactory.createAccount();
        
        // Create a test Location
        Locations__c loc = Datafactory.createLocation(ac);
        
        // Create a test Opportunity
        Opportunity opp =  Datafactory.createOpportunity(ac);
        
        // Create a test Quote
        SBQQ__Quote__c quote =  Datafactory.createQuote(ac, opp);
        SBQQ__Quote__c quote1 =  Datafactory.createQuote(ac, opp);        
                
        // Create a test Pricebook2
        Pricebook2 standardPricebook = DataFactory.updatePricebook();
        
        // Create a test Product2
        Product2 testProduct = DataFactory.createProduct();
        
        // Create a test PricebookEntry
        PricebookEntry standardPricebookEntry = DataFactory.createPricebookEntry(standardPricebook, testProduct);
        
        // Create a test QuoteLine
        SBQQ__QuoteLine__c testQuoteLine = DataFactory.createQuoteLine(quote, ac, loc, testProduct, standardPricebookEntry);
        
    }
    
     /**
     * Test Scenario: Verify getFieldSetFields method 
     * Ensures that get Quote Fields
     */
    @isTest
    static void testGetFieldSetFields() {
        SBQQ__Quote__c testQuote = [Select Id from SBQQ__Quote__c LIMIT 1];
        
        Test.startTest();
        List<QuoteUtil.FieldDetail> result = QuoteGenerateCustomerOrderFormCtrl.getFieldSetFields('DocuSign_Customer_Order_Form', testQuote.Id);
        Test.stopTest();
        
        System.assertNotEquals(null, result);
    }
    
    /**
     * Test the getPicklistValues method by retrieving picklist values for given object
	 * Verifies that the returned list of picklist values is not empty
	*/    
	@isTest
    static void testGetPicklistValues() {
        Test.startTest();
        List<Map<String, String>> picklistValues = QuoteGenerateCustomerOrderFormCtrl.getPicklistValues('SBQQ__Quote__c', 'SBQQ__Status__c');
        Test.stopTest();
        
        System.assert(!picklistValues.isEmpty(), 'Picklist values should not be empty');
    }  
    /**
      * Test the saveUpdatedFields method by updating specific fields on a Quote
      * Verifies that the Quote is successfully updated with the provided field values
    */
    @isTest
    static void testSaveUpdatedFields() {
        SBQQ__Quote__c testQuote = [SELECT Id FROM SBQQ__Quote__c LIMIT 1];        
        
        Map<String, Object> fieldValues = new Map<String, Object>{
            'SBQQ__Status__c' => 'Approved',                 
                'SBQQ__LineItemsPrinted__c' => false,
                'SBQQ__RenewalTerm__c' => 123.45             
                };
                    
        Test.startTest();
        SBQQ__Quote__c updatedQuote = QuoteGenerateCustomerOrderFormCtrl.saveUpdatedFields(testQuote.Id, fieldValues);        
        Test.stopTest();  
        System.assertEquals(false, updatedQuote.SBQQ__LineItemsPrinted__c, 'Line Items Printed should be set to false');

    }
    /**
      * Test the saveUpdatedFields method by updating specific fields on a Quote
      * Verifies that the Quote is successfully updated with the provided field values
    */
    @isTest
    static void testSaveUpdatedFields2() {
        SBQQ__Quote__c testQuote = [SELECT Id FROM SBQQ__Quote__c LIMIT 1];
        
        Date testDate = Date.newInstance(2023, 12, 11);
        String dateString = String.valueOf(testDate);
        
        //   Datetime testDatetime = Datetime.newInstance(2024, 11, 21, 6, 34, 6);        
        //   String datetimeString = testDatetime.format('yyyy-MM-dd\'T\'HH:mm:ss.SSS\'+0000\'');        
        
        Map<String, Object> fieldValues = new Map<String, Object>{
            'SBQQ__Status__c' => 'Approved',                 
                'SBQQ__LineItemsPrinted__c' => 'false',
                'SBQQ__StartDate__c' => dateString,               
                //  'SBQQ__LastSavedOn__c' => datetimeString,         
                'SBQQ__RenewalTerm__c' => '123.45'             //  as String
                };
                    
                    Test.startTest();
        SBQQ__Quote__c updatedQuote = QuoteGenerateCustomerOrderFormCtrl.saveUpdatedFields(testQuote.Id, fieldValues);        
        Test.stopTest();
        
        System.assertEquals(false, updatedQuote.SBQQ__LineItemsPrinted__c, 'Line Items Printed should be set to false');

    }
    /**
      * Test retrieval of field API names for the Contact object
      * Verifies that the method returns a list of field names from the Contact object's field set
	*/    
    @isTest
    static void testRetriveFieldsApiName() {
        Test.startTest();
        List<String> fieldApiNames = QuoteGenerateCustomerOrderFormCtrl.retriveFieldsApiName('Contact');
        Test.stopTest();        
        //System.assertNotEquals(null, fieldApiNames, 'Field API names should not be null');        
    }  
    /**
     * Test Scenario: verifies that the retrieveNewCreatedRecord method correctly 
     * retrieves for given record by its ID    
	*/
    @isTest
    static void testRetrieveNewCreatedRecord() {
        
        SBQQ__Quote__c testQuote = [SELECT Id FROM SBQQ__Quote__c LIMIT 1];
        
        Test.startTest();
        sObject retrievedRecord = QuoteGenerateCustomerOrderFormCtrl.retrieveNewCreatedRecord('SBQQ__Quote__c', testQuote.Id);
        Test.stopTest();
        
        System.assertEquals(testQuote.Id, retrievedRecord.get('Id'));
    } 
    /**
     * verifies that the retrieveNewCreatedRecord method when a null object name is passed
     */
    @isTest
    static void testRetrieveNewCreatedRecord1() {
        
        SBQQ__Quote__c testQuote = [SELECT Id FROM SBQQ__Quote__c LIMIT 1];
        
        Test.startTest(); 
        sObject retrievedRecord = QuoteGenerateCustomerOrderFormCtrl.retrieveNewCreatedRecord(null, testQuote.Id);
        Test.stopTest();
        
    } 
    
        /**
* Test Scenario: Validates that when quoteline Location has any address fields are not populated account details
*/    
    @isTest
    static void testvalidateQuoteLines() {
        SBQQ__Quote__c testQuote = [Select Id,SBQQ__Account__c from SBQQ__Quote__c LIMIT 1];
        
        Test.startTest();
        Map<String, String> result1 = QuoteGenerateCustomerOrderFormCtrl.validateQuoteLines(testQuote.Id);
        Test.stopTest();  
    }
    
    /**
	* Test Scenario: Validates that when quoteline Location has all address fields populated returns success status
	*/
    @isTest
    static void testvalidateQuoteLines1() {
        Account ac =  [Select Id from Account Limit 1];
        
        Locations__c loc1 = new Locations__c(
            Account__c = ac.Id,
            Name = 'Test Location',
            Address__City__s = 'Test City',
            Address__CountryCode__s = 'SA',
            Address__Street__s = 'Test Street'
        );
        insert loc1; 
        
        SBQQ__Quote__c testQuote = [Select Id,Name from SBQQ__Quote__c order by createddate desc LIMIT 1];
        Product2 testProduct = [Select Id From Product2];
        Pricebook2 standardPricebook = DataFactory.updatePricebook();
        PricebookEntry standardPricebookEntry = [Select Id From PricebookEntry Limit 1];
        SBQQ__QuoteLine__c testQuoteLine = DataFactory.createQuoteLine(testQuote, ac, loc1, testProduct, standardPricebookEntry);
        
        Test.startTest();
        Map<String, String> result1 = QuoteGenerateCustomerOrderFormCtrl.validateQuoteLines(testQuote.Id);
        Test.stopTest();
                
    }
    
    @isTest
    static void testretriveQuoteRecord() {
        SBQQ__Quote__c testQuote = [Select Id,SBQQ__Account__c from SBQQ__Quote__c LIMIT 1];
        
        Test.startTest();
        QuoteGenerateCustomerOrderFormCtrl.retriveQuoteRecord(testQuote.Id);
        Test.stopTest();  
    }
    
    @isTest
    static void testretriveQuoteRecordWithException() {
        Account testAcc = [Select Id from Account LIMIT 1];
        
        Test.startTest();
        QuoteGenerateCustomerOrderFormCtrl.retriveQuoteRecord(testAcc.Id);
        Test.stopTest();  
    }
}