/**@@
#APEX CLASS NAME       :   ContactCreationControllerTest
#DESCRIPTION           :   This is test class for ContactCreationController(Apex Class).
@@**/
@isTest
public class ContactCreationControllerTest {
    /**
     * Create Test data
     */
    @TestSetup
    static void setupTestData() {
        Account testAccount = Datafactory.createAccount();
        testAccount.Name = 'Test End Customer Account';
        update testAccount;
        
        /*Account partnerAccount = Datafactory.createAccount();
        partnerAccount.Name = 'Test Partner Customer Account';
        update partnerAccount;*/
    }
    
    @isTest
    static void testGetFieldSetFields() {
        // Create test data
        Account testAccount = [Select Id from Account Limit 1];
        
        // Create a test field set on Opportunity
        Test.startTest();
        List<ContactCreationController.FieldDetail> fieldDetails = 
            ContactCreationController.getFieldSetFields('Contact');
        Test.stopTest();
        
        // Assertions
        System.assertNotEquals(null, fieldDetails, 'Field details should not be null');
        System.assert(!fieldDetails.isEmpty(), 'Field details list should not be empty');
    }
    
    
    @isTest
    static void testCreateContactEndCustomer() {
        Account testAccount = [SELECT Id FROM Account WHERE Name = 'Test End Customer Account' LIMIT 1];
        
        Map<String, Object> fieldValues = new Map<String, Object>{
            'LastName' => 'Test Contact',
            'FirstName' => 'End Customer',
            'Contact_Type__c' => 'End Customer',
            'AccountId' => testAccount.Id,
            'Email' => 'test@example.com'
        };
        
        Test.startTest();
        try {
            Contact newContact = ContactCreationController.createContact(fieldValues);
            System.assertNotEquals(null, newContact.Id, 'Contact should be created');
            System.assertEquals('End Customer', newContact.Contact_Type__c, 'Contact type should match');
            System.assertEquals(testAccount.Id, newContact.AccountId, 'Account ID should match');
        } catch (Exception e) {
            System.assert(false, 'No exception should be thrown: ' + e.getMessage());
        }
        Test.stopTest();
    }
    
    @isTest
    static void testGetPicklistValues() {
        Test.startTest();
        List<Map<String, String>> picklistValues = ContactCreationController.getPicklistValues('Contact', 'Contact_Type__c');
        Test.stopTest();
        
        System.assertNotEquals(null, picklistValues, 'Should return picklist values');
        System.assert(!picklistValues.isEmpty(), 'Picklist values should not be empty');
    }
    
    @isTest
    static void testRetriveFieldsApiName() {
        Test.startTest();
        List<String> fieldApiNames = ContactCreationController.retriveFieldsApiName('Contact');
        Test.stopTest();        
    } 
    
    @isTest
    static void testRetrieveNewCreatedRecord() {
        Account acc = [SELECT Id FROM Account WHERE Name = 'Test End Customer Account' LIMIT 1];
        Contact testContact = Datafactory.createContact(acc);
        
        Test.startTest();
        sObject retrievedRecord = ContactCreationController.retrieveNewCreatedRecord('Contact', testContact.Id);
        Test.stopTest();
        
        System.assertEquals(testContact.Id, retrievedRecord.get('Id'));
    }
    
    @isTest
    static void testRetrieveNewCreatedRecordInvalid() {
        Test.startTest();
        sObject retrievedRecord = ContactCreationController.retrieveNewCreatedRecord('InvalidObject', 'InvalidId');
        Test.stopTest();
        
        System.assertEquals(null, retrievedRecord, 'Should return null for invalid object');
    }
    
}// End Of Class