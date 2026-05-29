/**@@
#APEX CLASS NAME  : CampaignMemberTriggerHandler
#DESCRIPTION      : Handler class for CampaignMember trigger
*                   Processes trigger context and delegates to helper methods
#Created By       : Kishan Kacchadiya.
@@**/ 
public class CampaignMemberTriggerHandler {
    
    /**
     * Main entry point for trigger handling
     * @param newList - Trigger.new list
     * @param oldMap - Trigger.oldMap
     * @param operation - Trigger operation type
     */
    public static void handleTrigger(List<CampaignMember> newList, Map<Id, CampaignMember> oldMap, System.TriggerOperation operation) {
        Set<Id> campaignIds = new Set<Id>();
        
        if (operation == System.TriggerOperation.AFTER_INSERT) {
            for (CampaignMember cm : newList) {
                campaignIds.add(cm.CampaignId);
            }
        } else if (operation == System.TriggerOperation.AFTER_DELETE) {
            for (CampaignMember cm : oldMap.values()) {
                campaignIds.add(cm.CampaignId);
            }
        }
        
        if (!campaignIds.isEmpty()) {
            CampaignMemberTriggerHelper.updateMeetingCount(campaignIds);
        }
    }
}