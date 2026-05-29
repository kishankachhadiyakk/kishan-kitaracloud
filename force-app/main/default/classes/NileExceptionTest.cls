@isTest
private class NileExceptionTest {
    @isTest
    static void testLogExceptionWithoutRelatedId() {
        Test.startTest();
        try {
            // Intentionally cause an exception
            Integer divide = 1 / 0;
        } catch (Exception e) {
            NileException.logException(e);
        }
        Test.stopTest();
        
        // Verify exception log was created
        List<Nilesecure_Exception_Logs__c> exceptionLogs = [
            SELECT Id, ExceptionMessage__c 
            FROM Nilesecure_Exception_Logs__c
        ];
        System.assertEquals(1, exceptionLogs.size(), 'Exception log should be created');
    }
    
    @isTest
    static void testLogExceptionWithRelatedId() {
        String mockRelatedId = '001xx000003XXXXX'; // Sample Salesforce record ID
        
        Test.startTest();
        try {
            // Create an actual exception instead of using a constructor
            List<String> testList = null;
            Integer size = testList.size(); // This will throw a NullPointerException
        } catch (Exception e) {
            NileException.logException(e, mockRelatedId);
        }
        Test.stopTest();
        
        // Verify exception log was created with related ID
        List<Nilesecure_Exception_Logs__c> exceptionLogs = [
            SELECT Id, Related_To_Id__c 
            FROM Nilesecure_Exception_Logs__c
        ];
        System.assertEquals(1, exceptionLogs.size(), 'Exception log should be created');
        System.assertEquals(mockRelatedId, exceptionLogs[0].Related_To_Id__c, 'Related ID should match');
    }
    
    @isTest
    static void testUserContextAndQueries() {
        Test.startTest();
        try {
            // Simulate an exception in a context with user info
            throw new DmlException('Test DML Exception');
        } catch (Exception e) {
            NileException.logException(e);
        }
        Test.stopTest();
        
        // Additional assertions to verify log details
        List<Nilesecure_Exception_Logs__c> exceptionLogs = [
            SELECT Id, LoggedByUsername__c, ExceptionType__c 
            FROM Nilesecure_Exception_Logs__c
        ];
        System.assertEquals(1, exceptionLogs.size(), 'Exception log should be created');
        System.assertEquals('System.DmlException', exceptionLogs[0].ExceptionType__c, 'Exception type should be logged');
    }
}