@isTest
public class OrderNetSuiteActionTest {

     /**
     * Create Test data
     */
    @TestSetup
    static void setupTestData() {
        // Create test data
        Account acc = Datafactory.createAccount();

        Locations__c location = Datafactory.createLocation(acc);

        Partner__c partnerAcc = Datafactory.createPartner();

        Opportunity opp = Datafactory.createOpportunity(acc);

        Product2 prod = Datafactory.createProduct();
        
        Pricebook2 standardPricebook = DataFactory.updatePricebook();
        
        PricebookEntry pbe = Datafactory.createPricebookEntry(standardPricebook, prod);

        Order ord = Datafactory.createOrder(acc, opp, standardPricebook);

        OrderItem oi = Datafactory.createOrderItem(ord, prod, pbe, location);     

    }
    
    static testMethod void testSendOrderToNetSuite_success() {
        Test.setMock(HttpCalloutMock.class, new MockNetSuiteHttpResponseGenerator());
			String testOrderId = [Select id from Order Limit 1].Id;
        OrderNetSuiteAction.Request req = new OrderNetSuiteAction.Request();
        req.OrderId = testOrderId;

        Test.startTest();
        OrderNetSuiteAction.SendOrdertoNetSuite(new List<OrderNetSuiteAction.Request>{ req });
        Test.stopTest();
    }
    
    static testMethod void testSendOrderToNetSuite_Error() {
        Test.setMock(HttpCalloutMock.class, new MockNetSuiteHttpResponseGeneratorError());
			String testOrderId = [Select id from Order Limit 1].Id;
        OrderNetSuiteAction.Request req = new OrderNetSuiteAction.Request();
        req.OrderId = testOrderId;

        Test.startTest();
        OrderNetSuiteAction.SendOrdertoNetSuite(new List<OrderNetSuiteAction.Request>{ req });
        Test.stopTest();
    }
    
    static testMethod void testSendOrderToNetSuiteWith_getNetSuiteId() {
        Test.setMock(HttpCalloutMock.class, new MockNetSuiteHttpResponseGenerator());
        Opportunity opp = [Select id, OwnerId from Opportunity Limit 1];
        Partner__c part = [Select id from Partner__c Limit 1];
        opp.Partner_Account__c = part.Id;
        update opp;
        
        User u = [Select Id from User where Id=:opp.OwnerId Limit 1];
        u.NetSuite_Id__c = '';
        update u;
        
        Product2 prod = [Select id from Product2 Limit 1];
        prod.NetSuite_Id__c = '';
        update prod;
        
        String testOrderId = [Select id from Order Limit 1].Id;
        OrderNetSuiteAction.Request req = new OrderNetSuiteAction.Request();
        req.OrderId = testOrderId;

        Test.startTest();
        OrderNetSuiteAction.SendOrdertoNetSuite(new List<OrderNetSuiteAction.Request>{ req });
        Test.stopTest();
    }
    
    static testMethod void testSendOrderToNetSuiteWith_getNetSuiteIdError1() {
        Test.setMock(HttpCalloutMock.class, new MockNetSuiteHttpResponseGeneratorError());
        Opportunity opp = [Select id, OwnerId from Opportunity Limit 1];
        Partner__c part = [Select id from Partner__c Limit 1];
        opp.Partner_Account__c = part.Id;
        update opp;
        
        User u = [Select Id from User where Id=:opp.OwnerId Limit 1];
        u.NetSuite_Id__c = '';
        update u;
        
        Product2 prod = [Select id from Product2 Limit 1];
        prod.NetSuite_Id__c = '';
        update prod;
        
        String testOrderId = [Select id from Order Limit 1].Id;
        OrderNetSuiteAction.Request req = new OrderNetSuiteAction.Request();
        req.OrderId = testOrderId;

        Test.startTest();
        OrderNetSuiteAction.SendOrdertoNetSuite(new List<OrderNetSuiteAction.Request>{ req });
        Test.stopTest();
    }
    
    static testMethod void testSendOrderToNetSuiteWith_getNetSuiteIdError2() {
        Test.setMock(HttpCalloutMock.class, new MockNetSuiteHttpResponseGeneratorError());
        Opportunity opp = [Select id, OwnerId from Opportunity Limit 1];        
        User u = [Select Id from User where Id=:opp.OwnerId Limit 1];
        u.NetSuite_Id__c = '';
        update u;
        
        Product2 prod = [Select id from Product2 Limit 1];
        prod.NetSuite_Id__c = '';
        update prod;
        
        String testOrderId = [Select id from Order Limit 1].Id;
        OrderNetSuiteAction.Request req = new OrderNetSuiteAction.Request();
        req.OrderId = testOrderId;

        Test.startTest();
        OrderNetSuiteAction.SendOrdertoNetSuite(new List<OrderNetSuiteAction.Request>{ req });
        Test.stopTest();
    }
    
    static testMethod void testSendOrderToNetSuiteWith_getNetSuiteIdError3() {
        Test.setMock(HttpCalloutMock.class, new MockNetSuiteHttpResponseGeneratorError());
        Product2 prod = [Select id from Product2 Limit 1];
        prod.NetSuite_Id__c = '';
        update prod;
        
        String testOrderId = [Select id from Order Limit 1].Id;
        OrderNetSuiteAction.Request req = new OrderNetSuiteAction.Request();
        req.OrderId = testOrderId;

        Test.startTest();
        OrderNetSuiteAction.SendOrdertoNetSuite(new List<OrderNetSuiteAction.Request>{ req });
        Test.stopTest();
    }
    
    static testMethod void testCatchpartforMethod() {
        OrderNetSuiteAction.Request req = new OrderNetSuiteAction.Request();
        
        Test.startTest();
        OrderNetSuiteAction.formatDate(null);
        OrderNetSuiteAction.SendOrdertoNetSuite(new List<OrderNetSuiteAction.Request>{ req });
        Test.stopTest();
    }
    
    static testMethod void test_getNetSuiteId() {
        Test.setMock(HttpCalloutMock.class, new MockNetSuiteHttpResponseGenerator());    
        Test.startTest();
        Account acc = [Select Id from Account Limit 1];
        NetSuiteIntegrationUtil.sendApiRequest('test', acc.Id);
        NetSuiteIntegrationUtil.sendUpdateToNetSuite('test', acc.Id);
        NetSuiteIntegrationUtil.getNetSuiteEmployeeId('test');
        NetSuiteIntegrationUtil.getNetSuiteProductId('test');
        NetSuiteIntegrationUtil.getNetSuiteCustomerId('test');
        
        Test.stopTest();
    }
    
    static testMethod void test_getNetSuiteIdError() {
        Test.setMock(HttpCalloutMock.class, new MockNetSuiteHttpResponseGeneratorError());    
        Test.startTest();
        Account acc = [Select Id from Account Limit 1];
        NetSuiteIntegrationUtil.sendApiRequest('test', acc.Id);
        NetSuiteIntegrationUtil.sendUpdateToNetSuite('test', acc.Id);
        NetSuiteIntegrationUtil.getNetSuiteEmployeeId('test');
        NetSuiteIntegrationUtil.getNetSuiteProductId('test');
        NetSuiteIntegrationUtil.getNetSuiteCustomerId('test');
        Test.stopTest();
    }

    // Mock HTTP Callout
    class MockNetSuiteHttpResponseGenerator implements HttpCalloutMock {
        public HTTPResponse respond(HTTPRequest req) {
            HttpResponse res = new HttpResponse();
            res.setHeader('Content-Type', 'application/json');
            res.setBody('{"salesOrderId": 123456, "success":true, "customer": {"id":"NSEMP1234"}, "items":{"id":"PROD1234"}, "data":{"internalId":"INT1234"} }');
            res.setStatusCode(200);
            return res;
        }
    }
    
    // Mock HTTP Callout
    class MockNetSuiteHttpResponseGeneratorError implements HttpCalloutMock {
        public HTTPResponse respond(HTTPRequest req) {
            HttpResponse res = new HttpResponse();
            res.setHeader('Content-Type', 'application/json');
            res.setBody('{"salesOrderId": 123456, "success":false, "message":"Error in Call"}');
            res.setStatusCode(400);
            return res;
        }
    }
}