/**@@
#APEX CLASS NAME  : QuoteGenerateCustomerOrderFormCtrl
#DESCRIPTION      : This Apex class used to Generate Customer Order Form
@@**/
public class QuoteGenerateCustomerOrderFormCtrl {
    /**@@
        #Method Name   : getFieldSetFields
        #DESCRIPTION   : This method is used to get Quote Fields using FieldSet
        #Paramaters    : fieldSetName (String), QuoteId (Id)
        #Return Type   : List<FieldDetail>
    @@**/
    @AuraEnabled
    public static List<QuoteUtil.FieldDetail> getFieldSetFields(String fieldSetName, Id recordId) {
        try{
            List<QuoteUtil.FieldDetail> fieldDetails = QuoteUtil.fetchFieldsfromFieldSet(fieldSetName, recordId);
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
            List<Map<String, String>> picklistOptions = QuoteUtil.getPicklistValues(objectName, fieldName);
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
    public static SBQQ__Quote__c saveUpdatedFields(Id quoteId, Map<String, Object> fieldValues) {
        try{
            fieldValues.put('Last_Document_Generate_Date__c', system.now());
            SBQQ__Quote__c quoteToUpdate = QuoteUtil.saveUpdatedFields(quoteId, fieldValues);
            return quoteToUpdate;
        }catch (Exception ex){NileException.logException(ex);return null;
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
            List<String> fieldApiNames = QuoteUtil.retriveFieldsApiName(objectName);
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
            sObject record = QuoteUtil.retrieveNewCreatedRecord(objectName, recordId);
            return record; 
        } catch (Exception e) {NileException.logException(e);System.debug('Error in retrieveNewCreatedRecord: ' + e.getMessage());return null;
        }
    }
    
    /**@@
    #Method Name   : validateQuoteLines
    #DESCRIPTION   : This method is used to validate location address fields on quote lines
    #Paramaters    : Id
    #Return Type   : Map<String, String>
    @@**/    
    @AuraEnabled
    public static Map<String, String> validateQuoteLines(Id quoteId) {
        try {
            List<SBQQ__QuoteLine__c> quoteLines = [
                SELECT Id, SBQQ__Quote__c, Locations__c, Locations__r.Address__City__s, Locations__r.Address__CountryCode__s, 
                Locations__r.Address__Street__s,
                Locations__r.Address__StateCode__s,
                Locations__r.Address__PostalCode__s,
                Account__c, Account__r.Name FROM SBQQ__QuoteLine__c WHERE SBQQ__Quote__c = :quoteId];
            
            Map<String, String> invalidLocations = new Map<String, String>();
            
            /*for (SBQQ__QuoteLine__c line : quoteLines) {
                if (line.Locations__c != null && 
                    ((line.Locations__r.Address__City__s == null) || (line.Locations__r.Address__CountryCode__s == null) || (line.Locations__r.Address__Street__s == null) || (line.Locations__r.Address__StateCode__s == null) || (line.Locations__r.Address__PostalCode__s == null))
                   ) {
                       invalidLocations.put(line.Account__c, line.Account__r.Name);
                   }
            }*/
            
            for (SBQQ__QuoteLine__c line : quoteLines) {
                if (line.Locations__c != null) {
                    if (line.Locations__r.Address__CountryCode__s == 'US' || line.Locations__r.Address__CountryCode__s == 'USA') {
                        if (line.Locations__r.Address__City__s == null || 
                            line.Locations__r.Address__CountryCode__s == null || 
                            line.Locations__r.Address__Street__s == null || 
                            line.Locations__r.Address__StateCode__s == null || 
                            line.Locations__r.Address__PostalCode__s == null) {
                                invalidLocations.put(line.Account__c, line.Account__r.Name);
                            }
                    } 
                    else {
                        if (line.Locations__r.Address__City__s == null || 
                            line.Locations__r.Address__CountryCode__s == null || 
                            line.Locations__r.Address__Street__s == null || 
                            line.Locations__r.Address__PostalCode__s == null) {
                                invalidLocations.put(line.Account__c, line.Account__r.Name);
                            }
                    }
                }
            }
            
            if (!invalidLocations.isEmpty()) {
                return invalidLocations;
            }
            
            return new Map<String, String>{'status' => 'Success'};
                } catch (Exception e) {NileException.logException(e);System.debug('Error in validateQuoteLines: ' + e.getMessage());return null;
                                      }
    }
    
    /**@@
    #Method Name   : retriveQuoteRecord
    #DESCRIPTION   : This method is used to get Quote Record
    #Paramaters    : Id
    #Return Type   : SBQQ__Quote__c
    @@**/    
    @AuraEnabled
    public static SBQQ__Quote__c retriveQuoteRecord(String recordId) {
        try {
            SBQQ__Quote__c quote = [Select Id,Name, SBQQ__Account__c from SBQQ__Quote__c Where Id=:recordId Limit 1];
            return quote;
        } catch (Exception e) { 
            NileException.logException(e);
            return null;
        }
    }
}