/**@@
#TRIGGER NAME          :    ContentDocumentLink
#HANDLER CLASS NAME    :    TriggerContentDocumentLinkHandler
#HELPER CLASS NAME     :    TriggerContentDocumentLinkHelper
#TEST CLASS			   :	ContentDocumentLinkTriggerTest
#DESCRIPTION           :    This trigger handles after insert events on the ContentDocumentLink object
@@**/
public class TriggerContentDocumentLinkHelper {
    /**
    * Method Name      : linkQuoteFilesWithOpportunity
    * Description      : Link Sign Completed Docusign Document with Opportunity
    * @param newList   : Link new ContentDocumentLink records with Opportunity.
    **/
    public static void linkQuoteFilesWithOpportunity(List<ContentDocumentLink> newList) {
        try {
            Set<Id> quoteIds = new Set<Id>();
            Set<Id> contentDocumentIds = new Set<Id>();
            Map<Id, Id> quoteToOpportunityMap = new Map<Id, Id>();
            Map<Id, String> contentDocumentNameMap = new Map<Id, String>();
            Map<Id, String> contentDocumentFileExtensionMap = new Map<Id, String>();
            Map<Id, String> quoteIdNameMap = new Map<Id, String>();
            
            for (ContentDocumentLink cdl : newList) {
                if (cdl.LinkedEntityId.getSObjectType() == SBQQ__Quote__c.SObjectType) {
                    quoteIds.add(cdl.LinkedEntityId);
                    contentDocumentIds.add(cdl.ContentDocumentId);
                }
            }
            
            if (quoteIds.isEmpty()) {
                return;
            }
            
            for (ContentDocument cd : [SELECT Id, Title, FileExtension FROM ContentDocument WHERE Id IN :contentDocumentIds]) {
                contentDocumentNameMap.put(cd.Id, cd.Title);
                contentDocumentFileExtensionMap.put(cd.Id, cd.FileExtension);
            }
            
            for (SBQQ__Quote__c quote : [SELECT Id, Name, SBQQ__Opportunity2__c FROM SBQQ__Quote__c WHERE Id IN :quoteIds AND SBQQ__Opportunity2__c != null]) {
                quoteToOpportunityMap.put(quote.Id, quote.SBQQ__Opportunity2__c);
                quoteIdNameMap.put(quote.Id, quote.Name);
            }
            
            List<ContentDocumentLink> newLinks = new List<ContentDocumentLink>();
            List<ContentDocumentLink> linksToDelete = new List<ContentDocumentLink>();
            for (ContentDocumentLink cdl : newList) {
                if (quoteToOpportunityMap.containsKey(cdl.LinkedEntityId)) {
                    String fileName = contentDocumentNameMap.get(cdl.ContentDocumentId);
                    String fileExtension = contentDocumentFileExtensionMap.get(cdl.ContentDocumentId);
                    ContentDocumentLink newLink = cdl.clone();
                    newLink.LinkedEntityId = quoteToOpportunityMap.get(cdl.LinkedEntityId);
                    
                    if (fileName != null && fileName.containsIgnoreCase('_completed')) {
                        newLinks.add(newLink);
                    }
                    String quoteNumber = quoteIdNameMap.get(cdl.LinkedEntityId);
                    
                    if (((fileName != null && fileName.containsIgnoreCase('Proposal')) || fileName.containsIgnoreCase('Dummy Document')) && cdl.ShareType == 'I') {
                        ContentDocumentLink cdlToDelete = new ContentDocumentLink(Id = cdl.Id);
                        linksToDelete.add(cdlToDelete);
                    }
                }
            }
            
            if (!newLinks.isEmpty()) {
                insert newLinks;
            }
            
            if (!linksToDelete.isEmpty()) {
                delete linksToDelete;
            }
        } catch (Exception ex) {
            NileException.logException(ex);
        }
    }//END OF METHOD - linkSampleFilesWithOpportunity
    
    /**
    * Method Name      : linkDocusignEnvelopDocumentwithCPQquote
    * Description      : Link Document uploaded in Docusign Envelop with Quote
    * @param newList   : Link new ContentDocumentLink records.
    **/
    public static void linkDocusignEnvelopDocumentwithCPQquote(List<ContentDocumentLink> newList) {
        try {
            Set<Id> docusignEnvelopIds = new Set<Id>();
            Set<Id> contentDocumentIds = new Set<Id>();
            Map<Id, Id> envelopToQuoteMap = new Map<Id, Id>();
            Map<Id, String> contentDocumentNameMap = new Map<Id, String>();
            
            for (ContentDocumentLink cdl : newList) {
                if (cdl.LinkedEntityId.getSObjectType() == dfsle__Envelope__c.SObjectType) {
                    docusignEnvelopIds.add(cdl.LinkedEntityId);
                    contentDocumentIds.add(cdl.ContentDocumentId);
                }
            }
            
            if (docusignEnvelopIds.isEmpty()) {
                return;
            }
            
            for (ContentDocument cd : [SELECT Id, Title FROM ContentDocument WHERE Id IN :contentDocumentIds]) {
                contentDocumentNameMap.put(cd.Id, cd.Title);
            }
            
            for (dfsle__Envelope__c envelop : [SELECT Id, dfsle__SourceId__c FROM dfsle__Envelope__c WHERE Id IN :docusignEnvelopIds]) {
                envelopToQuoteMap.put(envelop.Id, envelop.dfsle__SourceId__c);
            }
            
            // Collect all quote IDs that will have new documents
            Set<Id> quoteIds = new Set<Id>(envelopToQuoteMap.values());
            
            // Query quotes to get Last_Document_Generate_Date__c
            Map<Id, SBQQ__Quote__c> quoteMap = new Map<Id, SBQQ__Quote__c>([
                SELECT Id, Last_Document_Generate_Date__c 
                FROM SBQQ__Quote__c 
                WHERE Id IN :quoteIds
            ]);
            
            // Get ContentDocumentLinks and associated ContentDocuments with CreatedDate
            Map<Id, ContentDocumentLink> linksToDeleteMap = new Map<Id, ContentDocumentLink>();
            
            // First get all content document links for the quotes
            List<ContentDocumentLink> allQuoteLinks = [
                SELECT Id, ContentDocumentId, LinkedEntityId
                FROM ContentDocumentLink 
                WHERE LinkedEntityId IN :quoteIds
            ];
            
            // Get all content document IDs
            Set<Id> allDocumentIds = new Set<Id>();
            for (ContentDocumentLink cdl : allQuoteLinks) {
                allDocumentIds.add(cdl.ContentDocumentId);
            }
            
            // Get creation dates for all documents
            Map<Id, Datetime> documentCreationDates = new Map<Id, Datetime>();
            for (ContentDocument doc : [SELECT Id, CreatedDate FROM ContentDocument WHERE Id IN :allDocumentIds]) {
                documentCreationDates.put(doc.Id, doc.CreatedDate);
            }
            
            // Determine which links to delete based on Last_Document_Generate_Date__c
            List<ContentDocumentLink> linksToDelete = new List<ContentDocumentLink>();
            for (ContentDocumentLink cdl : allQuoteLinks) {
                Id quoteId = cdl.LinkedEntityId;
                SBQQ__Quote__c quote = quoteMap.get(quoteId);
                if (quote.Last_Document_Generate_Date__c != null && 
                    documentCreationDates.containsKey(cdl.ContentDocumentId) && 
                    documentCreationDates.get(cdl.ContentDocumentId) >= quote.Last_Document_Generate_Date__c) {
                        linksToDelete.add(cdl);
                    }
            }
            
            // Delete links for documents generated after Last_Document_Generate_Date__c
            if (!linksToDelete.isEmpty()) {
                delete linksToDelete;
            }
            
            // Create new links
            List<ContentDocumentLink> newLinks = new List<ContentDocumentLink>();
            for (ContentDocumentLink cdl : newList) {
                if (envelopToQuoteMap.containsKey(cdl.LinkedEntityId)) {
                    String fileName = contentDocumentNameMap.get(cdl.ContentDocumentId);
                    
                    ContentDocumentLink newLink = cdl.clone();
                    newLink.LinkedEntityId = envelopToQuoteMap.get(cdl.LinkedEntityId);
                    newLinks.add(newLink);
                }
            }
            
            if (!newLinks.isEmpty()) {
                insert newLinks;
            }
        } catch (Exception ex) {
            NileException.logException(ex);
        }
    }//END OF METHOD - linkDocusignEnvelopDocumentwithCPQquote
}//END OF CLASS - TriggerContentDocumentLinkHelper