/**@@
#APEX CLASS NAME  : ContactUtil
#DESCRIPTION      : This is utility class to describe common methods
@@**/
public class ContactUtil {
    /**@@
#Method Name   : getPicklistValues
#DESCRIPTION   : This method is used to get picklist Values dynamically based on Object name and field name
#Paramaters    : String, String
#Return Type   : List<Map<String, String>>
@@**/
    @AuraEnabled
    public static List<Map<String, String>> getPicklistValues(String objectName, String fieldName) {
        
        try {
            List<Map<String, String>> picklistOptions = new List<Map<String, String>>();
            Schema.SObjectType objType = Schema.getGlobalDescribe().get(objectName);
            if (objType != null) {
                Schema.DescribeSObjectResult objDescribe = objType.getDescribe();
                Schema.DescribeFieldResult fieldDescribe = objDescribe.fields.getMap().get(fieldName).getDescribe();
                List<Schema.PicklistEntry> picklistEntries = fieldDescribe.getPicklistValues();
                
                for (Schema.PicklistEntry entry : picklistEntries) {
                    Map<String, String> option = new Map<String, String>();
                    option.put('label', entry.getLabel());
                    option.put('value', entry.getValue());
                    picklistOptions.add(option);
                }
            }
            return picklistOptions;
        } catch (Exception e) {
            NileException.logException(e);
            throw new AuraHandledException('Failed to getPicklistValues: ' + e.getMessage());
        }  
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
            // Retrieve the SObjectType for the object
            Schema.SObjectType sObjectType = Schema.getGlobalDescribe().get(objectName);
            
            // Check if the object exists
            
            // Retrieve the DescribeSObjectResult
            Schema.DescribeSObjectResult describeResult = sObjectType.getDescribe();
            // Retrieve the Field Sets as a Map
            Map<String, Schema.FieldSet> fieldSetMap = describeResult.fieldSets.getMap();
            // Get the specific Field Set
            
            if (objectName.contains('__c')) {
                objectName = objectName.replace('__c', '');
            }
            Schema.FieldSet fieldSet = fieldSetMap.get(objectName);
            
            // Get the fields in the Field Set
            List<Schema.FieldSetMember> fieldSetMembers = fieldSet.getFields();
            
            List<String> fieldApiNames = new List<String>();
            
            // Iterate through the Field Set Members to get the field API names
            for (Schema.FieldSetMember fieldSetMember : fieldSetMembers) {
                fieldApiNames.add(fieldSetMember.getFieldPath());
            }
            return fieldApiNames;    
        }catch (Exception ex){
            NileException.logException(ex);
        } //End of catch
        return null;
    }
    
    public static void addContactToOpportunities(List<Contact> newContacts) {
        try{
            Set<Id> accountIds = new Set<Id>();
            Map<Id, List<Contact>> accountToContactsMap = new Map<Id, List<Contact>>();
            
            for (Contact con : newContacts) {
                if (con.AccountId != null) {
                    accountIds.add(con.AccountId);
                    
                    if (!accountToContactsMap.containsKey(con.AccountId)) {
                        accountToContactsMap.put(con.AccountId, new List<Contact>());
                    }
                    accountToContactsMap.get(con.AccountId).add(con);
                }
            }
            
            if (accountIds.isEmpty()) return;
            
            // Get all open Opportunities for these Accounts
            List<Opportunity> opps = [
                SELECT Id, AccountId 
                FROM Opportunity 
                WHERE AccountId IN :accountIds
                AND IsClosed = false
            ];
            
            // Create Opportunity Contact Roles
            List<OpportunityContactRole> ocrList = new List<OpportunityContactRole>();
            
            for (Opportunity opp : opps) {
                if (accountToContactsMap.containsKey(opp.AccountId)) {
                    for (Contact con : accountToContactsMap.get(opp.AccountId)) {
                        OpportunityContactRole ocr = new OpportunityContactRole();
                        ocr.OpportunityId = opp.Id;
                        ocr.ContactId = con.Id;
                        ocrList.add(ocr);
                    }
                }
            }
            
            if (!ocrList.isEmpty()) {
                insert ocrList;
            }
        } catch (Exception e) {
            NileException.logException(e);
            throw new AuraHandledException('Failed to getPicklistValues: ' + e.getMessage());
        }  
    }
    
    // When Contact's Account changes
    public static void handleAccountChange(List<Contact> newContacts, Map<Id, Contact> oldMap) {
        try{
            List<Contact> contactsWithAccountChange = new List<Contact>();
            List<Contact> contactsWithOldAccount = new List<Contact>();
            
            for (Contact con : newContacts) {
                Contact oldContact = oldMap.get(con.Id);
                
                if (con.AccountId != oldContact.AccountId) {
                    // Remove from old account's opportunities
                    if (oldContact.AccountId != null) {
                        contactsWithOldAccount.add(oldContact);
                    }
                    
                    // Add to new account's opportunities
                    if (con.AccountId != null) {
                        contactsWithAccountChange.add(con);
                    }
                }
            }
            
            if (!contactsWithOldAccount.isEmpty()) {
                removeContactFromOpportunities(contactsWithOldAccount);
            }
            
            if (!contactsWithAccountChange.isEmpty()) {
                addContactToOpportunities(contactsWithAccountChange);
            }
        } catch (Exception e) {
            NileException.logException(e);
            throw new AuraHandledException('Failed to getPicklistValues: ' + e.getMessage());
        }  
    }
    
    private static void removeContactFromOpportunities(List<Contact> contacts) {
        try {
            Set<Id> conIds = new Set<Id>();
            for (Contact c : contacts) {
                conIds.add(c.Id);
            }
            
            List<OpportunityContactRole> ocrToDelete = [
                SELECT Id 
                FROM OpportunityContactRole 
                WHERE ContactId IN :conIds
            ];
            
            if (!ocrToDelete.isEmpty()) {
                delete ocrToDelete;
            }
            
        } catch (Exception ex) {
            NileException.logException(ex);
            throw new AuraHandledException('Failed to remove OCR: ' + ex.getMessage());
        }
    }
}