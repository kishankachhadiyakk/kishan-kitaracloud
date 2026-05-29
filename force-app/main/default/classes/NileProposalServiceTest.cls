@IsTest
public class NileProposalServiceTest {

    /* -----------------------------
       Test Data Setup
       ----------------------------- */
    @TestSetup
    static void setupTestData() {
        // Create a test Account
        Account ac =  Datafactory.createAccount();
        
        // Create a test Location
        Locations__c loc = Datafactory.createLocation(ac);
        
        // Create a test Opportunity
        Opportunity opp =  Datafactory.createOpportunity(ac);
        
        // Create a test Quote
        SBQQ__Quote__c quote =  Datafactory.createQuote(ac, opp);
        SBQQ__Quote__c quote1 =  Datafactory.createQuote(ac, opp);
               
        // Create a test Pricebook2
        Pricebook2 standardPricebook = DataFactory.updatePricebook();
        
        // Create a test Product2
        Product2 testProduct = DataFactory.createProduct();
        
        // Create a test PricebookEntry
        PricebookEntry standardPricebookEntry = DataFactory.createPricebookEntry(standardPricebook, testProduct);
        
        // Create a test QuoteLine
        SBQQ__QuoteLine__c testQuoteLine = DataFactory.createQuoteLine(quote, ac, loc, testProduct, standardPricebookEntry);
    }

    /* -----------------------------
       generateAndAttachPDF
       ----------------------------- */
    @IsTest
    static void testGenerateAndAttachPDF() {
        SBQQ__Quote__c quote = [SELECT Id FROM SBQQ__Quote__c LIMIT 1];

        Test.startTest();
        String contentDocId =
            NileProposalService.generateAndAttachPDF(quote.Id);
        Test.stopTest();

        System.assertNotEquals(null, contentDocId);
    }

    /* -----------------------------
       generatePDFForDownload
       ----------------------------- */
    @IsTest
    static void testGeneratePDFForDownload() {
        SBQQ__Quote__c quote = [SELECT Id FROM SBQQ__Quote__c LIMIT 1];

        Test.startTest();
        String contentDocId =
            NileProposalService.generatePDFForDownload(quote.Id);
        Test.stopTest();

        System.assertNotEquals(null, contentDocId);
    }

    /* -----------------------------
       saveWordFile
       ----------------------------- */
    @IsTest
    static void testSaveWordFile() {
        SBQQ__Quote__c quote = [SELECT Id FROM SBQQ__Quote__c LIMIT 1];

        String base64Data =
            EncodingUtil.base64Encode(Blob.valueOf('Test Word Content'));

        Test.startTest();
        Id contentDocId = NileProposalService.saveWordFile(
            quote.Id,
            'Test_Word_File',
            base64Data
        );
        Test.stopTest();

        System.assertNotEquals(null, contentDocId);
    }

    /* -----------------------------
       getProposalData
       ----------------------------- */
    @IsTest
    static void testGetProposalData() {
        SBQQ__Quote__c quote = [SELECT Id FROM SBQQ__Quote__c LIMIT 1];
		
        Test.startTest();
        NileProposalService.ProposalDTO dto =
            NileProposalService.getProposalData(quote.Id);
        NileProposalService.loadQuoteData(quote.Id);
        NileProposalService.getAllowedProfiles();
        Test.stopTest();

        System.assertNotEquals(null, dto);
        System.assertNotEquals(null, dto.quote);
        System.assert(dto.lines.size() > 0);
        System.assert(dto.linesUL.size() > 0);
    }
}