/**@@
#TRIGGER NAME          :    QuoteTrigger
#HANDLER CLASS NAME    :    QuoteTriggerHandler
#HELPER CLASS NAME     :    QuoteTriggerHelper
#DESCRIPTION           :    This Trigger Used to Create Child Quote line and Location Child Quote line.  
@@**/
trigger QuoteTrigger on SBQQ__Quote__c (before insert, before update, after insert, after update) {
    if (QuoteTriggerHelper.isTriggerRunning) {
        return; // Prevent recursive execution
    }

    try {
        QuoteTriggerHelper.isTriggerRunning = true;
        if (Trigger.isAfter){
            if (Trigger.isUpdate) {
                QuoteTriggerHandler.afterUpdateHandler(Trigger.new); 
            }
        }
        

    } finally {
        QuoteTriggerHelper.isTriggerRunning = false; // Reset after execution
    }
    
}