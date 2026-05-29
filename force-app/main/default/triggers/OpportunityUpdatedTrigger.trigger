trigger OpportunityUpdatedTrigger on Opportunity (after update) {
    List<Trigger_Settings__mdt> settings = [
        SELECT Is_Active__c
        FROM Trigger_Settings__mdt
        WHERE DeveloperName = 'OpportunityUpdatedTrigger'
        LIMIT 1
    ];
    
    if(!System.isBatch() && !settings.isEmpty() && settings[0].Is_Active__c){
        JCFS.API.pushUpdatesToJira();   
    }
}