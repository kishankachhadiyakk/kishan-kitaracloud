/**
 * Auto Generated and Deployed by the Declarative Lookup Rollup Summaries Tool package (dlrs)
 **/
trigger dlrs_SBQQ_QuoteTrigger on SBQQ__Quote__c
    (before delete, before insert, before update, after delete, after insert, after undelete, after update)
{
    if (Test.isRunningTest()) {
        return;
    }
     List<Trigger_Settings__mdt> settings = [
        SELECT Is_Active__c
        FROM Trigger_Settings__mdt
        WHERE DeveloperName = 'dlrs_Opportunity_Trigger'
        LIMIT 1
    ];
     if(!settings.isEmpty() && settings[0].Is_Active__c) {
    dlrs.RollupService.triggerHandler(SBQQ__Quote__c.SObjectType);
     }
}