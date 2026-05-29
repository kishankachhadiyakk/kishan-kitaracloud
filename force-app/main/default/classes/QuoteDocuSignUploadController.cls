public class QuoteDocuSignUploadController {
    
    public String quoteId      { get; set; }
    public String fileName     { get; set; }
    public Blob   fileBody     { get; set; }
    public String errorMessage { get; set; }

    public QuoteDocuSignUploadController() {
        quoteId = ApexPages.currentPage().getParameters().get('id');
    }

    public PageReference uploadAndRedirect() {
    try {
        if (fileBody == null || String.isBlank(fileName)) {
            errorMessage = 'Please select a PDF file.';
            return null;
        }

        if (!fileName.toLowerCase().endsWith('.pdf')) {
            errorMessage = 'Only PDF allowed.';
            return null;
        }

        // Step 1: Save file
        ContentVersion cv = new ContentVersion();
        cv.Title        = fileName;
        cv.PathOnClient = fileName;
        cv.VersionData  = fileBody;
        insert cv;

        // Step 2: Get ContentDocumentId
        ContentVersion inserted = [
            SELECT ContentDocumentId 
            FROM ContentVersion 
            WHERE Id = :cv.Id
        ];
        
        // 🔥 Step 3: Link AFTER creation (NOT FirstPublishLocationId)
        ContentDocumentLink cdl = new ContentDocumentLink();
        cdl.ContentDocumentId = inserted.ContentDocumentId;
        cdl.LinkedEntityId    = quoteId;
        cdl.ShareType         = 'I';
        insert cdl;

        String versionId = cv.Id; // 🔥 IMPORTANT




        // Step 3: Redirect to DocuSign
        PageReference pr = new PageReference('/apex/dfsle__Sending');
        pr.getParameters().put('sId', quoteId);
        pr.getParameters().put('files', versionId);
        pr.getParameters().put('title', 'Send with DocuSign');
        pr.getParameters().put('templateId', 'a0WV90000017QQDMA2'); // ✅ key
        pr.getParameters().put('loadDefaultContacts', '0');
        pr.setRedirect(true);

        return pr;

    } catch (Exception e) {
        errorMessage = e.getMessage();
        return null;
    }
}
}