public class QuoteUploadQueueable implements Queueable {
    private Id opportunityId;
    private String csvContent;
    
    public QuoteUploadQueueable(Id oppId, String csvContent) {
        this.opportunityId = oppId;
        this.csvContent = csvContent;
    }
    
    public void execute(QueueableContext context) {
        try {
            System.debug('Starting Quote Upload Process');
            System.debug('Opportunity ID: ' + opportunityId);
            System.debug('CSV Content Length: ' + csvContent.length());
            
            QuoteUploadResult result = createQuoteFromCSV(opportunityId, csvContent);
            
            // Log the result
            System.debug('Quote Upload Result: ' + JSON.serialize(result));
            
            if (result.success) {
                System.debug('Quote created successfully. Quote ID: ' + result.quoteId);
                System.debug('Lines processed: ' + result.linesProcessed + ' of ' + result.totalRows);
                
                // REMOVED: Don't query quote lines here as it can trigger CPQ validation
                // that calls Limits methods which causes the hasMaxStackDepth error
                
                if (String.isNotBlank(result.warnings)) {
                    System.debug('Warnings: ' + result.warnings);
                }
            } else {
                System.debug('Quote creation failed: ' + result.errorMessage);
            }
        } catch (Exception e) {
            System.debug('Error in QuoteUploadQueueable: ' + e.getMessage());
            System.debug('Stack Trace: ' + e.getStackTraceString());
        }
    }
    
    /**
     * Main method to create quote and quote lines from CSV data
     */
    private QuoteUploadResult createQuoteFromCSV(Id oppId, String csvContent) {
        QuoteUploadResult result = new QuoteUploadResult();
        
        try {
            System.debug('Parsing CSV content...');
            
            // Parse CSV content with headers
            CSVData csvData = parseCSVWithHeaders(csvContent);
            System.debug('CSV Headers: ' + String.join(csvData.headers, ', '));
            System.debug('CSV Rows: ' + csvData.rows.size());
            
            if (csvData.rows.isEmpty()) {
                result.success = false;
                result.errorMessage = 'CSV file is empty';
                return result;
            }
            
            System.debug('Querying Opportunity...');
            Opportunity opp = [
                SELECT Id, AccountId, Name, Pricebook2Id 
                FROM Opportunity 
                WHERE Id = :oppId 
                LIMIT 1
            ];
            System.debug('Opportunity found: ' + opp.Name);
            
            // Validate required fields before creating quote
            if (opp.AccountId == null) {
                result.success = false;
                result.errorMessage = 'Opportunity must have an Account';
                return result;
            }
            
            // Collect all product codes first for bulk query
            Set<String> productCodes = new Set<String>();
            for (Map<String, String> row : csvData.rows) {
                String productCode = getFieldValue(row, 'ProductCode');
                if (String.isNotBlank(productCode)) {
                    productCodes.add(productCode);
                }
            }
            
            // Bulk query all products at once
            Map<String, Product2> productCodeToProductMap = new Map<String, Product2>();
            for (Product2 prod : [
                SELECT Id, Name, ProductCode
                FROM Product2
                WHERE ProductCode IN :productCodes
            ]) {
                productCodeToProductMap.put(prod.ProductCode, prod);
            }
            System.debug('Found ' + productCodeToProductMap.size() + ' products');
            
            // Create the Quote record
            System.debug('Creating Quote...');
            SBQQ__Quote__c newQuote = new SBQQ__Quote__c();
            newQuote.SBQQ__Opportunity2__c = opp.Id;
            newQuote.SBQQ__Account__c = opp.AccountId;
            
            // Set Pricebook
            if (opp.Pricebook2Id != null) {
                newQuote.SBQQ__PricebookId__c = opp.Pricebook2Id;
                System.debug('Using Opportunity Pricebook: ' + opp.Pricebook2Id);
            } else {
                // Get Standard Pricebook as fallback
                List<Pricebook2> standardPBs = [
                    SELECT Id 
                    FROM Pricebook2 
                    WHERE IsStandard = true 
                    LIMIT 1
                ];
                if (!standardPBs.isEmpty()) {
                    newQuote.SBQQ__PricebookId__c = standardPBs[0].Id;
                    System.debug('Using Standard Pricebook: ' + standardPBs[0].Id);
                }
            }
            
            newQuote.SBQQ__SubscriptionTerm__c = 60;
            newQuote.SBQQ__StartDate__c = System.today();
            newQuote.SBQQ__ExpirationDate__c = System.today().addDays(60);
            newQuote.SBQQ__Primary__c = true;
            newQuote.SBQQ__Status__c = 'Draft';
            
            System.debug('Inserting Quote...');
            insert newQuote;
            System.debug('Quote created successfully with ID: ' + newQuote.Id);
            
            // Process each product from the CSV
            List<SBQQ__QuoteLine__c> quoteLineItems = new List<SBQQ__QuoteLine__c>();
            List<String> errorMessages = new List<String>();
            
            System.debug('Processing CSV rows...');
            for (Integer i = 0; i < csvData.rows.size(); i++) {
                try {
                    Map<String, String> row = csvData.rows[i];
                    
                    // Get ProductCode (required)
                    String productCode = getFieldValue(row, 'ProductCode');
                    
                    if (String.isBlank(productCode)) {
                        errorMessages.add('Row ' + (i + 2) + ': Missing ProductCode');
                        continue;
                    }
                    
                    // Check if product exists in our map
                    if (!productCodeToProductMap.containsKey(productCode)) {
                        errorMessages.add('Row ' + (i + 2) + ': Product not found - ' + productCode);
                        continue;
                    }
                    
                    Product2 product = productCodeToProductMap.get(productCode);
                    System.debug('Processing product: ' + product.Name);
                    
                    // Create Quote Line Item
                    SBQQ__QuoteLine__c qli = new SBQQ__QuoteLine__c();
                    qli.SBQQ__Quote__c = newQuote.Id;
                    qli.SBQQ__Product__c = product.Id;
                    qli.SBQQ__StartDate__c = newQuote.SBQQ__StartDate__c;
                    qli.SBQQ__SubscriptionTerm__c = newQuote.SBQQ__SubscriptionTerm__c;
                    
                    // Quantity
                    String quantityStr = getFieldValue(row, 'Quantity');
                    qli.SBQQ__Quantity__c = String.isNotBlank(quantityStr) ? parseDecimal(quantityStr, 1) : 1;
                    
                    // Price
                    String priceStr = getFieldValue(row, 'Price');
                    if (String.isNotBlank(priceStr)) {
                        Decimal price = parseDecimal(priceStr, 0);
                        if (price > 0) {
                            qli.ACV_Price__c = price;
                        }
                    }
                    
                    quoteLineItems.add(qli);
                    
                } catch (Exception rowException) {
                    String errorMsg = 'Row ' + (i + 2) + ': ' + rowException.getMessage();
                    errorMessages.add(errorMsg);
                    System.debug(errorMsg);
                }
            }
            
            System.debug('Total quote line items to insert: ' + quoteLineItems.size());
            
            if (quoteLineItems.isEmpty()) {
                System.debug('No quote line items to insert. Deleting quote.');
                delete newQuote;
                result.success = false;
                result.errorMessage = 'No valid products found. Errors: ' + String.join(errorMessages, '; ');
                return result;
            }
            
            // Insert Quote Line Items - use allOrNone=false for partial success
            System.debug('Inserting ' + quoteLineItems.size() + ' quote line items...');
            Database.SaveResult[] saveResults = Database.insert(quoteLineItems, false);
            
            // Check save results
            Integer insertedCount = 0;
            for (Integer i = 0; i < saveResults.size(); i++) {
                if (saveResults[i].isSuccess()) {
                    insertedCount++;
                    System.debug('Quote line ' + (i + 1) + ' inserted successfully');
                } else {
                    for (Database.Error err : saveResults[i].getErrors()) {
                        String errorMsg = 'Quote line ' + (i + 1) + ' failed: ' + err.getMessage();
                        if (err.getFields() != null && !err.getFields().isEmpty()) {
                            errorMsg += ' (Fields: ' + String.join(err.getFields(), ', ') + ')';
                        }
                        errorMessages.add(errorMsg);
                        System.debug(errorMsg);
                    }
                }
            }
            
            System.debug('Successfully inserted ' + insertedCount + ' quote lines');
            
            result.success = true;
            result.quoteId = newQuote.Id;
            result.linesProcessed = insertedCount;
            result.totalRows = csvData.rows.size();
            
            if (!errorMessages.isEmpty()) {
                result.warnings = String.join(errorMessages, '\n');
            }
            
            return result;
            
        } catch (Exception e) {
            result.success = false;
            result.errorMessage = e.getMessage() + ' (Line: ' + e.getLineNumber() + ')';
            System.debug('Error: ' + e.getMessage());
            System.debug('Stack Trace: ' + e.getStackTraceString());
            return result;
        }
    }
    
    // Helper method to get field value from row map (case-insensitive)
    private String getFieldValue(Map<String, String> row, String fieldName) {
        if (row.containsKey(fieldName)) {
            return row.get(fieldName);
        }
        
        for (String key : row.keySet()) {
            if (key.equalsIgnoreCase(fieldName)) {
                return row.get(key);
            }
        }
        
        return null;
    }
    
    // Helper method to safely parse decimal values
    private Decimal parseDecimal(String value, Decimal defaultValue) {
        if (String.isBlank(value)) {
            return defaultValue;
        }
        
        try {
            String cleanValue = value.trim().replaceAll('[^0-9.-]', '');
            if (String.isNotBlank(cleanValue)) {
                return Decimal.valueOf(cleanValue);
            }
        } catch (Exception e) {
            System.debug('Failed to parse decimal: ' + value);
        }
        
        return defaultValue;
    }
    
    // Parse CSV with header row mapping
    private CSVData parseCSVWithHeaders(String csvContent) {
        CSVData result = new CSVData();
        
        csvContent = csvContent.replace('\r', '');
        String[] rows = csvContent.split('\n');
        
        if (rows.isEmpty()) {
            return result;
        }
        
        List<String> headers = parseCSVRow(rows[0]);
        result.headers = headers;
        
        for (Integer i = 1; i < rows.size(); i++) {
            if (String.isNotBlank(rows[i].trim())) {
                List<String> fields = parseCSVRow(rows[i]);
                
                Map<String, String> rowMap = new Map<String, String>();
                for (Integer j = 0; j < headers.size(); j++) {
                    String value = j < fields.size() ? fields[j] : '';
                    rowMap.put(headers[j], value);
                }
                result.rows.add(rowMap);
            }
        }
        
        return result;
    }
    
    // Parse a single CSV row (handles quotes and commas)
    private List<String> parseCSVRow(String row) {
        List<String> fields = new List<String>();
        String currentField = '';
        Boolean inQuotes = false;
        
        for (Integer i = 0; i < row.length(); i++) {
            String c = row.substring(i, i + 1);
            
            if (c == '"') {
                inQuotes = !inQuotes;
            } else if (c == ',' && !inQuotes) {
                fields.add(currentField.trim());
                currentField = '';
            } else {
                currentField += c;
            }
        }
        
        fields.add(currentField.trim());
        return fields;
    }
    
    // Inner class to hold CSV data
    public class CSVData {
        public List<String> headers;
        public List<Map<String, String>> rows;
        
        public CSVData() {
            this.headers = new List<String>();
            this.rows = new List<Map<String, String>>();
        }
    }
    
    // Inner class to hold result data
    public class QuoteUploadResult {
        public Boolean success;
        public String errorMessage;
        public Id quoteId;
        public Integer linesProcessed;
        public Integer totalRows;
        public String warnings;
        
        public QuoteUploadResult() {
            this.success = false;
        }
    }
}