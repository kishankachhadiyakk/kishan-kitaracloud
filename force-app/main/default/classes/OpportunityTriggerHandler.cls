/** 
 * @@
 * #APEX CLASS NAME     : OpportunityTriggerHandler
 * Test Class			: OpportunityTriggerTest
 * #DESCRIPTION         : Called OpportunityUtil's class method
 * Created by           : Kishan Kachhadiya
**/ 
public class OpportunityTriggerHandler {
    
    private static Trigger_Settings__mdt setting;
    private static Set<String> disabledMethods = new Set<String>();

    // Load setting once
    private static void loadSetting() {
        if(setting == null){
            setting = [
                SELECT Is_Active__c, Disabled_Methods__c
                FROM Trigger_Settings__mdt
                WHERE DeveloperName = 'Opportunity_Trigger'
                LIMIT 1
            ];

            
            if(setting != null && String.isNotBlank(setting.Disabled_Methods__c)) {
                // Split by newline or semicolon
                for(String methodName : setting.Disabled_Methods__c.split('[;\\n]+')) {
                    if(!String.isBlank(methodName)) {
                        disabledMethods.add(methodName.trim().toLowerCase());
                    }
                }
            }
        }
    }

    private static Boolean isDisabled(String methodName) {
        return disabledMethods.contains(methodName.toLowerCase());
    }
    
    public static void handleBeforeUpdate(List<Opportunity> newList, Map<Id, Opportunity> oldMap) {
        loadSetting();
        if(setting == null || !setting.Is_Active__c) return; // whole trigger OFF
        if(!isDisabled('validateKeyFieldsOnStageChange')) {
            OpportunityUtil.validateKeyFieldsOnStageChange(newList, oldMap);
        }
    }
     /*public static void handleAfterInsert(List<Opportunity> newList) {
         loadSetting();
         if(setting == null || !setting.Is_Active__c) return; // whole trigger OFF
         if(!isDisabled('sendPOCRequestEmailsforOppOwner')) {
             //OpportunityValidationHelper.sendPOCRequestEmailsforOppOwner(newList);
         }
    }*/
    public static void addContactsToNewOpportunities(List<Opportunity> newList){
        OpportunityUtil.createContactRole(newList);
    }
}