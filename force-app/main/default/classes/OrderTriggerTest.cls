/**@@
#APEX CLASS NAME       :   OrderTriggerTest
#DESCRIPTION           :   This is test class for OrderTrigger (Apex Class).
@@**/
@isTest
public class OrderTriggerTest {
	/**
     * Create Test data
     */
    @TestSetup
    static void setupTestData() {
        // Create test account
        Account ac = Datafactory.createAccount();
        
        // Create a test Location
        Locations__c loc = Datafactory.createLocation(ac);
        
        // Create test contact
        Contact con =  Datafactory.createContact(ac);
        
        // Create a test Opportunity
        Opportunity opp =  Datafactory.createOpportunity(ac);
        
        // Create a test Quote
        SBQQ__Quote__c quote =  Datafactory.createQuote(ac, opp);
        
        // Create a test Pricebook2
        Pricebook2 standardPricebook = DataFactory.updatePricebook();
        
        // Create a test Product2
        Product2 testProduct = DataFactory.createProduct();
        
        // Create a test PricebookEntry
        PricebookEntry standardPricebookEntry = DataFactory.createPricebookEntry(standardPricebook, testProduct);
        
        // Create a test QuoteLine
        SBQQ__QuoteLine__c testQuoteLine = DataFactory.createQuoteLine(quote, ac, loc, testProduct, standardPricebookEntry);         
        
    }
    
    @isTest
    static void testOrderActivationTriggersNetSuiteSync() {
        // Set HTTP Mock
        Test.setMock(HttpCalloutMock.class, new NetSuiteCalloutMock());

        Opportunity testOpp = [SELECT Id FROM Opportunity LIMIT 1];
        testOpp.SBQQ__Ordered__c = true;
        update testOpp;
        
        OrderItem parentItem = [Select Id from OrderItem Limit 1];
        SBQQ__QuoteLine__c testQuoteLine = [Select Id,Locations__c from SBQQ__QuoteLine__c Limit 1];
                
        // Get test Order ID
        Order testOrder = [SELECT Id FROM Order LIMIT 1];
        // Create product
        Product2 parentProduct = new Product2(
            Name = 'Parent Product',
            ProductCode = 'PARENT-001',
            IsActive = true
        );
        
        Product2 bomProduct = new Product2(
            Name = 'BOM Product',
            ProductCode = 'BOM-001',
            IsActive = true
        );
        
        insert new List<Product2>{parentProduct, bomProduct};
        
        // Create standard pricebook entry
        Id standardPricebookId = Test.getStandardPricebookId();
        
        PricebookEntry parentPbe = new PricebookEntry(
            Pricebook2Id = standardPricebookId,
            Product2Id = parentProduct.Id,
            UnitPrice = 1000,
            IsActive = true
        );
        
        PricebookEntry bomPbe = new PricebookEntry(
            Pricebook2Id = standardPricebookId,
            Product2Id = bomProduct.Id,
            UnitPrice = 500,
            IsActive = true
        );
        
        insert new List<PricebookEntry>{parentPbe, bomPbe};
        OrderItem bomItem = new OrderItem(
                OrderId = testOrder.Id,
                Product2Id = bomProduct.Id,
                PricebookEntryId = bomPbe.Id,
                Quantity = 2,
                UnitPrice = 500,
                ServiceDate = Date.today(),
                EndDate = Date.today().addMonths(12),
                SBQQ__RequiredBy__c = parentItem.Id,
                Locations__c = testQuoteLine.Locations__c
            );
            insert bomItem;
		testOrder.Status = 'Activated';
        Test.startTest();
        update testOrder;
        Test.stopTest();

    }
    
    @isTest
    static void testOrderActivationTriggersNetSuiteSyncError() {
        // Set HTTP Mock
        Test.setMock(HttpCalloutMock.class, new NetSuiteCalloutMockError());

        Opportunity testOpp = [SELECT Id FROM Opportunity LIMIT 1];
        testOpp.SBQQ__Ordered__c = true;
        update testOpp;
        
        OrderItem parentItem = [Select Id from OrderItem Limit 1];
        SBQQ__QuoteLine__c testQuoteLine = [Select Id,Locations__c from SBQQ__QuoteLine__c Limit 1];
                
        // Get test Order ID
        Order testOrder = [SELECT Id FROM Order LIMIT 1];
        // Create product
        Product2 parentProduct = new Product2(
            Name = 'Parent Product',
            ProductCode = 'PARENT-001',
            IsActive = true
        );
        
        Product2 bomProduct = new Product2(
            Name = 'BOM Product',
            ProductCode = 'BOM-001',
            IsActive = true
        );
        
        insert new List<Product2>{parentProduct, bomProduct};
        
        // Create standard pricebook entry
        Id standardPricebookId = Test.getStandardPricebookId();
        
        PricebookEntry parentPbe = new PricebookEntry(
            Pricebook2Id = standardPricebookId,
            Product2Id = parentProduct.Id,
            UnitPrice = 1000,
            IsActive = true
        );
        
        PricebookEntry bomPbe = new PricebookEntry(
            Pricebook2Id = standardPricebookId,
            Product2Id = bomProduct.Id,
            UnitPrice = 500,
            IsActive = true
        );
        
        insert new List<PricebookEntry>{parentPbe, bomPbe};
        OrderItem bomItem = new OrderItem(
                OrderId = testOrder.Id,
                Product2Id = bomProduct.Id,
                PricebookEntryId = bomPbe.Id,
                Quantity = 2,
                UnitPrice = 500,
                ServiceDate = Date.today(),
                EndDate = Date.today().addMonths(12),
                SBQQ__RequiredBy__c = parentItem.Id,
                Locations__c = testQuoteLine.Locations__c
            );
            insert bomItem;
		testOrder.Status = 'Activated';
        Test.startTest();
        update testOrder;
        Test.stopTest();

    }
    
    @isTest
    static void testOrderActivationCatchforAllMethod() {
        Test.startTest();
        OrderTriggerHelper.sendAccountInNetSuite(null,null);
        OrderTriggerHelper.buildAccountRequestBody(null);
        NetSuiteIntegrationUtil.sendApiRequest(null,null);
        Test.stopTest();
    }
    
    // Mock class to avoid real HTTP callout
    public class NetSuiteCalloutMock implements HttpCalloutMock {
        public HTTPResponse respond(HTTPRequest req) {
            HttpResponse res = new HttpResponse();
            res.setHeader('Content-Type', 'application/json');
            res.setBody('{"success": true}');
            res.setStatusCode(200);
            return res;
        }
    }
    
    // Mock class to avoid real HTTP callout
    public class NetSuiteCalloutMockError implements HttpCalloutMock {
        public HTTPResponse respond(HTTPRequest req) {
            HttpResponse res = new HttpResponse();
            res.setHeader('Content-Type', 'application/json');
            res.setBody('{"success": false, "error": "true"}');
            res.setStatusCode(400);
            return res;
        }
    }
}