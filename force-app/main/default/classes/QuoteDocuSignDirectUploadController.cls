public with sharing class QuoteDocuSignDirectUploadController {

    // ── Method 1: Upload file, link to quote, return ContentVersion Id ────────
    @AuraEnabled
    public static String uploadAndGetVersionId(String base64Data, String fileName, String quoteId) {
        try {
            
            Blob fileBlob = EncodingUtil.base64Decode(base64Data);

            ContentVersion cv = new ContentVersion();
            cv.Title        = fileName;
            cv.PathOnClient = fileName;
            cv.VersionData  = fileBlob;
            insert cv;

            ContentVersion inserted = [
                SELECT ContentDocumentId
                FROM ContentVersion
                WHERE Id = :cv.Id
                LIMIT 1
            ];

            ContentDocumentLink cdl = new ContentDocumentLink();
            cdl.ContentDocumentId = inserted.ContentDocumentId;
            cdl.LinkedEntityId    = quoteId;
            cdl.ShareType         = 'I';
            insert cdl;

            return cv.Id;

        } catch (Exception e) {
            NileException.logException(e);
            throw new AuraHandledException(e.getMessage());
        }
    }

    // ── Method 2: Build CSRF-safe DocuSign Sending URL via PageReference ───────
    // PageReference.getUrl() is the ONLY way to get a CSRF token embedded URL
    // for a managed package VF page from LWC. NavigationMixin loses the token.
    @AuraEnabled
    public static String getDocuSignSendingUrl(String quoteId, String versionId) {
        try {
            //String versId = versionId + ',068V9000007dx0zIAA';
            PageReference pr = new PageReference('/apex/dfsle__Sending');
            pr.getParameters().put('sId',                quoteId);
            pr.getParameters().put('files',              versionId);
            pr.getParameters().put('templateId', Label.Customer_Envelop_TemplateId); // ✅ key
            pr.getParameters().put('title',              Label.Title_for_Send_ESignature);
            pr.getParameters().put('loadDefaultContacts','0');
            // getUrl() returns the path WITH the CSRF token already embedded
            return pr.getUrl();
        } catch (Exception e) {NileException.logException(e);throw new AuraHandledException(e.getMessage());
        }
    }
}