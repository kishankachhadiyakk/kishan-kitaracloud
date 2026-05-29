@isTest
public class QuoteDocuSignDirectUploadControllerTest {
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
            Quote_Line__c = testQuoteLine.Id
        );
        insert locChild;
    }
	// ─────────────────────────────────────────────
    // Test uploadAndGetVersionId (SUCCESS)
    // ─────────────────────────────────────────────
    @isTest
    static void testUploadAndGetVersionId() {
        SBQQ__Quote__c q = [SELECT Id FROM SBQQ__Quote__c LIMIT 1];

        String base64Data = EncodingUtil.base64Encode(
            Blob.valueOf('Test File Content')
        );

        Test.startTest();
        String versionId =
            QuoteDocuSignDirectUploadController.uploadAndGetVersionId(
                base64Data,
                'TestFile.pdf',
                q.Id
            );
        Test.stopTest();

        System.assertNotEquals(null, versionId);

        // Verify ContentVersion created
        ContentVersion cv = [
            SELECT Id, ContentDocumentId
            FROM ContentVersion
            WHERE Id = :versionId
        ];
        System.assertNotEquals(null, cv);

        // Verify ContentDocumentLink created
        List<ContentDocumentLink> links = [
            SELECT Id
            FROM ContentDocumentLink
            WHERE LinkedEntityId = :q.Id
        ];
        System.assert(!links.isEmpty());
    }

    // ─────────────────────────────────────────────
    // Test uploadAndGetVersionId (EXCEPTION)
    // ─────────────────────────────────────────────
    @isTest
    static void testUploadAndGetVersionId_Exception() {
        Boolean exceptionThrown = false;

        try {
            Test.startTest();
            QuoteDocuSignDirectUploadController.uploadAndGetVersionId(
                null, // invalid base64 → should fail
                'TestFile.pdf',
                null
            );
            Test.stopTest();
        } catch (AuraHandledException e) {
            exceptionThrown = true;
        }

        System.assertEquals(true, exceptionThrown);
    }

    // ─────────────────────────────────────────────
    // Test getDocuSignSendingUrl (SUCCESS)
    // ─────────────────────────────────────────────
    @isTest
    static void testGetDocuSignSendingUrl() {
        SBQQ__Quote__c q = [SELECT Id FROM SBQQ__Quote__c LIMIT 1];

        Test.startTest();
        String url =
            QuoteDocuSignDirectUploadController.getDocuSignSendingUrl(
                q.Id,
                '068XXXXXXXXXXXX' // dummy version Id
            );
        Test.stopTest();

        System.assertNotEquals(null, url);
        System.assert(url.contains('/apex/dfsle__Sending'));
    }

    
}