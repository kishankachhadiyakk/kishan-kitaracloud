/**@@
#APEX CLASS NAME  : ContactCreationController
#DESCRIPTION      : This Apex class used to Create New Contact
@@**/
public class ContactCreationController {
    
    /**@@
        #Method Name   : getFieldSetFields
        #DESCRIPTION   : This method is used to get Contact Fields using FieldSet
        #Paramaters    : fieldSetName (String)
        #Return Type   : List<FieldDetail>
    @@**/
    @AuraEnabled
    public static List<FieldDetail> getFieldSetFields(String fieldSetName) {
        try{
            Schema.FieldSet fieldSet = Schema.SObjectType.Contact.fieldSets.getMap().get(fieldSetName);
            system.debug('fieldset=='+fieldSet);
            List<FieldDetail> fieldDetails = new List<FieldDetail>();
            if (fieldSet != null) {
                // Build a map of field types
                Map<String, Schema.SObjectField> fieldsMap = Schema.SObjectType.Contact.fields.getMap();
                system.debug('fieldsMap=='+fieldsMap);
                // Query the record dynamically
                List<String> fieldApiNames = new List<String>();
                for (Schema.FieldSetMember fsm : fieldSet.getFields()) {
                    fieldApiNames.add(fsm.getFieldPath());
                }
                
                // Populate FieldDetail list with type, value, and metadata
                for (Schema.FieldSetMember fsm : fieldSet.getFields()) {
                    system.debug(fsm+'===========================');
                    Schema.SObjectField fieldSchema = fieldsMap.get(fsm.getFieldPath());
                    Schema.DescribeFieldResult fieldDescribe = fieldSchema.getDescribe();
                    
                    String type = fieldDescribe.getType().name();
                    String label = fsm.getLabel() == 'Name' ? 'Contact Name' : fsm.getLabel();
                    
                    // Get reference object API name if it's a reference field
                    String referenceObjectName = null;
                    
                    FieldDetail fieldDetail = new FieldDetail();
                    
                    if (type == 'REFERENCE') {
                        List<Schema.sObjectType> referenceTo = fieldDescribe.getReferenceTo();
                        if (!referenceTo.isEmpty()) {
                            system.debug(referenceTo+'===referenceTo');
                            system.debug(referenceTo[0].getDescribe().getLabel()+'=====referenceTo[0].getDescribe().getName()');
                            referenceObjectName = referenceTo[0].getDescribe().getName();
                            fieldDetail.refObjectLabel = referenceTo[0].getDescribe().getLabel();
                        }
                    }
                    
                    fieldDetail.label = label;
                    fieldDetail.apiName = fsm.getFieldPath();
                    fieldDetail.type = type;
                    fieldDetail.referenceObjectName = referenceObjectName;
                    fieldDetail.required = fsm.getRequired();                    
                    fieldDetails.add(fieldDetail);
                }
            }
            system.debug('===fieldDetails==='+fieldDetails);
            return fieldDetails;
        }catch (Exception ex){NileException.logException(ex);return null;
                             } //End of catch
    } // End Of Method - getFieldSetFields
    
    /**@@
        #Method Name   : saveUpdatedFields
        #DESCRIPTION   : This method is used to update Contact record
        #Paramaters    : Map<String, Object>
        #Return Type   : Contact
    @@**/
    @AuraEnabled
    public static Contact createContact(Map<String, Object> fieldValues) {
        try {
            Contact newContact = new Contact();
            
            for (String fieldName : fieldValues.keySet()) {
                newContact.put(fieldName, fieldValues.get(fieldName));
            }
            
            if (newContact.Contact_Type__c == 'Partner Customer' && newContact.Partner_Account_ID__c == null) {
                throw new AuraHandledException('Partner Account is required for Partner Contacts');
            }
            if (newContact.Contact_Type__c == 'End Customer' && newContact.AccountId == null) {
                throw new AuraHandledException('Account is required for End Customer Contacts');
            }
             // Check for duplicates
        List<Contact> conlist = new List<Contact>{newContact};
        List<Datacloud.FindDuplicatesResult> dupResults = Datacloud.FindDuplicates.findDuplicates(conlist);
        if (!dupResults.isEmpty()) {
            String errorMessage = 'Duplicate detected: ';
            Boolean duplicateFound = false;

            for (Datacloud.FindDuplicatesResult result : dupResults) {
                if (!result.getDuplicateResults().isEmpty()) {
                    for (Datacloud.DuplicateResult duplicate : result.getDuplicateResults()) {
                        if (!duplicate.getMatchResults().isEmpty()) {
                            for (Datacloud.MatchResult match : duplicate.getMatchResults()) {
                                if (!match.getMatchRecords().isEmpty()) {
                                    duplicateFound = true;
                                    for (Datacloud.MatchRecord matchRecord : match.getMatchRecords()) {
                                        SObject matchedContact = matchRecord.getRecord();
                                        errorMessage += 'Matched Contact Name: ' + matchedContact.get('Name') + ', ';
                                        errorMessage += 'Matched Email: ' + matchedContact.get('Email') + '; ';
                                    }
                                }
                            }
                        }
                    }
                }
            }

            if (duplicateFound) {
                throw new AuraHandledException(errorMessage.trim());
            }
        }
		system.debug(newContact+'newContact===========');
        // If no duplicates, insert the contact
        insert newContact;
        return newContact;
            
        } catch (AuraHandledException ex) {throw ex;
        }catch (Exception ex){NileException.logException(ex);return null;
                             } //End of catch
    } // End Of Method - createContact
    
    /**@@
        #Method Name   : getPicklistValues
        #DESCRIPTION   : This method is used to get picklist Values dynamically based on Object name and field name
        #Paramaters    : String, String
        #Return Type   : List<Map<String, String>>
    @@**/
    @AuraEnabled
    public static List<Map<String, String>> getPicklistValues(String objectName, String fieldName) {
        
        try {
            List<Map<String, String>> picklistOptions = ContactUtil.getPicklistValues(objectName, fieldName);
            return picklistOptions;
        } catch (Exception e) {NileException.logException(e);throw new AuraHandledException('Failed to getPicklistValues: ' + e.getMessage());
        }  
    } // End Of Method - getPicklistValues
    
     /**@@
    #Method Name   : retriveFieldsApiName
    #DESCRIPTION   : This method is used to get Field Api Name from Field Set for Lookup Record
    #Paramaters    : String
    #Return Type   : List<String>
    @@**/
    @AuraEnabled
    public static List<String> retriveFieldsApiName(String objectName){
        try{
            List<String> fieldApiNames = ContactUtil.retriveFieldsApiName(objectName);
            return fieldApiNames;    
        }catch (Exception ex){NileException.logException(ex);}return null;
    } // End Of Method - retriveFieldsApiName
    
     /**@@
        #Method Name   : retriveNewCreatedRecord
        #DESCRIPTION   : This method is used to get New Created Record
        #Paramaters    : String, String
        #Return Type   : List<String>
    @@**/
    @AuraEnabled
    public static sObject retrieveNewCreatedRecord(String objectName, String recordId) {
        try {
            // Get the sObject type from the object name
            Schema.SObjectType sObjectType = Schema.getGlobalDescribe().get(objectName);
            if (sObjectType == null) {
                throw new IllegalArgumentException('Invalid object name: ' + objectName);
            }
            
            // Dynamically construct the SOQL query
            String sQuery = 'SELECT Id, Name FROM ' + objectName + ' WHERE Id = :recordId';
            sObject record = Database.query(sQuery);
            return record; 
        } catch (Exception e) {NileException.logException(e);System.debug('Error in retrieveNewCreatedRecord: ' + e.getMessage());return null;
        }
    } // End Of Method - retriveNewCreatedRecord
    
    public class FieldDetail {
        @AuraEnabled public String label { get; set; }
        @AuraEnabled public String apiName { get; set; }
        @AuraEnabled public String type { get; set; }
        @AuraEnabled public String referenceObjectName { get; set; }
        @AuraEnabled public String refObjectLabel { get; set; }
        @AuraEnabled public boolean required { get; set; }
        @AuraEnabled public String fieldName;
        @AuraEnabled public Boolean isInput = false;
        @AuraEnabled public Boolean isPicklist = false;
        @AuraEnabled public List<Map<String, String>> picklistValues;
        
        // Default constructor
        public FieldDetail() {}
    }
}// End Of Class