/**@@
#APEX CLASS NAME  : FieldHistoryTrackerService
#DESCRIPTION      : This Apex class used to track field history.
@@**/
public class FieldHistoryTrackerService {
    private static final Set<String> SYSTEM_FIELDS = new Set<String>{
        'LastModifiedDate', 'SystemModstamp', 'LastModifiedById', 'CreatedDate', 
        'CreatedById', 'LastViewedDate', 'LastReferencedDate', 'IsDeleted'
    };
    
    // Static variable to collect all changes in a single transaction
    private static Map<Id, Map<String, List<Map<String, Object>>>> transactionChanges = new Map<Id, Map<String, List<Map<String, Object>>>>();
    private static String transactionObjectApiName;
    private static Boolean queueableEnqueued = false;
    
    @InvocableMethod(label='Log Record Changes')
    public static List<LogChangeResponse> logRecordChanges(List<LogChangeRequest> requests) {
        List<LogChangeResponse> responses = new List<LogChangeResponse>();
        try {
            // Batch process all requests together to minimize SOQL queries
            processBatchRequests(requests);
            
            for (LogChangeRequest request : requests) {
                responses.add(new LogChangeResponse(true, 'Successfully processed change logging'));
            }
        } catch (Exception e) {
            System.debug('Error in logRecordChanges: ' + e.getMessage());
            System.debug('Stack trace: ' + e.getStackTraceString());
            NileException.logException(e);
            responses.add(new LogChangeResponse(false, 'Error: ' + e.getMessage()));
        }
        return responses;
    }
    
    private static void processBatchRequests(List<LogChangeRequest> requests) {
        try {
            // Collect all records from all requests
            Map<String, List<SObject>> allNewRecordsByObject = new Map<String, List<SObject>>();
            Map<String, List<SObject>> allOldRecordsByObject = new Map<String, List<SObject>>();
            
            for (LogChangeRequest request : requests) {
                String objectApiName = request.objectApiName;
                List<SObject> newRecords = request.newRecords != null ? request.newRecords : new List<SObject>();
                List<SObject> oldRecords = request.oldRecords != null ? request.oldRecords : new List<SObject>();
                
                if (!allNewRecordsByObject.containsKey(objectApiName)) {
                    allNewRecordsByObject.put(objectApiName, new List<SObject>());
                    allOldRecordsByObject.put(objectApiName, new List<SObject>());
                }
                
                allNewRecordsByObject.get(objectApiName).addAll(newRecords);
                allOldRecordsByObject.get(objectApiName).addAll(oldRecords);
            }
            
            // Process each object type
            for (String objectApiName : allNewRecordsByObject.keySet()) {
                List<SObject> newRecords = allNewRecordsByObject.get(objectApiName);
                List<SObject> oldRecords = allOldRecordsByObject.get(objectApiName);
                
                if (!newRecords.isEmpty()) {
                    logChanges(newRecords, oldRecords, objectApiName);
                }
            }
        } catch (Exception e) {
            NileException.logException(e);
            throw new AuraHandledException('Failed to process batch requests: ' + e.getMessage());
        }
    }
    
    public static void logChanges(List<SObject> newRecords, List<SObject> oldRecords, String objectApiName) {
        try {
            Map<Id, SObject> newMap = new Map<Id, SObject>();
            Map<Id, SObject> oldMap = new Map<Id, SObject>();
            
            // Build maps for easier lookup
            for (SObject rec : newRecords) {
                if (rec.Id != null) {
                    newMap.put(rec.Id, rec);
                }
            }
            
            for (SObject rec : oldRecords) {
                if (rec.Id != null) {
                    oldMap.put(rec.Id, rec);
                }
            }
            
            if (!newMap.isEmpty()) {
                processChanges(newMap, oldMap, objectApiName);
            }
        } catch (Exception e) {
            NileException.logException(e);
            throw new AuraHandledException('Failed to log changes: ' + e.getMessage());
        }
    }
    
    private static void processChanges(Map<Id, SObject> newMap, Map<Id, SObject> oldMap, String objectApiName) {
        try {
            if (newMap.isEmpty()) return;
            
            // Collect changes for this batch
            for (Id recordId : newMap.keySet()) {
                SObject newRecord = newMap.get(recordId);
                SObject oldRecord = oldMap.get(recordId);
                
                Map<String, Object> oldFields = oldRecord != null ? oldRecord.getPopulatedFieldsAsMap() : new Map<String, Object>();
                Map<String, Object> newFields = newRecord.getPopulatedFieldsAsMap();
                
                Map<String, List<Map<String, Object>>> fieldChanges = generateChangeLogEntry(newRecord, oldFields, newFields, objectApiName);
                
                if (!fieldChanges.isEmpty()) {
                    transactionChanges.put(recordId, fieldChanges);
                    transactionObjectApiName = objectApiName;
                }
            }
            
            // Only enqueue one queueable job per transaction
            if (!transactionChanges.isEmpty() && !queueableEnqueued) {
                queueableEnqueued = true;
                
                // Construct baseTitle
                Date today = Date.today();
                Integer lastDay = Date.daysInMonth(today.year(), today.month());
                Date fromDate = today;
                Date toDate = Date.newInstance(today.year(), today.month(), lastDay);
                DateTime fromDateTime = DateTime.newInstance(fromDate, Time.newInstance(0, 0, 0, 0));
                DateTime toDateTime = DateTime.newInstance(toDate, Time.newInstance(0, 0, 0, 0));
                String formattedFrom = fromDateTime.format('yyyy-MM-dd');
                String formattedTo = toDateTime.format('yyyy-MM-dd');
                String baseTitle = transactionObjectApiName + '_Change_Log_' + formattedFrom + '_to_' + formattedTo;
                
                Integer monthWindow = Integer.valueOf(Label.Change_Log_File_Rotation_Months);
                
                System.enqueueJob(new FieldHistoryTrackerQueueable(transactionChanges, transactionObjectApiName, baseTitle, monthWindow));
            }
        } catch (Exception e) {
            NileException.logException(e);
            throw new AuraHandledException('Failed to process changes: ' + e.getMessage());
        }
    }
    
    /** 
     * Parse existing JSON content from Attachment
     */
    public static Map<String, Object> parseExistingJsonContent(Blob attachmentBody) {
        Map<String, Object> existingData = new Map<String, Object>();
        
        if (attachmentBody != null) {
            try {
                String existingContent = attachmentBody.toString();
                if (String.isNotBlank(existingContent)) {
                    existingData = (Map<String, Object>) JSON.deserializeUntyped(existingContent);
                }
            } catch (Exception e) {
                System.debug('Error parsing existing JSON content: ' + e.getMessage());
                NileException.logException(e);
                // If parsing fails, start with empty map - don't throw as this is recoverable
            }
        }
        
        return existingData;
    }
    
    /**
     * Merge new changes with existing data
     */
    public static Map<String, Object> mergeChanges(Map<String, Object> existingData, Map<String, List<Map<String, Object>>> newChanges) {
        try {
            if (existingData == null) {
                existingData = new Map<String, Object>();
            }
            
            // Get or create "Updated" section
            Map<String, Object> updatedSection;
            if (existingData.containsKey('Updated')) {
                updatedSection = (Map<String, Object>) existingData.get('Updated');
            } else {
                updatedSection = new Map<String, Object>();
                existingData.put('Updated', updatedSection);
            }
            
            // Merge new changes
            for (String fieldName : newChanges.keySet()) {
                List<Map<String, Object>> newFieldChanges = newChanges.get(fieldName);
                
                if (updatedSection.containsKey(fieldName)) {
                    // Append to existing field changes
                    List<Object> existingFieldChanges = (List<Object>) updatedSection.get(fieldName);
                    existingFieldChanges.addAll(newFieldChanges);
                } else {
                    // Add new field changes
                    updatedSection.put(fieldName, newFieldChanges);
                }
            }
            
            return existingData;
        } catch (Exception e) {
            NileException.logException(e);
            throw new AuraHandledException('Failed to merge changes: ' + e.getMessage());
        }
    }
    
    /**
     * OPTIMIZATION: Cache field labels to avoid repeated describe calls
     */
    private static Map<String, Map<String, String>> fieldLabelCache = new Map<String, Map<String, String>>();
    
    /**
     * Get field label for a given field API name (with caching)
     */
    public static String getFieldLabel(String objectApiName, String fieldApiName) {
        try {
            // Check cache first
            if (fieldLabelCache.containsKey(objectApiName) && 
                fieldLabelCache.get(objectApiName).containsKey(fieldApiName)) {
                return fieldLabelCache.get(objectApiName).get(fieldApiName);
            }
            
            String fieldLabel = fieldApiName; // Default to API name
            
            // Get the SObject type
            Schema.SObjectType objType = Schema.getGlobalDescribe().get(objectApiName);
            if (objType != null) {
                // Get the field map
                Map<String, Schema.SObjectField> fieldMap = objType.getDescribe().fields.getMap();
                Schema.SObjectField field = fieldMap.get(fieldApiName);
                
                if (field != null) {
                    Schema.DescribeFieldResult fieldDesc = field.getDescribe();
                    fieldLabel = fieldDesc.getLabel();
                }
            }
            
            // Cache the result
            if (!fieldLabelCache.containsKey(objectApiName)) {
                fieldLabelCache.put(objectApiName, new Map<String, String>());
            }
            fieldLabelCache.get(objectApiName).put(fieldApiName, fieldLabel);
            
            return fieldLabel;
        } catch (Exception e) {
            NileException.logException(e);
            throw new AuraHandledException('Failed to get field label: ' + e.getMessage());
        }
    }
    
    /**
     * Generate change log entry in the specified JSON format (matching SObjectChangeLogger)
     */
    private static Map<String, List<Map<String, Object>>> generateChangeLogEntry(SObject record, Map<String, Object> oldFields, Map<String, Object> newFields, String objectApiName) {
        try {
            String recordName = getRecordName(record);
            Map<String, List<Map<String, Object>>> fieldChanges = new Map<String, List<Map<String, Object>>>();
            
            // Get current date/time in the format MM/dd/yyyy HH:mm:ss
            String modifiedDateTime = Datetime.now().format('MM/dd/yyyy HH:mm:ss');
            
            // Get all fields from both old and new records
            Set<String> allFields = new Set<String>();
            if (oldFields != null) {
                allFields.addAll(oldFields.keySet());
            }
            allFields.addAll(newFields.keySet());
            
            for (String field : allFields) {
                // Skip system fields
                if (SYSTEM_FIELDS.contains(field)) {
                    continue;
                }
                
                Object oldVal = (oldFields != null) ? oldFields.get(field) : null;
                Object newVal = newFields.get(field);
                
                // Proper null handling and comparison
                String oldStr = (oldVal != null) ? String.valueOf(oldVal) : '';
                String newStr = (newVal != null) ? String.valueOf(newVal) : '';
                
                // Check if values are different
                Boolean valuesChanged = false;
                if (oldVal == null && newVal != null) {
                    valuesChanged = true;
                } else if (oldVal != null && newVal == null) {
                    valuesChanged = true;
                } else if (oldVal != null && newVal != null && !oldStr.equals(newStr)) {
                    valuesChanged = true;
                }
                
                if (valuesChanged) {
                    // URL encode values to match the SObjectChangeLogger format
                    String encodedOldValue = EncodingUtil.urlEncode(oldStr, 'UTF-8');
                    String encodedNewValue = EncodingUtil.urlEncode(newStr, 'UTF-8');
                    
                    String fieldLabel = getFieldLabel(objectApiName, field);
                    
                    Map<String, Object> changeEntry = new Map<String, Object>{
                        'recordName' => recordName,
                        'parentId' => String.valueOf(record.Id),
                        'fieldLabel' => fieldLabel,
                        'oldValue' => encodedOldValue,
                        'newValue' => encodedNewValue,
                        'modifiedDateTime' => modifiedDateTime,
                        'modifiedById' => UserInfo.getUserId()
                    };
                    
                    // Add to field changes
                    if (!fieldChanges.containsKey(field)) {
                        fieldChanges.put(field, new List<Map<String, Object>>());
                    }
                    fieldChanges.get(field).add(changeEntry);
                }
            }
            
            return fieldChanges;
        } catch (Exception e) {
            NileException.logException(e);
            throw new AuraHandledException('Failed to generate change log entry: ' + e.getMessage());
        }
    }
    
    /**
     * Get record name for display (matching SObjectChangeLogger logic)
     */
    private static String getRecordName(SObject record) {
        try {
            String[] nameFields = new String[]{'Name', 'Subject', 'CaseNumber', 'Title', 'LastName'};
            
            for (String nameField : nameFields) {
                try {
                    Object nameValue = record.get(nameField);
                    if (nameValue != null) {
                        return String.valueOf(nameValue);
                    }
                } catch (Exception e) {
                    // Field doesn't exist on this object, continue
                }
            }
            
            // Return empty string to match SObjectChangeLogger format
            return '';
        } catch (Exception e) {
            NileException.logException(e);
            // Return empty string as fallback
            return '';
        }
    }
    
    public class LogChangeRequest {
        @InvocableVariable(required=true label='Object API Name')
        public String objectApiName;
        
        @InvocableVariable(label='New Records Collection')
        public List<SObject> newRecords;
        
        @InvocableVariable(label='Old Records Collection')
        public List<SObject> oldRecords;
        
        // Keeping these for backward compatibility but not using them in the new implementation
        @InvocableVariable(label='New Records JSON (deprecated)')
        public String newRecordsJson;
        
        @InvocableVariable(label='Old Records JSON (deprecated)')
        public String oldRecordsJson;
    }
    
    public class LogChangeResponse {
        @InvocableVariable 
        public Boolean isSuccess;
        
        @InvocableVariable 
        public String message; 
        
        public LogChangeResponse(Boolean success, String msg) {
            this.isSuccess = success;
            this.message = msg;
        }
    }
}