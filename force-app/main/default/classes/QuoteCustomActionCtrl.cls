public with sharing class QuoteCustomActionCtrl {

    public Id quoteId { get; set; }

    public QuoteCustomActionCtrl() {
        quoteId = ApexPages.currentPage().getParameters().get('id');
        if (quoteId != null) {
            System.enqueueJob(new UpdateQuoteFlagJob(quoteId));
            redirectToQLE(quoteId);
        }
    }

    private void redirectToQLE(Id qId) {
        PageReference pr = new PageReference('/apex/sbqq__sb?id=' + qId);
        pr.setRedirect(true);
        ApexPages.currentPage().getHeaders().put('Location', pr.getUrl());
    }

    // Async Job class
    public class UpdateQuoteFlagJob implements System.Queueable {
        private Id qId;
        public UpdateQuoteFlagJob(Id quoteId) {
            this.qId = quoteId;
        }
        public void execute(QueueableContext qc) {
            SBQQ__Quote__c q = [SELECT Id, Calculate_flag__c FROM SBQQ__Quote__c WHERE Id = :qId LIMIT 1];
            q.Calculate_flag__c = true;
            update q;
        }
    }
}