trigger AccountTrigger on Account (after update) {
    if (Trigger.isAfter){
        if(Trigger.isUpdate) {
            AccountTriggerHandler.afterUpdateHandler(Trigger.new, Trigger.oldMap);
        }
    }
}