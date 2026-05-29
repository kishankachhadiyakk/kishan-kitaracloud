global class OpportunityPOC90DaysEmailScheduler implements Schedulable {
    private Id oppId; // variable to store from caller

    public OpportunityPOC90DaysEmailScheduler(Id oppId) {
        this.oppId = oppId;
    }

    global void execute(SchedulableContext sc) {
        // Query opportunities dynamically
        List<Opportunity> opps = [SELECT Id, Name FROM Opportunity WHERE Id = :oppId];
        OpportunityUtil.sendPOCRequestEmails(opps);
    }
}