public class UpdateQuoteCalculateController {
    
    private SBQQ__Quote__c quote; 
    
    public UpdateQuoteCalculateController(ApexPages.StandardController stdController) {
        this.quote = (SBQQ__Quote__c)stdController.getRecord();
    }
    
    public PageReference updateDiscount() {
        // Check if already processed (avoid infinite loop)
        if (ApexPages.currentPage().getParameters().get('processed') == 'true') {
            return redirectToQuote();
        }
        
        try {
            List<SBQQ__QuoteLine__c> qlList = [
                SELECT Id, SBQQ__Discount__c, SBQQ__ProductFamily__c, SBQQ__Quote__r.SBQQ__CustomerDiscount__c
                FROM SBQQ__QuoteLine__c
                WHERE SBQQ__Quote__c = :this.quote.Id
            ];
            
            List<SBQQ__QuoteLine__c> linesToUpdate = new List<SBQQ__QuoteLine__c>();
            
            for (SBQQ__QuoteLine__c ql : qlList) {
                if (ql.SBQQ__Quote__r.SBQQ__CustomerDiscount__c != null &&
                    (ql.SBQQ__ProductFamily__c == 'Nile Access Service' ||
                     ql.SBQQ__ProductFamily__c == 'Add-on' ||
                     ql.SBQQ__ProductFamily__c == 'Learning' ||
                     ql.SBQQ__ProductFamily__c == 'Professional Services')) {
                         
                    ql.SBQQ__Discount__c = ql.SBQQ__Quote__r.SBQQ__CustomerDiscount__c;
                    linesToUpdate.add(ql);
                }
            }
            
            if (!linesToUpdate.isEmpty()) {
                update linesToUpdate;
                ApexPages.addMessage(new ApexPages.Message(
                    ApexPages.Severity.INFO,
                    'Successfully updated ' + linesToUpdate.size() + ' quote line(s) with discount.'
                ));
            } else {
                ApexPages.addMessage(new ApexPages.Message(
                    ApexPages.Severity.INFO,
                    'No quote lines required discount updates.'
                ));
            }
            
        } catch (Exception e) {
            ApexPages.addMessage(new ApexPages.Message(
                ApexPages.Severity.ERROR,
                'Error updating discount: ' + e.getMessage()
            ));
            return null; // Stay on current page to show error
        }
        
        // Redirect back to quote after successful update
        return redirectToQuote();
    }
    
    private PageReference redirectToQuote() {
        // Use standard quote detail page
        PageReference resPg = Page.SBQQ__SB;
        resPg.getParameters().put('scontrolCaching','1');
        resPg.getParameters().put('id', this.quote.Id);
        resPg.getParameters().put('processed', 'true'); 
        resPg.setRedirect(true);
        return resPg;
    }
}