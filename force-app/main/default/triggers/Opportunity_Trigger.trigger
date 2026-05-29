/**
 * @@
 * #APEX Trigger NAME   : Opportunity_Trigger
 * Test Class           : OpportunityTriggerTest
 * #DESCRIPTION         : Called OpportunityTriggerHandler's class method
 * Created by           : Kishan Kachhadiya
**/
trigger Opportunity_Trigger on Opportunity (after update,before update,after insert) {
    
   if (Trigger.isBefore && Trigger.isUpdate) {
        OpportunityTriggerHandler.handleBeforeUpdate(Trigger.new, Trigger.oldMap);
    }
   /* if (Trigger.isAfter && Trigger.isInsert) {
        OpportunityTriggerHandler.handleAfterInsert(Trigger.new);
    }*/
    if (Trigger.isAfter && Trigger.isInsert) {
        OpportunityTriggerHandler.addContactsToNewOpportunities(Trigger.new);
    }
}