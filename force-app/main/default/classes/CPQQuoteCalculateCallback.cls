global class CPQQuoteCalculateCallback implements SBQQ.CalculateCallback {
    global void callback(String quoteJSON) {
        try {
            SBQQ.ServiceRouter.save(
                'SBQQ.QuoteAPI.QuoteSaver',
                quoteJSON
            );
        } catch (Exception e) {
            System.debug('CPQ Save Error: ' + e.getMessage());
        }
    }
}