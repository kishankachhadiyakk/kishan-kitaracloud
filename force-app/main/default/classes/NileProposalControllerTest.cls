@IsTest
public class NileProposalControllerTest {
    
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
        
        // Create a test Pricebook2
        Pricebook2 standardPricebook = DataFactory.updatePricebook();
        
        // Create a test PricebookEntry
        PricebookEntry standardPricebookEntry = DataFactory.createPricebookEntry(standardPricebook, testProduct);
        
        // Partner Quote (Approved)
        SBQQ__Quote__c partnerQuote =
            DataFactory.createQuote(acc, partnerOpp);
        partnerQuote.ApprovalStatus__c = 'Approved';
        partnerQuote.Override_Pricing_Calculator__c = true;
       // partnerQuote.NSW100__c = 2;
        update partnerQuote;
        
        // Create a test QuoteLine
        SBQQ__QuoteLine__c testQuoteLine = DataFactory.createQuoteLine(partnerQuote, acc, loc, testProduct, standardPricebookEntry);
    }
    
    @IsTest
    static void testCustomerProposalDraft() {
        
        List<SBQQ__Quote__c> quotes =
            [SELECT Id FROM SBQQ__Quote__c WHERE ApprovalStatus__c = 'Pending'];
        
        System.assert(!quotes.isEmpty(), 'Draft quote should exist');
        
        ApexPages.StandardController sc =
            new ApexPages.StandardController(quotes[0]);
        NileProposalController controller =
            new NileProposalController(sc);
        
        System.assertEquals(true, controller.showDraftBackground);
        System.assertEquals('Customer Proposal', controller.getProposalTitle());
        System.assertEquals(true, controller.getShowSiteMetrics());
        System.assertEquals(false, controller.getShowCustomerBOM());
    }
    
    @IsTest
    static void testCustomerBOMRows() {
        
        List<SBQQ__Quote__c> quotes =
            [SELECT Id FROM SBQQ__Quote__c WHERE ApprovalStatus__c = 'Approved'];
        
        System.assert(!quotes.isEmpty(), 'Approved quote should exist');
        
        ApexPages.StandardController sc = new ApexPages.StandardController(quotes[0]);
        NileProposalController controller = new NileProposalController(sc);
        
        List<NileProposalController.BOMRow> rows =  controller.getCustomerBOMRows();
    }
    
    // -------------------------
    // File Name Generation
    // -------------------------
    @IsTest
    static void testFileName() {
        
        List<SBQQ__Quote__c> quotes =
            [SELECT Id, Name FROM SBQQ__Quote__c LIMIT 1];
        
        System.assert(!quotes.isEmpty(), 'At least one quote should exist');
        
        ApexPages.StandardController sc = new ApexPages.StandardController(quotes[0]);
        NileProposalController controller = new NileProposalController(sc);
        
    }
    
    // -------------------------
    // Logo Base64 & URL Coverage
    // -------------------------
    @IsTest
    static void testLogoProperties() {
        
        List<SBQQ__Quote__c> quotes =
            [SELECT Id FROM SBQQ__Quote__c LIMIT 1];
        
        System.assert(!quotes.isEmpty(), 'Quote must exist');
        
        ApexPages.StandardController sc = new ApexPages.StandardController(quotes[0]);
        NileProposalController controller = new NileProposalController(sc);
        
        // ---- logoBase64 ----
        String base64Logo = controller.logoBase64;
        System.assertNotEquals(null, base64Logo, 'Base64 logo should not be null' );
        
        // ---- logoUrl ----
        String logoUrl = controller.logoUrl;
        System.assertNotEquals(  null, logoUrl,  'Logo URL should not be null' );
    }
    
    // -----------------------------------
    // Customer Proposal Name + Agreement
    // -----------------------------------
    @IsTest
    static void testCustomerPartnerOrCustomerName() {
        
        SBQQ__Quote__c customerQuote = [SELECT Id, SBQQ__Account__r.Name FROM SBQQ__Quote__c WHERE ApprovalStatus__c = 'Pending' LIMIT 1];
        
        ApexPages.StandardController sc = new ApexPages.StandardController(customerQuote);
        NileProposalController controller = new NileProposalController(sc);
        
        // getPartnerOrCustomerName()
        String nameResult = controller.getPartnerOrCustomerName();
        System.assertEquals(  customerQuote.SBQQ__Account__r.Name,  nameResult, 'Customer proposal should return Account name');
        
        // getSubscriptionAgreementPrefix()
        String prefix = controller.getSubscriptionAgreementPrefix();
        System.assertEquals( 'Nile Master Subscription Agreement found at ', prefix, 'Customer proposal should return customer agreement text' );
    }
    
    // -----------------------------------
    // Partner Proposal Name + Agreement
    // -----------------------------------
    @IsTest
    static void testPartnerPartnerOrCustomerName() {
        
        SBQQ__Quote__c partnerQuote = [ SELECT Id, Partner_Name_Formula__c FROM SBQQ__Quote__c WHERE ApprovalStatus__c = 'Approved' LIMIT 1 ];
        
        ApexPages.StandardController sc = new ApexPages.StandardController(partnerQuote);
        NileProposalController controller = new NileProposalController(sc);
        
        // getPartnerOrCustomerName()
        String nameResult = controller.getPartnerOrCustomerName();
        System.assertEquals(partnerQuote.Partner_Name_Formula__c, nameResult, 'Partner proposal should return Partner name' );
        
        // getSubscriptionAgreementPrefix()
        String prefix = controller.getSubscriptionAgreementPrefix();
        System.assertEquals('The Channel Partner will include in their proposal to the end-user a link to the Nile Master Subscription Agreement found at ',
                            prefix,'Partner proposal should return partner agreement text');
    }
    
}