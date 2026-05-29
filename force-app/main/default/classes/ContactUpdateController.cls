public with sharing class ContactUpdateController {
    /**@@
#Method Name   : updateContactFields
#DESCRIPTION   : Updates specified fields of a Contact record using dynamic field names.
#Parameters    : contactId (String), fieldValues (Map<String, Object>)
#Return Type   : void
@@**/
    
    @AuraEnabled
    public static void updateContactFields(String contactId, Map<String, Object> fieldValues) {
        try {
            if (String.isBlank(contactId) || fieldValues == null) {
                throw new AuraHandledException('Missing contactId or field values.');
            }
            
            Contact c = new Contact(Id = contactId);
            
            for (String field : fieldValues.keySet()) {
                if (field != null && fieldValues.get(field) != null) {
                    c.put(field, fieldValues.get(field));
                }
            }
            
            update c;
        } catch (Exception e) {
            NileException.logException(e);
            throw new AuraHandledException('Failed to update contact: ' + e.getMessage());
        }
    }
    
    /**@@
#Class Name    : FieldInfo
#DESCRIPTION   : Wrapper class to hold field information including type.
#Fields        : apiName (String), fieldType (String), label (String)
@@**/
    public class FieldInfo {
        @AuraEnabled public String apiName { get; set; }
        @AuraEnabled public String fieldType { get; set; }
        @AuraEnabled public String label { get; set; }
    }
    
    /**@@
#Class Name    : ContactWithFields
#DESCRIPTION   : Wrapper class to return Contact record and associated field information.
#Fields        : contact (Contact), fieldInfos (List<FieldInfo>)
@@**/
    public class ContactWithFields {
        @AuraEnabled public Contact contact { get; set; }
        @AuraEnabled public List<FieldInfo> fieldInfos { get; set; }
        @AuraEnabled public List<String> fieldNames { get; set; } // Keep for backward compatibility
    }
    
    /**@@
#Method Name   : getContactInfo
#DESCRIPTION   : Retrieves a Contact record and its fields defined in a field set with type information.
#Parameters    : contactId (String)
#Return Type   : ContactWithFields
@@**/
    @AuraEnabled
    public static ContactWithFields getContactInfo(String contactId) {
        try{
            String fieldSetName = Label.Contact_FieldSet_For_Popup;
            Schema.SObjectType contactType = Contact.SObjectType;
            Schema.DescribeSObjectResult describeResult = contactType.getDescribe();
            Schema.FieldSet fieldSet = describeResult.fieldSets.getMap().get(fieldSetName);
            
            if (fieldSet == null) {
                throw new AuraHandledException('Field Set not found: ' + fieldSetName);
            }
            
            List<String> fieldNames = new List<String>();
            List<FieldInfo> fieldInfos = new List<FieldInfo>();
            Map<String, Schema.SObjectField> fieldMap = describeResult.fields.getMap();
            
            for (Schema.FieldSetMember f : fieldSet.getFields()) {
                String fieldApiName = f.getFieldPath();
                fieldNames.add(fieldApiName);
                
                // Get field type information
                FieldInfo fieldInfo = new FieldInfo();
                fieldInfo.apiName = fieldApiName;
                fieldInfo.label = f.getLabel();
                
                // Get field type from describe
                Schema.SObjectField fieldToken = fieldMap.get(fieldApiName);
                if (fieldToken != null) {
                    Schema.DescribeFieldResult fieldDescribe = fieldToken.getDescribe();
                    fieldInfo.fieldType = String.valueOf(fieldDescribe.getType());
                }
                
                fieldInfos.add(fieldInfo);
            }
            
            if (!fieldNames.contains('Id')) {
                fieldNames.add('Id');
            }
            
            String soql = 'SELECT ' + String.join(fieldNames, ',') + ' FROM Contact WHERE Id = :contactId LIMIT 1';
            Contact c = Database.query(soql);
            
            ContactWithFields response = new ContactWithFields();
            response.contact = c;
            response.fieldNames = fieldNames; // Keep for backward compatibility
            response.fieldInfos = fieldInfos;
            
            return response;
        } catch (Exception e) {
            NileException.logException(e);
            throw new AuraHandledException('Failed to get contact info: ' + e.getMessage());
        }
    }
    
    /**@@
#Method Name   : getFieldTypeInfo
#DESCRIPTION   : Returns field type information for given field API names.
#Parameters    : fieldApiNames (List<String>)
#Return Type   : List<FieldInfo>
@@**/
    @AuraEnabled
    public static List<FieldInfo> getFieldTypeInfo(List<String> fieldApiNames) {
        try{
            List<FieldInfo> fieldInfos = new List<FieldInfo>();
            
            Schema.DescribeSObjectResult describeResult = Contact.SObjectType.getDescribe();
            Map<String, Schema.SObjectField> fieldMap = describeResult.fields.getMap();
            
            for (String fieldApiName : fieldApiNames) {
                FieldInfo fieldInfo = new FieldInfo();
                fieldInfo.apiName = fieldApiName;
                
                Schema.SObjectField fieldToken = fieldMap.get(fieldApiName);
                if (fieldToken != null) {
                    Schema.DescribeFieldResult fieldDescribe = fieldToken.getDescribe();
                    fieldInfo.fieldType = String.valueOf(fieldDescribe.getType());
                    fieldInfo.label = fieldDescribe.getLabel();
                }
                
                fieldInfos.add(fieldInfo);
            }
            
            return fieldInfos;
        } catch (Exception e) {
            NileException.logException(e);
            throw new AuraHandledException('Failed to get field type info: ' + e.getMessage());
        }
    }
}