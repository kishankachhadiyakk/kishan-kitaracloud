global class UpdateCalculatedACVBatch implements Database.Batchable<SObject>, Database.Stateful {

    global Database.QueryLocator start(Database.BatchableContext bc) {

        String query = 'SELECT Id, Booking_ACV__c, Calculated_ACV__c, StageName ' +
                       'FROM Opportunity ' +
                       'WHERE StageName NOT IN (\'Closed Won\', \'Closed Lost\') ' +
                       'AND Booking_ACV__c != NULL';

        return Database.getQueryLocator(query);
    }

    global void execute(Database.BatchableContext bc, List<Opportunity> scope) {

        List<Opportunity> oppsToUpdate = new List<Opportunity>();

        for (Opportunity opp : scope) {
            if (opp.Booking_ACV__c != opp.Calculated_ACV__c) {
                opp.Calculated_ACV__c = opp.Booking_ACV__c;
                oppsToUpdate.add(opp);
            }
        }

        if (!oppsToUpdate.isEmpty()) {
            update oppsToUpdate;
        }
    }

    global void finish(Database.BatchableContext bc) {
        System.debug('UpdateCalculatedACVBatch completed successfully.');
    }
}