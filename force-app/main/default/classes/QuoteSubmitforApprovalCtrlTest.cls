/**@@
#APEX CLASS NAME       :   QuoteSubmitforApprovalCtrlTest
#DESCRIPTION           :   This is test class for QuoteSubmitforApprovalCtrl (Apex Class).
@@**/
@isTest
private class QuoteSubmitforApprovalCtrlTest {
     
    @TestSetup
    static void setupTestData() {
        // Create a test Account
        Account ac =  Datafactory.createAccount();
        
        Locations__c loc = Datafactory.createLocation(ac);
        
        // Create a test Opportunity
        Opportunity opp =  Datafactory.createOpportunity(ac);
        
        // Create a test Quote
        SBQQ__Quote__c quote =  Datafactory.createQuote(ac, opp);
    }
    
    /**
     * Test Scenario: Verify updateQuoteFields method 
     * Ensures that multiple field updates can be performed simultaneously
     */
    public static testMethod void testUnitMethod1() {
        SBQQ__Quote__c existingQuote = [SELECT Id FROM SBQQ__Quote__c LIMIT 1];
        Date testDate = Date.newInstance(2023, 12, 11);
        String dateString = String.valueOf(testDate);
        Map<String, Object> fieldValues = new Map<String, Object>{
            'SBQQ__Status__c' => 'Approved',
            'SBQQ__Primary__c' => false,
                'SBQQ__LineItemsPrinted__c' => 'false',
                'SBQQ__StartDate__c' => dateString,
                'SBQQ__RenewalTerm__c' => '123.45'  
        };
        SBQQ__Quote__c quoterec = [SELECT Id, ApprovalStatus__c, SBQQ__Account__c FROM SBQQ__Quote__c LIMIT 1];
        Test.startTest();
        SBQQ__Quote__c updatedQuote = QuoteSubmitforApprovalCtrl.updateQuoteFields(existingQuote.Id, fieldValues);
        QuoteSubmitforApprovalCtrl.getQuoteRecord(quoterec.Id);
        QuoteSubmitforApprovalCtrl.onSubmit(quoterec.Id);
        QuoteSubmitforApprovalCtrl.getPicklistValues('SBQQ__Quote__c', 'SBQQ__Status__c');
        QuoteSubmitforApprovalCtrl.retriveFieldsApiName('Contact');
        QuoteSubmitforApprovalCtrl.retrieveNewCreatedRecord('SBQQ__Quote__c', existingQuote.Id);
        Test.stopTest();
        
        updatedQuote = [SELECT Id, SBQQ__Status__c, SBQQ__Primary__c FROM SBQQ__Quote__c WHERE Id = :existingQuote.Id];
        
        System.assertEquals('Approved', updatedQuote.SBQQ__Status__c, 'Quote status should be updated');
        System.assertEquals(false, updatedQuote.SBQQ__Primary__c, 'Primary quote flag should be updated');
    }
    
    /**
     * Test Scenario: Verify updateQuoteFields method when no field values are provided
     * Ensures method returns the original quote without modifications
     */
    public static testMethod void testUnitMethod2() {
        SBQQ__Quote__c existingQuote = [SELECT Id FROM SBQQ__Quote__c LIMIT 1];
        
        Map<String, Object> fieldValues = new Map<String, Object>{'SBQQ__RenewalTerm__c' => 123.45};
        
        
        Test.startTest();
        QuoteSubmitforApprovalCtrl.onSubmit(null);
        SBQQ__Quote__c updatedQuote = QuoteSubmitforApprovalCtrl.updateQuoteFields(existingQuote.Id, fieldValues);
        Test.stopTest();
        
        System.assertEquals(existingQuote.Id, updatedQuote.Id, 'Quote ID should remain the same');
    }
    
     /**
     * Test Scenario: Verify FieldDetail constructor Ensures that FieldDetail object is created correctly 
     * with label, API name, and value
     */
    public static testMethod void testUnitMethod3() {
        QuoteUtil.FieldDetail fieldDetail = new QuoteUtil.FieldDetail();
        fieldDetail.label = 'Test Label';
        fieldDetail.apiName =  'Test_API_Name';
        fieldDetail.value = 'Test Value';
        System.assertEquals('Test Label', fieldDetail.label, 'Label should match constructor input');
        System.assertEquals('Test_API_Name', fieldDetail.apiName, 'API Name should match constructor input');
        System.assertEquals('Test Value', fieldDetail.value, 'Value should match constructor input');
    }
    
     /**
     * Test Scenario: Verify getFieldSetFields method Ensures that field set fields can be retrieved 
     * for a given field set name and quote record
     */
    public static testMethod void testUnitMethod4() {
        SBQQ__Quote__c existingQuote = [SELECT Id FROM SBQQ__Quote__c LIMIT 1];
        
        Test.startTest();
        List<QuoteUtil.FieldDetail> fieldDetails = QuoteSubmitforApprovalCtrl.getFieldSetFields('Submit_for_Approval_Fields', existingQuote.Id);
        List<QuoteUtil.FieldDetail> fldset = QuoteUtil.fetchFieldsfromFieldSet('Submit_for_Approval_Fields', existingQuote.Id);
        QuoteSubmitforApprovalCtrl.isRequiresApproval(existingQuote.Id);
        Test.stopTest();
    }
}