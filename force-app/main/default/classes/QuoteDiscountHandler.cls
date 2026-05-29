public with sharing class QuoteDiscountHandler {
    @AuraEnabled
    public static String applyDiscount(Id quoteId) {
        System.debug('Starting applyDiscount for Quote ID: ' + quoteId);
        
        Savepoint sp = Database.setSavepoint();
        
        try {
            // Validate input
            if (quoteId == null) {
                throw new AuraHandledException('Quote ID is required');
            }
            
            // Query quote lines with more detailed information
            List<SBQQ__QuoteLine__c> qlList = [
                SELECT Id, 
                       Name,
                       SBQQ__Discount__c, 
                       SBQQ__ProductFamily__c,
                       SBQQ__Product__r.Name,
                       SBQQ__Quote__r.SBQQ__CustomerDiscount__c,
                       SBQQ__Quote__r.Name
                FROM SBQQ__QuoteLine__c
                WHERE SBQQ__Quote__c = :quoteId
                AND SBQQ__Quote__r.SBQQ__CustomerDiscount__c != null
            ];
            
            System.debug('Found ' + qlList.size() + ' quote lines to process');
            
            if (qlList.isEmpty()) {
                return 'SUCCESS: No quote lines found with customer discount to update';
            }
            
            List<SBQQ__QuoteLine__c> linesToUpdate = new List<SBQQ__QuoteLine__c>();
            Set<String> targetProductFamilies = new Set<String>{
                'Nile Access Service', 
                'Add-on', 
                'Learning', 
                'Professional Services'
            };
            
            Decimal customerDiscount = qlList[0].SBQQ__Quote__r.SBQQ__CustomerDiscount__c;
            System.debug('Customer Discount to apply: ' + customerDiscount + '%');
            
            for (SBQQ__QuoteLine__c ql : qlList) {
                if (targetProductFamilies.contains(ql.SBQQ__ProductFamily__c)) {
                    System.debug('Updating quote line: ' + ql.Name + ' (Family: ' + ql.SBQQ__ProductFamily__c + ')');
                    System.debug('Old Discount: ' + ql.SBQQ__Discount__c + '% → New Discount: ' + customerDiscount + '%');
                    
                    ql.SBQQ__Discount__c = customerDiscount;
                    linesToUpdate.add(ql);
                } else {
                    System.debug('Skipping quote line: ' + ql.Name + ' (Family: ' + ql.SBQQ__ProductFamily__c + ')');
                }
            }
            
            if (linesToUpdate.isEmpty()) {
                return 'SUCCESS: No quote lines matched the target product families';
            }
            
            System.debug('Updating ' + linesToUpdate.size() + ' quote lines');
            
            // Update with proper error handling
            Database.SaveResult[] results = Database.update(linesToUpdate, false);
            
            List<String> errors = new List<String>();
            Integer successCount = 0;
            
            for (Integer i = 0; i < results.size(); i++) {
                if (results[i].isSuccess()) {
                    successCount++;
                } else {
                    for (Database.Error error : results[i].getErrors()) {
                        String errorMsg = 'Line ' + linesToUpdate[i].Name + ': ' + error.getMessage();
                        errors.add(errorMsg);
                        System.debug('Update Error: ' + errorMsg);
                    }
                }
            }
            
            if (!errors.isEmpty()) {
                Database.rollback(sp);
                return 'ERROR: Failed to update some quote lines: ' + String.join(errors, '; ');
            }
            
            System.debug('Successfully updated ' + successCount + ' quote lines');
            return 'SUCCESS: Updated ' + successCount + ' quote lines with ' + customerDiscount + '% discount';
            
        } catch (Exception e) {
            Database.rollback(sp);
            System.debug('Exception in applyDiscount: ' + e.getMessage());
            System.debug('Stack Trace: ' + e.getStackTraceString());
            
            // Return user-friendly error message
            String errorMessage = e.getMessage();
            if (e instanceof DmlException) {
                errorMessage = 'Database error: ' + e.getMessage();
            } else if (e instanceof QueryException) {
                errorMessage = 'Query error: ' + e.getMessage();
            }
            
            return 'ERROR: ' + errorMessage;
        }
    }
    
    // Additional helper method for testing
    @AuraEnabled
    public static Map<String, Object> getQuoteInfo(Id quoteId) {
        try {
            SBQQ__Quote__c quote = [
                SELECT Id, Name, SBQQ__CustomerDiscount__c,
                       (SELECT Id, Name, SBQQ__ProductFamily__c, SBQQ__Discount__c 
                        FROM SBQQ__LineItems__r)
                FROM SBQQ__Quote__c 
                WHERE Id = :quoteId
                LIMIT 1
            ];
            
            return new Map<String, Object>{
                'quote' => quote,
                'lineCount' => quote.SBQQ__LineItems__r.size(),
                'customerDiscount' => quote.SBQQ__CustomerDiscount__c
            };
            
        } catch (Exception e) {
            throw new AuraHandledException('Error retrieving quote info: ' + e.getMessage());
        }
    }
}