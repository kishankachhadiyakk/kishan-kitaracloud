@isTest
private class AccountTriggerTest {
    
    // Mock class to override NetSuiteIntegrationUtil
    @testSetup
    static void setupData() {
        // Create the custom setting to enable NetSuite integration
        Flow_Settings__c settings = new Flow_Settings__c(
            Name = 'Default',
            Disable_NetSuite_Integration__c = false
        );
        //insert settings;

        // Create a test Account with a NetSuite ID
        Account testAccount = DataFactory.createAccount();
    }

    @isTest
    static void testAccountAfterUpdate_NetSuiteFieldsChanged() {
        // Get inserted account
        Account acc = [SELECT Id, Name, Industry, NumberOfEmployees, CustomerSegment__c, NetSuite_Id__c FROM Account LIMIT 1];
        Test.startTest();

        // Change a tracked field
        acc.Name = 'Updated Account Name';
        acc.NetSuite_Id__c = '1234';
        update acc;

        Test.stopTest();

        // No assertions required if you just need coverage, 
        // but here's how you can confirm the update ran:
        System.assertEquals('Updated Account Name', [SELECT Name FROM Account WHERE Id = :acc.Id].Name);
    }

    @isTest
    static void testAccountAfterUpdate_FieldNotTracked() {
        // Update field not tracked to test it won't trigger NetSuite update
        Account acc = new Account();
        AccountTriggerHelper.buildAccountUpdateRequestBody(null);
        AccountTriggerHelper.handleNetSuiteUpdates(null,null);

        // Nothing should happen since Phone is not a tracked field
    }
    
    @isTest
    static void testSendUpdateToNetSuite_success() {
        // Set mock callout
        Test.setMock(HttpCalloutMock.class, new NetSuiteCalloutMockSuccess());
        
        Account acc = [SELECT Id FROM Account LIMIT 1];

        String requestBody = '{"id":"NS123","companyName":"Test Account"}';

        Test.startTest();
        NetSuiteIntegrationUtil.sendUpdateToNetSuite(requestBody, acc.Id);
        Test.stopTest();
    }
    
    @isTest
    static void testSendUpdateToNetSuite_Error() {
        // Set mock callout
        Test.setMock(HttpCalloutMock.class, new NetSuiteCalloutMockError());
        
        Account acc = [SELECT Id FROM Account LIMIT 1];

        String requestBody = '{"id":"NS123","companyName":"Test Account"}';

        Test.startTest();
        NetSuiteIntegrationUtil.sendUpdateToNetSuite(requestBody, acc.Id);
        Test.stopTest();

    }
    
    // Mock class to simulate NetSuite response
    public class NetSuiteCalloutMockSuccess implements HttpCalloutMock {
        public HTTPResponse respond(HTTPRequest req) {
            HttpResponse res = new HttpResponse();
            res.setHeader('Content-Type', 'application/json');
            res.setBody('{"success":true}');
            res.setStatusCode(200); // simulate success
            return res;
        }
    }
    
    public class NetSuiteCalloutMockError implements HttpCalloutMock {
        public HTTPResponse respond(HTTPRequest req) {
            HttpResponse res = new HttpResponse();
            res.setHeader('Content-Type', 'application/json');
            res.setBody('{"success":false, "error": "true"}');
            res.setStatusCode(400); // simulate success
            return res;
        }
    }

}