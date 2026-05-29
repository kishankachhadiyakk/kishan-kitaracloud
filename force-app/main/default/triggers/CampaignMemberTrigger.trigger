trigger CampaignMemberTrigger on CampaignMember (after insert, after delete) {
    CampaignMemberTriggerHandler.handleTrigger(Trigger.new, Trigger.oldMap, Trigger.operationType);
}