trigger AccountHistoryTrigger on Account (before update, after update) {
    UniversalTriggerHandler.handle(
        Trigger.isBefore, Trigger.isAfter, Trigger.isInsert, Trigger.isUpdate,
        Trigger.isDelete, Trigger.isUndelete, Trigger.new, Trigger.old,
        Trigger.newMap, Trigger.oldMap);
}