public class QuoteLineDisplayController {
    public String quoteId { get; set; }
    public String quoteLineId { get; set; }
    public SBQQ__Quote__c quote { get; set; }
    public SBQQ__QuoteLine__c quoteLine { get; set; }
    
    public QuoteLineDisplayController(ApexPages.StandardController stdController) {
        this.quoteLine = (SBQQ__QuoteLine__c)stdController.getRecord();
        this.quoteLineId = stdController.getId();
        
        // Get the full Quote Line record with Quote ID
        if (this.quoteLineId != null) {
            this.quoteLine = [
                SELECT Id, Name, SBQQ__Quote__c, SBQQ__Product__c, SBQQ__Quantity__c 
                FROM SBQQ__QuoteLine__c 
                WHERE Id = :this.quoteLineId 
                LIMIT 1
            ];
            
            this.quoteId = this.quoteLine.SBQQ__Quote__c;
            
            // Get Quote details
            if (this.quoteId != null) {
                this.quote = [
                    SELECT Id, Name, SBQQ__Account__c, SBQQ__Status__c 
                    FROM SBQQ__Quote__c 
                    WHERE Id = :this.quoteId 
                    LIMIT 1
                ];
            }
        }
    }
}