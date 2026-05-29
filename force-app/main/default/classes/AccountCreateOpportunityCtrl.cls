/**@@
#APEX CLASS NAME  : AccountCreateOpportunityCtrl
#DESCRIPTION      : This Apex class used to Create New Opportunity
@@**/
public class AccountCreateOpportunityCtrl {
	/**@@
        #Method Name   : getFieldSetFields
        #DESCRIPTION   : This method is used to get Opportunity Fields using FieldSet
        #Paramaters    : fieldSetName (String), AccountId (Id)
        #Return Type   : List<FieldDetail>
    @@**/
    @AuraEnabled
    public static List<FieldDetail> getFieldSetFields(String fieldSetName, Id recordId) {
        try{
            String sobjType;
            String accountName = [SELECT Id,Name FROM Account Where id =:recordId].Name;
            if (recordId != null) {
                Schema.SObjectType objType = recordId.getSObjectType();
                System.debug('SObject Type: ' + objType);
                sobjType = objType.getDescribe().getName();
            }
            Schema.FieldSet fieldSet = Schema.SObjectType.Opportunity.fieldSets.getMap().get(fieldSetName);
            List<FieldDetail> fieldDetails = new List<FieldDetail>();
            if (fieldSet != null) {
                // Build a map of field types
                Map<String, Schema.SObjectField> fieldsMap = Schema.SObjectType.Opportunity.fields.getMap();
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
                    String label = fsm.getLabel() == 'Name' ? 'Opportunity Name' : fsm.getLabel();
                    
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
                            if(referenceObjectName == sobjType){                           
                                fieldDetail.value = String.valueOf(recordId);
                                fieldDetail.accountName = accountName;
                            }
                            if(referenceObjectName == 'Pricebook2'){ 
                                Pricebook2 pb2 = [select Id, Name, IsActive from PriceBook2 where IsStandard=True LIMIT 1];
                                fieldDetail.value = pb2.Id;
                            }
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
    }
    
     /**@@
        #Method Name   : getPicklistValues
        #DESCRIPTION   : This method is used to get picklist Values dynamically based on Object name and field name
        #Paramaters    : String, String
        #Return Type   : List<Map<String, String>>
    @@**/
    @AuraEnabled
    public static List<Map<String, String>> getPicklistValues(String objectName, String fieldName) {
        
        try {
            List<Map<String, String>> picklistOptions = OpportunityUtil.getPicklistValues(objectName, fieldName);
            return picklistOptions;
        } catch (Exception e) {NileException.logException(e);throw new AuraHandledException('Failed to getPicklistValues: ' + e.getMessage());
        }  
    }
    
    
     /**@@
        #Method Name   : saveUpdatedFields
        #DESCRIPTION   : This method is used to update SBQQ__Quote__c record
        #Paramaters    : Id, Map<String, Object>
        #Return Type   : SBQQ__Quote__c
    @@**/
    @AuraEnabled
    public static String createOpportunity(Map<String, Object> fieldValues, String recordId) {
        try{
            Opportunity oppCreate = new Opportunity();
            system.debug(fieldValues+'=========fieldValues');
            
            for (String fieldName : fieldValues.keySet()) {
                // Get the actual field type using Schema
                Schema.DisplayType fieldType = Schema.SObjectType.Opportunity.fields.getMap().get(fieldName).getDescribe().getType();
                
                // Convert value based on field type
                Object fieldValue = fieldValues.get(fieldName);
                system.debug(fieldType+'==fieldType=='+fieldValue+'==fieldValue==');
                system.debug(fieldValue+'--------------');
                if(fieldValue == Constant.OPPORTUNITY_INITIATED_BY_PARTNER_INITIATED || fieldValue == Constant.OPPORTUNITY_INITIATED_BY_JOINT_INITIATED || fieldValue == Constant.OPPORTUNITY_INITIATED_BY_NILE_INITIATED){
                    Account acc = [SELECT Id, BillingStreet,BillingCity,BillingState,BillingCountry,BillingPostalCode,ShippingStreet, ShippingState, ShippingCity, ShippingCountry, ShippingPostalCode FROM Account Where id =:recordId];
                    //String countryValue = String.isBlank(acc.BillingCountry) ? 'United States' : acc.BillingCountry;
                    String shipCountryValue;
                    if(acc.BillingCountry == null){
                        shipCountryValue = 'US';
                    }else {
                        // Fetch a specific record using SOQL 
                        List<Country_Mapping__mdt> countryRecord = [SELECT DeveloperName, Correct_Abbreviation__c FROM Country_Mapping__mdt WHERE Input__c =: acc.ShippingCountry LIMIT 1];
                        
                        if (!countryRecord.isEmpty()) {
                            shipCountryValue =  countryRecord[0].Correct_Abbreviation__c;
                        } else {
                            shipCountryValue = 'US';
                        }
                    }
                    String shipStateValue = '';
                    List<State_Map__mdt> stateRecordMDT = [SELECT DeveloperName, Correct_Abbreviation__c FROM State_Map__mdt WHERE Input__c =: acc.ShippingState LIMIT 1];
                        if (!stateRecordMDT.isEmpty()) {
                            shipStateValue =  stateRecordMDT[0].Correct_Abbreviation__c;
                        } else {
                            shipStateValue = '';
                        }
                    if(fieldValue == Constant.OPPORTUNITY_INITIATED_BY_NILE_INITIATED){
                        String billingStateValue = '';
                        List<State_Map__mdt> billstateRecordMDT = [SELECT DeveloperName, Correct_Abbreviation__c FROM State_Map__mdt WHERE Input__c =: acc.BillingState LIMIT 1];
                        if (!billstateRecordMDT.isEmpty()) {
                            billingStateValue =  billstateRecordMDT[0].Correct_Abbreviation__c;
                        } else {
                            billingStateValue = '';
                        }
                        
                        String billCountryValue;
                        // Fetch a specific record using SOQL 
                        List<Country_Mapping__mdt> billcountryRecord = [SELECT DeveloperName, Correct_Abbreviation__c FROM Country_Mapping__mdt WHERE Input__c =: acc.BillingCountry LIMIT 1];
                        
                        if (!billcountryRecord.isEmpty()) {
                            billCountryValue =  billcountryRecord[0].Correct_Abbreviation__c;
                        } else {
                            billCountryValue = 'US';
                        }
                        
                        oppCreate.put('Billing_Address__Street__s', acc.BillingStreet);
                        oppCreate.put('Billing_Address__City__s', acc.BillingCity);
                        oppCreate.put('Billing_Address__StateCode__s', billingStateValue);
                        oppCreate.put('Billing_Address__CountryCode__s', billCountryValue);
                        oppCreate.put('Billing_Address__PostalCode__s', acc.BillingPostalCode);
                    }
                    oppCreate.put('Shipping_Address__Street__s', acc.ShippingStreet);
                    oppCreate.put('Shipping_Address__City__s', acc.ShippingCity);
                    oppCreate.put('Shipping_Address__StateCode__s', shipStateValue);
                    oppCreate.put('Shipping_Address__CountryCode__s', shipCountryValue);
                    oppCreate.put('Shipping_Address__PostalCode__s', acc.ShippingPostalCode);
                }
                switch on fieldType {
                    when DOUBLE, INTEGER {
                        // Handle numeric types
                        if (fieldValue instanceof String) {
                            oppCreate.put(fieldName, Double.valueOf(fieldValue));
                        } else if (fieldValue instanceof Decimal) {
                            oppCreate.put(fieldName, (Decimal)fieldValue);
                        }
                    }
                    when BOOLEAN {
                        // Handle boolean
                        if (fieldValue instanceof String) {
                            system.debug('fieldValue==boolean'+fieldValue);                            
                            oppCreate.put(fieldName, Boolean.valueOf(fieldValue));
                        } else {
                            oppCreate.put(fieldName, fieldValue);
                        }
                    }
                    when DATE {
                        // Handle date
                        if (fieldValue instanceof String) {
                            system.debug('fieldValue==date'+fieldValue);                            
                            oppCreate.put(fieldName, Date.valueOf((String)fieldValue));
                        }
                    }
                   /* when DATETIME {
                        // Handle datetime
                        if (fieldValue instanceof String) {
                            system.debug('fieldValue==time'+fieldValue);
                            oppCreate.put(fieldName, DateTime.valueOf((String)fieldValue));
                        }
                    }*/
                    when else {
                        // For other types, directly put the value
                        oppCreate.put(fieldName, fieldValue);
                    }
                }
            }
            
            if (oppCreate.POC_Date__c != null) {
                oppCreate.POC_End_Date__c = oppCreate.POC_Date__c.addDays(90);
            }
            
            Insert oppCreate;
            List<Contact> relatedContacts = [SELECT Id FROM Contact WHERE AccountId = :recordId];
            /*if(oppCreate.Partner_Account__c != null){
			List<Contact> partnerContacts = [SELECT Id FROM Contact WHERE Partner_Account_ID__c = :oppCreate.Partner_Account__c];
			relatedContacts.addAll(partnerContacts);
            }*/
            
            // Create OpportunityContactRole records
           /* List<OpportunityContactRole> contactRoles = new List<OpportunityContactRole>();
            
            for(Contact cont : relatedContacts) {
                OpportunityContactRole ocr = new OpportunityContactRole(
                    OpportunityId = oppCreate.Id,
                    ContactId = cont.Id
                );
                contactRoles.add(ocr);
            }
            
            // Insert the OpportunityContactRole records
            if(!contactRoles.isEmpty()) {
                Insert contactRoles;
            }*/
            system.debug(oppCreate+'===oppCreate===');
            return oppCreate.Id;
        }catch (Exception ex){
            system.debug(ex+'ex======');
            NileException.logException(ex);
            // Extract a clean error message from DML exception
            if (ex instanceof DmlException) {
                throw new AuraHandledException(((DmlException)ex).getDmlMessage(0)); // <-- returns only the user-friendly message
            } else {
                throw new AuraHandledException(ex.getMessage()); // fallback for other exceptions
            }
            //return String.valueOf(ex); 
      	} //End of catch
    }
    
    /**@@
    #Method Name   : retriveFieldsApiName
    #DESCRIPTION   : This method is used to get Field Api Name from Field Set for Lookup Record
    #Paramaters    : String
    #Return Type   : List<String>
    @@**/
    @AuraEnabled
    public static List<String> retriveFieldsApiName(String objectName){
        try{
            List<String> fieldApiNames = OpportunityUtil.retriveFieldsApiName(objectName);
            return fieldApiNames;    
        }catch (Exception ex){NileException.logException(ex);}return null;
    }
    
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
    }
    
    @AuraEnabled(cacheable=true)
    public static Boolean isCurrentUserAllowedToSeePOC() {
        try {
            String profileName = [SELECT Profile.Name FROM User WHERE Id = :UserInfo.getUserId()].Profile.Name;
            String allowedProfiles = Label.POC_Allowed_Profiles;
            
            List<String> allowedProfileList = allowedProfiles != null ? 
                new List<String>(allowedProfiles.split(';')) : new List<String>();
            
            return allowedProfileList.contains(profileName);
        } catch (Exception e) {NileException.logException(e);System.debug('Error in isCurrentUserAllowedToSeePOC: ' + e.getMessage());return false;
                              }
    }
    
    @AuraEnabled(cacheable=true)
    public static Boolean isCurrentUserAllowedToSeeDowngrade() {
        try {
            String profileName = [SELECT Profile.Name FROM User WHERE Id = :UserInfo.getUserId()].Profile.Name;
            String allowedProfiles = Label.Downgrade_Allowed_Profiles;
            
            List<String> allowedProfileList = allowedProfiles != null ? 
                new List<String>(allowedProfiles.split(';')) : new List<String>();
            
            return allowedProfileList.contains(profileName);
        } catch (Exception e) {NileException.logException(e);System.debug('Error in isCurrentUserAllowedToSeeDowngrade: ' + e.getMessage());return false;
                              }
    }
    
    // Wrapper Class for Dynamic field list
    public class FieldDetail {
        @AuraEnabled public String label { get; set; }
        @AuraEnabled public String apiName { get; set; }
        @AuraEnabled public String value { get; set; }
        @AuraEnabled public String type { get; set; }
        @AuraEnabled public String referenceObjectName { get; set; }
        @AuraEnabled public String refObjectLabel { get; set; }
        @AuraEnabled public boolean required { get; set; }
        @AuraEnabled public String accountName { get; set; }
        
        // Default constructor
        public FieldDetail() {}
    }
}