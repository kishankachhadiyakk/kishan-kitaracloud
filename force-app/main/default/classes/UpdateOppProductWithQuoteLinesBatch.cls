/**
 * @@
 * #APEX CLASS NAME       : UpdateOppProductWithQuoteLinesBatch
 * #DESCRIPTION           : Batch Apex class to synchronize Opportunity Line Item fields with related CPQ Quote Line values. Copies location, address, square
 *                          footage, floor, closet, and port details from Quote Lines to Opportunity Products in bulk.
 * #Created By            :
 * #Created Date          :
 * @@
 */
public class UpdateOppProductWithQuoteLinesBatch implements Database.Batchable<sObject> {
    
    // Start method to query the Opportunity Line Items and their related Quote Lines
    public Database.QueryLocator start(Database.BatchableContext BC) {
        return Database.getQueryLocator([
            SELECT Id, OpportunityId, SBQQ__QuoteLine__r.Id, 
            SBQQ__QuoteLine__r.Locations__c, 
            SBQQ__QuoteLine__r.Address__c, 
            SBQQ__QuoteLine__r.SQFT_AP_for_Building__c, 
            SBQQ__QuoteLine__r.SQFT_per_Floor__c, 
            SBQQ__QuoteLine__r.No_of_Closets_per_Floor__c, 
            SBQQ__QuoteLine__r.Number_of_Floors__c, 
            SBQQ__QuoteLine__r.Wired_Ports__c
            FROM OpportunityLineItem
            WHERE SBQQ__QuoteLine__r.Id != NULL
        ]);
    }
    
    // Execute method to process each batch of records
    public void execute(Database.BatchableContext BC, List<OpportunityLineItem> scope) {
        List<OpportunityLineItem> updates = new List<OpportunityLineItem>();
        try {
            for (OpportunityLineItem oppLine : scope) {
                if (oppLine.SBQQ__QuoteLine__r != null) {
                    oppLine.Locations__c = oppLine.SBQQ__QuoteLine__r.Locations__c;
                    oppLine.Address__c = oppLine.SBQQ__QuoteLine__r.Address__c;
                    oppLine.SQFT_AP_for_Building__c = oppLine.SBQQ__QuoteLine__r.SQFT_AP_for_Building__c;
                    oppLine.SQFT_per_Floor__c = oppLine.SBQQ__QuoteLine__r.SQFT_per_Floor__c;
                    oppLine.No_of_Closets_per_Floor__c = oppLine.SBQQ__QuoteLine__r.No_of_Closets_per_Floor__c;
                    oppLine.Number_of_Floors__c = oppLine.SBQQ__QuoteLine__r.Number_of_Floors__c;
                    oppLine.Wired_Ports__c = oppLine.SBQQ__QuoteLine__r.Wired_Ports__c;
                    
                    updates.add(oppLine);
                }
            }
        } catch (Exception e) {
            // Log the exception using the provided method and return false
            NileException.logException(e);
            return; // Exit the execute method, skipping further processing of this batch
        }
        
        if (!updates.isEmpty()) {
            update updates;
        }
    }
    
    // Finish method to do any post-processing (if needed)
    public void finish(Database.BatchableContext BC) {
        System.debug('Batch process completed successfully');
    }
    
}