@isTest
public class NileCustomerOrderFormServiceTest {
	/* -----------------------------
       Test Data Setup
       ----------------------------- */
	@testSetup
    static void setupData() {
        
        // Account 
        Account acc = DataFactory.createAccount();
        // Location 
        Locations__c loc = DataFactory.createLocation(acc);
        
        // Opportunity
        Opportunity opp = DataFactory.createOpportunity(acc);
        
        // Customer Quote 
        SBQQ__Quote__c customerQuote =
            DataFactory.createQuote(acc, opp);
        customerQuote.ApprovalStatus__c = 'Pending';
        customerQuote.Override_Pricing_Calculator__c = false;
        customerQuote.ACV_NAS__c = 1000;
        customerQuote.SBQQ__BillingStreet__c = 'test street';
      	customerQuote.SBQQ__BillingCity__c = 'test city';
        customerQuote.SBQQ__BillingPostalCode__c = 'test city';
        customerQuote.SBQQ__BillingCountry__c = 'United States';
        customerQuote.SBQQ__BillingState__c = 'NY';
        update customerQuote;
        
        // Partner
        Partner__c partner = DataFactory.createPartner();
        
        // Partner Opportunity
        Opportunity partnerOpp =
            DataFactory.createOpportunity(acc);
        partnerOpp.Partner_Account__c = partner.Id;
        update partnerOpp;
        
        // Create a test Product2
        Product2 testProduct = DataFactory.createProduct();
        testProduct.ProductCode = 'NSW100';
        update testProduct;
        
        Product2 testProd2 = new Product2();
        testProd2.Name = 'Nile Access Service, Test Product Dont Worry';
        testProd2.ProductCode = 'NSW100';
        testProd2.IsActive = true;
        testProd2.SBQQ__SubscriptionTerm__c = 12;
        //testProd2.Family = 'Nile Access Service';
        testProd2.Sellable__c = true;
        testProd2.NetSuite_Id__c = 'NS_PROD_' + String.valueOf(DateTime.now().getTime());
        insert testProd2;
        
        // Create a test Pricebook2
        Pricebook2 standardPricebook = DataFactory.updatePricebook();
        
        // Create a test PricebookEntry
        PricebookEntry standardPricebookEntry = DataFactory.createPricebookEntry(standardPricebook, testProduct);
        PricebookEntry standardPricebookEntry2 = DataFactory.createPricebookEntry(standardPricebook, testProd2);
        
        SBQQ__ProductOption__c option = new SBQQ__ProductOption__c(
            SBQQ__ConfiguredSKU__c = testProduct.Id, // Parent Product
            SBQQ__OptionalSKU__c   = testProd2.Id,  // Child Product
            SBQQ__Number__c        = 1,
            SBQQ__Quantity__c      = 1,
            SBQQ__Required__c      = true,
            SBQQ__Type__c          = 'Component'
        );

insert option;
        
        // Partner Quote (Approved)
        SBQQ__Quote__c partnerQuote =
            DataFactory.createQuote(acc, partnerOpp);
        partnerQuote.ApprovalStatus__c = 'Approved';
        partnerQuote.Override_Pricing_Calculator__c = true;
       // partnerQuote.NSW100__c = 2;
        update partnerQuote;
        
        // Create a test QuoteLine
        SBQQ__QuoteLine__c testQuoteLine = DataFactory.createQuoteLine(partnerQuote, acc, loc, testProduct, standardPricebookEntry);
        SBQQ__QuoteLine__c childQL = new SBQQ__QuoteLine__c(
            SBQQ__Quote__c = partnerQuote.Id,
            SBQQ__Product__c = testProd2.Id,
            SBQQ__Quantity__c = 1,
            SBQQ__RequiredBy__c = testQuoteLine.Id,
            SBQQ__ProductOption__c = option.Id,
            SBQQ__ListPrice__c = 100,
            SBQQ__NetPrice__c = 100
        );
        insert childQL;
        
        // Child Quote Line
        Child_Quote_Line__c child = new Child_Quote_Line__c(
            Quote__c = customerQuote.Id,
            Description__c = 'Test Line',
            Quantity__c = 1
        );
        insert child;

        // Location Child Quote Line
        Location_Child_Quote_Line__c locChild = new Location_Child_Quote_Line__c(
            Quote__c = customerQuote.Id,
            Location_Address__c = 'Test Address',
            Quote_Line__c = testQuoteLine.Id,
            Location__c = loc.Id
        );
        insert locChild;
    }
    
    @isTest
    static void testGenerateAndAttachOrderFormPDF() {
        SBQQ__Quote__c q = [SELECT Id FROM SBQQ__Quote__c LIMIT 1];

        Test.startTest();
        String docId = NileCustomerOrderFormService.generateAndAttachOrderFormPDF(q.Id);
        Test.stopTest();

        System.assertNotEquals(null, docId);

        // Verify ContentDocumentLink created
        List<ContentDocumentLink> links = [
            SELECT Id FROM ContentDocumentLink WHERE LinkedEntityId = :q.Id
        ];
    }

    @isTest
    static void testGeneratePDF_NullQuoteId() {
        Test.startTest();
        String result = NileCustomerOrderFormService.generateAndAttachOrderFormPDF(null);
        Test.stopTest();

        System.assertEquals(null, result);
    }

    @isTest
    static void testSaveOrderFormWordFile() {
        SBQQ__Quote__c q = [SELECT Id FROM SBQQ__Quote__c LIMIT 1];

        String base64Data = EncodingUtil.base64Encode(Blob.valueOf('Test Word Content'));

        Test.startTest();
        Id docId = NileCustomerOrderFormService.saveOrderFormWordFile(
            q.Id,
            'Test_File',
            base64Data
        );
        Test.stopTest();

    }

    @isTest
    static void testGetOrderFormData() {
        SBQQ__Quote__c q = [SELECT Id FROM SBQQ__Quote__c LIMIT 1];

        Test.startTest();
        NileCustomerOrderFormService.OrderFormDTO dto =
            NileCustomerOrderFormService.getOrderFormData(q.Id);
        Test.stopTest();
    }

    @isTest
    static void testLoadOrderFormQuoteData() {
        SBQQ__Quote__c q = [SELECT Id FROM SBQQ__Quote__c LIMIT 1];

        Test.startTest();
        SBQQ__Quote__c result =
            NileCustomerOrderFormService.loadOrderFormQuoteData(q.Id);
        Test.stopTest();

    }

    @isTest
    static void testGetOrderFormAllowedProfiles() {
        Test.startTest();
        String result = NileCustomerOrderFormService.getOrderFormAllowedProfiles();
        Map<String, String> result1 = NileCustomerOrderFormService.getStateMappings();
        Map<String, String> result2 = NileCustomerOrderFormService.getCountryMappings();
        Test.stopTest();

    }
}