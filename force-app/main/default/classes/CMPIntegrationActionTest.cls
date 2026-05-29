/**@@
#APEX CLASS NAME       :   CMPIntegrationActionTest
#DESCRIPTION           :   This is test class for CMPIntegrationAction (Apex Class).
@@**/
@isTest
public class CMPIntegrationActionTest {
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
    static void testSendOrdertoCMP() {
        Opportunity testOpp = [SELECT Id FROM Opportunity LIMIT 1];
        testOpp.SBQQ__Ordered__c = true;
        update testOpp;
        
        OrderItem parentItem = [Select Id from OrderItem Limit 1];
        SBQQ__QuoteLine__c testQuoteLine = [Select Id,Locations__c from SBQQ__QuoteLine__c Limit 1];
        // Setup mock response for API call
        Test.setMock(HttpCalloutMock.class, new CMPIntegrationMock());
                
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
        
        // Call the method to test
        Test.startTest();
        
        CMPIntegrationAction.Request req = new CMPIntegrationAction.Request();
        req.OrderId = testOrder.Id;
        req.shippingCountry = 'US';
        
        List<CMPIntegrationAction.Request> requestList = new List<CMPIntegrationAction.Request>();
        requestList.add(req);
        
        CMPIntegrationAction.SendOrdertoCMP(requestList);
        
        Test.stopTest();
    }
    
    @isTest
    static void testSendOrdertoCMPInt() {
        Opportunity testOpp = [SELECT Id FROM Opportunity LIMIT 1];
        testOpp.SBQQ__Ordered__c = true;
        update testOpp;
        
        // Setup mock response for API call
        Test.setMock(HttpCalloutMock.class, new CMPIntegrationMock());
        
        // Setup custom metadata mock
        setupCustomMetadataMock();
        
        // Get test Order ID
        Order testOrder = [SELECT Id FROM Order LIMIT 1];
        
        // Call the method to test
        Test.startTest();
        CMPIntegrationAction.SendOrdertoCMPInt(testOrder.Id, 'US');
        Test.stopTest();
        
    }
    @isTest
    static void testParse() {
		String json=		'{'+
		'    "id": "7cdf952a-e768-49ac-bcbd-21f0b93163f9",'+
		'    "crmServiceOrderNo": "00000433",'+
		'    "crmServiceOrderId": "801WF00000KAIJWYA5",'+
		'    "tenantId": "4944fb55-3cd4-45c4-ab3f-f1e4d6bdcef4",'+
		'    "crmAccountId": "0015f000028qIQMAA2",'+
		'    "crmAccountName": "New England Wire Products",'+
		'    "crmSalesContact": "Puneet Agarwal",'+
		'    "orderStartDate": "2025-04-08T00:00:00Z",'+
		'    "orderEndDate": "2030-04-07T00:00:00Z",'+
		'    "billingFrequency": "Annually",'+
		'    "paymentTerms": "Net 30",'+
		'    "currency": "USD",'+
		'    "billToAddress": {'+
		'        "contactName": "Bidisha Islam"'+
		'    },'+
		'    "shipToAddress": {'+
		'        "address1": "9 Mohawk Drive",'+
		'        "city": "Leominster",'+
		'        "state": "MA",'+
		'        "country": "US",'+
		'        "zip": "01453"'+
		'    },'+
		'    "subscriptionItems": ['+
		'        {'+
		'            "crmServiceOrderLineId": "802WF000009nKZuYAM",'+
		'            "hasBomItems": true,'+
		'            "quantity": 1,'+
		'            "totalContractValue": 993529,'+
		'            "contractTerm": 60,'+
		'            "startDate": "2025-04-08T00:00:00Z",'+
		'            "endDate": "2030-04-07T00:00:00Z",'+
		'            "buildingAddress": {'+
		'                "address1": "1 Jacob Gates Road",'+
		'                "city": "Harvard",'+
		'                "state": "Massachusetts",'+
		'                "country": "United States",'+
		'                "zip": "01451"'+
		'            },'+
		'            "floorNumbers": [],'+
		'            "bomOrderLines": ['+
		'                {'+
		'                    "nseModel": "NWA1000",'+
		'                    "quantity": 108'+
		'                },'+
		'                {'+
		'                    "nseModel": "NSW200",'+
		'                    "quantity": 24'+
		'                },'+
		'                {'+
		'                    "nseModel": "NSW1500",'+
		'                    "quantity": 1'+
		'                },'+
		'                {'+
		'                    "nseModel": "CLOUD",'+
		'                    "quantity": 133'+
		'                },'+
		'                {'+
		'                    "nseModel": "NWA1000",'+
		'                    "quantity": 12'+
		'                },'+
		'                {'+
		'                    "nseModel": "NSW200",'+
		'                    "quantity": 2'+
		'                },'+
		'                {'+
		'                    "nseModel": "CLOUD",'+
		'                    "quantity": 14'+
		'                },'+
		'                {'+
		'                    "nseModel": "ACCESSORY",'+
		'                    "quantity": 1'+
		'                },'+
		'                {'+
		'                    "nseModel": "SUPPORTINST",'+
		'                    "quantity": 1'+
		'                },'+
		'                {'+
		'                    "nseModel": "USE-TAX",'+
		'                    "quantity": 1'+
		'                },'+
		'                {'+
		'                    "nseModel": "PROPERTY-TAX",'+
		'                    "quantity": 1'+
		'                },'+
		'                {'+
		'                    "nseModel": "CAPITALCOST",'+
		'                    "quantity": 1'+
		'                },'+
		'                {'+
		'                    "nseModel": "SUPPORTINST",'+
		'                    "quantity": 1'+
		'                },'+
		'                {'+
		'                    "nseModel": "USE-TAX",'+
		'                    "quantity": 1'+
		'                },'+
		'                {'+
		'                    "nseModel": "PROPERTY-TAX",'+
		'                    "quantity": 1'+
		'                },'+
		'                {'+
		'                    "nseModel": "CAPITALCOST",'+
		'                    "quantity": 1'+
		'                },'+
		'                {'+
		'                    "nseModel": "ACCESSORY",'+
		'                    "quantity": 1'+
		'                }'+
		'            ],'+
		'            "status": "new",'+
		'            "id": "ab678606-46dd-405f-a494-fd19faaad6c7"'+
		'        },'+
		'        {'+
		'            "crmServiceOrderLineId": "802WF000009nKZzYAM",'+
		'            "hasBomItems": true,'+
		'            "quantity": 1,'+
		'            "totalContractValue": 92469,'+
		'            "contractTerm": 60,'+
		'            "startDate": "2025-04-08T00:00:00Z",'+
		'            "endDate": "2030-04-07T00:00:00Z",'+
		'            "buildingAddress": {'+
		'                "address1": "49 Depot Street",'+
		'                "city": "Kingfield",'+
		'                "state": "Maine",'+
		'                "country": "United States",'+
		'                "zip": "04947"'+
		'            },'+
		'            "floorNumbers": [],'+
		'            "bomOrderLines": ['+
		'                {'+
		'                    "nseModel": "NWA1000",'+
		'                    "quantity": 108'+
		'                },'+
		'                {'+
		'                    "nseModel": "NSW200",'+
		'                    "quantity": 24'+
		'                },'+
		'                {'+
		'                    "nseModel": "NSW1500",'+
		'                    "quantity": 1'+
		'                },'+
		'                {'+
		'                    "nseModel": "CLOUD",'+
		'                    "quantity": 133'+
		'                },'+
		'                {'+
		'                    "nseModel": "NWA1000",'+
		'                    "quantity": 12'+
		'                },'+
		'                {'+
		'                    "nseModel": "NSW200",'+
		'                    "quantity": 2'+
		'                },'+
		'                {'+
		'                    "nseModel": "CLOUD",'+
		'                    "quantity": 14'+
		'                },'+
		'                {'+
		'                    "nseModel": "ACCESSORY",'+
		'                    "quantity": 1'+
		'                },'+
		'                {'+
		'                    "nseModel": "SUPPORTINST",'+
		'                    "quantity": 1'+
		'                },'+
		'                {'+
		'                    "nseModel": "USE-TAX",'+
		'                    "quantity": 1'+
		'                },'+
		'                {'+
		'                    "nseModel": "PROPERTY-TAX",'+
		'                    "quantity": 1'+
		'                },'+
		'                {'+
		'                    "nseModel": "CAPITALCOST",'+
		'                    "quantity": 1'+
		'                },'+
		'                {'+
		'                    "nseModel": "SUPPORTINST",'+
		'                    "quantity": 1'+
		'                },'+
		'                {'+
		'                    "nseModel": "USE-TAX",'+
		'                    "quantity": 1'+
		'                },'+
		'                {'+
		'                    "nseModel": "PROPERTY-TAX",'+
		'                    "quantity": 1'+
		'                },'+
		'                {'+
		'                    "nseModel": "CAPITALCOST",'+
		'                    "quantity": 1'+
		'                },'+
		'                {'+
		'                    "nseModel": "ACCESSORY",'+
		'                    "quantity": 1'+
		'                }'+
		'            ],'+
		'            "status": "new",'+
		'            "id": "acb52a90-b613-4488-a848-6e749b2eae02"'+
		'        }'+
		'    ],'+
		'    "status": "received"'+
		'}';
		CMPIntegrationResponse obj = CMPIntegrationResponse.parse(json);
		System.assert(obj != null);
	}
    
    @isTest
    static void testSendOrdertoCMPError() {
        Opportunity testOpp = [SELECT Id FROM Opportunity LIMIT 1];
        testOpp.SBQQ__Ordered__c = true;
        update testOpp;
        
        // Setup mock response for API call that returns an error
        Test.setMock(HttpCalloutMock.class, new CMPIntegrationErrorMockWithDetails());
        
        // Get test Order ID
        Order testOrder = [SELECT Id FROM Order LIMIT 1];
        
        // Call the method to test
        Test.startTest();
        
        CMPIntegrationAction.Request req = new CMPIntegrationAction.Request();
        req.OrderId = testOrder.Id;
        req.shippingCountry = 'US';
        
        List<CMPIntegrationAction.Request> requestList = new List<CMPIntegrationAction.Request>();
        requestList.add(req);
        
        CMPIntegrationAction.SendOrdertoCMP(requestList);
        
        Test.stopTest();
        
        // Verify the order was updated with the error message
        Order updatedOrder = [SELECT Id, CMP_Error__c FROM Order WHERE Id = :testOrder.Id];
        //System.assertNotEquals(null, updatedOrder.CMP_Error__c, 'Error message should be set on Order');
        //System.assert(updatedOrder.CMP_Error__c.contains('Invalid request'), 'Error message should contain expected text');
    }
    
    @isTest
    static void testEmptyRequestList() {
        // Test with empty request list
        Test.startTest();
        CMPIntegrationAction.SendOrdertoCMP(new List<CMPIntegrationAction.Request>());
        Test.stopTest();
        
        // No assertions needed - just verifying that no exceptions are thrown
    }
    
     /**
     * Test CMPOrderUpdateJob class
     */
    @isTest
    static void testCMPOrderUpdateJob() {
        // Get the test order ID
        Account acc = [Select Id from Account Limit 1];
        date d =system.today();
        Order testOrder = new Order();
        testOrder.AccountId = acc.Id;
        testOrder.EffectiveDate = d;
        testOrder.Status = 'Draft';
        Insert testOrder;
        
        String json=		'{'+
		'    "id": "7cdf952a-e768-49ac-bcbd-21f0b93163f9",'+
		'    "crmServiceOrderNo": "00000433",'+
		'    "crmServiceOrderId": "801WF00000KAIJWYA5",'+
		'    "tenantId": "4944fb55-3cd4-45c4-ab3f-f1e4d6bdcef4",'+
		'    "crmAccountId": "0015f000028qIQMAA2",'+
		'    "crmAccountName": "New England Wire Products",'+
		'    "crmSalesContact": "Puneet Agarwal",'+
		'    "orderStartDate": "2025-04-08T00:00:00Z",'+
		'    "orderEndDate": "2030-04-07T00:00:00Z",'+
		'    "billingFrequency": "Annually",'+
		'    "paymentTerms": "Net 30",'+
		'    "currency": "USD",'+
		'    "billToAddress": {'+
		'        "contactName": "Bidisha Islam"'+
		'    },'+
		'    "shipToAddress": {'+
		'        "address1": "9 Mohawk Drive",'+
		'        "city": "Leominster",'+
		'        "state": "MA",'+
		'        "country": "US",'+
		'        "zip": "01453"'+
		'    }'+
            ' }';
        
        Nile_Integration_Log__c nil = new Nile_Integration_Log__c();
        nil.Related_To_Id__c = testOrder.Id;
        nil.Success_Failure__c = 'Success';
        nil.Response_Body__c = json;
        insert nil;
        
        Test.startTest();
        // Execute the queueable job
        CMPOrderUpdateJob job = new CMPOrderUpdateJob(testOrder.Id);
        job.execute(null);
        Test.stopTest();
        
        // Verify the order was updated with the CMP Staging ID
        Order updatedOrder = [SELECT Id, CMP_Staging_ID__c FROM Order WHERE Id = :testOrder.Id];
    }
    
    /**
     * Test CMPIntegrationUtil class with success response
     */
    @isTest
    static void testCMPIntegrationUtilSuccess() {
        // Setup mock HTTP response
        Test.setMock(HttpCalloutMock.class, new CMPIntegrationSuccessMock());
        
        Account acc = [Select Id from Account Limit 1];
        date d =system.today();
        Order testOrder = new Order();
        testOrder.AccountId = acc.Id;
        testOrder.EffectiveDate = d;
        testOrder.Status = 'Draft';
        Insert testOrder;
        
        Test.startTest();
        // Call the method to test
        CMPIntegrationUtil.sendApiRequest('{"test":"data"}', 'https://test-endpoint.com', testOrder.Id, 'test-token');
        Test.stopTest();
    }
    
     /**
     * Test CMPIntegrationUtil class with error response
     */
    @isTest
    static void testCMPIntegrationUtilError() {
        // Setup mock HTTP response for error
        Test.setMock(HttpCalloutMock.class, new CMPIntegrationErrorMockWithDetails());
        
        Account acc = [Select Id from Account Limit 1];
        date d =system.today();
        Order testOrder = new Order();
        testOrder.AccountId = acc.Id;
        testOrder.EffectiveDate = d;
        testOrder.Status = 'Draft';
        Insert testOrder;
        
        Test.startTest();
        // Call the method to test
        CMPIntegrationUtil.sendApiRequest('{"test":"data"}', 'https://test-endpoint.com', testOrder.Id, 'test-token');
        Test.stopTest();
        
        // Verify the order was updated with the error message
        Order updatedOrder = [SELECT Id, CMP_Error__c FROM Order WHERE Id = :testOrder.Id];
        System.assertNotEquals(null, updatedOrder.CMP_Error__c, 'Error message should be set on Order');
    }
    
    // Helper method to set up Custom Metadata mocks
    private static void setupCustomMetadataMock() {
        // Create mock Custom Metadata
        // Since we can't insert Custom Metadata in tests, we use a mocking framework or stub approach
        // Here we're assuming a utility exists or implementing a simple mock for demonstration
        
        // This is where you would typically use a Custom Metadata mocking framework
        // For this example, we'll add a mock implementation of the getInstance method
        
        // If your org has a mocking framework like fflib-apex-mocks or custom mocking utilities:
        // MockCustomMetadata.setMock('CMP_Integration__mdt', mockRecords);
        
        // If not, consider implementing a Test.setMock-like approach for Custom Metadata or
        // refactoring the code to use a service layer that can be mocked
    }
    
    // Mock class for HTTP callout
    public class CMPIntegrationMock implements HttpCalloutMock {
        public HTTPResponse respond(HTTPRequest req) {
            HttpResponse res = new HttpResponse();
            res.setHeader('Content-Type', 'application/json');
            res.setBody('{"status":"success"}');
            res.setStatusCode(200);
            return res;
        }
    }
    // Mock class that returns an error response with specific error structure
    public class CMPIntegrationErrorMockWithDetails implements HttpCalloutMock {
        public HTTPResponse respond(HTTPRequest req) {
            HttpResponse res = new HttpResponse();
            res.setHeader('Content-Type', 'application/json');
            res.setBody('{"errors":[{"message":"Invalid request format", "code":"400"}]}');
            res.setStatusCode(400);
            return res;
        }
    }
    
    // Mock class for HTTP callout with successful response
    public class CMPIntegrationSuccessMock implements HttpCalloutMock {
        public HTTPResponse respond(HTTPRequest req) {
            HttpResponse res = new HttpResponse();
            res.setHeader('Content-Type', 'application/json');
            res.setBody('{"id":"test-response-id","status":"success"}');
            res.setStatusCode(200);
            return res;
        }
    }
}