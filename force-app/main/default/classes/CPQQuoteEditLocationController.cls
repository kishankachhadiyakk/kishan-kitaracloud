public class CPQQuoteEditLocationController {
    public SBQQ__QuoteLine__c quoteLine { get; set; }
    public Locations__c location { get; set; }

    public CPQQuoteEditLocationController() {
        Id qlId = ApexPages.currentPage().getParameters().get('quoteLineId');
        if (qlId != null) {
            quoteLine = [
                SELECT Id, Name, Locations__c
                FROM SBQQ__QuoteLine__c
                WHERE Id = :qlId
                LIMIT 1
            ];

            if (quoteLine.Locations__c != null) {
                location = [
                    SELECT Id, Name, Floor__c
                    FROM Locations__c
                    WHERE Id = :quoteLine.Locations__c
                    LIMIT 1
                ];
            } else {
                // if no location, prepare a new one
                location = new Locations__c();
            }
        }
    }

    public PageReference saveLocation() {
        try {
            upsert location;
            ApexPages.addMessage(new ApexPages.Message(ApexPages.Severity.CONFIRM, 'Location saved successfully.'));
        } catch (Exception e) {
            ApexPages.addMessage(new ApexPages.Message(ApexPages.Severity.ERROR, e.getMessage()));
            return null;
        }
        return null; // Stay on same page, popup closes via JS
    }
}