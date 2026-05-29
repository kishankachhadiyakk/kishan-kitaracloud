public with sharing class CSVQuoteProcessor {
    
    // ================================
    // ENTRY POINT FROM LWC
    // ================================
    @AuraEnabled
    public static Map<String, Object> processCSV(Id oppId, String documentId) {
        Map<String, Object> response = new Map<String, Object>();
        try {
            ContentVersion cv = [
                SELECT VersionData
                FROM ContentVersion
                WHERE ContentDocumentId = :documentId
                ORDER BY CreatedDate DESC
                LIMIT 1
            ];
            
            String csvContent = cv.VersionData.toString();
            List<String> lines = csvContent.replace('\r', '').split('\n');
            
            Map<String, String> quoteData = parseEstimationDetails(lines);
            String estimationNumber = quoteData.get('Estimation Number');
            
            List<Order> existingOrders = [
                SELECT Id, Order_Number_Custom__c, Status
                FROM Order
                WHERE OpportunityId = :oppId
                LIMIT 1
            ];
            
            if (!existingOrders.isEmpty()) {
                Order ord = existingOrders[0];
                String orgUrl = URL.getOrgDomainUrl().toExternalForm();
                String orderLink = orgUrl + '/' + ord.Id;
                
                response.put('success', false);
                response.put(
                    'errorMessage',
                    'An Order (<a href="' + orderLink + '" target="_blank">' + ord.Order_Number_Custom__c + '</a>) already exists for this Opportunity. Quote cannot be created.'
                );
                return response;
            }
            
            if (String.isNotBlank(estimationNumber)) {
                List<SBQQ__Quote__c> existingQuotes = [
                    SELECT Id, SBQQ__Opportunity2__c, SBQQ__Primary__c, SBQQ__Status__c,
                    Estimation_Number__c, SBQQ__Opportunity2__r.Name
                    FROM SBQQ__Quote__c
                    WHERE Estimation_Number__c = :estimationNumber
                    LIMIT 1
                ];
                
                if (!existingQuotes.isEmpty()) {
                    SBQQ__Quote__c existingQuote = existingQuotes[0];
                    
                    if (existingQuote.SBQQ__Status__c == 'Approved') {
                        response.put('success', false);
                        response.put('errorMessage', 'This estimate/quote is approved in Salesforce and cannot be modified');
                        return response;
                    }
                    
                    if (existingQuote.SBQQ__Opportunity2__c != oppId) {
                        
                        List<Order> ordersOnExistingQuoteOpp = [
                            SELECT Id, Order_Number_Custom__c
                            FROM Order
                            WHERE SBQQ__Quote__c = :existingQuote.Id
                            LIMIT 1
                        ];
                        
                        if (!ordersOnExistingQuoteOpp.isEmpty()) {
                            Order ord = ordersOnExistingQuoteOpp[0];
                            String orgUrl = URL.getOrgDomainUrl().toExternalForm();
                            String orderLink = orgUrl + '/' + ord.Id;
                            
                            response.put('success', false);
                            response.put('errorMessage', 'An Order (<a href="' + orderLink + '" target="_blank">' + ord.Order_Number_Custom__c + '</a>) already exists for the Opportunity linked to this Estimation Number. Quote cannot be reassigned.');
                            response.put('hasHtmlMessage', true); 
                            return response;
                        }
                        // Reassign opportunity using 3-step primary workaround
                        reassignQuoteOpportunity(existingQuote.Id, oppId);
                    }
                    
                    createFromCSVAsync(oppId, csvContent, existingQuote.Id);
                    response.put('success', true);
                    response.put('message', 'The existing quote is currently being updated. Please wait.');
                    return response;
                }
            }
            
            createFromCSVAsync(oppId, csvContent, null);
            response.put('success', true);
            response.put('message', 'Quote creation is currently in progress. Please wait.');
            
        } catch (Exception e) {
            NileException.logException(e);
            response.put('success', false);
            response.put('errorMessage', e.getMessage());
        }
        return response;
    }
    
    // ================================
    // FIX: Assignment-vs-comparison bug corrected (= true → == true)
    // ================================
    private static void reassignQuoteOpportunity(Id quoteId, Id newOppId) {
        try {
            Opportunity newOpp = [
                SELECT Id, AccountId 
                FROM Opportunity 
                WHERE Id = :newOppId 
                LIMIT 1
            ];
            
            SBQQ__Quote__c quote = [
                SELECT Id, SBQQ__Primary__c 
                FROM SBQQ__Quote__c 
                WHERE Id = :quoteId 
                LIMIT 1
            ];
            
            // STEP 1: Uncheck Primary to bypass standard field filter validation
            // FIX: was (quote.SBQQ__Primary__c = true) which is assignment, not comparison
            if (quote.SBQQ__Primary__c == true) {
                quote.SBQQ__Primary__c = false;
                update quote;
            }
            
            // STEP 2: Update Opportunity and Account while Primary is unchecked, then re-check Primary
            quote.SBQQ__Opportunity2__c = newOppId;
            quote.SBQQ__Account__c = newOpp.AccountId;
            quote.SBQQ__Primary__c = true;
            update quote;
            System.debug('Step 2: Updated Opportunity reference on quote: ' + quoteId);
            
        } catch (Exception e) {
            NileException.logException(e);
            throw e;
        }
    }
    
    // ================================
    // ASYNC PROCESSOR - ORCHESTRATES BUILD AND CREATE
    // FIX: All CSV data is parsed once here and passed explicitly through the call chain.
    //      Previously relied on the static variable allCapturedCSVData being set in
    //      parseCSVProducts() and then read in addQuoteLinesViaAPI(), which is fragile
    //      in @future context and caused blank quote lines in production.
    // ================================
    @future
    public static void createFromCSVAsync(Id oppId, String csvContent, Id existingQuoteId) {
        try {
            List<String> lines = csvContent.replace('\r', '').split('\n');
            
            // Parse discounts
            Map<String, Decimal> discounts = parseAppendixBDiscounts(lines);
            
            // Build and create location
            Locations__c location = buildLocationFromCSV(lines, oppId);
            Id locationId = createLocation(location);
            
            // FIX: Parse CSV products once here and build the full data map immediately,
            //      before any branching. This is the single source of truth passed downstream.
            List<CSVProductData> csvProducts = parseCSVProducts(lines);
            
            // Add NAAS-ACCESS here (was in createQuoteLines — moved up so csvDataMap is complete)
            CSVProductData naas = new CSVProductData();
            naas.sku = 'NAAS-ACCESS';
            naas.description = 'NAAS Access';
            naas.quantity = 1;
            naas.price = 0;
            csvProducts.add(naas);
            
            // FIX: Build the csvDataMap once, right here, and pass it explicitly.
            //      Previously this map was built inside addQuoteLinesViaAPI() from the
            //      static variable allCapturedCSVData, which was unreliable across
            //      method calls in @future context.
            Map<String, CSVProductData> csvDataMap = new Map<String, CSVProductData>();
            for (CSVProductData csvProd : csvProducts) {
                csvDataMap.put(csvProd.sku, csvProd);
            }
            
            System.debug('Total CSV Products parsed (incl. NAAS-ACCESS): ' + csvProducts.size());
            System.debug('csvDataMap keys: ' + csvDataMap.keySet());
            
            Map<String, String> productFamilyMap = getProductFamilyMap();
            
            // Build and create/update quote
            SBQQ__Quote__c quote;
            if (existingQuoteId != null) {
                quote = updateExistingQuote(existingQuoteId, locationId);
            } else {
                quote = buildQuoteFromCSV(oppId, lines, locationId);
                Id quoteId = createQuote(quote);
                quote.Id = quoteId;
            }
            
            // FIX: Pass csvProducts and csvDataMap explicitly instead of relying on
            //      static variable allCapturedCSVData
            createQuoteLines(quote.Id, csvProducts, csvDataMap, locationId, discounts);
            
        } catch (Exception e) {
            NileException.logException(e);
            System.debug('Error in createFromCSVAsync: ' + e.getMessage());
        }
    }
    
    // ================================
    // BUILD LOCATION FROM CSV
    // ================================
    private static Locations__c buildLocationFromCSV(List<String> lines, Id oppId) {
        try {
            Opportunity opp = [
                SELECT Id, AccountId
                FROM Opportunity
                WHERE Id = :oppId
            ];
            
            Id accountId = opp.AccountId;
            String siteName = 'Default Location';
            String siteAddress = null;
            Decimal squareFootage = null;
            String buildingType = 'Enterprise';
            
            Boolean inSiteInfo = false;
            Boolean inAppendixB = false;
            
            for (String line : lines) {
                line = line.trim();
                
                if (line.toUpperCase().contains('SITE INFORMATION')) {
                    inSiteInfo = true;
                    inAppendixB = false;
                    continue;
                }
                
                if (inSiteInfo && line.toUpperCase().contains('SKU INFORMATION')) {
                    inSiteInfo = false;
                }
                
                if (inSiteInfo && line.contains(',')) {
                    List<String> parts = splitCSVLine(line);
                    if (parts.size() < 2) continue;
                    
                    String key = parts[0].trim().replaceAll('"', '');
                    String val = parts[1].trim().replaceAll('"', '');
                    
                    if (String.isBlank(key) || String.isBlank(val)) continue;
                    
                    if (key.equalsIgnoreCase('Site Name')) {
                        siteName = val;
                    }
                    if (key.equalsIgnoreCase('Site Address')) {
                        siteAddress = val;
                    }
                    if (key.equalsIgnoreCase('Square Footage')) {
                        String numStr = val.replaceAll('[^0-9]', '');
                        if (String.isNotBlank(numStr)) {
                            squareFootage = Decimal.valueOf(numStr);
                        }
                    }
                }
                
                if (line.toUpperCase().contains('APPENDIX B')) {
                    inAppendixB = true;
                    inSiteInfo = false;
                    continue;
                }
                
                if (inAppendixB && line.contains(',')) {
                    List<String> parts = splitCSVLine(line);
                    if (parts.size() < 2) continue;
                    
                    String key = parts[0].trim().replaceAll('"', '');
                    String val = parts[1].trim().replaceAll('"', '');
                    
                    if (String.isBlank(key) || String.isBlank(val)) continue;
                    
                    if (key.equalsIgnoreCase('Space Type')) {
                        buildingType = val;
                    }
                    if (key.equalsIgnoreCase('Square Footage') && squareFootage == null) {
                        String numStr = val.replaceAll('[^0-9]', '');
                        if (String.isNotBlank(numStr)) {
                            squareFootage = Decimal.valueOf(numStr);
                        }
                    }
                }
            }
            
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
                System.debug('Existing location found: ' + existingLocations[0].Id);
                return existingLocations[0];
            }
            
            Locations__c loc = new Locations__c();
            loc.Account__c = accountId;
            loc.Name = siteName;
            loc.Address__CountryCode__s = 'US';
            loc.Address__Street__s = siteAddress;
            loc.Building_Type__c = buildingType;
            loc.Sq_ft_per_Floor__c = squareFootage;
            loc.Number_of_Floors__c = 2;
            loc.Floor__c = 'ALL';
            loc.Number_of_Closets_per_floor__c = 2;
            
            return loc;
            
        } catch (Exception e) {
            NileException.logException(e);
            throw e;
        }
    }
    
    // ================================
    // CREATE LOCATION
    // ================================
    private static Id createLocation(Locations__c location) {
        try {
            if (location.Id == null) {
                insert location;
                System.debug('New location created: ' + location.Id);
            } else {
                System.debug('Using existing location: ' + location.Id);
            }
            return location.Id;
        } catch (Exception e) {
            NileException.logException(e);
            throw e;
        }
    }
    
    // ================================
    // BUILD QUOTE FROM CSV
    // ================================
    private static SBQQ__Quote__c buildQuoteFromCSV(Id oppId, List<String> lines, Id locationId) {
        try {
            Opportunity opp = [
                SELECT Id, AccountId, Pricebook2Id
                FROM Opportunity
                WHERE Id = :oppId
            ];
            
            Map<String, String> quoteData = parseEstimationDetails(lines);
            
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
                    System.debug('Using standard pricebook: ' + pricebookId);
                } else {
                    throw new AuraHandledException('No pricebook found on opportunity and no standard pricebook exists');
                }
            } else {
                System.debug('Using opportunity pricebook: ' + pricebookId);
            }
            
            SBQQ__Quote__c q = new SBQQ__Quote__c();
            q.SBQQ__Opportunity2__c = opp.Id;
            q.SBQQ__Account__c = opp.AccountId;
            q.SBQQ__Status__c = 'Draft';
            q.SBQQ__Primary__c = true;
            q.SBQQ__PricebookId__c = pricebookId;
            q.SBQQ__PriceBook__c = pricebookId;
            q.SBQQ__SubscriptionTerm__c = 60;
            q.SBQQ__StartDate__c = System.today();
            q.SBQQ__ExpirationDate__c = System.today().addDays(60);
            q.Imported_Quote__c = true;
            
            if (quoteData.containsKey('Estimation Number')) {
                q.Estimation_Number__c = quoteData.get('Estimation Number');
            }
            
            if (quoteData.containsKey('Contract Term')) {
                String years = quoteData.get('Contract Term').replaceAll('[^0-9]', '');
                if (String.isNotBlank(years)) {
                    q.SBQQ__SubscriptionTerm__c = Integer.valueOf(years) * 12;
                }
            }
            
            return q;
            
        } catch (Exception e) {
            NileException.logException(e);
            throw e;
        }
    }
    
    // ================================
    // CREATE QUOTE
    // ================================
    private static Id createQuote(SBQQ__Quote__c quote) {
        try {
            insert quote;
            System.debug('New quote created: ' + quote.Id);
            return quote.Id;
        } catch (Exception e) {
            NileException.logException(e);
            throw e;
        }
    }
    
    // ================================
    // UPDATE EXISTING QUOTE
    // ================================
    private static SBQQ__Quote__c updateExistingQuote(Id existingQuoteId, Id locationId) {
        try {
            deleteAllQuoteLines(existingQuoteId);
            
            SBQQ__Quote__c quote = [
                SELECT Id, SBQQ__Opportunity2__c, SBQQ__Account__c, 
                SBQQ__PricebookId__c, SBQQ__StartDate__c, 
                SBQQ__SubscriptionTerm__c, SBQQ__Primary__c, Imported_Quote__c
                FROM SBQQ__Quote__c
                WHERE Id = :existingQuoteId
            ];
            
            Boolean needsUpdate = false;
            if (quote.SBQQ__Primary__c != true) {
                quote.SBQQ__Primary__c = true;
                needsUpdate = true;
            }
            if (quote.Imported_Quote__c != true) {
                quote.Imported_Quote__c = true;
                needsUpdate = true;
            }
            if (needsUpdate) {
                update quote;
                System.debug('Quote flags updated');
            }
            
            System.debug('Using existing quote: ' + quote.Id);
            return quote;
            
        } catch (Exception e) {
            NileException.logException(e);
            throw e;
        }
    }
    
    // ================================
    // CREATE QUOTE LINES
    // FIX: Receives csvProducts and csvDataMap as explicit parameters.
    //      NAAS-ACCESS is now added upstream in createFromCSVAsync so the map
    //      is already complete when this method is called.
    // ================================
    private static void createQuoteLines(
        Id quoteId,
        List<CSVProductData> csvProducts,
        Map<String, CSVProductData> csvDataMap,
        Id locationId,
        Map<String, Decimal> discounts
    ) {
        try {
            System.debug('Total CSV Products for quote lines: ' + csvProducts.size());
            System.debug('csvDataMap size: ' + csvDataMap.size());
            
            // FIX: Pass csvDataMap explicitly to addQuoteLinesViaAPI
            addQuoteLinesViaAPI(quoteId, csvProducts, csvDataMap, locationId, discounts);
            
        } catch (Exception e) {
            NileException.logException(e);
            throw e;
        }
    }
    
    // ================================
    // DELETE ALL QUOTE LINES
    // ================================
    private static void deleteAllQuoteLines(Id quoteId) {
        try {
            List<SBQQ__QuoteLine__c> quoteLines = [
                SELECT Id
                FROM SBQQ__QuoteLine__c
                WHERE SBQQ__Quote__c = :quoteId
            ];
            
            if (!quoteLines.isEmpty()) {
                delete quoteLines;
                System.debug('Deleted ' + quoteLines.size() + ' quote lines');
            }
            
        } catch (Exception e) {
            NileException.logException(e);
            System.debug('DELETE QUOTE LINES FAILED !!!');
        }
    }
    
    // ================================
    // PARSE APPENDIX B FOR DISCOUNTS
    // ================================
    private static Map<String, Decimal> parseAppendixBDiscounts(List<String> lines) {
        try {
            Map<String, Decimal> discounts = new Map<String, Decimal>();
            Boolean inAppendixB = false;
            
            for (String line : lines) {
                line = line.trim();
                
                if (line.toUpperCase().contains('APPENDIX B') || 
                    line.toUpperCase().contains('DISCOUNT CONFIGURATION')) {
                        inAppendixB = true;
                        continue;
                    }
                
                if (inAppendixB && line.contains(',')) {
                    List<String> parts = splitCSVLine(line);
                    if (parts.size() < 2) continue;
                    
                    String key = parts[0].trim().replaceAll('"', '');
                    String val = parts[1].trim().replaceAll('"', '');
                    
                    if (String.isBlank(key) || String.isBlank(val)) continue;
                    
                    Decimal discountValue = null;
                    if (val.contains('%')) {
                        String numStr = val.replaceAll('[^0-9.-]', '');
                        if (String.isNotBlank(numStr)) {
                            discountValue = Decimal.valueOf(numStr);
                        }
                    }
                    
                    if (key.equalsIgnoreCase('Fabric Discount') && discountValue != null) {
                        discounts.put('FABRIC', discountValue);
                    }
                    if (key.equalsIgnoreCase('Cloud Management Discount') && discountValue != null) {
                        discounts.put('CLOUD', discountValue);
                    }
                    if (key.equalsIgnoreCase('Autonomous Ops Discount') && discountValue != null) {
                        discounts.put('AUTONOMOUS', discountValue);
                    }
                    if (key.equalsIgnoreCase('Core Security Discount') && discountValue != null) {
                        discounts.put('SECURITY', discountValue);
                    }
                    if (key.equalsIgnoreCase('Premium Add-Ons Discount') && discountValue != null) {
                        discounts.put('Add-Ons', discountValue);
                    }
                    if (key.equalsIgnoreCase('Service Design & Activation Discount') && discountValue != null) {
                        discounts.put('Design', discountValue);
                    }
                    if (key.equalsIgnoreCase('Professional Services Discount') && discountValue != null) {
                        discounts.put('Professional', discountValue);
                    }
                }
            }
            
            return discounts;
            
        } catch (Exception e) {
            NileException.logException(e);
            return new Map<String, Decimal>();
        }
    }
    
    // ================================
    // PARSE CSV PRODUCTS - WITH AGGREGATION FOR DUPLICATES
    // FIX: Removed the assignment to static allCapturedCSVData — callers now
    //      use the return value directly to build the csvDataMap.
    // ================================
    private static List<CSVProductData> parseCSVProducts(List<String> lines) {
        try {
            Set<String> childSkus = getAllBundleChildSkus();
            childSkus.add('NAAS-ACCESS');
            
            List<CSVProductData> allCSVData = new List<CSVProductData>();
            Boolean start = false;
            Boolean header = false;
            Integer qtyColumnIndex = 4;
            Integer priceColumnIndex = 5;
            Integer serviceTypeColumnIndex = -1;
            
            for (String line : lines) {
                line = line.trim();
                
                if (line.toUpperCase().contains('SKU INFORMATION')) {
                    start = true;
                    continue;
                }
                
                if (start && !header && line.contains(',')) {
                    String upperLine = line.toUpperCase().replaceAll('"', '');
                    if (upperLine.startsWith('SKU,') || 
                        (upperLine.contains('SKU') && upperLine.contains('DESCRIPTION'))) {
                            header = true;
                            
                            List<String> headerCols = splitCSVLine(line);
                            for (Integer i = 0; i < headerCols.size(); i++) {
                                String col = headerCols[i].trim().toUpperCase().replaceAll('"', '');
                                
                                if (col == 'QTY' || col == 'QUANTITY') {
                                    qtyColumnIndex = i;
                                    System.debug('QTY column found at index: ' + i);
                                }
                                if (col == 'PRICE' || col == 'ANNUAL LIST PRICE' || 
                                    col == 'LIST PRICE' || col.contains('PRICE')) {
                                        priceColumnIndex = i;
                                        System.debug('PRICE column found at index: ' + i);
                                    }
                                if (col == 'SERVICE TYPE' || col == 'SERVICETYPE' || 
                                    col == 'SERVICE_TYPE') {
                                        serviceTypeColumnIndex = i;
                                        System.debug('SERVICE TYPE column found at index: ' + i);
                                    }
                            }
                            continue;
                        }
                }
                
                if (start && line.toUpperCase().contains('APPENDIX')) {
                    break;
                }
                
                if (!start || !header || !line.contains(',')) continue;
                
                List<String> cols = splitCSVLine(line);
                if (cols.size() < 1 || String.isBlank(cols[0])) continue;
                
                String sku = cols[0].trim().toUpperCase().replaceAll('"', '');
                if (String.isBlank(sku)) continue;
                
                CSVProductData prod = new CSVProductData();
                prod.sku = sku;
                prod.description = cols.size() > 1 ? cols[1].trim().replaceAll('"', '') : '';
                
                String qtyStr = cols.size() > qtyColumnIndex ? 
                    cols[qtyColumnIndex].trim().replaceAll('"', '') : '1';
                prod.quantity = parseDecimal(qtyStr, 1);
                
                String priceStr = cols.size() > priceColumnIndex ? 
                    cols[priceColumnIndex].trim().replaceAll('"', '') : '0';
                prod.price = parseDecimal(priceStr, 0);
                
                if (serviceTypeColumnIndex != -1 && cols.size() > serviceTypeColumnIndex) {
                    prod.serviceType = cols[serviceTypeColumnIndex].trim().replaceAll('"', '');
                    System.debug('Service Type for ' + sku + ': ' + prod.serviceType);
                }
                
                System.debug('Parsed SKU: ' + prod.sku + ', Desc: ' + prod.description + 
                             ', Qty: ' + prod.quantity + ', Price: ' + prod.price + 
                             ', Service Type: ' + prod.serviceType);
                
                allCSVData.add(prod);
            }
            
            // AGGREGATE DUPLICATE SKUs
            Map<String, CSVProductData> aggregatedMap = new Map<String, CSVProductData>();
            for (CSVProductData csvProd : allCSVData) {
                if (aggregatedMap.containsKey(csvProd.sku)) {
                    CSVProductData existing = aggregatedMap.get(csvProd.sku);
                    existing.quantity += csvProd.quantity;
                    existing.price += csvProd.price;
                    
                    if (!existing.description.contains(csvProd.description)) {
                        existing.description += '; ' + csvProd.description;
                    }
                    
                    if (String.isBlank(existing.serviceType) && String.isNotBlank(csvProd.serviceType)) {
                        existing.serviceType = csvProd.serviceType;
                    }
                    
                    System.debug('Aggregated duplicate SKU: ' + csvProd.sku + 
                                 ', Total Qty: ' + existing.quantity + 
                                 ', Total Price: ' + existing.price);
                } else {
                    aggregatedMap.put(csvProd.sku, csvProd);
                }
            }
            
            // Return all aggregated data (including child SKUs) so the caller
            // can build the complete csvDataMap.
            // FIX: Removed assignment to static allCapturedCSVData here.
            //      The full aggregatedMap values list (all SKUs) is returned so
            //      createFromCSVAsync can build csvDataMap with everything,
            //      then separately build the non-child products list for the CPQ API.
            List<CSVProductData> allAggregated = new List<CSVProductData>(aggregatedMap.values());
            System.debug('Total unique products after aggregation: ' + allAggregated.size());
            return allAggregated;
            
        } catch (Exception e) {
            NileException.logException(e);
            return new List<CSVProductData>();
        }
    }
    
    // ================================
    // GET PRODUCT TYPE MAP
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
            NileException.logException(e);
            return new Map<String, String>();
        }
    }
    
    // ================================
    // GET ALL BUNDLE CHILD SKUS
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
            NileException.logException(e);
            return new Set<String>();
        }
    }
    
    // ================================
    // GET CHILD SKUS WITH BUNDLE FLAG
    // ================================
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
            NileException.logException(e);
            return new Map<String, Boolean>();
        }
    }
    
    // ================================
    // GET PRODUCT FAMILY MAP
    // ================================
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
            NileException.logException(e);
            return new Map<String, String>();
        }
    }
    
    // ================================
    // ADD QUOTE LINES VIA CPQ API
    // FIX: Receives csvDataMap as explicit parameter instead of rebuilding it
    //      from the static variable allCapturedCSVData (which was the root cause
    //      of blank Qty/ACV/TCV values in production).
    //      Also filters to non-child SKUs here for the productIds list, which
    //      was previously done in parseCSVProducts but is cleaner here since
    //      we now return all SKUs from parseCSVProducts for the full csvDataMap.
    // ================================
    private static void addQuoteLinesViaAPI(
        Id quoteId,
        List<CSVProductData> csvProducts,
        Map<String, CSVProductData> csvDataMap,
        Id locationId,
        Map<String, Decimal> discounts
    ) {
        try {
            SBQQ__Quote__c quote = [
                SELECT Id, SBQQ__PricebookId__c, SBQQ__Account__c,
                SBQQ__StartDate__c, SBQQ__SubscriptionTerm__c
                FROM SBQQ__Quote__c
                WHERE Id = :quoteId
            ];
            
            Map<String, Product2> productMap = new Map<String, Product2>();
            for (Product2 p : [
                SELECT Id, ProductCode
                FROM Product2
                WHERE ProductCode != null
            ]) {
                productMap.put(p.ProductCode.toUpperCase(), p);
            }
            
            // FIX: Get child SKUs to filter properly for the CPQ product adder
            Set<String> childSkus = getAllBundleChildSkus();
            
            // FIX: Build productIds only from non-child, non-NAAS-ACCESS SKUs
            //      (same filter that was previously done inside parseCSVProducts)
            List<Id> productIds = new List<Id>();
            for (CSVProductData csvProd : csvProducts) {
                if (csvProd.sku == 'NAAS-ACCESS' || childSkus.contains(csvProd.sku)) continue;
                if (productMap.containsKey(csvProd.sku)) {
                    productIds.add(productMap.get(csvProd.sku).Id);
                }
            }
            
            // Always include NAAS-ACCESS
            if (productMap.containsKey('NAAS-ACCESS')) {
                productIds.add(productMap.get('NAAS-ACCESS').Id);
            }
            
            if (productIds.isEmpty()) {
                System.debug('No matching products found in Salesforce for provided SKUs');
                return;
            }
            
            String quoteJSON = SBQQ.ServiceRouter.read('SBQQ.QuoteAPI.QuoteReader', quoteId);
            
            List<String> productJSONList = new List<String>();
            for (Id productId : productIds) {
                String productJSON = SBQQ.ServiceRouter.load(
                    'SBQQ.ProductAPI.ProductLoader',
                    productId,
                    '{"pricebookId":"' + quote.SBQQ__PricebookId__c + '","currencyCode":"USD"}'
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
                        record.put('Account__c', quote.SBQQ__Account__c);
                    }
                    record.put('Locations__c', locationId);
                    record.put('Bypass_Script_Calculation__c', true);
                }
                updatedQuoteJSON = JSON.serialize(quoteModelTemp);
            }
            
            SBQQ.ServiceRouter.save('SBQQ.QuoteAPI.QuoteSaver', updatedQuoteJSON);
            
            // FIX: Pass the already-built csvDataMap directly
            updateQuoteLinesFromCSV(quoteId, csvDataMap, locationId, quote.SBQQ__Account__c, discounts, quote);
            
        } catch (Exception e) {
            NileException.logException(e);
            throw e;
        }
    }
    
    // ================================
    // UPDATE QUOTE LINES FROM CSV
    // (Signature unchanged — receives csvDataMap as before)
    // ================================
    private static void updateQuoteLinesFromCSV(
        Id quoteId,
        Map<String, CSVProductData> csvDataMap,
        Id locationId,
        Id accountId,
        Map<String, Decimal> discounts,
        SBQQ__Quote__c quote
    ) {
        try {
            System.debug('========================================');
            System.debug('START: updateQuoteLinesFromCSV');
            System.debug('Quote ID: ' + quoteId);
            System.debug('Location ID: ' + locationId);
            System.debug('Account ID: ' + accountId);
            System.debug('csvDataMap size: ' + csvDataMap.size());
            System.debug('csvDataMap keys: ' + csvDataMap.keySet());
            System.debug('========================================');
            
            String quoteModelJSON = SBQQ.ServiceRouter.read('SBQQ.QuoteAPI.QuoteReader', quoteId);
            Map<String, Object> quoteModel = (Map<String, Object>) JSON.deserializeUntyped(quoteModelJSON);
            List<Object> lineItems;
            
            if (Test.isRunningTest() && mockLineItems != null) {
                lineItems = mockLineItems;
            } else {
                lineItems = (List<Object>) quoteModel.get('lineItems');
            }
            
            if (lineItems == null || lineItems.isEmpty()) {
                System.debug('No line items found');
                return;
            }
            
            // STEP 1: Build child SKU sets and product maps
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
            Map<String, Set<String>> validServiceTypesByProductType = getValidServiceTypesByProductType();
            
            Integer lineCounter = 0;
            
            // STEP 2: Update all lines with CSV data
            for (Object lineItemObj : lineItems) {
                lineCounter++;
                Map<String, Object> lineItem = (Map<String, Object>) lineItemObj;
                Map<String, Object> record = (Map<String, Object>) lineItem.get('record');
                
                String productCode = (String) record.get('SBQQ__ProductCode__c');
                if (String.isBlank(productCode)) continue;
                productCode = productCode.toUpperCase();
                
                System.debug('Processing Line #' + lineCounter + ': ' + productCode);
                System.debug('  csvDataMap contains key: ' + csvDataMap.containsKey(productCode));
                
                if (!csvDataMap.containsKey(productCode)) {
                    System.debug('  SKIPPED — not in csvDataMap');
                    continue;
                }
                
                CSVProductData csv = csvDataMap.get(productCode);
                
                String description = csv.description != null ? csv.description : '';
                String descLower = description.toLowerCase();
                String productFamily = productFamilyMap.get(productCode);
                String productType = productTypeMap.get(productCode);
                String serviceType = csv.serviceType;
                
                System.debug('  Product Family: ' + productFamily);
                System.debug('  Product Type: ' + productType);
                System.debug('  Service Type (from CSV): ' + serviceType);
                System.debug('  Qty: ' + csv.quantity + ', Price: ' + csv.price);
                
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
                
                
                String requiredBy = (String) record.get('SBQQ__RequiredBy__c');
                
                
                if (productCode != 'NAAS-ACCESS' && !nestedBundleChildrenMap.containsKey(productCode)) {
                    if (productCode != 'NSH-STD' && productCode != 'NSD-SDA') {
                        record.put('ACV_Price__c', csv.price);
                        
                        if (subscriptionTerm != null && csv.price != null) {
                            record.put('TCV_Price__c', csv.price * (subscriptionTerm / 12));
                        }
                    } else if(requiredBy == null && (productCode == 'NSH-STD' || productCode == 'NSD-SDA')){
                        record.put('ACV_Price__c', 0);
                        record.put('TCV_Price__c', csv.price);
                    }
                    else {
                        record.put('ACV_Price__c', 0);
                        record.put('TCV_Price__c', 0);
                    }
                }
                record.put('Bypass_Script_Calculation__c', true);
                record.put('SBQQ__Quantity__c', csv.quantity);
                record.put('Locations__c', locationId);
                record.put('Account__c', accountId);
                record.put('SBQQ__Description__c', csv.description);
                
                if (String.isNotBlank(productType)) {
                    record.put('Product_Type__c', productType);
                    System.debug('  Setting Product Type: ' + productType);
                }
                
                if (String.isNotBlank(serviceType)) {
                    // Validate service type against the product type's allowed dependent values
                    String productTypeForValidation = String.isNotBlank(productType) ? productType : '';
                    Set<String> allowedServiceTypes = validServiceTypesByProductType.get(productTypeForValidation);
                    
                    // If product type is blank/null → no valid service types → skip setting
                    // If product type has valid values → only set if this service type is in the allowed set
                    Boolean isValidServiceType = allowedServiceTypes != null && allowedServiceTypes.contains(serviceType);
                    
                    if (isValidServiceType) {
                        record.put('Service_Type__c', serviceType);
                        System.debug('  Setting Service Type: ' + serviceType);
                    } else {
                        System.debug('  SKIPPED Service Type "' + serviceType + '" — not valid for Product Type "' + productType + '"');
                    }
                }
                
                if (startDate != null) record.put('SBQQ__StartDate__c', String.valueOf(startDate));
                if (endDate != null) record.put('SBQQ__EndDate__c', String.valueOf(endDate));
                if (subscriptionTerm != null) record.put('SBQQ__SubscriptionTerm__c', subscriptionTerm);
                if (discountPercent > 0) record.put('SBQQ__Discount__c', discountPercent);
                
                System.debug('  Line updated successfully');
            }
            
            // STEP 3: Calculate rollups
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
            
            // STEP 4: Set rollup values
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
            
            //STEP 4.5: ADVANCED HIERARCHICAL SORT (MULTI-LEVEL SUPPORT)
            
            // Define Product Family Order
            Map<String, Integer> familySortOrder = new Map<String, Integer>{
                'Nile Access Service' => 1,
                    'Add-on' => 2,
                    'Professional Services' => 3,
                    'Nile Replacement' => 4,
                    'Learning' => 5,
                    'Service Delivery' => 6,
                    'Shipping' => 7,
                    'None' => 8
                    };
                        
                        // Assign Sort Order
                        for (Object lineItemObj : lineItems) {
                            Map<String, Object> lineItem = (Map<String, Object>) lineItemObj;
                            Map<String, Object> record = (Map<String, Object>) lineItem.get('record');
                            
                            String productCode = (String) record.get('SBQQ__ProductCode__c');
                            if (String.isBlank(productCode)) continue;
                            
                            productCode = productCode.toUpperCase();
                            String family = productFamilyMap.get(productCode);
                            
                            Integer order = familySortOrder.containsKey(family)
                                ? familySortOrder.get(family)
                                : 99;
                            
                            record.put('Custom_Sort_Order__c', order);
                        }
            
            // ==========================================
            // 🔥 MULTI-LEVEL TREE BUILDING
            // ==========================================
            
            // Parent → Children Map
            Map<String, List<Object>> parentToChildren = new Map<String, List<Object>>();
            List<Object> rootLines = new List<Object>();
            
            for (Object lineItemObj : lineItems) {
                Map<String, Object> lineItem = (Map<String, Object>) lineItemObj;
                Map<String, Object> record = (Map<String, Object>) lineItem.get('record');
                
                String parentId = (String) record.get('SBQQ__RequiredBy__c');
                String lineId = (String) record.get('Id');
                
                if (parentId == null) {
                    rootLines.add(lineItemObj);
                } else {
                    if (!parentToChildren.containsKey(parentId)) {
                        parentToChildren.put(parentId, new List<Object>());
                    }
                    parentToChildren.get(parentId).add(lineItemObj);
                }
            }
            
            // Sort root level
            rootLines.sort(new QuoteLineComparator());
            
            // ==========================================
            // RECURSIVE FUNCTION
            // ==========================================
            
            List<Object> finalOrderedList = new List<Object>();
            
            // Recursive method simulation
            appendWithChildren(rootLines, parentToChildren, finalOrderedList);
            
            // Replace original list
            lineItems.clear();
            lineItems.addAll(finalOrderedList);
            
            // Reassign line numbers
            Integer lineNumber = 1;
            
            for (Object lineItemObj : lineItems) {
                Map<String, Object> lineItem = (Map<String, Object>) lineItemObj;
                Map<String, Object> record = (Map<String, Object>) lineItem.get('record');
                
                record.put('SBQQ__Number__c', lineNumber++);
            }            
            // STEP 5: Save
            System.debug('========================================');
            System.debug('SAVING QUOTE MODEL...');
            String updatedQuoteJSON = JSON.serialize(quoteModel);
            SBQQ.ServiceRouter.save('SBQQ.QuoteAPI.QuoteSaver', updatedQuoteJSON);
            System.debug('SAVE COMPLETED SUCCESSFULLY');
            System.debug('========================================');
            
        } catch (Exception e) {
            System.debug('EXCEPTION in updateQuoteLinesFromCSV: ' + e.getMessage());
            System.debug('Stack Trace: ' + e.getStackTraceString());
            NileException.logException(e);
            throw e;
        }
    }
    
    // ================================
    // PARSE ESTIMATION DETAILS
    // ================================
    private static Map<String, String> parseEstimationDetails(List<String> lines) {
        try {
            Map<String, String> data = new Map<String, String>();
            Boolean start = false;
            
            for (String line : lines) {
                line = line.trim();
                
                if (line.toUpperCase().contains('ESTIMATION DETAILS')) {
                    start = true;
                    continue;
                }
                
                if (start && line.toUpperCase().contains('PREPARED FOR')) {
                    break;
                }
                
                if (start && line.contains(',')) {
                    List<String> parts = splitCSVLine(line);
                    if (parts.size() >= 2) {
                        data.put(parts[0].trim().replaceAll('"', ''), 
                                 parts[1].trim().replaceAll('"', ''));
                    }
                }
            }
            return data;
            
        } catch (Exception e) {
            NileException.logException(e);
            return new Map<String, String>();
        }
    }
    
    // ================================
    // UTILS
    // ================================
    private static Decimal parseDecimal(String val, Decimal def) {
        if (String.isBlank(val)) return def;
        try {
            String cleaned = val.replaceAll('[^0-9.-]', '');
            if (String.isBlank(cleaned)) return def;
            return Decimal.valueOf(cleaned);
        } catch (Exception e) {
            NileException.logException(e);
            return def;
        }
    }
    
    private static List<String> splitCSVLine(String line) {
        try {
            List<String> result = new List<String>();
            Boolean inQuotes = false;
            String current = '';
            
            for (Integer i = 0; i < line.length(); i++) {
                String c = line.substring(i, i + 1);
                
                if (c == '"') {
                    inQuotes = !inQuotes;
                } else if (c == ',' && !inQuotes) {
                    result.add(current);
                    current = '';
                } else {
                    current += c;
                }
            }
            result.add(current);
            return result;
            
        } catch (Exception e) {
            NileException.logException(e);
            return new List<String>();
        }
    }
    
    private static void appendWithChildren(
        List<Object> parents,
        Map<String, List<Object>> parentToChildren,
        List<Object> result
    ) {
        for (Object parentObj : parents) {
            
            Map<String, Object> parentLine = (Map<String, Object>) parentObj;
            Map<String, Object> parentRecord = (Map<String, Object>) parentLine.get('record');
            
            String parentId = (String) parentRecord.get('Id');
            
            // Add parent
            result.add(parentObj);
            
            // Process children recursively
            if (parentToChildren.containsKey(parentId)) {
                List<Object> children = parentToChildren.get(parentId);
                
                // Sort children
                children.sort(new QuoteLineComparator());
                
                // Recursive call
                appendWithChildren(children, parentToChildren, result);
            }
        }
    }
    
    public class QuoteLineComparator implements Comparator<Object> {
        
        public Integer compare(Object a, Object b) {
            
            Map<String, Object> recA = (Map<String, Object>)((Map<String, Object>)a).get('record');
            Map<String, Object> recB = (Map<String, Object>)((Map<String, Object>)b).get('record');
            
            Integer orderA = recA.containsKey('Custom_Sort_Order__c') && recA.get('Custom_Sort_Order__c') != null
                ? Integer.valueOf(String.valueOf(recA.get('Custom_Sort_Order__c'))) : 99;
            
            Integer orderB = recB.containsKey('Custom_Sort_Order__c') && recB.get('Custom_Sort_Order__c') != null
                ? Integer.valueOf(String.valueOf(recB.get('Custom_Sort_Order__c'))) : 99;
            
            // FIXED COMPARISON
            if (orderA == orderB) return 0;
            return orderA < orderB ? -1 : 1;
        }
    }
    
    @AuraEnabled(cacheable=false)
    public static String getFutureJobStatus() {
        List<AsyncApexJob> jobs = [
            SELECT Id, Status, NumberOfErrors
            FROM AsyncApexJob
            WHERE MethodName = 'createFromCSVAsync'
            ORDER BY CreatedDate DESC
            LIMIT 1
        ];
        
        if (!jobs.isEmpty()) {
            return jobs[0].Status;
        }
        return null;
    }
    
    private static Map<String, Set<String>> getValidServiceTypesByProductType() {
        Map<String, Set<String>> validMap = new Map<String, Set<String>>();
        
        Schema.DescribeFieldResult serviceTypeField = SBQQ__QuoteLine__c.Service_Type__c.getDescribe();
        
        // Get the controlling field (Product_Type__c) entries
        List<Schema.PicklistEntry> entries = serviceTypeField.getPicklistValues();
        
        // For dependent picklists, we need to use PicklistController
        // Use a metadata approach via DescribeFieldResult on the controlling field
        Schema.DescribeFieldResult productTypeField = SBQQ__QuoteLine__c.Product_Type__c.getDescribe();
        List<Schema.PicklistEntry> controllingEntries = productTypeField.getPicklistValues();
        
        // Build a map of controlling index → product type value
        Map<Integer, String> indexToProductType = new Map<Integer, String>();
        for (Integer i = 0; i < controllingEntries.size(); i++) {
            indexToProductType.put(i, controllingEntries[i].getValue());
        }
        
        // Decode validFor bitmask for each dependent value
        for (Schema.PicklistEntry entry : entries) {
            String jsonEntry = JSON.serialize(entry);
            Map<String, Object> entryMap = (Map<String, Object>) JSON.deserializeUntyped(jsonEntry);
            String validForBase64 = (String) entryMap.get('validFor');
            
            if (String.isBlank(validForBase64)) continue;
            
            // Decode base64 bitmask
            Blob validForBlob = EncodingUtil.base64Decode(validForBase64);
            String hexStr = EncodingUtil.convertToHex(validForBlob);
            String binaryStr = '';
            for (Integer i = 0; i < hexStr.length(); i += 2) {
                String hexByte = hexStr.substring(i, i + 2).toUpperCase();
                
                // Manually convert hex string to integer (Apex can't parse '0x' prefix)
                Integer byteVal = 0;
                for (Integer c = 0; c < hexByte.length(); c++) {
                    String ch = hexByte.substring(c, c + 1);
                    Integer digit;
                    if (ch >= '0' && ch <= '9') {
                        digit = Integer.valueOf(ch);
                    } else if (ch == 'A') { digit = 10; }
                    else if (ch == 'B') { digit = 11; }
                    else if (ch == 'C') { digit = 12; }
                    else if (ch == 'D') { digit = 13; }
                    else if (ch == 'E') { digit = 14; }
                    else if (ch == 'F') { digit = 15; }
                    else { digit = 0; }
                    byteVal = byteVal * 16 + digit;
                }
                
                // Convert byte to 8 binary bits
                for (Integer bit = 7; bit >= 0; bit--) {
                    binaryStr += ((byteVal >> bit) & 1) == 1 ? '1' : '0';
                }
            }
            
            // Check which controlling values this dependent value is valid for
            for (Integer i = 0; i < binaryStr.length(); i++) {
                if (binaryStr.substring(i, i + 1) == '1' && indexToProductType.containsKey(i)) {
                    String productType = indexToProductType.get(i);
                    if (!validMap.containsKey(productType)) {
                        validMap.put(productType, new Set<String>());
                    }
                    validMap.get(productType).add(entry.getValue());
                }
            }
        }
        
        // Also add entry for blank/null product type (no valid service types)
        if (!validMap.containsKey('')) {
            validMap.put('', new Set<String>());
        }
        
        return validMap;
    }
    
    @TestVisible
    private static Map<String, Set<String>> getValidServiceTypesByProductTypeTestOnly() {
        return getValidServiceTypesByProductType();
    }
    
    // ================================
    // INNER CLASS
    // FIX: Removed static allCapturedCSVData class variable entirely —
    //      it was the root cause of the production data loss bug.
    // ================================
    @TestVisible static List<Object> mockLineItems;
    
    private class CSVProductData {
        String sku;
        String description;
        Decimal quantity;
        Decimal price;
        String serviceType;
    }
}