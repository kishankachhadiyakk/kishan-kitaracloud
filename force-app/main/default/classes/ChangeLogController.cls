/**@@
#APEX CLASS NAME  : ChangeLogController
#DESCRIPTION      : This Apex class used to Get Log Data
@@**/
public without sharing class ChangeLogController {
    
    /**@@
		#Method Name   : getChangeLogData
        #DESCRIPTION   : This method is used to Get Log Data
        #Paramaters    : recordId
		#Return Type   : List<String>
    @@**/
    @AuraEnabled(cacheable=true)
public static List<String> getChangeLogData(Id recordId) {
    List<String> changeLogDataList = new List<String>();
    
    try {
        // Get the object type
        String objectType = recordId.getSObjectType().getDescribe().getName();
        String titlePattern = objectType + '_Change_Log';
        
        // Query Attachments with the change log title pattern
        system.debug('recordId@@' + recordId);
        List<Attachment> changeLogAttachments = [
            SELECT Id, Name, Body, ParentId 
            FROM Attachment 
            WHERE ParentId = :recordId 
            AND Name LIKE :('%' + titlePattern + '%')
            ORDER BY CreatedDate DESC
            LIMIT 10
        ];
        
        // Get field metadata for the object
        Map<String, String> fieldDataTypes = getFieldDataTypes(objectType);
        
        // Extract JSON data from each attachment
        for (Attachment att : changeLogAttachments) {
            if (att.Body != null) {
                String jsonContent = att.Body.toString();
                if (String.isNotBlank(jsonContent)) {
                    // Enhance the JSON with user names and field data types
                    String enhancedJson = enhanceJsonWithUserNamesAndDataTypes(jsonContent, fieldDataTypes);
                    changeLogDataList.add(enhancedJson);
                }
            }
        }
        
    } catch (Exception e) {
        System.debug('Error in getChangeLogData: ' + e.getMessage());
        throw new AuraHandledException('Error retrieving change log data: ' + e.getMessage());
    }
    
    return changeLogDataList;
}// END OF METHOD
    
    /**@@
		#Method Name   : getFieldDataTypes
        #DESCRIPTION   : This method is used to Get field data types for a given object
        #Paramaters    : objectType
		#Return Type   : Map<String, String>
    @@**/
    private static Map<String, String> getFieldDataTypes(String objectType) {
        Map<String, String> fieldDataTypes = new Map<String, String>();
         
        try {
            // Get the SObject type
            Schema.SObjectType sObjectType = Schema.getGlobalDescribe().get(objectType);
            if (sObjectType != null) {
                // Get field describe information
                Map<String, Schema.SObjectField> fieldMap = sObjectType.getDescribe().fields.getMap();
                
                for (String fieldName : fieldMap.keySet()) {
                    Schema.DescribeFieldResult fieldDescribe = fieldMap.get(fieldName).getDescribe();
                    String dataType = getDisplayDataType(fieldDescribe.getType());
                    fieldDataTypes.put(fieldName.toLowerCase(), dataType);
                }
            }
        } catch (Exception e) {
            System.debug('Error getting field data types: ' + e.getMessage());
            NileException.logException(e);
        }
        
        return fieldDataTypes;
    }// END OF METHOD
    
    /**@@
		#Method Name   : getDisplayDataType
        #DESCRIPTION   : This method is used to Convert Schema.DisplayType to user-friendly string
        #Paramaters    : dataType
		#Return Type   : String
    @@**/
    private static String getDisplayDataType(Schema.DisplayType dataType) {
        switch on dataType {
            when STRING {
                return 'Text';
            }
            when TEXTAREA {
                return 'Text Area';
            }
            when INTEGER {
                return 'Number';
            }
            when DOUBLE {
                return 'Number';
            }
            when CURRENCY {
                return 'Currency';
            }
            when PERCENT {
                return 'Percent';
            }
            when DATE {
                return 'Date';
            }
            when DATETIME {
                return 'Date/Time';
            }
            when TIME {
                return 'Time';
            }
            when BOOLEAN {
                return 'Checkbox';
            }
            when PICKLIST {
                return 'Picklist';
            }
            when MULTIPICKLIST {
                return 'Multi-Select Picklist';
            }
            when EMAIL {
                return 'Email';
            }
            when PHONE {
                return 'Phone';
            }
            when URL {
                return 'URL';
            }
            when REFERENCE {
                return 'Lookup';
            }
            when COMBOBOX {
                return 'Picklist';
            }
            when ENCRYPTEDSTRING {
                return 'Text (Encrypted)';
            }
            when LOCATION {
                return 'Geolocation';
            }
            when ADDRESS {
                return 'Address';
            }
            when JSON {
                return 'JSON';
            }
            when LONG {
                return 'Number';
            }
            when BASE64 {
                return 'Base64';
            }
            when ID {
                return 'ID';
            }
            when else {
                return 'Text';
            }
        }
    }// END OF METHOD
    
    /**@@
		#Method Name   : enhanceJsonWithUserNamesAndDataTypes
        #DESCRIPTION   : This method is used to Enhance JSON data with user names and field data types
        #Paramaters    : originalJson, fieldDataTypes
		#Return Type   : String
    @@**/
    private static String enhanceJsonWithUserNamesAndDataTypes(String originalJson, Map<String, String> fieldDataTypes) {
        try {
            Map<String, Object> jsonMap = (Map<String, Object>) JSON.deserializeUntyped(originalJson);
            
            // Collect all user IDs
            Set<Id> userIds = new Set<Id>();
            collectUserIds(jsonMap, userIds);
            
            // Query user names
            Map<Id, String> userIdToName = new Map<Id, String>();
            if (!userIds.isEmpty()) {
                for (User u : [SELECT Id, Name FROM User WHERE Id IN :userIds LIMIT 100]) {
                    userIdToName.put(u.Id, u.Name);
                }
            }
            
            // Add user names and field data types to the JSON structure
            addUserNamesAndDataTypesToJson(jsonMap, userIdToName, fieldDataTypes);
            
            return JSON.serialize(jsonMap);
            
        } catch (Exception e) {
            System.debug('Error enhancing JSON with user names and data types: ' + e.getMessage());
            NileException.logException(e);
            return originalJson;
        }
    }// END OF METHOD
    
    /**@@
		#Method Name   : collectUserIds
        #DESCRIPTION   : This method is used to Recursively collect user IDs from JSON structure
        #Paramaters    : jsonObj, userIds
    @@**/
    private static void collectUserIds(Object jsonObj, Set<Id> userIds) {
        if (jsonObj instanceof Map<String, Object>) {
            Map<String, Object> jsonMap = (Map<String, Object>) jsonObj;
            
            for (String key : jsonMap.keySet()) {
                Object value = jsonMap.get(key);
                
                if (key == 'modifiedById' && value instanceof String) {
                    String userId = (String) value;
                    if (userId.startsWith('005') && (userId.length() == 15 || userId.length() == 18)) {
                        try {
                            userIds.add(Id.valueOf(userId));
                        } catch (Exception e) {
                            // Invalid ID format, skip
                        }
                    }
                } else {
                    collectUserIds(value, userIds);
                }
            }
            
        } else if (jsonObj instanceof List<Object>) {
            List<Object> jsonList = (List<Object>) jsonObj;
            for (Object item : jsonList) {
                collectUserIds(item, userIds);
            }
        }
    }// END OF METHOD
    
    /**@@
		#Method Name   : addUserNamesAndDataTypesToJson
        #DESCRIPTION   : This method is used to Recursively add user names and field data types to JSON structure
        #Paramaters    : jsonObj, userIdToName, fieldDataTypes
    @@**/
    private static void addUserNamesAndDataTypesToJson(Object jsonObj, Map<Id, String> userIdToName, Map<String, String> fieldDataTypes) {
        if (jsonObj instanceof Map<String, Object>) {
            Map<String, Object> jsonMap = (Map<String, Object>) jsonObj;
            
            // Check if this is the "Updated" section
            if (jsonMap.containsKey('Updated')) {
                Object updatedSection = jsonMap.get('Updated');
                if (updatedSection instanceof Map<String, Object>) {
                    Map<String, Object> updatedMap = (Map<String, Object>) updatedSection;
                    
                    // Process each field in the Updated section
                    for (String fieldName : updatedMap.keySet()) {
                        Object fieldChanges = updatedMap.get(fieldName);
                        if (fieldChanges instanceof List<Object>) {
                            List<Object> changesList = (List<Object>) fieldChanges;
                            for (Object changeObj : changesList) {
                                if (changeObj instanceof Map<String, Object>) {
                                    Map<String, Object> changeMap = (Map<String, Object>) changeObj;
                                    
                                    // Add user name
                                    if (changeMap.containsKey('modifiedById')) {
                                        String userId = (String) changeMap.get('modifiedById');
                                        try {
                                            Id userIdConverted = Id.valueOf(userId);
                                            if (userIdToName.containsKey(userIdConverted)) {
                                                changeMap.put('modifiedByName', userIdToName.get(userIdConverted));
                                            }
                                        } catch (Exception e) {
                                            // Invalid ID format, skip
                                        }
                                    }
                                    
                                    // Add field data type
                                    String dataType = fieldDataTypes.get(fieldName.toLowerCase());
                                    if (String.isNotBlank(dataType)) {
                                        changeMap.put('fieldDataType', dataType);
                                    } else {
                                        changeMap.put('fieldDataType', 'Text'); // Default fallback
                                    }
                                }
                            }
                        }
                    }
                }
            }
            
            // Continue recursively for other parts of the JSON
            for (String key : jsonMap.keySet()) {
                Object value = jsonMap.get(key);
                if (!key.equals('Updated')) { // Skip Updated section as we've already processed it
                    addUserNamesAndDataTypesToJson(value, userIdToName, fieldDataTypes);
                }
            }
            
        } else if (jsonObj instanceof List<Object>) {
            List<Object> jsonList = (List<Object>) jsonObj;
            for (Object item : jsonList) {
                addUserNamesAndDataTypesToJson(item, userIdToName, fieldDataTypes);
            }
        }
    }// END OF METHOD
    
    /**@@
		#Method Name   : getChangeLogDataForRecords
        #DESCRIPTION   : This method is used to Get change log data for multiple records (batch processing)
        #Paramaters    : recordIds
		#Return Type   : Map<Id, List<String>>
    @@**/
    @AuraEnabled(cacheable=true)
    public static Map<Id, List<String>> getChangeLogDataForRecords(List<Id> recordIds) {
        Map<Id, List<String>> resultMap = new Map<Id, List<String>>();
        
        for (Id recordId : recordIds) {
            resultMap.put(recordId, getChangeLogData(recordId));
        }
        
        return resultMap;
    }// END OF METHOD
}// END OF CLASS