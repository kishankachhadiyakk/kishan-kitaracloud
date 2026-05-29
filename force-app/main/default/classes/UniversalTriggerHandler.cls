/**@@
#APEX CLASS NAME  : UniversalTriggerHandler
#DESCRIPTION      : This Apex class used to Handle SObjectChangeLogger
@@**/
public class UniversalTriggerHandler {
    
    public static void handle(
        Boolean isBefore,
        Boolean isAfter,
        Boolean isInsert,
        Boolean isUpdate,
        Boolean isDelete,
        Boolean isUndelete,
        List<SObject> newList,
        List<SObject> oldList,
        Map<Id, SObject> newMap,
        Map<Id, SObject> oldMap
    ) {
        if (isBefore && isUpdate && newList != null && oldList != null) {
            // Capture the old values before the update
            SObjectChangeLogger.captureOldValues(oldList);
        }

        if (isAfter && isUpdate && newList != null && oldList != null) {
            // Log the changes after the update
            SObjectChangeLogger.logChanges(newList);
        }
    }
}