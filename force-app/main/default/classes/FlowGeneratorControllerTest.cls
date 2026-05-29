/**@@
#APEX CLASS NAME       :   FlowGeneratorControllerTest
#DESCRIPTION           :   This is test class for FlowGeneratorController (Apex Class).
@@**/
@IsTest
private class FlowGeneratorControllerTest {
    
    // Mock response to simulate a successful Tooling API Flow creation
    private class ToolingApiMock implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest req) {
            HttpResponse res = new HttpResponse();
            res.setHeader('Content-Type', 'application/json');
            res.setBody('{"id":"12345","success":true,"errors":[]}');
            res.setStatusCode(201);
            return res;
        }
    }

    @IsTest
    static void testGetSObjectNames() {
        Test.startTest();
        List<String> sObjects = FlowGeneratorController.getSObjectNames();
        Test.stopTest();
        
        System.assertNotEquals(null, sObjects, 'Result should not be null');
        System.assert(sObjects.contains('Account'), 'Should include Account in creatable & updateable sObjects');
    }

    @IsTest
    static void testCreateFlow_Success() {
        Test.setMock(HttpCalloutMock.class, new ToolingApiMock());
        Test.startTest();
        String result = FlowGeneratorController.createFlow('SBQQ__QuoteLine__c');
        Test.stopTest();

        System.debug('CreateFlow Result: ' + result);
        System.assert(result.contains('Flow created successfully'), 'Expected success message');
    }
}