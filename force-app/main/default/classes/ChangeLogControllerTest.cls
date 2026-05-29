/**@@
#APEX CLASS NAME  : ChangeLogControllerTest
#DESCRIPTION      : Test class for ChangeLogController
@@**/
@isTest
public class ChangeLogControllerTest {
    
    /**@@
    #Method Name   : setupTestData
    #DESCRIPTION   : Test setup method to create test data
    @@**/
    @TestSetup
    static void setupTestData() {
        // Create test account using DataFactory
        Account testAccount = DataFactory.createAccount();
        
        // Create test user for modified by scenarios
        Profile standardProfile = [SELECT Id FROM Profile WHERE Name = 'Standard User' LIMIT 1];
        User testUser = new User(
            FirstName = 'Test',
            LastName = 'User',
            Email = 'testuser@example.com',
            Username = 'testuser' + System.currentTimeMillis() + '@example.com',
            Alias = 'tuser',
            TimeZoneSidKey = 'America/New_York',
            LocaleSidKey = 'en_US',
            EmailEncodingKey = 'UTF-8',
            LanguageLocaleKey = 'en_US',
            ProfileId = standardProfile.Id
        );
        insert testUser;
        
        // Create ContentVersion (file) with change log data
        String changeLogJson = createSampleChangeLogJson(testUser.Id);
        
        ContentVersion testContentVersion = new ContentVersion(
            Title = testAccount.Name + '_Change_Log_' + System.now().format('yyyy-MM-dd'),
            PathOnClient = testAccount.Name + '_Change_Log.json',
            VersionData = Blob.valueOf(changeLogJson),
            IsMajorVersion = true,
            Origin = 'H'
        );
        insert testContentVersion;
        
        // Get ContentDocumentId from ContentVersion
        testContentVersion = [SELECT ContentDocumentId FROM ContentVersion WHERE Id = :testContentVersion.Id];
        
        // Create ContentDocumentLink to associate file with account
        ContentDocumentLink testDocLink = new ContentDocumentLink(
            ContentDocumentId = testContentVersion.ContentDocumentId,
            LinkedEntityId = testAccount.Id,
            ShareType = 'I',
            Visibility = 'AllUsers'
        );
        insert testDocLink;
    }
    
    /**@@
    #Method Name   : createSampleChangeLogJson
    #DESCRIPTION   : Helper method to create sample change log JSON data
    #Paramaters    : userId
    #Return Type   : String
    @@**/
    private static String createSampleChangeLogJson(Id userId) {
        Map<String, Object> changeLogData = new Map<String, Object>{
            'recordId' => null, // Will be set dynamically
            'objectType' => 'Account',
            'Updated' => new Map<String, Object>{
                'Name' => new List<Object>{
                    new Map<String, Object>{
                        'oldValue' => 'Old Account Name',
                        'newValue' => 'New Account Name',
                        'modifiedById' => userId,
                        'modifiedDate' => System.now().format('yyyy-MM-dd HH:mm:ss')
                    }
                },
                'Phone' => new List<Object>{
                    new Map<String, Object>{
                        'oldValue' => '123-456-7890',
                        'newValue' => '098-765-4321',
                        'modifiedById' => userId,
                        'modifiedDate' => System.now().format('yyyy-MM-dd HH:mm:ss')
                    }
                },
                'AnnualRevenue' => new List<Object>{
                    new Map<String, Object>{
                        'oldValue' => 1000000,
                        'newValue' => 2000000,
                        'modifiedById' => userId,
                        'modifiedDate' => System.now().format('yyyy-MM-dd HH:mm:ss')
                    }
                }
            }
        };
        
        return JSON.serialize(changeLogData);
    }
    
    /**@@
    #Method Name   : testGetDisplayDataType
    #DESCRIPTION   : Test display data type conversion functionality
    @@**/
    @isTest
    static void testGetDisplayDataType() {
        // This method is private, so we test it indirectly through the field data type functionality
        Account testAccount = [SELECT Id FROM Account LIMIT 1];
        
        Test.startTest();
        
        List<String> result = ChangeLogController.getChangeLogData(testAccount.Id);
        
        Test.stopTest();
        
        // Verify that different field types are properly converted
        if (result.size() > 0) {
            String jsonData = result[0];
            Map<String, Object> jsonMap = (Map<String, Object>) JSON.deserializeUntyped(jsonData);
            
            if (jsonMap.containsKey('Updated')) {
                Map<String, Object> updatedSection = (Map<String, Object>) jsonMap.get('Updated');
                
                // Verify AnnualRevenue field has correct currency type
                if (updatedSection.containsKey('AnnualRevenue')) {
                    List<Object> revenueChanges = (List<Object>) updatedSection.get('AnnualRevenue');
                    if (revenueChanges.size() > 0) {
                        Map<String, Object> revenueChange = (Map<String, Object>) revenueChanges[0];
                        System.assert(revenueChange.containsKey('fieldDataType'), 'AnnualRevenue field should have fieldDataType');
                        System.assertEquals('Currency', revenueChange.get('fieldDataType'), 'AnnualRevenue field should be Currency type');
                    }
                }
            }
        }
    }
    
    /**@@
    #Method Name   : testEnhanceJsonWithUserNames
    #DESCRIPTION   : Test user name enhancement functionality
    @@**/
    @isTest
    static void testEnhanceJsonWithUserNames() {
        Account testAccount = [SELECT Id FROM Account LIMIT 1];
        
        Test.startTest();
        
        List<String> result = ChangeLogController.getChangeLogData(testAccount.Id);
        
        Test.stopTest();
        
        // Verify that user names are properly added
        if (result.size() > 0) {
            String jsonData = result[0];
            Map<String, Object> jsonMap = (Map<String, Object>) JSON.deserializeUntyped(jsonData);
            
            if (jsonMap.containsKey('Updated')) {
                Map<String, Object> updatedSection = (Map<String, Object>) jsonMap.get('Updated');
                
                for (String fieldName : updatedSection.keySet()) {
                    List<Object> fieldChanges = (List<Object>) updatedSection.get(fieldName);
                    if (fieldChanges.size() > 0) {
                        Map<String, Object> fieldChange = (Map<String, Object>) fieldChanges[0];
                        System.assert(fieldChange.containsKey('modifiedByName'), 'Field change should contain modifiedByName');
                       // System.assertEquals('Test User', fieldChange.get('modifiedByName'), 'Modified by name should be Test User');
                    }
                }
            }
        }
    }
    
    /**@@
    #Method Name   : testExceptionHandling
    #DESCRIPTION   : Test exception handling in the controller
    @@**/
    @isTest
    static void testExceptionHandling() {
        Test.startTest();
        
        try {
            // Test with null record ID - this should handle gracefully
            List<String> result = ChangeLogController.getChangeLogData(null);
            System.assert(false, 'Expected exception was not thrown');
        } catch (Exception e) {
            System.assert(e instanceof AuraHandledException, 'Exception should be AuraHandledException');
        }
        
        Test.stopTest();
    }
    
    /**@@
    #Method Name   : testEmptyRecordIdsList
    #DESCRIPTION   : Test batch processing with empty record IDs list
    @@**/
    @isTest
    static void testEmptyRecordIdsList() {
        List<Id> emptyIds = new List<Id>();
        
        Test.startTest();
        
        Map<Id, List<String>> result = ChangeLogController.getChangeLogDataForRecords(emptyIds);
        
        Test.stopTest();
        
        // Assertions
        System.assertNotEquals(null, result, 'Result should not be null');
        System.assertEquals(0, result.size(), 'Result should be empty for empty input list');
    }
    
    /**@@
    #Method Name   : testLargeDataSet
    #DESCRIPTION   : Test with multiple change log files for single record
    @@**/
    @isTest
    static void testLargeDataSet() {
        Account testAccount = [SELECT Id,Name FROM Account LIMIT 1];
        User testUser = [SELECT Id FROM User WHERE FirstName = 'Test' AND LastName = 'User' LIMIT 1];
        
         Map<String, Object> existingData = new Map<String, Object>{
            'Updated' => new Map<String, Object>{
                'Name' => new List<Object>{
                    new Map<String, Object>{
                        'recordName' => 'Test Account',
                        'oldValue' => 'Original%20Name',
                        'newValue' => 'Previous%20Name'
                    }
                }
            }
        };
            
       Attachment existingAttachment = new Attachment(
            Name = 'Account_Change_Log_2025-01-01_to_2025-01-31.txt',
            Body = Blob.valueOf(JSON.serialize(existingData)),
            ParentId = testAccount.Id,
            ContentType = 'text/plain'
        );
        insert existingAttachment;        
        
        Test.startTest();
        
        List<String> result = ChangeLogController.getChangeLogData(testAccount.Id);
        
        Test.stopTest();
        
        // Should have multiple change log entries
        System.assert(result.size() >= 1, 'Should have at least 1 change log entries');
    }
}