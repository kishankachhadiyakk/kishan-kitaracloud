public with sharing class CPQCustomActionController {
    public SBQQ__Quote__c quote { get; set; }
    public List<QuoteLineWrapper> quoteLines { get; set; }
    public List<Locations__c> allLocations { get; set; }
    
    public CPQCustomActionController(ApexPages.StandardController controller) {
        this.quote = (SBQQ__Quote__c)controller.getRecord();
        quoteLines = new List<QuoteLineWrapper>();
        
        // Query all available Locations__c records
        allLocations = [SELECT Id, Name FROM Locations__c WHERE Account__c=:quote.SBQQ__Account__c ORDER BY Name];
        
        // Query quote line items related to the quote
        List<SBQQ__QuoteLine__c> qlis = [
            SELECT Id, SBQQ__Product__r.Name, SBQQ__Quantity__c, SBQQ__NetTotal__c,
            Locations__c, Locations__r.Name
            FROM SBQQ__QuoteLine__c
            WHERE SBQQ__Quote__c = :quote.Id
        ];
        
        for (SBQQ__QuoteLine__c qli : qlis) {
            quoteLines.add(new QuoteLineWrapper(qli));
        }
    }
    
    // Wrapper class for checkbox and Locations selection
    public class QuoteLineWrapper {
        public SBQQ__QuoteLine__c qli { get; set; }
        public Boolean selected { get; set; }
        
        public QuoteLineWrapper(SBQQ__QuoteLine__c qli) {
            this.qli = qli;
            this.selected = false;
        }
    }
    
    // Used for populating the dropdown
    public List<SelectOption> getLocationOptions() {
        List<SelectOption> options = new List<SelectOption>();
        options.add(new SelectOption('', '-- None --'));
        for (Locations__c loc : allLocations) {
            options.add(new SelectOption(loc.Id, loc.Name));
        }
        return options;
    }
    
    // Save selected records with better error handling
    public PageReference saveSelected() {
        try {
            List<SBQQ__QuoteLine__c> updates = new List<SBQQ__QuoteLine__c>();
            Integer selectedCount = 0;
            
            for (QuoteLineWrapper wrapper : quoteLines) {
                if (wrapper.selected) {
                    updates.add(wrapper.qli);
                    selectedCount++;
                }
            }
            
            if (updates.isEmpty()) {
                ApexPages.addMessage(new ApexPages.Message(ApexPages.Severity.WARNING, 'Please select at least one quote line to update.'));
                return null;
            }
            
            if (!updates.isEmpty()) {
                update updates;
            }
            
            // Clear selections after successful save
            for (QuoteLineWrapper wrapper : quoteLines) {
                wrapper.selected = false;
            }
            
            ApexPages.addMessage(new ApexPages.Message(ApexPages.Severity.CONFIRM, 
                selectedCount + ' Quote Line(s) updated successfully.'));
            
        } catch (Exception e) {
            ApexPages.addMessage(new ApexPages.Message(ApexPages.Severity.ERROR, 
                'Error updating quote lines: ' + e.getMessage()));
        }
        
        return null;
    }
    
    public PageReference cancel() {
        PageReference resPg = Page.SBQQ__SB;
        resPg.getParameters().put('scontrolCaching','1');
        resPg.getParameters().put('id',this.quote.Id);  
        resPg.setRedirect(true);
        return resPg;
    }
}