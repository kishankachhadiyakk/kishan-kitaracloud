public with sharing class QuoteDiscountUpdaterController {
    @AuraEnabled
    public static String updateQuoteLines(Id quoteId) {
        try {
            List<SBQQ__QuoteLine__c> qls = [
                SELECT Id, SBQQ__Discount__c, SBQQ__ProductFamily__c, 
                       SBQQ__Quote__r.SBQQ__CustomerDiscount__c
                FROM SBQQ__QuoteLine__c
                WHERE SBQQ__Quote__c = :quoteId 
            ];
            
            List<SBQQ__QuoteLine__c> linesToUpdate = new List<SBQQ__QuoteLine__c>();
            
            for(SBQQ__QuoteLine__c ql : qls){
                if (ql.SBQQ__ProductFamily__c == 'Nile Access Service' ||
                     ql.SBQQ__ProductFamily__c == 'Add-on' ||
                     ql.SBQQ__ProductFamily__c == 'Learning' ||
                     ql.SBQQ__ProductFamily__c == 'Professional Services') {
                         
                    ql.SBQQ__Discount__c = ql.SBQQ__Quote__r.SBQQ__CustomerDiscount__c;
                    linesToUpdate.add(ql);
                }
            }
            
            if(!linesToUpdate.isEmpty()){
                update linesToUpdate;
                return 'SUCCESS: Updated ' + linesToUpdate.size() + ' quote lines with additional discount.';
            } else {
                return 'INFO: No quote lines found matching the specified product families.';
            }
            
        } catch (Exception e) {
            System.debug('Error in updateQuoteLines: ' + e.getMessage());
            throw new AuraHandledException('Error updating quote lines: ' + e.getMessage());
        }
    }
}