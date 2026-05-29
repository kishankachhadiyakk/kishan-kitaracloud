public class QuoteRenewalAddQuoteLines {
	// 🔹 Input wrapper for Flow
    public class Input {
        @InvocableVariable(required=true)
        public Id renewalQuoteId;

        @InvocableVariable(required=true)
        public Id originalQuoteId;
    }

    @InvocableMethod(label='Rebuild Renewal Quote Lines' 
                     description='Recreates renewal quote lines from original quote')
    public static void rebuildQuoteLines(List<Input> inputs) {

        Set<Id> renewalQuoteIds = new Set<Id>();
        Set<Id> originalQuoteIds = new Set<Id>();

        for(Input inp : inputs){
            renewalQuoteIds.add(inp.renewalQuoteId);
            originalQuoteIds.add(inp.originalQuoteId);
        }

        // 🔹 Step 0: Delete existing lines
        List<SBQQ__QuoteLine__c> existingLines = [
            SELECT Id FROM SBQQ__QuoteLine__c
            WHERE SBQQ__Quote__c IN :renewalQuoteIds
        ];
        if(!existingLines.isEmpty()){
            delete existingLines;
        }

        // 🔹 Fetch Quotes
        Map<Id, SBQQ__Quote__c> oldQuoteMap = new Map<Id, SBQQ__Quote__c>(
            [SELECT Id, SBQQ__StartDate__c, SBQQ__EndDate__c, SBQQ__SubscriptionTerm__c 
             FROM SBQQ__Quote__c 
             WHERE Id IN :originalQuoteIds]
        );

        Map<Id, SBQQ__Quote__c> newQuoteMap = new Map<Id, SBQQ__Quote__c>(
            [SELECT Id, SBQQ__StartDate__c, SBQQ__EndDate__c, SBQQ__SubscriptionTerm__c 
             FROM SBQQ__Quote__c 
             WHERE Id IN :renewalQuoteIds]
        );

        // 🔹 Step 1: Fetch old lines
        List<SBQQ__QuoteLine__c> oldLines = [
            SELECT Id, Account__c, Locations__c, Product_Type__c, SBQQ__Product__c, SBQQ__ProductOption__c, SBQQ__RequiredBy__c,
                   SBQQ__Quantity__c, SBQQ__Bundle__c, SBQQ__SubscriptionTerm__c, Service_Type__c, SBQQ__Quote__c,
                   AP_Density__c, SBQQ__AdditionalDiscount__c, SBQQ__AdditionalDiscountAmount__c, 
                   ACV_Price__c, TCV_Price__c, SBQQ__PricebookEntryId__c
            FROM SBQQ__QuoteLine__c
            WHERE SBQQ__Quote__c IN :originalQuoteIds
            ORDER BY SBQQ__Number__c ASC
        ];

        List<SBQQ__QuoteLine__c> newLines = new List<SBQQ__QuoteLine__c>();
        Map<Id, SBQQ__QuoteLine__c> oldToNewMap = new Map<Id, SBQQ__QuoteLine__c>();

        // 🔹 Step 2: Clone
        for(SBQQ__QuoteLine__c oldQL : oldLines){

            // Find corresponding input (important for bulk)
            Id renewalQuoteId;
            Id originalQuoteId;

            for(Input inp : inputs){
                if(inp.originalQuoteId == oldQL.SBQQ__Quote__c){
                    renewalQuoteId = inp.renewalQuoteId;
                    originalQuoteId = inp.originalQuoteId;
                    break;
                }
            }

            if(renewalQuoteId == null) continue;

            SBQQ__Quote__c oldQuote = oldQuoteMap.get(originalQuoteId);
            SBQQ__Quote__c newQuote = newQuoteMap.get(renewalQuoteId);

            SBQQ__QuoteLine__c newQL = oldQL.clone(false, true);

            newQL.SBQQ__Quote__c = renewalQuoteId;
            newQL.SBQQ__RequiredBy__c = null;

            // 🔹 Set new dates
            newQL.SBQQ__StartDate__c = newQuote.SBQQ__StartDate__c;
			Date finalEnddate = newQuote.SBQQ__StartDate__c
                    .addMonths(Integer.valueOf(oldQuote.SBQQ__SubscriptionTerm__c)).addDays(-1);
            if(oldQuote.SBQQ__SubscriptionTerm__c != null){
                newQL.SBQQ__EndDate__c = finalEnddate;
            }

            newLines.add(newQL);
            oldToNewMap.put(oldQL.Id, newQL);
        }

        // 🔹 Step 3: Insert
        if(!newLines.isEmpty()){
            insert newLines;
        }
        
        // 🔹 Step 3.5: Update Renewal Quote SubscriptionTerm from Original Quote
        List<SBQQ__Quote__c> renewalQuotesToUpdate = new List<SBQQ__Quote__c>();
        
        for(Input inp : inputs){
            SBQQ__Quote__c oldQuote = oldQuoteMap.get(inp.originalQuoteId);
            SBQQ__Quote__c newQuote = newQuoteMap.get(inp.renewalQuoteId);
            
            if(oldQuote != null && newQuote != null && oldQuote.SBQQ__SubscriptionTerm__c != null){
                renewalQuotesToUpdate.add(new SBQQ__Quote__c(
                    Id = inp.renewalQuoteId,
                    SBQQ__SubscriptionTerm__c = oldQuote.SBQQ__SubscriptionTerm__c
                ));
            }
        }
        
        if(!renewalQuotesToUpdate.isEmpty()){
            update renewalQuotesToUpdate;
        }

        // 🔹 Step 4: Fix RequiredBy
        for(SBQQ__QuoteLine__c oldQL : oldLines){
            if(oldQL.SBQQ__RequiredBy__c != null){

                SBQQ__QuoteLine__c newChild = oldToNewMap.get(oldQL.Id);
                SBQQ__QuoteLine__c newParent = oldToNewMap.get(oldQL.SBQQ__RequiredBy__c);

                if(newChild != null && newParent != null){
                    newChild.SBQQ__RequiredBy__c = newParent.Id;
                }
            }
        }

        // 🔹 Step 5: Update
        if(!oldToNewMap.isEmpty()){
            update oldToNewMap.values();
        }
    }
}