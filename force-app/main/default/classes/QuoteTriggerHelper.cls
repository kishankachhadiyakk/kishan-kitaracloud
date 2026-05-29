/**@@
#TRIGGER NAME          :    QuoteTrigger
#HANDLER CLASS NAME    :    QuoteTriggerHandler
#HELPER CLASS NAME     :    QuoteTriggerHelper
#TEST CLASS			   :	QuoteTriggerTest
#DESCRIPTION           :    This Trigger Used to Create Child Quote line and Location Child Quote line.  
@@**/
public class QuoteTriggerHelper {
    public static Boolean isTriggerRunning = false;
    
    /**
    * METHOD NAME     : createChildQuoteLines
    * DESCRIPTION     : This Method Used to create Child Quote Line Records
    * PARAMETERS      : newQuotes (List<SBQQ__Quote__c>)
    */
    public static void createChildQuoteLines(List<SBQQ__Quote__c> newQuotes) {
        try{
            Set<Id> quoteIds = new Set<Id>();
            
            // Identify changed quotes that need processing
            for (SBQQ__Quote__c quote : newQuotes) {
                // Add your specific quote field change conditions here
                if (quote.SBQQ__LineItemCount__c > 0 && quote.ApprovalStatus__c == 'Approved') {
                    quoteIds.add(quote.Id);
                }
            }
            
            if (quoteIds.isEmpty()) {
                return;
            }
            
            // Query quote lines for the affected quotes
            List<SBQQ__QuoteLine__c> quoteLines = [
                SELECT Id, SBQQ__Quote__c, SBQQ__Product__c, SBQQ__StartDate__c, SBQQ__EndDate__c, Duration_New__c, 
                SBQQ__Quantity__c, SBQQ__ProductName__c, Duration__c, ACV_Price__c, TCV_Price__c, SBQQ__ProductFamily__c, SBQQ__ProductSubscriptionType__c, SBQQ__EffectiveSubscriptionTerm__c
                FROM SBQQ__QuoteLine__c 
                WHERE SBQQ__Quote__c IN :quoteIds AND SBQQ__ProductOption__c = null
            ];
            
            // Group quote lines by product and date range
            Map<String, List<SBQQ__QuoteLine__c>> groupedLines = groupQuoteLinesByDateRange(quoteLines);
            
            // Create child quote lines
            List<Child_Quote_Line__c> childQuoteLines = createChildQuoteLines(groupedLines);
            
            if (!childQuoteLines.isEmpty()) {
                // Delete existing child quote lines for these quotes
                List<Child_Quote_Line__c> existingChildLines = [
                    SELECT Id 
                    FROM Child_Quote_Line__c 
                    WHERE Quote__c IN :quoteIds
                ];
                if (!existingChildLines.isEmpty()) {
                    delete existingChildLines;
                }
                
                // Insert new child quote lines
                insert childQuoteLines;
            }
        }catch (Exception ex){
            NileException.logException(ex);
        } //End of catch
    }
    
    private static Map<String, List<SBQQ__QuoteLine__c>> groupQuoteLinesByDateRange(List<SBQQ__QuoteLine__c> quoteLines) {
        Map<String, List<SBQQ__QuoteLine__c>> groupedLines = new Map<String, List<SBQQ__QuoteLine__c>>();
        
        for (SBQQ__QuoteLine__c line : quoteLines) {
            // Create a unique key combining quote, product, start date, and end date
            String key = line.SBQQ__Quote__c + '-' + line.SBQQ__Product__c + '-' + line.SBQQ__StartDate__c + '-' + line.SBQQ__EndDate__c;
            
            if (!groupedLines.containsKey(key)) {
                groupedLines.put(key, new List<SBQQ__QuoteLine__c>{line});
            }else{
                groupedLines.get(key).add(line);
            }
        }
        
        return groupedLines;
    }
    
    private static List<Child_Quote_Line__c> createChildQuoteLines(Map<String, List<SBQQ__QuoteLine__c>> groupedLines) {
        List<Child_Quote_Line__c> childQuoteLines = new List<Child_Quote_Line__c>();
        
        for (String key : groupedLines.keySet()) {
            List<SBQQ__QuoteLine__c> lines = groupedLines.get(key);
            
            if (lines.isEmpty()) {
                continue;
            }
            
            // Calculate total quantity
            Decimal totalQuantity = 0;
            Decimal totalNetFees = 0;
            Decimal totalRecurrentFees = 0;
            Child_Quote_Line__c childLine = new Child_Quote_Line__c();
            for (SBQQ__QuoteLine__c line : lines) {
                totalQuantity += line.SBQQ__Quantity__c;
                if(line.TCV_Price__c != 0 && line.TCV_Price__c != null){
                	totalNetFees += line.TCV_Price__c;
                }
                if(line.ACV_Price__c != 0 && line.ACV_Price__c != null){
                	totalRecurrentFees += line.ACV_Price__c;
                }
            }
            
            if(lines[0].SBQQ__ProductSubscriptionType__c != 'One-Time' && lines[0].SBQQ__EffectiveSubscriptionTerm__c >= 12){
                childLine.Recurrence__c = totalNetFees / (Integer.valueof(lines[0].SBQQ__EffectiveSubscriptionTerm__c) / 12);
            }
            
            // Create child quote line
            SBQQ__QuoteLine__c firstLine = lines[0];
            
            childLine.Quote__c = firstLine.SBQQ__Quote__c;
            childLine.Quote_Line__c = firstLine.Id;
            childLine.Description__c = firstLine.SBQQ__ProductName__c;
            childLine.Start_Date__c = firstLine.SBQQ__StartDate__c;
            childLine.End_Date__c = firstLine.SBQQ__EndDate__c;
            childLine.Quantity__c = totalQuantity;
            childLine.Duration__c = firstLine.Duration__c;
            childLine.Product_Family__c = firstLine.SBQQ__ProductFamily__c;
            childLine.Recurrence_New__c = totalRecurrentFees;
            childLine.Net_Fees__c = totalNetFees;
            
            childQuoteLines.add(childLine);
        }
        
        return childQuoteLines;
    }
    
    /**
    * METHOD NAME     : createLocationChildQuoteLines
    * DESCRIPTION     : This Method Used to create Location Child Quote Line Records
    * PARAMETERS      : newQuotes (List<SBQQ__Quote__c>)
    */
    public static void createLocationChildQuoteLines(List<SBQQ__Quote__c> newQuotes) {
        try{
            Set<Id> quoteIds = new Set<Id>();
            for(SBQQ__Quote__c quote : newQuotes) {
                // Add your specific quote field change conditions here
                if (quote.SBQQ__LineItemCount__c > 0 && quote.ApprovalStatus__c == 'Approved') {
                    quoteIds.add(quote.Id);
                }
            }
            
            if (quoteIds.isEmpty()) {
                return;
            }
            
            List<SBQQ__QuoteLine__c> allQuoteLines = [
                SELECT Id, SBQQ__Quote__c, SBQQ__Quote__r.SBQQ__Opportunity2__c, SBQQ__ProductName__c, SBQQ__Quantity__c, 
                SBQQ__StartDate__c, SBQQ__EndDate__c, TCV_Price__c, 
                SBQQ__SubscriptionTerm__c, Locations__c, SBQQ__ProductFamily__c
                FROM SBQQ__QuoteLine__c 
                WHERE SBQQ__Quote__c IN :quoteIds AND SBQQ__ProductOption__c = null ORDER BY Locations__r.Name ASC NULLS LAST
            ];
            
            // Separate and sort quote lines by Product Family
            List<SBQQ__QuoteLine__c> nileAccessLines = new List<SBQQ__QuoteLine__c>();
            List<SBQQ__QuoteLine__c> otherLines = new List<SBQQ__QuoteLine__c>();
            
            for(SBQQ__QuoteLine__c ql : allQuoteLines) {
                if(ql.SBQQ__ProductFamily__c == 'Nile Access Service') {
                    nileAccessLines.add(ql);
                } else {
                    otherLines.add(ql);
                }
            }
            
            // Combine the lists with Nile Access Service first
            List<SBQQ__QuoteLine__c> sortedQuoteLines = new List<SBQQ__QuoteLine__c>();
            sortedQuoteLines.addAll(nileAccessLines);
            sortedQuoteLines.addAll(otherLines);
            
            Map<Id, SBQQ__Quote__c> quotes = new Map<Id, SBQQ__Quote__c>([
                SELECT Id, Shipping_Cost__c, SBQQ__BillingFrequency__c
                FROM SBQQ__Quote__c
                WHERE Id IN :quoteIds
            ]);
            
            Set<Id> locationIds = new Set<Id>();
            for(SBQQ__QuoteLine__c ql : sortedQuoteLines) {
                if(ql.Locations__c != null) {
                    locationIds.add(ql.Locations__c);
                }
            }
            
            Map<Id, Locations__c> locations = new Map<Id, Locations__c>([
                SELECT Id, Sq_ft_per_Floor__c, Name, Address__City__s, Address__CountryCode__s, Address__PostalCode__s, Address__StateCode__s, Address__Street__s
                FROM Locations__c
                WHERE Id IN :locationIds
            ]);
            
            List<Location_Child_Quote_Line__c> newChildQuoteLines = new List<Location_Child_Quote_Line__c>();
            Set<Id> sLocationIds = new Set<Id>();
            Integer sortOrder = 1;
            Map<String, Decimal> mapLocationNameWithSortOrder = new Map<String, Decimal>();
            for(SBQQ__QuoteLine__c ql : sortedQuoteLines) {
                Location_Child_Quote_Line__c childQL = new Location_Child_Quote_Line__c();
                
                childQL.Quote__c = ql.SBQQ__Quote__c;
                childQL.Opportunity__c = ql.SBQQ__Quote__r.SBQQ__Opportunity2__c;
                childQL.Quote_Line__c = ql.Id;
                childQL.Description__c = ql.SBQQ__ProductName__c;
                childQL.Quantity__c = ql.SBQQ__Quantity__c;
                childQL.Billing_Frequency__c = quotes.get(ql.SBQQ__Quote__c).SBQQ__BillingFrequency__c;
                if(locations.containsKey(ql.Locations__c)){
                    childQL.Location__c = ql.Locations__c;
                    childQL.Name = locations.get(ql.Locations__c).Name; 
                    childQL.Location_Name__c = locations.get(ql.Locations__c).Name;
                }else{
                    childQL.Location_Name__c = null;
                }
                if(locations.containsKey(ql.Locations__c) && !sLocationIds.contains(ql.Locations__c)) {
                    sortOrder = sortOrder + 30;
                    childQL.Sort_Order__c = sortOrder;
                    mapLocationNameWithSortOrder.Put(childQL.Location_Name__c, sortOrder);
                    sLocationIds.add(ql.Locations__c);
                    childQL.Sq_ft_per_Floor__c = locations.get(ql.Locations__c).Sq_ft_per_Floor__c;
                    childQL.Location_Name__c = locations.get(ql.Locations__c).Name;
                    childQL.Location_Name_New__c = locations.get(ql.Locations__c).Name;
                    String address = ''; 
                    if(locations.get(ql.Locations__c).Address__Street__s != ''){
                        address += locations.get(ql.Locations__c).Address__Street__s;
                    }
                    if(locations.get(ql.Locations__c).Address__Street__s != ''){
                        address += ', ' + locations.get(ql.Locations__c).Address__City__s;
                    }
                    if(locations.get(ql.Locations__c).Address__Street__s != ''){
                        address += ', ' + locations.get(ql.Locations__c).Address__StateCode__s;
                    }
                    if(locations.get(ql.Locations__c).Address__Street__s != ''){
                        address += ', ' + locations.get(ql.Locations__c).Address__PostalCode__s;
                    }
                    if(locations.get(ql.Locations__c).Address__Street__s != ''){
                        address += ', ' + locations.get(ql.Locations__c).Address__CountryCode__s;
                    }
                    childQL.Location_Address__c = address;
                }else{
                    if(childQL.Location_Name__c != null && mapLocationNameWithSortOrder != null && mapLocationNameWithSortOrder.containsKey(childQL.Location_Name__c)){
                        childQL.Sort_Order__c =  mapLocationNameWithSortOrder.get(childQL.Location_Name__c) + 1;
                        mapLocationNameWithSortOrder.Put(childQL.Location_Name__c, childQL.Sort_Order__c);
                    }
                }
                
                if(ql.SBQQ__ProductFamily__c == 'Nile Access Service'){
                    childQL.Start_Date__c = ql.SBQQ__StartDate__c;
                    childQL.End_Date__c = ql.SBQQ__EndDate__c;
                }
                
                if(ql.SBQQ__SubscriptionTerm__c != null && ql.SBQQ__SubscriptionTerm__c != 0 && ql.TCV_Price__c != 0 && ql.SBQQ__ProductFamily__c == 'Nile Access Service') {
                    Decimal monthlyFees = 0;
                    
                    if(ql.TCV_Price__c != null && ql.SBQQ__SubscriptionTerm__c != null && ql.SBQQ__SubscriptionTerm__c != 0){
                        monthlyFees = ql.TCV_Price__c / ql.SBQQ__SubscriptionTerm__c;
                    }
                    childQL.Monthly_Fees__c = monthlyFees;
                    childQL.First_Month_Fees__c = monthlyFees + quotes.get(ql.SBQQ__Quote__c).Shipping_Cost__c;
                    
                    childQL.Quarterly_Fees__c = monthlyFees * 3;
                    childQL.First_Quarterly_Fees__c = childQL.Quarterly_Fees__c + quotes.get(ql.SBQQ__Quote__c).Shipping_Cost__c;
                    
                    childQL.Semiannual_Fees__c = monthlyFees * 6;
                    childQL.First_Semiannual_Fees__c = childQL.Semiannual_Fees__c + quotes.get(ql.SBQQ__Quote__c).Shipping_Cost__c;
                    
                    childQL.Annual_Fees__c = monthlyFees * 12;
                    childQL.First_Annual_Fees__c = childQL.Annual_Fees__c + quotes.get(ql.SBQQ__Quote__c).Shipping_Cost__c;
                }
                
                newChildQuoteLines.add(childQL);
            }
            
            // Delete existing child quote lines for these quotes
            List<Location_Child_Quote_Line__c> existingLocationChildLines = [
                SELECT Id 
                FROM Location_Child_Quote_Line__c 
                WHERE Quote__c IN :quoteIds
            ];
            if (!existingLocationChildLines.isEmpty()) {
                delete existingLocationChildLines;
            }
            
            if(!newChildQuoteLines.isEmpty()) {
                insert newChildQuoteLines;
            }
            // Calculate Total_FM_Fees__c for parent quotes
            Map<Id, Decimal> totalFirstMonthFeesByQuote = new Map<Id, Decimal>();
            Map<Id, Decimal> totalMonthFeesByQuote = new Map<Id, Decimal>();
            Map<Id, Decimal> totalQuarterlyFeesByQuote = new Map<Id, Decimal>();
            Map<Id, Decimal> totalFirstQuarterlyFeesByQuote = new Map<Id, Decimal>();
            Map<Id, Decimal> totalSemiannualFeesByQuote = new Map<Id, Decimal>();
            Map<Id, Decimal> totalFirstSemiannualFeesByQuote = new Map<Id, Decimal>();
            Map<Id, Decimal> totalAnnualFeesByQuote = new Map<Id, Decimal>();
            Map<Id, Decimal> totalFirstAnnualFeesByQuote = new Map<Id, Decimal>();
            for (Location_Child_Quote_Line__c childQL : newChildQuoteLines) {
                if (childQL.First_Month_Fees__c != null) {
                    if (!totalFirstMonthFeesByQuote.containsKey(childQL.Quote__c)) {
                        totalFirstMonthFeesByQuote.put(childQL.Quote__c, 0);
                    }
                    totalFirstMonthFeesByQuote.put(childQL.Quote__c, totalFirstMonthFeesByQuote.get(childQL.Quote__c) + childQL.First_Month_Fees__c);
                }
                if (childQL.Monthly_Fees__c != null) {
                    if (!totalMonthFeesByQuote.containsKey(childQL.Quote__c)) {
                        totalMonthFeesByQuote.put(childQL.Quote__c, 0);
                    }
                    totalMonthFeesByQuote.put(childQL.Quote__c, totalMonthFeesByQuote.get(childQL.Quote__c) + childQL.Monthly_Fees__c);
                }
                if (childQL.Quarterly_Fees__c != null) {
                    if (!totalQuarterlyFeesByQuote.containsKey(childQL.Quote__c)) {
                        totalQuarterlyFeesByQuote.put(childQL.Quote__c, 0);
                    }
                    totalQuarterlyFeesByQuote.put(childQL.Quote__c, totalQuarterlyFeesByQuote.get(childQL.Quote__c) + childQL.Quarterly_Fees__c);
                }
                if (childQL.First_Quarterly_Fees__c != null) {
                    if (!totalFirstQuarterlyFeesByQuote.containsKey(childQL.Quote__c)) {
                        totalFirstQuarterlyFeesByQuote.put(childQL.Quote__c, 0);
                    }
                    totalFirstQuarterlyFeesByQuote.put(childQL.Quote__c, totalFirstQuarterlyFeesByQuote.get(childQL.Quote__c) + childQL.First_Quarterly_Fees__c);
                }
                if (childQL.Semiannual_Fees__c != null) {
                    if (!totalSemiannualFeesByQuote.containsKey(childQL.Quote__c)) {
                        totalSemiannualFeesByQuote.put(childQL.Quote__c, 0);
                    }
                    totalSemiannualFeesByQuote.put(childQL.Quote__c, totalSemiannualFeesByQuote.get(childQL.Quote__c) + childQL.Semiannual_Fees__c);
                }
                if (childQL.First_Semiannual_Fees__c != null) {
                    if (!totalFirstSemiannualFeesByQuote.containsKey(childQL.Quote__c)) {
                        totalFirstSemiannualFeesByQuote.put(childQL.Quote__c, 0);
                    }
                    totalFirstSemiannualFeesByQuote.put(childQL.Quote__c, totalFirstSemiannualFeesByQuote.get(childQL.Quote__c) + childQL.First_Semiannual_Fees__c);
                }
                if (childQL.Annual_Fees__c != null) {
                    if (!totalAnnualFeesByQuote.containsKey(childQL.Quote__c)) {
                        totalAnnualFeesByQuote.put(childQL.Quote__c, 0);
                    }
                    totalAnnualFeesByQuote.put(childQL.Quote__c, totalAnnualFeesByQuote.get(childQL.Quote__c) + childQL.Annual_Fees__c);
                }
                if (childQL.First_Annual_Fees__c != null) {
                    if (!totalFirstAnnualFeesByQuote.containsKey(childQL.Quote__c)) {
                        totalFirstAnnualFeesByQuote.put(childQL.Quote__c, 0);
                    }
                    totalFirstAnnualFeesByQuote.put(childQL.Quote__c, totalFirstAnnualFeesByQuote.get(childQL.Quote__c) + childQL.First_Annual_Fees__c);
                }
            }
            
            List<SBQQ__Quote__c> quotesToUpdate = new List<SBQQ__Quote__c>();
            for (Id quoteId : totalFirstMonthFeesByQuote.keySet()) {
                SBQQ__Quote__c quoteToUpdate = quotes.get(quoteId);
                if (quoteToUpdate != null) {
                    quoteToUpdate.First_Monthly_Fees_Total__c = totalFirstMonthFeesByQuote.get(quoteId);
                    quoteToUpdate.Monthly_Fees_Total__c = totalMonthFeesByQuote.get(quoteId);
                    quoteToUpdate.First_Quarterly_Fees_Total__c = totalFirstQuarterlyFeesByQuote.get(quoteId);
                    quoteToUpdate.Quarterly_Fees_Total__c = totalQuarterlyFeesByQuote.get(quoteId);
                    quoteToUpdate.First_Semi_Annual_Fees_Total__c = totalFirstSemiannualFeesByQuote.get(quoteId);
                    quoteToUpdate.Semi_annual_Fees_Total__c = totalSemiannualFeesByQuote.get(quoteId);
                    quoteToUpdate.First_Annual_Fees_Total__c = totalFirstAnnualFeesByQuote.get(quoteId);
                    quoteToUpdate.Annual_Fees_Total__c = totalAnnualFeesByQuote.get(quoteId);
                    quotesToUpdate.add(quoteToUpdate);
                }
            }
            
            if (!quotesToUpdate.isEmpty()) {
                update quotesToUpdate;
            }
        }catch (Exception ex){
            NileException.logException(ex);
        } //End of catch
    }
    
    /**
    * METHOD NAME     : updateServicesTier
    * DESCRIPTION     : This Method Used to update Services Tier field on Quote based on Nile Access Service products
    * PARAMETERS      : newQuotes (List<SBQQ__Quote__c>)
    */
    public static void updateServicesTier(List<SBQQ__Quote__c> newQuotes) {
        try {
            Set<Id> quoteIds = new Set<Id>();
            
            for (SBQQ__Quote__c quote : newQuotes) {
                if (quote.SBQQ__LineItemCount__c > 0 && quote.ApprovalStatus__c == 'Approved') {
                    quoteIds.add(quote.Id);
                }
            }
            
            if (quoteIds.isEmpty()) {
                return;
            }
            
            List<SBQQ__QuoteLine__c> nileAccessQuoteLines = [
                SELECT Id, SBQQ__Quote__c, SBQQ__ProductName__c, SBQQ__ProductFamily__c, SBQQ__Product__c
                FROM SBQQ__QuoteLine__c 
                WHERE SBQQ__Quote__c IN :quoteIds 
                AND SBQQ__ProductFamily__c = 'Nile Access Service'
                AND SBQQ__ProductName__c LIKE '%Nile Access Service%'
                AND SBQQ__ProductOption__c = null
            ];
            
            Map<Id, Set<String>> quoteServiceTiersMap = new Map<Id, Set<String>>();
            Map<Id, Set<Id>> quoteProductsMap = new Map<Id, Set<Id>>();
            
            for (SBQQ__QuoteLine__c quoteLine : nileAccessQuoteLines) {
                String productName = quoteLine.SBQQ__ProductName__c;
                Id productId = quoteLine.SBQQ__Product__c;
                Id quoteId = quoteLine.SBQQ__Quote__c;
                
                // Initialize maps if not already done
                if (!quoteProductsMap.containsKey(quoteId)) {
                    quoteProductsMap.put(quoteId, new Set<Id>());
                }
                if (!quoteServiceTiersMap.containsKey(quoteId)) {
                    quoteServiceTiersMap.put(quoteId, new Set<String>());
                }
                
                if (!quoteProductsMap.get(quoteId).contains(productId)) {
                    quoteProductsMap.get(quoteId).add(productId);
                    
                    if (String.isNotBlank(productName) && productName.contains('Nile Access Service')) {
                        String serviceTier = productName.replace('Nile Access Service', '').trim();
                        
                        if (serviceTier.startsWith(',')) {
                            serviceTier = serviceTier.substring(1).trim();
                        }
                        
                        if (serviceTier.endsWith(',')) {
                            serviceTier = serviceTier.substring(0, serviceTier.length() - 1).trim();
                        }
                        
                        // Only add non-empty service tiers
                        if (String.isNotBlank(serviceTier)) {
                            quoteServiceTiersMap.get(quoteId).add(serviceTier);
                        }
                    }
                }
            }
            
            List<SBQQ__Quote__c> quotesToUpdate = new List<SBQQ__Quote__c>();
            
            for (Id quoteId : quoteIds) {
                SBQQ__Quote__c quoteToUpdate = new SBQQ__Quote__c();
                quoteToUpdate.Id = quoteId;
                
                if (quoteServiceTiersMap.containsKey(quoteId)) {
                    Set<String> serviceTiers = quoteServiceTiersMap.get(quoteId);
                    
                    if (!serviceTiers.isEmpty()) {
                        // Convert set to list for sorting
                        List<String> serviceTiersList = new List<String>(serviceTiers);
                        serviceTiersList.sort();
                        
                        // Join service tiers with comma and space
                        String servicesTierValue = String.join(serviceTiersList, ', ');
                        quoteToUpdate.Services_Tier__c = servicesTierValue;
                    } else {
                        // No service tiers found, set to null
                        quoteToUpdate.Services_Tier__c = null;
                    }
                } else {
                    // No Nile Access Service quote lines found, set Services Tier to null
                    quoteToUpdate.Services_Tier__c = null;
                }
                
                quotesToUpdate.add(quoteToUpdate);
            }
            
            // Update quotes if there are any to update
            if (!quotesToUpdate.isEmpty()) {
                update quotesToUpdate;
            }
            
        } catch (Exception ex) {
            NileException.logException(ex);
        } 
    }
    /**
     * METHOD NAME : updateQuoteLineUniqueLocations
     * DESCRIPTION : This Method Used to update Unique Location field on  Quote Line for unique locations
     * PARAMETERS : newQuotes (List<SBQQ__Quote__c>)
     */
    public static void updateQuoteLineUniqueLocations(List<SBQQ__Quote__c> newQuotes) {
        try {
            Set<Id> quoteIds = new Set<Id>();
            for (SBQQ__Quote__c q : newQuotes) {
                if (q.Id != null) {
                    quoteIds.add(q.Id);
                }
            }
            if (quoteIds.isEmpty()) return;
            
            // Get all Quote Lines for these Quotes
            Map<Id, List<SBQQ__QuoteLine__c>> quoteToLines = new Map<Id, List<SBQQ__QuoteLine__c>>();
            for (SBQQ__QuoteLine__c line : [
                SELECT Id, SBQQ__Quote__c, Locations__c, Unique_Location__c, UL_Sequence__c, SBQQ__ProductFamily__c
                FROM SBQQ__QuoteLine__c
                WHERE SBQQ__Quote__c IN :quoteIds
                ORDER BY CreatedDate ASC
            ]) {
                if (!quoteToLines.containsKey(line.SBQQ__Quote__c)) {
                    quoteToLines.put(line.SBQQ__Quote__c, new List<SBQQ__QuoteLine__c>());
                }
                quoteToLines.get(line.SBQQ__Quote__c).add(line);
            }
            
            List<SBQQ__QuoteLine__c> toUpdate = new List<SBQQ__QuoteLine__c>();

            // For each Quote → mark only the first occurrence of each Location as Unique
            for (Id quoteId : quoteToLines.keySet()) {
                Map<Id, Boolean> seenLocations = new Map<Id, Boolean>();
                Integer seq = 1; // sequence counter
                
                for (SBQQ__QuoteLine__c line : quoteToLines.get(quoteId)) {
                    Boolean isUnique = false;
                    Integer ulSeqValue = null;
                    
                    if (line.Locations__c != null && line.SBQQ__ProductFamily__c == 'Nile Access Service') {
                        if (!seenLocations.containsKey(line.Locations__c)) {
                            isUnique = true;
                            seenLocations.put(line.Locations__c, true);
                            ulSeqValue = seq;
                            seq++;
                        }
                    }
                    
                    Boolean changed = false;
                    
                    if (line.Unique_Location__c != isUnique) {
                        line.Unique_Location__c = isUnique;
                        changed = true;
                    }
                    
                    if (line.UL_Sequence__c != ulSeqValue) {
                        line.UL_Sequence__c = ulSeqValue;
                        changed = true;
                    }
                    
                    if (changed) {
                        toUpdate.add(line);
                    }
                }
            }
            
            if (!toUpdate.isEmpty()) {
                update toUpdate;
            }
            
        } catch (Exception ex) {
            NileException.logException(ex);
        }
    }
    
           /**
		* METHOD NAME     : resetOverrideLocation
		* DESCRIPTION     : Sets Override_Location__c = false if it is true.
		* PARAMETERS      : 
		*   - quotes (List<SBQQ__Quote__c>) : List of Quote records to check.
		*/
        public static void resetOverrideLocation(List<SBQQ__Quote__c> quotes) {
             try {
            List<SBQQ__Quote__c> quotesToUpdate = new List<SBQQ__Quote__c>();
            
            for (SBQQ__Quote__c q : quotes) {
                if (q.Override_Location__c == true) {
                    quotesToUpdate.add(
                        new SBQQ__Quote__c(
                            Id = q.Id,
                            Override_Location__c = false
                        )
                    );
                }
            }
            
                 if (!quotesToUpdate.isEmpty()) {
                     
                     update quotesToUpdate;
                 }
             } catch (Exception e) {
                 NileException.logException(e);
             }
        } 
    
    Public static void checkApprovalRequired(List<SBQQ__Quote__c> newQuotes) {
    try {
        Set<Id> quoteIds = new Set<Id>();
        
        for (SBQQ__Quote__c quote : newQuotes) {
            if (quote.Id != null) {
                quoteIds.add(quote.Id);
            }
        }
        
        if (quoteIds.isEmpty()) {
            return;
        }
        
        Map<Id, SBQQ__Quote__c> quotesMap = new Map<Id, SBQQ__Quote__c>([
            SELECT Id, SBQQ__BillingFrequency__c, SBQQ__PaymentTerms__c, SBQQ__RenewalTerm__c, Approval_Require__c, SBQQ__Opportunity2__r.Type,SBQQ__CustomerDiscount__c, SBQQ__SubscriptionTerm__c
            FROM SBQQ__Quote__c
            WHERE Id IN :quoteIds
        ]);
        
        Map<Id, List<SBQQ__QuoteLine__c>> quoteToLinesMap = new Map<Id, List<SBQQ__QuoteLine__c>>();
        for (SBQQ__QuoteLine__c line : [
            SELECT Id, SBQQ__Quote__c, SBQQ__SubscriptionTerm__c, SBQQ__Discount__c,Location_Country__c, SBQQ__ProductCode__c,SBQQ__ProductFamily__c
            FROM SBQQ__QuoteLine__c
            WHERE SBQQ__Quote__c IN :quoteIds
        ]) {
            if (!quoteToLinesMap.containsKey(line.SBQQ__Quote__c)) {
                quoteToLinesMap.put(line.SBQQ__Quote__c, new List<SBQQ__QuoteLine__c>());
            }
            quoteToLinesMap.get(line.SBQQ__Quote__c).add(line);
        }
        
        List<SBQQ__Quote__c> quotesToUpdate = new List<SBQQ__Quote__c>();
        
        for (Id quoteId : quoteIds) {
            SBQQ__Quote__c quote = quotesMap.get(quoteId);
            if (quote == null) continue;
            
            Boolean requiresApproval = false;
            
            if (quote.SBQQ__BillingFrequency__c != 'Annually') {
                requiresApproval = true;
            }
            
            if (quote.SBQQ__PaymentTerms__c != 'Net 30') {
                requiresApproval = true;
            }
            
            if (quote.SBQQ__RenewalTerm__c != 12) {
                requiresApproval = true;
            }
            
            if (quote.SBQQ__CustomerDiscount__c > 45) {
                requiresApproval = true;
            }
            
            if (quote.SBQQ__SubscriptionTerm__c != 60 && quote.SBQQ__SubscriptionTerm__c != 48 && quote.SBQQ__SubscriptionTerm__c != 36) {
                requiresApproval = true;
            }
            
            if (quote.SBQQ__Opportunity2__r.Type == 'Renewal') { 
                requiresApproval = true;
            }
            
            // Check quote line conditions
            if (!requiresApproval && quoteToLinesMap.containsKey(quoteId)) {
                for (SBQQ__QuoteLine__c line : quoteToLinesMap.get(quoteId)) {
                    if (line.SBQQ__SubscriptionTerm__c != null && 
                        line.SBQQ__SubscriptionTerm__c != 60 && 
                        line.SBQQ__SubscriptionTerm__c != 48 && 
                        line.SBQQ__SubscriptionTerm__c != 36) {
                        requiresApproval = true;
                        break;
                    }
                    
                    if (line.SBQQ__Discount__c != null && line.SBQQ__ProductFamily__c != 'Add-on' && line.SBQQ__ProductFamily__c != 'Service Delivery' && line.SBQQ__Discount__c > 45) {
                        requiresApproval = true;
                        break;
                    }
                    if(line.SBQQ__Discount__c != null && line.SBQQ__ProductFamily__c == 'Add-on' && line.SBQQ__Discount__c > 50){
                        requiresApproval = true;
                        break;
                    }
                    if(line.SBQQ__Discount__c != null && line.SBQQ__ProductFamily__c == 'Service Delivery' && line.SBQQ__Discount__c > 0){
                        requiresApproval = true;
                        break;
                    }
                    
                    if (line.Location_Country__c != null && line.Location_Country__c != 'US') {
                        requiresApproval = true;
                        break;
                    }
                    
                    if (line.SBQQ__ProductCode__c == 'NSD-SDAP') {
                        requiresApproval = true;
                        break;
                    }
                }
            }
            
            if (quote.Approval_Require__c != requiresApproval) {
                SBQQ__Quote__c quoteToUpdate = new SBQQ__Quote__c(
                    Id = quoteId,
                    Approval_Require__c = requiresApproval
                );
                quotesToUpdate.add(quoteToUpdate);
            }
        }
        
        if (!quotesToUpdate.isEmpty()) {
            update quotesToUpdate;
        }
        
    } catch (Exception ex) {
        NileException.logException(ex);
    }
  }
}