/**@@
#APEX CLASS NAME       :   quoteApprovalNotificationTest
#DESCRIPTION           :   This is test class for quoteApprovalNotification (Apex Class).
@@**/

@isTest
private class quoteApprovalNotificationTest {
    @TestSetup
    static void setupTestData() {
     /**
     * Create Test data
     */       
        // Create a test Account
        Account acc = DataFactory.createAccount();
        
        // Create a test Contact
        Contact con = DataFactory.createContact(acc);
        
        // Create a test Opportunity
        Opportunity opp = DataFactory.createOpportunity(acc);       
                
        // Create a test Location
        Locations__c loc = DataFactory.createLocation(acc);
        
        // Create a test Quote
        SBQQ__Quote__c quote = DataFactory.createQuote(acc, opp);
        
        // Create a test Product2
        Product2 testProduct = DataFactory.createProduct();
        
        // Create a test Pricebook2
        Pricebook2 standardPricebook = DataFactory.updatePricebook();
        
        // Create a test PricebookEntry
        PricebookEntry standardPricebookEntry = DataFactory.createPricebookEntry(standardPricebook, testProduct);
        
        // Create a test QuoteLine
        SBQQ__QuoteLine__c quoteLine = DataFactory.createQuoteLine(quote, acc, loc, testProduct, standardPricebookEntry);
        
        // Update a test Approval
        sbaa__Approval__c approval = DataFactory.createApprovalRecord('Approved', 25, 'Test Record 1', quote);
        update approval;
    }
 
    @isTest
    static void testApprovalNotifications() {
        // Retrieve approval record created in @TestSetup
        sbaa__Approval__c approval = [SELECT Id, CreatedById FROM sbaa__Approval__c 
                                    WHERE sbaa__RecordField__c = 'Test Record 1' LIMIT 1];
        
        Test.startTest();
        Integer initialEmailCount = Limits.getEmailInvocations();
        quoteApprovalNotification.Request req = new quoteApprovalNotification.Request();
        req.ApprovalId = approval.Id;
        quoteApprovalNotification.notificationsFromFlow(new List<quoteApprovalNotification.Request>{req});
        System.assertEquals(initialEmailCount + 1, Limits.getEmailInvocations(),'Expected one email to be sent from Flow');
        Test.stopTest();
    }
}