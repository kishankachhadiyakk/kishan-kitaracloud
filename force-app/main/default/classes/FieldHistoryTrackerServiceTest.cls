/**@@
#APEX CLASS NAME       :   FieldHistoryTrackerServiceTest
#DESCRIPTION           :   This is test class for FieldHistoryTrackerService (Apex Class).
@@**/
@IsTest
private class FieldHistoryTrackerServiceTest {
    
    @TestSetup
    static void setupData() {
        // Create a test Account
        Account testAccount = DataFactory.createAccount();
    }
    
    @IsTest
    static void testLogRecordChanges_Success() {
        // Fetch the test account
        Account existing = [SELECT Id, Name FROM Account LIMIT 1];
        Account oldRec = existing.clone(false, true, true, true);
        oldRec.Name = 'Old Account Name';
        oldRec.Id = existing.Id;
        Account newRec = existing.clone(false, true, true, true);
        newRec.Name = 'Updated Account Name';
        newRec.Id = existing.Id;
        
        // Create LogChangeRequest
        FieldHistoryTrackerService.LogChangeRequest request = new FieldHistoryTrackerService.LogChangeRequest();
        request.objectApiName = 'Account';
        request.newRecords = new List<SObject>{ newRec };
        request.oldRecords = new List<SObject>{ oldRec };
        
        Test.startTest();
        List<FieldHistoryTrackerService.LogChangeResponse> responses = FieldHistoryTrackerService.logRecordChanges(new List<FieldHistoryTrackerService.LogChangeRequest>{ request });
        Test.stopTest();
        
        System.assertEquals(1, responses.size(), 'Should return one response');
        System.assertEquals(true, responses[0].isSuccess, 'Response should indicate success');
    }
    
    @IsTest
    static void testLogRecordChanges_NoChanges() {
        // Fetch the test account
        Account acc = [SELECT Id, Name FROM Account LIMIT 1];
        Account unchanged = acc.clone(false, true, true, true);
        unchanged.Id = acc.Id;
        
        FieldHistoryTrackerService.LogChangeRequest request = new FieldHistoryTrackerService.LogChangeRequest();
        request.objectApiName = 'Account';
        request.newRecords = new List<SObject>{ unchanged };
        request.oldRecords = new List<SObject>{ unchanged };
        
        Test.startTest();
        List<FieldHistoryTrackerService.LogChangeResponse> responses = FieldHistoryTrackerService.logRecordChanges(new List<FieldHistoryTrackerService.LogChangeRequest>{ request });
        Test.stopTest();
        
        System.assertEquals(1, responses.size());
        System.assertEquals(true, responses[0].isSuccess, 'Should still return success');
    }
    
    @IsTest
    static void testGetFieldLabelValid() {
        String objectApiName = 'Account';
        String fieldApiName = 'Name';
        
        String label = FieldHistoryTrackerService.getFieldLabel(objectApiName, fieldApiName);
        
        System.assertEquals('Account Name', label, 'Should return the correct field label');
    }
    
    @IsTest
    static void testGetFieldLabel_InvalidObject() {
        String objectApiName = 'InvalidObject__c';
        String fieldApiName = 'Name';
        
        String label = FieldHistoryTrackerService.getFieldLabel(objectApiName, fieldApiName);
        
        System.assertEquals('Name', label, 'Should return field API name when object is invalid');
    }
    
    @IsTest
    static void testGetFieldLabel_InvalidField() {
        String objectApiName = 'Account';
        String fieldApiName = 'InvalidField__c';
        
        String label = FieldHistoryTrackerService.getFieldLabel(objectApiName, fieldApiName);
        
        System.assertEquals('InvalidField__c', label, 'Should return field API name when field is invalid');
    }
    
    @IsTest
    static void testLogRecordChanges_ExceptionHandling() {
        // Create a bad request to trigger an exception
        FieldHistoryTrackerService.LogChangeRequest request = new FieldHistoryTrackerService.LogChangeRequest();
        request.objectApiName = null;
        
        Test.startTest();
        List<FieldHistoryTrackerService.LogChangeResponse> responses = FieldHistoryTrackerService.logRecordChanges(new List<FieldHistoryTrackerService.LogChangeRequest>{ request });
        Test.stopTest();
        
        System.assertEquals(1, responses.size());
    }
    
    @IsTest
    static void testFieldHistoryTrackerQueueable_NewAttachment() {
        // Fetch the test account
        Account testAccount = [SELECT Id, Name FROM Account LIMIT 1];
        
        // Prepare test data for the queueable
        Map<String, Object> changeEntry = new Map<String, Object>{
            'recordName' => 'Test Account',
            'parentId' => testAccount.Id,
            'fieldLabel' => 'Account Name',
            'oldValue' => 'Old%20Name',
            'newValue' => 'New%20Name',
            'modifiedDateTime' => '01/15/2025 10:30:00',
            'modifiedById' => UserInfo.getUserId()
        };
        
        Map<String, Object> fieldChanges = new Map<String, Object>{
            'Name' => new List<Map<String, Object>>{ changeEntry }
        };
        
        Map<Id, Map<String, Object>> recordData = new Map<Id, Map<String, Object>>{
            testAccount.Id => fieldChanges
        };
        
        Test.startTest();
        FieldHistoryTrackerQueueable queueable = new FieldHistoryTrackerQueueable(
            recordData, 
            'Account', 
            'Account_Change_Log_2025-01-01_to_2025-01-31',
            3
        );
        System.enqueueJob(queueable);
        Test.stopTest();
        
        // Verify attachment was created
        List<Attachment> attachments = [SELECT Id, Name, ParentId FROM Attachment WHERE ParentId = :testAccount.Id];
        System.assertEquals(1, attachments.size(), 'Should create one attachment');
        System.assert(attachments[0].Name.startsWith('Account_Change_Log_'), 'Attachment name should start with correct prefix');
    }
    
    @IsTest
    static void testFieldHistoryTrackerQueueable_UpdateExistingAttachment() {
        // Fetch the test account
        Account testAccount = [SELECT Id, Name FROM Account LIMIT 1];
        
        // Create an existing attachment with JSON data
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
        
        // Prepare new change data
        Map<String, Object> newChangeEntry = new Map<String, Object>{
            'recordName' => 'Test Account',
            'parentId' => testAccount.Id,
            'fieldLabel' => 'Account Name',
            'oldValue' => 'Previous%20Name',
            'newValue' => 'Latest%20Name',
            'modifiedDateTime' => '01/16/2025 11:00:00',
            'modifiedById' => UserInfo.getUserId()
        };
        
        Map<String, Object> newFieldChanges = new Map<String, Object>{
            'Name' => new List<Map<String, Object>>{ newChangeEntry }
        };
        
        Map<Id, Map<String, Object>> recordData = new Map<Id, Map<String, Object>>{
            testAccount.Id => newFieldChanges
        };
        
        Test.startTest();
        FieldHistoryTrackerQueueable queueable = new FieldHistoryTrackerQueueable(
            recordData, 
            'Account', 
            'Account_Change_Log_2025-01-01_to_2025-01-31',
            3
        );
        System.enqueueJob(queueable);
        Test.stopTest();
        
        // Verify attachment was updated (should still be only 1)
        List<Attachment> attachments = [SELECT Id, Name, Body FROM Attachment WHERE ParentId = :testAccount.Id];
        System.assertEquals(1, attachments.size(), 'Should still have only one attachment');
        
        // Verify the content was merged
        String updatedContent = attachments[0].Body.toString();
        Map<String, Object> parsedContent = (Map<String, Object>) JSON.deserializeUntyped(updatedContent);
        Map<String, Object> updatedSection = (Map<String, Object>) parsedContent.get('Updated');
        List<Object> nameChanges = (List<Object>) updatedSection.get('Name');
        
        System.assertEquals(2, nameChanges.size(), 'Should have merged both changes');
    }
    
    // Tests for FieldHistoryTrackerService private methods (requires @TestVisible annotation)
    @IsTest
    static void testParseExistingJsonContent_ValidJson() {
        Map<String, Object> testData = new Map<String, Object>{
            'Updated' => new Map<String, Object>{
                'Name' => new List<Object>()
            }
        };
        Blob jsonBlob = Blob.valueOf(JSON.serialize(testData));
        
        Map<String, Object> result = FieldHistoryTrackerService.parseExistingJsonContent(jsonBlob);
        
        System.assert(result.containsKey('Updated'), 'Should parse JSON correctly');
    }
    
    @IsTest
    static void testParseExistingJsonContent_InvalidJson() {
        Blob invalidJsonBlob = Blob.valueOf('invalid json content');
        
        Map<String, Object> result = FieldHistoryTrackerService.parseExistingJsonContent(invalidJsonBlob);
        
        System.assert(result.isEmpty(), 'Should return empty map for invalid JSON');
    }
    
    @IsTest
    static void testParseExistingJsonContent_NullBlob() {
        Map<String, Object> result = FieldHistoryTrackerService.parseExistingJsonContent(null);
        
        System.assert(result.isEmpty(), 'Should return empty map for null blob');
    }
    
    @IsTest
    static void testMergeChanges_ExistingData() {
        Map<String, Object> existingData = new Map<String, Object>{
            'Updated' => new Map<String, Object>{
                'Name' => new List<Object>{
                    new Map<String, Object>{'oldValue' => 'old1'}
                }
            }
        };
        
        Map<String, List<Map<String, Object>>> newChanges = new Map<String, List<Map<String, Object>>>{
            'Name' => new List<Map<String, Object>>{
                new Map<String, Object>{'oldValue' => 'old2'}
            }
        };
        
        Map<String, Object> result = FieldHistoryTrackerService.mergeChanges(existingData, newChanges);
        
        Map<String, Object> updatedSection = (Map<String, Object>) result.get('Updated');
        List<Object> nameChanges = (List<Object>) updatedSection.get('Name');
        System.assertEquals(2, nameChanges.size(), 'Should merge existing and new changes');
    }
    
    @IsTest
    static void testMergeChanges_NullExistingData() {
        Map<String, List<Map<String, Object>>> newChanges = new Map<String, List<Map<String, Object>>>{
            'Name' => new List<Map<String, Object>>{
                new Map<String, Object>{'oldValue' => 'test'}
            }
        };
        
        Map<String, Object> result = FieldHistoryTrackerService.mergeChanges(null, newChanges);
        
        System.assert(result.containsKey('Updated'), 'Should create Updated section');
        Map<String, Object> updatedSection = (Map<String, Object>) result.get('Updated');
        System.assert(updatedSection.containsKey('Name'), 'Should add new field changes');
    }
    
    @IsTest
    static void testMergeChanges_NewField() {
        Map<String, Object> existingData = new Map<String, Object>{
            'Updated' => new Map<String, Object>{
                'Name' => new List<Object>{
                    new Map<String, Object>{'oldValue' => 'old1'}
                }
            }
        };
        
        Map<String, List<Map<String, Object>>> newChanges = new Map<String, List<Map<String, Object>>>{
            'Phone' => new List<Map<String, Object>>{
                new Map<String, Object>{'oldValue' => 'phone1'}
            }
        };
        
        Map<String, Object> result = FieldHistoryTrackerService.mergeChanges(existingData, newChanges);
        
        Map<String, Object> updatedSection = (Map<String, Object>) result.get('Updated');
        System.assert(updatedSection.containsKey('Phone'), 'Should add new field');
        System.assert(updatedSection.containsKey('Name'), 'Should preserve existing field');
    }
}