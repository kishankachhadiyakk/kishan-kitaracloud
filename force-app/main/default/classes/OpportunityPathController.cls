/**
 * @@
 * #APEX CLASS NAME       : OpportunityPathController
 * #DESCRIPTION           : Controller class for Opportunity Path actions,
 *                          stage validation, key field checks, and updates
 *                          used by LWC/Aura components.
 * #Created By            : Rahul Gelani.
 * #Created Date          :
 * @@
 */
public with sharing class OpportunityPathController {
    
    @AuraEnabled(cacheable=true)
    public static List<String> getOpportunityStages() {
            // Use utility method or keep existing logic
            return OpportunityUtil.getOrderedStages();
    }
    
    @AuraEnabled
    public static void updateStage(String opportunityId, String newStage, String lossReason, String lossReasonMoreDetails) {
        try {
            Opportunity opp = [SELECT Id, StageName,Account.Bypass_Quote_Approve__c,Type FROM Opportunity WHERE Id = :opportunityId LIMIT 1];
            String currentProfile = OpportunityUtil.getCurrentUserProfile();
            
            if (currentProfile == 'ADR') {
            AuraHandledException e = new AuraHandledException('You do not have permission to update the Opportunity Stage.');
            e.setMessage('You do not have permission to update the Opportunity Stage.');
            throw e;
        } 
            
            // Validate stage change before update
            OpportunityUtil.StageChangeValidation validation = OpportunityUtil.validateStageChange(
                opp.StageName, newStage, opp.Type, currentProfile
            );
            
            if (!validation.canChange) {
                throw new AuraHandledException(validation.errorMessage);
            }
            
            // If key field validation is required, check before updating
            if (validation.requiresKeyFieldValidation && Label.Turn_off_Key_field_Validation == 'False') {
                OpportunityUtil.ValidationResult keyFieldValidation = OpportunityUtil.validateKeyFields(opp.StageName, opportunityId);
                if (!keyFieldValidation.isValid) {
                    throw new AuraHandledException(keyFieldValidation.errorMessage);
                }
            }
            
            // Update the opportunity
            if (newStage == 'Closed Won' && opp.Type != 'POC' && opp.Type != 'Downgrade' && !opp.Account.Bypass_Quote_Approve__c) {
                    Opportunity oppWithQuote = [
                        SELECT Id, SBQQ__PrimaryQuote__c, SBQQ__PrimaryQuote__r.SBQQ__Status__c
                        FROM Opportunity
                        WHERE Id = :opportunityId
                        LIMIT 1
                    ];
                    
                if (oppWithQuote.SBQQ__PrimaryQuote__c == null || 
                    oppWithQuote.SBQQ__PrimaryQuote__r == null || 
                    oppWithQuote.SBQQ__PrimaryQuote__r.SBQQ__Status__c != 'Approved') {
                        
                        AuraHandledException e = new AuraHandledException('Primary Quote must be approved before closing the opportunity.');
                        e.setMessage('Primary Quote must be approved before closing the opportunity.');
                        throw e;
                    }
            }
            opp.StageName = newStage;
            if (newStage == 'Closed Lost') {
                opp.Loss_Reason__c = lossReason;
                if (String.isNotBlank(lossReasonMoreDetails)) {
                    opp.Loss_Reason_More_Details__c = lossReasonMoreDetails;
                }
            } else {
                // Clear loss reason fields when not Closed Lost
                opp.Loss_Reason__c = null;
                opp.Loss_Reason_More_Details__c = null;
            }
            update opp;
        } catch (Exception ex) {
            NileException.logException(ex);
            throw new AuraHandledException(ex.getMessage());
        }
    }
    
    @AuraEnabled
    public static List<Contact> searchContacts(String searchTerm) {
            if (String.isBlank(searchTerm)) {
                // Return 5 recent contacts
                return [SELECT Id, Name, Email FROM Contact ORDER BY LastModifiedDate DESC LIMIT 5];
            }
            String searchKey = '%' + searchTerm + '%';
            List<Contact> contacts = [
                SELECT Id, Name, Email, Phone, Account.Name 
                FROM Contact 
                WHERE (Name LIKE :searchKey OR Email LIKE :searchKey)
                AND IsDeleted = false
                ORDER BY Name ASC 
                LIMIT 10
            ];
            return contacts;
    }
    
    @AuraEnabled
    public static void updateRequiredFields(String opportunityId, Decimal potentialACV, String welcomeEmailContactId) {
        try {
            // Get the opportunity with its account
            Opportunity opp = [
                SELECT Id, AccountId, Account.Potential_ACV_Of_Account__c, Welcome_Email_Contact__c 
                FROM Opportunity 
                WHERE Id = :opportunityId 
                LIMIT 1
            ];
            
            List<SObject> recordsToUpdate = new List<SObject>();
            
            // Update Account Potential ACV if provided and currently null
            if (potentialACV != null && opp.Account.Potential_ACV_Of_Account__c == null) {
                Account acc = new Account(
                    Id = opp.AccountId,
                    Potential_ACV_Of_Account__c = potentialACV
                );
                recordsToUpdate.add(acc);
            }
            
            // Update Opportunity Welcome Email Contact if provided and currently null
            if (String.isNotBlank(welcomeEmailContactId) && opp.Welcome_Email_Contact__c == null) {
                Opportunity oppUpdate = new Opportunity(
                    Id = opportunityId,
                    Welcome_Email_Contact__c = welcomeEmailContactId
                );
                recordsToUpdate.add(oppUpdate);
            }
            
            if (!recordsToUpdate.isEmpty()) {
                update recordsToUpdate;
            }
            
        } catch (Exception ex) {
            NileException.logException(ex);
        }
    }
    
    @AuraEnabled
    public static Map<String, Object> getStageGuidanceAndKeyFields(String stageName, String opportunityId) {
            return OpportunityUtil.getStageGuidanceAndKeyFields(stageName, opportunityId);
    }
    
    @AuraEnabled(cacheable=true)
    public static String getUserProfileName() {
            return OpportunityUtil.getCurrentUserProfile();
    }
    
    @AuraEnabled(cacheable=true)
    public static String getOpportunityType(Id opportunityId) {
            Opportunity opp = [SELECT Type FROM Opportunity WHERE Id = :opportunityId LIMIT 1];
            return opp.Type;
    }
    
    @AuraEnabled
    public static void updateAccountField(Id accountId, Decimal potentialACV) {
        try {
            system.debug('potentialACV@@' + potentialACV);
            if (String.isNotBlank(accountId)) {
                Account acc = [SELECT Id, Potential_ACV_Of_Account__c FROM Account WHERE Id = :accountId LIMIT 1];
                acc.Potential_ACV_Of_Account__c = potentialACV;
                update acc;
            }
        } catch (Exception ex) {
            NileException.logException(ex);
        }
    }
    
    @AuraEnabled(cacheable=true)
    public static List<KeyFieldRequirement__mdt> getKeyFieldRequirements() {
            return [SELECT Type__C FROM KeyFieldRequirement__mdt];
    }
    
    @AuraEnabled(cacheable=true)
    public static List<ProfileExemption__mdt> getProfileExemptions() {
            return [SELECT Profile_Name__c,Profile_for_Skip_Stage__c FROM ProfileExemption__mdt];
    }
    
    // Additional helper methods for LWC if needed
    @AuraEnabled
    public static OpportunityUtil.ValidationResult validateStageChange(String fromStage, String toStage, String opportunityType, String userProfile) {
            OpportunityUtil.StageChangeValidation validation = OpportunityUtil.validateStageChange(fromStage, toStage, opportunityType, userProfile);
            return new OpportunityUtil.ValidationResult(validation.canChange, validation.errorMessage, new List<String>());
    } 
    
    @AuraEnabled
    public static OpportunityUtil.ValidationResult validateKeyFields(String stageName, Id opportunityId) {
            return OpportunityUtil.validateKeyFields(stageName, opportunityId);
    }
}