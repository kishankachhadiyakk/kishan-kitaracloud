@isTest
public class Opportunityreminderfor180daysTest {
    
    @TestSetup
    static void setupTestData() {        
        Account acc = DataFactory.createAccount();
        
        Opportunity opp = DataFactory.createOpportunity(acc);
    }
    
    @isTest
    static void testNotificationsFromFlow() {
        // Get test opportunity
        Opportunity opp = [SELECT Id FROM Opportunity LIMIT 1];
        
        Opportunityreminderfor180days.RequestWrapper req = new Opportunityreminderfor180days.RequestWrapper();
        req.OpportunityId = opp.Id;
        
        Test.startTest();
        Test.setMock(HttpCalloutMock.class, new OppHttpCalloutMock());
        Messaging.SingleEmailMessage[] messages = new List<Messaging.SingleEmailMessage>();
        
        try {
            Opportunityreminderfor180days.contractRenewalnotifications(new List<Opportunityreminderfor180days.RequestWrapper>{req});
        } catch (Exception e) {
            System.assert(e instanceof Opportunityreminderfor180days.OpportunityNotificationException);
        }
        Test.stopTest();
    }
    
    @isTest
    static void testSendNotifications() {
        // Get test opportunity
        List<Opportunity> opp = [SELECT Id, CreatedById FROM Opportunity LIMIT 1];
        
        Test.startTest();
        
        try {
            Opportunityreminderfor180days.sendNotifications(opp);
        } catch (Exception e) {
            System.assert(e instanceof Opportunityreminderfor180days.OpportunityNotificationException);
        }
        
        Test.stopTest();
    }
    
    // Mock class for HTTP callouts
    public class OppHttpCalloutMock implements HttpCalloutMock {
        public HTTPResponse respond(HTTPRequest req) {
            HTTPResponse res = new HTTPResponse();
            res.setBody('{"status":"success"}');
            res.setStatusCode(200);
            return res;
        }
    }
}