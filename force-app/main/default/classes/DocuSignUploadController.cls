public with sharing class DocuSignUploadController {
    @AuraEnabled
    public static void uploadFileToGenTemplate(Id genTemplateId, String fileName, String base64Data) {
        if (String.isBlank(genTemplateId) || String.isBlank(base64Data)) {
            throw new AuraHandledException('Missing required parameters');
        }
		system.debug('genTemplateId@@' + genTemplateId);
        system.debug('fileName@@' + fileName);
        system.debug('base64Data@@' + base64Data);
        // Create ContentVersion (Salesforce file)
        ContentVersion cv = new ContentVersion();
        cv.Title = fileName;
        cv.PathOnClient = fileName;
        cv.VersionData = EncodingUtil.base64Decode(base64Data);
        insert cv;

        // Query latest ContentDocumentId
        cv = [SELECT Id, ContentDocumentId FROM ContentVersion WHERE Id = :cv.Id LIMIT 1];

        // Link file to dfsle__GenTemplate__c
        ContentDocumentLink cdl = new ContentDocumentLink();
        cdl.ContentDocumentId = cv.ContentDocumentId;
        cdl.LinkedEntityId = 'a0uV9000002NX3lIAG';
        cdl.ShareType = 'V'; // Viewer permission
        cdl.Visibility = 'AllUsers';
        insert cdl;
        
        system.debug('cdl@@' + cdl);
    }
}