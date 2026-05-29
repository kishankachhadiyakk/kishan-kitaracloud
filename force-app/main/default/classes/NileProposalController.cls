public without sharing class NileProposalController {
    public SBQQ__Quote__c quote { get; set; }
    public List<SBQQ__QuoteLine__c> parentLineItems { get; set; }
    public List<SBQQ__QuoteLine__c> uniqueLocations { get; set; }
    public Boolean showDraftBackground { get; private set; }

    public NileProposalController(ApexPages.StandardController stdController) {
        String quoteId = stdController.getId();
        loadQuoteData(quoteId);
        
        showDraftBackground = (quote.ApprovalStatus__c != 'Approved');
        system.debug('showDraftBackground=='+showDraftBackground);
    }
    
    public String getFileName() {
        String prefix = getIsCustomerProposal() ? 'Customer_Proposal1234_': 'Partner_Proposal4321_';
        
        return prefix + quote.Name.replaceAll('[^a-zA-Z0-9]', '_') + '.pdf';
    }
    
    public String logoBase64 {
        get {
            Blob b = [
                SELECT Body 
                FROM StaticResource 
                WHERE Name = 'Nile_Logo_New'
                LIMIT 1
            ].Body;
            return EncodingUtil.base64Encode(b);
        }
    }
    
    public String logoUrl {
        get {
            return URL.getOrgDomainUrl().toExternalForm()
                + '/resource/Nile_Logo_New';
        }
    }

    
    private void loadQuoteData(String quoteId) {
        // Query the quote with all related data
        quote = [SELECT Id, 
                 Name,
                 SBQQ__Opportunity2__r.Name,
                 SBQQ__Opportunity2__r.Partner_Account__c,
                 SBQQ__Account__c,
                 SBQQ__Account__r.Name,
                 ApprovalStatus__c,
                 Partner_Name_Formula__c,
                 SBQQ__SubscriptionTerm__c,
                 SBQQ__BillingFrequency__c,
                 SBQQ__PaymentTerms__c,
                 SBQQ__RenewalTerm__c,
                 SBQQ__ExpirationDate__c,
                 ACV_NAS__c,
                 Override_Pricing_Calculator__c,
                 SBQQ__SalesRep__r.Name,
                 SBQQ__SalesRep__r.Title,
                 SBQQ__SalesRep__r.Email,
                 SBQQ__SalesRep__r.Phone,
                 NWA1000__c, NWA1100__c, NWA1050__c, NSW100__c, NSW200__c, NSW250__c, NSW1000__c, NSW1500__c, 
							NHE1000__c, NHE2000__c, NSE1000__c, NWA1200__c, NWA1250__c
                 FROM SBQQ__Quote__c 
                 WHERE Id = :quoteId
                 LIMIT 1];
        
        // Query parent line items - only those marked as parent
        parentLineItems = [SELECT Id, 
                           SBQQ__ProductName__c,
                           SBQQ__Product__r.Name,
                           Location_Name__c, 
                           SBQQ__StartDate__c,
                           SBQQ__SubscriptionTerm__c, 
                           SBQQ__EndDate__c,
                           SBQQ__Quantity__c,
                           Quantity_Formula__c, 
                           SBQQ__SubscriptionType__c,
                           ACV_Price__c, 
                           TCV_Price__c,
                           SBQQ__Number__c                           
                           FROM SBQQ__QuoteLine__c 
                           WHERE SBQQ__Quote__c = :quoteId 
                           AND Is_Parent__c = 'Yes'
                           ORDER BY SBQQ__Number__c];
        
        // Query unique locations
        uniqueLocations = [SELECT Id,
                           UL_Sequence__c,
                           Locations__r.Name,
                           Locations__r.Building_Type__c,
                           Locations__r.Sq_ft_per_Floor__c,
                           Locations__r.Number_of_Floors__c,
                           Locations__r.Number_of_Closets_per_floor__c,
                           Locations__r.Wired_ports_per_floor__c
                           FROM SBQQ__QuoteLine__c 
                           WHERE SBQQ__Quote__c = :quoteId 
                           AND Unique_Location__c = true
                           ORDER BY UL_Sequence__c ASC];
    }
    
    // Getter method to check if Site Metrics section should be displayed
    public Boolean getShowSiteMetrics() {
        return !quote.Override_Pricing_Calculator__c && quote.ACV_NAS__c != null && quote.ACV_NAS__c != 0;
    }
    
    public Boolean getShowCustomerBOM() {
        return quote.Override_Pricing_Calculator__c;
    }
    
    public class BOMRow {
    public String label { get; set; }
    public Integer value { get; set; }

    public BOMRow(String l, Decimal v) {
        label = l;
        value = v.intValue();
    }
}
    
    public List<BOMRow> getCustomerBOMRows() {
        List<BOMRow> rows = new List<BOMRow>();
        
        if (quote.NWA1000__c != null && quote.NWA1000__c != 0)
            rows.add(new BOMRow('Access Point Wi-Fi 6', quote.NWA1000__c));
        
        if (quote.NWA1100__c != null && quote.NWA1100__c != 0)
            rows.add(new BOMRow('Access Point Wi-Fi 6E', quote.NWA1100__c));
        
        if (quote.NWA1050__c != null && quote.NWA1050__c != 0)
            rows.add(new BOMRow('Access Point Wi-Fi 6 Outdoor', quote.NWA1050__c));
        
        if (quote.NWA1200__c != null && quote.NWA1200__c != 0)
            rows.add(new BOMRow('Nile Access Point Wi-Fi 7 (indoor)', quote.NWA1200__c));
        
        if (quote.NWA1250__c != null && quote.NWA1250__c != 0)
            rows.add(new BOMRow('Nile Access Point Wi-Fi 7 (directional)', quote.NWA1250__c));
        
        if (quote.NSW100__c != null && quote.NSW100__c != 0)
            rows.add(new BOMRow('Access Switch s/G, 24-ports', quote.NSW100__c));
        
        if (quote.NSW200__c != null && quote.NSW200__c != 0)
            rows.add(new BOMRow('Access Switch s/G, 48-ports', quote.NSW200__c));
        
        if (quote.NSW250__c != null && quote.NSW250__c != 0)
            rows.add(new BOMRow('Access Switch m/G, 16-ports', quote.NSW250__c));
        
        if (quote.NSW1000__c != null && quote.NSW1000__c != 0)
            rows.add(new BOMRow('Access Switch m/G, 48-ports', quote.NSW1000__c));
        
        if (quote.NSW1500__c != null && quote.NSW1500__c != 0)
            rows.add(new BOMRow('Distribution Switch', quote.NSW1500__c));
        
        if (quote.NHE1000__c != null && quote.NHE1000__c != 0)
            rows.add(new BOMRow('Headend', quote.NHE1000__c));
        
        if (quote.NHE2000__c != null && quote.NHE2000__c != 0)
            rows.add(new BOMRow('Super Headend', quote.NHE2000__c));
        
        if (quote.NSE1000__c != null && quote.NSE1000__c != 0)
            rows.add(new BOMRow('Sensor', quote.NSE1000__c));
        
        return rows;
    }
    
    // Check if Partner Account exists on Opportunity
    public Boolean getIsCustomerProposal() {
        return quote.SBQQ__Opportunity2__r.Partner_Account__c == null;
    }
    
    // Dynamic proposal title
    public String getProposalTitle() {
        return getIsCustomerProposal() ? 'Customer Proposal' : 'Partner Proposal';
    }
    
    // Dynamic partner / customer name
    public String getPartnerOrCustomerName() {
        if (getIsCustomerProposal()) {
            return quote.SBQQ__Account__r.Name;
        }
        return quote.Partner_Name_Formula__c;
    }   



    public String getSubscriptionAgreementPrefix() {
    if (getIsCustomerProposal()) {
        return 'Nile Master Subscription Agreement found at ';
    }
    return 'The Channel Partner will include in their proposal to the end-user a link to the Nile Master Subscription Agreement found at ';
}

    
}