@isTest
private class CSVQuoteProcessorTest {
    
    @TestSetup
    static void setupTestData() {
        // Create Account
         Account testAccount = DataFactory.createAccount();
         Locations__c loc = DataFactory.createLocation(testAccount);
        // Create Opportunity
        Opportunity testOpp = DataFactory.createOpportunity(testAccount);
        
        // Create Products
        List<Product2> products = new List<Product2>{
            new Product2(
                Name = 'NAAS Access',
                ProductCode = 'NAAS-ACCESS',
                Family = 'Network Access',
                IsActive = true
            ),
            new Product2(
                Name = 'Test Switch',
                ProductCode = 'TEST-SWITCH-001',
                Family = 'Switches',
                IsActive = true
            ),
            new Product2(
                Name = 'Test Access Point',
                ProductCode = 'TEST-AP-001',
                Family = 'Access Point',
                IsActive = true
            )
        };
        insert products;
        
        // Create Pricebook Entries
        List<PricebookEntry> pbes = new List<PricebookEntry>();
        for (Product2 prod : products) {
            pbes.add(new PricebookEntry(
                Pricebook2Id = Test.getStandardPricebookId(),
                Product2Id = prod.Id,
                UnitPrice = 1000,
                IsActive = true
            ));
        }
        insert pbes;
        
        // Create Product Options for NAAS-ACCESS bundle
        List<SBQQ__ProductOption__c> options = new List<SBQQ__ProductOption__c>{
        new SBQQ__ProductOption__c(
                SBQQ__ConfiguredSKU__c = products[0].Id,
                SBQQ__OptionalSKU__c = products[1].Id,
                SBQQ__Number__c = 1
            ),
            new SBQQ__ProductOption__c(
                SBQQ__ConfiguredSKU__c = products[1].Id,
                SBQQ__OptionalSKU__c = products[2].Id,
                SBQQ__Number__c = 2
            )
        };
            
        insert options;
    }
    
    @isTest
    static void testProcessCSV_NewQuote() {
        // Get test data
        Opportunity opp = [SELECT Id FROM Opportunity LIMIT 1];
        
        // Create test CSV content
        String csvContent = 'ESTIMATION DETAILS\n' +
                           'Estimation Number,EST-12345\n' +
                           'Contract Term,5 Years\n\n' +
                           'SITE INFORMATION\n' +
                           'Site Name,Test Site\n' +
                           'Site Address,123 Test Street\n' +
                           'Square Footage,10000\n\n' +
                           'SKU INFORMATION\n' +
                           'SKU,Description,Quantity,Price\n' +
                           'TEST-SWITCH-001,Test Switch,10,500\n' +
                           'TEST-AP-001,Test Access Point,20,300\n\n' +
                           'APPENDIX B\n' +
                           'FABRIC Discount,10%\n';
        
        // Create ContentVersion
        ContentVersion cv = new ContentVersion(
            Title = 'Test CSV',
            PathOnClient = 'test.csv',
            VersionData = Blob.valueOf(csvContent),
            IsMajorVersion = true
        );
        insert cv;
        
        ContentVersion insertedCV = [SELECT ContentDocumentId FROM ContentVersion WHERE Id = :cv.Id];
        
        List<Object> mockItems = new List<Object>();

Map<String, Object> record = new Map<String, Object>{
    'SBQQ__ProductCode__c' => 'TEST-SWITCH-001',
    'SBQQ__Quantity__c' => 1,
    'SBQQ__RequiredBy__c' => null
};

Map<String, Object> lineItem = new Map<String, Object>{
    'record' => record
};

mockItems.add(lineItem);

// Inject into class
CSVQuoteProcessor.mockLineItems = mockItems;
        
        Test.startTest();
        Map<String, Object> result = CSVQuoteProcessor.processCSV(opp.Id, insertedCV.ContentDocumentId);
        Test.stopTest();
        
        System.assertEquals(true, result.get('success'), 'CSV processing should succeed');
    }
    
    @isTest
    static void testProcessCSV_ExistingQuote_SameOpp() {
        // Get test data
        Opportunity opp = [SELECT Id, AccountId FROM Opportunity LIMIT 1];
        
        // Create existing quote
        SBQQ__Quote__c existingQuote = new SBQQ__Quote__c( 
            SBQQ__Opportunity2__c = opp.Id,
            SBQQ__Account__c = opp.AccountId,
            SBQQ__Primary__c = true,
            Estimation_Number__c = 'EST-12345',
            SBQQ__SubscriptionTerm__c = 60,
            SBQQ__StartDate__c = System.today()
        );
        insert existingQuote;
        
        // Create test CSV content with same estimation number
        String csvContent = 'ESTIMATION DETAILS\n' +
                           'Estimation Number,EST-12345\n' +
                           'Contract Term,5 Years\n\n' +
                           'SITE INFORMATION\n' +
                           'Site Name,Test Site\n' +
                           'Site Address,123 Test Street\n\n' +
                           'SKU INFORMATION\n' +
                           'SKU,Description,Quantity,Price\n' +
                           'TEST-SWITCH-001,Test Switch,5,500\n';
        
        ContentVersion cv = new ContentVersion(
            Title = 'Test CSV',
            PathOnClient = 'test.csv',
            VersionData = Blob.valueOf(csvContent),
            IsMajorVersion = true
        );
        insert cv;
        
        ContentVersion insertedCV = [SELECT ContentDocumentId FROM ContentVersion WHERE Id = :cv.Id];
        
        Test.startTest();
        Map<String, Object> result = CSVQuoteProcessor.processCSV(opp.Id, insertedCV.ContentDocumentId);
        Test.stopTest();
        
        System.assertEquals(true, result.get('success'), 'Should update existing quote');
    }
    
    @isTest
    static void testProcessCSV_ExistingQuote_DifferentOpp() {
        // Get test data
        List<Opportunity> opps = [SELECT Id, AccountId FROM Opportunity LIMIT 1];
        Opportunity opp1 = opps[0];
        
        // Create second opportunity
        Opportunity opp2 = new Opportunity();
        opp2.Name = 'Test Opportunity POC';
        opp2.AccountId = opp1.AccountId;
        opp2.StageName = 'Qualifying';
        opp2.Type = 'POC';
        opp2.CloseDate = Date.today().addDays(30);
        opp2.Billing_Address__CountryCode__s = 'US';
        opp2.Initiated_By__c = 'Nile Initiated';
        opp2.X3rd_Party_Details__c = 'test Details';
        opp2.Pricebook2Id = Test.getStandardPricebookId();
        opp2.POC_End_Date__c = System.today().addDays(14);
        insert opp2;
        
        // Create quote for first opportunity
        SBQQ__Quote__c existingQuote = new SBQQ__Quote__c(
            SBQQ__Opportunity2__c = opp1.Id,
            SBQQ__Account__c = opp1.AccountId,
            SBQQ__Primary__c = true,
            Estimation_Number__c = 'EST-99999',
            SBQQ__SubscriptionTerm__c = 60,
            SBQQ__StartDate__c = System.today()
        );
        insert existingQuote;
        
        // Try to create quote with same estimation number on different opp
        String csvContent = 'ESTIMATION DETAILS\n' +
                           'Estimation Number,EST-99999\n' +
                           'Contract Term,5 Years\n\n' +
                           'SITE INFORMATION\n' +
                           'Site Name,Test Site\n\n' +
                           'SKU INFORMATION\n' +
                           'SKU,Description,Quantity,Price\n' +
                           'TEST-SWITCH-001,Test Switch,5,500\n';
        
        ContentVersion cv = new ContentVersion(
            Title = 'Test CSV',
            PathOnClient = 'test.csv',
            VersionData = Blob.valueOf(csvContent),
            IsMajorVersion = true
        );
        insert cv;
        
        ContentVersion insertedCV = [SELECT ContentDocumentId FROM ContentVersion WHERE Id = :cv.Id];
        
        Test.startTest();
        Map<String, Object> result = CSVQuoteProcessor.processCSV(opp2.Id, insertedCV.ContentDocumentId);
        Test.stopTest();
        
        //System.assertEquals(false, result.get('success'), 'Should fail for different opportunity');
        //System.assertEquals(true, result.get('isDuplicateOtherOpp'), 'Should flag as duplicate'); 
    }
    
    @isTest
    static void testProcessCSV_ExistingLocation() {
        // Get test data
        Opportunity opp = [SELECT Id, AccountId FROM Opportunity LIMIT 1];
        
        // Create existing location
        Locations__c existingLoc = new Locations__c(
            Account__c = opp.AccountId,
            Name = 'Existing Location',
            Address__Street__s = '123 Test Street',
            Floor__c = '1',
            Sq_ft_per_Floor__c = 50,
            Address__City__s = 'Test City',
            Address__StateCode__s = 'IN',
            Address__CountryCode__s = 'US',
            Address__PostalCode__s = '12345' 
           // Country__c = 'United States'
        );
        insert existingLoc;
        
        // Create CSV with same address
        String csvContent = 'ESTIMATION DETAILS\n' +
                           'Estimation Number,EST-77777\n\n' +
                           'SITE INFORMATION\n' +
                           'Site Name,New Site Name\n' +
                           'Site Address,123 Test Street\n\n' +
                           'SKU INFORMATION\n' +
                           'SKU,Description,Quantity,Price\n' +
                           'TEST-SWITCH-001,Test Switch,5,500\n';
        
        ContentVersion cv = new ContentVersion(
            Title = 'Test CSV',
            PathOnClient = 'test.csv',
            VersionData = Blob.valueOf(csvContent),
            IsMajorVersion = true
        );
        insert cv;
        
        ContentVersion insertedCV = [SELECT ContentDocumentId FROM ContentVersion WHERE Id = :cv.Id];
        
        Test.startTest();
        CSVQuoteProcessor.processCSV(opp.Id, insertedCV.ContentDocumentId);
        Test.stopTest();
        
        // Verify only one location exists (reused existing)
        List<Locations__c> locations = [
            SELECT Id 
            FROM Locations__c 
            WHERE Account__c = :opp.AccountId 
            AND Address__Street__s = '123 Test Street'
        ];
        System.assertEquals(1, locations.size(), 'Should reuse existing location');
    }
    
    @isTest
    static void testProcessCSV_WithDiscounts() {
        // Get test data
        Opportunity opp = [SELECT Id FROM Opportunity LIMIT 1];
        
        // Create CSV with discount configuration
        String csvContent = 'ESTIMATION DETAILS\n' +
                           'Estimation Number,EST-55555\n\n' +
                           'SITE INFORMATION\n' +
                           'Site Name,Test Site\n' +
                           'Site Address,456 Discount Street\n\n' +
                           'SKU INFORMATION\n' +
                           'SKU,Description,Quantity,Price\n' +
                           'TEST-SWITCH-001,Test Switch,10,1000\n' +
                           'TEST-AP-001,Test Access Point,20,500\n\n' +
                           'APPENDIX B\n' +
                           'Space Type,Enterprise\n' +
                           'Fabric Discount,15%\n' +
                           'Cloud Management Discount,10%\n';
        
        ContentVersion cv = new ContentVersion(
            Title = 'Test CSV',
            PathOnClient = 'test.csv',
            VersionData = Blob.valueOf(csvContent),
            IsMajorVersion = true
        );
        insert cv;
        
        ContentVersion insertedCV = [SELECT ContentDocumentId FROM ContentVersion WHERE Id = :cv.Id];
        
        Test.startTest();
        Map<String, Object> result = CSVQuoteProcessor.processCSV(opp.Id, insertedCV.ContentDocumentId);
        Test.stopTest();
        
        System.assertEquals(true, result.get('success'), 'CSV with discounts should process successfully');
    }
    
    @isTest
    static void testProcessCSV_InvalidContent() {
        // Get test data
        Opportunity opp = [SELECT Id FROM Opportunity LIMIT 1];
        
        // Create invalid CSV content (missing required sections)
        String csvContent = 'Invalid,CSV,Content\n' +
                           'No,Proper,Structure\n';
        
        ContentVersion cv = new ContentVersion(
            Title = 'Invalid CSV',
            PathOnClient = 'invalid.csv',
            VersionData = Blob.valueOf(csvContent),
            IsMajorVersion = true
        );
        insert cv;
        
        ContentVersion insertedCV = [SELECT ContentDocumentId FROM ContentVersion WHERE Id = :cv.Id];
        
        Test.startTest();
        Map<String, Object> result = CSVQuoteProcessor.processCSV(opp.Id, insertedCV.ContentDocumentId);
        Test.stopTest();
        
        // Should still return success as processing is queued
        System.assertEquals(true, result.get('success'), 'Should queue processing even for invalid content');
    }
    
    @isTest
    static void testProcessCSV_ExistingQuote_DifferentOppwithOrder() {
        // Get test data
        List<Opportunity> opps = [SELECT Id, AccountId FROM Opportunity LIMIT 1];
        Opportunity opp1 = opps[0];
        
        // Create second opportunity
        Opportunity opp2 = new Opportunity();
        opp2.Name = 'Test Opportunity POC';
        opp2.AccountId = opp1.AccountId;
        opp2.StageName = 'Qualifying';
        opp2.Type = 'POC';
        opp2.CloseDate = Date.today().addDays(30);
        opp2.Billing_Address__CountryCode__s = 'US';
        opp2.Initiated_By__c = 'Nile Initiated';
        opp2.X3rd_Party_Details__c = 'test Details';
        opp2.Pricebook2Id = Test.getStandardPricebookId();
        opp2.POC_End_Date__c = System.today().addDays(14);
        insert opp2;
        
        // Create quote for first opportunity
        SBQQ__Quote__c existingQuote = new SBQQ__Quote__c(
            SBQQ__Opportunity2__c = opp1.Id,
            SBQQ__Account__c = opp1.AccountId,
            SBQQ__Primary__c = true,
            Estimation_Number__c = 'EST-99999',
            SBQQ__SubscriptionTerm__c = 60,
            SBQQ__StartDate__c = System.today()
        );
        insert existingQuote;
        
         Order ord = new Order(
            AccountId = opp1.AccountId,
            OpportunityId = opp1.Id,
            SBQQ__Quote__c = existingQuote.Id,
            EffectiveDate = System.today(),
            Status = 'Draft',
            //ContractId = con.Id,
            Pricebook2Id = Test.getStandardPricebookId()
        );
        insert ord;
        
        // Try to create quote with same estimation number on different opp
        String csvContent = 'ESTIMATION DETAILS\n' +
                           'Estimation Number,EST-99999\n' +
                           'Contract Term,5 Years\n\n' +
                           'SITE INFORMATION\n' +
                           'Site Name,Test Site\n\n' +
                           'SKU INFORMATION\n' +
                           'SKU,Description,Quantity,Price\n' +
                           'TEST-SWITCH-001,Test Switch,5,500\n';
        
        ContentVersion cv = new ContentVersion(
            Title = 'Test CSV',
            PathOnClient = 'test.csv',
            VersionData = Blob.valueOf(csvContent),
            IsMajorVersion = true
        );
        insert cv;
        
        ContentVersion insertedCV = [SELECT ContentDocumentId FROM ContentVersion WHERE Id = :cv.Id];
        
        Test.startTest();
        Map<String, Object> result = CSVQuoteProcessor.processCSV(opp2.Id, insertedCV.ContentDocumentId);
        Test.stopTest();
        
        //System.assertEquals(false, result.get('success'), 'Should fail for different opportunity');
        //System.assertEquals(true, result.get('isDuplicateOtherOpp'), 'Should flag as duplicate'); 
    }
    
    @isTest
static void testServiceTypeValidation_BlankProductType() {
    // Tests: Product Type is blank → service type from CSV should be SKIPPED
    Opportunity opp = [SELECT Id, AccountId FROM Opportunity LIMIT 1];
    
    // Product with NO product type set
    Product2 nwaProduct = new Product2(
        Name = 'NWA100',
        ProductCode = 'NWA100',
        Family = 'Access Point',
        Product_Type__c = null,  // blank product type
        IsActive = true
    );
    insert nwaProduct;
    
    PricebookEntry pbe = new PricebookEntry(
        Pricebook2Id = Test.getStandardPricebookId(),
        Product2Id = nwaProduct.Id,
        UnitPrice = 500,
        IsActive = true
    );
    insert pbe;
    
    SBQQ__Quote__c quote = new SBQQ__Quote__c(
        SBQQ__Opportunity2__c = opp.Id,
        SBQQ__Account__c = opp.AccountId,
        SBQQ__Primary__c = true,
        SBQQ__SubscriptionTerm__c = 60,
        SBQQ__StartDate__c = System.today(),
        Estimation_Number__c = 'EST-NWA-001'
    );
    insert quote;
    
    // Mock line item with a service type value that should be invalid
    // for a blank product type
    Map<String, Object> record = new Map<String, Object>{
        'Id' => quote.Id,  // reusing for mock; any string works as key
        'SBQQ__ProductCode__c' => 'NWA100',
        'SBQQ__Quantity__c' => 1,
        'SBQQ__RequiredBy__c' => null,
        'ACV_Price__c' => 500,
        'TCV_Price__c' => 2500,
        'Custom_Sort_Order__c' => null
    };
    
    Map<String, Object> lineItem = new Map<String, Object>{
        'record' => record
    };
    
    List<Object> mockItems = new List<Object>{ lineItem };
    CSVQuoteProcessor.mockLineItems = mockItems;
    
    // CSV has 'Lite' service type for NWA100 which has blank product type
    String csvContent = 'ESTIMATION DETAILS\n' +
                       'Estimation Number,EST-NWA-001\n' +
                       'Contract Term,5 Years\n\n' +
                       'SITE INFORMATION\n' +
                       'Site Name,Test Site\n' +
                       'Site Address,789 NWA Street\n\n' +
                       'SKU INFORMATION\n' +
                       'SKU,Description,Quantity,Price,Service Type\n' +
                       'NWA100,NWA Access Point,1,500,Lite\n\n' +
                       'APPENDIX B\n' +
                       'Space Type,Enterprise\n';
    
    ContentVersion cv = new ContentVersion(
        Title = 'NWA Test CSV',
        PathOnClient = 'nwa_test.csv',
        VersionData = Blob.valueOf(csvContent),
        IsMajorVersion = true
    );
    insert cv;
    ContentVersion insertedCV = [SELECT ContentDocumentId FROM ContentVersion WHERE Id = :cv.Id];
    
    Test.startTest();
    Map<String, Object> result = CSVQuoteProcessor.processCSV(opp.Id, insertedCV.ContentDocumentId);
    Test.stopTest();
    
    System.assertEquals(true, result.get('success'), 'Processing should succeed');
    
    // Verify Service_Type__c was NOT set (should remain blank)
    // The mock record map is updated in-place during processing
    String serviceTypeSet = (String) record.get('Service_Type__c');
    System.assertEquals(null, serviceTypeSet, 
        'Service Type should be null/blank when Product Type is blank');
}


@isTest
static void testServiceTypeValidation_ValidProductType_WrongServiceType() {
    // Tests: Product Type is set but CSV service type is NOT valid for it → should be SKIPPED
    Opportunity opp = [SELECT Id, AccountId FROM Opportunity LIMIT 1];
    
    // Product WITH a product type that has restricted dependent service types
    Product2 switchProduct = new Product2(
        Name = 'Switch With Type',
        ProductCode = 'SWT-TYPED-001',
        Family = 'Switches',
        Product_Type__c = 'Hardware',
        IsActive = true
    );
    insert switchProduct;
    
    PricebookEntry pbe = new PricebookEntry(
        Pricebook2Id = Test.getStandardPricebookId(),
        Product2Id = switchProduct.Id,
        UnitPrice = 800,
        IsActive = true
    );
    insert pbe;
    
    SBQQ__Quote__c quote = new SBQQ__Quote__c(
        SBQQ__Opportunity2__c = opp.Id,
        SBQQ__Account__c = opp.AccountId,
        SBQQ__Primary__c = true,
        SBQQ__SubscriptionTerm__c = 60,
        SBQQ__StartDate__c = System.today(),
        Estimation_Number__c = 'EST-SWT-001'
    );
    insert quote;
    
    Map<String, Object> record = new Map<String, Object>{
        'Id' => quote.Id,
        'SBQQ__ProductCode__c' => 'SWT-TYPED-001',
        'SBQQ__Quantity__c' => 5,
        'SBQQ__RequiredBy__c' => null,
        'ACV_Price__c' => 800,
        'TCV_Price__c' => 4000,
        'Custom_Sort_Order__c' => null
    };
    
    Map<String, Object> lineItem = new Map<String, Object>{
        'record' => record
    };
    
    CSVQuoteProcessor.mockLineItems = new List<Object>{ lineItem };
    
    // 'Lite' is an invalid service type for 'Wired' product type
    String csvContent = 'ESTIMATION DETAILS\n' +
                       'Estimation Number,EST-SWT-001\n' +
                       'Contract Term,5 Years\n\n' +
                       'SITE INFORMATION\n' +
                       'Site Name,Test Site\n' +
                       'Site Address,111 Switch Lane\n\n' +
                       'SKU INFORMATION\n' +
                       'SKU,Description,Quantity,Price,Service Type\n' +
                       'SWT-TYPED-001,Switch With Type,5,800,Lite\n\n' +
                       'APPENDIX B\n' +
                       'Space Type,Enterprise\n';
    
    ContentVersion cv = new ContentVersion(
        Title = 'Switch Test CSV',
        PathOnClient = 'switch_test.csv',
        VersionData = Blob.valueOf(csvContent),
        IsMajorVersion = true
    );
    insert cv;
    ContentVersion insertedCV = [SELECT ContentDocumentId FROM ContentVersion WHERE Id = :cv.Id];
    
    Test.startTest();
    Map<String, Object> result = CSVQuoteProcessor.processCSV(opp.Id, insertedCV.ContentDocumentId);
    Test.stopTest();
    
    System.assertEquals(true, result.get('success'), 'Processing should succeed');
    
    // Service type should NOT have been set since 'Lite' is invalid for 'Wired'
    String serviceTypeSet = (String) record.get('Service_Type__c');
    System.assertNotEquals('Lite', serviceTypeSet, 
        'Invalid service type should not be set on quote line');
}

@isTest
static void testServiceTypeValidation_ValidProductType_CorrectServiceType() {
    // Tests: Product Type is set AND CSV service type IS valid → should be SET
    Opportunity opp = [SELECT Id, AccountId FROM Opportunity LIMIT 1];
    
    // Get actual valid service type values from the picklist metadata
    // so this test is not hardcoded to a specific value
    Map<String, Set<String>> validMap = CSVQuoteProcessor.getValidServiceTypesByProductTypeTestOnly();
    
    // Find a product type that actually has valid service types
    String validProductType = null;
    String validServiceType = null;
    for (String pt : validMap.keySet()) {
        if (String.isNotBlank(pt) && !validMap.get(pt).isEmpty()) {
            validProductType = pt;
            validServiceType = new List<String>(validMap.get(pt))[0];
            break;
        }
    }
    
    // If no dependent picklist values exist in this org, skip gracefully
    if (validProductType == null) {
        System.debug('No dependent service type values found — skipping assertion');
        return;
    }
    
    Product2 prod = new Product2(
        Name = 'Valid ST Product',
        ProductCode = 'VST-PROD-001',
        Family = 'Switches',
        Product_Type__c = validProductType,
        IsActive = true
    );
    insert prod;
    
    PricebookEntry pbe = new PricebookEntry(
        Pricebook2Id = Test.getStandardPricebookId(),
        Product2Id = prod.Id,
        UnitPrice = 600,
        IsActive = true
    );
    insert pbe;
    
    SBQQ__Quote__c quote = new SBQQ__Quote__c(
        SBQQ__Opportunity2__c = opp.Id,
        SBQQ__Account__c = opp.AccountId,
        SBQQ__Primary__c = true,
        SBQQ__SubscriptionTerm__c = 60,
        SBQQ__StartDate__c = System.today(),
        Estimation_Number__c = 'EST-VST-001'
    );
    insert quote;
    
    Map<String, Object> record = new Map<String, Object>{
        'Id' => quote.Id,
        'SBQQ__ProductCode__c' => 'VST-PROD-001',
        'SBQQ__Quantity__c' => 3,
        'SBQQ__RequiredBy__c' => null,
        'ACV_Price__c' => 600,
        'TCV_Price__c' => 3000,
        'Custom_Sort_Order__c' => null
    };
    
    Map<String, Object> lineItem = new Map<String, Object>{
        'record' => record
    };
    
    CSVQuoteProcessor.mockLineItems = new List<Object>{ lineItem };
    
    String csvContent = 'ESTIMATION DETAILS\n' +
                       'Estimation Number,EST-VST-001\n' +
                       'Contract Term,5 Years\n\n' +
                       'SITE INFORMATION\n' +
                       'Site Name,Test Site\n' +
                       'Site Address,222 Valid Street\n\n' +
                       'SKU INFORMATION\n' +
                       'SKU,Description,Quantity,Price,Service Type\n' +
                       'VST-PROD-001,Valid ST Product,3,600,' + validServiceType + '\n\n' +
                       'APPENDIX B\n' +
                       'Space Type,Enterprise\n';
    
    ContentVersion cv = new ContentVersion(
        Title = 'Valid ST CSV',
        PathOnClient = 'valid_st.csv',
        VersionData = Blob.valueOf(csvContent),
        IsMajorVersion = true
    );
    insert cv;
    ContentVersion insertedCV = [SELECT ContentDocumentId FROM ContentVersion WHERE Id = :cv.Id];
    
    Test.startTest();
    Map<String, Object> result = CSVQuoteProcessor.processCSV(opp.Id, insertedCV.ContentDocumentId);
    Test.stopTest();
    
    System.assertEquals(true, result.get('success'), 'Processing should succeed');
    
    // Service type SHOULD be set since it was valid
    String serviceTypeSet = (String) record.get('Service_Type__c');
    System.assertEquals(validServiceType, serviceTypeSet, 
        'Valid service type should be set on quote line');
}
}