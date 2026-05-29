/**@@
#APEX CLASS NAME       :   OpportunitySubmitforApprovalCtrlTest
#DESCRIPTION           :   This is test class for OpportunitySubmitforApprovalCtrl (Apex Class).
@@**/
@isTest
public class OpportunitySubmitforApprovalCtrlTest {
	@TestSetup
    static void setupTestData() {
        // Create a test Account
        Account ac =  Datafactory.createAccount();
        
        // Create a test Opportunity
        Opportunity opp =  Datafactory.createOpportunity(ac);
        
    }
    
    @isTest
    static void testGetFieldSetFields() {
        // Get test opportunity
        Opportunity testOpp = [SELECT Id FROM Opportunity LIMIT 1];
        
        Test.startTest();
        List<OpportunitySubmitforApprovalCtrl.FieldDetail> fieldDetails = 
            OpportunitySubmitforApprovalCtrl.getFieldSetFields('Submit_for_Approval', testOpp.Id);
        Test.stopTest();
        
    }
    
     @isTest
    static void testGetFieldSetFieldsforLookup() {
        // Get test opportunity
        Opportunity testOpp = [SELECT Id FROM Opportunity LIMIT 1];
        
        Test.startTest();
        List<OpportunitySubmitforApprovalCtrl.FieldDetail> fieldDetails = 
            OpportunitySubmitforApprovalCtrl.getFieldSetFields('Opportunity', testOpp.Id);
        Test.stopTest();
        
    }
    
    @isTest
    static void testRetriveFieldsApiName() {
        Test.startTest();
        List<String> fieldApiNames = OpportunitySubmitforApprovalCtrl.retriveFieldsApiName('Opportunity');
        Test.stopTest();
        
        System.assertNotEquals(null, fieldApiNames, 'Field API names should not be null');
    }
    
    @isTest
    static void testGetPicklistValues() {
        Test.startTest();
        List<Map<String, String>> picklistValues = 
            OpportunitySubmitforApprovalCtrl.getPicklistValues('Opportunity', 'StageName');
        Test.stopTest();
        
        System.assertNotEquals(null, picklistValues, 'Picklist values should not be null');
        System.assert(!picklistValues.isEmpty(), 'Picklist values should not be empty');
    }
    
     @isTest
    static void testUpdateOpportunity() {
        Opportunity testOpp = [SELECT Id FROM Opportunity LIMIT 1];
        List<Object> multiValue = new List<Object>{'Value 1', 'value 2'};
        // Create test field values
        Map<String, Object> fieldValues = new Map<String, Object>{
            'Name' => 'Updated Test Opportunity',
            'Amount' => 20000.00,
            'StageName' => 'Proposing',
                'Which_surveys_have_been_completed__c' => multiValue,
                'IsLocked__c' => 'true',
                'Approval_Form_Process_Complete__c' => true,
                'Billing_Address__Latitude__s' => 435324.34,
                'Billing_Address__Longitude__s' => '432323.34',
            'CloseDate' => String.valueOf(Date.today().addDays(60))
        };
        
        Test.startTest();
        Opportunity updatedOpp = OpportunitySubmitforApprovalCtrl.updateOpportunity(fieldValues, testOpp.Id);
        OpportunitySubmitforApprovalCtrl.ToastResponse result = OpportunitySubmitforApprovalCtrl.oppSubmitforApproval(null);
        Test.stopTest();
    }
    
    @isTest
    static void testSubmitForApproval() {
        Opportunity testOpp = [SELECT Id FROM Opportunity LIMIT 1];
        
        // Create an approval process test context
        Test.startTest();
        OpportunitySubmitforApprovalCtrl.ToastResponse result = OpportunitySubmitforApprovalCtrl.oppSubmitforApproval(testOpp.Id);
        Test.stopTest();
        
    }
    
    @isTest
    static void testSubmitForApprovalInfo() {
        Opportunity testOpp = [SELECT Id FROM Opportunity LIMIT 1];
        
        // Create an approval process test context
        Test.startTest();
        OpportunitySubmitforApprovalCtrl.ToastResponse result = OpportunitySubmitforApprovalCtrl.oppSubmitforApproval(testOpp.Id);
        OpportunitySubmitforApprovalCtrl.ToastResponse result1 = OpportunitySubmitforApprovalCtrl.oppSubmitforApproval(testOpp.Id);
        Test.stopTest();
        
    }
}