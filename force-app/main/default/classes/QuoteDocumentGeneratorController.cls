public class QuoteDocumentGeneratorController {
    
    private final SBQQ__Quote__c quote;
    private ApexPages.StandardController stdController;
    
    public QuoteDocumentGeneratorController(ApexPages.StandardController controller) {
        this.stdController = controller;
        this.quote = (SBQQ__Quote__c)controller.getRecord();
    }
    
    public PageReference updateAndRedirect() {
        try {
            // Update the Last Document Generate Date field
            SBQQ__Quote__c quoteToUpdate = new SBQQ__Quote__c(
                Id = quote.Id,
                Last_Document_Generate_Date__c = System.now()
            );
            
            update quoteToUpdate;
            
            // Build the redirect URL
            String redirectUrl = buildDocuSignUrl();
            
            // Create and return the PageReference
            PageReference pageRef = new PageReference(redirectUrl);
            pageRef.setRedirect(true);
            
            return pageRef;
            
        } catch (Exception e) {
            ApexPages.addMessage(new ApexPages.Message(ApexPages.Severity.ERROR, 
                'Error updating quote: ' + e.getMessage()));
            return null;
        }
    }
    
    private String buildDocuSignUrl() {
        String sitePrefix = Site.getPathPrefix();
        String baseUrl;
        
        if (String.isBlank(sitePrefix) || sitePrefix == '/s') {
            baseUrl = '/apex/dfsle__gendocumentgenerator';
        } else {
            baseUrl = sitePrefix + '/apex/dfsle__gendocumentgenerator';
        }
        
        // Get template ID from custom label
        String templateId = Label.Quote_Propose_Template;
        
        // Build URL with parameters
        String url = baseUrl + 
                    '?sId=' + quote.Id + 
                    '&templateId=' + templateId + 
                    '&recordId=' + quote.Id + 
                    '&title=Generate Partner Order Form';
        
        return url;
    }
}