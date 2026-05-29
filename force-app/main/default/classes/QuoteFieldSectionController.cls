/**@@
    #Class Name    : QuoteFieldSectionController
    #DESCRIPTION   : This controller provides field-level metadata and values from a field set
                     on the SBQQ__Quote__c object. It's primarily used for dynamic UI rendering.
@@**/
public with sharing class QuoteFieldSectionController {
    
    /**@@
        #Inner Class   : FieldDetail
        #DESCRIPTION   : Wrapper class to hold metadata and value details for each field 
                         in the field set, including label, type, value, and related object info.
        #Fields        : label (String), apiName (String), value (String), displayValue (String),
                         url (String), type (String), referenceObjectName (String), refObjectLabel (String)
    @@**/
    public class FieldDetail {
        @AuraEnabled public String label { get; set; }
        @AuraEnabled public String apiName { get; set; }
        @AuraEnabled public String value { get; set; }
        @AuraEnabled public String displayValue { get; set; }
        @AuraEnabled public String url { get; set; }
        @AuraEnabled public String type { get; set; }
        @AuraEnabled public String referenceObjectName { get; set; }
        @AuraEnabled public String refObjectLabel { get; set; }
    }
    
    /**@@
        #Method Name   : getquoteFieldSetFields
        #DESCRIPTION   : Retrieves a list of field details (labels, values, types, etc.)
                         for the fields defined in a field set on the SBQQ__Quote__c object.
                         Handles both standard and reference fields.
        #Parameters    : fieldSetName (String) – API name of the field set on SBQQ__Quote__c
                         recordId (Id) – Id of the SBQQ__Quote__c record to fetch values from
        #Return Type   : List<FieldDetail> – list of field metadata and values to render in UI
    @@**/
    @AuraEnabled
    public static List<FieldDetail> getquoteFieldSetFields(String fieldSetName, Id recordId) {
        try {
            List<FieldDetail> fieldDetails = new List<FieldDetail>();
            
            Schema.FieldSet fieldSet = Schema.SObjectType.SBQQ__Quote__c.fieldSets.getMap().get(fieldSetName);
            if (fieldSet == null) {
                return fieldDetails; // empty list if fieldset not found
            }
            
            Set<String> fieldApiNames = new Set<String>();
            for (Schema.FieldSetMember fsm : fieldSet.getFields()) {
                fieldApiNames.add(fsm.getFieldPath());
            }
            
            Map<String, Schema.SObjectField> fieldsMap = Schema.SObjectType.SBQQ__Quote__c.fields.getMap();
            
            // Build list of SOQL fields including related fields for references
            Set<String> queryFields = new Set<String>();
            for (String fName : fieldApiNames) {
                if (!fieldsMap.containsKey(fName)) continue;
                
                Schema.DescribeFieldResult d = fieldsMap.get(fName).getDescribe();
                
                if (d.getType() == Schema.DisplayType.REFERENCE) {
                    // Add lookup id field
                    queryFields.add(fName);
                    
                    // Add related object Name field, using the correct relationship name
                    String relName = d.getRelationshipName();
                    if (relName != null) {
                        queryFields.add(relName + '.Name');
                    }
                } else {
                    queryFields.add(fName);
                }
            }
            
            // Build the SOQL string
            String fieldsString = String.join(new List<String>(queryFields), ', ');
            String query = 'SELECT ' + fieldsString + ' FROM SBQQ__Quote__c WHERE Id = :recordId';
            
            SBQQ__Quote__c quoteRecord = Database.query(query);
            
            // Build FieldDetail list
            for (String fName : fieldApiNames) {
                if (!fieldsMap.containsKey(fName)) continue;
                
                Schema.DescribeFieldResult d = fieldsMap.get(fName).getDescribe();
                
                FieldDetail fd = new FieldDetail();
                fd.apiName = fName;
                fd.label = d.getLabel();
                Object val = quoteRecord.get(fName);
                
                if (d.getType() == Schema.DisplayType.REFERENCE) {
                    fd.value = val != null ? String.valueOf(val) : null;
                    
                    String relName = d.getRelationshipName();
                    if (relName != null) {
                        SObject related = quoteRecord.getSObject(relName);
                        if (related != null && related.get('Name') != null) {
                            fd.displayValue = String.valueOf(related.get('Name'));
                            fd.url = '/' + val; 
                        }
                        fd.referenceObjectName = d.getReferenceTo()[0].getDescribe().getName();
                        fd.refObjectLabel = d.getReferenceTo()[0].getDescribe().getLabel();
                    }
                } else {
                    fd.value = val != null ? String.valueOf(val) : null;
                }
                
                fd.type = d.getType().name();
                
                fieldDetails.add(fd);
            }
            
            return fieldDetails;
            
        } catch (Exception ex) {
            NileException.logException(ex);
            System.debug('Error in getquoteFieldSetFields: ' + ex.getMessage());
            return null;
        }
    }
}