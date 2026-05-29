/**@@
#APEX CLASS NAME  : FlowExceptionLogTest
#DESCRIPTION      : This Apex Class is test class for (FlowExceptionLog).
#Created By       : Kishan Kacchadiya.
@@**/
@IsTest
private class FlowExceptionLogTest {
    @TestSetup
    static void setupTestData() {
        // Create test user with profile and role
        Profile p = [SELECT Id FROM Profile WHERE Name = 'Standard User' LIMIT 1];
        UserRole r = new UserRole(Name = 'Test Role');
        insert r;
        
        User testUser = new User(
            Username = 'test.user' + DateTime.now().getTime() + '@test.com',
            LastName = 'Test',
            Email = 'test.user@test.com',
            Alias = 'tuser',
            TimeZoneSidKey = 'America/Los_Angeles',
            LocaleSidKey = 'en_US',
            EmailEncodingKey = 'UTF-8',
            ProfileId = p.Id,
            UserRoleId = r.Id,
            LanguageLocaleKey = 'en_US'
        );
        insert testUser;
    }
    
    @IsTest
    static void testCreateExceptionLog() {
        User testUser = [SELECT Id FROM User WHERE Username LIKE 'test.user%' LIMIT 1];
        
        System.runAs(testUser) {
            // Create test request
            FlowExceptionLog.Request req = new FlowExceptionLog.Request();
            req.FlowAPIName = 'Test_Flow';
            req.LogEntryMessage = 'Test Log Entry';
            req.FlowFaultMessage = 'Test Flow Fault';
            req.RecordID = 'TEST123';
            
            Test.startTest();
            
            // Execute the method
            FlowExceptionLog.createExceptionLog(new List<FlowExceptionLog.Request>{req});
            
            Test.stopTest();
            
            // Verify the log creation
            Nilesecure_Exception_Logs__c log = [
                SELECT Id, FlowLabel__c, ExceptionMessage__c, LoggedByUsername__c,
                       ProfileId__c, ProfileName__c, UserRoleId__c, UserRoleName__c,
                       UserType__c, Locale__c, TimeZoneName__c, UserLicenseId__c,
                       UserLicenseName__c, UserLicenseDefinitionKey__c, SessionId__c,
                       SessionType__c, SessionSecurityLevel__c, SourceIp__c,
                       LoginHistoryId__c, LoginType__c, LoginApplication__c,
                       LoginPlatform__c, LoginBrowser__c
                FROM Nilesecure_Exception_Logs__c
                LIMIT 1
            ];
            
            // Assert basic fields
            System.assertNotEquals(null, log.Id, 'Exception log should be created');
            System.assertEquals('Test_Flow', log.FlowLabel__c, 'Flow label should match');
            System.assertEquals('Test Flow Fault', log.ExceptionMessage__c, 'Exception message should match');
            
            // Assert user-related fields
            System.assertNotEquals(null, log.LoggedByUsername__c, 'Username should be populated');
            System.assertNotEquals(null, log.ProfileId__c, 'Profile ID should be populated');
            System.assertNotEquals(null, log.UserRoleId__c, 'User Role ID should be populated');
            System.assertEquals('en_US', log.Locale__c, 'Locale should match');
            System.assertEquals('America/Los_Angeles', log.TimeZoneName__c, 'Timezone should match');
            
            // Assert session-related fields are populated (if available in test context)
            if (log.SessionId__c != null) {
                System.assertNotEquals(null, log.SessionType__c, 'Session type should be populated');
                System.assertNotEquals(null, log.SessionSecurityLevel__c, 'Session security level should be populated');
            }
        }
    }
        
}