/**@@
#APEX CLASS NAME  : SObjectChangeLogger
#DESCRIPTION      : This Apex class used to Create Log for Fields History
@@**/
public class SObjectChangeLogger {
    private static Map<Id, Map<String, Object>> oldFieldMap = new Map<Id, Map<String, Object>>();
    
    // System fields to exclude from logging
    private static Set<String> SYSTEM_FIELDS = new Set<String>{
        'LastModifiedDate', 'SystemModstamp', 'LastModifiedById', 'CreatedDate', 
        'CreatedById', 'LastViewedDate', 'LastReferencedDate', 'IsDeleted'
    };

    /**@@
		#Method Name   : captureOldValues
        #DESCRIPTION   : This method is used to Capture old values for any SObject type
        #Paramaters    : oldRecords (List)
    @@**/
    public static void captureOldValues(List<SObject> oldRecords) {
        for (SObject record : oldRecords) {
            oldFieldMap.put(record.Id, record.getPopulatedFieldsAsMap());
        }
    }// END OF METHOD
    
    /**
     * Overloaded method for Map input
     */
    public static void captureOldValues(Map<Id, SObject> oldMap) {
        for (Id recordId : oldMap.keySet()) {
            oldFieldMap.put(recordId, oldMap.get(recordId).getPopulatedFieldsAsMap());
        }
    }// END OF METHOD

    /**@@
		#Method Name   : logChanges
        #DESCRIPTION   : This method is used to Log changes for any SObject type
        #Paramaters    : newRecords (List)
    @@**/
    public static void logChanges(List<SObject> newRecords) {
        Map<Id, SObject> newMap = new Map<Id, SObject>(newRecords);
        processChanges(newMap);
    }// END OF METHOD
    
    /**
     * Overloaded method for Map input
     */
    public static void logChanges(Map<Id, SObject> oldMap, Map<Id, SObject> newMap) {
        processChanges(newMap);
    }// END OF METHOD

    /**@@
		#Method Name   : processChanges
        #DESCRIPTION   : This method is used to Process All Data And generate Logs
        #Paramaters    : newMap (Map)
    @@**/
    private static void processChanges(Map<Id, SObject> newMap) {
        if (newMap.isEmpty()) return;
        
        // Get object type
        String objectType = String.valueOf(newMap.values()[0].getSObjectType());
        
        // Get custom label value for months (e.g., 3, 6, 12)
        Integer monthWindow = Integer.valueOf(Label.Change_Log_File_Rotation_Months);
        
        Date today = Date.today();
        Date fromDate = today;
        
        // Get the last day of the current month
        Integer lastDay = Date.daysInMonth(today.year(), today.month());
        Date toDate = Date.newInstance(today.year(), today.month(), lastDay);
        
        DateTime fromDateTime = DateTime.newInstance(fromDate, Time.newInstance(0, 0, 0, 0));
        DateTime toDateTime = DateTime.newInstance(toDate, Time.newInstance(0, 0, 0, 0));
        
        /*DateTime now = DateTime.now();
        DateTime fromDateTime = now;
        DateTime toDateTime = now.addMinutes(1);*/
        
        String formattedFrom = fromDateTime.format('yyyy-MM-dd');
        String formattedTo = toDateTime.format('yyyy-MM-dd');
        String baseTitle = objectType + '_Change_Log_' + formattedFrom + '_to_' + formattedTo;
        
        Map<Id, ContentVersion> existingVersions = new Map<Id, ContentVersion>();
        Map<Id, Id> recordToExistingDocId = new Map<Id, Id>();
        Map<Id, Map<String, Object>> recordToExistingData = new Map<Id, Map<String, Object>>();
        
        // Get all linked documents
        List<ContentDocumentLink> docLinks = [
            SELECT ContentDocumentId, LinkedEntityId 
            FROM ContentDocumentLink 
            WHERE LinkedEntityId IN :newMap.keySet()
        ];
        
        Set<Id> docIds = new Set<Id>();
        for (ContentDocumentLink cdl : docLinks) {
            docIds.add(cdl.ContentDocumentId);
        }
        
        if (!docIds.isEmpty()) {
            for (ContentVersion cv : [
                SELECT ContentDocumentId, Title, VersionData, CreatedDate 
                FROM ContentVersion 
                WHERE ContentDocumentId IN :docIds 
                AND IsLatest = true
            ]) {
                // Check if file is valid within date window
                /*DateTime created = cv.CreatedDate;
                DateTime expiry = created.addMinutes(1);
                if (now <= expiry && cv.Title.startsWith(objectType + '_Change_Log_')){*/
                Date created = cv.CreatedDate.date();
                Date expiry = created.addMonths(monthWindow);
                if (today <= expiry && cv.Title.startsWith(objectType + '_Change_Log_')) {
                    for (ContentDocumentLink cdl : docLinks) {
                        if (cdl.ContentDocumentId == cv.ContentDocumentId) {
                            recordToExistingDocId.put(cdl.LinkedEntityId, cv.ContentDocumentId);
                            existingVersions.put(cdl.LinkedEntityId, cv);
                            Map<String, Object> existingData = parseExistingJsonContent(cv.VersionData);
                            recordToExistingData.put(cdl.LinkedEntityId, existingData);
                        }
                    }
                }
            }
        }
        
        List<ContentVersion> versionsToInsert = new List<ContentVersion>();
        
        for (Id recordId : newMap.keySet()) {
            SObject newRecord = newMap.get(recordId);
            Map<String, Object> oldFields = oldFieldMap.get(recordId);
            Map<String, Object> newFields = newRecord.getPopulatedFieldsAsMap();
            
            Map<String, List<Map<String, Object>>> fieldChanges = generateChangeLogEntry(newRecord, oldFields, newFields);
            
            if (!fieldChanges.isEmpty()) {
                Map<String, Object> existingData = recordToExistingData.get(recordId);
                Map<String, Object> updatedData = mergeChanges(existingData, fieldChanges);
                
                String jsonContent = JSON.serialize(updatedData);
                Blob logBlob = Blob.valueOf(jsonContent);
                
                String fileTitle;
                Id existingDocId = recordToExistingDocId.get(recordId);
                if (existingDocId != null && existingVersions.containsKey(recordId)) {
                    fileTitle = existingVersions.get(recordId).Title;
                } else {
                    fileTitle = baseTitle;
                }
                
                ContentVersion cv = new ContentVersion(
                    Title = fileTitle,
                    PathOnClient = fileTitle + '.txt',
                    VersionData = logBlob,
                    Origin = 'H',
                    ContentDocumentId = existingDocId
                );
                versionsToInsert.add(cv);
                if (existingDocId == null) {
                    recordToExistingDocId.put(recordId, null); // Mark for new link
                }
            }
        }
        
        if (!versionsToInsert.isEmpty()) {
            insert versionsToInsert;
            createContentDocumentLinks(versionsToInsert, recordToExistingDocId);
        }
    }// END OF METHOD

    /**@@
		#Method Name   : parseExistingJsonContent
        #DESCRIPTION   : This method is used to Parse existing JSON content from ContentVersion
        #Paramaters    : versionData (Blob)
		#Return Type   : Map<String, Object>
    @@**/
    private static Map<String, Object> parseExistingJsonContent(Blob versionData) {
        Map<String, Object> existingData = new Map<String, Object>();
        
        if (versionData != null) {
            try {
                String existingContent = versionData.toString();
                if (String.isNotBlank(existingContent)) {
                    existingData = (Map<String, Object>) JSON.deserializeUntyped(existingContent);
                }
            } catch (Exception e) {
                System.debug('Error parsing existing JSON content: ' + e.getMessage());
                NileException.logException(e);
                // If parsing fails, start with empty map
            }
        }
        
        return existingData;
    }// END OF METHOD

    /**@@
		#Method Name   : mergeChanges
        #DESCRIPTION   : This method is used to Merge new changes with existing data
        #Paramaters    : existingData, newChanges
		#Return Type   : Map<String, Object>
    @@**/
    private static Map<String, Object> mergeChanges(Map<String, Object> existingData, Map<String, List<Map<String, Object>>> newChanges) {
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
    }// END OF METHOD

    /**@@
		#Method Name   : generateChangeLogEntry
        #DESCRIPTION   : This method is used to Generate change log entry in the specified JSON format
        #Paramaters    : record, oldFields, newFields
		#Return Type   : Map<String, List<Map<String, Object>>>
    @@**/
    private static Map<String, List<Map<String, Object>>> generateChangeLogEntry(SObject record, Map<String, Object> oldFields, Map<String, Object> newFields) {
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
                // URL encode values to match your example format
                String encodedOldValue = EncodingUtil.urlEncode(oldStr, 'UTF-8');
                String encodedNewValue = EncodingUtil.urlEncode(newStr, 'UTF-8');
                
                Map<String, Object> changeEntry = new Map<String, Object>{
                    'recordName' => recordName,
                    'parentId' => String.valueOf(record.Id),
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
    }// END OF METHOD

    /**@@
		#Method Name   : getRecordName
        #DESCRIPTION   : This method is used to Get record name for display
        #Paramaters    : record
		#Return Type   : String
    @@**/
    private static String getRecordName(SObject record) {
        String[] nameFields = new String[]{'Name', 'Subject', 'CaseNumber', 'Title', 'LastName'};
        
        for (String nameField : nameFields) {
            try {
                Object nameValue = record.get(nameField);
                if (nameValue != null) {
                    return String.valueOf(nameValue);
                }
            } catch (Exception e) {
                NileException.logException(e);
                // Field doesn't exist on this object, continue
            }
        }
        
        // Return empty string to match your example format
        return '';
    }// END OF METHOD

    /**@@
		#Method Name   : createContentDocumentLinks
        #DESCRIPTION   : This method is used to Create ContentDocumentLinks for new documents
        #Paramaters    : versions, recordToExistingDocId
    @@**/
    private static void createContentDocumentLinks(List<ContentVersion> versions, Map<Id, Id> recordToExistingDocId) {
        List<ContentDocumentLink> links = new List<ContentDocumentLink>();
        
        for (ContentVersion cv : [
            SELECT Id, ContentDocumentId 
            FROM ContentVersion 
            WHERE Id IN :versions
        ]) {
            for (Id recordId : recordToExistingDocId.keySet()) {
                if (recordToExistingDocId.get(recordId) == null) {
                    ContentDocumentLink link = new ContentDocumentLink(
                        ContentDocumentId = cv.ContentDocumentId,
                        LinkedEntityId = recordId,
                        ShareType = 'V',
                        Visibility = 'AllUsers'
                    );
                    links.add(link);
                    recordToExistingDocId.put(recordId, cv.ContentDocumentId);
                    break;
                }
            }
        }

        if (!links.isEmpty()) {
            insert links;
        }
    }// END OF METHOD
}// END OF CLASS