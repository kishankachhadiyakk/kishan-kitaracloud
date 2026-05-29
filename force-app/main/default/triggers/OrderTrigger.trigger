/**@@
#APEX CLASS NAME  : OrderTrigger
#DESCRIPTION      : This Apex trigger used after order update.
Created By        : Kishan Kachhadiya.
@@**/
trigger OrderTrigger on Order (after update) {
    if (Trigger.isAfter){
        if(Trigger.isUpdate) {
            OrderTriggerHandler.afterUpdateHandler(Trigger.new, Trigger.oldMap);
        }
    }
}