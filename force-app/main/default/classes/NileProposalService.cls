/**@@
#APEX CLASS NAME  : NileProposalService
#DESCRIPTION      : This Apex class used to Generate Proposal
@@**/
public class NileProposalService {
    
    /**@@
		#Method Name   : generateAndAttachPDF
        #DESCRIPTION   : This method is used to generate and attach pdf Proposal to record
        #Paramaters    : QuoteId (String)
		#Return Type   : String
    @@**/
    @AuraEnabled
    public static String generateAndAttachPDF(String quoteId) {
        try {
            // Validate input
            if (String.isBlank(quoteId)) {
                throw new AuraHandledException('Quote ID is required');
            }
            
            // Get quote information
            SBQQ__Quote__c quote = [
                SELECT Id, Name , SBQQ__Opportunity2__r.Partner_Account__c, ApprovalStatus__c
                FROM SBQQ__Quote__c 
                WHERE Id = :quoteId 
                LIMIT 1
            ];
            
            // Generate PDF using PageReference
            PageReference pdfPage = Page.proposeQuoteVFpage;
            pdfPage.getParameters().put('id', quoteId);
            
            Blob pdfBlob;
            if (Test.isRunningTest()) {
                pdfBlob = Blob.valueOf('Test PDF Content for Partner Proposal');
            } else {
                pdfBlob = pdfPage.getContentAsPDF();
            }
            
            // Create file name with timestamp
          //  String fileName = quote.SBQQ__Opportunity2__r.Partner_Account__c == null ? 'Customer_Proposal_': 'Partner_Proposal_' + 
            //    quote.Name + '_' + 
            //    Datetime.now().format('yyyy-MM-dd_HHmmss');
                
            String draftSuffix = quote.ApprovalStatus__c == 'Approved' ? '' : 'Draft_';
            
            String fileName =
                (quote.SBQQ__Opportunity2__r.Partner_Account__c == null ? 'Nile_Customer_Proposal_' : 'Nile_Partner_Proposal_') +
                draftSuffix +
                quote.Name + '_' + Datetime.now().format('yyyy-MM-dd');
            
            
            // Create ContentVersion (the file)
            ContentVersion cv = new ContentVersion();
            cv.Title = fileName;
            cv.PathOnClient = fileName + '.pdf';
            cv.VersionData = pdfBlob;
            cv.IsMajorVersion = true;
            cv.Description = 'Partner Proposal generated on ' + Datetime.now().format('MMMM dd, yyyy');
            insert cv;
            
            // Get ContentDocumentId
            ContentVersion insertedCV = [
                SELECT ContentDocumentId 
                FROM ContentVersion 
                WHERE Id = :cv.Id 
                LIMIT 1
            ];
            
            // Link to Quote record
            ContentDocumentLink cdl = new ContentDocumentLink();
            cdl.ContentDocumentId = insertedCV.ContentDocumentId;
            cdl.LinkedEntityId = quoteId;
            cdl.ShareType = 'V'; // Viewer permission
            cdl.Visibility = 'AllUsers';
            insert cdl;
            
            // Return ContentDocumentId (changed from ContentVersion Id)
            return insertedCV.ContentDocumentId;
            
        } catch (Exception e) {
            NileException.logException(e); return null;
        } //End of catch
    }
    
    /**@@
		#Method Name   : generatePDFForDownload
        #DESCRIPTION   : This method is used to generate pdf Proposal to download
        #Paramaters    : QuoteId (String)
		#Return Type   : String
    @@**/
    @AuraEnabled
    public static String generatePDFForDownload(String quoteId) {
        try {
            // Validate input
            if (String.isBlank(quoteId)) {
                throw new AuraHandledException('Quote ID is required');
            }
            
            // Get quote information
            SBQQ__Quote__c quote = [
                SELECT Id, Name , SBQQ__Quote__c.SBQQ__Opportunity2__c, SBQQ__Quote__c.SBQQ__Opportunity2__r.Partner_Account__c, ApprovalStatus__c
                FROM SBQQ__Quote__c 
                WHERE Id = :quoteId 
                LIMIT 1
            ];
            
            // Generate PDF using PageReference
            PageReference pdfPage = Page.proposeQuoteVFpage;
            pdfPage.getParameters().put('id', quoteId);
            
            Blob pdfBlob;
            if (Test.isRunningTest()) {
                pdfBlob = Blob.valueOf('Test PDF Content for Partner Proposal');
            } else {
                pdfBlob = pdfPage.getContentAsPDF();
            }
            
            // Create file name with timestamp
            
            String draftSuffix = quote.ApprovalStatus__c == 'Approved' ? '' : 'Draft_';
            
            String fileName =
                (quote.SBQQ__Opportunity2__r.Partner_Account__c == null ? 'Nile_Customer_Proposal_' : 'Nile_Partner_Proposal_') +
                draftSuffix +
                quote.Name + '_' + Datetime.now().format('yyyy-MM-dd');

            
            // Create ContentVersion attached to current user
            ContentVersion cv = new ContentVersion();
            cv.Title = fileName;
            cv.PathOnClient = fileName + '.pdf';
            cv.VersionData = pdfBlob;
            cv.IsMajorVersion = true;
            cv.FirstPublishLocationId = UserInfo.getUserId(); // Attach to current user
            cv.Description = 'Partner Proposal for download - generated on ' + Datetime.now().format('MMMM dd, yyyy');
            insert cv;
            
            // Get ContentDocumentId for download
            ContentVersion insertedCV = [
                SELECT ContentDocumentId, Id
                FROM ContentVersion 
                WHERE Id = :cv.Id 
                LIMIT 1
            ];
            
            // Return ContentDocumentId for download
            return insertedCV.ContentDocumentId;
            
        } catch (Exception e) {
            NileException.logException(e); return null;
        }
    }// END OF generatePDFForDownload
    
    
    
    /**@@
		#Method Name   : saveWordFile
        #DESCRIPTION   : This method is used to generate pdf Proposal to download
        #Paramaters    : QuoteId (String), fileName (String), base64Data (String)
		#Return Type   : String
    @@**/
    @AuraEnabled
    public static Id saveWordFile(
        Id quoteId,
        String fileName,
        String base64Data
    ) {
        try{
            ContentVersion cv = new ContentVersion();
            cv.Title = fileName;
            cv.PathOnClient = fileName + '.docx';
            cv.VersionData = EncodingUtil.base64Decode(base64Data);
            insert cv;
            
            cv = [
                SELECT ContentDocumentId
                FROM ContentVersion
                WHERE Id = :cv.Id
            ];
            
            ContentDocumentLink cdl = new ContentDocumentLink();
            cdl.ContentDocumentId = cv.ContentDocumentId;
            cdl.LinkedEntityId = quoteId;
            cdl.ShareType = 'V';
            cdl.Visibility = 'AllUsers';
            insert cdl;
            
            return cv.ContentDocumentId;
        }catch (Exception ex){NileException.logException(ex); return null;
                             } //End of catch
    }// END OF saveWordFile
    
    
    @AuraEnabled(cacheable=true)
    public static ProposalDTO getProposalData(Id quoteId) {
        try{
            SBQQ__Quote__c q = [
                SELECT Id, SBQQ__Account__r.Name, Name, SBQQ__ExpirationDate__c, SBQQ__Opportunity2__r.Partner_Account__c, SBQQ__Opportunity2__r.Partner_Account__r.Name,
                SBQQ__SubscriptionTerm__c,ApprovalStatus__c,
                Override_Pricing_Calculator__c,
                SBQQ__BillingFrequency__c,
                SBQQ__PaymentTerms__c,
                SBQQ__RenewalTerm__c,
                Partner_Name_Formula__c,
                SBQQ__Opportunity2__r.Name,
                SBQQ__SalesRep__r.Name,
                SBQQ__SalesRep__r.Title,
                SBQQ__SalesRep__r.Email,
                SBQQ__SalesRep__r.Phone,
                /* BOM fields */
                NWA1000__c, NWA1100__c, NWA1050__c,
                NSW100__c, NSW200__c, NSW250__c,
                NSW1000__c, NSW1500__c,
                NHE1000__c, NHE2000__c,
                NSE1000__c, NWA1200__c, NWA1250__c
                FROM SBQQ__Quote__c
                WHERE Id = :quoteId
            ];
            
            List<SBQQ__QuoteLine__c> lines = [
                SELECT SBQQ__ProductName__c,
                Location_Name__c,
                SBQQ__StartDate__c,
                SBQQ__SubscriptionTerm__c,
                SBQQ__EndDate__c,
                Quantity_Formula__c,
                SBQQ__SubscriptionType__c,
                ACV_Price__c,
                TCV_Price__c,
                Is_Parent__c
                FROM SBQQ__QuoteLine__c
                WHERE SBQQ__Quote__c = :quoteId
                AND Is_Parent__c = 'Yes' ORDER BY SBQQ__Number__c
            ];
            
            List<SBQQ__QuoteLine__c> linesUL = [
                SELECT SBQQ__ProductName__c,
                UL_Sequence__c,
                           Locations__r.Name,
                           Locations__r.Building_Type__c,
                           Locations__r.Sq_ft_per_Floor__c,
                           Locations__r.Number_of_Floors__c,
                           Locations__r.Number_of_Closets_per_floor__c,
                           Locations__r.Wired_ports_per_floor__c
                FROM SBQQ__QuoteLine__c
                WHERE SBQQ__Quote__c = :quoteId
                AND Unique_Location__c = True
                Order by UL_Sequence__c ASC
            ];
            
            ProposalDTO dto = new ProposalDTO();
            dto.quote = q;
            dto.lines = lines;
            dto.linesUL = linesUL;
            return dto;
        }catch (Exception ex){NileException.logException(ex); return null;
                             } //End of catch
    }
    @AuraEnabled 
    public static SBQQ__Quote__c loadQuoteData(String quoteId) {
        // Query the quote with all related data
        SBQQ__Quote__c quote = [SELECT Id, 
                 Name,
                 SBQQ__Opportunity2__r.Name,
                 SBQQ__Opportunity2__r.Partner_Account__c,
                 SBQQ__Account__c,
                 SBQQ__Account__r.Name,
                 ApprovalStatus__c
                 FROM SBQQ__Quote__c 
                 WHERE Id = :quoteId
                 LIMIT 1];
        return quote;
    }
    
    /**
     * Retrieves the allowed profiles from CPQ_Quote__mdt Custom Metadata
     * @return Comma-separated string of allowed profile names
     */
    @AuraEnabled(cacheable=true)
    public static String getAllowedProfiles() {
        try {
            // Query the Custom Metadata Type
            List<CPQ_Quote__mdt> metadataRecords = [
                SELECT Document_Generation_Allowed_Profiles__c 
                FROM CPQ_Quote__mdt 
                WHERE Document_Generation_Allowed_Profiles__c != null
                LIMIT 1
            ];
            
            if (!metadataRecords.isEmpty() && 
                String.isNotBlank(metadataRecords[0].Document_Generation_Allowed_Profiles__c)) {
                return metadataRecords[0].Document_Generation_Allowed_Profiles__c;
            }
            
            // Return empty string if no records found or field is blank
            return '';
            
        } catch (Exception e) {
            throw new AuraHandledException('Error retrieving allowed profiles: ' + e.getMessage());
        }
    }
    
    
    public class ProposalDTO {
        @AuraEnabled public SBQQ__Quote__c quote;
        @AuraEnabled public List<SBQQ__QuoteLine__c> lines;
        @AuraEnabled public List<SBQQ__QuoteLine__c> linesUL;
    }
    
}