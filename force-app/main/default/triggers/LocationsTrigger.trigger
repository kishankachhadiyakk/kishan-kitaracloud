/**@@
#TRIGGER NAME          :    LocationsTrigger
#HANDLER CLASS NAME    :    TriggerLocationsHandler
#HELPER CLASS NAME     :    TriggerLocationsHelper
#DESCRIPTION           :    Do not allow User to update the Location, If Parent Account has Closed won Opportunity and Order Created.  
@@**/
trigger LocationsTrigger on Locations__c (before update, before insert) {
     /**@@
        #DESCRIPTION   : before update Hanlder
        #Paramaters    : trigger.new
    @@**/
    if (Trigger.isBefore){
        if (Trigger.isInsert) {
            TriggerLocationsHandler.beforeInsertHandler(Trigger.new);
        }
        if(Trigger.isUpdate) {
            TriggerLocationsHandler.beforeUpdateHandler(Trigger.new, Trigger.oldMap);
        }
    }
} // END OF Trigger LocationsTrigger