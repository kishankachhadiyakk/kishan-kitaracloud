public class QuoteAmendCalculationCtrl {

    @InvocableMethod(label='Calculate CPQ Amendment Quote' 
                     description='Reads, Calculates and Saves CPQ Quote via API')
    public static void calculateAmendmentQuote(List<String> quoteIds) {
        Set<String> uniqueIds = new Set<String>(quoteIds);
        List<String> quoteIdList = new List<String>(uniqueIds);
        
        // Use Batch Apex - works in scheduled/batch context ✅
        Database.executeBatch(
            new CPQQuoteCalculateBatch(quoteIdList), 
            1  // Process 1 quote at a time to avoid limits
        );
    }
}