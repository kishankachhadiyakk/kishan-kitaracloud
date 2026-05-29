/**@@
#APEX CLASS NAME  : OpportunityUtil
#TEST CLASS NAME  : OpportunityUtilTest
#DESCRIPTION      : This is utility class to describe common methods
@@**/ 
public class OpportunityUtil {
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
        } catch (Exception e) { NileException.logException(e); throw new AuraHandledException('Failed to getPicklistValues: ' + e.getMessage());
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
        }catch (Exception ex){ NileException.logException(ex);
                             } //End of catch
        return null;
    }
    
    // Wrapper class for validation results
    public class ValidationResult {
        public Boolean isValid;
        public String errorMessage;
        public List<String> missingFields;
        
        public ValidationResult(Boolean isValid, String errorMessage, List<String> missingFields) {
            this.isValid = isValid;
            this.errorMessage = errorMessage;
            this.missingFields = missingFields != null ? missingFields : new List<String>();
        }
    }
    
    // Wrapper class for stage change validation
    public class StageChangeValidation {
        public Boolean canChange;
        public String errorMessage;
        public Boolean requiresKeyFieldValidation;
        
        public StageChangeValidation(Boolean canChange, String errorMessage, Boolean requiresKeyFieldValidation) {
            this.canChange = canChange;
            this.errorMessage = errorMessage;
            this.requiresKeyFieldValidation = requiresKeyFieldValidation;
        }
    }
    
    // Cache for metadata to avoid repeated queries
    private static List<String> cachedOrderedStages;
    private static Set<String> cachedRequiredTypes;
    private static Set<String> cachedExemptProfiles;
    private static Set<String> cachedSkipStageProfiles;
    private static Map<String, List<String>> cachedStageToFieldsMap;
    
    /**
* Get ordered stages from custom label
*/
    public static List<String> getOrderedStages() {
        if (cachedOrderedStages == null) {
            cachedOrderedStages = (List<String>) JSON.deserialize(Label.Opportunity_Stages, List<String>.class);
        }
        return cachedOrderedStages;
    }
    
    /**
* Get required opportunity types from metadata
*/
    public static Set<String> getRequiredTypes() {
        if (cachedRequiredTypes == null) {
            cachedRequiredTypes = new Set<String>();
            for (KeyFieldRequirement__mdt req : [SELECT Type__c FROM KeyFieldRequirement__mdt]) {
                cachedRequiredTypes.add(req.Type__c);
            }
        }
        return cachedRequiredTypes;
    }
    
    /**
* Get exempt profiles from metadata
*/
    public static Map<String, Set<String>> getExemptProfiles() {
        if (cachedExemptProfiles == null || cachedSkipStageProfiles == null) {
            cachedExemptProfiles = new Set<String>();
            cachedSkipStageProfiles = new Set<String>();
            for (ProfileExemption__mdt prof : [SELECT Profile_Name__c,Profile_for_Skip_Stage__c FROM ProfileExemption__mdt]) {
                cachedExemptProfiles.add(prof.Profile_Name__c);
                cachedSkipStageProfiles.add(prof.Profile_for_Skip_Stage__c);
            }
        }
        return new Map<String, Set<String>>{
            'exemptProfiles' => cachedExemptProfiles,
                'skipStageProfiles' => cachedSkipStageProfiles
                };
                    }
    /**
* Get stage to fields mapping from metadata
*/
    public static Map<String, List<String>> getStageToFieldsMap() {
        if (cachedStageToFieldsMap == null) {
            cachedStageToFieldsMap = new Map<String, List<String>>();
            for (OpportunityPathKeyField__mdt keyField : [
                SELECT KeyField__c, OpportunityPathStage__r.Stage__c 
                FROM OpportunityPathKeyField__mdt
            ]) {
                String stage = keyField.OpportunityPathStage__r.Stage__c;
                if (!cachedStageToFieldsMap.containsKey(stage)) {
                    cachedStageToFieldsMap.put(stage, new List<String>());
                }
                cachedStageToFieldsMap.get(stage).add(keyField.KeyField__c);
            }
        }
        return cachedStageToFieldsMap;
    }
    
    /**
* Get current user profile name
*/
    public static String getCurrentUserProfile() {
        return [SELECT Profile.Name FROM User WHERE Id = :UserInfo.getUserId()].Profile.Name;
    }
    
    /**
* Validate if stage change is allowed
*/
    public static StageChangeValidation validateStageChange(String fromStage, String toStage, String opportunityType, String userProfile) {
        List<String> orderedStages = getOrderedStages();
        Set<String> requiredTypes = getRequiredTypes();
        Map<String, Set<String>> profileSets = getExemptProfiles();       
        Map<String, List<String>> stageToFieldsMap = getStageToFieldsMap();
        
        // Normalize Closed Won/Lost as "Closed"
        String normalizedFromStage = (fromStage == 'Closed Won' || fromStage == 'Closed Lost') ? 'Closed' : fromStage;
        String normalizedToStage = (toStage == 'Closed Won' || toStage == 'Closed Lost') ? 'Closed' : toStage;
        normalizedFromStage = normalizedFromStage != null ? normalizedFromStage.trim().toLowerCase() : '';
        normalizedToStage = normalizedToStage != null ? normalizedToStage.trim().toLowerCase() : '';
        
        List<String> normalizedOrderedStages = new List<String>();
        for (String stage : orderedStages) {
            normalizedOrderedStages.add(stage.trim().toLowerCase());
        }
        
        Integer fromIndex = normalizedOrderedStages.indexOf(normalizedFromStage);
        Integer toIndex = normalizedOrderedStages.indexOf(normalizedToStage);
        
        // Allow moving to "Closed Lost" from any stage
        if (toStage != null && toStage.trim().toLowerCase() == 'closed lost') {
            return new StageChangeValidation(true, null, false);
        }
        
        // Allow backward transitions from any stage to earlier ones
        if (fromIndex != -1 && toIndex != -1 && toIndex < fromIndex) {
            return new StageChangeValidation(true, null, false);
        }
        
        // Allow same-stage selection
        if (fromIndex == toIndex) {
            return new StageChangeValidation(true, null, false);
        }
        
        // Prevent skipping forward stages unless user is exempt
        Boolean canSkipStages = profileSets.get('skipStageProfiles').contains(userProfile);
        if (fromIndex != -1 && toIndex != -1 && toIndex > fromIndex + 1 && !canSkipStages) {
            String expectedNext = orderedStages[fromIndex + 1];
            return new StageChangeValidation(false, 'You cannot skip stages. Please complete "' + expectedNext + '" before moving to "' + toStage + '".',
                                             false);
        }
        
        // Proceed with key field validation if required
        Boolean requiresKeyFieldValidation = requiredTypes.contains(opportunityType) &&
            !profileSets.get('exemptProfiles').contains(userProfile) &&
            stageToFieldsMap.containsKey(fromStage);
        
        // Default: allow
        return new StageChangeValidation(true, null, requiresKeyFieldValidation);
    }
    
    
    
    /**
* Validate key fields for a stage
*/
    public static ValidationResult validateKeyFields(String stageName, Id opportunityId) {
        Map<String, List<String>> stageToFieldsMap = getStageToFieldsMap();
        
        if (!stageToFieldsMap.containsKey(stageName)) {
            return new ValidationResult(true, null, new List<String>());
        }
        
        List<String> requiredFields = stageToFieldsMap.get(stageName);
        if (requiredFields.isEmpty()) {
            return new ValidationResult(true, null, new List<String>());
        }
        
        // Separate opportunity and account fields
        Set<String> opportunityFields = new Set<String>();
        Set<String> accountFields = new Set<String>();
        
        for (String fullField : requiredFields) {
            if (fullField.contains('.')) {
                List<String> parts = fullField.split('\\.');
                if (parts.size() == 2 && parts[0] == 'Account') {
                    accountFields.add(parts[1]);
                }
            } else {
                opportunityFields.add(fullField);
            }
        }
        
        // Build dynamic query
        String query = 'SELECT Id';
        if (!opportunityFields.isEmpty()) {
            query += ', ' + String.join(new List<String>(opportunityFields), ', ');
        }
        if (!accountFields.isEmpty()) {
            query += ', Account.' + String.join(new List<String>(accountFields), ', Account.');
        }
        query += ' FROM Opportunity WHERE Id = :opportunityId LIMIT 1';
        
        List<Opportunity> queriedOpps = Database.query(query);
        if (queriedOpps.isEmpty()) {
            return new ValidationResult(false, 'Opportunity not found', new List<String>());
        }
        
        Opportunity opp = queriedOpps[0];
        List<String> missingFields = new List<String>();
        List<OpportunityPathKeyField__mdt> lstOPKF = [SELECT KeyField__c, OpportunityPathStage__r.Stage__c, Is_Required__c FROM OpportunityPathKeyField__mdt where OpportunityPathStage__r.Stage__c =: stageName];
        Map<String, Boolean> optionalFieldsMap = new Map<String, Boolean>();
        for(OpportunityPathKeyField__mdt opkf: lstOPKF){
            optionalFieldsMap.put(opkf.KeyField__c, opkf.Is_Required__c);
        }
        // Check each required field
        for (String field : requiredFields) {
            try {
                Object value;
                if (field.contains('.')) {
                    List<String> parts = field.split('\\.');
                    if (parts.size() == 2 && parts[0] == 'Account') {
                        SObject account = opp.getSObject('Account');
                        if (account != null) {
                            value = account.get(parts[1]);
                        }
                    }
                } else {
                    value = opp.get(field);
                }
                
                if ((value == null || (value instanceof String && String.isBlank((String) value))) && optionalFieldsMap.get(field) == true ) {
                    missingFields.add(field);
                }
            } catch (Exception e) {
                System.debug('Error checking field ' + field + ': ' + e.getMessage());
                missingFields.add(field + ' (unavailable)');
            }
        }
        
        Boolean isValidationOff =
            Label.Turn_off_Key_field_Validation != null &&
            Label.Turn_off_Key_field_Validation.trim().equalsIgnoreCase('false');
        
        Boolean isValid;
        
        if (!isValidationOff && !missingFields.isEmpty()) {
            isValid = false;   // show validation
        } else {
            isValid = true;    // allow stage change
        }
        
        String errorMessage = isValid
            ? null
            : 'Please complete the key fields before moving to next stage!';
        
        return new ValidationResult(isValid, errorMessage, missingFields);
    }
    
    /**
* Get stage guidance and key fields metadata for LWC
*/
    public static Map<String, Object> getStageGuidanceAndKeyFields(String stageName, String opportunityId) {
        Map<String, Object> result = new Map<String, Object>();
        
        try {
            // Get stage guidance
            List<OpportunityPathStage__mdt> stageRecords = [
                SELECT Stage__c, Guidance_For_Success__c 
                FROM OpportunityPathStage__mdt 
                WHERE Stage__c = :stageName
            ];
            if (!stageRecords.isEmpty()) {
                result.put('guidance', stageRecords[0].Guidance_For_Success__c);
            }
            
            // Get key fields from metadata
            Map<String, List<String>> stageToFieldsMap = getStageToFieldsMap();
            List<String> fieldApiNames = stageToFieldsMap.get(stageName);
            
            if (fieldApiNames == null || fieldApiNames.isEmpty()) {
                result.put('keyFields', new List<Object>());
                result.put('missingFields', new List<String>());
                return result;
            }
            
            // Build field metadata and collect fields for SOQL
            List<String> selectFields = new List<String>();
            Map<String, Map<String, Object>> fieldMetadata = new Map<String, Map<String, Object>>();
            
            for (String apiName : fieldApiNames) {
                system.debug(selectFields+'===selectFields====');
                Map<String, Object> fieldData = buildFieldMetadata(apiName, selectFields);
                fieldMetadata.put(apiName, fieldData);
            }
            system.debug(fieldMetadata+'==fieldMetadata==');
            // Run SOQL
            String soql = 'SELECT ' + String.join(selectFields, ',') + ' FROM Opportunity WHERE Id = :opportunityId LIMIT 1';
            Opportunity opp = Database.query(soql);
            
            // Populate values
            List<Map<String, Object>> keyFields = new List<Map<String, Object>>();
            List<String> missingFields = new List<String>();
            List<OpportunityPathKeyField__mdt> lstOPKF = [SELECT KeyField__c, OpportunityPathStage__r.Stage__c, Is_Required__c FROM OpportunityPathKeyField__mdt where OpportunityPathStage__r.Stage__c =: stageName];
            Map<String, Boolean> optionalFieldsMap = new Map<String, Boolean>();
            for(OpportunityPathKeyField__mdt opkf: lstOPKF){
                optionalFieldsMap.put(opkf.KeyField__c, opkf.Is_Required__c);
            }
            for (String apiName : fieldApiNames) {
                Map<String, Object> fieldData = fieldMetadata.get(apiName);
                populateFieldValue(fieldData, opp, apiName);
                keyFields.add(fieldData);
                
                // Check if field is missing
                Object value = fieldData.get('fieldValue');
                system.debug(optionalFieldsMap.get(apiName)+'===111===');
                if ((value == null || (value instanceof String && String.isBlank((String) value))) && optionalFieldsMap.get(apiName) == true) {
                    missingFields.add((String) fieldData.get('fieldLabel'));
                }
            }
            
            result.put('keyFields', keyFields);
            result.put('missingFields', missingFields);
            
        } catch (Exception ex) {
            result.put('keyFields', new List<Object>());
            result.put('missingFields', new List<String>());
        }
        
        return result;
    }
    
    /**
* Helper method to build field metadata
*/
    private static Map<String, Object> buildFieldMetadata(String apiName, List<String> selectFields) {
        Map<String, Object> fieldData = new Map<String, Object>();
        fieldData.put('fieldApiName', apiName);
        
        if (apiName.contains('.')) {
            // Related field like Account.Potential_ACV_Of_Account__c
            List<String> parts = apiName.split('\\.');
            String relationName = parts[0];
            String fieldName = parts[1];
            
            Schema.SObjectType relatedType = Schema.getGlobalDescribe().get(relationName);
            if (relatedType != null) {
                Schema.DescribeSObjectResult describeObj = relatedType.getDescribe();
                Schema.DescribeFieldResult fieldDesc = describeObj.fields.getMap().get(fieldName).getDescribe();
                
                fieldData.put('fieldLabel', fieldDesc.getLabel());
                fieldData.put('fieldType', String.valueOf(fieldDesc.getType()));
                fieldData.put('helpText', fieldDesc.getInlineHelpText());
                fieldData.put('relationName', relationName);
                fieldData.put('relatedFieldName', fieldName);
                fieldData.put('isRelatedField', true);
                fieldData.put('isAccountField', relationName == 'Account');
                selectFields.add(apiName);
            }
        } else {
            // Direct field or lookup field
            Schema.DescribeFieldResult fieldDesc = Opportunity.SObjectType.getDescribe()
                .fields.getMap()
                .get(apiName)
                .getDescribe();
            
            fieldData.put('fieldLabel', fieldDesc.getLabel());
            fieldData.put('fieldType', String.valueOf(fieldDesc.getType()));
            fieldData.put('helpText', fieldDesc.getInlineHelpText());
            
            if (fieldDesc.getType() == Schema.DisplayType.REFERENCE) {
                String relationshipName = fieldDesc.getRelationshipName();
                fieldData.put('isLookup', true);
                fieldData.put('relationshipName', relationshipName);
                selectFields.add(relationshipName + '.Name');
            }
            
            selectFields.add(apiName);
        }
        
        return fieldData;
    }
    
    /**
* Helper method to populate field value
*/
    private static void populateFieldValue(Map<String, Object> fieldData, Opportunity opp, String apiName) {
        if (fieldData.containsKey('isRelatedField') && (Boolean) fieldData.get('isRelatedField')) {
            // Handle Account.Potential_ACV_Of_Account__c
            String relationName = (String) fieldData.get('relationName');
            String fieldName = (String) fieldData.get('relatedFieldName');
            SObject relatedObj = opp.getSObject(relationName);
            fieldData.put('fieldValue', relatedObj != null ? relatedObj.get(fieldName) : null);
        } else if (fieldData.containsKey('isLookup') && (Boolean) fieldData.get('isLookup')) {
            // Handle lookup fields
            String relationshipName = (String) fieldData.get('relationshipName');
            SObject relatedObj = opp.getSObject(relationshipName);
            fieldData.put('fieldValue', relatedObj != null ? relatedObj.get('Name') : null);
        } else {
            // Direct field
            fieldData.put('fieldValue', opp.get(apiName));
        }
    }
    
    /**
* Validate key fields for opportunities with stage changes (for trigger use)
*/
    public static void validateKeyFieldsOnStageChange(List<Opportunity> newList, Map<Id, Opportunity> oldMap) {
        try {
            // Get opportunities with stage changes
            List<Opportunity> stageChangedOpps = new List<Opportunity>();
            for (Opportunity opp : newList) {
                Opportunity oldOpp = oldMap.get(opp.Id);
                if (opp.StageName != oldOpp.StageName) {
                    stageChangedOpps.add(opp);
                }
            }
            
            if (stageChangedOpps.isEmpty()) return;
            
            String currentProfile = getCurrentUserProfile();
            
            // Validate each opportunity
            for (Opportunity opp : stageChangedOpps) {
                Opportunity oldOpp = oldMap.get(opp.Id);
                String fromStage = oldOpp.StageName;
                String toStage = opp.StageName;
                
                // Validate stage change
                StageChangeValidation stageValidation = validateStageChange(fromStage, toStage, opp.Type, currentProfile);
                
                if (!stageValidation.canChange) {
                    opp.addError(stageValidation.errorMessage);
                    continue;
                }
                
                // Validate key fields if required
                if (stageValidation.requiresKeyFieldValidation && Label.Turn_off_Key_field_Validation == 'False') {
                    ValidationResult keyFieldValidation = validateKeyFields(fromStage, opp.Id);
                    if (!keyFieldValidation.isValid) {
                        opp.addError(keyFieldValidation.errorMessage);
                    }
                }
            }
            
        } catch (Exception ex) {NileException.logException(ex);throw ex;
                               }
    }
    /**@@
* Method Name   : sendPOCRequestEmails
* DESCRIPTION   : Sending Email to Opportunity Owner
* @param oppList  List of newly inserted Opportunities.
@@**/
    public static void sendPOCRequestEmails(List<Opportunity> oppList) {
        try {
            if (oppList == null || oppList.isEmpty()) return;
            
            List<Messaging.SingleEmailMessage> emails = new List<Messaging.SingleEmailMessage>();
            Set<Id> ownerIds   = new Set<Id>();
            Set<Id> accountIds = new Set<Id>();
            Set<Id> saIds      = new Set<Id>();
            
            for (Opportunity opp : oppList) {
                if (opp.Type == 'POC') {
                    if (opp.OwnerId != null)   ownerIds.add(opp.OwnerId);
                    if (opp.AccountId != null) accountIds.add(opp.AccountId);
                    if (opp.SA__c != null)     saIds.add(opp.SA__c);
                }
            }
            if (ownerIds.isEmpty()) return;
            
            // Users: owners + SA users (single query)
            Map<Id, User> userMap = new Map<Id, User>([
                SELECT Id, Email, Name, UserRoleId
                FROM User
                WHERE (Id IN :ownerIds OR Id IN :saIds) AND IsActive = true
            ]);
            
            // Accounts
            Map<Id, Account> accountMap = new Map<Id, Account>();
            if (!accountIds.isEmpty()) {
                accountMap = new Map<Id, Account>([
                    SELECT Id, Name
                    FROM Account
                    WHERE Id IN :accountIds
                ]);
            }
            
            // ----- Role hierarchy: get parent role users (managers) -----
            Set<Id> roleIds = new Set<Id>();
            for (User u : userMap.values()) if (u.UserRoleId != null) roleIds.add(u.UserRoleId);
            
            Map<Id, Id> roleToParentMap = new Map<Id, Id>();
            if (!roleIds.isEmpty()) {
                for (UserRole ur : [
                    SELECT Id, ParentRoleId
                    FROM UserRole
                    WHERE Id IN :roleIds
                ]) {
                    if (ur.ParentRoleId != null) roleToParentMap.put(ur.Id, ur.ParentRoleId);
                }
            }
            
            Set<Id> parentRoleIds = new Set<Id>(roleToParentMap.values());
            Map<Id, List<User>> parentRoleUsersMap = new Map<Id, List<User>>();
            if (!parentRoleIds.isEmpty()) {
                for (User u : [
                    SELECT Id, Email, UserRoleId
                    FROM User
                    WHERE UserRoleId IN :parentRoleIds AND IsActive = true AND (Name =: Constant.USER_ROLE_AE_DIRECTOR_WEST OR Name =: Constant.USER_ROLE_AE_DIRECTOR_EAST)
                ]) {
                    List<User> bucket = parentRoleUsersMap.get(u.UserRoleId);
                    if (bucket == null) {
                        bucket = new List<User>();
                        parentRoleUsersMap.put(u.UserRoleId, bucket);
                    }
                    bucket.add(u);
                }
            }
            
            // ----- Custom Metadata: template & from address -----
            // Adjust the API names to match your CMDT.
            POC_90Days_Email__mdt emailSetting = [
                SELECT DeveloperName, From_Email__c, To_Addresses__c, Cc_Addresses__c, Subject__c, Email_Body__c
                FROM POC_90Days_Email__mdt
                WHERE DeveloperName = 'POC_Email_90Days'
                LIMIT 1
            ];
            
            OrgWideEmailAddress owea;
            if (!String.isBlank(emailSetting.From_Email__c)) {
                List<OrgWideEmailAddress> oweas = [
                    SELECT Id
                    FROM OrgWideEmailAddress
                    WHERE Address = :emailSetting.From_Email__c
                    LIMIT 1
                ];
                if (!oweas.isEmpty()) owea = oweas[0];
            }
            
            // ----- Build & send -----
            for (Opportunity opp : oppList) {
                if (opp.Type != 'POC') continue;
                
                User owner = userMap.get(opp.OwnerId);
                
                // Collect To addresses
                Set<String> toSet = new Set<String>();
                
                // From CMDT (if defined)
                if (!String.isBlank(emailSetting.To_Addresses__c)) {
                    for (String e : splitEmails(emailSetting.To_Addresses__c)) toSet.add(e);
                }
                
                // Always add Opp Owner as To (if required)
                if (owner != null && !String.isBlank(owner.Email)) {
                    toSet.add(owner.Email);
                }
                
                // Collect CC addresses
                Set<String> ccSet = new Set<String>();
                
                // Managers via parent role
                if (owner != null && owner.UserRoleId != null) {
                    Id parentRoleId = roleToParentMap.get(owner.UserRoleId);
                    if (parentRoleId != null) {
                        List<User> mgrs = parentRoleUsersMap.get(parentRoleId);
                        if (mgrs != null) {
                            for (User mgr : mgrs) if (!String.isBlank(mgr.Email)) ccSet.add(mgr.Email);
                        }
                    }
                }
                
                // SA email
                if (opp.SA__c != null) {
                    User saUser = userMap.get(opp.SA__c);
                    if (saUser != null && !String.isBlank(saUser.Email)) ccSet.add(saUser.Email);
                }
                
                // Joanna (and any other static CCs) from CMDT
                if (!String.isBlank(emailSetting.Cc_Addresses__c)) {
                    for (String e : splitEmails(emailSetting.Cc_Addresses__c)) ccSet.add(e);
                }
                
                // Merge fields
                String accountName = accountMap.containsKey(opp.AccountId) ? accountMap.get(opp.AccountId).Name : '';
                String subj = safeReplace(emailSetting.Subject__c, 'Opportunity_Owner_Name', owner != null ? owner.Name : '');
                subj = safeReplace(subj, 'Account_Name', accountName);
                
                String body = safeReplace(emailSetting.Email_Body__c, 'Opportunity_Owner_Name', owner != null ? owner.Name : '');
                body = safeReplace(body, 'Account_Name', accountName);
                
                // Handle HTML vs plain text
                Boolean hasHtml = body != null && Pattern.compile('<[^>]+>').matcher(body).find();
                if (!hasHtml) {
                    body = body.replace('\n', '<br/>');
                }
                
                // Compose email
                if (!toSet.isEmpty()) {
                    Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
                    mail.setToAddresses(new List<String>(toSet));
                    if (!ccSet.isEmpty()) mail.setCcAddresses(new List<String>(ccSet));
                    mail.setSubject(subj);
                    mail.setHtmlBody(body);
                    if (owea != null) mail.setOrgWideEmailAddressId(owea.Id);
                    
                    emails.add(mail);
                }
            }
            
            system.debug('emails = = = =' + emails);
            if (!emails.isEmpty()) {
                Messaging.sendEmail(emails, false);
            }
        } catch (Exception ex) {NileException.logException(ex);throw ex;
                               }
    }
    
    /** Utility: split comma/semicolon-separated emails, trim, drop empties */
    private static List<String> splitEmails(String raw) {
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
    
    /** Utility: null-safe token replace */
    private static String safeReplace(String source, String token, String value) {
        String s = source == null ? '' : source;
        String v = value  == null ? '' : value;
        return s.replace(token, v);
    }
    
    public static void sendPOC14DaysEmails() {
        try {
            Date targetDate = System.today().addDays(14);
            
            List<Opportunity> opps = [
                SELECT Id, Name, POC_End_Date__c, Account.Name, OwnerId,
                Owner.FirstName, Owner.Email, Owner.UserRoleId,
                Owner.UserRole.ParentRoleId,
                SA__c, SA__r.FirstName, SA__r.Email
                FROM Opportunity
                WHERE POC_End_Date__c = :targetDate
                AND Type = 'POC'
            ];
            
            if (opps.isEmpty()) return;
            
            // Collect users (owners + SAs) for email lookup
            Set<Id> userIds = new Set<Id>();
            if (!opps.isEmpty() && opps.size() > 0) {
                for (Opportunity opp : opps) {
                    if (opp.OwnerId != null) userIds.add(opp.OwnerId);
                    if (opp.SA__c != null) userIds.add(opp.SA__c);
                }
            }
            
            Map<Id, User> userMap = new Map<Id, User>([
                SELECT Id, FirstName, Email, UserRoleId, UserRole.ParentRoleId
                FROM User
                WHERE Id IN :userIds AND IsActive = true
            ]);
            
            // Managers (parent role users)
            Set<Id> parentRoleIds = new Set<Id>();
            if (!opps.isEmpty() && opps.size() > 0) {
                for (Opportunity opp : opps) {
                    if (opp.Owner != null && opp.Owner.UserRole != null && opp.Owner.UserRole.ParentRoleId != null) {
                        parentRoleIds.add(opp.Owner.UserRole.ParentRoleId);
                    }
                }
            }
            
            Map<Id, List<User>> parentRoleUsersMap = new Map<Id, List<User>>();
            if (!parentRoleIds.isEmpty()) {
                for (User u : [
                    SELECT Id, Email, UserRoleId
                    FROM User
                    WHERE UserRoleId IN :parentRoleIds AND IsActive = true AND (Name =: Constant.USER_ROLE_AE_DIRECTOR_WEST OR Name =: Constant.USER_ROLE_AE_DIRECTOR_EAST)
                ]) {
                    if (!parentRoleUsersMap.containsKey(u.UserRoleId)) {
                        parentRoleUsersMap.put(u.UserRoleId, new List<User>());
                    }
                    parentRoleUsersMap.get(u.UserRoleId).add(u);
                }
            }
            
            // ----- Custom Metadata -----
            Opportunity_POC_14Days_Email__mdt emailSetting = [
                SELECT To_Addresses__c, Cc_Addresses__c, Subject__c, Email_Body__c, From_Email__c
                FROM Opportunity_POC_14Days_Email__mdt
                WHERE DeveloperName = 'POC_Email_14Days'
                LIMIT 1
            ];
            
            OrgWideEmailAddress owea;
            if (!String.isBlank(emailSetting.From_Email__c)) {
                List<OrgWideEmailAddress> oweas = [
                    SELECT Id
                    FROM OrgWideEmailAddress
                    WHERE Address = :emailSetting.From_Email__c
                    LIMIT 1
                ];
                if (!oweas.isEmpty()) owea = oweas[0];
            }
            
            List<Messaging.SingleEmailMessage> emails = new List<Messaging.SingleEmailMessage>();
            
            if (!opps.isEmpty() && opps.size() > 0) {
                for (Opportunity opp : opps) {
                    User owner = userMap.get(opp.OwnerId);
                    User sa    = userMap.get(opp.SA__c);
                    
                    // ---------------- To Addresses ----------------
                    Set<String> toSet = new Set<String>();
                    if (owner != null && !String.isBlank(owner.Email)) toSet.add(owner.Email);
                    if (sa != null && !String.isBlank(sa.Email)) toSet.add(sa.Email);
                    
                    // Add extra static To addresses from CMDT
                    if (!String.isBlank(emailSetting.To_Addresses__c)) {
                        for (String t : splitEmails(emailSetting.To_Addresses__c)) toSet.add(t);
                    }
                    
                    // ---------------- CC Addresses ----------------
                    Set<String> ccSet = new Set<String>();
                    
                    // Static CCs from CMDT
                    if (!String.isBlank(emailSetting.Cc_Addresses__c)) {
                        for (String c : splitEmails(emailSetting.Cc_Addresses__c)) ccSet.add(c);
                    }
                    
                    // Manager (via parent role)
                    if (owner != null && owner.UserRoleId != null) {
                        Id parentRoleId = owner.UserRoleId != null && owner.UserRole != null ? owner.UserRole.ParentRoleId : null;
                        if (parentRoleId != null) {
                            List<User> mgrs = parentRoleUsersMap.get(parentRoleId);
                            if (mgrs != null) {
                                for (User mgr : mgrs) {
                                    if (!String.isBlank(mgr.Email)) ccSet.add(mgr.Email);
                                }
                            }
                        }
                    }
                    
                    // ---------------- Subject + Body ----------------
                    String subj = emailSetting.Subject__c;
                    subj = safeReplace(subj, 'Account_Name', opp.Account != null ? opp.Account.Name : '');
                    subj = safeReplace(subj, 'Opportunity_Owner_Name', owner != null ? owner.FirstName : '');
                    subj = safeReplace(subj, 'SA_Name', sa != null ? sa.FirstName : '');
                    
                    String body = emailSetting.Email_Body__c;
                    body = safeReplace(body, 'Account_Name', opp.Account != null ? opp.Account.Name : '');
                    body = safeReplace(body, 'First_Name_Owner', owner != null ? owner.FirstName : '');
                    body = safeReplace(body, 'First_Name_SA', sa != null ? sa.FirstName : '');
                    
                    // detect HTML or plain text
                    Boolean hasHtml = body != null && Pattern.compile('<[^>]+>').matcher(body).find();
                    if (!hasHtml) {
                        body = body.replace('\n', '<br/>');
                    }
                    
                    // ---------------- Compose Email ----------------
                    Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
                    mail.setToAddresses(new List<String>(toSet));
                    if (!ccSet.isEmpty()) mail.setCcAddresses(new List<String>(ccSet));
                    mail.setSubject(subj);
                    mail.setHtmlBody(body);
                    if (owea != null) mail.setOrgWideEmailAddressId(owea.Id);
                    
                    emails.add(mail);
                }
            }
            if (!emails.isEmpty()) {
                Messaging.sendEmail(emails, false);
            }
            
        } catch (Exception ex) {NileException.logException(ex);throw ex;
                               }
    }
    
    /**
* Clear cache (useful for testing)
*/
    @TestVisible
    private static void clearCache() {
        cachedOrderedStages = null;
        cachedRequiredTypes = null;
        cachedExemptProfiles = null;
        cachedSkipStageProfiles = null;
        cachedStageToFieldsMap = null;
    }
    
    /**
* Updates PoC_Form__c field on a list of Opportunities
* where POC_End_Date__c = today.
*/
    public static void updatePOCStatus(List<Opportunity> oppList) {
        try {
            for (Opportunity opp : oppList) {
                opp.PoC_Form__c = 'Completed';
            }
            if (!oppList.isEmpty()) {
                update oppList;
            }
        } catch (Exception ex) { NileException.logException(ex); throw ex; // rethrow if needed
                               }
    }
    
    /*
*  Utility method to update Stored_ACV__c
*/
    public static void updateStoredACV(List<Opportunity> oppList) {
        try {
            List<Opportunity> OpptoUpdate = new List<Opportunity>();
            for (Opportunity opp : oppList) {
                if(!String.isBlank(opp.Initiated_By__c) && opp.StageName != 'Closed Lost'){
                    opp.Stored_ACV__c = opp.Annual_Contract_Value__c != null ? opp.Annual_Contract_Value__c : 0;
                    OpptoUpdate.add(opp);
                }
            }
            if (!OpptoUpdate.isEmpty()) {
                update OpptoUpdate;
            }
        } catch (Exception ex) { NileException.logException(ex); throw ex;
                               }
    }
    
    
    public class Input {
        @InvocableVariable(required=true)
        public Id opportunityId;
    }
    /** 
* Recomputes Contact_Role__c for contacts referenced by given Opportunities
* @param oppIds Set of Opportunity IDs to process
*/ 
    @InvocableMethod(label='RecomputeContactRolesfromOpportunities' description='Recomputes Contact.Contact_Role__c for contacts referenced by given Opportunities')
    public static void recomputeContactRoles(List<Input> inputs) {
        try{
            if (inputs == null || inputs.isEmpty()) return;
            
            Set<Id> oppIds = new Set<Id>();
            for (Input inpt : inputs) {
                if (inpt != null && inpt.opportunityId != null) {
                    oppIds.add(inpt.opportunityId);
                }
            }
            if (oppIds == null || oppIds.isEmpty()) return;
            
            // Get Opportunity records with buyer lookups AND previous contacts
            Map<Id, Opportunity> oppMap = new Map<Id, Opportunity>(
                [SELECT Id, Coach1__c, Economic_Buyer__c, Technical_Buyer__c, User_Buyer__c,
                 Previous_Buyer_Contacts__c
                 FROM Opportunity
                 WHERE Id IN :oppIds]
            );
            
            // Collect all affected contact IDs (current + previous)
            Set<Id> affectedContactIds = new Set<Id>();
            
            for (Opportunity o : oppMap.values()) {
                // Add current contacts
                if (o.Coach1__c != null) affectedContactIds.add(o.Coach1__c);
                if (o.Economic_Buyer__c != null) affectedContactIds.add(o.Economic_Buyer__c);
                if (o.Technical_Buyer__c != null) affectedContactIds.add(o.Technical_Buyer__c);
                if (o.User_Buyer__c != null) affectedContactIds.add(o.User_Buyer__c);
                
                // Add previous contacts from stored field
                if (String.isNotBlank(o.Previous_Buyer_Contacts__c)) {
                    List<String> prevContactIds = o.Previous_Buyer_Contacts__c.split(';');
                    for (String contactIdStr : prevContactIds) {
                        if (String.isNotBlank(contactIdStr) && contactIdStr.length() == 18) {
                            try {
                                Id contactId = Id.valueOf(contactIdStr.trim());
                                affectedContactIds.add(contactId);
                            } catch (Exception ex) {
                                // Invalid ID, skip
                                System.debug('Invalid contact ID in Previous_Buyer_Contacts__c: ' + contactIdStr);
                            }
                        }
                    }
                }
            }
            
            if (affectedContactIds.isEmpty()) return;
            
            // Query ALL Opportunities that reference any of these contacts
            List<Opportunity> relOpps = [
                SELECT Id, Coach1__c, Economic_Buyer__c, Technical_Buyer__c, User_Buyer__c
                FROM Opportunity
                WHERE Coach1__c IN :affectedContactIds
                OR Economic_Buyer__c IN :affectedContactIds
                OR Technical_Buyer__c IN :affectedContactIds
                OR User_Buyer__c IN :affectedContactIds
            ];
            
            // Build fresh role map for all affected contacts
            Map<Id, Set<String>> contactToRoles = new Map<Id, Set<String>>();
            
            for (Opportunity o : relOpps) {
                if (o.Coach1__c != null) {
                    if (!contactToRoles.containsKey(o.Coach1__c))
                        contactToRoles.put(o.Coach1__c, new Set<String>());
                    contactToRoles.get(o.Coach1__c).add('Coach');
                }
                if (o.Economic_Buyer__c != null) {
                    if (!contactToRoles.containsKey(o.Economic_Buyer__c))
                        contactToRoles.put(o.Economic_Buyer__c, new Set<String>());
                    contactToRoles.get(o.Economic_Buyer__c).add('Economic Buyer');
                }
                if (o.Technical_Buyer__c != null) {
                    if (!contactToRoles.containsKey(o.Technical_Buyer__c))
                        contactToRoles.put(o.Technical_Buyer__c, new Set<String>());
                    contactToRoles.get(o.Technical_Buyer__c).add('Technical Buyer');
                }
                if (o.User_Buyer__c != null) {
                    if (!contactToRoles.containsKey(o.User_Buyer__c))
                        contactToRoles.put(o.User_Buyer__c, new Set<String>());
                    contactToRoles.get(o.User_Buyer__c).add('User Buyer');
                }
            }
            
            // Prepare contact updates
            List<Contact> contactsToUpdate = new List<Contact>();
            
            // Update contacts with roles
            for (Id cid : contactToRoles.keySet()) {
                List<String> rolesList = new List<String>(contactToRoles.get(cid));
                rolesList.sort(); // Consistent ordering
                String rolesJoined = String.join(rolesList, ';');
                contactsToUpdate.add(new Contact(
                    Id = cid,
                    Contact_Role__c = rolesJoined
                ));
            }
            
            // Clear roles for contacts no longer referenced
            for (Id cid : affectedContactIds) {
                if (!contactToRoles.containsKey(cid)) {
                    contactsToUpdate.add(new Contact(
                        Id = cid, 
                        Contact_Role__c = null
                    ));
                }
            }
            
            // Perform DML
            if (!contactsToUpdate.isEmpty()) {
                update contactsToUpdate;
            }
        } catch (Exception ex) { String opIds = String.valueof(inputs[0].opportunityId);  NileException.logException(ex, opIds);
                               }
    }
    
    public static void createContactRole(List<Opportunity> newList){
        try{
            Set<Id> accountIds = new Set<Id>();
            Map<Id, List<Opportunity>> accountToOppsMap = new Map<Id, List<Opportunity>>();
            
            // Collect Account IDs
            for (Opportunity opp : newList) {
                if (opp.AccountId != null) {
                    accountIds.add(opp.AccountId);
                    
                    if (!accountToOppsMap.containsKey(opp.AccountId)) {
                        accountToOppsMap.put(opp.AccountId, new List<Opportunity>());
                    }
                    accountToOppsMap.get(opp.AccountId).add(opp);
                }
            }
            
            if (accountIds.isEmpty()) return;
            
            // Get all Contacts for these Accounts
            List<Contact> contacts = [
                SELECT Id, AccountId 
                FROM Contact 
                WHERE AccountId IN :accountIds
            ];
            
            // Create Opportunity Contact Roles
            List<OpportunityContactRole> ocrList = new List<OpportunityContactRole>();
            
            for (Contact con : contacts) {
                if (accountToOppsMap.containsKey(con.AccountId)) {
                    for (Opportunity opp : accountToOppsMap.get(con.AccountId)) {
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
        } catch (Exception ex) {
            NileException.logException(ex);
        }
    }
    
    /**
* #APEX METHOD NAME : getFieldSetFields
* @description : This Apex method retrieves field set fields with their metadata and values from an Opportunity record.
*                It handles related objects, reference fields, and special cases like Account and Pricebook2.
* @param fieldSetName The API name of the field set to retrieve
* @param opportunityId The ID of the Opportunity record
* @return List<FieldDetail> A list of FieldDetail objects containing field metadata and values
*/
    @AuraEnabled
    public static List<FieldDetail> getFieldSetFields(String fieldSetName, Id opportunityId) {
        try {
            String accountName = '';
            Id accountId = null;
            
            // Get opportunity details
            if (opportunityId != null) {
                Opportunity opp = [SELECT Id, Name, AccountId, Account.Name FROM Opportunity WHERE Id = :opportunityId LIMIT 1];
                if (opp.AccountId != null) {
                    accountId = opp.AccountId;
                    accountName = opp.Account.Name;
                }
            }
            
            // Get field set
            Schema.FieldSet fieldSet = Schema.SObjectType.Opportunity.fieldSets.getMap().get(fieldSetName);
            List<FieldDetail> fieldDetails = new List<FieldDetail>();
            
            if (fieldSet != null) {
                Map<String, Schema.SObjectField> fieldsMap = Schema.SObjectType.Opportunity.fields.getMap();
                
                // Build dynamic query to get field values
                Set<String> fieldApiNames = new Set<String>{'Id', 'Name', 'AccountId', 'Account.Name'};
                    for (Schema.FieldSetMember fsm : fieldSet.getFields()) {
                        fieldApiNames.add(fsm.getFieldPath());
                    }
                
                String query = 'SELECT ' + String.join(new List<String>(fieldApiNames), ', ') + 
                    ' FROM Opportunity WHERE Id = :opportunityId LIMIT 1';
                
                List<Opportunity> oppList = Database.query(query);
                Opportunity oppRecord = oppList.isEmpty() ? null : oppList[0];
                
                // Populate FieldDetail list
                for (Schema.FieldSetMember fsm : fieldSet.getFields()) {
                    String fieldPath = fsm.getFieldPath();
                    Schema.SObjectField fieldSchema = fieldsMap.get(fieldPath);
                    
                    if (fieldSchema == null) {
                        System.debug('Field not found: ' + fieldPath);
                        continue;
                    }
                    
                    Schema.DescribeFieldResult fieldDescribe = fieldSchema.getDescribe();
                    String type = fieldDescribe.getType().name();
                    String label = fsm.getLabel();
                    
                    FieldDetail fieldDetail = new FieldDetail();
                    fieldDetail.label = label;
                    fieldDetail.apiName = fieldPath;
                    fieldDetail.type = type;
                    fieldDetail.required = fsm.getRequired() || fieldPath == 'CloseDate' || fieldPath == 'StageName';
                    
                    // Check if it's an account field
                    Boolean isAccountField = fieldPath == 'AccountId' || 
                        fieldPath == 'Account.Name' || 
                        fieldPath.startsWith('Account.');
                    fieldDetail.isAccountField = isAccountField;
                    
                    // Get field value from the record
                    Object fieldValue = null;
                    if (oppRecord != null) {
                        if (fieldPath.contains('.')) {
                            List<String> parts = fieldPath.split('\\.');
                            SObject relatedObj = oppRecord.getSObject(parts[0]);
                            if (relatedObj != null) {
                                fieldValue = relatedObj.get(parts[1]);
                            }
                        } else {
                            fieldValue = oppRecord.get(fieldPath);
                        }
                    }
                    
                    // Handle REFERENCE type fields
                    if (type == 'REFERENCE') {
                        List<Schema.sObjectType> referenceTo = fieldDescribe.getReferenceTo();
                        if (!referenceTo.isEmpty()) {
                            String referenceObjectName = referenceTo[0].getDescribe().getName();
                            String refObjectLabel = referenceTo[0].getDescribe().getLabel();
                            fieldDetail.referenceObjectName = referenceObjectName;
                            fieldDetail.refObjectLabel = refObjectLabel;
                            
                            // Handle Account field
                            if (referenceObjectName == 'Account' && accountId != null) {
                                fieldDetail.value = String.valueOf(accountId);
                                fieldDetail.accountName = accountName;
                            } else {
                                fieldDetail.value = fieldValue;
                            }
                            
                            // Handle Pricebook2 - set standard pricebook
                            if (referenceObjectName == 'Pricebook2') {
                                try {
                                    Pricebook2 pb2 = [SELECT Id, Name 
                                                      FROM Pricebook2 
                                                      WHERE IsStandard = true 
                                                      LIMIT 1];
                                    fieldDetail.value = pb2.Id;
                                } catch (Exception e) {
                                    System.debug('Error getting standard pricebook: ' + e.getMessage());
                                    fieldDetail.value = fieldValue;
                                }
                            }
                        }
                    } else {
                        if (fieldPath == 'CloseDate') {
                            fieldDetail.value = null;
                        } else {
                            fieldDetail.value = fieldValue;
                        }
                        // Handle account name display
                        if (isAccountField) {
                            fieldDetail.accountName = accountName;
                        }
                    }
                    
                    fieldDetails.add(fieldDetail);
                }
            }
            
            return fieldDetails;
            
        } catch (Exception ex) {
            NileException.logException(ex);
            return null;
        }
    }
    
    /**
* #APEX METHOD NAME : getOpportunityFieldSetData
* @description : This Apex method retrieves opportunity field set data for the clone modal including popup fields,
*                predefined fields, and opportunity details
* @param opportunityId The ID of the Opportunity record
* @return Map<String, Object> A map containing popupFields, predefinedFieldNames, and opportunity data
*/
    @AuraEnabled
    public static Map<String, Object> getOpportunityFieldSetData(Id opportunityId) {
        try {
            // Get popup field details
            List<FieldDetail> popupFields = getFieldSetFields('Clone_Opportunity', opportunityId);
            
            // Get predefined field names
            List<FieldDetail> predefinedFields = getFieldSetFields('Predefine_Opportunity_Clone_Fields', opportunityId);
            List<String> predefinedFieldNames = new List<String>();
            for (FieldDetail fd : predefinedFields) {
                predefinedFieldNames.add(fd.apiName);
            }
            Opportunity opp = [SELECT Id, Name, AccountId, Account.Name,Type 
                               FROM Opportunity 
                               WHERE Id = :opportunityId 
                               LIMIT 1];
            
            Map<String, Object> result = new Map<String, Object>();
            result.put('popupFields', popupFields);
            result.put('predefinedFieldNames', predefinedFieldNames);
            result.put('opportunity', opp);
            
            return result;
            
        } catch (Exception ex) {
            NileException.logException(ex);
            return null;
        }
    }
    
    /**
* #APEX METHOD NAME : cloneOpportunityRecord
* @description : This Apex method clones an Opportunity record with specified field values. It handles popup field values,
*                predefined field copying, special naming conventions for renewals, and date field conversions.
* @param originalOpportunityId The ID of the original Opportunity record to clone
* @param fieldValues A map of field API names and their values to set on the cloned opportunity
* @return Id The ID of the newly created cloned Opportunity record
*/
    @AuraEnabled
    public static Id cloneOpportunityRecord(Id originalOpportunityId, Map<String, Object> fieldValues) {
        try {
            List<FieldDetail> predefinedFields = getFieldSetFields('Predefine_Opportunity_Clone_Fields', originalOpportunityId);
            Set<String> fieldNames = new Set<String>{'Id', 'Name', 'AccountId', 'Account.Name','Type','Cloned_From__c'};
                for (FieldDetail fd : predefinedFields) {
                    if (!fd.apiName.contains('.')) {
                        fieldNames.add(fd.apiName);
                    }
                }
            
            String query = 'SELECT ' + String.join(new List<String>(fieldNames), ', ') + 
                ' FROM Opportunity WHERE Id = :originalOpportunityId LIMIT 1';
            
            List<Opportunity> oppList = Database.query(query);
            
            if (oppList.isEmpty()) {
                throw new AuraHandledException('Original opportunity not found');
            }
            
            Opportunity originalOpp = oppList[0];
            Opportunity newOpp = new Opportunity();
            newOpp.AccountId = originalOpp.AccountId;
            
            for (String fieldName : fieldValues.keySet()) {
                if (fieldName != 'isRenewal' && fieldName != 'AccountId' && !fieldName.contains('.')) {
                    Object fieldValue = fieldValues.get(fieldName);
                    
                    if (fieldValue != null && fieldValue != '') {
                        if (fieldValue instanceof Map<String, Object>) {
                            Map<String, Object> valueMap = (Map<String, Object>)fieldValue;
                            Object idValue = valueMap.get('Id');
                            if (idValue == null) {
                                idValue = valueMap.get('id');
                            }
                            if (idValue == null) {
                                idValue = valueMap.get('value');
                            }
                            if (idValue != null) {
                                fieldValue = String.valueOf(idValue);
                            } else {
                                System.debug('Warning: Could not extract ID from map for field: ' + fieldName);
                                continue;
                            }
                        }
                        String stringValue = String.valueOf(fieldValue);
                        if (String.isBlank(stringValue)) {
                            continue;
                        }
                        if (fieldName.endsWithIgnoreCase('Date') || fieldName == 'CloseDate') {
                            try {
                                newOpp.put(fieldName, Date.valueOf(stringValue));
                            } catch (Exception e) {
                                System.debug('Date conversion error for ' + fieldName + ': ' + e.getMessage());
                            }
                        } else {
                            newOpp.put(fieldName, stringValue);
                        }
                    }
                }
            }
            
            String accountName = originalOpp.Account.Name;
            String oppName = originalOpp.Name;
            String originalOppType = originalOpp.Type;
            String oppNameLower = oppName != null ? oppName : '';
            String finalOppName = '';
            
            if (originalOppType == 'Renewal' && !oppNameLower.startsWith('Renewal') ) {
                finalOppName = 'Renewal : ' + accountName + ' | ' + oppName;
            } else if (originalOppType != 'Renewal' && !oppNameLower.startsWith('Renewal') && !oppNameLower.startsWith(accountName)) {
                finalOppName = 'Renewal : '+ accountName + ' | ' + oppName;
            } else if(originalOppType != 'Renewal' && !oppNameLower.startsWith('Renewal') && oppNameLower.startsWith(accountName)){
                finalOppName = 'Renewal : ' + oppName;
            } else {
                finalOppName = oppName;
            }
            if (finalOppName.length() > 120) {
                finalOppName = finalOppName.substring(0, 120);
            }
            
            newOpp.Name = finalOppName;
            newOpp.Cloned_From__c =originalOpp.Id;             
            if (!fieldValues.containsKey('StageName') || fieldValues.get('StageName') == null) {
                newOpp.StageName = System.Label.Clone_Opportunity_Stage;
            }
            if (!fieldValues.containsKey('Type') || fieldValues.get('Type') == null) {
                newOpp.Type = System.Label.Clone_Opportunity_Type;
            }
            copyPredefinedFields(originalOpp, newOpp, predefinedFields, fieldValues);
            insert newOpp;
            system.debug('newOpp::'+newOpp);
            return newOpp.Id;
            
        } catch (DmlException ex) {
            // Handle DML exceptions (validation rules, required fields, etc.)
            String errorMessage = ex.getDmlMessage(0);
            NileException.logException(ex);
            throw new AuraHandledException(errorMessage);
            
        } 
    }
    /**
* #APEX METHOD NAME : copyPredefinedFields
* @description : This private helper method copies predefined field values from the source Opportunity to the target Opportunity,
*                excluding fields already set from popup values and account-related fields
* @param source The source Opportunity record to copy from
* @param target The target Opportunity record to copy to
* @param predefinedFields List of FieldDetail objects representing fields to copy
* @param popupFieldValues Map of field values already set from the popup to skip during copying
*/
    private static void copyPredefinedFields(
        Opportunity source, 
        Opportunity target, 
        List<FieldDetail> predefinedFields,
        Map<String, Object> popupFieldValues
    ) {
        try {
            for (FieldDetail field : predefinedFields) {
                String fieldPath = field.apiName;
                
                
                if (popupFieldValues.containsKey(fieldPath)) {
                    continue;
                }
                if (field.isAccountField || fieldPath.contains('.')) {
                    continue;
                }
                Object fieldValue = source.get(fieldPath);
                if (fieldValue != null) {
                    target.put(fieldPath, fieldValue);
                }
            } 
        }catch (Exception ex) {
            NileException.logException(ex);
            
        }
    }
    /**
* Wrapper class for field details
*/
    public class FieldDetail {
        @AuraEnabled public String label { get; set; }
        @AuraEnabled public String apiName { get; set; }
        @AuraEnabled public String type { get; set; }
        @AuraEnabled public String referenceObjectName { get; set; }
        @AuraEnabled public String refObjectLabel { get; set; }
        @AuraEnabled public Boolean required { get; set; }
        @AuraEnabled public Object value { get; set; }
        @AuraEnabled public String accountName { get; set; }
        @AuraEnabled public Boolean isAccountField { get; set; }
    } 
}