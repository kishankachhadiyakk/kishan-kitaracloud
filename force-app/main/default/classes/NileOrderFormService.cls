/**@@
#APEX CLASS NAME  : NileOrderFormService
#DESCRIPTION      : Apex service for generating the Channel Partner Order Form
as PDF (via VF page) and Word (via LWC docx.js).
@@**/
public class NileOrderFormService {
    
    // ---------------------------------------------------------------
    // Generate PDF, attach to Quote record, and return ContentDocumentId
    // ---------------------------------------------------------------
    @AuraEnabled
    public static String generateAndAttachOrderFormPDF(String quoteId) {
        try {
            if (String.isBlank(quoteId)) {
                throw new AuraHandledException('Quote ID is required');
            }
            
            SBQQ__Quote__c quote = [
                SELECT Id, Name, ApprovalStatus__c, SBQQ__Account__r.Name, SBQQ__Opportunity2__r.Name, Partner_Name_Formula__c, Main_Contact__r.Name
                FROM   SBQQ__Quote__c
                WHERE  Id = :quoteId
                LIMIT  1
            ];
            
            PageReference pdfPage = Page.orderFormVF;
            pdfPage.getParameters().put('id', quoteId);
            
            Blob pdfBlob;
            if (Test.isRunningTest()) {
                pdfBlob = Blob.valueOf('Test PDF Content for Order Form');
            } else {
                pdfBlob = pdfPage.getContentAsPDF();
            }
            
            String isDraft  = (quote.ApprovalStatus__c != 'Approved') ? 'Draft_' : '';
            
            String fileNameNew = generateOrderFormFileName(quote);
            ContentVersion cv = new ContentVersion();
            cv.Title           = fileNameNew;
            cv.PathOnClient    = fileNameNew + '.pdf';
            cv.VersionData     = pdfBlob;
            cv.IsMajorVersion  = true;
            cv.Description     = 'Partner Order Form generated on '
                + Datetime.now().format('MMMM dd, yyyy');
            insert cv;
            
            ContentVersion insertedCV = [
                SELECT ContentDocumentId
                FROM   ContentVersion
                WHERE  Id = :cv.Id
                LIMIT  1
            ];
            
            ContentDocumentLink cdl  = new ContentDocumentLink();
            cdl.ContentDocumentId    = insertedCV.ContentDocumentId;
            cdl.LinkedEntityId       = quoteId;
            cdl.ShareType            = 'V';
            cdl.Visibility           = 'AllUsers';
            insert cdl;
            
            return insertedCV.ContentDocumentId;
            
        } catch (Exception e) {
            NileException.logException(e);
            return null;
        }
    }
    
    // ---------------------------------------------------------------
    // Save a Word file (base64) sent from LWC, attach to Quote record
    // ---------------------------------------------------------------
    @AuraEnabled
    public static Id saveOrderFormWordFile(Id quoteId, String fileName, String base64Data) {
        try {
            ContentVersion cv = new ContentVersion();
            cv.Title          = fileName;
            cv.PathOnClient   = fileName + '.docx';
            cv.VersionData    = EncodingUtil.base64Decode(base64Data);
            insert cv;
            
            cv = [
                SELECT ContentDocumentId
                FROM   ContentVersion
                WHERE  Id = :cv.Id
            ];
            
            ContentDocumentLink cdl  = new ContentDocumentLink();
            cdl.ContentDocumentId    = cv.ContentDocumentId;
            cdl.LinkedEntityId       = quoteId;
            cdl.ShareType            = 'V';
            cdl.Visibility           = 'AllUsers';
            insert cdl;
            
            return cv.ContentDocumentId;
            
        } catch (Exception ex) { NileException.logException(ex); return null;
                               }
    }
    
    // ---------------------------------------------------------------
    // Return all data needed by the LWC Word generator
    // ---------------------------------------------------------------
    @AuraEnabled(cacheable=true)
    public static OrderFormDTO getOrderFormData(Id quoteId) {
        try {
            SBQQ__Quote__c q = [
                SELECT  Id,
                Name,
                SBQQ__SalesRep__r.Name,
                SBQQ__SalesRep__r.Email,
                SBQQ__SalesRep__r.Phone,
                SBQQ__SalesRep__r.MobilePhone,
                SBQQ__ExpirationDate__c,
                SBQQ__StartDate__c,
                SBQQ__EndDate__c,
                SBQQ__BillingName__c,
                SBQQ__BillingStreet__c,
                SBQQ__BillingState__c,
                SBQQ__BillingPostalCode__c,
                SBQQ__BillingCountry__c,
                SBQQ__BillingCity__c,
                Billing_Address_PdF__c,
                SBQQ__ShippingName__c,
                Shipping_Address_PdF__c,
                Partner_Billing_Contact__r.Name,
                Partner_Billing_Contact__r.Email,
                Partner_Billing_Contact__r.Phone,
                Main_Contact__r.Name,
                Main_Contact__r.Email,
                Main_Contact__r.Phone,
                Partner_Contact__r.Name,
                Partner_Contact__r.Email,
                Partner_Contact__r.Phone,
                Payment_Methods__c,
                SBQQ__PaymentTerms__c,
                PO_Number__c,
                SBQQ__BillingFrequency__c,
                SBQQ__RenewalTerm__c,
                SBQQ__SubscriptionTerm__c,
                Total_Recurring__c,
                Total_One_Time__c,
                Total_Contract__c,
                Shipping_Cost__c,
                Total_Payments__c,
                ApprovalStatus__c,
                Partner_Name_Formula__c,
                Partner_Signatory__r.Name,
                Partner_Signatory__r.Title,
                SBQQ__Opportunity2__r.Name,
                SBQQ__Opportunity2__r.Partner_Account__c,
                SBQQ__Account__r.Name,
                Total_ACV__c,First_Payment__c,
                Override_Pricing_Calculator__c
                
                FROM    SBQQ__Quote__c
                WHERE   Id = :quoteId
            ];
            
            List<Child_Quote_Line__c> lines = [
                SELECT  Id,
                Description__c,
                Quantity__c,
                Duration__c,
                Duration_New__c,
                Start_Date__c,
                End_Date__c,
                Recurrence__c,
                Recurrent1__c,
                Net_Fees_2_Decimal_Places__c,
                Quote_Line__c,
                Quote_Line__r.ACV_Price__c,
                Quote_Line__r.TCV_Price__c,
                Recurrence_New__c
                FROM    Child_Quote_Line__c
                WHERE   Quote__c = :quoteId AND Product_Family__c != 'Shipping'
                ORDER BY Createddate ASC
            ];
            
            List<Location_Child_Quote_Line__c> locationLines = [
                SELECT  Id,
                Name,
                Location_Address__c,
                Description__c,
                Quantity__c,
                Sq_ft_per_Floor__c,
                Start_Date__c,
                End_Date__c,
                Location__c,
                Location__r.Address__Street__s,
                Location__r.Address__City__s,
                Location__r.Address__StateCode__s,
                Location__r.Address__PostalCode__s,
                Location__r.Address__CountryCode__s,
                Quote_Line__r.SBQQ__ProductCode__c, Quote_Line__c,
                Location__r.Building_Type__c,
                Location__r.Sq_ft_per_Floor__c,
                Location__r.Number_of_Floors__c,
                Location__r.Number_of_Closets_per_floor__c,
                Location__r.Wired_ports_per_floor__c
                FROM    Location_Child_Quote_Line__c
                WHERE   Quote__c = :quoteId AND Quote_Line__r.SBQQ__ProductFamily__c = 'Nile Access Service'
                ORDER BY Sort_Order__c ASC NULLS LAST
            ];
            
            Set<Id> parentQLIds = new Set<Id>();
            
            for(Location_Child_Quote_Line__c loc : locationLines){
                
                if(loc.Quote_Line__c != null){
                    parentQLIds.add(loc.Quote_Line__c);
                }
            }
            
            Map<Id, List<SBQQ__QuoteLine__c>> childQLMap =
                new Map<Id, List<SBQQ__QuoteLine__c>>();
            
            for(SBQQ__QuoteLine__c ql : [
                
                SELECT  Id,
                SBQQ__RequiredBy__c,
                SBQQ__ProductCode__c,
                SBQQ__Quantity__c
                
                FROM SBQQ__QuoteLine__c
                
                WHERE SBQQ__RequiredBy__c IN :parentQLIds
            ]){
                
                if(!childQLMap.containsKey(ql.SBQQ__RequiredBy__c)){
                    
                    childQLMap.put(ql.SBQQ__RequiredBy__c, new List<SBQQ__QuoteLine__c>());
                }
                
                childQLMap.get(ql.SBQQ__RequiredBy__c).add(ql);
            }
            List<LocationLineWrapper> wrappedLocationLines =
                new List<LocationLineWrapper>();
            Map<String,String> PRODUCT_LABELS = getProductLabels();
            for(Location_Child_Quote_Line__c loc : locationLines){
                
                LocationLineWrapper wrap = new LocationLineWrapper();
                
                wrap.locationLine = loc;
                
                List<SBQQ__QuoteLine__c> childLines = childQLMap.get(loc.Quote_Line__c);
                
                if(childLines != null){
                    
                    for(SBQQ__QuoteLine__c ql : childLines){
                        
                        Decimal qty = ql.SBQQ__Quantity__c;
                        
                        if(qty != null && qty > 0){
                            
                            String label = PRODUCT_LABELS.get(ql.SBQQ__ProductCode__c);
                            
                            if(label != null){
                                
                                wrap.customBomLines.add(label + '|' + String.valueOf(Integer.valueOf(qty)));
                            }
                        }
                    }
                }
                
                wrappedLocationLines.add(wrap);
            }
            
            // Reorder: within each location group, move BOM line to last position
            Map<String, List<LocationLineWrapper>> groupedByLoc = new Map<String, List<LocationLineWrapper>>();
            for (LocationLineWrapper wrapItem : wrappedLocationLines) {  // ✅ renamed wrap → wrapItem
                String locKey = wrapItem.locationLine.Location__c != null ? wrapItem.locationLine.Location__c : '';
                if (!groupedByLoc.containsKey(locKey)) {
                    groupedByLoc.put(locKey, new List<LocationLineWrapper>());
                }
                groupedByLoc.get(locKey).add(wrapItem);
            }
            
            List<LocationLineWrapper> reorderedLines = new List<LocationLineWrapper>();
            for (String locKey : groupedByLoc.keySet()) {
                List<LocationLineWrapper> locGroup = groupedByLoc.get(locKey);
                
                LocationLineWrapper bomLine = null;
                List<LocationLineWrapper> nonBomLines = new List<LocationLineWrapper>();
                
                for (LocationLineWrapper wrapItem : locGroup) {  // ✅ renamed wrap → wrapItem
                    if (!wrapItem.customBomLines.isEmpty()) {
                        bomLine = wrapItem;
                    } else {
                        nonBomLines.add(wrapItem);
                    }
                }
                
                reorderedLines.addAll(nonBomLines);
                
                if (bomLine != null) {
                    bomLine.isLastInGroup = true;
                    reorderedLines.add(bomLine);
                } else {
                    if (!nonBomLines.isEmpty()) {
                        nonBomLines[nonBomLines.size() - 1].isLastInGroup = true;
                    }
                }
            }
            wrappedLocationLines = reorderedLines;
            
            Boolean hasSDAP = false;
            
            List<SBQQ__QuoteLine__c> sdapLines = [
                SELECT Id
                FROM SBQQ__QuoteLine__c
                WHERE SBQQ__Quote__c = :quoteId
                AND SBQQ__ProductCode__c = 'NSD-SDAP'
                LIMIT 1
            ];
            
            hasSDAP = !sdapLines.isEmpty();
            
            OrderFormDTO dto     = new OrderFormDTO();
            dto.quote            = q;
            dto.lines            = lines;
            dto.locationLines    = wrappedLocationLines;
            dto.hasSDAPProduct = hasSDAP;
            return dto;
            
        } catch (Exception ex) { NileException.logException(ex); return null;
                               }
    }
    
    // ---------------------------------------------------------------
    // Lightweight quote load (same pattern as NileProposalService)
    // ---------------------------------------------------------------
    @AuraEnabled
    public static SBQQ__Quote__c loadOrderFormQuoteData(String quoteId) {
        return [
            SELECT  Id,
            Name,
            ApprovalStatus__c,
            SBQQ__Opportunity2__r.Partner_Account__c,
            SBQQ__Account__r.Name,Main_Contact__r.Name,
            Partner_Name_Formula__c,
            SBQQ__Opportunity2__r.Name
            FROM    SBQQ__Quote__c
            WHERE   Id = :quoteId
            LIMIT   1
        ];
    }
    
    // ---------------------------------------------------------------
    // Retrieve allowed profiles from CPQ_Quote__mdt
    // (reuses same metadata field as NileProposalService)
    // ---------------------------------------------------------------
    @AuraEnabled(cacheable=true)
    public static String getOrderFormAllowedProfiles() {
        try {
            List<CPQ_Quote__mdt> records = [
                SELECT Document_Generation_Allowed_Profiles__c
                FROM   CPQ_Quote__mdt
                WHERE  Document_Generation_Allowed_Profiles__c != null
                LIMIT  1
            ];
            
            if (!records.isEmpty()
                && String.isNotBlank(records[0].Document_Generation_Allowed_Profiles__c)) {
                    return records[0].Document_Generation_Allowed_Profiles__c;
                }
            return '';
            
        } catch (Exception e) { throw new AuraHandledException('Error retrieving allowed profiles: ' + e.getMessage());
                              }
    }
    
    @AuraEnabled(cacheable=true)
    public static Map<String, String> getStateMappings() {
        Map<String, String> result = new Map<String, String>();
        for (State_Map__mdt rec : [
            SELECT Input__c, Correct_Abbreviation__c
            FROM State_Map__mdt
            WHERE Input__c != NULL AND Correct_Abbreviation__c != NULL
        ]) {
            result.put(rec.Correct_Abbreviation__c.toUpperCase().trim(), rec.Input__c);
            // Also map full name → full name (so already-full names pass through)
            result.put(rec.Input__c.toUpperCase().trim(), rec.Input__c);
        }
        return result;
    }
    
    @AuraEnabled(cacheable=true)
    public static Map<String, String> getCountryMappings() {
        Map<String, String> result = new Map<String, String>();
        for (Country_Mapping__mdt rec : [
            SELECT Input__c, Correct_Abbreviation__c
            FROM Country_Mapping__mdt
            WHERE Input__c != NULL AND Correct_Abbreviation__c != NULL
        ]) {
            result.put(rec.Correct_Abbreviation__c.toUpperCase().trim(), rec.Input__c);
            // Also map full name → full name
            result.put(rec.Input__c.toUpperCase().trim(), rec.Input__c);
        }
        return result;
    }
    
    private static Map<String,String> getProductLabels() {
        
        Map<String,String> productLabels = new Map<String,String>();
        
        for (CPQ_Quote__mdt rec : [
            SELECT ProductCode__c,
            BOM_Label__c
            FROM CPQ_Quote__mdt
            WHERE IsActive__c = true
            AND Is_Used_for_BOM__c = true
        ]) {
            productLabels.put(
                rec.ProductCode__c,
                rec.BOM_Label__c
            );
        }
        
        return productLabels;
    }
                    
    @AuraEnabled
    public static String generateOrderFormFileName(SBQQ__Quote__c quote) {
        
        String formattedDate = Datetime.now().format('yyyy-MM-dd');
        
        String endUserName =
            sanitizeFileName(quote.Main_Contact__r.Name != null
                             ? quote.Main_Contact__r.Name
                             : 'UnknownCustomer');
        
        String oppName =
            sanitizeFileName(
                quote.SBQQ__Opportunity2__r.Name != null
                ? quote.SBQQ__Opportunity2__r.Name
                : 'UnknownOpportunity'
            );
        
        String partnerName =
            sanitizeFileName(quote.Partner_Name_Formula__c != null
                             ? quote.Partner_Name_Formula__c
                             : 'NoPartner');
        
        return
            'nile_Channel_Partner_Order_Form_' +
            quote.Name + '_' +
            formattedDate + '-' +
            //endUserName + '_' +
            oppName + '-' +
            partnerName;
    }
    
    private static String sanitizeFileName(String value) {
        
        if (String.isBlank(value)) {
            return '';
        }
        
        // Remove invalid filename characters
        value = value.replaceAll('[\\\\/:*?"<>|]', '');
        
        // Replace multiple spaces with single underscore
        value = value.replaceAll('\\s+', '_');
        
        // Remove duplicate underscores
        value = value.replaceAll('_+', '_');
        
        // Trim leading/trailing underscores
        value = value.replaceAll('^_|_$', '');
        
        return value;
    }
    public class LocationLineWrapper {
        
        @AuraEnabled public Location_Child_Quote_Line__c locationLine;
        @AuraEnabled public List<String> customBomLines;
        @AuraEnabled public Boolean isLastInGroup;
        
        public LocationLineWrapper() {
            customBomLines = new List<String>();
            isLastInGroup = false;
        }
    }
    // ---------------------------------------------------------------
    // DTO
    // ---------------------------------------------------------------
    public class OrderFormDTO {
        @AuraEnabled public SBQQ__Quote__c              quote;
        @AuraEnabled public List<Child_Quote_Line__c>    lines;
        //@AuraEnabled public List<Location_Child_Quote_Line__c>    locationLines;
        @AuraEnabled public List<LocationLineWrapper> locationLines;
        @AuraEnabled public Boolean hasSDAPProduct;
    }
}