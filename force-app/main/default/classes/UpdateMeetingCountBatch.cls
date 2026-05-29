/**@@
#APEX CLASS NAME  : UpdateMeetingCountBatch
#DESCRIPTION      : This Apex class used to update meeting count on camapign.
@@**/
public class UpdateMeetingCountBatch implements Database.Batchable<sObject>, Database.Stateful {

    public Database.QueryLocator start(Database.BatchableContext bc) {
        return Database.getQueryLocator(
            'SELECT Id FROM Lead WHERE IsConverted = false'
        );
    }

    public void execute(Database.BatchableContext bc, List<Lead> scope) {

        Set<Id> leadIds = new Set<Id>();
        for (Lead l : scope) {
            leadIds.add(l.Id);
        }
        
        Set<Id> adrUserIds = new Set<Id>();
        for (User u : [
            SELECT Id
            FROM User
            WHERE Profile.Name = 'ADR'
            AND IsActive = true
        ]) {
            adrUserIds.add(u.Id);
        }

        if (adrUserIds.isEmpty()) return;

        Map<Id, Integer> leadEventCount = new Map<Id, Integer>();

        for (Event ev : [
            SELECT Id, WhoId
            FROM Event
            WHERE WhoId IN :leadIds
            AND Meeting_Type__c = 'Discovery / Intro Call'
            AND CreatedById IN :adrUserIds
        ]) {
            if (!leadEventCount.containsKey(ev.WhoId)) {
                leadEventCount.put(ev.WhoId, 0);
            }
            leadEventCount.put(ev.WhoId, leadEventCount.get(ev.WhoId) + 1);
        }

        List<Lead> leadsToUpdate = new List<Lead>();

        for (Lead l : scope) {
            Integer countVal = leadEventCount.containsKey(l.Id) ? leadEventCount.get(l.Id) : 0;
            l.Meeting_Count__c = countVal;
            leadsToUpdate.add(l);
        }

        if (!leadsToUpdate.isEmpty()) {
            update leadsToUpdate;
        }
    }

    public void finish(Database.BatchableContext bc) {
        System.debug('Meeting Count Batch Completed');
    }
}