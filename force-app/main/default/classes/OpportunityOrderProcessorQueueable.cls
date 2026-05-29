public class OpportunityOrderProcessorQueueable implements Queueable {
    private List<Id> opportunityIds;
    
    public OpportunityOrderProcessorQueueable(List<Id> opportunityIds) {
        this.opportunityIds = opportunityIds;
    }
    
    public void execute(QueueableContext context) {
        List<Opportunity> opportunities = [SELECT Id, SBQQ__Ordered__c, SBQQ__PrimaryQuote__c 
                                          FROM Opportunity 
                                          WHERE Id IN :opportunityIds];
        
        List<Opportunity> opportunitiesToUpdate = new List<Opportunity>();
        Set<Id> quoteIds = new Set<Id>();
        
        for (Opportunity opp : opportunities) {
            Opportunity objOpp = new Opportunity(Id=opp.Id);
            objOpp.SBQQ__Ordered__c = true;
            opportunitiesToUpdate.add(objOpp);
            
            if (opp.SBQQ__PrimaryQuote__c != null) {
                quoteIds.add(opp.SBQQ__PrimaryQuote__c);
            }
        }
        
        List<SBQQ__Quote__c> quotesToUpdate = new List<SBQQ__Quote__c>();
        for (Id quoteId : quoteIds) {
            SBQQ__Quote__c quote = new SBQQ__Quote__c(Id = quoteId);
            quote.SBQQ__Ordered__c = true;
            quotesToUpdate.add(quote);
        }
        
        try {
            if (!opportunitiesToUpdate.isEmpty()) {
                update opportunitiesToUpdate;
                System.debug('Successfully updated ' + opportunitiesToUpdate.size() + ' opportunities');
            }
            
            if (!quotesToUpdate.isEmpty()) {
                update quotesToUpdate;
                System.debug('Successfully updated ' + quotesToUpdate.size() + ' quotes');
            }
        } catch (Exception e) {
            System.debug('Error: ' + e.getMessage() + ' at line ' + e.getLineNumber());
        } 
    }
}