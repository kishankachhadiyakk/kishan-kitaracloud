@isTest
private class ContactUpdateControllerTest {
    
    @testSetup
    static void setupTestData() {
        // Create a test Account & Contact 
        Account testAccount = DataFactory.createAccount();
        Contact testContact = DataFactory.createContact(testAccount);
    }
    
    @isTest
    static void testUpdateContactFields_Success() {
        // Get the inserted contact
        Contact c = [SELECT Id FROM Contact LIMIT 1];
        
        // Prepare a map of fields to update
        Map<String, Object> updates = new Map<String, Object>{
            'Phone' => '098678633',
                'Email' => 'updated@example.com'
                };
                    
                    Test.startTest();
        ContactUpdateController.updateContactFields(c.Id, updates);
        Test.stopTest();
        
        // Verify updates
        Contact updated = [SELECT Phone, Email FROM Contact WHERE Id = :c.Id];
        System.assertEquals('098678633', updated.Phone);
        System.assertEquals('updated@example.com', updated.Email);
    }
    
    @isTest
    static void testGetContactInfo() {
        Contact c = [SELECT Id FROM Contact LIMIT 1];
        
        Test.startTest();
        ContactUpdateController.ContactWithFields result = ContactUpdateController.getContactInfo(c.Id);
        Test.stopTest();
        
        System.assertNotEquals(null, result);
        System.assertNotEquals(null, result.contact);
        System.assert(result.fieldNames.contains('Id'), 'Field names should include Id');
    }
    
    @isTest
    static void testGetFieldTypeInfo() {
        // Define a list of known field API names from the Contact object
        List<String> fieldApiNames = new List<String>{ 'Phone', 'Email', 'FirstName', 'LastName' };
            
            Test.startTest();
        List<ContactUpdateController.FieldInfo> fieldInfos = ContactUpdateController.getFieldTypeInfo(fieldApiNames);
        Test.stopTest();
        
        // Assert that fieldInfos is not null and contains expected number of fields
        System.assertNotEquals(null, fieldInfos, 'fieldInfos should not be null');
        System.assertEquals(fieldApiNames.size(), fieldInfos.size(), 'Should return same number of fields');
        
        // Validate individual field info 
        for (ContactUpdateController.FieldInfo info : fieldInfos) {
            System.assert(fieldApiNames.contains(info.apiName), 'Returned field should be in input list');
            System.assertNotEquals(null, info.fieldType, 'fieldType should not be null');
            System.assertNotEquals(null, info.label, 'label should not be null');
        }
    }
}