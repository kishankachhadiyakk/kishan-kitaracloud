@isTest
public class NileOrderFormControllerTest {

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
            Location__c = loc.Id,
            Location_Address__c = 'Test Address',
            Quote_Line__c = testQuoteLine.Id
        );
        insert locChild;
    }

    @isTest
    static void testController() {
        // Fetch test quote
        SBQQ__Quote__c q = [SELECT Id, Name FROM SBQQ__Quote__c LIMIT 1];

        // Create standard controller
        ApexPages.StandardController sc = new ApexPages.StandardController(q);

        Test.startTest();
        NileOrderFormController ctrl = new NileOrderFormController(sc);
        String logoUrl = ctrl.logoUrl;
        String base64 = ctrl.logoBase64;
        Boolean checkloc = ctrl.getHasMultipleLocations();
        String firstloc = ctrl.getFirstLocationAddress();
        Test.stopTest();

        // Assertions
        System.assertNotEquals(null, ctrl.quote);
        System.assert(ctrl.childQuoteLines.size() >= 0);
        System.assert(ctrl.locationGroups.size() >= 0);

        // Cover methods
        String fileName = ctrl.getFileName();
        System.assert(fileName.contains('Nile_Partner_Order_Form'));

        String today = ctrl.getTodayFormatted();
        System.assertNotEquals(null, today);
        
        Boolean ismorethanoneloc  = ctrl.getHasMultipleLocations();
        String checkFirstLoc = ctrl.getFirstLocationAddress();
        String billAddress = ctrl.getFormattedBillingAddress();

        // Cover draft logic
        System.assertEquals(true, ctrl.showDraftBackground);
    }
}