@isTest
public class opportunityTechnicalApprovalEmailsTest {
    @testSetup
    static void setupTestData() {
       System.runAs(new User(Id = UserInfo.getUserId())) {
            User aeUser = DataFactory.createAeUser();
            User saUser = DataFactory.createSaUser();
        }
        
        // Create a test Account
        Account ac =  Datafactory.createAccount();
        
        // Create a test Opportunity
        Opportunity opp =  Datafactory.createOpportunity(ac);
    }
    @isTest
    static void testSendEmail() {
        // Get test opportunity
        User saUser = [Select Id from User where Profile.Name='Outside Sales' Limit 1];
        Opportunity testOpp = [SELECT Id FROM Opportunity LIMIT 1];
        testOpp.SA__c = saUser.id;
        update testOpp;
        
        // Set up custom label mocks
        Test.setMock(HttpCalloutMock.class, new MockHttpResponse());
        
        // Start email testing
        Integer emailInvocationsBefore = Limits.getEmailInvocations();
        Test.startTest();
        
        // Call the method being tested
        opportunityTechnicalApprovalEmails.sendEmail(new List<Id>{testOpp.Id});
        
        Test.stopTest();
        
    }
    
    @isTest
    static void testSendEmailWithNoSA() {
        // Get test opportunity
        Opportunity testOpp = [SELECT Id FROM Opportunity LIMIT 1];
        
        // Remove SA from opportunity
        testOpp.SA__c = null;
        update testOpp;
        
        // Start email testing
        Integer emailInvocationsBefore = Limits.getEmailInvocations();
        Test.startTest();
        
        // Call the method being tested
        opportunityTechnicalApprovalEmails.sendEmail(new List<Id>{testOpp.Id});
        
        Test.stopTest();
        
    }
    
    // Mock class for HTTP callouts (if needed for custom label access)
    public class MockHttpResponse implements HttpCalloutMock {
        public HTTPResponse respond(HTTPRequest req) {
            HTTPResponse res = new HTTPResponse();
            res.setStatusCode(200);
            res.setBody('Mock response');
            return res;
        }
    }
}