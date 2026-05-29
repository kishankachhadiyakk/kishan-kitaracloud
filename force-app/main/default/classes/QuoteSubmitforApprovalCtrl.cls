/**@@
#APEX CLASS NAME  : QuoteSubmitforApprovalCtrl
#DESCRIPTION      : This Apex class used to Submit "SBQQ__Quote__c" record for Approval
@@**/
public class QuoteSubmitforApprovalCtrl {
    /**@@
		#Method Name   : getFieldSetFields
        #DESCRIPTION   : This method is used to get Quote Fields using FieldSet
        #Paramaters    : fieldSetName (String), QuoteId (Id)
		#Return Type   : List<FieldDetail>
    @@**/
    @AuraEnabled
    public static List<QuoteUtil.FieldDetail> getFieldSetFields(String fieldSetName, Id recordId) {
        try{
            List<QuoteUtil.FieldDetail> fieldDetails = QuoteUtil.fetchFieldsfromFieldSetwithFormFields(fieldSetName, recordId);
            return fieldDetails;
        }catch (Exception ex){NileException.logException(ex); return null;
        } //End of catch
    }// END OF METHOD
    
    /**@@
        #Method Name   : updateQuoteFields
        #DESCRIPTION   : This method is used to update Quote record
        #Paramaters    : QuoteId, map of FieldApiname with Value
		#Return Type   : SBQQ__Quote__c
    @@**/
    @AuraEnabled
    public static SBQQ__Quote__c updateQuoteFields(Id quoteId, Map<String, Object> fieldValues) {
        try{
            SBQQ__Quote__c quoteToUpdate = QuoteUtil.saveUpdatedFields(quoteId, fieldValues);
            return quoteToUpdate;
        }catch (Exception ex){ NileException.logException(ex); return null;
        } //End of catch
    }// END OF METHOD
    
	/**@@
     	#Method Name   : getQuoteRecord
        #DESCRIPTION   : This method is used to get Quote record
        #Paramaters    : QuoteId
		#Return Type   : SBQQ__Quote__c
    @@**/
    @AuraEnabled
    public static SBQQ__Quote__c getQuoteRecord(Id recordId) {
        try{
            SBQQ__Quote__c quoterec = [SELECT Id, SBQQ__Opportunity2__c, ApprovalStatus__c, SBQQ__Account__c, SBQQ__Opportunity2__r.Technical_Pricing_Approval_Date__c, SBQQ__Opportunity2__r.Name, SBQQ__Opportunity2__r.Type, SBQQ__Opportunity2__r.StageName FROM SBQQ__Quote__c WHERE Id = :recordId LIMIT 1];
            return quoterec;
        }catch (Exception ex){ NileException.logException(ex); return null;
        } //End of catch
    }
    
    /**@@
     	#Method Name   : onSubmit
        #DESCRIPTION   : This method is used to Submit for Approval record
        #Paramaters    : QuoteId
		#Return Type   : Boolean
    @@**/
    @AuraEnabled
    public Static Boolean onSubmit(String quoteId) {
        try{
            if (quoteId != null) {
                SBAA.ApprovalAPI.submit(quoteId, SBAA__Approval__c.Quote__c);
                return true;
            }
            return false;
        }catch (Exception ex){ NileException.logException(ex); return null;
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
        } catch (Exception e) { NileException.logException(e); throw new AuraHandledException('Failed to getPicklistValues: ' + e.getMessage()); }  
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
        }catch (Exception ex){ NileException.logException(ex); } return null;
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
        } catch (Exception e) { NileException.logException(e); return null; }
    }
    
    /**@@
    #Method Name   : retriveNewCreatedRecord
    #DESCRIPTION   : This method is used check Opportunity Type
    #Paramaters    : None
    #Return Type   : List<Opportunity__mdt>
    @@**/
    @AuraEnabled
    public static boolean isRequiresApproval(String quoteId) {
        try {
            SBQQ__Quote__c quote = getQuoteRecord(quoteId);
            String oppType = quote.SBQQ__Opportunity2__r.Type;
            Opportunity__mdt config = [SELECT Type__c FROM Opportunity__mdt where isActive__c = true AND label = 'Excluded Opp Type for Technical Approval' Limit 1];
            
            List<String> excluded = config.Type__c.split(',');
            
            return !excluded.contains(oppType);
        } catch (Exception e) { NileException.logException(e); return null; }
    }

}