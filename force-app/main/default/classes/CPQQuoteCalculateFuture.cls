public class CPQQuoteCalculateFuture {

    @future(callout=true)
    public static void calculateQuote(String quoteId) {
        try {
            // Step 1: Read the Quote
            String quoteJSON = SBQQ.ServiceRouter.read(
                'SBQQ.QuoteAPI.QuoteReader',
                quoteId
            );

            // Step 2: Build Calculator Context
            // 'quote' and 'callbackClass' property names must NOT be changed
            String calculatorContext = '{"quote":' + quoteJSON + 
                                       ',"callbackClass":"CPQQuoteCalculateCallback"}';

            // Step 3: Trigger Calculation
            SBQQ.ServiceRouter.load(
                'SBQQ.QuoteAPI.QuoteCalculator',
                null,
                calculatorContext
            );

        } catch (Exception e) {
            System.debug('CPQ Calculation Error: ' + e.getMessage() + 
                        ' Stack: ' + e.getStackTraceString());
        }
    }
}