public class CPQQuoteCalculateBatch implements Database.Batchable<String>, 
                                               Database.AllowsCallouts {

    private List<String> quoteIds;

    public CPQQuoteCalculateBatch(List<String> quoteIds) {
        this.quoteIds = quoteIds;
    }

    public List<String> start(Database.BatchableContext bc) {
        return quoteIds;
    }

    public void execute(Database.BatchableContext bc, List<String> scope) {
        for (String quoteId : scope) {
            try {
                // Step 1: Read the Quote
                String quoteJSON = SBQQ.ServiceRouter.read(
                    'SBQQ.QuoteAPI.QuoteReader',
                    quoteId
                );

                // Step 2: Build Calculator Context
                String calculatorContext = '{"quote":' + quoteJSON + 
                                           ',"callbackClass":"CPQQuoteCalculateCallback"}';

                // Step 3: Calculate (Callback handles Save)
                SBQQ.ServiceRouter.load(
                    'SBQQ.QuoteAPI.QuoteCalculator',
                    null,
                    calculatorContext
                );

            } catch (Exception e) {
                System.debug('CPQ Batch Calculation Error: ' + e.getMessage() + 
                            ' Stack: ' + e.getStackTraceString());
            }
        }
    }

    public void finish(Database.BatchableContext bc) {
        System.debug('CPQ Quote Calculation Batch Completed');
    }
}