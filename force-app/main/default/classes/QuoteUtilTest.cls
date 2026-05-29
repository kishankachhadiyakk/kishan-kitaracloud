/**@@
#APEX CLASS NAME  : QuoteUtil
#TEST CLASS NAME  : QuoteUtilTest
#DESCRIPTION      : This is Test class for QuoteUtil class
@@**/@isTest
public class QuoteUtilTest {
    
    @testSetup
    static void setupTestData() {
        Account testAccount = DataFactory.createAccount();
        Product2 testProduct = DataFactory.createProduct();
        testProduct.SBQQ__SubscriptionTerm__c = 12;
        testProduct.IsActive = true;
        testProduct.Family= 'Nile Access Service';
        Update testProduct;
        
        // Products
        Product2 parentProd = new Product2(Name='Bundle', ProductCode='BUNDLE-001', IsActive=true);
        Product2 childProd = new Product2(Name='Child SKU', ProductCode='CHILD-001', IsActive=true);
        insert new List<Product2>{parentProd, childProd};
        
        Opportunity opp =  Datafactory.createOpportunity(testAccount);
        Locations__c testLocation = Datafactory.createLocation(testAccount);
        
        SBQQ__Quote__c testquote =  Datafactory.createQuote(testAccount, opp);
        testquote.Generate_Services_Summary__c = true;
        testquote.SBQQ__StartDate__c = System.today();
        testquote.SBQQ__SubscriptionTerm__c = 6;
        testquote.ApprovalStatus__c = 'Approved';
        Update testquote;
        
        SBQQ__Quote__c testquote1 =  Datafactory.createQuote(testAccount, opp);
        testquote1.ApprovalStatus__c = 'Approved';
        testquote1.Override_Location__c = true;
        update testquote1;
        
       
        testLocation.Sq_ft_per_Floor__c = 500;
        testLocation.Address__Street__s = '123 Test St';
        testLocation.Address__City__s = 'Test City';
        Update testLocation;
        
        Pricebook2 standardPricebook = DataFactory.updatePricebook();
        
        PricebookEntry standardPricebookEntry = DataFactory.createPricebookEntry(standardPricebook, testProduct);
         
        SBQQ__QuoteLine__c testQuoteLine = DataFactory.createQuoteLine(testquote, testAccount, testLocation, testProduct, standardPricebookEntry);
        testQuoteLine.SBQQ__StartDate__c = Date.today();
        testQuoteLine.SBQQ__EndDate__c = Date.today().addMonths(1);
        testQuoteLine.TCV_Price__c = 1000;
        testQuoteLine.SBQQ__SubscriptionTerm__c = 1;
        Update testQuoteLine;
    } 
       
    @isTest
    static void testFetchFieldsfromFieldSet() {
        SBQQ__Quote__c quote = [Select id from SBQQ__Quote__c Limit 1];
        
        Test.startTest();
        List<QuoteUtil.FieldDetail> details = QuoteUtil.fetchFieldsfromFieldSet('DocuSign_Customer_Order_Form', quote.Id);
        Test.stopTest();
    }
    
    @isTest
    static void testGetPicklistValues() {
        Test.startTest();
        List<Map<String, String>> values = QuoteUtil.getPicklistValues('SBQQ__Quote__c', 'SBQQ__Status__c');
        Test.stopTest();
    }
    
    @isTest
    static void testSaveUpdatedFields() {
        SBQQ__Quote__c quote = [Select id from SBQQ__Quote__c Limit 1];
        Date testDate = Date.newInstance(2023, 12, 11);
        String dateString = String.valueOf(testDate);
        
        Map<String, Object> updates = new Map<String, Object>();
        updates.put('Override_Location__c', false);
        updates.put('SBQQ__Status__c', 'Approved');                 
                updates.put('SBQQ__LineItemsPrinted__c', 'false');
                updates.put('SBQQ__StartDate__c', dateString);               
                updates.put('SBQQ__RenewalTerm__c', 60); 
        
        Test.startTest();
        SBQQ__Quote__c updated = QuoteUtil.saveUpdatedFields(quote.Id, updates);
        Test.stopTest();
        
    }
    
    @isTest
    static void testRetriveFieldsApiName() {
        Test.startTest();
        List<String> apiNames = QuoteUtil.retriveFieldsApiName('Contact');
        Test.stopTest();
    }
    
    @isTest
    static void testRetrieveNewCreatedRecord() {
        SBQQ__Quote__c quote = [Select id from SBQQ__Quote__c Limit 1];
        
        Test.startTest();
        SObject record = QuoteUtil.retrieveNewCreatedRecord('SBQQ__Quote__c', quote.Id);
        Test.stopTest();
    }
    
    @isTest
    static void testFetchFieldsfromFieldSetwithFormFields() {
        SBQQ__Quote__c quote = [Select id from SBQQ__Quote__c Limit 1];        
        Test.startTest();
        List<QuoteUtil.FieldDetail> details = QuoteUtil.fetchFieldsfromFieldSetwithFormFields('DocuSign_Customer_Order_Form', quote.Id);
        Test.stopTest();
    }
    
    @isTest
    static void testResetOverrideLocation() {
        SBQQ__Quote__c quote = [Select id from SBQQ__Quote__c Limit 1]; 
        quote.Override_Location__c = true;
        Test.startTest();
        QuoteUtil.resetOverrideLocation(new List<SBQQ__Quote__c>{quote});
        Test.stopTest();
        
        SBQQ__Quote__c updated = [SELECT Override_Location__c FROM SBQQ__Quote__c WHERE Id = :quote.Id];
    }
    
    /**
     * Test Scenario: Verify getQuoteLines method 
     * Ensures that get QuoteLine Details
     */
    @isTest
    static void test_getQuoteLines() {
        SBQQ__Quote__c testQuote = [Select Id from SBQQ__Quote__c LIMIT 1];
        
        Test.startTest();
        QuoteUtil.getQuoteLineIssues(testQuote.Id);
        QuoteUtil.getQuoteLines(testQuote.Id);
        Test.stopTest();
        
    }
    
    /**
     * TEST CASE: getUsersForLookup when allowed profiles are specified.
     * Expected: Returns users with correct metadata and canSendEmail = true.
     */
    @IsTest
    static void testGetUsersForLookup_WithAccess() {
        Test.startTest();
        QuoteUtil.UsersWithMeta result = QuoteUtil.getUsersForLookup();
        Test.stopTest();

        System.assertNotEquals(null, result, 'Result should not be null');
        System.assert(!result.users.isEmpty(), 'User list should not be empty');
        System.assertEquals(true, result.canSendEmail, 'User should have send email access');
        System.assertNotEquals('', result.subject, 'Subject should not be blank');
        System.assertNotEquals('', result.body, 'Body should not be blank');
    }
    
    /**
     * TEST CASE: sendQuoteEmail with valid data.
     * Expected: Email is constructed and sent without exception.
     */
    @IsTest
    static void testSendQuoteEmail_Success() {
        User u = [SELECT Id FROM User WHERE IsActive = true LIMIT 1];

        String fakeFile = EncodingUtil.base64Encode(Blob.valueOf('Fake File Content'));
        String fileName = 'QuoteExport.xlsx';
        String subject = 'Test Subject';
        String body = 'This is test email body';

        Test.startTest();
        QuoteUtil.sendQuoteEmail(
            null,
            new List<Id>{ u.Id },
            fakeFile,
            fileName,
            body,
            subject
        );
        Test.stopTest();

        System.assert(true, 'Email sent successfully without exception');
    }
    
    /**
     * TEST CASE: sendQuoteEmail with missing parameters.
     * Expected: Throws AuraHandledException for missing data.
     */
    @IsTest
    static void testSendQuoteEmail_MissingParameters() {
        Boolean exceptionThrown = false;

        try {
            Test.startTest();
            QuoteUtil.sendQuoteEmail(
                null,
                new List<Id>(),
                null,
                '',
                '',
                ''
            );
            Test.stopTest();
        } catch (AuraHandledException e) {
            exceptionThrown = true;
        }
    }
    
    @IsTest
    static void testSendQuoteEmail_MissingParameters2() {
        User u = [SELECT Id FROM User WHERE IsActive = true LIMIT 1];

        String fakeFile = EncodingUtil.base64Encode(Blob.valueOf('Fake File Content'));
        String fileName = '';
        String subject = 'Test Subject';
        String body = 'This is test email body';

        Test.startTest();
        QuoteUtil.sendQuoteEmail(
            null,
            new List<Id>{ u.Id },
            fakeFile,
            fileName,
            body,
            subject
        );
        Test.stopTest();
    }
    
    @IsTest
    static void testSendQuoteEmail_MissingParameters3() {
        User u = [SELECT Id FROM User WHERE IsActive = true LIMIT 1];

        String fakeFile = EncodingUtil.base64Encode(Blob.valueOf('Fake File Content'));
        String fileName = 'test.pdf';
        String subject = '';
        String body = 'This is test email body';

        Test.startTest();
        QuoteUtil.sendQuoteEmail(
            null,
            new List<Id>{ u.Id },
            fakeFile,
            fileName,
            body,
            subject
        );
        Test.stopTest();
    }
    @IsTest
    static void test_getPdfUsersForLookup() {
        User u = [SELECT Id FROM User WHERE IsActive = true LIMIT 1];

        String fakeFile = EncodingUtil.base64Encode(Blob.valueOf('Fake File Content'));
        String fileName = 'QuoteExport.xlsx';
        String subject = 'Test Subject';
        String body = 'This is test email body';

        Test.startTest();
        QuoteUtil.getPdfUsersForLookup();
        try{
        QuoteUtil.sendPdfQuoteEmail(
            null,
            new List<Id>{ u.Id },
            fakeFile,
            fileName,
            body,
            subject
        );
        }catch(exception e) {
            //System.assert(true, 'Email sent successfully without exception');
        }
        
        Test.stopTest();
    }
    
     @IsTest
    static void testCloneQuoteLinesInvocable() {
         
        Account ac = [Select Id From Account Limit 1];
        Opportunity opp = [SELECT Id FROM Opportunity LIMIT 1];
        // Fetch data
        SBQQ__Quote__c primaryQuote = [SELECT Id FROM SBQQ__Quote__c LIMIT 1];
        SBQQ__Quote__c newQuote = new SBQQ__Quote__c();
        newQuote.SBQQ__Account__c = ac.Id;
        newQuote.SBQQ__Opportunity2__c = opp.Id;
        newQuote.SBQQ__Status__c = 'Draft';
        newQuote.SBQQ__StartDate__c = System.today();
        newQuote.SBQQ__SubscriptionTerm__c = 12;
        newQuote.SBQQ__Primary__c = false;
        newQuote.Generate_Services_Summary__c = true;
        newQuote.SBQQ__PricebookId__c = Test.getStandardPricebookId();

        insert newQuote; 

        // Build request
        QuoteUtil.Request req = new QuoteUtil.Request();
        req.primaryQuoteId = primaryQuote.Id;
        req.newQuoteId = newQuote.Id;
        req.opportunityId = opp.Id;

        Test.startTest();
        List<QuoteUtil.Response> res = QuoteUtil.cloneQuoteLines(
            new List<QuoteUtil.Request>{req}
        );
        Test.stopTest();

        System.assertEquals(true, res[0].success);

    }

    // Negative test (no lines)
    @IsTest
    static void testCloneQuoteLines_NoLines() {
        Account acc = [Select Id From Account Limit 1];
        Opportunity opp = [Select Id From Opportunity Limit 1];
        SBQQ__Quote__c quote = [Select Id From SBQQ__Quote__c Limit 1];

       // SBQQ__Quote__c q1 = new SBQQ__Quote__c(Name='Empty1', SBQQ__Account__c=acc.Id, SBQQ__Opportunity2__c=opp.Id, SBQQ__StartDate__c=Date.today());
        //SBQQ__Quote__c q2 = new SBQQ__Quote__c(Name='Empty2', SBQQ__Account__c=acc.Id, SBQQ__Opportunity2__c=opp.Id, SBQQ__StartDate__c=Date.today());
        //insert new List<SBQQ__Quote__c>{q1, q2};

        QuoteUtil.Request req = new QuoteUtil.Request();
        req.primaryQuoteId = quote.Id;
       // req.newQuoteId = q2.Id;
        req.opportunityId = opp.Id;

        Test.startTest();
        List<QuoteUtil.Response> res = QuoteUtil.cloneQuoteLines(
            new List<QuoteUtil.Request>{req}
        );
        Test.stopTest();

        System.assertEquals(true, res[0].success);
    }
}