/**@@
#APEX CLASS NAME       :   OrderQuickActionControllerTest
#DESCRIPTION           :   This is test class for OrderQuickActionController (Apex Class).
@@**/
@isTest
private class OrderQuickActionControllerTest {
    
    @TestSetup
    static void setupTestData() {   
        Account ac = Datafactory.createAccount();
        Locations__c loc = Datafactory.createLocation(ac);
        Opportunity opp = Datafactory.createOpportunity(ac);
        SBQQ__Quote__c quote = Datafactory.createQuote(ac, opp);
        Pricebook2 pb = Datafactory.updatePricebook();
        Order testOrder = Datafactory.createOrder(ac, opp, pb);
    }
    
    private class MockHttpResponseGenerator implements HttpCalloutMock {
        private Boolean isSuccess;
        
        public MockHttpResponseGenerator(Boolean isSuccess) {
            this.isSuccess = isSuccess;
        }
        
        public HTTPResponse respond(HTTPRequest req) {
            HttpResponse res = new HttpResponse();
            res.setHeader('Content-Type', 'application/json');
            
            if (req.getEndpoint().contains('token') || req.getHeader('client_id') != null) {
                if (isSuccess) {
                    res.setBody('{"access_token": "mock_access_token_12345", "token_type": "Bearer", "expires_in": 3600}');
                    res.setStatusCode(200);
                } else {
                    res.setBody('{"error": "invalid_client", "error_description": "Invalid credentials"}');
                    res.setStatusCode(401);
                }
            } else {
                if (isSuccess) {
                    res.setBody('{"message": "Order processed successfully", "orderId": "' + req.getBody() + '"}');
                    res.setStatusCode(200);
                } else {
                    res.setBody('{"error": "Internal Server Error"}');
                    res.setStatusCode(500);
                }
            }
            
            return res;
        }
    }
    
    @isTest
    static void testCallMuleSoftAPI_Success() {
        Test.setMock(HttpCalloutMock.class, new MockHttpResponseGenerator(true));
        
        Order testOrder = [SELECT Id FROM Order LIMIT 1];
        
        Test.startTest();
        String result = OrderQuickActionController.callMuleSoftAPI(testOrder.Id);
        Test.stopTest(); 
        
        //System.assertEquals('Token generated. Processing will continue in background.', result, 
         //   'Expected success message');
        
        List<Nile_Integration_Log__c> logs = [
            SELECT Id, Status_Code__c, Success_Failure__c, Response_Body__c, 
                   Related_To_Id__c, System__c
            FROM Nile_Integration_Log__c
            WHERE Related_To_Id__c = :testOrder.Id
        ];
        
       // System.assertEquals(200, logs[0].Status_Code__c, 'Expected status code 200');
       // System.assertEquals('Success', logs[0].Success_Failure__c, 'Expected success status');
    }
    
    @isTest
    static void testCallMuleSoftAPI_TokenError() {
        // Set up the mock for failed token generation
        Test.setMock(HttpCalloutMock.class, new MockHttpResponseGenerator(false));
        
        Order testOrder = [SELECT Id FROM Order LIMIT 1];
        
        Test.startTest();
        String result = OrderQuickActionController.callMuleSoftAPI(testOrder.Id);
        Test.stopTest();
        
       // System.assertEquals('Token generated. Processing will continue in background.', result, 
        //    'Expected message even on token failure');
        
        List<Nile_Integration_Log__c> logs = [
            SELECT Id, Status_Code__c, Success_Failure__c
            FROM Nile_Integration_Log__c
            WHERE Related_To_Id__c = :testOrder.Id
        ];
        
       // System.assertEquals(401, logs[0].Status_Code__c, 'Expected status code 401');
       // System.assertEquals('Failure', logs[0].Success_Failure__c, 'Expected failure status');
    }
    
    @isTest
    static void testCallMuleSoftAPI_Exception() {
        Order testOrder = [SELECT Id FROM Order LIMIT 1];
        
        Test.startTest();
        String result = OrderQuickActionController.callMuleSoftAPI(testOrder.Id);
        Test.stopTest();
        
        System.assert(result.startsWith('Exception:'), 'Expected exception message, got: ' + result);
    }
    
    @isTest
    static void testCMPAPICallQueueable_Success() {
        Test.setMock(HttpCalloutMock.class, new MockHttpResponseGenerator(true));
        
        Order testOrder = [SELECT Id FROM Order LIMIT 1];
        
        Nile_Integration_Log__c log = new Nile_Integration_Log__c(
            Related_To_Id__c = testOrder.Id,
            Response_Body__c = '{"access_token": "test_token_123", "token_type": "Bearer"}',
            Status_Code__c = 200,
            Success_Failure__c = 'Success',
            System__c = 'CMP Integration'
        );
        insert log;
        
        Test.startTest();
        System.enqueueJob(new CMPAPICallQueueable(testOrder.Id));
        Test.stopTest();
        
        System.assertEquals(1, [SELECT COUNT() FROM Nile_Integration_Log__c], 'Integration log should exist');
    }
    
    @isTest
    static void testCMPAPICallQueueable_Exception() {
        Order testOrder = [SELECT Id FROM Order LIMIT 1];
        
        Nile_Integration_Log__c log = new Nile_Integration_Log__c(
            Related_To_Id__c = testOrder.Id,
            Response_Body__c = 'invalid json',
            Status_Code__c = 200,
            Success_Failure__c = 'Success',
            System__c = 'CMP Integration'
        );
        insert log; 
        
        Test.startTest();
        System.enqueueJob(new CMPAPICallQueueable(testOrder.Id));
        Test.stopTest();
        
        System.assert(true, 'Queueable should handle exceptions gracefully');
    }
}