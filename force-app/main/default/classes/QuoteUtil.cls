/**@@
#APEX CLASS NAME  : QuoteUtil
#TEST CLASS NAME  : QuoteUtilTest
#DESCRIPTION      : This is utility class to describe common methods
@@**/
public class QuoteUtil {
    /**@@
#Method Name   : fetchFieldsfromFieldSet
#DESCRIPTION   : This method is used to get Quote Fields using FieldSet with it's values
#Paramaters    : fieldSetName (String), QuoteId (Id)
#Return Type   : List<FieldDetail>
@@**/
    @AuraEnabled
    public static List<FieldDetail> fetchFieldsfromFieldSet(String fieldSetName, Id recordId) {
        try{
            Schema.FieldSet fieldSet = Schema.SObjectType.SBQQ__Quote__c.fieldSets.getMap().get(fieldSetName);
            List<FieldDetail> fieldDetails = new List<FieldDetail>();
            if (fieldSet != null) {
                // Build a map of field types
                Map<String, Schema.SObjectField> fieldsMap = Schema.SObjectType.SBQQ__Quote__c.fields.getMap();
                // Query the record dynamically
                List<String> fieldApiNames = new List<String>();
                for (Schema.FieldSetMember fsm : fieldSet.getFields()) {
                    fieldApiNames.add(fsm.getFieldPath());
                }
                String fieldApiNamesString = String.join(fieldApiNames, ', ');
                String query = 'SELECT ' + fieldApiNamesString + ' FROM SBQQ__Quote__c WHERE Id = :recordId';
                SBQQ__Quote__c quoteRecord = Database.query(query);
                
                // Populate FieldDetail list with type, value, and metadata
                for (Schema.FieldSetMember fsm : fieldSet.getFields()) {
                    FieldDetail fieldDetail = new FieldDetail();
                    Schema.SObjectField fieldSchema = fieldsMap.get(fsm.getFieldPath());
                    Schema.DescribeFieldResult fieldDescribe = fieldSchema.getDescribe();
                    
                    String type = fieldDescribe.getType().name();
                    String label = fsm.getLabel();
                    String value = String.valueOf(quoteRecord.get(fsm.getFieldPath()));
                    
                    // Get reference object API name if it's a reference field
                    String referenceObjectName = null;
                    if (type == 'REFERENCE') {
                        List<Schema.sObjectType> referenceTo = fieldDescribe.getReferenceTo();
                        fieldDetail.refObjectLabel = referenceTo[0].getDescribe().getLabel();
                        if (!referenceTo.isEmpty()) {
                            referenceObjectName = referenceTo[0].getDescribe().getName();
                            fieldDetail.refObjectLabel = referenceTo[0].getDescribe().getLabel();
                        }
                    }
                    
                    
                    fieldDetail.label = label;
                    fieldDetail.apiName = fsm.getFieldPath();
                    fieldDetail.value = value;
                    fieldDetail.type = type;
                    fieldDetail.referenceObjectName = referenceObjectName;
                    
                    fieldDetails.add(fieldDetail);
                }
            }
            system.debug('===fieldDetails==='+fieldDetails);
            return fieldDetails;
        } catch (Exception e) {NileException.logException(e); return null;
                              }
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
        } catch (Exception e) { NileException.logException(e);
                               throw new AuraHandledException('Failed to getPicklistValues: ' + e.getMessage());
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
            SBQQ__Quote__c quoteToUpdate = [SELECT Id FROM SBQQ__Quote__c WHERE Id = :quoteId LIMIT 1];
            system.debug(fieldValues+'=========fieldValues');
            
            for (String fieldName : fieldValues.keySet()) {
                // Get the actual field type using Schema
                Schema.DisplayType fieldType = Schema.SObjectType.SBQQ__Quote__c.fields.getMap().get(fieldName).getDescribe().getType();
                
                // Convert value based on field type
                Object fieldValue = fieldValues.get(fieldName);
                
                switch on fieldType {
                    when DOUBLE, INTEGER {
                        // Handle numeric types
                        if (fieldValue instanceof String) {
                            quoteToUpdate.put(fieldName, Double.valueOf(fieldValue));
                        } else if (fieldValue instanceof Decimal) {
                            quoteToUpdate.put(fieldName, (Decimal)fieldValue);
                        }
                    }
                    when BOOLEAN {
                        // Handle boolean
                        if (fieldValue instanceof String) {
                            system.debug('fieldValue==boolean'+fieldValue);                            
                            quoteToUpdate.put(fieldName, Boolean.valueOf(fieldValue));
                        } else {
                            quoteToUpdate.put(fieldName, fieldValue);
                        }
                    }
                    when DATE {
                        // Handle date
                        if (fieldValue instanceof String) {
                            system.debug('fieldValue==date'+fieldValue);                            
                            quoteToUpdate.put(fieldName, Date.valueOf((String)fieldValue));
                        }
                    }
                    /* when DATETIME {
// Handle datetime
if (fieldValue instanceof String) {
system.debug('fieldValue==time'+fieldValue);
quoteToUpdate.put(fieldName, DateTime.valueOf((String)fieldValue));
}
}*/
                    when else {
                        // For other types, directly put the value
                        quoteToUpdate.put(fieldName, fieldValue);
                    }
                }
            }
            
            update quoteToUpdate;
            return quoteToUpdate;
        }catch (Exception ex){ NileException.logException(ex); return null;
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
            // Retrieve the SObjectType for the object
            Schema.SObjectType sObjectType = Schema.getGlobalDescribe().get(objectName);
            
            // Check if the object exists
            
            // Retrieve the DescribeSObjectResult
            Schema.DescribeSObjectResult describeResult = sObjectType.getDescribe();
            system.debug('fieldSetMap==1'+describeResult);
            // Retrieve the Field Sets as a Map
            Map<String, Schema.FieldSet> fieldSetMap = describeResult.fieldSets.getMap();
            system.debug('fieldSetMap==2'+fieldSetMap);
            // Get the specific Field Set
            Schema.FieldSet fieldSet = fieldSetMap.get(objectName);
            system.debug('fieldSetMap==3'+fieldSet);
            
            // Get the fields in the Field Set
            List<Schema.FieldSetMember> fieldSetMembers = fieldSet.getFields();
            system.debug('fieldSetMap==4'+fieldSetMembers);
            
            List<String> fieldApiNames = new List<String>();
            system.debug('fieldSetMap==6'+fieldApiNames);
            
            // Iterate through the Field Set Members to get the field API names
            for (Schema.FieldSetMember fieldSetMember : fieldSetMembers) {
                fieldApiNames.add(fieldSetMember.getFieldPath());
            }
            return fieldApiNames;    
        }catch (Exception ex){ NileException.logException(ex); return null;
                             } //End of catch
        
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
        } catch (Exception e) {NileException.logException(e); return null;
                              }
    }
    
    /**@@
#Method Name   : fetchFieldsfromFieldSetwithFormFields
#DESCRIPTION   : This method is used to get Quote Fields using FieldSet with it's values
#Paramaters    : fieldSetName (String), QuoteId (Id)
#Return Type   : List<FieldDetail>
@@**/
    public static List<FieldDetail> fetchFieldsfromFieldSetwithFormFields(String fieldSetName, Id recordId) {
        try{
            Schema.FieldSet fieldSet = Schema.SObjectType.SBQQ__Quote__c.fieldSets.getMap().get(fieldSetName);
            List<FieldDetail> fieldDetails = new List<FieldDetail>();
            if (fieldSet != null) {
                
                SBQQ__Quote__c quoteWithOpportunity = [SELECT Id, SBQQ__Opportunity2__r.Partner_Account__c FROM SBQQ__Quote__c WHERE Id = :recordId LIMIT 1];
                String formFieldSetName;
                if (quoteWithOpportunity.SBQQ__Opportunity2__c != null && quoteWithOpportunity.SBQQ__Opportunity2__r.Partner_Account__c != null) {
                    formFieldSetName = Label.Partner_Fields;
                } else {
                    formFieldSetName = Label.Customer_Fields; 
                }
                system.debug(formFieldSetName+'formFieldSetName====');
                Schema.FieldSet formFieldSet = Schema.SObjectType.SBQQ__Quote__c.fieldSets.getMap().get(formFieldSetName);
                
                // Build a map of field types
                Map<String, Schema.SObjectField> fieldsMap = Schema.SObjectType.SBQQ__Quote__c.fields.getMap();
                // Query the record dynamically
                Set<String> fieldApiNames = new Set<String>();
                for (Schema.FieldSetMember fsm : fieldSet.getFields()) {
                    fieldApiNames.add(fsm.getFieldPath());
                }
                
                for (Schema.FieldSetMember fsm : formFieldSet.getFields()) {
                    fieldApiNames.add(fsm.getFieldPath());
                }
                
                String fieldApiNamesString = String.join(fieldApiNames, ', ');
                String query = 'SELECT ' + fieldApiNamesString + ' FROM SBQQ__Quote__c WHERE Id = :recordId';
                SBQQ__Quote__c quoteRecord = Database.query(query);
                
                // Populate FieldDetail list from merged field set names
                for (String fieldName : fieldApiNames) {
                    if (fieldsMap.containsKey(fieldName)) {
                        Schema.SObjectField fieldSchema = fieldsMap.get(fieldName);
                        Schema.DescribeFieldResult fieldDescribe = fieldSchema.getDescribe();
                        
                        FieldDetail fieldDetail = new FieldDetail();
                        fieldDetail.apiName = fieldName;
                        fieldDetail.label = fieldDescribe.getLabel();
                        fieldDetail.value = String.valueOf(quoteRecord.get(fieldName));
                        fieldDetail.type = fieldDescribe.getType().name();
                        
                        // If reference field, get reference object name
                        if (fieldDescribe.getType() == Schema.DisplayType.REFERENCE) {
                            List<Schema.SObjectType> referenceTo = fieldDescribe.getReferenceTo();
                            if (!referenceTo.isEmpty()) {
                                fieldDetail.referenceObjectName = referenceTo[0].getDescribe().getName();
                                fieldDetail.refObjectLabel = referenceTo[0].getDescribe().getLabel();
                            }
                        }
                        
                        fieldDetails.add(fieldDetail);
                    }
                }
                
            }
            system.debug('===fieldDetails==='+fieldDetails);
            return fieldDetails;
        } catch (Exception e) {NileException.logException(e); return null;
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
        
        // Default constructor
        public FieldDetail() {}
    }
    
    /**
* METHOD NAME     : resetOverrideLocation
* DESCRIPTION     : Sets Override_Location__c = false if it is true.
* PARAMETERS      : 
*   - quotes (List<SBQQ__Quote__c>) : List of Quote records to check.
*/
    public static void resetOverrideLocation(List<SBQQ__Quote__c> quotes) {
        try {
            List<SBQQ__Quote__c> quotesToUpdate = new List<SBQQ__Quote__c>();
            
            for (SBQQ__Quote__c q : quotes) {
                if (q.Override_Location__c == true) {
                    quotesToUpdate.add(
                        new SBQQ__Quote__c(
                            Id = q.Id,
                            Override_Location__c = false
                        )
                    );
                }
            }
            
            if (!quotesToUpdate.isEmpty()) {
                update quotesToUpdate;
            }
        } catch (Exception e) {NileException.logException(e);
                              }
    }  
    
    /**
* Get quote lines with quote details for AE view
* @param quoteId The ID of the quote
* @return QuoteLineWrapper containing quote details and lines
*/
    @AuraEnabled(cacheable=true)
    public static QuoteLineWrapper getQuoteLines(Id quoteId) {
        try {
            QuoteLineWrapper wrapper = new QuoteLineWrapper();
            
            // Get Quote details
            SBQQ__Quote__c quote = [
                SELECT Id, Name, SBQQ__Account__r.Name, SBQQ__NetAmount__c, Total_Payments__c
                FROM SBQQ__Quote__c
                WHERE Id = :quoteId
                LIMIT 1
            ];
            
            wrapper.quoteName = quote.Name;
            wrapper.accountName = quote.SBQQ__Account__r.Name;
            wrapper.subtotal = quote.Total_Payments__c != null ? quote.Total_Payments__c : 0;
            
            // Get Quote Lines
            wrapper.quoteLines = [
                SELECT Id, SBQQ__Quote__c, SBQQ__Product__r.Name, SBQQ__Product__c,
                Locations__r.Name, Locations__c, SBQQ__Discount__c,
                SBQQ__StartDate__c, SBQQ__EndDate__c,
                SBQQ__EffectiveSubscriptionTerm__c,
                AP_Density__c, SBQQ__Quantity__c,
                SBQQ__SubscriptionType__c, SBQQ__ListPrice__c,
                SBQQ__AdditionalDiscount__c, ACV_Price__c, TCV_Price__c,
                SBQQ__RequiredBy__c, SBQQ__Optional__c, SBQQ__Number__c
                FROM SBQQ__QuoteLine__c
                WHERE SBQQ__Quote__c = :quoteId AND SBQQ__ProductFamily__c != null
                ORDER BY SBQQ__Number__c ASC
            ];
            
            return wrapper;
            
        } catch (Exception e) { NileException.logException(e, quoteId); return null;
                              }
    }
    
    /**
* METHOD NAME     : getUsersForLookup
* DESCRIPTION     : 
*   Retrieves active users for the "To Address" lookup and email metadata 
*   (Subject, Body, Send Email access) from the Quote_Export_Email__mdt record.
*   Determines Send Email button visibility based on profile access.
*
* PARAMETERS      : None
* RETURNS         : UsersWithMeta
* */
    @AuraEnabled(cacheable=true)
    public static UsersWithMeta getUsersForLookup() {
        UsersWithMeta result = new UsersWithMeta();
        Boolean isAllowed = true;
        try {
            List<UserWrapper> uwraps = new List<UserWrapper>();
            String currentProfileName = [SELECT Name FROM Profile WHERE Id = :UserInfo.getProfileId()].Name;
            
            // Fetch custom metadata record
            List<Quote_Export_Email__mdt> mdts = [
                SELECT Subject__c, Email_Body__c, Send_Excel_Email_Access__c, To_Address_Access_Profiles__c 
                FROM Quote_Export_Email__mdt 
                WHERE Is_Active__c = TRUE 
                LIMIT 1
            ];
            
            String allowedProfilesForSendEmail = '';
            String allowedProfilesForToAddress = '';
            
            if (!mdts.isEmpty()) {
                Quote_Export_Email__mdt mdt = mdts[0];
                
                result.subject = mdt.Subject__c;
                result.body = mdt.Email_Body__c;
                
                allowedProfilesForSendEmail = mdt.Send_Excel_Email_Access__c;
                allowedProfilesForToAddress = mdt.To_Address_Access_Profiles__c;
                
                // --- Send Email button access logic ---
                if (!String.isBlank(allowedProfilesForSendEmail)) {
                    List<String> allowedList = new List<String>();
                    for (String name : allowedProfilesForSendEmail.split(',')) {
                        allowedList.add(name.trim().toLowerCase());
                    }
                    isAllowed = allowedList.contains(currentProfileName.toLowerCase());
                }
            } else {
                result.subject = '';
                result.body = '';
            }
            
            // --- Build To_Address filter logic ---
            List<User> activeUsers;
            if (!String.isBlank(allowedProfilesForToAddress)) {
                // Filter active users by allowed profiles
                List<String> allowedProfileNames = new List<String>();
                for (String name : allowedProfilesForToAddress.split(',')) {
                    allowedProfileNames.add(name.trim());
                }
                
                activeUsers = [
                    SELECT Id, Name, Email 
                    FROM User 
                    WHERE IsActive = true 
                    AND Profile.Name IN :allowedProfileNames
                    ORDER BY Name
                ];
            } else {
                // If blank, fetch all active users
                activeUsers = [
                    SELECT Id, Name, Email 
                    FROM User 
                    WHERE IsActive = true 
                    ORDER BY Name
                ];
            }
            
            // --- Wrap the results ---
            for (User u : activeUsers) {
                UserWrapper uw = new UserWrapper();
                uw.Id = u.Id;
                uw.Name = u.Name;
                uw.Email = u.Email;
                uwraps.add(uw);
            }
            
            result.users = uwraps;
            
        } catch (Exception e) {
            System.debug('⚠️ Exception in getUsersForLookup: ' + e.getMessage());
            result.subject = '';
            result.body = '';
            NileException.logException(e);
        }
        
        result.canSendEmail = isAllowed;
        return result;
    }
    
    
    /**
* METHOD NAME     : sendQuoteEmail
* DESCRIPTION     : 
*   Sends a quote export email with an attached Excel file to one or more selected users.
*   Validates recipients, subject, body, and attachment before sending.
*   Also applies static CC addresses from the Quote_Export_Email__mdt metadata.
*
* PARAMETERS      :
*   - quoteId (Id)            : Id of the related Quote record.
*   - toUserIds (List<Id>)    : List of user Ids to whom the email will be sent.
*   - base64File (String)     : Base64-encoded string of the Excel file.
*   - fileName (String)       : Name of the file attachment.
*   - body (String)           : Email body content.
*   - subject (String)        : Email subject line.
*/ 
    @AuraEnabled
    public static void sendQuoteEmail(Id quoteId, List<Id> toUserIds, String base64File, String fileName, String body, String subject) {
        try{
            // CHANGED: Accept List<Id> instead of single Id
            if (toUserIds == null || toUserIds.isEmpty()) {
                throw new AuraHandledException('At least one recipient user must be provided.');
            }
            if (String.isBlank(base64File) || String.isBlank(fileName)) {
                throw new AuraHandledException('Attachment is missing.');
            }
            if (String.isBlank(body) || String.isBlank(subject)) {
                throw new AuraHandledException('Email Subject and Body is missing.');
            }
            
            // CHANGED: Find multiple recipient emails
            List<User> recipients = [SELECT Id, Email FROM User WHERE Id IN :toUserIds AND Email != null];
            
            // Collect all valid email addresses
            List<String> toAddresses = new List<String>();
            for (User u : recipients) {
                if (!String.isBlank(u.Email)) {
                    toAddresses.add(u.Email);
                }
            }
            
            // Read custom metadata for subject/body
            String emailSubject = subject;
            String emailBody = body;
            Set<String> ccSet = new Set<String>();
            List<Quote_Export_Email__mdt> mdts = [SELECT Subject__c, Email_Body__c, cc_Addresses__c  FROM Quote_Export_Email__mdt WHERE Is_Active__c = TRUE LIMIT 1];
            if (!mdts.isEmpty()) {
                // Static CCs from CMDT
                if (!String.isBlank(mdts[0].Cc_Addresses__c)) {
                    for (String c : splitEmails(mdts[0].Cc_Addresses__c)) ccSet.add(c);
                }
            }               
            
            
            if (!emailBody.contains('<br') && !emailBody.contains('<p')) {
                emailBody = emailBody
                    .replaceAll('\\r\\n', '<br>')
                    .replaceAll('\\n', '<br>')
                    .replaceAll('\\r', '<br>');
            }
            
            // Build email
            Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
            
            // CHANGED: Send to multiple recipients
            mail.setToAddresses(toAddresses);
            
            mail.setSubject(String.isBlank(emailSubject) ? 'Quote Export' : emailSubject);
            mail.setHtmlBody(String.isBlank(emailBody) ? 'Please find the attached quote export.' : emailBody);
            if (!ccSet.isEmpty()){
                mail.setCcAddresses(new List<String>(ccSet));
            }
            // Attach file
            Blob fileBody = EncodingUtil.base64Decode(base64File);
            Messaging.EmailFileAttachment efa = new Messaging.EmailFileAttachment();
            efa.setFileName(fileName);
            efa.setBody(fileBody);
            mail.setFileAttachments(new Messaging.EmailFileAttachment[] { efa });
            
            // Send
            Messaging.sendEmail(new Messaging.SingleEmailMessage[] { mail });
        } catch (Exception e) {NileException.logException(e); 
                              }
    }
    
    public static List<String> splitEmails(String raw) {
        List<String> out = new List<String>();
        if (String.isBlank(raw)) return out;
        
        // normalize newlines to commas, then split on commas/semicolons
        String normalized = raw.replace('\r', ',').replace('\n', ',');
        for (String part : normalized.split('[,;]+')) {
            String e = part == null ? '' : part.trim();
            if (!String.isBlank(e)) out.add(e);
        }
        return out;
    }
    
    /**
* METHOD NAME     : getPdfUsersForLookup
* DESCRIPTION     : 
*   Retrieves active users for PDF email recipient selection.
*   Fetches email subject and body from Quote_Export_PDF_Email__mdt metadata.
*   Filters users based on Send_PDF_Email_Access__c profile settings.
*   Applies To_Address_Access_Profiles__c filtering if configured.
*
* RETURNS         : UsersWithMeta wrapper containing users list, subject, body, and access flag
*/
    @AuraEnabled(cacheable=true)
    public static UsersWithMeta getPdfUsersForLookup() {
        UsersWithMeta result = new UsersWithMeta();
        Boolean isAllowed = true;
        
        try {
            List<UserWrapper> uwraps = new List<UserWrapper>();
            String currentProfileName = [SELECT Name FROM Profile WHERE Id = :UserInfo.getProfileId()].Name;
            
            // Fetch PDF-specific custom metadata record
            List<Quote_Export_PDF_Email__mdt> mdts = [
                SELECT Subject__c, Email_Body__c, Send_PDF_Email_Access__c, To_Address_Access_Profiles__c 
                FROM Quote_Export_PDF_Email__mdt 
                WHERE Is_Active__c = TRUE 
                LIMIT 1
            ];
            
            String allowedProfilesForSendEmail = '';
            String allowedProfilesForToAddress = '';
            
            if (!mdts.isEmpty()) {
                Quote_Export_PDF_Email__mdt mdt = mdts[0];
                
                result.subject = mdt.Subject__c;
                result.body = mdt.Email_Body__c;
                
                allowedProfilesForSendEmail = mdt.Send_PDF_Email_Access__c;
                allowedProfilesForToAddress = mdt.To_Address_Access_Profiles__c;
                
                // --- Send PDF Email button access logic ---
                if (!String.isBlank(allowedProfilesForSendEmail)) {
                    List<String> allowedList = new List<String>();
                    for (String name : allowedProfilesForSendEmail.split(',')) {
                        allowedList.add(name.trim().toLowerCase());
                    }
                    isAllowed = allowedList.contains(currentProfileName.toLowerCase());
                }
            } else {
                result.subject = '';
                result.body = '';
            }
            
            // --- Build To_Address filter logic ---
            List<User> activeUsers;
            if (!String.isBlank(allowedProfilesForToAddress)) {
                // Filter active users by allowed profiles
                List<String> allowedProfileNames = new List<String>();
                for (String name : allowedProfilesForToAddress.split(',')) {
                    allowedProfileNames.add(name.trim());
                }
                
                activeUsers = [
                    SELECT Id, Name, Email 
                    FROM User 
                    WHERE IsActive = true 
                    AND Profile.Name IN :allowedProfileNames
                    ORDER BY Name
                ];
            } else {
                // If blank, fetch all active users
                activeUsers = [
                    SELECT Id, Name, Email 
                    FROM User 
                    WHERE IsActive = true 
                    ORDER BY Name
                ];
            }
            
            // --- Wrap the results ---
            for (User u : activeUsers) {
                UserWrapper uw = new UserWrapper();
                uw.Id = u.Id;
                uw.Name = u.Name;
                uw.Email = u.Email;
                uwraps.add(uw);
            }
            
            result.users = uwraps;
            
        } catch (Exception e) {
            result.subject = '';
            result.body = '';
            NileException.logException(e);
        }
        
        result.canSendEmail = isAllowed;
        return result;
    }
    
    /**
* METHOD NAME     : sendPdfQuoteEmail
* DESCRIPTION     : 
*   Sends a quote export email with an attached PDF file to one or more selected users.
*   Validates recipients, subject, body, and attachment before sending.
*   Also applies static CC addresses from the Quote_Export_PDF_Email__mdt metadata.
*
* PARAMETERS      :
*   - quoteId (Id)            : Id of the related Quote record.
*   - toUserIds (List<Id>)    : List of user Ids to whom the email will be sent.
*   - base64File (String)     : Base64-encoded string of the PDF file.
*   - fileName (String)       : Name of the file attachment.
*   - body (String)           : Email body content.
*   - subject (String)        : Email subject line.
*/ 
    @AuraEnabled
    public static void sendPdfQuoteEmail(Id quoteId, List<Id> toUserIds, String base64File, String fileName, String body, String subject) {
        try {
            // Validate inputs
            if (toUserIds == null || toUserIds.isEmpty()) {
                throw new AuraHandledException('At least one recipient user must be provided.');
            }
            if (String.isBlank(base64File) || String.isBlank(fileName)) {
                throw new AuraHandledException('PDF attachment is missing.');
            }
            if (String.isBlank(body) || String.isBlank(subject)) {
                throw new AuraHandledException('Email Subject and Body are missing.');
            }
            
            // Find recipient emails
            List<User> recipients = [SELECT Id, Email FROM User WHERE Id IN :toUserIds AND Email != null];
            
            // Collect all valid email addresses
            List<String> toAddresses = new List<String>();
            for (User u : recipients) {
                if (!String.isBlank(u.Email)) {
                    toAddresses.add(u.Email);
                }
            }
            
            if (toAddresses.isEmpty()) {
                throw new AuraHandledException('No valid email addresses found for selected recipients.');
            }
            
            // Read PDF-specific custom metadata for CC addresses
            String emailSubject = subject;
            String emailBody = body;
            Set<String> ccSet = new Set<String>();
            
            List<Quote_Export_PDF_Email__mdt> mdts = [
                SELECT Subject__c, Email_Body__c, Cc_Addresses__c  
                FROM Quote_Export_PDF_Email__mdt 
                WHERE Is_Active__c = TRUE 
                LIMIT 1
            ];
            
            if (!mdts.isEmpty()) {
                // Static CCs from PDF CMDT
                if (!String.isBlank(mdts[0].Cc_Addresses__c)) {
                    for (String c : splitEmails(mdts[0].Cc_Addresses__c)) {
                        ccSet.add(c);
                    }
                }
            }
            
            // Convert plain text to HTML if needed
            if (!emailBody.contains('<br') && !emailBody.contains('<p')) {
                emailBody = emailBody
                    .replaceAll('\\r\\n', '<br>')
                    .replaceAll('\\n', '<br>')
                    .replaceAll('\\r', '<br>');
            }
            
            // Build email
            Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
            mail.setToAddresses(toAddresses);
            mail.setSubject(String.isBlank(emailSubject) ? 'Quote PDF Export' : emailSubject);
            mail.setHtmlBody(String.isBlank(emailBody) ? 'Please find the attached quote PDF export.' : emailBody);
            
            if (!ccSet.isEmpty()) {
                mail.setCcAddresses(new List<String>(ccSet));
            }
            
            // Attach PDF file
            Blob fileBody = EncodingUtil.base64Decode(base64File);
            Messaging.EmailFileAttachment efa = new Messaging.EmailFileAttachment();
            efa.setFileName(fileName);
            efa.setBody(fileBody);
            mail.setFileAttachments(new Messaging.EmailFileAttachment[] { efa });
            
            // Send email
            Messaging.sendEmail(new Messaging.SingleEmailMessage[] { mail });
            
            System.debug('✅ PDF email sent successfully to ' + toAddresses.size() + ' recipient(s)');
            
        } catch (Exception e) {
            System.debug('❌ Error in sendPdfQuoteEmail: ' + e.getMessage());
            NileException.logException(e);
            throw new AuraHandledException('Failed to send PDF email: ' + e.getMessage());
        }
    }
    
    /**
* Wrapper class for Quote Line data
*/
    public class QuoteLineWrapper {
        @AuraEnabled public String quoteName { get; set; }
        @AuraEnabled public String accountName { get; set; }
        @AuraEnabled public Decimal subtotal { get; set; }
        @AuraEnabled public List<SBQQ__QuoteLine__c> quoteLines { get; set; }
    }
    
    // lightweight wrapper for user + meta (used by LWC)
    public class UserWrapper {
        @AuraEnabled public Id Id;
        @AuraEnabled public String Name;
        @AuraEnabled public String Email;
    }
    
    public class UsersWithMeta {
        @AuraEnabled public List<UserWrapper> users;
        @AuraEnabled public String subject;
        @AuraEnabled public String body;
        @AuraEnabled public Boolean canSendEmail;
    }
    
/*#Method NAME  : getQuoteLineIssues
#DESCRIPTION      : Controller class that evaluates Quote Line data to identify non-standard
*                   conditions requiring approval, such as high discounts, invalid terms, or countries.
*/
    @AuraEnabled(cacheable=true)
    public static List<String> getQuoteLineIssues(Id quoteId) {
        List<String> issues = new List<String>();
        
        Boolean hasHighDiscount = false;
        Boolean hasInvalidSubTerm = false;
        Boolean hasInvalidCountry = false;
        
        try {
            List<SBQQ__QuoteLine__c> quoteLines = [
                SELECT SBQQ__SubscriptionTerm__c,
                SBQQ__Discount__c,SBQQ__ProductFamily__c,
                Location_Country__c
                FROM SBQQ__QuoteLine__c
                WHERE SBQQ__Quote__c = :quoteId
            ];
            
            for (SBQQ__QuoteLine__c line : quoteLines) {
                
                // Discount > 50%
                if (!hasHighDiscount &&
                    line.SBQQ__Discount__c != null && line.SBQQ__ProductFamily__c != 'Add-on' && line.SBQQ__ProductFamily__c != 'Service Delivery' &&
                    line.SBQQ__Discount__c > 45) {
                        hasHighDiscount = true;
                    }
                
                if (!hasHighDiscount &&
                    line.SBQQ__Discount__c != null && line.SBQQ__ProductFamily__c == 'Service Delivery' &&
                    line.SBQQ__Discount__c > 0) {
                        hasHighDiscount = true;
                    }
                
                if (!hasHighDiscount &&
                    line.SBQQ__Discount__c != null && line.SBQQ__ProductFamily__c == 'Add-on' &&
                    line.SBQQ__Discount__c > 50) {
                        hasHighDiscount = true;
                    }
                
                // Non-standard Subscription Term
                if (
                    !hasInvalidSubTerm &&
                    line.SBQQ__SubscriptionTerm__c != null
                ) {
                    Integer subTerm = Integer.valueOf(line.SBQQ__SubscriptionTerm__c);
                    
                    if (!new Set<Integer>{36, 48, 60}.contains(subTerm)) {
                        hasInvalidSubTerm = true;
                    }
                }
                
                // Non-standard Country
                if (!hasInvalidCountry &&
                    line.Location_Country__c != null &&
                    line.Location_Country__c != 'US') {
                        hasInvalidCountry = true;
                    }
                
                // Early exit optimization
                if (hasHighDiscount && hasInvalidSubTerm && hasInvalidCountry) {
                    break;
                }
            }
            
            // Build standard messages
            if (hasHighDiscount) {
                issues.add('One or more Quote Lines exceed the allowed discount threshold, which requires approval.');
            }
            
            if (hasInvalidSubTerm) {
                issues.add('One or more Quote Lines have a non-standard Subscription Term. Standard values are 36, 48, or 60 months.');
            }
            
            if (hasInvalidCountry) {
                issues.add('One or more Quote Lines have Location Country other than "US", which is non-standard.');
            }
            
        } catch (Exception ex) {
            System.debug('Error in getQuoteLineIssues: ' + ex.getMessage());
            throw new AuraHandledException(
                'Error retrieving quote line approval issues.'
            );
        }
        
        return issues;
    }
    
    // ================================
    // ENTRY POINT - CLONE QUOTE LINES FROM PRIMARY TO NEW QUOTE
    // ================================
    @InvocableMethod(label='Create Quote Lines for renewal' description='Clone all quote lines from primary quote to new quote' category='Quote')
    public static List<Response> cloneQuoteLines(List<Request> requests) {
        List<Response> responses = new List<Response>();
        
        for (Request req : requests) {
            Response res = new Response();
            try {
                cloneQuoteLinesInternal(req.primaryQuoteId, req.newQuoteId, req.opportunityId);
                res.success = true;
                res.message = 'Quote lines cloned successfully';
            } catch (Exception e) {
                NileException.logException(e);
            }
            responses.add(res);
        }
        
        return responses;
    }
    
    // ================================
    // INVOCABLE VARIABLE CLASSES
    // ================================
    public class Request {
        @InvocableVariable(label='Primary Quote ID' description='Source quote ID to clone from' required=true)
        public Id primaryQuoteId;
        
        @InvocableVariable(label='New Quote ID' description='Target quote ID to clone to' required=true)
        public Id newQuoteId;
        
        @InvocableVariable(label='Opportunity ID' required=true)
        public Id opportunityId;
    }
    
    public class Response {
        @InvocableVariable(label='Success' description='Whether the operation was successful')
        public Boolean success;
        
        @InvocableVariable(label='Message' description='Success message')
        public String message;
        
        @InvocableVariable(label='Error Message' description='Error message if failed')
        public String errorMessage;
    }
    
    // ================================
    // MAIN CLONING LOGIC
    // ================================
    private static void cloneQuoteLinesInternal(Id primaryQuoteId, Id newQuoteId, Id opportunityId) {
        try {
            
            SBQQ__Quote__c newQuote = [
                SELECT Id, SBQQ__PricebookId__c, SBQQ__Account__c, 
                SBQQ__StartDate__c, SBQQ__SubscriptionTerm__c
                FROM SBQQ__Quote__c
                WHERE Id = :newQuoteId
                LIMIT 1
            ];
            
            // Fetch all quote lines from primary quote (ordered by hierarchy)
            List<SBQQ__QuoteLine__c> primaryQuoteLines = [
                SELECT Id, SBQQ__Product__c, SBQQ__ProductCode__c, 
                SBQQ__Quantity__c, SBQQ__ListPrice__c, SBQQ__NetPrice__c,
                SBQQ__Discount__c, SBQQ__StartDate__c, SBQQ__EndDate__c,
                SBQQ__SubscriptionTerm__c, SBQQ__RequiredBy__c, 
                SBQQ__Number__c, SBQQ__Optional__c,
                ACV_Price__c, TCV_Price__c, Locations__c, Account__c,
                SBQQ__Description__c, SBQQ__PricebookEntryId__c,
                SBQQ__CustomerPrice__c, SBQQ__RegularPrice__c,
                SBQQ__SpecialPrice__c, SBQQ__PartnerPrice__c
                FROM SBQQ__QuoteLine__c
                WHERE SBQQ__Quote__c = :primaryQuoteId
                ORDER BY SBQQ__RequiredBy__c NULLS FIRST, SBQQ__Number__c ASC
            ];
            
            if (primaryQuoteLines.isEmpty()) {
                System.debug('No quote lines found on primary quote');
                return;
            }
            
            System.debug('Found ' + primaryQuoteLines.size() + ' quote lines to clone');
            
            // Clone quote lines with nested hierarchy in batches
            cloneQuoteLinesWithHierarchy(newQuote, primaryQuoteLines);
            
            sendQuoteLineCloneEmail(primaryQuoteId, opportunityId);
            
        } catch (Exception e) {
            NileException.logException(e);
            System.debug('Error in cloneQuoteLinesInternal: ' + e.getMessage());
        }
    }
    
    private static void cloneQuoteLinesWithHierarchy(
        SBQQ__Quote__c newQuote,
        List<SBQQ__QuoteLine__c> primaryQuoteLines
    ) {
        try {
            // Build hierarchy map: parent ID → list of children
            Map<Id, List<SBQQ__QuoteLine__c>> hierarchyMap = new Map<Id, List<SBQQ__QuoteLine__c>>();
            Map<Id, SBQQ__QuoteLine__c> oldLineMap = new Map<Id, SBQQ__QuoteLine__c>();
            List<SBQQ__QuoteLine__c> topLevelParents = new List<SBQQ__QuoteLine__c>();
            
            // Organize lines into hierarchy
            for (SBQQ__QuoteLine__c line : primaryQuoteLines) {
                oldLineMap.put(line.Id, line);
                
                if (line.SBQQ__RequiredBy__c == null) {
                    topLevelParents.add(line);
                } else {
                    if (!hierarchyMap.containsKey(line.SBQQ__RequiredBy__c)) {
                        hierarchyMap.put(line.SBQQ__RequiredBy__c, new List<SBQQ__QuoteLine__c>());
                    }
                    hierarchyMap.get(line.SBQQ__RequiredBy__c).add(line);
                }
            }
            
            Map<Id, Id> oldToNewLineIdMap = new Map<Id, Id>();
            
            cloneLevelByLevel(
                topLevelParents,
                newQuote.Id,
                hierarchyMap,
                oldToNewLineIdMap
            );
            
            
        } catch (Exception e) {
            NileException.logException(e);
            System.debug('!!! Error in cloneQuoteLinesWithHierarchy: ' + e.getMessage());
        }
    }
    
    private static void cloneLevelByLevel(
        List<SBQQ__QuoteLine__c> currentLevelLines,
        Id newQuoteId,
        Map<Id, List<SBQQ__QuoteLine__c>> hierarchyMap,
        Map<Id, Id> oldToNewLineIdMap
    ) {
        try {
            if (currentLevelLines == null || currentLevelLines.isEmpty()) {
                return;
            }
            
            List<SBQQ__QuoteLine__c> newLines = new List<SBQQ__QuoteLine__c>();
            Map<Integer, Id> indexToOldIdMap = new Map<Integer, Id>(); 
            for (Integer i = 0; i < currentLevelLines.size(); i++) {
                SBQQ__QuoteLine__c oldLine = currentLevelLines[i];
                SBQQ__QuoteLine__c newLine = oldLine.clone(false, true, false, false);
                newLine.SBQQ__Quote__c = newQuoteId;
                
                if (oldLine.SBQQ__RequiredBy__c != null && oldToNewLineIdMap.containsKey(oldLine.SBQQ__RequiredBy__c)) {
                    newLine.SBQQ__RequiredBy__c = oldToNewLineIdMap.get(oldLine.SBQQ__RequiredBy__c);
                }
                
                newLines.add(newLine);
                indexToOldIdMap.put(i, oldLine.Id);
            }
            
            if (!newLines.isEmpty()) {
                insert newLines;
                
                // Build mapping of old → new IDs
                for (Integer i = 0; i < newLines.size(); i++) {
                    Id oldId = indexToOldIdMap.get(i);
                    Id newId = newLines[i].Id;
                    oldToNewLineIdMap.put(oldId, newId);
                    
                }
            }
            
            List<SBQQ__QuoteLine__c> nextLevelLines = new List<SBQQ__QuoteLine__c>();
            for (SBQQ__QuoteLine__c oldLine : currentLevelLines) {
                if (hierarchyMap.containsKey(oldLine.Id)) {
                    List<SBQQ__QuoteLine__c> children = hierarchyMap.get(oldLine.Id);
                    nextLevelLines.addAll(children);
                    System.debug('  → ' + oldLine.SBQQ__ProductCode__c + ' has ' + children.size() + ' children');
                }
            }
            
            if (!nextLevelLines.isEmpty()) {
                cloneLevelByLevel(
                    nextLevelLines,
                    newQuoteId,
                    hierarchyMap,
                    oldToNewLineIdMap
                );
            }
            
        } catch (Exception e) {
            NileException.logException(e);
        }
    }
    
    private static void sendQuoteLineCloneEmail(Id quoteId, Id oppId) {
        try {
            // Fetch Opportunity + Owner
            Opportunity opp = [
                SELECT Id, Name, Owner.Email, Owner.Name, Account.Name,Contract_Renewal_Date__c
                FROM Opportunity
                WHERE Id = :oppId
                LIMIT 1
            ];
            
            // Fetch Quote info
            SBQQ__Quote__c q = [
                SELECT Id, Name,SBQQ__EndDate__c 
                FROM SBQQ__Quote__c
                WHERE Id = :quoteId
                LIMIT 1
            ];
            
            OrgWideEmailAddress owea = [SELECT Id FROM OrgWideEmailAddress WHERE Address =: Label.OrgWide_Email_No_reply LIMIT 1];
            
            Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
            
            mail.setToAddresses(new String[] {Label.Daniel_Cook_Email});
            mail.setOrgWideEmailAddressId(owea.Id);
            mail.setSubject('A renewal opportunity has been created for you.');
            
            String baseUrl = URL.getOrgDomainUrl().toExternalForm();
            
            String body = 'A renewal opportunity has been created for you.<br/><br>' +
                '<b>Renewal Date:</b> ' + q.SBQQ__EndDate__c + '<br/>' +
                '<b>Opportunity:</b> <a href="' + baseUrl + '/' + opp.Id + '">' + opp.Name + '</a><br/><br>' +
                'Please review and take the next steps as needed.<br/><br>' +
                'Thanks';
            
            mail.setHtmlBody(body);
            
            Messaging.sendEmail(new Messaging.SingleEmailMessage[] { mail });
            
            System.debug('Email sent to ' + opp.Owner.Email);
            
        } catch (Exception e) {
            NileException.logException(e);
        }
    }
}