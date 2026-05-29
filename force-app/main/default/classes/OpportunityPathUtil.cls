/**
 * @@
 * #APEX CLASS NAME       : OpportunityPathUtil
 * #DESCRIPTION           : Utility class for Opportunity Path management, Handles stage ordering, stage transition validation, key field validation, profile-based exemptions,
 *                          and stage guidance retrieval using Custom Metadata. Used by controllers, LWCs, and triggers.
 * #Created By            : Rahul Gelani. 
 * #Created Date          :
 * @@
 */
public with sharing class OpportunityPathUtil {
    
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
                
                if (value == null || (value instanceof String && String.isBlank((String) value))) {
                    missingFields.add(field);
                }
            } catch (Exception e) {
                System.debug('Error checking field ' + field + ': ' + e.getMessage());
                missingFields.add(field + ' (unavailable)');
            }
        }
        
        Boolean isValid = missingFields.isEmpty();
        String errorMessage = isValid ? null : 'Please complete the key fields before moving to next stage!';
        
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
                Map<String, Object> fieldData = buildFieldMetadata(apiName, selectFields);
                fieldMetadata.put(apiName, fieldData);
            }
            
            // Run SOQL
            String soql = 'SELECT ' + String.join(selectFields, ',') + ' FROM Opportunity WHERE Id = :opportunityId LIMIT 1';
            Opportunity opp = Database.query(soql);
            
            // Populate values
            List<Map<String, Object>> keyFields = new List<Map<String, Object>>();
            List<String> missingFields = new List<String>();
            
            for (String apiName : fieldApiNames) {
                Map<String, Object> fieldData = fieldMetadata.get(apiName);
                populateFieldValue(fieldData, opp, apiName);
                keyFields.add(fieldData);
                
                // Check if field is missing
                Object value = fieldData.get('fieldValue');
                if (value == null || (value instanceof String && String.isBlank((String) value))) {
                    missingFields.add((String) fieldData.get('fieldLabel'));
                }
            }
            
            result.put('keyFields', keyFields);
            result.put('missingFields', missingFields);
            
        } catch (Exception ex) {
            System.debug('Error in getStageGuidanceAndKeyFields: ' + ex.getMessage());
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
                if (stageValidation.requiresKeyFieldValidation) {
                    ValidationResult keyFieldValidation = validateKeyFields(fromStage, opp.Id);
                    if (!keyFieldValidation.isValid) {
                        opp.addError(keyFieldValidation.errorMessage);
                    }
                }
            }
            
        } catch (Exception ex) {
            System.debug('Error in validateKeyFieldsOnStageChange: ' + ex.getMessage());
            throw ex;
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
}