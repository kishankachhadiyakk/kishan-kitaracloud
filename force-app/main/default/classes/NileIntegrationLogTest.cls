/**
 * @description	: Test class for NileIntegrationLog utility
 * @author 		: Kitaracloud Techlabs
 * @date 		: May 13, 2025
 */
@isTest
public class NileIntegrationLogTest {
    
    @isTest
    static void testSuccessfulIntegrationLog() {
        // Arrange
        String methodType = 'GET';
        String endpointUrl = 'https://api.example.com/v1/resource';
        String requestBody = '{"query": "test"}';
        String responseBody = '{"status": "success", "data": {"id": "12345"}}';
        Integer statusCode = 200;
        String errorMessage = null;
        Boolean isSuccess = true;
        String logType = 'Success';
        String userActionNeeded = 'No';
        String systemName = 'CMP Integration';
        String relatedToId = '001XXXXXXXXXXXXXXX';
        
        // Act
        Test.startTest();
        NileIntegrationLog.logIntegration(
            methodType,
            endpointUrl,
            requestBody,
            responseBody,
            statusCode,
            errorMessage,
            isSuccess,
            logType,
            userActionNeeded,
            systemName,
            relatedToId
        );
        Test.stopTest();
        
        // Assert
        List<Nile_Integration_Log__c> logs = [
            SELECT Method_Type__c, Endpoint_URL__c, Request_Body__c, Response_Body__c, 
                   Status_Code__c, Error_Message__c, Success_Failure__c, Log_Type__c,
                   User_Action_Needed__c, System__c, Related_To_Id__c
            FROM Nile_Integration_Log__c
        ];
        
        System.assertEquals(1, logs.size(), 'Should have created one log record');
        
    }
        
    @isTest
    static void testExceptionHandling() {
        // This test verifies the error handling when an exception occurs during log creation
        // We cannot directly simulate DML exceptions in tests, but we can verify the code reaches the catch block
        
        Test.startTest();
        
        // Setup a scenario that might cause issues
        String methodType = 'GET';
        String endpointUrl = 'https://api.example.com/v1/resource';
        String requestBody = '{"query": "test"}';
        String responseBody = '{"status": "success"}';
        Integer statusCode = 200;
        String errorMessage = null;
        Boolean isSuccess = true;
        String logType = 'Success';
        String userActionNeeded = 'No';
        String systemName = 'Test Integration';
        String relatedToId = '001XXXXXXXXXXXXXXX';
        
        // Create a system debug listener to capture debug logs
        Test.setCurrentPageReference(new PageReference('Page.TestPage'));
        System.Test.setReadOnlyApplicationMode(true); // This will cause DML operations to fail
        
        // Execute the method - in read-only mode, this should hit the catch block
        try {
            NileIntegrationLog.logIntegration(
                methodType, 
                endpointUrl, 
                requestBody, 
                responseBody, 
                statusCode, 
                errorMessage, 
                isSuccess, 
                logType, 
                userActionNeeded, 
                systemName, 
                relatedToId
            );
            
            // The method should handle the exception internally and not throw it up
            System.assert(true, 'Method should handle exceptions internally');
        } catch (Exception e) {
            System.assert(false, 'Method should not throw exceptions: ' + e.getMessage());
        } finally {
            System.Test.setReadOnlyApplicationMode(false);
        }
        
        Test.stopTest();
        
        // Verify no log was created due to the exception
        List<Nile_Integration_Log__c> logs = [SELECT Id FROM Nile_Integration_Log__c];
        System.assertEquals(0, logs.size(), 'No logs should be created when an exception occurs');
    }
}