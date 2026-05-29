/**
 * @@
 * #APEX CLASS NAME       : UpdateProductCodeBatch
 * #DESCRIPTION           : Batch Apex class to copy Product Code values from CPQ Quote Lines (SBQQ__ProductCode__c) into a custom Product Code field
 *                          (Product_Code_Custom__c) in bulk. Designed for data consistency and large-volume processing.
 * #Created By            :
 * #Created Date          :
 * @@
 */
public class UpdateProductCodeBatch implements Database.Batchable<SObject> {
    
    // Start method.
    public Database.QueryLocator start(Database.BatchableContext BC) {
        return Database.getQueryLocator([SELECT Id, Product_Code_Custom__c, SBQQ__ProductCode__c
                                         FROM SBQQ__QuoteLine__c
                                         WHERE SBQQ__ProductCode__c != null]);
    }
    
    // Execute method.
    public void execute(Database.BatchableContext BC, List<SBQQ__QuoteLine__c> quoteLines) {
        try {
            for(SBQQ__QuoteLine__c quoteLine : quoteLines) {
                quoteLine.Product_Code_Custom__c = quoteLine.SBQQ__ProductCode__c;
            }  
        }catch (Exception e) {
            // Log the exception using the provided method and return false
            NileException.logException(e);
            return; // Exit the execute method, skipping further processing of this batch
        }
        
        if(!quoteLines.isEmpty()) {
            update quoteLines;
        }
    }
    
    public void finish(Database.BatchableContext BC) {
        System.debug('Batch update complete');
    }
}