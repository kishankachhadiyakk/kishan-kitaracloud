/**
* @description Controller class for Location Manager LWC
* @author : Kitaracloud Techlabs
* @date August-8-2025
*/
public with sharing class LocationCreateandUpdateController {
    
    /**
* @description Validates duplicate location based on business rules
* @param validationRequest ValidationRequest object containing location data
* @return ValidationResponse indicating if duplicates exist
*/
    @AuraEnabled
    public static ValidationResponse validateDuplicateLocation(String validationRequest) {
        try {
            ValidationRequest requestObj = (ValidationRequest) JSON.deserialize(
                validationRequest,
                ValidationRequest.class
            );
            System.debug('requestObj: ' + requestObj);
            ValidationResponse response = new ValidationResponse();
            
            
            if (String.isBlank(requestObj.locationName) || String.isBlank(requestObj.accountId)) {
                return response;
            }
            
            ValidationResponse duplicateValidation = validateDuplicateLocationName(requestObj.accountId, requestObj.locationName, requestObj.floorNumbers, requestObj.recordId);
            if (duplicateValidation.hasError) {
                return duplicateValidation;
            }
            
            // Get Account Name for error messages
            Account acc = [SELECT Name FROM Account WHERE Id = :requestObj.accountId LIMIT 1];
            String accountName = acc.Name;
            
            // Clean and normalize floor input
            String floorInput = requestObj.floorNumbers;
            if (String.isBlank(floorInput)) {
                return response; // no validation needed for blank input
            }
            
            // Check if current record has "ALL" value
            Boolean isCurrentRecordAll = floorInput.trim().toLowerCase() == 'all';
            
            Set<String> newFloors = new Set<String>();
            if (!isCurrentRecordAll) {
                for (String floor : floorInput.split(',')) {
                    if (!String.isBlank(floor)) {
                        newFloors.add(floor.trim());
                    }
                }
            }
            
            // Query for possible duplicates
            List<Locations__c> potentialDuplicates = [
                SELECT Id, Name, Floor__c, Address__Street__s, Address__StateCode__s, Account__c
                FROM Locations__c
                WHERE Account__c = :requestObj.accountId
                AND Address__Street__s = :requestObj.addressStreet
                AND Address__StateCode__s = :requestObj.addressState
                AND Id != :requestObj.recordId
            ];
            system.debug(potentialDuplicates+'potentialDuplicates===');
            
            // NEW VALIDATION LOGIC: Check for ALL vs specific floors conflict
            for (Locations__c loc : potentialDuplicates) {
                if (String.isBlank(loc.Floor__c)) {
                    continue;
                }
                
                Boolean isExistingRecordAll = loc.Floor__c.trim().toLowerCase() == 'all';
                
                // Case 1: Current record is "ALL" and existing record has specific floors
                if (isCurrentRecordAll && !isExistingRecordAll) {
                    response.hasError = true;
                    response.errorMessage = 'Cannot set floor to "ALL" because specific floors already exist for ' + 
                        accountName + ' at this address in location "' + loc.Name + '".';
                    response.duplicateRecordId = loc.Id;
                    response.duplicateRecordName = loc.Name;
                    return response;
                }
                
                // Case 2: Current record has specific floors and existing record is "ALL"
                if (!isCurrentRecordAll && isExistingRecordAll) {
                    response.hasError = true;
                    response.errorMessage = 'Cannot add specific floors because "ALL" floors already exist for ' + 
                        accountName + ' at this address in location "' + loc.Name + '".';
                    response.duplicateRecordId = loc.Id;
                    response.duplicateRecordName = loc.Name;
                    return response;
                }
                
                // Case 3: Both are "ALL"
                if (isCurrentRecordAll && isExistingRecordAll) {
                    response.hasError = true;
                    response.errorMessage = 'Floor "ALL" already exists for ' + 
                        accountName + ' at this address in location "' + loc.Name + '".';
                    response.duplicateRecordId = loc.Id;
                    response.duplicateRecordName = loc.Name;
                    return response;
                }
            }
            
            // EXISTING VALIDATION LOGIC: Check for specific floor duplicates
            if (!isCurrentRecordAll) {
                for (Locations__c loc : potentialDuplicates) {
                    if (String.isBlank(loc.Floor__c) || loc.Floor__c.toLowerCase() == 'all') {
                        continue;
                    }
                    
                    Set<String> existingFloors = new Set<String>();
                    for (String floor : loc.Floor__c.split(',')) {
                        if (!String.isBlank(floor)) {
                            existingFloors.add(floor.trim());
                        }
                    }
                    
                    for (String floor : newFloors) {
                        if (existingFloors.contains(floor)) {
                            response.hasError = true;
                            response.errorMessage = 'Duplicate floor "' + floor + 
                                '" already exists for ' + accountName + ' with same Street and State.';
                            response.duplicateRecordId = loc.Id;
                            response.duplicateRecordName = loc.Name;
                            return response;
                        }
                    }
                }
            }   
            return response;
        } catch (Exception ex) {
            NileException.logException(ex);
            System.debug('Error in validateDuplicateLocation: ' + ex.getMessage());
            ValidationResponse response = new ValidationResponse();
            response.hasError = true;
            response.errorMessage = 'An error occurred during validation. Please try again.';
            return response;
        }
    }
    
    
    /**
* @description Validates if location can be edited based on closed won opportunities
* @param locationId Id of the location being edited
* @return ValidationResponse indicating if edit is allowed
*/
    @AuraEnabled
    public static ValidationResponse validateLocationEdit(String locationId) {
        try {
        ValidationResponse response = new ValidationResponse();
            // Check if current user is System Administrator
            String currentUserProfileName = [SELECT Name FROM Profile WHERE Id = :UserInfo.getProfileId()].Name;
            if (currentUserProfileName == 'System Administrator') {
                return response;
            }
            
            // Get location details
            Locations__c location = [SELECT Id, Account__c FROM Locations__c WHERE Id = :locationId LIMIT 1];
            
            // Check for associated quote lines with closed won opportunities and orders
            String closedWonStage = 'Closed Won'; // Replace with your constant if available
            
            List<SBQQ__QuoteLine__c> associatedQuoteLines = [
                SELECT Id, 
                SBQQ__Quote__r.SBQQ__Opportunity2__r.AccountId, 
                SBQQ__Quote__r.SBQQ__Opportunity2__r.StageName,
                SBQQ__Quote__r.SBQQ__Opportunity2__r.SBQQ__Ordered__c,
                Locations__c
                FROM SBQQ__QuoteLine__c
                WHERE Locations__c = :locationId
                AND SBQQ__Quote__r.SBQQ__Opportunity2__r.StageName = :closedWonStage
                AND SBQQ__Quote__r.SBQQ__Opportunity2__r.SBQQ__Ordered__c = true
                LIMIT 1
            ];
            system.debug(associatedQuoteLines+'associatedQuoteLines');
            if (!associatedQuoteLines.isEmpty()) {
                response.hasError = true;
                response.errorMessage = 'Location cannot be modified as it is associated with a Closed Won Opportunity and generated order.';
            }
        return response;
            } catch (Exception ex) {
                NileException.logException(ex);
            System.debug('Error in validateLocationEdit: ' + ex.getMessage());
                ValidationResponse response = new ValidationResponse();
            response.hasError = true;
            response.errorMessage = 'An error occurred during validation. Please try again.';
                 return response;
        }
    }
    
    /**
* @description Saves location record (create or update)
* @param locationRecord Locations__c record to save
* @return SaveResponse indicating success/failure
*/
    @AuraEnabled
    public static SaveResponse saveLocationRecord(Locations__c locationRecord) {
        try {
        system.debug(locationRecord+'======locationRecord'); 
        SaveResponse response = new SaveResponse();
        
        
            // Perform final validation before save
            if (locationRecord.Id != null) {
                // Edit mode - validate edit permissions
                ValidationResponse editValidation = validateLocationEdit(locationRecord.Id);
                if (editValidation.hasError) {
                    response.errorMessage = editValidation.errorMessage;
                    return response;
                }
            }
            
            if (!String.isBlank(locationRecord.Address__CountryCode__s)) {
                String inputValue = locationRecord.Address__CountryCode__s;
                
                // If the value is not a 2-letter country code, try to map it from custom metadata
                if (inputValue.length() != 2) {
                    List<Country_Mapping__mdt> countryRecordList = [
                        SELECT DeveloperName, Correct_Abbreviation__c 
                        FROM Country_Mapping__mdt 
                        WHERE Input__c = :inputValue 
                        LIMIT 1
                    ];
                    
                    if (!countryRecordList.isEmpty()) {
                        locationRecord.Address__CountryCode__s = countryRecordList[0].Correct_Abbreviation__c;
                    } else {
                        response.errorMessage = 'Invalid country name provided: ' + inputValue;
                        return response;
                    }
                }
            }
            
            
            // Perform duplicate validation
            ValidationRequest validationReq = new ValidationRequest();
            validationReq.locationName = locationRecord.Name;
            validationReq.accountId = locationRecord.Account__c;
            validationReq.floorNumbers = locationRecord.Floor__c;
            validationReq.addressStreet = locationRecord.Address__Street__s;
            validationReq.addressState = locationRecord.Address__StateCode__s;
            validationReq.addressCountry = locationRecord.Address__CountryCode__s;
            validationReq.recordId = locationRecord.Id;
            String valreq = JSON.serialize(validationReq);
            ValidationResponse duplicateValidation = validateDuplicateLocation(valreq);
            if (duplicateValidation.hasError) {
                response.errorMessage = duplicateValidation.errorMessage;
                return response;
            }
            
            // Save the record
            upsert locationRecord;
            
            response.success = true;
            response.recordId = locationRecord.Id;
            
        
        
        return response;
            
         } catch (DmlException ex) {
             NileException.logException(ex);
             SaveResponse response = new SaveResponse();
            response.errorMessage = 'Failed to save location: ' + ex.getDmlMessage(0);
             return response;
        } catch (Exception ex) { NileException.logException(ex); SaveResponse response = new SaveResponse(); response.errorMessage = 'An unexpected error occurred while saving the location.'; return response;
        }
    }
    
    /**
* @description Gets location record for edit mode
* @param locationId Id of the location to retrieve
* @return Locations__c record
*/
    @AuraEnabled
    public static Locations__c getLocationRecord(String locationId) {
        try {
            return [
                SELECT Id, Name, Account__c, Account__r.Name, Building_Type__c, Sq_ft_per_Floor__c,
                Number_of_Floors__c, Number_of_Closets_per_floor__c, 
                Wired_ports_per_floor__c, Address__c,
                Address__CountryCode__s, Address__Street__s, 
                Address__City__s, Address__StateCode__s, 
                Address__PostalCode__s, Floor__c, Country__c, 
                Number_of_Users_per_Floor__c, Additional_information__c
                FROM Locations__c 
                WHERE Id = :locationId 
                LIMIT 1
            ];
        } catch (Exception ex) {
            NileException.logException(ex);
            throw new AuraHandledException('Failed to retrieve location record: ' + ex.getMessage());
        }
    }
    
    @AuraEnabled(cacheable=true)
    public static List<Map<String, String>> getPicklistValues(String fieldName) {
        
        try {
            List<Map<String, String>> picklistOptions = new List<Map<String, String>>();
            Schema.SObjectType objType = Schema.getGlobalDescribe().get('Locations__c');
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
    
    @AuraEnabled(cacheable=true)
    public static Account getAccountRecord(String accId) {
        try{
            Account acc = [SELECT Id, Name, BillingCountry FROM Account WHERE Id = :accId LIMIT 1];
            return acc;
        } catch (Exception e) {
            NileException.logException(e);
            return null;
        }
    }
    
    @AuraEnabled
    public static ValidationResponse validateDuplicateLocationName(Id accountId, String locationName, String floor, String recordId) {
        try{
        ValidationResponse response = new ValidationResponse();
        response.hasError = false;
        
        if (String.isBlank(floor) || String.isBlank(locationName) || accountId == null) {
            return response;
        }
        
        // Query existing locations with same Account and Location Name
        List<Locations__c> existingLocations = [
            SELECT Id, Name, Floor__c, Account__c
            FROM Locations__c
            WHERE Account__c = :accountId
            AND Name = :locationName AND Id !=: recordId
        ];
        
        // Prepare input floors
        Set<String> inputFloors = new Set<String>();
        if (floor.trim().toUpperCase() == 'ALL') {
            inputFloors.add('ALL');
        } else {
            for (String f : floor.split(',')) {
                inputFloors.add(f.trim());
            }
        }
        
        for (Locations__c loc : existingLocations) {
            if (String.isBlank(loc.Floor__c)) continue;
            
            Set<String> existingFloors = new Set<String>();
            if (loc.Floor__c.trim().toUpperCase() == 'ALL') {
                existingFloors.add('ALL');
            } else {
                for (String f : loc.Floor__c.split(',')) {
                    existingFloors.add(f.trim());
                }
            }
            
            // Check for floor overlap
            boolean isDuplicateFloor = existingFloors.contains('ALL') || inputFloors.contains('ALL');
            
            if (isDuplicateFloor) {
                response.hasError = true;
                response.errorMessage = 'Floor "' + String.join(new List<String>(existingFloors), ', ') +
                    '" already exists for this account with Location Name "' + loc.Name + '".';
                response.duplicateRecordId = loc.Id;
                response.duplicateRecordName = loc.Name;
                return response;
            }
            
            
            boolean isDuplicateFloor2 = hasIntersection(existingFloors, inputFloors);
            
            if (isDuplicateFloor2) {
                response.hasError = true;
                response.errorMessage = 'Duplicate floor "' + matchingFloor(existingFloors,inputFloors ) + 
                    '" already exists for this account with Location Name "' + locationName + '".';
                response.duplicateRecordId = loc.Id;
                response.duplicateRecordName = loc.Name;
                return response;
            }
        }
        return response;
        } catch (Exception e) {
            NileException.logException(e);
            ValidationResponse response = new ValidationResponse();
            response.errorMessage =  e.getMessage();
            return response;
        }
    }
    
    private static Boolean hasIntersection(Set<String> set1, Set<String> set2) {
        Set<String> tempSet = set1.clone();
        tempSet.retainAll(set2);
        return !tempSet.isEmpty();
    }
    
    private static String matchingFloor(Set<String> set1, Set<String> set2) {
        Set<String> tempSet = set1.clone();
        tempSet.retainAll(set2);
        return String.join(new List<String>(tempSet), ',');
    }
    
    @AuraEnabled(cacheable=true)
    public static Boolean isAddressReadOnly() {
        try{
            Location_UI_Settings__mdt settings = [
                SELECT ReadOnlyAddress__c FROM Location_UI_Settings__mdt WHERE DeveloperName = 'Location_Settings' LIMIT 1];
            return settings.ReadOnlyAddress__c;
        } catch (Exception e) { NileException.logException(e); return null;
        }
    }
    
     @AuraEnabled(cacheable=true)
    public static List<Map<String, String>> retriveUnitedStatesStateList() {
        try{
            List<Map<String, String>> picklistOptions = new List<Map<String, String>>();
            
            List<State_Map__mdt> stateList = [SELECT Correct_Abbreviation__c FROM State_Map__mdt];
            if(!stateList.isEmpty()){
                for(State_Map__mdt s: stateList){
                    Map<String, String> option = new Map<String, String>();
                    option.put('label', s.Correct_Abbreviation__c);
                    option.put('value', s.Correct_Abbreviation__c);
                    picklistOptions.add(option);
                }
            }
            return picklistOptions;
        } catch (Exception e) { NileException.logException(e); return null;
        }
    }
    
     /**
     * Method 2: Get help text for multiple fields at once
     * @param objectApiName - API name of the object
     * @param fieldApiNames - List of field API names
     * @return Map<String, String> - Map of field API name to help text
     */
    @AuraEnabled(cacheable=true)
    public static Map<String, String> getMultipleFieldHelpTexts(String objectApiName, List<String> fieldApiNames) {
        Map<String, String> helpTextMap = new Map<String, String>();
        
        try {
            // Get the object type
            Schema.SObjectType objectType = Schema.getGlobalDescribe().get(objectApiName);
            
            if (objectType == null) {
                return helpTextMap;
            }
            
            // Get field describe
            Schema.DescribeSObjectResult objectDescribe = objectType.getDescribe();
            Map<String, Schema.SObjectField> fieldMap = objectDescribe.fields.getMap();
            system.debug('fieldMap-=-=-='+fieldMap);
            // Loop through requested fields
            for (String fieldApiName : fieldApiNames) {
                Schema.SObjectField field = fieldMap.get(fieldApiName);
                if (field != null) {
                    Schema.DescribeFieldResult fieldDescribe = field.getDescribe();
                    system.debug('fieldDescribe-=-=-='+fieldDescribe);
                    String helpText = fieldDescribe.getInlineHelpText();
                    helpTextMap.put(fieldApiName, helpText != null ? helpText : '');
                }
            }
            
        } catch (Exception e) { NileException.logException(e); return null;
        }
        return helpTextMap;
    }
    
    /**
* @description Wrapper class for validation requests
*/
    public class ValidationRequest {
        @AuraEnabled public String locationName;
        @AuraEnabled public String accountId;
        @AuraEnabled public String floorNumbers;
        @AuraEnabled public String addressStreet;
        @AuraEnabled public String addressState;
        @AuraEnabled public String addressCountry;
        @AuraEnabled public String recordId;
    }
    
    /**
* @description Wrapper class for validation responses
*/
    public class ValidationResponse {
        @AuraEnabled public Boolean hasError;
        @AuraEnabled public String errorMessage;
        @AuraEnabled public String duplicateRecordId;
        @AuraEnabled public String duplicateRecordName;
        
        public ValidationResponse() {
            this.hasError = false;
            this.errorMessage = '';
            this.duplicateRecordId = '';
            this.duplicateRecordName = '';
        }
    }
    
    /**
* @description Wrapper class for save responses
*/
    public class SaveResponse {
        @AuraEnabled public Boolean success;
        @AuraEnabled public String errorMessage;
        @AuraEnabled public String recordId;
        
        public SaveResponse() {
            this.success = false;
            this.errorMessage = '';
            this.recordId = '';
        }
    }
}