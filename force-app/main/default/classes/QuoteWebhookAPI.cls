@RestResource(urlMapping='/createquote/v1')
global class QuoteWebhookAPI {
    
    @HttpPost
   global static QuoteResponse createOrUpdateQuote() {
        RestRequest req = RestContext.request;
        RestResponse res = RestContext.response;
        
        try {
            // Parse incoming JSON
            QuoteRequest quoteReq = (QuoteRequest) JSON.deserialize(
                req.requestBody.toString(), 
                QuoteRequest.class
            );
            
            // Validate required fields
            if (String.isBlank(quoteReq.estimationNumber)) {
                return createErrorResponse('Estimation Number is required', res, 400);
            }
            
            if (String.isBlank(quoteReq.opportunityId)) {
                return createErrorResponse('Opportunity ID is required', res, 400);
            }
            
            // Validate Opportunity exists
            List<Opportunity> opportunities = [
                SELECT Id, StageName, IsClosed, AccountId, Pricebook2Id 
                FROM Opportunity 
                WHERE Id = :quoteReq.opportunityId 
                LIMIT 1
            ];
            
            if (opportunities.isEmpty()) {
                return createErrorResponse('Opportunity not found', res, 404);
            }
            
            Opportunity opp = opportunities[0];
            
            // NEW: Check if Opportunity is closed for ALL operations
            if (opp.IsClosed) {
                return createErrorResponse(
                    'Cannot create or update quote. Opportunity is closed.', 
                    res, 
                    400
                );
            }
            
            // Check for existing Quote by Estimation Number
            List<SBQQ__Quote__c> existingQuotes = [
                SELECT Id, SBQQ__Opportunity2__c, SBQQ__Status__c, Estimation_Number__c,
                       SBQQ__Opportunity2__r.Name, SBQQ__Primary__c, SBQQ__PricebookId__c
                FROM SBQQ__Quote__c
                WHERE Estimation_Number__c = :quoteReq.estimationNumber 
                LIMIT 1
            ];
            
            if (existingQuotes.isEmpty()) {
                // Use Case 1: Create New Quote
                return createNewQuote(quoteReq, opp, res);
            } else {
                SBQQ__Quote__c existingQuote = existingQuotes[0];
                
                if (existingQuote.SBQQ__Opportunity2__c != quoteReq.opportunityId) {
                    // Use Case 2: Different Opportunity Reference
                    return updateQuoteOpportunity(existingQuote, quoteReq, opp, res);
                } else {
                    // Use Case 3: Same Opportunity - Update Quote
                    return updateExistingQuote(existingQuote, quoteReq, opp, res);
                }
            }
            
        } catch (Exception e) {
            System.debug('Error in createOrUpdateQuote: ' + e.getMessage() + '\n' + e.getStackTraceString());
            return createErrorResponse('Internal server error: ' + e.getMessage(), res, 500);
        }
    }
    
    // Use Case 1: Create New Quote
    private static QuoteResponse createNewQuote(QuoteRequest quoteReq, Opportunity opp, RestResponse res) {
        try {
            // VALIDATION: Check if Opportunity is closed
            if (opp.IsClosed) {
                return createErrorResponse(
                    'Cannot create quote. Opportunity is closed (Stage: ' + opp.StageName + ')', 
                    res, 
                    400
                );
            }
            
            // Create Location first
            Locations__c location = createLocationFromRequest(quoteReq, opp.AccountId);
            Id locationId = null;
            if (location.Id == null) {
                insert location;
                locationId = location.Id;
            } else {
                locationId = location.Id;
            }
            
            // Get Pricebook
            Id pricebookId = opp.Pricebook2Id;
            if (pricebookId == null) {
                List<Pricebook2> standardPricebooks = [
                    SELECT Id 
                    FROM Pricebook2 
                    WHERE IsStandard = true 
                    LIMIT 1
                ];
                if (!standardPricebooks.isEmpty()) {
                    pricebookId = standardPricebooks[0].Id;
                } else {
                    return createErrorResponse('No pricebook found', res, 500);
                }
            }
            
            // Create Quote using SBQQ fields
            SBQQ__Quote__c newQuote = new SBQQ__Quote__c();
            newQuote.SBQQ__Opportunity2__c = opp.Id;
            newQuote.SBQQ__Account__c = opp.AccountId;
            newQuote.SBQQ__Status__c = 'Draft';
            newQuote.SBQQ__Primary__c = true;
            newQuote.SBQQ__PricebookId__c = pricebookId;
            newQuote.SBQQ__PriceBook__c = pricebookId;
            newQuote.Estimation_Number__c = quoteReq.estimationNumber;
            
            // Set subscription term
            Integer termInMonths = 60; // default 5 years
            if (String.isNotBlank(quoteReq.contractTerm)) {
                String years = quoteReq.contractTerm.replaceAll('[^0-9]', '');
                if (String.isNotBlank(years)) {
                    termInMonths = Integer.valueOf(years) * 12;
                }
            }
            newQuote.SBQQ__SubscriptionTerm__c = termInMonths;
            newQuote.SBQQ__StartDate__c = System.today();
            newQuote.SBQQ__ExpirationDate__c = System.today().addDays(60);
            
            insert newQuote;
            
            System.debug('Quote created successfully: ' + newQuote.Id);
            
            // Process line items asynchronously - SAME AS CSVQuoteProcessor
            if (quoteReq.quoteLineItems != null && !quoteReq.quoteLineItems.isEmpty()) {
                String lineItemsJSON = JSON.serialize(quoteReq.quoteLineItems);
                String discountsJSON = quoteReq.discountConfiguration != null ? 
                    JSON.serialize(quoteReq.discountConfiguration) : null;
                
                processQuoteLineItemsAsync(
                    newQuote.Id, 
                    lineItemsJSON, 
                    locationId, 
                    opp.AccountId, 
                    pricebookId, 
                    discountsJSON,
                    termInMonths
                );
            }
            
            res.statusCode = 201;
            return new QuoteResponse(
                'success', 
                'Quote created successfully. Line items are being processed.', 
                newQuote.Id
            );
            
        } catch (Exception e) {
            System.debug('Error creating quote: ' + e.getMessage());
            return createErrorResponse('Failed to create quote: ' + e.getMessage(), res, 500);
        }
    }
    
    // Use Case 2: Update Quote Opportunity Reference
    private static QuoteResponse updateQuoteOpportunity(
        SBQQ__Quote__c existingQuote,
        QuoteRequest quoteReq,
        Opportunity newOpp,
        RestResponse res
    ) {
        try {
            // VALIDATION: Check if new Opportunity is closed
            if (newOpp.IsClosed) {
                return createErrorResponse(
                    'Cannot update quote. New opportunity is closed (Stage: ' + newOpp.StageName + ')',
                    res, 400
                );
            }
            
            // VALIDATION: Check the old opportunity as well
            List<Opportunity> oldOpportunities = [
                SELECT Id, StageName, IsClosed
                FROM Opportunity
                WHERE Id = :existingQuote.SBQQ__Opportunity2__c
                LIMIT 1
            ];
            if (!oldOpportunities.isEmpty() && oldOpportunities[0].IsClosed) {
                return createErrorResponse(
                    'Cannot update quote. Current opportunity is closed (Stage: ' + oldOpportunities[0].StageName + ')',
                    res, 400
                );
            }
            
            // STEP 1: Uncheck Primary to bypass the standard field filter validation
            if(existingQuote.SBQQ__Primary__c = true){ 
            existingQuote.SBQQ__Primary__c = false;
            update existingQuote;
            }
            System.debug('Step 1: Unchecked Primary on quote: ' + existingQuote.Id);
            
            // STEP 2: Update Opportunity reference and Account
            existingQuote.SBQQ__Opportunity2__c = quoteReq.opportunityId;
            existingQuote.SBQQ__Account__c = newOpp.AccountId;
            existingQuote.SBQQ__Primary__c = true;
            update existingQuote;
            System.debug('Step 2: Updated Opportunity reference on quote: ' + existingQuote.Id);
                                    
            // Handle location
            Locations__c location = createLocationFromRequest(quoteReq, newOpp.AccountId);
            Id locationId = null;
            if (location.Id == null) {
                insert location;
                locationId = location.Id;
            } else {
                locationId = location.Id;
            }
            
            // Delete existing quote lines
            List<SBQQ__QuoteLine__c> existingLines = [
                SELECT Id FROM SBQQ__QuoteLine__c
                WHERE SBQQ__Quote__c = :existingQuote.Id
            ];
            if (!existingLines.isEmpty()) {
                delete existingLines;
                System.debug('Deleted ' + existingLines.size() + ' existing quote lines');
            }
            
            // Process line items asynchronously
            if (quoteReq.quoteLineItems != null && !quoteReq.quoteLineItems.isEmpty()) {
                String lineItemsJSON = JSON.serialize(quoteReq.quoteLineItems);
                String discountsJSON = quoteReq.discountConfiguration != null
                    ? JSON.serialize(quoteReq.discountConfiguration)
                    : null;
                
                Integer termInMonths = 60;
                if (String.isNotBlank(quoteReq.contractTerm)) {
                    String years = quoteReq.contractTerm.replaceAll('[^0-9]', '');
                    if (String.isNotBlank(years)) {
                        termInMonths = Integer.valueOf(years) * 12;
                    }
                }
                
                processQuoteLineItemsAsync(
                    existingQuote.Id,
                    lineItemsJSON,
                    locationId,
                    newOpp.AccountId,
                    existingQuote.SBQQ__PricebookId__c,
                    discountsJSON,
                    termInMonths
                );
            }
            
            res.statusCode = 200;
            return new QuoteResponse(
                'success',
                'Quote opportunity reference has been updated',
                existingQuote.Id
            );
            
        } catch (Exception e) {
            System.debug('Error in updateQuoteOpportunity: ' + e.getMessage());
            return createErrorResponse('Failed to update quote opportunity: ' + e.getMessage(), res, 500);
        }
    }
    
    // Use Case 3: Update Existing Quote
    private static QuoteResponse updateExistingQuote(
        SBQQ__Quote__c existingQuote, 
        QuoteRequest quoteReq, 
        Opportunity opp, 
        RestResponse res
    ) {
        try {
            // VALIDATION 1: Check if Opportunity is closed
            if (opp.IsClosed) {
                return createErrorResponse(
                    'Cannot update quote. Opportunity is closed (Stage: ' + opp.StageName + ')', 
                    res, 
                    400
                );
            }
            
            // VALIDATION 2: Check if Quote is approved
            if (existingQuote.SBQQ__Status__c == 'Approved') {
                return createErrorResponse(
                    'This estimate/quote is approved in salesforce and cannot be modified', 
                    res, 
                    400
                );
            }
            
            // Delete existing quote lines
            List<SBQQ__QuoteLine__c> existingLines = [
                SELECT Id 
                FROM SBQQ__QuoteLine__c 
                WHERE SBQQ__Quote__c = :existingQuote.Id
            ];
            
            if (!existingLines.isEmpty()) {
                delete existingLines;
                System.debug('Deleted ' + existingLines.size() + ' existing quote lines');
            }
            
            // Update location if needed
            Locations__c location = createLocationFromRequest(quoteReq, opp.AccountId);
            Id locationId = null;
            if (location.Id == null) {
                insert location;
                locationId = location.Id;
            } else {
                locationId = location.Id;
            }
            
            // Update quote fields
            Integer termInMonths = 60;
            if (String.isNotBlank(quoteReq.contractTerm)) {
                String years = quoteReq.contractTerm.replaceAll('[^0-9]', '');
                if (String.isNotBlank(years)) {
                    termInMonths = Integer.valueOf(years) * 12;
                }
            }
            existingQuote.SBQQ__SubscriptionTerm__c = termInMonths;
            existingQuote.SBQQ__Primary__c = true;
            
            update existingQuote;
            
            System.debug('Quote updated successfully');
            
            // Get pricebook
            Id pricebookId = existingQuote.SBQQ__PricebookId__c;
            if (pricebookId == null) {
                List<Pricebook2> standardPricebooks = [
                    SELECT Id 
                    FROM Pricebook2 
                    WHERE IsStandard = true 
                    LIMIT 1
                ];
                if (!standardPricebooks.isEmpty()) {
                    pricebookId = standardPricebooks[0].Id;
                }
            }
            
            // Process line items asynchronously
            if (quoteReq.quoteLineItems != null && !quoteReq.quoteLineItems.isEmpty()) {
                String lineItemsJSON = JSON.serialize(quoteReq.quoteLineItems);
                String discountsJSON = quoteReq.discountConfiguration != null ? 
                    JSON.serialize(quoteReq.discountConfiguration) : null;
                
                processQuoteLineItemsAsync(
                    existingQuote.Id, 
                    lineItemsJSON, 
                    locationId, 
                    opp.AccountId, 
                    pricebookId, 
                    discountsJSON,
                    termInMonths
                );
            }
            
            res.statusCode = 200;
            return new QuoteResponse(
                'success', 
                'Quote updated successfully. Line items are being processed.', 
                existingQuote.Id
            );
            
        } catch (Exception e) {
            System.debug('Error in updateExistingQuote: ' + e.getMessage());
            return createErrorResponse('Failed to update quote: ' + e.getMessage(), res, 500);
        }
    }
    
    // @future method to process line items asynchronously
   @future
    private static void processQuoteLineItemsAsync(
        Id quoteId, 
        String lineItemsJSON, 
        Id locationId, 
        Id accountId, 
        Id pricebookId, 
        String discountsJSON, 
        Integer subscriptionTerm
    ) {
        try {
            // Deserialize the JSON back to objects
            List<QuoteLineItemRequest> lineItemRequests = 
                (List<QuoteLineItemRequest>) JSON.deserialize(lineItemsJSON, List<QuoteLineItemRequest>.class);
            
            Map<String, Decimal> discounts = new Map<String, Decimal>();
            if (String.isNotBlank(discountsJSON)) {
                DiscountInfo discountInfo = (DiscountInfo) JSON.deserialize(discountsJSON, DiscountInfo.class);
                discounts.put('FABRIC', discountInfo.fabricDiscount);
                discounts.put('CLOUD', discountInfo.cloudManagementDiscount);
                discounts.put('AUTONOMOUS', discountInfo.autonomousOpsDiscount);
                discounts.put('SECURITY', discountInfo.coreSecurityDiscount);
                discounts.put('Add-Ons', discountInfo.premiumAddOnsDiscount);
                discounts.put('Design', discountInfo.serviceDesignActivationDiscount);
                discounts.put('Professional', discountInfo.professionalServicesDiscount);
            }
            
            // CRITICAL: Convert to CSVProductData with proper separation
            ConvertedData convertedData = convertToCSVProductData(lineItemRequests);
            
            // Call the SAME method as CSVQuoteProcessor
            createQuoteLinesViaCPQ(
                quoteId, 
                convertedData.productsToAdd,
                convertedData.allCapturedData,
                locationId, 
                accountId, 
                pricebookId, 
                discounts, 
                subscriptionTerm
            );
            
            System.debug('Quote line items processed successfully for Quote: ' + quoteId);
            
        } catch (Exception e) {
            System.debug('Error in processQuoteLineItemsAsync: ' + e.getMessage() + '\n' + e.getStackTraceString());
        }
    }
    
    // ================================
    // CRITICAL: SAME LOGIC AS CSVQuoteProcessor
    // Returns both productsToAdd and allCapturedData
    // ================================
    private static ConvertedData convertToCSVProductData(List<QuoteLineItemRequest> lineItemRequests) {
        // Step 1: Aggregate duplicates
        Map<String, CSVProductData> aggregatedMap = new Map<String, CSVProductData>();
        
        for (QuoteLineItemRequest item : lineItemRequests) {
            String sku = item.sku.toUpperCase();
            
            if (aggregatedMap.containsKey(sku)) {
                // AGGREGATE: sum quantities and prices, combine descriptions
                CSVProductData existing = aggregatedMap.get(sku);
                existing.quantity += item.quantity;
                existing.price += item.annualListPrice;
                
                // Combine descriptions if different
                if (!existing.description.contains(item.description)) {
                    existing.description += '; ' + item.description;
                }
                
                // Keep the first Service Type if multiple exist
                if (String.isBlank(existing.serviceType) && String.isNotBlank(item.serviceType)) {
                    existing.serviceType = item.serviceType;
                }
                
                System.debug('Aggregated duplicate SKU: ' + sku + 
                             ', Total Qty: ' + existing.quantity + 
                             ', Total Price: ' + existing.price);
            } else {
                CSVProductData csvProd = new CSVProductData();
                csvProd.sku = sku;
                csvProd.description = item.description;
                csvProd.quantity = item.quantity;
                csvProd.price = item.annualListPrice;
                csvProd.serviceType = item.serviceType;  // NEW: Capture Service Type from JSON
                aggregatedMap.put(sku, csvProd);
            }
        }
        
        // Step 2: Get child SKUs to exclude from CPQ add (SAME AS CSVQuoteProcessor)
        Set<String> childSkus = getAllBundleChildSkus();
        childSkus.add('NAAS-ACCESS');
        
        // Step 3: Build final product list EXCLUDING child SKUs (for CPQ add only)
        List<CSVProductData> productsToAdd = new List<CSVProductData>();
        for (CSVProductData csvProd : aggregatedMap.values()) {
            if (!childSkus.contains(csvProd.sku)) {
                productsToAdd.add(csvProd);
            }
        }
        
        // Step 4: Keep ALL data including children (for update step)
        List<CSVProductData> allCapturedData = new List<CSVProductData>(aggregatedMap.values());
        
        System.debug('Products to add to CPQ: ' + productsToAdd.size());
        System.debug('Total captured data (including children): ' + allCapturedData.size());
        
        ConvertedData result = new ConvertedData();
        result.productsToAdd = productsToAdd;
        result.allCapturedData = allCapturedData;
        return result;
    }
    
    // ================================
    // NEW: Get Product Type Map from Product2
    // ================================
    private static Map<String, String> getProductTypeMap() {
        try {
            Map<String, String> productTypeMap = new Map<String, String>();
            
            for (Product2 prod : [
                SELECT ProductCode, Product_Type__c
                FROM Product2
                WHERE ProductCode != null AND Product_Type__c != null
            ]) {
                if (String.isNotBlank(prod.ProductCode)) {
                    productTypeMap.put(prod.ProductCode.toUpperCase(), prod.Product_Type__c);
                }
            }
            
            System.debug('Product Type Map loaded with ' + productTypeMap.size() + ' entries');
            return productTypeMap;
            
        } catch (Exception e) {
            System.debug('Error in getProductTypeMap: ' + e.getMessage());
            return new Map<String, String>();
        }
    }
    
    // ================================
    // SAME METHOD AS CSVQuoteProcessor with allCapturedData parameter
    // ================================
    private static void createQuoteLinesViaCPQ(
        Id quoteId,
        List<CSVProductData> csvProducts,
        List<CSVProductData> allCapturedData, 
        Id locationId,
        Id accountId,
        Id pricebookId,
        Map<String, Decimal> discounts,
        Integer subscriptionTerm
    ) {
        try {
            SBQQ__Quote__c quote = [
                SELECT Id, SBQQ__PricebookId__c, SBQQ__Account__c,
                SBQQ__StartDate__c, SBQQ__SubscriptionTerm__c
                FROM SBQQ__Quote__c
                WHERE Id = :quoteId
            ];
            
            // Add NAAS-ACCESS
            CSVProductData naas = new CSVProductData();
            naas.sku = 'NAAS-ACCESS';
            naas.description = 'NAAS Access';
            naas.quantity = 1;
            naas.price = 0;
            csvProducts.add(naas);
            allCapturedData.add(naas);
            
            Map<String, Product2> productMap = new Map<String, Product2>();
            for (Product2 p : [
                SELECT Id, ProductCode
                FROM Product2
                WHERE ProductCode != null
            ]) {
                productMap.put(p.ProductCode.toUpperCase(), p);
            }
            
            Map<String, CSVProductData> csvDataMap = new Map<String, CSVProductData>();
            for (CSVProductData csvProd : allCapturedData) {
                csvDataMap.put(csvProd.sku, csvProd);
            }
            
            List<Id> productIds = new List<Id>();
            for (CSVProductData csvProd : csvProducts) {
                if (productMap.containsKey(csvProd.sku)) {
                    productIds.add(productMap.get(csvProd.sku).Id);
                }
            }
            
            if (productIds.isEmpty()) {
                return;
            }
            
            String quoteJSON = SBQQ.ServiceRouter.read('SBQQ.QuoteAPI.QuoteReader', quoteId);
            
            List<String> productJSONList = new List<String>();
            for (Id productId : productIds) {
                String productJSON = SBQQ.ServiceRouter.load(
                    'SBQQ.ProductAPI.ProductLoader',
                    productId,
                    '{"pricebookId":"' + pricebookId + '","currencyCode":"USD"}'
                );
                productJSONList.add(productJSON);
            }
            
            String allProductsJSON = '[' + String.join(productJSONList, ',') + ']';
            
            String updatedQuoteJSON = SBQQ.ServiceRouter.load(
                'SBQQ.QuoteAPI.QuoteProductAdder',
                null,
                '{"quote":' + quoteJSON + ',"products":' + allProductsJSON + ',"ignoreCalculate":true}'
            );
            
            Map<String, Object> quoteModelTemp = (Map<String, Object>) JSON.deserializeUntyped(updatedQuoteJSON);
            List<Object> lineItemsTemp = (List<Object>) quoteModelTemp.get('lineItems');
            
            if (lineItemsTemp != null && !lineItemsTemp.isEmpty()) {
                for (Object lineItemObj : lineItemsTemp) {
                    Map<String, Object> lineItem = (Map<String, Object>) lineItemObj;
                    Map<String, Object> record = (Map<String, Object>) lineItem.get('record');
                    
                    if (!record.containsKey('Account__c') || record.get('Account__c') == null) {
                        record.put('Account__c', accountId);
                    }
                }
                updatedQuoteJSON = JSON.serialize(quoteModelTemp);
            }
            
            SBQQ.ServiceRouter.save('SBQQ.QuoteAPI.QuoteSaver', updatedQuoteJSON);
            
            // Update quote lines with data - uses csvDataMap which has ALL data including children
            updateQuoteLinesFromData(quoteId, csvDataMap, locationId, accountId, discounts, quote);
            
        } catch (Exception e) {
            System.debug('Error in createQuoteLinesViaCPQ: ' + e.getMessage());
            throw e;
        }
    }
    
    // ================================
    // SAME METHOD AS CSVQuoteProcessor
    // Uses csvDataMap which contains ALL SKUs including children
    // ================================
    private static void updateQuoteLinesFromData(
        Id quoteId,
        Map<String, CSVProductData> csvDataMap,
        Id locationId,
        Id accountId,
        Map<String, Decimal> discounts,
        SBQQ__Quote__c quote
    ) {
        try {
            
            String quoteModelJSON = SBQQ.ServiceRouter.read('SBQQ.QuoteAPI.QuoteReader', quoteId);
            Map<String, Object> quoteModel = (Map<String, Object>) JSON.deserializeUntyped(quoteModelJSON);
            List<Object> lineItems = (List<Object>) quoteModel.get('lineItems');
            
            if (lineItems == null || lineItems.isEmpty()) {
                System.debug('No line items found');
                return;
            }
            
            // STEP 1: Build child SKU sets (SAME AS CSVQuoteProcessor)
            Map<String, Boolean> naasChildrenMap = getChildProductSkusWithBundleFlag('NAAS-ACCESS');
            Set<String> naasDirectChildSkus = naasChildrenMap.keySet();
            
            Map<String, Set<String>> nestedBundleChildrenMap = new Map<String, Set<String>>();
            for (String childSku : naasChildrenMap.keySet()) {
                if (naasChildrenMap.get(childSku)) {
                    Map<String, Boolean> nestedChildrenMap = getChildProductSkusWithBundleFlag(childSku);
                    nestedBundleChildrenMap.put(childSku, nestedChildrenMap.keySet());
                }
            }
            
            Set<String> allNaasChildSkus = new Set<String>();
            allNaasChildSkus.addAll(naasDirectChildSkus);
            for (String bundleSku : nestedBundleChildrenMap.keySet()) {
                allNaasChildSkus.addAll(nestedBundleChildrenMap.get(bundleSku));
            }
            
            Date startDate = quote.SBQQ__StartDate__c;
            Integer subscriptionTerm = quote.SBQQ__SubscriptionTerm__c != null ?
                Integer.valueOf(quote.SBQQ__SubscriptionTerm__c) : 60;
            Date endDate = startDate != null ? startDate.addMonths(subscriptionTerm) : null;
            
            Map<String, String> productFamilyMap = getProductFamilyMap();
            Map<String, String> productTypeMap = getProductTypeMap();
            
            Integer lineCounter = 0;
            
            // STEP 2: Update all lines with data (SAME AS CSVQuoteProcessor)
            // csvDataMap contains ALL SKUs including children, so child lines will get updated
            for (Object lineItemObj : lineItems) {
                lineCounter++;
                Map<String, Object> lineItem = (Map<String, Object>) lineItemObj;
                Map<String, Object> record = (Map<String, Object>) lineItem.get('record');
                
                String productCode = (String) record.get('SBQQ__ProductCode__c');
                if (String.isBlank(productCode)) continue;
                productCode = productCode.toUpperCase();
                
                System.debug('Processing Line #' + lineCounter + ': ' + productCode);
                
                String description = csvDataMap.containsKey(productCode) ?
                    csvDataMap.get(productCode).description : '';
                String descLower = description.toLowerCase();
                String productFamily = productFamilyMap.get(productCode);
                
                // NEW: Get Product Type from Product2
                String productType = productTypeMap.get(productCode);
                
                // NEW: Get Service Type from JSON
                String serviceType = csvDataMap.containsKey(productCode) ?
                    csvDataMap.get(productCode).serviceType : null;
                
                Decimal discountPercent = 0;
                if (productFamily == 'Access Point' || productFamily == 'Switches') {
                    discountPercent = discounts.get('FABRIC') != null ? discounts.get('FABRIC') : 0;
                } else if (descLower.contains('cloud management')) {
                    discountPercent = discounts.get('CLOUD') != null ? discounts.get('CLOUD') : 0;
                } else if (descLower.contains('autonomous ops')) {
                    discountPercent = discounts.get('AUTONOMOUS') != null ? discounts.get('AUTONOMOUS') : 0;
                } else if (descLower.contains('trust core security')) {
                    discountPercent = discounts.get('SECURITY') != null ? discounts.get('SECURITY') : 0;
                } else if (descLower.contains('dhcp') || descLower.contains('radius') ||
                           descLower.contains('guest service') || descLower.contains('add-on')) {
                               discountPercent = discounts.get('Add-Ons') != null ? discounts.get('Add-Ons') : 0;
                           } else if (descLower.contains('design') && descLower.contains('activation')) {
                               discountPercent = discounts.get('Design') != null ? discounts.get('Design') : 0;
                           } else if (productFamily == 'Professional Services') {
                               discountPercent = discounts.get('Professional') != null ? discounts.get('Professional') : 0;
                           }
                
                // CRITICAL: Check if we have data for this product (including children!)
                if (!csvDataMap.containsKey(productCode)) continue;
                
                CSVProductData csv = csvDataMap.get(productCode);
                
                // Set prices for non-bundle lines (skip NAAS-ACCESS and nested bundles)
                if (productCode != 'NAAS-ACCESS' && !nestedBundleChildrenMap.containsKey(productCode)) {
                    record.put('ACV_Price__c', csv.price);
                    if (subscriptionTerm != null && csv.price != null) {
                        record.put('TCV_Price__c', csv.price * (subscriptionTerm / 12));
                    }
                }
                
                // Set quantity, location, account, description for ALL lines (including children)
                record.put('SBQQ__Quantity__c', csv.quantity);
                record.put('Locations__c', locationId);
                record.put('Account__c', accountId);
                record.put('SBQQ__Description__c', csv.description);
                
                // NEW: Set Product Type (from Product2)
                if (String.isNotBlank(productType)) {
                    record.put('Product_Type__c', productType);
                    System.debug('  Setting Product Type: ' + productType);
                }
                
                // NEW: Set Service Type (from JSON)
                if (String.isNotBlank(serviceType)) {
                    record.put('Service_Type__c', serviceType);
                    System.debug('  Setting Service Type: ' + serviceType);
                }
                
                if (startDate != null) record.put('SBQQ__StartDate__c', String.valueOf(startDate));
                if (endDate != null) record.put('SBQQ__EndDate__c', String.valueOf(endDate));
                if (subscriptionTerm != null) record.put('SBQQ__SubscriptionTerm__c', subscriptionTerm);
                if (discountPercent > 0) record.put('SBQQ__Discount__c', discountPercent);
                
                System.debug('  Line updated successfully');
            }
            
            // STEP 3: Calculate rollups (SAME AS CSVQuoteProcessor)
            Decimal naasACV = 0;
            Decimal naaTCV = 0;
            Map<String, Decimal> nestedBundleACV = new Map<String, Decimal>();
            Map<String, Decimal> nestedBundleTCV = new Map<String, Decimal>();
            Map<String, Decimal> nestedBundleQty = new Map<String, Decimal>();
            
            for (String bundleSku : nestedBundleChildrenMap.keySet()) {
                nestedBundleACV.put(bundleSku, 0);
                nestedBundleTCV.put(bundleSku, 0);
                nestedBundleQty.put(bundleSku, 0);
            }
            
            for (Object lineItemObj : lineItems) {
                Map<String, Object> lineItem = (Map<String, Object>) lineItemObj;
                Map<String, Object> record = (Map<String, Object>) lineItem.get('record');
                
                String productCode = (String) record.get('SBQQ__ProductCode__c');
                if (String.isBlank(productCode)) continue;
                productCode = productCode.toUpperCase();
                
                if (productCode == 'NAAS-ACCESS') continue;
                if (nestedBundleChildrenMap.containsKey(productCode)) continue;
                if (!allNaasChildSkus.contains(productCode)) continue;
                
                Decimal acv = record.containsKey('ACV_Price__c') && record.get('ACV_Price__c') != null ?
                    Decimal.valueOf(String.valueOf(record.get('ACV_Price__c'))) : 0;
                Decimal qty = record.containsKey('SBQQ__Quantity__c') && record.get('SBQQ__Quantity__c') != null ?
                    Decimal.valueOf(String.valueOf(record.get('SBQQ__Quantity__c'))) : 1;
                
                Decimal effectiveACV = acv;
                Decimal effectiveTCV = subscriptionTerm < 12 ? effectiveACV :
                effectiveACV * (subscriptionTerm / 12);
                
                naasACV += effectiveACV;
                naaTCV += effectiveTCV;
                
                for (String bundleSku : nestedBundleChildrenMap.keySet()) {
                    if (nestedBundleChildrenMap.get(bundleSku).contains(productCode)) {
                        nestedBundleACV.put(bundleSku, nestedBundleACV.get(bundleSku) + effectiveACV);
                        nestedBundleTCV.put(bundleSku, nestedBundleTCV.get(bundleSku) + effectiveTCV);
                        nestedBundleQty.put(bundleSku, nestedBundleQty.get(bundleSku) + qty);
                        break;
                    }
                }
            }
            
            // STEP 4: Set rollup values (SAME AS CSVQuoteProcessor)
            for (Object lineItemObj : lineItems) {
                Map<String, Object> lineItem = (Map<String, Object>) lineItemObj;
                Map<String, Object> record = (Map<String, Object>) lineItem.get('record');
                
                String productCode = (String) record.get('SBQQ__ProductCode__c');
                if (String.isBlank(productCode)) continue;
                productCode = productCode.toUpperCase();
                
                if (productCode == 'NAAS-ACCESS') {
                    record.put('ACV_Price__c', naasACV);
                    record.put('TCV_Price__c', naaTCV);
                }
                
                if (nestedBundleChildrenMap.containsKey(productCode)) {
                    record.put('ACV_Price__c', nestedBundleACV.get(productCode));
                    record.put('TCV_Price__c', nestedBundleTCV.get(productCode));
                    record.put('SBQQ__Quantity__c', nestedBundleQty.get(productCode));
                }
            }
            
            // STEP 5: Save (SAME AS CSVQuoteProcessor)
            String updatedQuoteJSON = JSON.serialize(quoteModel);
            SBQQ.ServiceRouter.save('SBQQ.QuoteAPI.QuoteSaver', updatedQuoteJSON);
            
        } catch (Exception e) {
            System.debug('EXCEPTION in updateQuoteLinesFromData: ' + e.getMessage());
            throw e;
        }
    }
    
    // Helper: Create Location from Request
    private static Locations__c createLocationFromRequest(QuoteRequest quoteReq, Id accountId) {
        String siteName = quoteReq.siteInformation.siteName;
        String siteAddress = quoteReq.siteInformation.siteAddress;
        
        // Check for existing location
        List<Locations__c> existingLocations = new List<Locations__c>();
        
        if (String.isNotBlank(siteAddress) || String.isNotBlank(siteName)) {
            String query = 'SELECT Id, Name, Address__Street__s, Sq_ft_per_Floor__c, ' +
                'Building_Type__c, Account__c ' +
                'FROM Locations__c ' +
                'WHERE Account__c = :accountId AND (';
            
            List<String> conditions = new List<String>();
            
            if (String.isNotBlank(siteAddress) && String.isNotBlank(siteName)) {
                conditions.add('(Address__Street__s = :siteAddress AND Name = :siteName)');
            }
            if (String.isNotBlank(siteAddress)) {
                conditions.add('Address__Street__s = :siteAddress');
            }
            if (String.isNotBlank(siteName)) {
                conditions.add('Name = :siteName');
            }
            
            query += String.join(conditions, ' OR ') + ') LIMIT 1';
            existingLocations = Database.query(query);
        }
        
        if (!existingLocations.isEmpty()) {
            return existingLocations[0];
        }
        
        // Parse square footage
        Decimal squareFootage = null;
        if (String.isNotBlank(quoteReq.siteInformation.squareFootage)) {
            String numStr = quoteReq.siteInformation.squareFootage.replaceAll('[^0-9]', '');
            if (String.isNotBlank(numStr)) {
                squareFootage = Decimal.valueOf(numStr);
            }
        }
        
        // Create new location
        Locations__c loc = new Locations__c();
        loc.Account__c = accountId;
        loc.Name = siteName;
        loc.Country__c = 'United States';
        loc.Address__CountryCode__s = 'US';
        loc.Address__Street__s = siteAddress;
        loc.Building_Type__c = 'Enterprise Office';
        loc.Sq_ft_per_Floor__c = squareFootage;
        loc.Number_of_Floors__c = 2;
        loc.Floor__c = 'ALL';
        loc.Number_of_Closets_per_floor__c = 2;
        
        return loc;
    }
    
    // ================================
    // HELPER METHODS FROM CSVQuoteProcessor
    // ================================
    
    private static Set<String> getAllBundleChildSkus() {
        try {
            Set<String> allChildSkus = new Set<String>();
            Map<String, Boolean> naasChildrenMap = getChildProductSkusWithBundleFlag('NAAS-ACCESS');
            
            for (String childSku : naasChildrenMap.keySet()) {
                allChildSkus.add(childSku);
                
                if (naasChildrenMap.get(childSku)) {
                    Map<String, Boolean> nestedChildren = getChildProductSkusWithBundleFlag(childSku);
                    allChildSkus.addAll(nestedChildren.keySet());
                }
            }
            
            return allChildSkus;
            
        } catch (Exception e) {
            System.debug('Error in getAllBundleChildSkus: ' + e.getMessage());
            return new Set<String>();
        }
    }
    
    private static Map<String, Boolean> getChildProductSkusWithBundleFlag(String parentSku) {
        try {
            Map<String, Boolean> childSkuMap = new Map<String, Boolean>();
            
            List<Product2> parents = [
                SELECT Id
                FROM Product2
                WHERE ProductCode = :parentSku
                LIMIT 1
            ];
            
            if (parents.isEmpty()) {
                return childSkuMap;
            }
            
            List<SBQQ__ProductOption__c> options = [
                SELECT SBQQ__OptionalSKU__r.ProductCode, 
                SBQQ__OptionalSKU__r.SBQQ__ConfigurationType__c
                FROM SBQQ__ProductOption__c
                WHERE SBQQ__ConfiguredSKU__c = :parents[0].Id
                AND SBQQ__OptionalSKU__r.ProductCode != null
            ];
            
            for (SBQQ__ProductOption__c option : options) {
                String childSku = option.SBQQ__OptionalSKU__r.ProductCode.toUpperCase();
                String configurationType = option.SBQQ__OptionalSKU__r.SBQQ__ConfigurationType__c;
                Boolean isBundle = (configurationType == 'Allowed' || configurationType == 'Required');
                childSkuMap.put(childSku, isBundle);
            }
            
            return childSkuMap;
            
        } catch (Exception e) {
            System.debug('Error in getChildProductSkusWithBundleFlag: ' + e.getMessage());
            return new Map<String, Boolean>();
        }
    }
    
    private static Map<String, String> getProductFamilyMap() {
        try {
            Map<String, String> familyMap = new Map<String, String>();
            
            for (Product2 prod : [
                SELECT ProductCode, Family
                FROM Product2
                WHERE ProductCode != null
            ]) {
                if (String.isNotBlank(prod.ProductCode)) {
                    familyMap.put(prod.ProductCode.toUpperCase(), prod.Family);
                }
            }
            
            return familyMap;
            
        } catch (Exception e) {
            System.debug('Error in getProductFamilyMap: ' + e.getMessage());
            return new Map<String, String>();
        }
    }
    
    // Create error response
    private static QuoteResponse createErrorResponse(String message, RestResponse res, Integer statusCode) {
        res.statusCode = statusCode;
        return new QuoteResponse('error', message, null);
    }
    
    // ================================
    // WRAPPER CLASSES
    // ================================
    
    global class QuoteRequest {
        public String opportunityId;
        public String estimationNumber;
        public String estimationDate;
        public String contractTerm;
        public String design;
        public Integer coreEndpoints;
        public CustomerInfo customer;
        public PreparedByInfo preparedBy;
        public SiteInfo siteInformation;
        public List<QuoteLineItemRequest> quoteLineItems;
        public AssumptionsInfo assumptions;
        public DiscountInfo discountConfiguration;
    }
    
    global class CustomerInfo {
        public String name;
        public String company;
        public String address;
    }
    
    global class PreparedByInfo {
        public String name;
        public String company;
        public String email;
        public String qdate;
    }
    
    global class SiteInfo {
        public String siteName;
        public String siteAddress;
        public String squareFootage;
        public Boolean serviceGuarantee;
        public Integer totalDevices;
    }
    
    global class QuoteLineItemRequest {
        public String sku;
        public String description;
        public String serviceType;
        public Integer quantity;
        public Decimal annualListPrice;
    }
    
    global class AssumptionsInfo {
        public String contractDuration;
        public String squareFootage;
        public Integer numberOfUsers;
        public String spaceType;
        public String buildingType;
        public Integer totalDevices;
        public Integer endpoints;
        public Integer termMultiplier;
        public String serviceGuarantee;
    }
    
    global class DiscountInfo {
        public Decimal fabricDiscount;
        public Decimal cloudManagementDiscount;
        public Decimal autonomousOpsDiscount;
        public Decimal coreSecurityDiscount;
        public Decimal serviceGuaranteeDiscount;
        public Decimal premiumAddOnsDiscount;
        public Decimal serviceDesignActivationDiscount;
        public Decimal professionalServicesDiscount;
        public Decimal dealDiscount;
    }
    
    global class QuoteResponse {
        public String status;
        public String message;
        public String quoteId;
        
        public QuoteResponse(String status, String message, String quoteId) {
            this.status = status;
            this.message = message;
            this.quoteId = quoteId;
        }
    }
    
    // Inner class to match CSVQuoteProcessor structure
    private class CSVProductData {
        String sku;
        String description;
        Decimal quantity;
        Decimal price;
        String serviceType;
    }
    
    // Wrapper to return both lists
    private class ConvertedData {
        List<CSVProductData> productsToAdd; 
        List<CSVProductData> allCapturedData;  
    }
}