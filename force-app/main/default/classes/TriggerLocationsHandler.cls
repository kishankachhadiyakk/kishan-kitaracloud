/**@@
#TRIGGER NAME          :    LocationsTrigger
#HANDLER CLASS NAME    :    TriggerLocationsHandler
#HELPER CLASS NAME     :    TriggerLocationsHelper
#DESCRIPTION           :    Do not allow User to update the Location, If Parent Account has Closed won Opportunity and Order Created.  
@@**/
public class TriggerLocationsHandler {
    private static Trigger_Settings__mdt setting;
    private static Set<String> disabledMethods = new Set<String>();

    // Load setting once
    private static void loadSetting() {
        if(setting == null){
            setting = [
                SELECT Is_Active__c, Disabled_Methods__c
                FROM Trigger_Settings__mdt
                WHERE DeveloperName = 'LocationsTrigger'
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
    
        /**
    * METHOD NAME     : beforeInsertHandler
    * DESCRIPTION     : Processes "before insert" events for Locations__c.
    * PARAMETERS      : 
    *   - newLocations (List<Locations__c>) : List of new Location records being updated.
    */    
    public static void beforeInsertHandler(List<Locations__c> newLocations) {
        loadSetting();
        if(setting == null || !setting.Is_Active__c) return; // whole trigger OFF
        if(!isDisabled('checkDuplicateFloors')) {
            TriggerLocationsHelper.checkDuplicateFloors(newLocations); 
        }
        
    } // END of Method - beforeInsertHandler
        /**
    * METHOD NAME     : beforeUpdateHandler
    * DESCRIPTION     : Processes "before update" events for Locations__c.
    * PARAMETERS      : 
    *   - newLocations (List<Locations__c>) : List of new Location records being updated.
    */     
    public static void beforeUpdateHandler(List<Locations__c> newLocations, Map<Id, Locations__c> oldLocationMap) {
        loadSetting();
        if(setting == null || !setting.Is_Active__c) return; // whole trigger OFF
        if(!isDisabled('validateLocationEdit')) {
            TriggerLocationsHelper.validateLocationEdit(newLocations, oldLocationMap);
        }
        if(!isDisabled('checkDuplicateFloors')) { 
            TriggerLocationsHelper.checkDuplicateFloors(newLocations); 
        }
               
    } // END of Method - beforeUpdateHandler
}// END of Class - Trigger_Locations_Handler