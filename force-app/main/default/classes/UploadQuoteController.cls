public with sharing class UploadQuoteController {
    @AuraEnabled
    public static Map<String, Object> uploadQuote(Id oppId, String documentId) {
        Map<String, Object> response = new Map<String, Object>();
        try {
            // Get the file content from ContentVersion
            ContentVersion cv = [
                SELECT VersionData, Title, FileExtension 
                FROM ContentVersion 
                WHERE ContentDocumentId = :documentId 
                ORDER BY CreatedDate DESC 
                LIMIT 1
            ];
            
            // Convert blob to string
            String csvContent = cv.VersionData.toString();
            
            // Parse CSV content with headers
            CSVData csvData = parseCSVWithHeaders(csvContent);

            if (csvData.rows.isEmpty()) {
                response.put('success', false);
                response.put('errorMessage', 'CSV file is empty');
                return response;
            }

            Opportunity opp = [SELECT Id, AccountId, Name FROM Opportunity WHERE Id = :oppId LIMIT 1];

            // Create the Quote record
            SBQQ__Quote__c newQuote = new SBQQ__Quote__c();
            newQuote.SBQQ__Opportunity2__c = opp.Id;
            newQuote.SBQQ__Account__c = opp.AccountId;
            newQuote.SBQQ__SubscriptionTerm__c = 60;
            newQuote.SBQQ__StartDate__c = System.today();
            newQuote.SBQQ__ExpirationDate__c = System.today().addDays(60);
            newQuote.SBQQ__Primary__c = true;
            newQuote.SBQQ__Status__c = 'Draft';
            insert newQuote;

            // Process each product from the CSV
            List<SBQQ__QuoteLine__c> quoteLineItems = new List<SBQQ__QuoteLine__c>();
            List<String> errorMessages = new List<String>();
            Integer successCount = 0;
            
            for (Integer i = 0; i < csvData.rows.size(); i++) {
                try {
                    Map<String, String> row = csvData.rows[i];
                    
                    // Get ProductCode (required)
                    String productCode = getFieldValue(row, 'ProductCode');
                    if (String.isBlank(productCode)) {
                        errorMessages.add('Row ' + (i + 2) + ': Missing ProductCode');
                        continue;
                    }
                    
                    // Query the Product using Product Code
                    List<Product2> products = [
                        SELECT Id 
                        FROM Product2 
                        WHERE ProductCode = :productCode 
                        LIMIT 1
                    ];
                    
                    if (products.isEmpty()) {
                        errorMessages.add('Row ' + (i + 2) + ': Product not found - ' + productCode);
                        continue;
                    }

                    // Create Quote Line Item
                    SBQQ__QuoteLine__c qli = new SBQQ__QuoteLine__c();
                    qli.SBQQ__Quote__c = newQuote.Id;
                    qli.SBQQ__Product__c = products[0].Id;
					qli.SBQQ__StartDate__c = newQuote.SBQQ__StartDate__c;
                    qli.SBQQ__SubscriptionTerm__c = newQuote.SBQQ__SubscriptionTerm__c;
                    
                    // Map CSV columns to Salesforce fields
                    // Quantity
                    String quantityStr = getFieldValue(row, 'Quantity');
                    qli.SBQQ__Quantity__c = String.isNotBlank(quantityStr) ? 
                        parseDecimal(quantityStr, 1) : 1;
                    
                    // Price
                    String priceStr = getFieldValue(row, 'Price');
                    if (String.isNotBlank(priceStr)) {
                        Decimal price = parseDecimal(priceStr, 0);
                        if (price > 0) {
                            qli.ACV_Price__c = price;
                        }
                    }
                    
                    // ServiceType (if field exists in your org)
                    String serviceType = getFieldValue(row, 'ServiceType');
                    if (String.isNotBlank(serviceType)) {
                        // Uncomment if Service_Type__c field exists
                        // qli.Service_Type__c = serviceType;
                    }
                    
                    // ADD MORE FIELD MAPPINGS HERE AS NEEDED
                    // Example for additional columns:
                    /*
                    String discount = getFieldValue(row, 'Discount');
                    if (String.isNotBlank(discount)) {
                        qli.SBQQ__Discount__c = parseDecimal(discount, 0);
                    }
                    
                    String description = getFieldValue(row, 'Description');
                    if (String.isNotBlank(description)) {
                        qli.SBQQ__Description__c = description;
                    }
                    
                    String listPrice = getFieldValue(row, 'ListPrice');
                    if (String.isNotBlank(listPrice)) {
                        qli.SBQQ__ListPrice__c = parseDecimal(listPrice, 0);
                    }
                    */
                    
                    quoteLineItems.add(qli);
                    successCount++;
                    
                } catch (Exception rowException) {
                    errorMessages.add('Row ' + (i + 2) + ': ' + rowException.getMessage());
                }
            }

            if (quoteLineItems.isEmpty()) {
                delete newQuote;
                response.put('success', false);
                response.put('errorMessage', 'No valid products found. Errors: ' + String.join(errorMessages, '; '));
                return response;
            }

            // Insert Quote Line Items
            insert quoteLineItems;

            response.put('success', true);
            response.put('quoteId', newQuote.Id);
            response.put('linesProcessed', successCount);
            response.put('totalRows', csvData.rows.size());
            
            if (!errorMessages.isEmpty()) {
                response.put('warnings', String.join(errorMessages, '\n'));
            }
            
            return response;

        } catch (Exception e) {
            response.put('success', false);
            response.put('errorMessage', e.getMessage() + ' (Line: ' + e.getLineNumber() + ')');
            System.debug('Error: ' + e.getMessage());
            System.debug('Stack Trace: ' + e.getStackTraceString());
            return response;
        }
    }
    
    // Helper method to get field value from row map (case-insensitive)
    private static String getFieldValue(Map<String, String> row, String fieldName) {
        // Try exact match first
        if (row.containsKey(fieldName)) {
            return row.get(fieldName);
        }
        
        // Try case-insensitive match
        for (String key : row.keySet()) {
            if (key.equalsIgnoreCase(fieldName)) {
                return row.get(key);
            }
        }
        
        return null;
    }
    
    // Helper method to safely parse decimal values
    private static Decimal parseDecimal(String value, Decimal defaultValue) {
        if (String.isBlank(value)) {
            return defaultValue;
        }
        
        try {
            // Remove non-numeric characters except decimal point and minus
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
    private static CSVData parseCSVWithHeaders(String csvContent) {
        CSVData result = new CSVData();
        
        // Remove carriage returns and split by newline
        csvContent = csvContent.replace('\r', '');
        String[] rows = csvContent.split('\n');
        
        if (rows.isEmpty()) {
            return result;
        }
        
        // Parse header row
        List<String> headers = parseCSVRow(rows[0]);
        result.headers = headers;
        
        // Parse data rows
        for (Integer i = 1; i < rows.size(); i++) {
            if (String.isNotBlank(rows[i].trim())) {
                List<String> fields = parseCSVRow(rows[i]);
                
                // Create map of header -> value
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
    private static List<String> parseCSVRow(String row) {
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
        
        // Add last field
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
}