/**@@
#TRIGGER NAME          :    ContentDocumentLink
#HANDLER CLASS NAME    :    TriggerContentDocumentLinkHandler
#HELPER CLASS NAME     :    TriggerContentDocumentLinkHelper
#TEST CLASS			   :	ContentDocumentLinkTriggerTest
#DESCRIPTION           :    This trigger handles after insert events on the ContentDocumentLink object
@@**/
@isTest
public class ContentDocumentLinkTriggerTest {
    @isTest
    static void testLinkQuoteFilesWithOpportunity() {
        // Create a test Account
        Account ac =  Datafactory.createAccount();
        
        Locations__c loc = Datafactory.createLocation(ac);
        
        // Create a test Opportunity
        Opportunity opp =  Datafactory.createOpportunity(ac);
        
        // Create a test Quote
        SBQQ__Quote__c quote =  Datafactory.createQuote(ac, opp);
        
        // Create test content versions
        ContentVersion completedDoc = new ContentVersion(
            Title = 'Quote_completed',
            PathOnClient = 'Quote_completed.pdf',
            VersionData = Blob.valueOf('Test Content'),
            Origin = 'H'
        );
        
        ContentVersion nonCompletedDoc = new ContentVersion(
            Title = 'Quote_draft',
            PathOnClient = 'Quote_draft.pdf',
            VersionData = Blob.valueOf('Test Content'),
            Origin = 'H'
        );
        
        insert new List<ContentVersion>{completedDoc, nonCompletedDoc};
            
            // Get the ContentDocumentIds
            completedDoc = [
                SELECT Id, ContentDocumentId 
                FROM ContentVersion 
                WHERE Id = :completedDoc.Id
            ];
        
        nonCompletedDoc = [
            SELECT Id, ContentDocumentId 
            FROM ContentVersion 
            WHERE Id = :nonCompletedDoc.Id
        ];
        
        // Create content document links for the quote
        List<ContentDocumentLink> contentLinks = new List<ContentDocumentLink>{
            new ContentDocumentLink(
                ContentDocumentId = completedDoc.ContentDocumentId,
                LinkedEntityId = quote.Id,
                ShareType = 'V'
            ),
                new ContentDocumentLink(
                    ContentDocumentId = nonCompletedDoc.ContentDocumentId,
                    LinkedEntityId = quote.Id,
                    ShareType = 'V'
                )
                };
                    
                    Test.startTest();
        // Insert the content document links
        insert contentLinks;
        Test.stopTest();
        
        // Verify the results using precise ID filtering
        ContentDocumentLink opportunityLink = [
            SELECT Id, ContentDocumentId, LinkedEntityId 
            FROM ContentDocumentLink 
            WHERE LinkedEntityId = :opp.Id 
            LIMIT 1
        ];
        
        // Assert that the link exists and is for the completed document
        System.assertNotEquals(null, opportunityLink, 'A link to the opportunity should exist');
        
        // Verify the linked document is the completed one
        ContentVersion linkedVersion = [
            SELECT Title 
            FROM ContentVersion 
            WHERE ContentDocumentId = :opportunityLink.ContentDocumentId
            LIMIT 1
        ];
        
        System.assertEquals(
            'Quote_completed', 
            linkedVersion.Title, 
            'Only the completed document should be linked to the opportunity'
        );
    }
    
    @isTest
    static void testLinkQuoteFilesWithNoOpportunity() {
        // Create test data without linking to an opportunity
        SBQQ__Quote__c testQuote = new SBQQ__Quote__c(
            SBQQ__Account__c = null,
            SBQQ__StartDate__c = system.today().addDays(30),
        	SBQQ__SubscriptionTerm__c = 60
        );
        insert testQuote;
        
        // Create test content version
        ContentVersion testDoc = new ContentVersion(
            Title = 'Quote_completed',
            PathOnClient = 'Quote_completed.pdf',
            VersionData = Blob.valueOf('Test Content'),
            Origin = 'H'
        );
        insert testDoc;
        
        // Get the ContentDocumentId
        testDoc = [
            SELECT Id, ContentDocumentId 
            FROM ContentVersion 
            WHERE Id = :testDoc.Id
        ];
        
        // Create content document link for the quote
        ContentDocumentLink testLink = new ContentDocumentLink(
            ContentDocumentId = testDoc.ContentDocumentId,
            LinkedEntityId = testQuote.Id,
            ShareType = 'V'
        );
        
        Test.startTest();
        // Insert the content document link
        insert testLink;
        Test.stopTest();
        
        // Verify no additional links were created
        List<SBQQ__Quote__c> quotesWithLinks = [
            SELECT Id, 
            (SELECT Id FROM ContentDocumentLinks)
            FROM SBQQ__Quote__c 
            WHERE Id != :testQuote.Id
        ];
        
        // Check that no other quotes have links
        Boolean hasOtherLinks = false;
        for (SBQQ__Quote__c quote : quotesWithLinks) {
            if (!quote.ContentDocumentLinks.isEmpty()) {
                hasOtherLinks = true;
                break;
            }
        }
        
        System.assert(!hasOtherLinks, 'No links should be created to other quotes');
    }
    
    @isTest
    static void testLinkQuoteFilesWithoutCompletedMarker() {
        // Create a test Account
        Account ac =  Datafactory.createAccount();
        
        Locations__c loc = Datafactory.createLocation(ac);
        loc.Floor__c = '77';
        update loc;
        
        // Create a test Opportunity
        Opportunity opp =  Datafactory.createOpportunity(ac);
        
        // Create a test Quote
        SBQQ__Quote__c quote =  Datafactory.createQuote(ac, opp);
        
        // Create test content version
        ContentVersion testDoc = new ContentVersion(
            Title = 'Quote_draft',
            PathOnClient = 'Quote_draft.pdf',
            VersionData = Blob.valueOf('Test Content'),
            Origin = 'H'
        );
        insert testDoc;
        
        // Get the ContentDocumentId
        testDoc = [
            SELECT Id, ContentDocumentId 
            FROM ContentVersion 
            WHERE Id = :testDoc.Id
        ];
        
        // Create content document link for the quote
        ContentDocumentLink testLink = new ContentDocumentLink(
            ContentDocumentId = testDoc.ContentDocumentId,
            LinkedEntityId = quote.Id,
            ShareType = 'V'
        );
        
        Test.startTest();
        // Insert the content document link
        insert testLink;
        Test.stopTest();
        
        // Verify no additional links were created
        List<ContentDocumentLink> opportunityLinks = [
            SELECT Id 
            FROM ContentDocumentLink 
            WHERE LinkedEntityId = :opp.Id
        ];
        
        System.assertEquals(0, opportunityLinks.size(), 'No links should be created for non-completed files');
    }
    
    @isTest
    static void linkDocusignEnvelopDocumentwithCPQquote() {
        // Create a test Account
        Account ac =  Datafactory.createAccount();
        
        Locations__c loc = Datafactory.createLocation(ac);
        loc.Floor__c = '88,99';
        update loc;
        // Create a test Opportunity
        Opportunity opp =  Datafactory.createOpportunity(ac);
        
        // Create a test Quote
        SBQQ__Quote__c quote =  Datafactory.createQuote(ac, opp);
        quote.Last_Document_Generate_Date__c = system.now();
        update quote;
        
        dfsle__Envelope__c env = new dfsle__Envelope__c();
        env.dfsle__SourceId__c = quote.Id;
        insert env;
        
        // Create test content versions
        ContentVersion completedDoc = new ContentVersion(
            Title = 'Quote_completed',
            PathOnClient = 'Quote_completed.pdf',
            VersionData = Blob.valueOf('Test Content'),
            Origin = 'H'
        );
        
        ContentVersion nonCompletedDoc = new ContentVersion(
            Title = 'Quote_draft',
            PathOnClient = 'Quote_draft.pdf',
            VersionData = Blob.valueOf('Test Content'),
            Origin = 'H'
        );
        
        insert new List<ContentVersion>{completedDoc, nonCompletedDoc};
            
            // Get the ContentDocumentIds
            completedDoc = [
                SELECT Id, ContentDocumentId 
                FROM ContentVersion 
                WHERE Id = :completedDoc.Id
            ];
        ContentDocumentLink cdlQuoteExisting = new ContentDocumentLink(
                ContentDocumentId = completedDoc.ContentDocumentId,
                LinkedEntityId = quote.Id,
                ShareType = 'V'
            );
        Insert cdlQuoteExisting;
        nonCompletedDoc = [
            SELECT Id, ContentDocumentId 
            FROM ContentVersion 
            WHERE Id = :nonCompletedDoc.Id
        ];
        
        // Create content document links for the quote
        List<ContentDocumentLink> contentLinks = new List<ContentDocumentLink>{
            new ContentDocumentLink(
                ContentDocumentId = completedDoc.ContentDocumentId,
                LinkedEntityId = env.Id,
                ShareType = 'V'
            ),
                new ContentDocumentLink(
                    ContentDocumentId = nonCompletedDoc.ContentDocumentId,
                    LinkedEntityId = env.Id,
                    ShareType = 'V'
                )
                };
                    
                    Test.startTest();
        // Insert the content document links
        insert contentLinks;
        Test.stopTest();
    }
}